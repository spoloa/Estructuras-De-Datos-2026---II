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

## Vida de la fase 3 (el valor afinado final lo ajusta FEAT-005). Arranca alta: jefe bastante difícil.
@export var max_health: int = 600
## Escena del proyectil de bolsa de dinero. Si queda vacía se crea una MoneyBag por código.
@export var money_bag_scene: PackedScene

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
## Daño del cabezazo en área.
@export var slam_damage: int = 4
## Aviso (s) del cabezazo (crece el anillo).
@export var slam_windup: float = 0.7
## Radio del reventón de la bolsa lanzada.
@export var throw_radius: float = 160.0
## Daño de la bolsa lanzada.
@export var throw_damage: int = 4

# ---- tiempos de estado ----
## Cuánto vuela antes de bajar (se acorta al enfurecerse).
@export var fly_duration: float = 6.5
## Cuánto dura la ventana vulnerable en el suelo.
@export var landed_window: float = 3.6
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
## true cuando ya se hizo el cabezazo de esta bajada (un golpe por LANDED).
var _slam_done: bool = false
var _slam_hit: bool = false
var _slam_telegraph_t: float = -1.0

@onready var body: AnimatedSprite2D = $Body


func _ready() -> void:
	EnemyBody.link_player(self)   # el jugador no puede empujar al helicóptero
	add_to_group("boss")
	body.sprite_frames = EsirfSprites.helicopter()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.play(&"fly")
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
	body.play(&"fly")
	_set_state(State.FLYING)


func _physics_process(delta: float) -> void:
	if _dead or _halted or _player == null:
		return
	_time += delta
	_state_time += delta
	# bamboleo del helicóptero en el aire (no en el suelo)
	if _state == State.FLYING or _state == State.ASCEND:
		body.position.y = sin(_time * 6.0) * 5.0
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
	body.play(&"air_shoot")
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
		body.play(&"fly")


# ---- DESCEND (telegrafiado) ------------------------------------------------

func _begin_descend() -> void:
	_vulnerable = false
	_ground_target = _pick_ground_target()
	_descend_from = global_position
	body.play(&"descend")
	AudioManager.play("wave_start", -6.0, 0.0, 0.7)
	_set_state(State.DESCEND)


func _tick_descend() -> void:
	var dur: float = 0.9
	var k: float = clampf(_state_time / dur, 0.0, 1.0)
	global_position = _descend_from.lerp(_ground_target, k)
	body.position.y = 0.0
	if k >= 1.0:
		global_position = _ground_target
		GameFeel.shake(10.0, 0.4)
		GameFeel.burst(_ground_target, Color(0.7, 0.6, 0.45), 20, 300.0, 6.0)
		AudioManager.play("explosion", -9.0, 0.1, 0.9)
		_enter_landed()


# ---- LANDED (vulnerable) + dos ataques de bolsa ----------------------------

func _enter_landed() -> void:
	_vulnerable = true
	_slam_done = false
	_slam_hit = false
	_slam_telegraph_t = -1.0
	body.play(&"slam")
	# arranca el cabezazo en área con un aviso visible (anillo que crece en _draw)
	_slam_telegraph_t = 0.0
	queue_redraw()
	_set_state(State.LANDED)


func _tick_landed() -> void:
	velocity = Vector2.ZERO
	# ataque (1): cabezazo en área con aviso; golpea una sola vez al cruzar el windup
	if _slam_telegraph_t >= 0.0:
		_slam_telegraph_t += get_physics_process_delta_time()
		queue_redraw()
		if not _slam_hit and _slam_telegraph_t >= slam_windup:
			_slam_attack()
			_slam_hit = true
			_slam_done = true
			GameFeel.shake(9.0, 0.35)
			# tras un pequeño respiro, lanza la otra bolsa
			_throw_bag_delayed()
	if _state_time >= landed_window * (0.8 if enraged_mode else 1.0):
		_begin_ascend()


## Ataque (1) cabezazo en ÁREA alrededor del helicóptero. Copia el patrón de
## bombombun._slam_attack: CircleShape2D + PhysicsShapeQueryParameters2D + intersect_shape(64)
## + dedupe con already_hit, filtrando para que SOLO el jugador reciba el golpe.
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


## Ataque (2): tras un instante lanza la otra bolsa hacia donde esté el jugador en ese momento.
func _throw_bag_delayed() -> void:
	await get_tree().create_timer(0.5, false).timeout
	if _dead or _halted or not is_inside_tree() or _state != State.LANDED:
		return
	_throw_bag()


func _throw_bag() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	body.play(&"throw")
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
	body.play(&"descend")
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
	GameFeel.enemy_hit(body)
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


## Hook de limpieza de las oleadas (tigres y bombombunes) que acompañan a la fase 3.
## FEAT-004 lo rellena; aquí queda vacío (sobreescribible) para que el hook exista.
func _clear_adds() -> void:
	pass


func _death_sequence() -> void:
	# serie de explosiones por el cuerpo y una grande al final (como TankBoss._death_sequence)
	var half := Vector2(190.0, 150.0)
	for i in 11:
		var p: Vector2 = global_position + Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		GameFeel.burst(p, Color(1.0, randf_range(0.4, 0.8), 0.15), 26, 360.0, 8.0)
		GameFeel.shake(10.0, 0.25)
		GameFeel.flash(body, Color(2.5, 1.5, 1.0), 0.12)
		AudioManager.play("explosion", -6.0, 0.15, randf_range(0.8, 1.3))
		await get_tree().create_timer(0.22, false).timeout
		if not is_inside_tree():
			return
	GameFeel.enemy_died(global_position, true)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(self, "modulate:a", 0.0, 0.9)
	fade.tween_property(self, "scale", Vector2(1.0, 0.85), 0.9)
	await get_tree().create_timer(0.9, false).timeout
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
