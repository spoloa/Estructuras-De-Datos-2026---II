class_name EsirfAgent
extends CharacterBody2D
## Agente del ESIRF que sale de la tanqueta. Hay dos tipos (se elige en el Inspector con 'role'):
##   SHIELD : se acerca con el escudo y golpea con el bastón cuando lo tiene bajado.
##   GAS    : se mantiene a distancia y lanza granadas de gas (deja una nube que hace daño).
## Los dos alternan entre "escudo arriba" (inmune a TODOS tus ataques, se nota un destello al
## golpearlo) y "escudo abajo" (vulnerable). Hay que aprovechar la ventana de escudo abajo.

signal died

enum Role { SHIELD, GAS }

@export var role: Role = Role.SHIELD
## Frente dificultad: agentes de la fase 1 un poco más duros (antes 14 -> 18 de vida).
@export var max_health: int = 18
@export var move_speed: float = 120.0
## Segundos con el escudo arriba (inmune) y abajo (vulnerable). El ciclo arranca en un punto al azar.
## Frente dificultad: aguantan el escudo un pelín más (2.4 -> 2.7) y la ventana vulnerable es más
## corta (2.2 -> 1.9), así que hay que afinar más el momento de dispararles.
@export var shield_up_time: float = 2.7
@export var shield_down_time: float = 1.9
## XP que suelta al morir.
@export var xp_min: int = 3
@export var xp_max: int = 5

@export_group("Bastón (bolillo)")
@export var melee_range: float = 120.0
## Frente dificultad: el bolillazo pega 2 (antes 1) para que la fase 1 presione más de cerca.
@export var melee_damage: int = 2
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
## Probabilidad (0-1) de que el lanzagás tire una aturdidora (destello) en vez de una granada de gas.
@export var stun_chance: float = 0.35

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
var _baton_cd: float = 0.0       # espera entre bolillazos del lanzagás

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
	EnemyBody.setup(self)
	GasCloud.prepare(cloud_radius)   # hornea la textura del gas ahora (no en medio del combate)
	add_to_group("enemy")
	health = max_health
	sprite.sprite_frames = EsirfSprites.agent_shield() if role == Role.SHIELD else EsirfSprites.agent_gas()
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
	_baton_cd -= delta
	if _busy:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if role == Role.SHIELD:
		_think_shield()
	else:
		_think_gas()
	velocity = EnemyBody.with_spacing(self, velocity)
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
	_baton_cd = melee_cooldown
	sprite.play(&"attack" if sprite.sprite_frames.has_animation(&"attack") else &"fire")
	sprite.frame = 0
	var face: float = signf(player.global_position.x - global_position.x) if is_instance_valid(player) else 1.0
	sprite.flip_h = face < 0.0
	var swing := BatonSwing.new()
	swing.facing = face if face != 0.0 else 1.0
	swing.windup = melee_windup
	swing.draw_stick = (role == Role.GAS)   # el del escudo conserva su bolillo original (el del sprite)
	swing.reach = melee_range
	add_child(swing)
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
	# Si el jugador se acerca, el lanzagás lo recibe a bolillazos (cuerpo a cuerpo).
	if not shield_up and _baton_cd <= 0.0 and dist <= melee_range * 1.6:
		if dist <= melee_range:
			velocity = Vector2.ZERO
			_swing_baton()
		else:
			velocity = to_player.normalized() * move_speed * 1.2
		sprite.flip_h = to_player.x < 0.0
		return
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
	var grenade: GasGrenade = StunGrenade.new() if randf() < stun_chance else GasGrenade.new()
	grenade.cloud_damage = 2   # frente 4: la nube de gas del jefe hace 2 de daño por golpe (antes 1)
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

func take_damage(amount: int, pierce_shield: bool = false) -> void:
	if _dead:
		return
		
	if shield_up:
		if pierce_shield:
			# ¡Bala perforante! El escudo no lo detiene del todo
			var reduced_dmg: int = maxi(1, int(amount * 0.5)) # Mitad del daño (50%)
			health -= reduced_dmg
			health_bar.value = health
			GameFeel.burst(global_position + Vector2(0, -10), BLOCK_SPARK, 8, 200.0, 5.0) # Efecto visual de penetración
			if health <= 0:
				_die()
			else:
				GameFeel.enemy_hit(sprite)
			return
		else:
			# Bloqueo normal
			_block(amount)
			return
			
	# Daño normal (sin escudo o escudo abajo)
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


## Golpe de bolillo: el arco de barrido ocupa todo el alcance del ataque (melee_range).
## draw_stick = true dibuja además el palo negro (lanzagás); con false solo se ve la estela del golpe
## y queda el bolillo original del sprite.
class BatonSwing extends Node2D:
	var facing: float = 1.0
	var windup: float = 0.35
	var draw_stick: bool = true
	var reach: float = 120.0
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 5

	func _process(delta: float) -> void:
		_t += delta
		if _t >= windup + 0.3:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		# primero se levanta (aviso), luego baja de golpe en un arco amplio
		var k: float = clampf(_t / windup, 0.0, 1.0)
		var hit: float = clampf((_t - windup) / 0.18, 0.0, 1.0)
		var a: float = lerpf(deg_to_rad(-120.0), deg_to_rad(-80.0), k)
		if _t > windup:
			a = lerpf(deg_to_rad(-80.0), deg_to_rad(70.0), hit)
		var dir := Vector2(cos(a) * facing, sin(a))
		var base := Vector2(34.0 * facing, -18.0)
		var length: float = maxf(92.0, reach - 20.0)
		if draw_stick:
			var tip := base + dir * length
			draw_line(base, tip, Color(0.05, 0.05, 0.07), 9.0)
			draw_line(base, base + dir * 18.0, Color(0.25, 0.25, 0.3), 11.0)   # empuñadura
		# aviso: zona del golpe tenue; golpe: estela blanca del barrido
		if _t <= windup:
			draw_arc(base, length, deg_to_rad(-120.0) if facing > 0.0 else PI - deg_to_rad(70.0), deg_to_rad(70.0) if facing > 0.0 else PI + deg_to_rad(120.0), 20, Color(1, 0.3, 0.2, 0.25 + 0.2 * k), 3.0)
		elif hit < 1.0:
			var start: float = deg_to_rad(-80.0)
			var from_a: float = start if facing > 0.0 else PI - a
			var to_a: float = a if facing > 0.0 else PI - start
			draw_arc(base, length, minf(from_a, to_a), maxf(from_a, to_a), 20, Color(1, 1, 1, 0.75 * (1.0 - hit)), 6.0)
