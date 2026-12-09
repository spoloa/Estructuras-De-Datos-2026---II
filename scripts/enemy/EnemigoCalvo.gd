class_name EnemigoCalvo
extends CharacterBody2D
## Enemigo Calvo: mini-tanque lento que cada cierto tiempo invoca un enjambre de esbirros.
## Si lo dejas vivo mucho tiempo, el mapa se llena de enemigos pequeños.

signal died

enum State { WALK, SPAWN, RECOVER }

@export var max_health: int = 90
@export var move_speed: float = 90.0  # antes 65: sigue siendo mini-tanque lento, solo algo mas agil
@export var contact_damage: int = 1
@export var contact_cooldown: float = 1.2
@export var xp_min: int = 12
@export var xp_max: int = 18
## Cada cuánto tiempo invoca (segundos entre invocaciones).
@export var spawn_interval: float = 7.0
## Cuántos esbirros salen por invocación.
@export var spawn_count: int = 4
## Escena del esbirro que invoca (arrástrala en el Inspector).
@export var swarm_scene: PackedScene
## A qué distancia del jugador se detiene para invocar.
@export var spawn_distance: float = 280.0

var health: int
var player: Player = null
var _dead := false
var _state: State = State.WALK
var _state_time: float = 0.0
var _spawn_cooldown: float = 3.0
var _can_hit := true
var _ignored_player: Player = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	EnemyBody.setup(self)
	add_to_group("enemy")
	health = max_health
	EnemyHealthBar.style(health_bar)
	health_bar.max_value = max_health
	health_bar.value = health
	$DetectionArea.body_entered.connect(_on_body_entered)
	sprite.play("walk")

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_state_time += delta
	_spawn_cooldown = maxf(0.0, _spawn_cooldown - delta)
	_ignore_player_collisions()

	match _state:
		State.WALK:
			_do_walk(delta)
		State.SPAWN:
			_do_spawn()
		State.RECOVER:
			velocity = Vector2.ZERO
			if _state_time >= 1.0:
				_set_state(State.WALK)

	velocity = EnemyBody.with_spacing(self, velocity, 80.0)
	move_and_slide()
	_check_contact()

func _ignore_player_collisions() -> void:
	if player == null or not is_instance_valid(player) or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player

func _do_walk(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	
	if dist > spawn_distance:
		velocity = to_player.normalized() * move_speed
	else:
		velocity = Vector2.ZERO
		if _spawn_cooldown <= 0.0:
			_set_state(State.SPAWN)
			
	# Se voltea hacia donde está el jugador
	sprite.flip_h = to_player.x < 0.0

func _set_state(new_state: State) -> void:
	_state = new_state
	_state_time = 0.0
	match new_state:
		State.WALK:
			sprite.play("walk")
			sprite.self_modulate = Color.WHITE
		State.SPAWN:
			sprite.play("spawn") # O "attack", depende de cómo llames la animación
			AudioManager.play("swing", -4.0, 0.1, 0.7)
			_spawn_warning()
		State.RECOVER:
			sprite.play("walk")
			sprite.self_modulate = Color(0.8, 0.8, 0.8) # Se ve más cansado

## Aviso visual antes de invocar (destello + temblor).
func _spawn_warning() -> void:
	var tween := create_tween()
	sprite.self_modulate = Color(1.6, 1.2, 0.3)
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.5)
	sprite.position.x = sin(_state_time * 60.0) * 3.0

## Lanza a los esbirros después de un pequeño aviso.
func _do_spawn() -> void:
	velocity = Vector2.ZERO
	sprite.position.x = sin(_state_time * 60.0) * 3.0
	
	# A los 0.8s de empezar, suelta el enjambre.
	if _state_time >= 1.5 and _state_time < 1.6:
		_do_summon()
		
	if _state_time >= 3.0:
		sprite.position.x = 0.0
		_spawn_cooldown = spawn_interval
		_set_state(State.RECOVER)

func _do_summon() -> void:
	if swarm_scene == null:
		push_warning("EnemigoCalvo: falta swarm_scene")
		return
	
	for i in spawn_count:
		var swarm: Node2D = swarm_scene.instantiate()
		get_tree().current_scene.add_child(swarm)
		
		# Los esbirros salen en un círculo alrededor del enemigo.
		var angle: float = (TAU / spawn_count) * i
		var offset := Vector2.RIGHT.rotated(angle) * 60.0
		swarm.global_position = global_position + offset
		swarm.player = player
	
	GameFeel.burst(global_position, Color(1.0, 0.85, 0.2), 20, 280.0, 6.0)
	AudioManager.play("explosion", -8.0, 0.1, 1.5)

func _check_contact() -> void:
	if not _can_hit or _state != State.WALK:
		return
	if player != null and player.global_position.distance_to(global_position) < 70.0:
		player.take_damage(contact_damage)
		_can_hit = false
		await get_tree().create_timer(contact_cooldown).timeout
		_can_hit = true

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
