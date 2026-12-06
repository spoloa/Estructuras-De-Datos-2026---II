class_name Enemy
extends CharacterBody2D

signal died

@export var max_health: int = 100
@export var bullet_scene: PackedScene      # arrastra Bullet.tscn
@export var weapon: WeaponData             # arrastra el recurso de la escopeta
@export var aim_delay: float = 0.4         # pausa antes de disparar (aviso al jugador)
@export var move_speed: float = 100.0
## Distancia a la que se detiene para disparar (no se pega al jugador).
@export var stop_distance: float = 180.0
@export var chase_forever: bool = true
## XP que suelta al morir: un número al azar entre xp_min y xp_max (los tiradores dan más que los perseguidores).
@export var xp_min: int = 3
@export var xp_max: int = 6

var health: int
var _dead := false  # true en cuanto muere (evita morir dos veces)
var player: Player = null
var can_shoot := true
var _aiming := false

@onready var health_bar: ProgressBar = $HealthBar
@onready var ray: RayCast2D = $RayCast2D
@onready var muzzle: Marker2D = $Muzzle
@onready var cooldown: Timer = $ShootCooldown


func _ready() -> void:
	EnemyBody.setup(self)
	add_to_group("enemy")
	health = max_health
	EnemyHealthBar.style(health_bar)
	health_bar.max_value = max_health
	health_bar.value = health
	$DetectionArea.body_entered.connect(_on_body_entered)
	$DetectionArea.body_exited.connect(_on_body_exited)
	cooldown.timeout.connect(func(): can_shoot = true)
	if weapon:
		cooldown.wait_time = 1.0 / weapon.fire_rate


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body


func _on_body_exited(body: Node2D) -> void:
	if body == player and not chase_forever:
		player = null


func _physics_process(_delta: float) -> void:
	if player == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if _aiming:
		velocity = Vector2.ZERO
	else:
		var to_player := player.global_position - global_position
		if to_player.length() > stop_distance:
			velocity = to_player.normalized() * move_speed
		else:
			velocity = Vector2.ZERO
	velocity = EnemyBody.with_spacing(self, velocity)
	move_and_slide()

	if can_shoot and not _aiming and _can_see_player():
		_shoot_at_player()

func _can_see_player() -> bool:
	ray.target_position = ray.to_local(player.global_position)
	ray.force_raycast_update()
	return ray.is_colliding() and ray.get_collider() == player


func _shoot_at_player() -> void:
	if weapon == null or bullet_scene == null:
		push_warning("Enemy: falta asignar Weapon o Bullet Scene")
		return
	can_shoot = false
	_aiming = true 
	var target := player.global_position
	await get_tree().create_timer(aim_delay).timeout
	_aiming = false
	if not is_inside_tree():
		return
	cooldown.start()
	AudioManager.play("shoot", -12.0, 0.1, 0.7)
	var base_dir := (target - muzzle.global_position).normalized()
	for i in weapon.bullets_per_shot:
		var angle := deg_to_rad(randf_range(-weapon.spread_degrees, weapon.spread_degrees))
		var bullet: EnemyBullet = bullet_scene.instantiate()
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = muzzle.global_position
		bullet.setup(base_dir.rotated(angle), weapon.bullet_speed, weapon.damage, weapon.bullet_lifetime)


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
		GameFeel.enemy_hit($AnimatedSprite2D)
