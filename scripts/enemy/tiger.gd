class_name Tiger
extends CharacterBody2D
## Tigre: persigue al jugador y, cuando está a distancia de salto, se agacha
## (aviso), salta hacia donde estaba el jugador en ese instante y aplasta al caer.
##
## Cómo esquivarlo: el destino del salto se FIJA al despegar. Mientras el tigre está en el
## aire hay que moverse (o hacer dash) fuera del círculo rojo que marca dónde aterrizará.
## En el aire las armas normales no le hacen daño (take_damage ignora el golpe durante
## el salto), pero SÍ sigue siendo detectable: un tiro certero del sniper mejorado
## (pierce_shield) lo derriba aunque esté saltando. Al caer hace daño en área; luego
## queda cansado un momento (es la ventana para atacarlo).

signal died

enum State { CHASE, WINDUP, LEAP, LAND, RECOVER }

@export var max_health: int = 30
## Velocidad al perseguir (el jugador va a 300; el perseguidor a 225).
@export var move_speed: float = 210.0
@export var contact_damage: int = 1
@export var contact_cooldown: float = 1.0
## Daño del aplastón (solo si el jugador está dentro del radio al aterrizar).
@export var land_damage: int = 2
@export var land_radius: float = 150.0
## Distancia al jugador a la que empieza a prepararse para saltar.
@export var leap_trigger_distance: float = 400.0
## Distancia máxima que puede recorrer en un salto.
@export var leap_max_distance: float = 480.0
@export var windup_time: float = 0.45
@export var leap_time: float = 0.55
@export var recover_time: float = 0.6
## Espera mínima entre un salto y el siguiente.
@export var leap_cooldown: float = 1.2
## Altura visual del salto (píxeles).
@export var leap_height: float = 150.0
@export var sprite_faces_left: bool = false
@export var xp_min: int = 5
@export var xp_max: int = 8

var health: int
var player: Player = null
var _dead := false
var _state: State = State.CHASE
var _state_time := 0.0
var _cooldown := 1.0
## Tiempo restante sin poder hacer daño por contacto (evita sumar el golpe de contacto al aplastón).
var _contact_lock := 0.0
var _can_hit := true
## Jugador con el que ya se ignoran las colisiones físicas (no se empujan entre sí).
var _ignored_player: Player = null
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
## El sprite se dibuja desplazado hacia arriba para que el punto de origen del tigre (el centro
## de su cuerpo y del área de daño) quede en el suelo, justo donde está el círculo rojo.
const SPRITE_REST_Y := -28.0
const SHADOW_Y := 22.0
var _marker: LandingMarker = null
var _shadow: Polygon2D = null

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
	_build_shadow()
	sprite.position = Vector2(0, SPRITE_REST_Y)
	sprite.play("walk")


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body


func _build_shadow() -> void:
	_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 46.0, sin(a) * 12.0))
	_shadow.polygon = pts
	_shadow.color = Color(0, 0, 0, 0.35)
	_shadow.position = Vector2(0, SHADOW_Y)
	_shadow.show_behind_parent = true
	add_child(_shadow)


func _physics_process(delta: float) -> void:
	if _dead:
		return   # queue_free() es diferido: si murió a media altura, no reanudar el salto
	_state_time += delta
	_contact_lock = maxf(0.0, _contact_lock - delta)
	_ignore_player_collisions()
	_cooldown = maxf(0.0, _cooldown - delta)
	match _state:
		State.CHASE:
			_do_chase()
		State.WINDUP:
			_do_windup()
		State.LEAP:
			_do_leap(delta)
		State.LAND:
			if _state_time >= 0.25:
				_set_state(State.RECOVER)
		State.RECOVER:
			velocity = Vector2.ZERO
			if _state_time >= recover_time:
				_set_state(State.CHASE)
	if _state != State.LEAP:
		velocity = EnemyBody.with_spacing(self, velocity, 80.0)
		move_and_slide()
		_check_contact()


## El tigre y el jugador se atraviesan: el daño se hace con áreas, no empujándose.
## Sin esto, al aterrizar encima del jugador los cuerpos se empujaban y el tigre
## se quedaba "pegado" al movimiento del personaje.
func _ignore_player_collisions() -> void:
	if player == null or not is_instance_valid(player) or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player


# ---------------------------------------------------------------- estados

func _set_state(new_state: State) -> void:
	_state = new_state
	_state_time = 0.0
	match new_state:
		State.CHASE:
			sprite.self_modulate = Color.WHITE
			sprite.play("walk")
			_contact_lock = maxf(_contact_lock, 0.5)   # margen para alejarse tras el descanso
		State.WINDUP:
			sprite.play("crouch")
			AudioManager.play("swing", -6.0, 0.05, 0.6)
		State.LEAP:
			sprite.play("leap")
			sprite.pause()   # el cuadro se elige según la altura (subiendo / cayendo)
		State.LAND:
			sprite.play("land")
		State.RECOVER:
			sprite.self_modulate = Color(0.8, 0.8, 1.0)   # cansado


func _do_chase() -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return
	var to_player: Vector2 = player.global_position - global_position
	velocity = to_player.normalized() * move_speed
	_face(to_player.x)
	if _cooldown <= 0.0 and to_player.length() <= leap_trigger_distance:
		velocity = Vector2.ZERO
		_set_state(State.WINDUP)


func _do_windup() -> void:
	velocity = Vector2.ZERO
	if player != null and is_instance_valid(player):
		_face(player.global_position.x - global_position.x)
	# El cuerpo tiembla y se pone rojo: "¡va a saltar!"
	var k: float = _state_time / windup_time
	sprite.self_modulate = Color(1.0, 1.0 - 0.5 * k, 1.0 - 0.5 * k)
	sprite.position.x = sin(_state_time * 60.0) * 2.0 * k
	if _state_time >= windup_time:
		sprite.position.x = 0.0
		_start_leap()


func _start_leap() -> void:
	_leap_from = global_position
	var target: Vector2 = _leap_from + Vector2(leap_max_distance * 0.5, 0)
	if player != null and is_instance_valid(player):
		target = player.global_position   # se fija AHORA: si el jugador se mueve, falla
	var d: Vector2 = target - _leap_from
	if d.length() > leap_max_distance:
		target = _leap_from + d.normalized() * leap_max_distance
	_leap_to = target
	sprite.self_modulate = Color.WHITE
	# El tigre sigue en su capa normal (2) durante el salto: así las balas lo detectan
	# en el aire. take_damage ignora todo golpe que no sea pierce_shield mientras
	# _state == LEAP, de modo que las armas normales siguen sin dañarlo al saltar;
	# solo el tiro certero del sniper mejorado lo derriba a media altura.
	collision_layer = 2
	_marker = LandingMarker.new()
	_marker.top_level = true
	_marker.radius = land_radius
	_marker.duration = leap_time
	add_child(_marker)
	_marker.global_position = _leap_to
	AudioManager.play("swing", 0.0, 0.05, 0.5)
	_set_state(State.LEAP)


func _do_leap(_delta: float) -> void:
	var t: float = clampf(_state_time / leap_time, 0.0, 1.0)
	global_position = _leap_from.lerp(_leap_to, t)
	var h: float = sin(t * PI) * leap_height
	sprite.position.y = SPRITE_REST_Y - h
	sprite.scale = Vector2(2, 2) * (1.0 + 0.15 * sin(t * PI))
	sprite.frame = 0 if t < 0.5 else 1
	var s: float = 1.0 - 0.45 * sin(t * PI)
	_shadow.scale = Vector2(s, s)
	_shadow.position.y = SHADOW_Y   # el origen ya está en el suelo: la sombra no sube ni baja
	if t >= 1.0:
		_land()


func _land() -> void:
	sprite.position.y = SPRITE_REST_Y
	sprite.scale = Vector2(2, 2)
	_shadow.scale = Vector2.ONE
	_shadow.position.y = SHADOW_Y
	collision_layer = 2
	if _marker != null:
		_marker.queue_free()
		_marker = null
	# Aplastón en área: círculo centrado en el punto de aterrizaje (el mismo del círculo rojo).
	# Es un único golpe; el contacto queda bloqueado un rato para que no se sume (antes: 2+1 = 3).
	global_position = _leap_to
	_contact_lock = contact_cooldown
	if player != null and is_instance_valid(player):
		if player.global_position.distance_to(_leap_to) <= land_radius:
			player.take_damage(land_damage)
	AudioManager.play("explosion", -4.0, 0.08, 0.8)
	GameFeel.shake(16.0, 0.6)   # el gran temblor ahora ocurre al caer al suelo
	GameFeel.burst(_leap_to, Color(0.75, 0.65, 0.5), 22, 300.0, 6.0)
	var ring := Shockwave.new()
	ring.radius = land_radius
	get_tree().current_scene.add_child(ring)
	ring.global_position = _leap_to
	_cooldown = leap_cooldown
	_set_state(State.LAND)


func _face(dx: float) -> void:
	if absf(dx) <= 5.0:
		return
	var right: bool = dx > 0.0
	sprite.flip_h = right if sprite_faces_left else not right


func _check_contact() -> void:
	# Solo hace daño por contacto mientras persigue: aplastón y descanso no suman golpes.
	if not _can_hit or _contact_lock > 0.0 or _state != State.CHASE:
		return
	for body in contact_area.get_overlapping_bodies():
		if body is Player:
			body.take_damage(contact_damage)
			_can_hit = false
			await get_tree().create_timer(contact_cooldown).timeout
			_can_hit = true
			return

func take_damage(amount: int, pierce_shield: bool = false) -> void:
	if _dead:
		return
	# En el aire es intocable... salvo un tiro "certero" del sniper mejorado
	# (pierce_shield), que lo derriba aunque esté saltando.
	if _state == State.LEAP and not pierce_shield:
		return
	health -= amount
	health_bar.value = health
	if health <= 0:
		_dead = true
		if _marker != null:
			_marker.queue_free()
			_marker = null   # evita que _land() lo libere de nuevo si muere a media altura
		GameFeel.enemy_died(global_position)   # muerte normal: el temblor fuerte es al aterrizar
		died.emit()
		UpgradeManager.drop_xp(self, xp_min, xp_max)
		ItemDrop.try_drop(self)
		queue_free()
	else:
		GameFeel.enemy_hit(sprite)


# ---------------------------------------------------------------- dibujos auxiliares

## Círculo rojo en el suelo que marca dónde va a aterrizar (se llena con el tiempo).
class LandingMarker extends Node2D:
	var radius: float = 80.0
	var duration: float = 0.7
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var k: float = clampf(_t / duration, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(_t * 24.0)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.1, 0.05, 0.10 + 0.18 * k))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.25, 0.1, 0.6 + 0.4 * pulse), 3.0)
		draw_circle(Vector2.ZERO, radius * k, Color(1.0, 0.2, 0.1, 0.25))


## Onda de polvo que se expande al aterrizar.
class Shockwave extends Node2D:
	var radius: float = 80.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.35:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k: float = _t / 0.35
		draw_arc(Vector2.ZERO, radius * (0.5 + k), 0.0, TAU, 48, Color(1, 0.85, 0.6, 1.0 - k), 5.0 * (1.0 - k) + 1.0)
