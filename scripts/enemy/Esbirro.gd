class_name Esbirro
extends CharacterBody2D
## Esbirro del Enemigo Calvo: enemigo muy rápido, poquita vida, molesta mucho si te alcanza.

signal died

@export var max_health: int = 2
@export var move_speed: float = 280.0
@export var contact_damage: int = 1
@export var contact_cooldown: float = 0.8
@export var xp_min: int = 1
@export var xp_max: int = 2
@export var sprite_faces_left: bool = true

var health: int
var player: Player = null
var _dead := false
var _can_hit := true
var _ignored_player: Player = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	EnemyBody.setup(self)
	add_to_group("enemy")
	add_to_group("esbirro")
	health = max_health
	if has_node("HealthBar"):
		$HealthBar.visible = false # No hace falta barra para tan poca vida
	sprite.play("walk")

func _physics_process(_delta: float) -> void:
	if _dead:
		return
	_ignore_player_collisions()
	
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
		
	if player == null or player.health <= 0:
		velocity = Vector2.ZERO
	else:
		var to_player: Vector2 = player.global_position - global_position
		velocity = to_player.normalized() * move_speed
		# Volteo del sprite según la dirección
		if absf(velocity.x) > 5.0:
			sprite.flip_h = (velocity.x > 0.0) if sprite_faces_left else (velocity.x < 0.0)
			
	velocity = EnemyBody.with_spacing(self, velocity, 40.0)
	move_and_slide()
	_check_contact()

func _ignore_player_collisions() -> void:
	if player == null or not is_instance_valid(player) or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player

func _check_contact() -> void:
	if not _can_hit or player == null:
		return
	if player.global_position.distance_to(global_position) < 40.0:
		player.take_damage(contact_damage)
		_can_hit = false
		await get_tree().create_timer(contact_cooldown).timeout
		_can_hit = true

func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return
	health -= amount
	if health <= 0:
		_dead = true
		GameFeel.enemy_died(global_position)
		died.emit()
		# El esbirro lo crea el EnemigoCalvo por código, no el WaveManager, así que no está
		# registrado en la oleada y su muerte no llega a ScoreManager por enemy_killed. Le
		# sumamos el puntaje directamente aquí (ScoreManager es autoload y add_kill no hace
		# nada si no hay partida en curso). Esto NO toca el conteo de la oleada ni la puerta.
		ScoreManager.add_kill("esbirro")
		UpgradeManager.drop_xp(self, xp_min, xp_max)
		queue_free()
	else:
		GameFeel.enemy_hit(sprite)

func die_on_wave_end() -> void:
	if _dead:
		return
	_dead = true
	GameFeel.enemy_died(global_position) # Efecto visual de muerte
	queue_free() # Se borra sin dar XP ni drops
