class_name Gasolinero
extends CharacterBody2D
## Gasolinero: se mantiene a distancia y, cada cierto tiempo, riega gasolina de su bidón en una línea
## semigruesa hacia donde estás (GasLine). Mientras riega se queda quieto; la línea parpadea en rojo
## (aviso) y luego la prende: el fuego recorre la línea y quema a quien esté encima. Hay que salirse
## de la línea antes de que se encienda. Si lo matas mientras riega, la gasolina no se prende.
##
## Molde: scripts/enemy/enemy_chaser.gd (misma vida/XP/muerte). Todo se arma por código.

signal died

enum State { MOVE, POUR, WAIT }

const SHEET: Texture2D = preload("res://animations/Gasolinero/gasolinero_sheet.png")
const FRAME: int = 1792

## Vida: 26. El gasolinero es un enemigo de rango que se mantiene lejos, así que aguanta más que
## el perseguidor (20) sin acercarse al nivel del mini-jefe calvo (90). 14 era muy poca para lo
## difícil que es acorralarlo.
@export var max_health: int = 26
@export var move_speed: float = 150.0
## Distancia a la que le gusta quedarse del jugador: se acerca si está más lejos y se aleja si está más cerca.
## Distancia preferida (near/far). Se sube junto con line_length para que su banda preferida quede
## DENTRO del nuevo rango de ataque (la condición de disparo es dist <= line_length + 60).
## Antes: near 300 / far 520. Ahora 480 / 760 para que ataque desde más lejos sin dejar de acercarse.
@export var near_distance: float = 480.0
@export var far_distance: float = 760.0
## Largo máximo de la línea de gasolina (px) y alcance al que se anima a regarla.
## Frente gasolinero: mucho más alcance de fuego (antes 620 -> 1000). far_distance (760) queda bien
## dentro de line_length + 60 = 1060, así que riega desde su distancia preferida.
@export var line_length: float = 1000.0
@export var line_width: float = 46.0
## Segundos que tarda en regar la línea, y que espera antes de prenderla.
## Frente gasolinero: telegrafía mínima pero mucho más rápida (antes pour 1.1 / ignite 0.55).
@export var pour_time: float = 0.7
@export var ignite_delay: float = 0.35
## Segundos que arde la línea y daño por tic (cada 0,35 s) mientras estés encima.
## Daño por tic sube 2 -> 3 porque ahora ataca mucho más seguido y la línea es más larga de esquivar.
@export var burn_time: float = 1.4
@export var fire_damage: int = 3
## Segundos entre un ataque y el siguiente.
## Frente gasolinero: ataca MUCHO más seguido (antes 4.5 -> 2.2).
@export var attack_cooldown: float = 2.2
@export var xp_min: int = 3
@export var xp_max: int = 5

var health: int
var player: Player = null
var _dead: bool = false
var _state: State = State.MOVE
var _state_left: float = 0.0
var _cooldown_left: float = 2.0   # el primer ataque tarda un poco
var _ignored_player: Player = null
## Tiempo (s) que lleva listo para atacar pero SIN poder hacerlo (sin línea de visión o en la
## banda media). Si pasa de _reposition_after deja de quedarse quieto y se mueve para recolocarse
## y recuperar la visión, así nunca se queda "pensando" congelado.
var _blocked_time: float = 0.0
## Sentido del strafe lateral mientras busca línea de visión (alterna para no quedar pegado).
var _strafe_sign: float = 1.0
const _REPOSITION_AFTER: float = 0.6

var sprite: AnimatedSprite2D
var health_bar: ProgressBar


func _ready() -> void:
	collision_layer = 2
	collision_mask = 7
	_build_nodes()
	EnemyBody.setup(self)
	add_to_group("enemy")
	health = max_health
	EnemyHealthBar.style(health_bar)
	health_bar.max_value = max_health
	health_bar.value = health


func _build_nodes() -> void:
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 9.0)
	for i in 9:
		var at := AtlasTexture.new()
		at.atlas = SHEET
		at.region = Rect2((i % 3) * FRAME, (i / 3) * FRAME, FRAME, FRAME)
		frames.add_frame("default", at)
	frames.add_animation("idle")
	frames.add_frame("idle", frames.get_frame_texture("default", 0))
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.scale = Vector2(0.1075, 0.0965)
	sprite.position = Vector2(-3.5, 4.0)
	sprite.play("default")
	add_child(sprite)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(37.0, 82.0)
	col.shape = shape
	col.position = Vector2(0.0, 6.0)
	add_child(col)
	health_bar = ProgressBar.new()
	health_bar.offset_top = -82.0
	health_bar.offset_bottom = -70.0
	add_child(health_bar)


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
		velocity = Vector2.ZERO
		return
	_ignore_player_collisions()
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	match _state:
		State.MOVE:
			var in_range: bool = dist <= line_length + 60.0
			var can_see: bool = _can_see_player()
			var ready: bool = _cooldown_left <= 0.0
			# Puede regar: en rango, con cooldown listo y con línea de visión.
			if ready and in_range and can_see:
				_blocked_time = 0.0
				_start_pour(to_player)
			else:
				# Movimiento preferido por distancia: se acerca si está lejos, se aleja si está
				# demasiado cerca. En la banda media se quedaría quieto, PERO solo si no está
				# esperando para atacar; si lleva rato listo sin poder regar (sin visión), se
				# reposiciona en vez de congelarse "pensando".
				var dir: Vector2 = to_player.normalized()
				if dist > far_distance:
					velocity = dir * move_speed
					_blocked_time = 0.0
				elif dist < near_distance:
					velocity = -dir * move_speed * 0.8
					_blocked_time = 0.0
				else:
					# Banda media (dentro del rango de ataque). Si no puede atacar porque le falta
					# la visión, acumula tiempo bloqueado y se mueve para recuperarla.
					var waiting_to_attack: bool = ready and in_range and not can_see
					if waiting_to_attack:
						_blocked_time += delta
					else:
						_blocked_time = maxf(0.0, _blocked_time - delta)
					if _blocked_time >= _REPOSITION_AFTER:
						# Strafe lateral + leve acercamiento para rodear la pared y recuperar la
						# línea de visión hacia el jugador.
						var side: Vector2 = Vector2(-dir.y, dir.x) * _strafe_sign
						velocity = (side * 0.85 + dir * 0.35).normalized() * move_speed
						# Alterna el sentido cada cierto tiempo para no empotrarse contra algo.
						if fmod(_blocked_time, 1.2) < delta:
							_strafe_sign = -_strafe_sign
					else:
						velocity = Vector2.ZERO
		State.POUR, State.WAIT:
			velocity = Vector2.ZERO   # quieto mientras riega y prende
			_state_left -= delta
			if _state_left <= 0.0:
				_state = State.MOVE
				_cooldown_left = attack_cooldown
	if absf(to_player.x) > 5.0:
		sprite.flip_h = to_player.x < 0.0
	if velocity == Vector2.ZERO:
		if sprite.animation != "idle":
			sprite.play("idle")
	elif sprite.animation != "default":
		sprite.play("default")
	velocity = EnemyBody.with_spacing(self, velocity)
	move_and_slide()


func _ignore_player_collisions() -> void:
	if player == null or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player


## ¿Hay línea de visión limpia hasta el jugador? Solo le importan las PAREDES/edificios (capa 1);
## ignora su propio cuerpo y el del jugador con 'exclude' para que el rayo no choque consigo mismo
## ni con el jugador y devuelva un falso "sin visión".
func _can_see_player() -> bool:
	var space := get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(global_position, player.global_position)
	ray.collision_mask = 1
	ray.exclude = [get_rid(), player.get_rid()]
	return space.intersect_ray(ray).is_empty()


## Empieza a regar la gasolina hacia donde está el jugador AHORA (la línea queda fija: se puede esquivar).
func _start_pour(to_player: Vector2) -> void:
	_state = State.POUR
	_state_left = pour_time + ignite_delay
	var dir: Vector2 = to_player.normalized()
	var origin: Vector2 = global_position + dir * 30.0
	# La línea llega hasta line_length (recortada solo por paredes en GasLine._clip_to_walls). Antes se
	# acortaba a la distancia del jugador + 120, lo que dejaba la línea larga a medias; ahora rebasa
	# al jugador un buen margen (+320) para que la gasolina lo alcance incluso si retrocede, sin pasar
	# nunca del máximo line_length.
	var reach: float = minf(line_length, to_player.length() + 320.0)
	GasLine.spawn(get_parent(), origin, dir, reach, line_width, pour_time, ignite_delay, burn_time, fire_damage, self)
	AudioManager.play("swing", -8.0, 0.2, 0.6)


func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return
	health -= amount
	health_bar.value = health
	if health <= 0:
		_dead = true
		GameFeel.enemy_died(global_position)
		died.emit()
		UpgradeManager.drop_xp(self, xp_min, xp_max)
		ItemDrop.try_drop(self)
		queue_free()
	else:
		GameFeel.enemy_hit(sprite)
