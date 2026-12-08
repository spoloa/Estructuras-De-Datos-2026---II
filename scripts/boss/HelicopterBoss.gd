class_name HelicopterBoss
extends CharacterBody2D
## Jefe de la FASE 3: un helicóptero con un tigre militar frentón adentro. Ataca desde el aire
## (invulnerable) disparando al piso con avisos telegrafiados y, cada cierto tiempo, BAJA al
## suelo y queda vulnerable un rato. Al bajar ataca con DOS bolsas de dinero: primero un golpe
## en ÁREA alrededor suyo con una bolsa y luego LANZA la otra bolsa hacia el jugador.
##
## Es autocontenido (tiene su propia vida y máquina de estados FLYING<->LANDED), con la misma
## interfaz que TankBoss (setup/start/halt + señales health_changed/defeated) para que
## BossEncounter lo maneje igual. No recibe daño mientras vuela (take_damage lo ignora y hace
## una chispa + "clang", como TankBoss._ping); solo es vulnerable en LANDED.
##
## Las oleadas de tigres y bombombunes que acompañan a esta fase se enganchan aparte (FEAT-004):
## aquí solo queda el hook _clear_adds() para limpiarlas al morir.
##
## Patrones reutilizados: bombombun._slam_attack (golpe en área con dedupe), GasGrenade.launch /
## MoneyBag.launch (proyectil en arco), tiger.LandingMarker (marca de peligro en el suelo),
## TankBoss._ping / _death_sequence (feedback de invulnerable y secuencia de muerte).

signal health_changed(current: int, maximum: int)
signal enraged
signal defeated

## Vida de la fase 3. Se sube a 700 (rango afinado 600-750, antes 600) porque la ventana vulnerable
## en el piso se alargó de 3.6 a 6.5 s: el jefe queda expuesto casi el doble de tiempo por bajada, así
## que con armas nivel 5 moriría demasiado rápido si quedara en 600. Con 700 la pelea en el suelo dura
## más y es satisfactoria, sigue bastante difícil pero vencible. Invulnerable mientras vuela.
@export var max_health: int = 700
## Escena del proyectil de bolsa de dinero. Si queda vacía se crea una MoneyBag por código.
@export var money_bag_scene: PackedScene

# ---- oleadas de refuerzos (FEAT-004) ----
## Escena del tigre normal (res://scenes/tiger.tscn) que va saliendo durante la fase 3.
@export var tiger_scene: PackedScene
## Escena del bombombun (res://scenes/BonBonBum.tscn) que va saliendo durante la fase 3.
## Sale menos seguido que el tigre: al morir suelta 6-7 chicles (ver bombombun.gd), así que
## muchos a la vez llenarían la arena de chicles y la harían injugable.
@export var bombombun_scene: PackedScene

## --- Afinado de la dificultad de las oleadas (FEAT-005 lo termina de ajustar; es "una línea") ---
## Tope de refuerzos VIVOS a la vez: evita que la arena se vuelva imposible o un festival de lag.
## Sube para más presión, baja si va muy cargado. Rango razonable 8-10.
@export var max_alive: int = 9
## Cadencia (s) entre un intento de aparición y el siguiente mientras haya cupo libre.
## Más bajo = salen más seguido = más difícil. Rango razonable 1.5-2.2 s.
@export var spawn_interval: float = 1.8
## Proporción de tigres frente a bombombunes (0.0-1.0): con 0.7 sale ~70% tigre / ~30% bombombun.
## El bombombun es más raro porque su muerte suelta 6-7 chicles (mucho peligro extra).
@export var tiger_ratio: float = 0.7

# ---- disparos aire-tierra (FLYING) ----
## Daño del disparo aire-tierra si el jugador está dentro de la zona marcada.
@export var air_shot_damage: int = 3
## Radio de la zona de peligro del disparo aire-tierra.
@export var air_shot_radius: float = 170.0
## Aviso (s) antes de que caiga el disparo: suficiente para esquivar.
@export var air_shot_telegraph: float = 1.0
## Segundos entre un disparo aire-tierra y el siguiente mientras vuela.
@export var air_shot_interval: float = 1.6

# ---- ataques de bolsa (LANDED) ----
## Radio del cabezazo en área con la bolsa.
@export var slam_radius: float = 300.0
## Daño del cabezazo en área (FEAT-005: ~3, golpe único con dedupe; antes 4). Alto pero esquivable
## gracias al anillo de aviso de slam_windup.
@export var slam_damage: int = 3
## Aviso (s) del cabezazo (crece el anillo). FEAT-005: ~0.5-0.7 s de anticipación.
@export var slam_windup: float = 0.7
## Radio del reventón de la bolsa lanzada.
@export var throw_radius: float = 160.0
## Daño de la bolsa lanzada (FEAT-005: ~3 en radio pequeño dirigido al jugador; antes 4).
@export var throw_damage: int = 3

# ---- tiempos de estado ----
## Cuánto vuela antes de bajar (se acorta al enfurecerse).
@export var fly_duration: float = 6.5
## Cuánto dura la ventana vulnerable en el suelo. Se alargó de 3.6 a 6.5 s (rango 6.0-7.0) para que
## la pelea en el piso sea más larga y satisfactoria: cabe una secuencia de DOS ciclos de ataques del
## tigre (slam en área -> bolsa dirigida -> respiro -> slam -> bolsa) dentro de la ventana.
@export var landed_window: float = 6.5
## Altura de vuelo sobre el suelo (negativo = más arriba del punto del suelo).
@export var fly_height: float = -430.0

enum State { ENTER, FLYING, DESCEND, LANDED, ASCEND, DEAD }

var health: int = 0
var enraged_mode: bool = false

var _arena: Rect2 = Rect2(-1150, -625, 2300, 1250)
var _player: Player = null
var _state: State = State.ENTER
var _state_time: float = 0.0
var _halted: bool = false
var _dead: bool = false
var _vulnerable: bool = false
var _time: float = 0.0
var _last_ping_msec: int = 0

## Punto objetivo mientras vuela (en la franja alta) y punto de aterrizaje (franja baja).
var _fly_target: Vector2 = Vector2.ZERO
var _ground_target: Vector2 = Vector2.ZERO
var _descend_from: Vector2 = Vector2.ZERO
var _air_shot_cooldown: float = 0.0
## Temporización del cabezazo en área en curso. _slam_telegraph_t = -1 significa "no hay slam activo";
## 0..slam_windup es el anillo de aviso creciendo; al cruzar slam_windup golpea una vez (_slam_hit) y
## luego se apaga el dibujo. _slam_sequence_running evita relanzar la secuencia de ataques del tigre.
var _slam_telegraph_t: float = -1.0
var _slam_hit: bool = false
## true mientras corre la corutina que encadena los ciclos de ataque del tigre en LANDED.
var _attack_seq_running: bool = false

## Refuerzos (tigres/bombombunes) que ha hecho aparecer este jefe. Se purga con is_instance_valid.
## NO se registran en el WaveManager de las salas: la victoria del combate la decide SOLO que el
## helicóptero muera (defeated), no estos refuerzos (ver _clear_adds / _spawn_tick).
var _adds: Array[Node] = []
## Cuenta atrás (s) hasta el próximo intento de aparición de refuerzo.
var _spawn_cooldown: float = 0.0

## Los dos sprites del jefe: el helicóptero (visible en el aire, invulnerable) y el tigre militar
## (visible solo en LANDED, representa al jefe vulnerable). Son UNA sola entidad con UNA barra de vida.
@onready var heli: AnimatedSprite2D = $Helicopter
@onready var tigre: AnimatedSprite2D = $TigreMilitar


func _ready() -> void:
	EnemyBody.link_player(self)   # el jugador no puede empujar al helicóptero
	add_to_group("boss")
	heli.sprite_frames = EsirfSprites.helicopter()
	heli.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tigre.sprite_frames = EsirfSprites.tigre_militar()
	tigre.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Arranca en el aire: se ve el heli volando y el tigre oculto.
	heli.visible = true
	tigre.visible = false
	heli.play(&"fly")
	health = max_health


## Le dice al jefe dónde está la arena y quién es el jugador (igual que TankBoss).
func setup(arena_rect: Rect2, player: Player) -> void:
	_arena = arena_rect
	_player = player


## Empieza el combate: entra volando y pasa a FLYING.
func start() -> void:
	if _dead or _halted:
		return
	health = max_health
	health_changed.emit(health, max_health)
	_enter_flying()
	set_physics_process(true)


## Detiene todo (el jugador murió o terminó la partida).
func halt() -> void:
	_halted = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	_clear_adds()   # al detenerse (jugador muerto / fin) se para la oleada y se liberan los refuerzos


# ------------------------------------------------------------------ franjas de la arena

## Franja alta de vuelo: un punto al azar cerca del tercio superior de la arena.
func _pick_fly_target() -> Vector2:
	var margin: float = 260.0
	var x: float = randf_range(_arena.position.x + margin, _arena.end.x - margin)
	var y: float = randf_range(_arena.position.y + 120.0, _arena.position.y + _arena.size.y * 0.32)
	return Vector2(x, y)


## Franja baja jugable: un punto de aterrizaje cerca del jugador pero dentro del área.
func _pick_ground_target() -> Vector2:
	var margin: float = 320.0
	var base_x: float = _arena.get_center().x
	if _player != null and is_instance_valid(_player):
		base_x = _player.global_position.x + randf_range(-200.0, 200.0)
	var x: float = clampf(base_x, _arena.position.x + margin, _arena.end.x - margin)
	var y: float = randf_range(_arena.position.y + _arena.size.y * 0.55, _arena.end.y - 220.0)
	return Vector2(x, y)


# ------------------------------------------------------------------ máquina de estados

func _set_state(s: State) -> void:
	_state = s
	_state_time = 0.0


func _enter_flying() -> void:
	_vulnerable = false
	_fly_target = _pick_fly_target()
	_air_shot_cooldown = 1.0
	# En el aire solo se ve el helicóptero; el tigre queda oculto hasta aterrizar.
	heli.visible = true
	tigre.visible = false
	heli.play(&"fly")
	_set_state(State.FLYING)


func _physics_process(delta: float) -> void:
	if _dead or _halted or _player == null:
		return
	_time += delta
	_state_time += delta
	_spawn_tick(delta)
	# bamboleo del helicóptero en el aire (solo sobre el heli, nunca sobre el tigre ni en el suelo)
	if _state == State.FLYING or _state == State.ASCEND:
		heli.position.y = sin(_time * 6.0) * 5.0
	match _state:
		State.FLYING:
			_tick_flying(delta)
		State.DESCEND:
			_tick_descend()
		State.LANDED:
			_tick_landed()
		State.ASCEND:
			_tick_ascend()
		_:
			velocity = Vector2.ZERO


# ---- FLYING (invulnerable) -------------------------------------------------

func _tick_flying(delta: float) -> void:
	_vulnerable = false
	# recorre la franja alta
	var to_target: Vector2 = _fly_target - global_position
	if to_target.length() < 40.0:
		_fly_target = _pick_fly_target()
	else:
		velocity = to_target.normalized() * 150.0
		move_and_slide()
	# dispara al piso con aviso cada cierto tiempo
	_air_shot_cooldown = maxf(0.0, _air_shot_cooldown - delta)
	if _air_shot_cooldown <= 0.0:
		_air_shot_cooldown = air_shot_interval * (0.65 if enraged_mode else 1.0)
		_fire_air_shot()
	if _state_time >= fly_duration * (0.7 if enraged_mode else 1.0):
		_begin_descend()


## Disparo aire-tierra telegrafiado: marca una zona de peligro en el suelo (sobre la posición
## actual del jugador) y, tras el aviso, daña si el jugador sigue dentro. El proyectil se dibuja
## por código (AirShot) en vez de usar una hoja de sprite, según el diseño de FEAT-002.
func _fire_air_shot() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	# Fogonazo desde el aire: la animación shoot lleva el destello en su frame central.
	heli.play(&"shoot")
	var target: Vector2 = _player.global_position
	var marker := Tiger.LandingMarker.new()
	marker.top_level = true
	marker.radius = air_shot_radius
	marker.duration = air_shot_telegraph
	add_child(marker)
	marker.global_position = target
	AudioManager.play("swing", -4.0, 0.05, 0.7)
	# tras el aviso cae el disparo
	var from: Vector2 = global_position
	_resolve_air_shot(marker, from, target)


func _resolve_air_shot(marker: Node2D, from: Vector2, target: Vector2) -> void:
	await get_tree().create_timer(air_shot_telegraph, false).timeout
	if _dead or _halted or not is_inside_tree():
		if is_instance_valid(marker):
			marker.queue_free()
		return
	if is_instance_valid(marker):
		marker.queue_free()
	# proyectil visual rápido del helicóptero al suelo
	var shot := AirShot.new()
	shot.setup(from, target, air_shot_radius)
	get_tree().current_scene.add_child(shot)
	# daño en área: solo al jugador y si está dentro de la zona
	if _player != null and is_instance_valid(_player):
		if _player.global_position.distance_to(target) <= air_shot_radius:
			_player.take_damage(air_shot_damage)
	GameFeel.burst(target, Color(1.0, 0.6, 0.2), 18, 260.0, 6.0)
	GameFeel.shake(6.0, 0.25)
	AudioManager.play("explosion", -8.0, 0.1, 1.5)
	if _state == State.FLYING:
		heli.play(&"fly")


# ---- DESCEND (telegrafiado) ------------------------------------------------

func _begin_descend() -> void:
	_vulnerable = false
	_ground_target = _pick_ground_target()
	_descend_from = global_position
	# El tigre sigue oculto durante la bajada: aparece recién al tocar el suelo.
	heli.visible = true
	tigre.visible = false
	heli.play(&"descend")
	AudioManager.play("wave_start", -6.0, 0.0, 0.7)
	_set_state(State.DESCEND)


func _tick_descend() -> void:
	var dur: float = 0.9
	# Suavizado tipo ease-out para una bajada con peso (acelera y frena cerca del suelo).
	var raw: float = clampf(_state_time / dur, 0.0, 1.0)
	var k: float = 1.0 - pow(1.0 - raw, 3.0)
	global_position = _descend_from.lerp(_ground_target, k)
	heli.position.y = 0.0
	if raw >= 1.0:
		global_position = _ground_target
		GameFeel.shake(10.0, 0.4)
		GameFeel.burst(_ground_target, Color(0.7, 0.6, 0.45), 20, 300.0, 6.0)
		AudioManager.play("explosion", -9.0, 0.1, 0.9)
		_enter_landed()


# ---- LANDED (vulnerable) + dos ataques de bolsa ----------------------------

func _enter_landed() -> void:
	_vulnerable = true
	_slam_hit = false
	_slam_telegraph_t = -1.0
	velocity = Vector2.ZERO
	# El heli queda posado (fly a cámara lenta, rotor todavía girando) y SALE el tigre militar: es
	# la representación del jefe vulnerable. El tigre entra con un pequeño "pop" (escala + fade).
	heli.visible = true
	heli.play(&"fly")
	heli.speed_scale = 0.5
	_tiger_enter()
	_set_state(State.LANDED)
	# Lanza la secuencia de ataques que llena toda la ventana vulnerable.
	_run_attack_sequence()


## Entrada del tigre al aterrizar: aparece pequeño y translúcido y crece con un rebote, y arranca
## en idle. Es solo presentación (game feel), no toca la vida ni la vulnerabilidad.
func _tiger_enter() -> void:
	tigre.visible = true
	tigre.play(&"idle")
	tigre.speed_scale = 1.0
	tigre.modulate.a = 0.0
	var base_scale := Vector2(4, 4)
	tigre.scale = base_scale * 0.6
	var tw := tigre.create_tween().set_parallel(true)
	tw.tween_property(tigre, "modulate:a", 1.0, 0.18)
	tw.tween_property(tigre, "scale", base_scale, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	GameFeel.burst(global_position, Color(1.0, 0.7, 0.3), 14, 220.0, 5.0)


## Salida del tigre al terminar la ventana: se encoge y se desvanece justo antes de que el heli
## despegue. Deja la escala base restaurada para la próxima bajada.
func _tiger_exit() -> void:
	if not tigre.visible:
		return
	var base_scale := Vector2(4, 4)
	var tw := tigre.create_tween().set_parallel(true)
	tw.tween_property(tigre, "modulate:a", 0.0, 0.22)
	tw.tween_property(tigre, "scale", base_scale * 0.7, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tw.finished
	tigre.visible = false
	tigre.scale = base_scale
	tigre.modulate.a = 1.0


func _tick_landed() -> void:
	velocity = Vector2.ZERO
	# El anillo de aviso del slam avanza aquí; el golpe lo dispara la secuencia (_do_slam).
	if _slam_telegraph_t >= 0.0:
		_slam_telegraph_t += get_physics_process_delta_time()
		queue_redraw()
	# La salida de LANDED la decide la secuencia de ataques (_run_attack_sequence), que corre durante
	# toda landed_window y al terminar llama a _begin_ascend. Este guard es un respaldo por si la
	# secuencia se cortó (p.ej. jugador perdido): fuerza el ascenso al vencer la ventana.
	if _state_time >= landed_window + 0.5 and _attack_seq_running == false and _state == State.LANDED:
		_begin_ascend()


## Secuencia de ataques del tigre que LLENA la ventana vulnerable: dos ciclos de
## "slam en área -> bolsa dirigida -> respiro". Con landed_window ~6.5 s cada ciclo dura ~3 s, de
## modo que el jefe está atacando (y expuesto) casi todo el tiempo en el suelo. Se corta limpio si
## el jefe muere, se detiene o pierde al jugador, y al final sube el tigre y despega el heli.
func _run_attack_sequence() -> void:
	if _attack_seq_running:
		return
	_attack_seq_running = true
	var cycles: int = 2
	for i in cycles:
		if not _landed_active():
			break
		# --- ataque (1): cabezazo en ÁREA con anillo de aviso ---
		await _do_slam()
		if not _landed_active():
			break
		await _wait(0.35)
		if not _landed_active():
			break
		# --- ataque (2): lanza la bolsa dirigida al jugador ---
		_throw_bag()
		await _wait(0.9)
		if not _landed_active():
			break
		# respiro corto entre ciclos (salvo tras el último, que encadena con el ascenso)
		if i < cycles - 1:
			tigre.play(&"idle")
			await _wait(0.6)
	_attack_seq_running = false
	# Termina la ventana: sale el tigre y el heli despega.
	if _state == State.LANDED and not _dead and not _halted:
		_begin_ascend()


## true mientras el jefe sigue vivo, en LANDED, con jugador válido y dentro del árbol. La secuencia
## de ataques lo consulta entre pasos para cortar sin golpear si la pelea terminó.
func _landed_active() -> bool:
	return _state == State.LANDED and not _dead and not _halted and is_inside_tree() \
		and _player != null and is_instance_valid(_player)


## Espera corta que respeta la pausa del juego (process_always = false), como los demás awaits.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Dispara un cabezazo en área: muestra el anillo de aviso, anima el balanceo de la bolsa y, al
## cruzar el windup, golpea UNA vez. Es una corutina para que la secuencia espere al impacto.
func _do_slam() -> void:
	tigre.play(&"slam")
	AudioManager.play("swing", -3.0, 0.0, 0.5)
	# anticipación: arranca el anillo creciente
	_slam_hit = false
	_slam_telegraph_t = 0.0
	queue_redraw()
	await _wait(slam_windup)
	if not _landed_active():
		_slam_telegraph_t = -1.0
		return
	_slam_attack()
	_slam_hit = true
	GameFeel.shake(9.0, 0.35)
	queue_redraw()
	# deja un instante el destello de impacto del anillo y luego lo apaga
	await _wait(0.3)
	_slam_telegraph_t = -1.0
	queue_redraw()


## Ataque (1) cabezazo en ÁREA alrededor del tigre. Copia el patrón de
## bombombun._slam_attack: CircleShape2D + PhysicsShapeQueryParameters2D + intersect_shape(64)
## + dedupe con already_hit, filtrando para que SOLO el jugador reciba el golpe (un golpe por evento).
func _slam_attack() -> void:
	AudioManager.play("swing", -2.0, 0.0, 0.4)
	var shape := CircleShape2D.new()
	shape.radius = slam_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 64)
	var already_hit: Dictionary = {}
	for hit in hits:
		var target: Object = hit.collider
		if already_hit.has(target):
			continue
		already_hit[target] = true
		if target is Player and target.has_method("take_damage"):
			target.take_damage(slam_damage)


## Ataque (2): lanza la bolsa hacia donde esté el jugador en ese momento. La MoneyBag marca su punto
## de caída y hace su propio golpe en área con dedupe (un golpe por evento, solo al jugador).
func _throw_bag() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	tigre.play(&"throw")
	AudioManager.play("swing", -2.0, 0.08, 0.6)
	var target: Vector2 = _player.global_position
	var bag: Node2D
	if money_bag_scene != null:
		bag = money_bag_scene.instantiate() as Node2D
	else:
		bag = MoneyBag.new()
	get_tree().current_scene.add_child(bag)
	if bag.has_method("launch"):
		bag.call("launch", global_position, target, 900.0, throw_radius, throw_damage)


# ---- ASCEND -> vuelve a FLYING ---------------------------------------------

func _begin_ascend() -> void:
	_vulnerable = false
	_slam_telegraph_t = -1.0
	_slam_hit = false
	queue_redraw()
	# El tigre se retira (sube al heli) y el helicóptero recupera el ritmo de rotor para despegar.
	_tiger_exit()
	heli.visible = true
	heli.speed_scale = 1.0
	heli.play(&"ascend")
	AudioManager.play("wave_start", -7.0, 0.0, 1.2)
	_set_state(State.ASCEND)


func _tick_ascend() -> void:
	var dur: float = 0.8
	var k: float = clampf(_state_time / dur, 0.0, 1.0)
	var up: Vector2 = Vector2(_ground_target.x, _arena.position.y + _arena.size.y * 0.22)
	global_position = _ground_target.lerp(up, k)
	if k >= 1.0:
		_enter_flying()


# ------------------------------------------------------------------ dibujo

## Anillo del cabezazo en área mientras está en LANDED (telegrafía la zona de peligro).
func _draw() -> void:
	if _state != State.LANDED or _slam_telegraph_t < 0.0:
		return
	if not _slam_hit:
		var k: float = clampf(_slam_telegraph_t / maxf(slam_windup, 0.001), 0.0, 1.0)
		var r: float = slam_radius * k
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(1.0, 0.3, 0.3, 0.9), 4.0)
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.3, 0.3, 0.12))
	else:
		var f: float = clampf(1.0 - (_slam_telegraph_t - slam_windup) / 0.3, 0.0, 1.0)
		if f > 0.0:
			draw_circle(Vector2.ZERO, slam_radius, Color(1.0, 0.75, 0.25, 0.30 * f))
			draw_arc(Vector2.ZERO, slam_radius, 0.0, TAU, 56, Color(1.0, 0.85, 0.3, f), 4.0)


func _process(_delta: float) -> void:
	if _state == State.LANDED:
		queue_redraw()


# ------------------------------------------------------------------ oleadas de refuerzos (FEAT-004)

## Mientras la fase 3 está activa (vivo, no detenido, con jugador vivo y ya en vuelo), va
## soltando tigres y bombombunes con un tope de vivos (max_alive) y una cadencia (spawn_interval).
## Cada tick purga los refuerzos que ya no existen y, si hay cupo, suelta uno. Estos refuerzos
## NUNCA se registran en el WaveManager de las salas (no tocan register_spawned_enemy ni el conteo
## de oleadas / puertas): se instancian directo en la arena como hace TankBoss._spawn_agent.
func _spawn_tick(delta: float) -> void:
	# No empezar antes de que la fase 3 esté de verdad en marcha ni tras morir/detenerse.
	if _dead or _halted:
		return
	if _state == State.ENTER or _state == State.DEAD:
		return
	if _player == null or not is_instance_valid(_player) or _player.health <= 0:
		return
	_prune_adds()
	_spawn_cooldown = maxf(0.0, _spawn_cooldown - delta)
	if _spawn_cooldown > 0.0:
		return
	_spawn_cooldown = spawn_interval
	if _adds.size() >= max_alive:
		return
	_spawn_add()


## Quita del seguimiento los refuerzos que ya murieron / fueron liberados.
func _prune_adds() -> void:
	var alive: Array[Node] = []
	for a in _adds:
		if is_instance_valid(a):
			alive.append(a)
	_adds = alive


## Suelta UN refuerzo: tigre (tiger_ratio) o, con menos probabilidad, un bombombun. Lo mete en
## el MISMO padre que usa el jefe (get_parent()), lo coloca dentro de la arena con un margen y
## lejos del jugador, y le da una pequeña entrada (fade-in + escala) como TankBoss._spawn_agent.
func _spawn_add() -> void:
	var use_tiger: bool = true
	if bombombun_scene != null and (tiger_scene == null or randf() > tiger_ratio):
		use_tiger = false
	var scene: PackedScene = tiger_scene if use_tiger else bombombun_scene
	if scene == null:
		return   # sin escena asignada no hay nada que soltar (no es un error fatal)
	var add := scene.instantiate() as Node2D
	if add == null:
		return
	var parent: Node = get_parent()
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	parent.add_child(add)
	# Marca de PERTENENCIA al combate del jefe. Sirve para dos cosas:
	#  1) Desacople del WaveManager: bombombun._spawn_chicles lo lee (is_in_group) y, si es un
	#     refuerzo del jefe, NO busca el WaveManager de las salas, así sus chicles/emisor no se
	#     registran en el conteo de oleadas, el puntaje ni el reubicador de atascados.
	#  2) Limpieza acotada: _clear_adds puede liberar por este grupo (los chicles que sueltan los
	#     bombombunes del jefe también quedan marcados, ver BonBonBum.make_chicle) sin barrer
	#     nodos ajenos que casualmente estén en "enemy"/"gas_cloud"/"danger_zone".
	add.add_to_group("boss_arena_add")
	add.global_position = _pick_spawn_point()
	# Los refuerzos se autoadquieren al jugador por su propia DetectionArea (tigre 900px,
	# bombombun 520px); aun así, si la escena expone 'player', se lo pasamos de una vez.
	if "player" in add and _player != null and is_instance_valid(_player):
		add.set("player", _player)
	# Entrada corta: aparece translúcido y pequeño y crece (como TankBoss._spawn_agent).
	add.modulate.a = 0.0
	var start_scale: Vector2 = add.scale
	add.scale = start_scale * 0.6
	var tween := add.create_tween().set_parallel(true)
	tween.tween_property(add, "modulate:a", 1.0, 0.25)
	tween.tween_property(add, "scale", start_scale, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	GameFeel.burst(add.global_position, Color(1.0, 0.85, 0.5), 10, 160.0, 5.0)
	_adds.append(add)


## Punto de aparición dentro de la arena con margen y lejos de la posición inmediata del jugador
## (reintenta unas veces para no soltar el refuerzo encima del jugador).
func _pick_spawn_point() -> Vector2:
	var margin: float = 260.0
	var min_x: float = _arena.position.x + margin
	var max_x: float = _arena.end.x - margin
	var min_y: float = _arena.position.y + margin
	var max_y: float = _arena.end.y - margin
	var point: Vector2 = Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
	if _player != null and is_instance_valid(_player):
		for _i in 6:
			if point.distance_to(_player.global_position) >= 360.0:
				break
			point = Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
	return point


# ------------------------------------------------------------------ daño

# Contrato obligatorio: toda clase golpeable por Bullet.gd declara
# take_damage(amount: int, pierce_shield: bool = false). Este jefe solo es vulnerable en LANDED;
# en cualquier otro estado ignora el daño y hace una chispa + "clang" (como TankBoss._ping).
func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return
	if not _vulnerable:
		_ping()
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	# El daño solo entra en LANDED, donde el vulnerable es el tigre: el parpadeo de golpe va sobre él.
	GameFeel.enemy_hit(tigre)
	if not enraged_mode and health <= max_health / 2:
		enraged_mode = true
		enraged.emit()
		AudioManager.play("wave_start", -2.0, 0.0, 0.45)
		GameFeel.shake(10.0, 0.6)
	if health <= 0:
		_die()


## Mientras vuela, los ataques rebotan: chispas y "clang" (adaptado de TankBoss._ping).
func _ping() -> void:
	var near: Vector2 = global_position
	if _player != null and is_instance_valid(_player):
		near = global_position + (_player.global_position - global_position).normalized() * 60.0
	GameFeel.burst(near, Color(1.0, 0.9, 0.55), 5, 170.0, 4.0)
	var now: int = Time.get_ticks_msec()
	if now - _last_ping_msec > 120:
		_last_ping_msec = now
		AudioManager.play("hit", -10.0, 0.05, 2.2)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_state = State.DEAD
	_vulnerable = false
	velocity = Vector2.ZERO
	_slam_telegraph_t = -1.0
	_clear_adds()
	_death_sequence()


## Limpieza de las oleadas de la fase 3 (FEAT-004). Se llama desde _die(); también se usa en
## halt() (jugador muerto / fin de partida). Detiene la aparición de refuerzos (el guard de
## _spawn_tick ya corta con _dead/_halted) y libera SOLO lo que pertenece a este combate:
##   - los refuerzos que ESTE jefe soltó, trackeados en _adds (tigres/bombombunes); y
##   - todo nodo marcado en el grupo "boss_arena_add": _spawn_add marca cada refuerzo con ese
##     grupo y BonBonBum.make_chicle marca los chicles que sueltan los bombombunes del jefe. Así
##     también se recogen los chicles (y cualquier resto derivado) sin barrer grupos genéricos.
## Limpieza ACOTADA POR PERTENENCIA (review #2): antes se barrían los grupos enteros
## "enemy"/"gas_cloud"/"danger_zone", lo que podía liberar nodos ajenos al combate si algún día
## la arena contuviera otros. Ahora solo se libera lo que lleva la marca del jefe, de modo que
## un nodo que no sea del encuentro nunca se toca.
func _clear_adds() -> void:
	for add in _adds:
		if is_instance_valid(add):
			add.queue_free()
	_adds.clear()
	for node in get_tree().get_nodes_in_group("boss_arena_add"):
		if is_instance_valid(node) and node != self:
			node.queue_free()


func _death_sequence() -> void:
	# serie de explosiones por el cuerpo y una grande al final (como TankBoss._death_sequence)
	var half := Vector2(190.0, 150.0)
	for i in 11:
		var p: Vector2 = global_position + Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		GameFeel.burst(p, Color(1.0, randf_range(0.4, 0.8), 0.15), 26, 360.0, 8.0)
		GameFeel.shake(10.0, 0.25)
		GameFeel.flash(heli, Color(2.5, 1.5, 1.0), 0.12)
		AudioManager.play("explosion", -6.0, 0.15, randf_range(0.8, 1.3))
		await get_tree().create_timer(0.22, false).timeout
		if not is_inside_tree():
			return
	GameFeel.enemy_died(global_position, true)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(self, "modulate:a", 0.0, 0.9)
	fade.tween_property(self, "scale", Vector2(1.0, 0.85), 0.9)
	await get_tree().create_timer(0.9, false).timeout
	# No declarar victoria si el combate se detuvo DURANTE la secuencia de muerte (~3 s): si el
	# jugador murió en ese intervalo, BossEncounter._on_player_died llamó halt() (_halted = true),
	# y la derrota del jugador debe prevalecer sobre la victoria. Mismo blindaje que usa TankBoss
	# en sus awaits (is_inside_tree()/_halted). (review #3)
	if _halted or not is_inside_tree():
		queue_free()
		return
	defeated.emit()
	queue_free()


# ------------------------------------------------------------------ proyectil aire-tierra

## Disparo aire-tierra dibujado por código (sin hoja de sprite, según FEAT-002): un trazo
## brillante del helicóptero al punto del suelo que se desvanece rápido.
class AirShot extends Node2D:
	var _from: Vector2 = Vector2.ZERO
	var _to: Vector2 = Vector2.ZERO
	var _radius: float = 160.0
	var _t: float = 0.0

	func setup(from: Vector2, to: Vector2, radius: float) -> void:
		_from = from
		_to = to
		_radius = radius

	func _ready() -> void:
		z_index = 25

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.3:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k: float = clampf(_t / 0.3, 0.0, 1.0)
		var a: float = 1.0 - k
		draw_line(_from - global_position, _to - global_position, Color(1.0, 0.8, 0.3, 0.8 * a), 7.0)
		draw_circle(_to - global_position, _radius * (0.5 + 0.5 * k), Color(1.0, 0.5, 0.2, 0.35 * a))
		draw_arc(_to - global_position, _radius, 0.0, TAU, 40, Color(1.0, 0.7, 0.3, a), 4.0)
