class_name BonBonBum
extends CharacterBody2D
## BonBonBum "gomelo": un bombón de fresa rojo, con gafas de sol y un suéter anudado al
## cuello sobre su palito, que se cree superior y te arrolla. Persigue al jugador como un
## perseguidor normal pero, cada cierto tiempo, se prepara (anticipación visible) y se
## lanza en una EMBESTIDA/dash recta y veloz hacia donde estabas: si te quedas quieto te
## arrolla, así que hay que moverse en cuanto empieza a cargar.
##
## Al morir NO desaparece sin más: de su interior sale un "chiclesito" pegajoso (fase 2)
## que te persigue y te ralentiza (ver scripts/enemy/chicle.gd).
##
## Molde: scripts/enemy/enemy_chaser.gd. Telegrafía de ataque: scripts/enemy/tiger.gd.

signal died

enum State { CHASE, WINDUP, DASH, SLAM, RECOVER }

@export var max_health: int = 36
## Velocidad al perseguir (medio: el jugador va a 300, el perseguidor a 225).
@export var move_speed: float = 150.0
@export var contact_damage: int = 1
## Segundos entre un golpe por contacto y el siguiente.
@export var contact_cooldown: float = 1.0
## Si el dibujo original del sprite mira a la IZQUIERDA, déjalo en true.
@export var sprite_faces_left: bool = false
## XP que suelta al morir: un número al azar entre xp_min y xp_max.
@export var xp_min: int = 4
@export var xp_max: int = 6

## --- Embestida telegrafiada ---
## Tiempo de anticipación antes de lanzarse (se comprime y parpadea).
@export var windup_time: float = 0.4
## Duración de la embestida en sí (más larga => recorre más distancia).
@export var dash_time: float = 0.38
## Velocidad de la embestida (muy por encima de la de persecución).
@export var dash_speed: float = 820.0
## Espera mínima entre una embestida y la siguiente.
@export var dash_cooldown: float = 1.6
## Distancia al jugador a la que decide empezar a cargar la embestida.
@export var dash_trigger_distance: float = 480.0
## Descanso breve tras la embestida antes de volver a perseguir.
@export var recover_time: float = 0.45

## --- Cabezazo giratorio (SLAM) tras la embestida ---
## Radio del golpe en área del cabezazo (el jugador puede salir corriendo de él).
@export var slam_radius: float = 280.0
## Daño del cabezazo (más fuerte que el contacto normal).
@export var slam_damage: int = 2
## Anticipación visible antes del golpe (gira sobre sí mismo y marca el anillo).
@export var slam_windup: float = 0.36
## Duración del giro/golpe en sí tras el windup.
@export var slam_time: float = 0.35

## Escena del Chicle que nace al morir (fase 2). Se asigna en scenes/BonBonBum.tscn.
@export var chicle_scene: PackedScene
## Cuántos chicles salen al morir. El número exacto se sortea al morir con
## randi_range(chicle_count_min, chicle_count_max) para que varíe entre muertes.
@export var chicle_count_min: int = 6
@export var chicle_count_max: int = 7

var health: int
var _dead := false  # true en cuanto muere (evita morir dos veces)
var player: Player = null
var _can_hit := true
## Jugador con el que ya se ignoran las colisiones físicas (ver _ignore_player_collisions).
var _ignored_player: Player = null

var _state: State = State.CHASE
var _state_time := 0.0
var _cooldown := 1.0
## Dirección fijada al arrancar la embestida (no se recalcula durante el dash).
var _dash_dir := Vector2.ZERO
## true en cuanto el cabezazo ya aplicó su daño en área (una sola vez por slam).
var _slam_hit := false

@onready var health_bar: ProgressBar = $HealthBar
@onready var contact_area: Area2D = $ContactArea
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	EnemyBody.setup(self)
	add_to_group("enemy")
	health = max_health
	EnemyHealthBar.style(health_bar)
	health_bar.max_value = max_health
	health_bar.value = health
	$DetectionArea.body_entered.connect(_on_body_entered)
	sprite.flip_h = false  # valor inicial al aparecer (sin voltear)
	sprite.play("idle")


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body   # una vez que te ve, te persigue siempre


## El enemigo y el jugador se atraviesan: el daño se hace con el ContactArea, no empujándose.
func _ignore_player_collisions() -> void:
	if player == null or not is_instance_valid(player) or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player


func _physics_process(delta: float) -> void:
	if _dead:
		return   # queue_free() es diferido: no reanudar nada tras morir
	_state_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_ignore_player_collisions()
	match _state:
		State.CHASE:
			_do_chase()
		State.WINDUP:
			_do_windup()
		State.DASH:
			_do_dash()
		State.SLAM:
			_do_slam()
		State.RECOVER:
			velocity = Vector2.ZERO
			if _state_time >= recover_time:
				_set_state(State.CHASE)
	velocity = EnemyBody.with_spacing(self, velocity)
	move_and_slide()
	_check_contact()


## Anima el anillo del cabezazo mientras dura el estado SLAM.
func _process(_delta: float) -> void:
	if _state == State.SLAM:
		queue_redraw()


# ---------------------------------------------------------------- estados

func _set_state(new_state: State) -> void:
	_state = new_state
	_state_time = 0.0
	match new_state:
		State.CHASE:
			sprite.self_modulate = Color.WHITE
			sprite.position.x = 0.0
			sprite.play("walk")
		State.WINDUP:
			sprite.play("charge")   # animación de anticipación de embestida
		State.DASH:
			sprite.self_modulate = Color.WHITE
			sprite.position.x = 0.0
			sprite.play("walk")
		State.SLAM:
			sprite.position.x = 0.0
			_slam_hit = false   # cada cabezazo puede dañar una sola vez
			sprite.play("slam")
		State.RECOVER:
			sprite.self_modulate = Color(0.8, 0.8, 1.0)   # tono "cansado" tras arrollar
			sprite.position.x = 0.0
			sprite.play("idle")


func _do_chase() -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return
	var to_player: Vector2 = player.global_position - global_position
	velocity = to_player.normalized() * move_speed
	_update_facing()
	# Cuando ya puede y está a tiro, se envalentona y empieza a cargar la embestida.
	if _cooldown <= 0.0 and to_player.length() <= dash_trigger_distance:
		velocity = Vector2.ZERO
		_set_state(State.WINDUP)


func _do_windup() -> void:
	velocity = Vector2.ZERO
	if player != null and is_instance_valid(player):
		_face(player.global_position.x - global_position.x)
	# Se comprime hacia atrás y parpadea rojo: "¡me voy a lanzar!"
	var k: float = clampf(_state_time / windup_time, 0.0, 1.0)
	sprite.self_modulate = Color(1.0, 1.0 - 0.5 * k, 1.0 - 0.5 * k)
	sprite.position.x = sin(_state_time * 60.0) * 2.0 * k
	if _state_time >= windup_time:
		_start_dash()


func _start_dash() -> void:
	# La dirección se FIJA ahora: si te mueves a tiempo, la embestida pasa de largo.
	if player != null and is_instance_valid(player):
		_dash_dir = (player.global_position - global_position).normalized()
		_face(player.global_position.x - global_position.x)
	else:
		_dash_dir = Vector2.RIGHT if not sprite.flip_h else Vector2.LEFT
	if _dash_dir == Vector2.ZERO:
		_dash_dir = Vector2.RIGHT
	_set_state(State.DASH)


func _do_dash() -> void:
	velocity = _dash_dir * dash_speed
	if _state_time >= dash_time:
		_cooldown = dash_cooldown
		# Tras la embestida se frena y remata con el cabezazo giratorio.
		_set_state(State.SLAM)


## Cabezazo giratorio: el bombón se frena en seco y gira sobre sí mismo. Durante
## slam_windup solo telegrafía (gira el sprite y marca el anillo) para que el
## jugador tenga tiempo de salir de slam_radius; al cruzar el windup, da el golpe
## en área UNA sola vez (_slam_hit) y sacude la cámara. Dibuja el anillo en _draw.
func _do_slam() -> void:
	velocity = Vector2.ZERO
	# Giro visible sobre sí mismo + pulso de color de aviso.
	sprite.rotation = _state_time * TAU * 2.0
	var k: float = clampf(_state_time / maxf(slam_windup, 0.001), 0.0, 1.0)
	sprite.self_modulate = Color(1.0, 1.0 - 0.5 * k, 1.0 - 0.5 * k)
	if _state_time >= slam_windup and not _slam_hit:
		_slam_attack()
		_slam_hit = true
		GameFeel.shake(8.0, 0.3)
	if _state_time >= slam_windup + slam_time:
		sprite.rotation = 0.0
		sprite.self_modulate = Color.WHITE
		_set_state(State.RECOVER)


## Golpe en área del cabezazo. Copia el patrón de Bomb._damage_area /
## FlameArea._damage_area (CircleShape2D + PhysicsShapeQueryParameters2D +
## intersect_shape + dedupe con already_hit), pero con el FILTRO INVERSO: aquí
## SOLO daña al jugador (target is Player), nunca a sí mismo ni a otros enemigos.
func _slam_attack() -> void:
	var shape := CircleShape2D.new()
	shape.radius = slam_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 64)
	var already_hit: Dictionary = {}  # un cuerpo con varias colisiones solo recibe el daño una vez
	for hit in hits:
		var target: Object = hit.collider
		if already_hit.has(target):
			continue
		already_hit[target] = true
		# SOLO el jugador recibe el cabezazo: ni a sí mismo ni a otros enemigos.
		if target is Player and target.has_method("take_damage"):
			target.take_damage(slam_damage)


## Anillo del cabezazo: crece durante el windup (telegrafía) para marcar el radio
## del que hay que huir, y destella al impactar. Estilo tomado de Bomb._draw.
func _draw() -> void:
	if _state != State.SLAM:
		return
	if not _slam_hit:
		# Telegrafía: el anillo crece hasta slam_radius indicando la zona de peligro.
		var k: float = clampf(_state_time / maxf(slam_windup, 0.001), 0.0, 1.0)
		var r: float = slam_radius * k
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.3, 0.3, 0.9), 3.0)
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.3, 0.3, 0.12))
	else:
		# Destello de impacto que se desvanece durante slam_time.
		var f: float = clampf(1.0 - (_state_time - slam_windup) / maxf(slam_time, 0.001), 0.0, 1.0)
		draw_circle(Vector2.ZERO, slam_radius, Color(1.0, 0.7, 0.2, 0.30 * f))
		draw_arc(Vector2.ZERO, slam_radius, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, f), 3.0)


## Voltea el sprite según el lado hacia el que se mueve.
func _update_facing() -> void:
	if absf(velocity.x) <= 5.0:
		return
	var moving_right := velocity.x > 0
	sprite.flip_h = moving_right if sprite_faces_left else not moving_right


func _face(dx: float) -> void:
	if absf(dx) <= 5.0:
		return
	var right: bool = dx > 0.0
	sprite.flip_h = right if sprite_faces_left else not right


func _check_contact() -> void:
	if not _can_hit:
		return
	for body in contact_area.get_overlapping_bodies():
		if body is Player:
			body.take_damage(contact_damage)
			_can_hit = false
			await get_tree().create_timer(contact_cooldown).timeout
			_can_hit = true
			return


func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return  # ya murió: el guard evita emitir 'died' y soltar ítems varias veces
	health -= amount
	health_bar.value = health
	if health <= 0:
		_dead = true
		GameFeel.enemy_died(global_position)
		# ORDEN IMPORTANTE: el drop de chicles se lanza ANTES de died.emit(). died.emit()
		# ejecuta síncronamente WaveManager._on_enemy_died, que borra al BonBonBum de
		# _enemies y llama _check_wave_finished; si el BonBonBum era el último enemigo
		# vivo, la oleada se marcaría completada (y la puerta se abriría) antes de que
		# existiera ningún chicle.
		#
		# Ahora los chicles salen ESCALONADOS en el tiempo, así que el BonBonBum (que hace
		# queue_free a continuación) ya no estará vivo cuando salgan los últimos. Para que
		# no haya un hueco en el que _enemies quede vacío y la puerta se abra, _spawn_chicles
		# instancia y REGISTRA el PRIMER chicle de inmediato (síncrono) ANTES de died.emit();
		# el resto los suelta un nodo EMISOR independiente que sobrevive al BonBonBum. Así,
		# cuando se procesa la muerte del BonBonBum, _enemies ya contiene al menos un chicle
		# vivo y la oleada sigue esperando.
		_spawn_chicles()   # fase 2: de su interior salen varios chiclesitos pegajosos
		died.emit()
		UpgradeManager.drop_xp(self, xp_min, xp_max)
		ItemDrop.try_drop(self)
		queue_free()
	else:
		GameFeel.enemy_hit(sprite)


## Suelta entre chicle_count_min y chicle_count_max Chicles al morir el BonBonBum. El
## número se sortea con randi_range(6,7). A diferencia del drop antiguo (todos en el mismo
## frame y en el mismo punto, fáciles de barrer de un cohetazo), ahora los chicles salen
## ESCALONADOS en el tiempo (intervalo aleatorio por un nodo emisor) y ESPACIADOS en el
## espacio (radial con jitter de ángulo y distancia).
##
## MECANISMO (por qué el conteo de oleada no se descuadra):
##   1. El BonBonBum hace queue_free() justo después de morir, así que NO puede seguir vivo
##      para soltar los chicles poco a poco. Por eso delega el goteo en un nodo aparte:
##      ChicleEmitter, que se cuelga del MISMO parent (la sala/escena) y sigue vivo cuando
##      el BonBonBum ya desapareció.
##   2. El PRIMER chicle se instancia y se REGISTRA en WaveManager de forma SÍNCRONA aquí,
##      ANTES de died.emit() (ver take_damage). Así _enemies nunca queda vacío en el hueco
##      entre la muerte del BonBonBum y la salida de los chicles siguientes: siempre hay al
##      menos un chicle vivo registrado, y _check_wave_finished no abre la puerta.
##   3. El emisor suelta los chicles RESTANTES uno a uno con un intervalo aleatorio
##      (0.15-0.35 s) y registra CADA uno en WaveManager al instanciarlo. Cada chicle es una
##      entrada NUEVA e independiente en _enemies; el BonBonBum ya se borró de _enemies por
##      su propia muerte, así que no hay doble conteo.
##   4. El EMISOR no cuenta como enemigo: no se añade al grupo "enemy" ni se registra en
##      WaveManager. Solo es un temporizador que gotea chicles y se autolibera al terminar.
##
## ACOPLAMIENTO con WaveManager (grupo "wave_manager"): register_spawned_enemy(enemy,
## "chicle") mantiene la puerta cerrada mientras queden chicles vivos. Se usa con null-check
## + has_method guard para que el BonBonBum siga funcionando aunque no exista WaveManager
## (p. ej. Main.tscn en modo oleadas sin salas).
func _spawn_chicles() -> void:
	if chicle_scene == null:
		return
	var parent := get_parent()
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	var count: int = randi_range(maxi(1, chicle_count_min), maxi(chicle_count_min, chicle_count_max))
	var origin := global_position
	# DESACOPLE DEL WAVEMANAGER PARA REFUERZOS DEL JEFE (fase 3):
	# Un bombombun que soltó HelicopterBoss._spawn_add queda marcado en el grupo
	# "boss_arena_add". En ese caso NO se busca el WaveManager de las salas: sus chicles y su
	# ChicleEmitter se crean con wm = null, así que no entran en _enemies/_pending_spawners y
	# el combate del jefe no toca el conteo de oleadas, el puntaje (enemy_killed) ni el
	# reubicador de atascados (_relocate_stuck_enemies) de las salas (la victoria del jefe la
	# decide solo HelicopterBoss.defeated). Para los bombombunes NORMALES de las salas el flujo
	# sigue EXACTO: se busca el grupo "wave_manager" y los chicles se registran para que la
	# puerta no se abra hasta que mueran los 6-7 chicles (lógica de b0bbc16/066fdd5).
	var is_boss_add: bool = is_in_group("boss_arena_add")
	var wm: Object = null if is_boss_add else get_tree().get_first_node_in_group("wave_manager")

	# (2) PRIMER chicle de inmediato y registrado ANTES de died.emit(): evita el hueco en el
	# que _enemies quedaría vacío y la puerta se abriría antes de tiempo.
	BonBonBum.make_chicle(parent, chicle_scene, player, origin, 0, count, wm, is_boss_add)

	# (1)+(3) El resto los gotea un nodo emisor que sobrevive al queue_free del BonBonBum.
	if count <= 1:
		return
	var emitter := ChicleEmitter.new()
	emitter.chicle_scene = chicle_scene
	emitter.player = player
	emitter.origin = origin
	emitter.count = count
	emitter.start_index = 1   # el índice 0 ya salió arriba
	emitter.wave_manager = wm
	emitter.boss_add = is_boss_add   # propaga la marca para que sus chicles tampoco se registren
	# LIMPIEZA AL MORIR EL JEFE (review v2 #1): el propio EMISOR también entra en el grupo
	# "boss_arena_add" cuando es un refuerzo del jefe. Así HelicopterBoss._clear_adds (que libera
	# _adds + el grupo "boss_arena_add") también lo libera al morir/detenerse el jefe aereo y el
	# goteo se detiene; sin esto, los chicles que el emisor soltara DESPUÉS del único barrido de
	# _clear_adds sobrevivirían al final del encuentro. Es seguro: _emit_loop comprueba
	# is_inside_tree() tras cada timer y _exit_tree/_release maneja el candado (no-op aquí porque
	# wm es null). Solo el camino del jefe recibe la marca; el emisor de un bombombun NORMAL
	# sigue sin pertenecer a "boss_arena_add" y conserva su registro en el WaveManager de salas.
	if is_boss_add:
		emitter.add_to_group("boss_arena_add")
	# (5) El emisor se registra como "pendiente" en la oleada ANTES de died.emit() (este método
	# corre justo antes; ver take_damage). Así la puerta NO se abre aunque el jugador mate el
	# primer chicle en el hueco de 0.15-0.35 s antes de que salga el segundo: mientras el emisor
	# siga goteando chicles, la oleada no se considera terminada. El emisor se da de baja solo
	# cuando suelta su ÚLTIMO chicle (release_pending_spawner en _emit_loop / _exit_tree).
	if wm != null and wm.has_method("register_pending_spawner"):
		wm.register_pending_spawner(emitter)
	# Se cuelga del parent (sala/escena), NO del BonBonBum, para seguir vivo tras su muerte.
	parent.add_child(emitter)


## Instancia UN chicle en una posición radial alrededor de 'origin' con jitter de ángulo y
## distancia (para que no queden apilados), le pasa el jugador y lo registra en la oleada.
## Compartido por el BonBonBum (primer chicle, síncrono) y por ChicleEmitter (los restantes,
## goteados), así el reparto radial y el registro son idénticos para todos. Es static para
## que el emisor pueda llamarlo sin depender del BonBonBum, que ya fue liberado.
## El parámetro boss_add marca el chicle en el grupo "boss_arena_add" cuando viene de un
## bombombun del jefe (fase 3): así el HelicopterBoss puede limpiarlo por pertenencia (no por
## barrer grupos enteros) y queda explícito que NO pertenece a las oleadas de las salas. En ese
## caso wm llega null, de modo que tampoco se registra en el WaveManager.
static func make_chicle(parent: Node, scene: PackedScene, p: Player, origin: Vector2, index: int, count: int, wm: Object, boss_add: bool = false) -> void:
	if scene == null or parent == null or not is_instance_valid(parent):
		return
	var chicle := scene.instantiate()
	parent.add_child(chicle)
	if boss_add:
		chicle.add_to_group("boss_arena_add")
	# Radial: un sector por chicle (TAU*index/count) + jitter de ángulo; radio con jitter.
	var angle: float = TAU * float(index) / float(maxi(1, count)) + randf_range(-0.4, 0.4)
	var radius: float = randf_range(40.0, 90.0)
	chicle.global_position = origin + Vector2.RIGHT.rotated(angle) * radius
	if "player" in chicle and p != null and is_instance_valid(p):
		chicle.player = p
	if wm != null and wm.has_method("register_spawned_enemy"):
		wm.register_spawned_enemy(chicle, "chicle")


## Nodo EMISOR que gotea los chicles restantes uno a uno después de que el BonBonBum murió y
## se liberó. Es un simple temporizador: NO está en el grupo "enemy" y NO se registra en
## WaveManager como enemigo contable (no da puntaje). SÍ se registra como "pendiente" en la
## oleada (register_pending_spawner), de modo que mientras siga goteando chicles la puerta no se
## abre aunque _enemies quede vacío un instante entre chicle y chicle. Al soltar el último chicle
## se da de baja del candado (release_pending_spawner) y se autolibera con queue_free.
class ChicleEmitter extends Node2D:
	var chicle_scene: PackedScene
	var player: Player
	var origin: Vector2
	var count: int = 0
	var start_index: int = 1
	var wave_manager: Object = null
	## true si el bombombun de origen era un refuerzo del jefe (fase 3): marca cada chicle en
	## "boss_arena_add" y, como wave_manager llega null, no se registra en el WaveManager.
	var boss_add: bool = false
	## Evita avisar al WaveManager dos veces (al terminar normalmente y luego en _exit_tree).
	var _released: bool = false

	func _ready() -> void:
		_emit_loop()

	## Suelta los chicles desde start_index hasta count con un intervalo aleatorio entre
	## cada uno (0.15-0.35 s) usando await sobre un timer ligado al árbol (ignore_time_scale
	## = false). Tras soltar el último se da de baja del candado de la oleada y se autolibera.
	func _emit_loop() -> void:
		for i in range(start_index, count):
			await get_tree().create_timer(randf_range(0.15, 0.35), false).timeout
			if not is_inside_tree():
				return   # la sala/escena se cerró a mitad del goteo (release corre en _exit_tree)
			var parent := get_parent()
			if parent == null or not is_instance_valid(parent):
				queue_free()   # _exit_tree dará de baja el candado
				return
			BonBonBum.make_chicle(parent, chicle_scene, player, origin, i, count, wave_manager, boss_add)
		# Ya salieron TODOS los chicles: estos quedan en _enemies hasta que el jugador los mate,
		# así que ya es seguro soltar el candado y dejar que la oleada pueda terminar.
		_release()
		queue_free()

	## Da de baja el candado "pendiente" en el WaveManager (idempotente). Se llama al terminar
	## el goteo y también en _exit_tree por si la sala/escena se cierra a mitad (teardown): así
	## un emisor forzado a liberarse nunca deja la oleada atascada para siempre.
	func _release() -> void:
		if _released:
			return
		_released = true
		if wave_manager != null and is_instance_valid(wave_manager) \
				and wave_manager.has_method("release_pending_spawner"):
			wave_manager.release_pending_spawner(self)

	func _exit_tree() -> void:
		_release()
