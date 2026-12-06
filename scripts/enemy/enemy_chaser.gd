class_name EnemyChaser
extends CharacterBody2D

signal died

@export var max_health: int = 6
@export var move_speed: float = 140.0
@export var contact_damage: int = 1
## Segundos entre un golpe y el siguiente.
@export var contact_cooldown: float = 1.0
## Si el dibujo original del sprite mira a la IZQUIERDA, déjalo en true.
## Si mira a la DERECHA, ponlo en false.
@export var sprite_faces_left: bool = true
## XP que suelta al morir: un número al azar entre xp_min y xp_max.
@export var xp_min: int = 2
@export var xp_max: int = 4

var health: int
var _dead := false  # true en cuanto muere (evita morir dos veces)
var player: Player = null
var _can_hit := true
## Jugador con el que ya se ignoran las colisiones físicas (ver _ignore_player_collisions).
var _ignored_player: Player = null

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


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body   # una vez que te ve, te persigue siempre


## El enemigo y el jugador se atraviesan: el daño se hace con el ContactArea, no empujándose.
## Sin esto, los dos cuerpos se empujaban entre sí y el enemigo se quedaba "pegado" al personaje,
## moviéndose con él (igual que le pasaba al tigre).
func _ignore_player_collisions() -> void:
	if player == null or not is_instance_valid(player) or player == _ignored_player:
		return
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	_ignored_player = player


func _physics_process(_delta: float) -> void:
	_ignore_player_collisions()
	if player == null:
		velocity = Vector2.ZERO
	else:
		# Calculamos la distancia al jugador
		var dist = global_position.distance_to(player.global_position)
		
		# Si está lejos, lo persigue. Si está muy cerca (ej. 35 píxeles), se detiene
		# para no empujar al jugador y causar el efecto "pegajoso".
		if dist > 35.0:
			velocity = (player.global_position - global_position).normalized() * move_speed
		else:
			velocity = Vector2.ZERO
			
		_update_facing()
	velocity = EnemyBody.with_spacing(self, velocity)
	move_and_slide()
	_check_contact()


## Voltea el sprite según el lado hacia el que se mueve.
## La zona muerta evita que parpadee cuando se mueve casi en vertical.
func _update_facing() -> void:
	if absf(velocity.x) <= 5.0:
		return
	var moving_right := velocity.x > 0
	# Si el dibujo mira a la izquierda, hay que voltearlo al ir a la derecha (y viceversa).
	sprite.flip_h = moving_right if sprite_faces_left else not moving_right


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


func take_damage(amount: int,  _pierce_shield: bool = false) -> void:
	if _dead:
		return  # ya murió: queue_free() no borra al instante, así que sin esto
		# varios golpes en el mismo frame emitirían 'died' y soltarían ítems varias veces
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
