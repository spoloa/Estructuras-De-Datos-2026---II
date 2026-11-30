class_name EsmadAgent
extends CharacterBody2D
## Agente del ESMAD que sale de la tanqueta. Hay dos tipos (se elige en el Inspector con 'role'):
##   SHIELD : se acerca con el escudo y golpea con el bastón cuando lo tiene bajado.
##   GAS    : se mantiene a distancia y lanza granadas de gas (deja una nube que hace daño).
## Los dos alternan entre "escudo arriba" (inmune a TODOS tus ataques, se nota un destello al
## golpearlo) y "escudo abajo" (vulnerable). Hay que aprovechar la ventana de escudo abajo.

signal died

enum Role { SHIELD, GAS }

@export var role: Role = Role.SHIELD
@export var max_health: int = 14
@export var move_speed: float = 120.0
## Segundos con el escudo arriba (inmune) y abajo (vulnerable). El ciclo arranca en un punto al azar.
@export var shield_up_time: float = 2.4
@export var shield_down_time: float = 2.2
## XP que suelta al morir.
@export var xp_min: int = 3
@export var xp_max: int = 5

@export_group("Bastón (SHIELD)")
@export var melee_range: float = 120.0
@export var melee_damage: int = 1
@export var melee_windup: float = 0.35
@export var melee_cooldown: float = 1.1

@export_group("Lanzagás (GAS)")
## Distancia a la que prefiere quedarse del jugador.
@export var preferred_distance: float = 520.0
@export var grenade_speed: float = 520.0
@export var cloud_radius: float = 150.0
@export var cloud_time: float = 5.0
## Segundos de espera entre una granada y la siguiente.
@export var grenade_cooldown: float = 3.4

const HURT_FLASH := Color(3.0, 3.0, 3.0)
const BLOCK_SPARK := Color(0.85, 0.96, 1.0)

var health: int
var player: Player = null
var shield_up: bool = false
var _dead: bool = false
var _busy: bool = false          # atacando: no se mueve
var _shield_timer: float = 0.0
var _attack_cooldown: float = 0.6
var _last_block_msec: int = 0
var _strafe_dir: float = 1.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
	GasCloud.prepare(cloud_radius)   # hornea la textura del gas ahora (no en medio del combate)
	add_to_group("enemy")
	health = max_health
	sprite.sprite_frames = EsmadSprites.agent_shield() if role == Role.SHIELD else EsmadSprites.agent_gas()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.play(&"walk")
	EnemyHealthBar.style(health_bar)
	health_bar.max_value = max_health
	health_bar.value = health
	# El ciclo del escudo arranca en un punto al azar para que no suban todos a la vez.
	shield_up = randf() < 0.5
	_shield_timer = randf_range(0.4, shield_up_time if shield_up else shield_down_time)
	_apply_shield_visual(false)
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0
	_attack_cooldown = randf_range(0.6, 1.4)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player == null or player.health <= 0:
		velocity = Vector2.ZERO
		return
	_update_shield(delta)
	_attack_cooldown -= delta
	if _busy:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if role == Role.SHIELD:
		_think_shield()
	else:
		_think_gas()
	move_and_slide()


# ------------------------------------------------------------------ escudo

func _update_shield(delta: float) -> void:
	_shield_timer -= delta
	if _shield_timer > 0.0:
		return
	# El gasero no cambia de escudo en pleno disparo (se espera a que termine).
	if _busy:
		_shield_timer = 0.1
		return
	shield_up = not shield_up
	_shield_timer = shield_up_time if shield_up else shield_down_time
	_apply_shield_visual(true)


func _apply_shield_visual(animate: bool) -> void:
	if _busy:
		return
	if shield_up:
		sprite.flip_h = false
	sprite.play(&"guard" if shield_up else &"walk")
	if animate and shield_up:
		# destello al subir el escudo + pequeño "golpe" de tamaño
		GameFeel.flash(sprite, Color(1.6, 1.8, 2.0), 0.18)
		var tween := create_tween()
		sprite.scale = Vector2(3.35, 3.35)
		tween.tween_property(sprite, "scale", Vector2(3.0, 3.0), 0.14)


# ------------------------------------------------------------------ comportamientos

func _think_shield() -> void:
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	# Con el escudo arriba avanza lento (empuja); con el escudo abajo corre y ataca.
	var speed: float = move_speed * (0.55 if shield_up else 1.0)
	if dist > melee_range * 0.7:
		velocity = to_player.normalized() * speed
	else:
		velocity = Vector2.ZERO
	if not shield_up and _attack_cooldown <= 0.0 and dist <= melee_range:
		_swing_baton()


func _swing_baton() -> void:
	_busy = true
	_attack_cooldown = melee_cooldown
	sprite.play(&"attack")
	sprite.frame = 0
	await get_tree().create_timer(melee_windup, false).timeout
	if _dead or not is_inside_tree():
		return
	AudioManager.play("swing", -6.0, 0.1, 0.8)
	if is_instance_valid(player) and global_position.distance_to(player.global_position) <= melee_range + 30.0:
		player.take_damage(melee_damage)
	await get_tree().create_timer(0.3, false).timeout
	if _dead or not is_inside_tree():
		return
	_busy = false
	_apply_shield_visual(false)


func _think_gas() -> void:
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	if dist > preferred_distance + 80.0:
		velocity = to_player.normalized() * move_speed
	elif dist < preferred_distance - 120.0:
		velocity = -to_player.normalized() * move_speed
	else:
		# a la distancia correcta: se mueve de lado despacio para no ser un blanco fácil
		velocity = to_player.normalized().rotated(PI * 0.5) * _strafe_dir * move_speed * 0.5
	# el lanzagás apunta hacia el jugador; con el escudo arriba no se voltea (el texto saldría al revés)
	sprite.flip_h = to_player.x < 0.0 and not shield_up
	if not shield_up and _attack_cooldown <= 0.0:
		_fire_grenade()


func _fire_grenade() -> void:
	_busy = true
	_attack_cooldown = grenade_cooldown
	sprite.play(&"fire")
	sprite.frame = 0
	await get_tree().create_timer(0.45, false).timeout    # apunta
	if _dead or not is_inside_tree():
		return
	sprite.frame = 1
	# Apunta un poco por delante de donde va el jugador: obliga a moverse.
	var target: Vector2 = player.global_position if is_instance_valid(player) else global_position
	if is_instance_valid(player):
		target += player.velocity * 0.45
	var grenade := GasGrenade.new()
	get_tree().current_scene.add_child(grenade)
	var muzzle: Vector2 = global_position + Vector2((60.0 if not sprite.flip_h else -60.0), -20.0)
	grenade.launch(muzzle, target, grenade_speed, cloud_radius, cloud_time)
	AudioManager.play("shoot", -7.0, 0.1, 0.55)
	GameFeel.burst(muzzle, Color(0.95, 0.95, 0.95), 8, 120.0, 5.0)
	await get_tree().create_timer(0.45, false).timeout
	if _dead or not is_inside_tree():
		return
	_busy = false
	# Después de disparar sube el escudo un rato (recarga cubierto).
	shield_up = true
	_shield_timer = shield_up_time
	_apply_shield_visual(true)


# ------------------------------------------------------------------ daño

func take_damage(amount: int) -> void:
	if _dead:
		return
	if shield_up:
		_block(amount)
		return
	health -= amount
	health_bar.value = health
	if health <= 0:
		_die()
	else:
		GameFeel.enemy_hit(sprite)


## El escudo detiene el ataque: chispas y un "clang" (con un mínimo entre sonidos para que no sature).
func _block(_amount: int) -> void:
	GameFeel.burst(global_position + Vector2(0, -10), BLOCK_SPARK, 5, 160.0, 4.0)
	GameFeel.flash(sprite, Color(1.5, 1.7, 1.9), 0.08)
	var now: int = Time.get_ticks_msec()
	if now - _last_block_msec > 110:
		_last_block_msec = now
		AudioManager.play("hit", -9.0, 0.05, 1.9)


func _die() -> void:
	_dead = true
	GameFeel.enemy_died(global_position)
	died.emit()
	UpgradeManager.drop_xp(self, xp_min, xp_max)
	ItemDrop.try_drop(self)
	queue_free()
