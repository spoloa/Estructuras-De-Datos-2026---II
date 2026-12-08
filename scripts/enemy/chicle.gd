class_name Chicle
extends CharacterBody2D
## Chiclesito (fase 2): pequeño, ágil y PEGAJOSO. Nace cuando muere un BonBonBum (ver
## scripts/enemy/bombombun.gd) y te persigue como un perseguidor normal. Tiene muy poca
## vida, pero al tocarte no solo te hace daño: te deja pegado y te RALENTIZA un rato
## (baja Player.speed_factor y lo restaura con un tween, como la granada aturdidora en
## scripts/boss/StunFlash.gd; nunca queda permanente).
##
## No suelta otro chicle al morir: así se evita la recursión infinita.
##
## Molde: scripts/enemy/enemy_chaser.gd.

signal died

@export var max_health: int = 7
## MUCHÍSIMO más rápido: muy por encima del jugador (300) para que se sientan
## "muy muy rápidos" y den miedo, pero aún técnicamente esquivable (no instantáneo).
## Compensa su mayor vida con un daño de contacto bajo.
@export var move_speed: float = 500.0
@export var contact_damage: int = 1
@export var contact_cooldown: float = 0.8
## Si el dibujo original del sprite mira a la IZQUIERDA, déjalo en true.
@export var sprite_faces_left: bool = false
@export var xp_min: int = 1
@export var xp_max: int = 2

## --- Ralentización pegajosa ---
## A cuánto baja la velocidad del jugador al tocarlo (1 = normal).
@export var slow_factor: float = 0.5
## Segundos que tarda el jugador en recuperar su velocidad normal.
@export var slow_recover_time: float = 1.2

var health: int
var _dead := false  # true en cuanto muere (evita morir dos veces)
var player: Player = null
var _can_hit := true
## Jugador con el que ya se ignoran las colisiones físicas (ver _ignore_player_collisions).
var _ignored_player: Player = null
## Tween que restaura la velocidad del jugador; se re-crea en cada toque para no apilar
## varios peleándose entre sí (mismo patrón que _slow_tween en StunFlash.gd). Se liga al
## ÁRBOL de escena (get_tree().create_tween()), no al chicle, para que sobreviva aunque el
## chicle muera a mitad de la restauración y así nunca deje la velocidad bloqueada.
var _slow_tween: Tween
## Jugador al que este chicle ralentizó (para poder restaurarle la velocidad si el chicle
## muere a mitad). Null si todavía no ralentizó a nadie.
var _slowed_player: Player = null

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
	sprite.play("idle")


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player = body   # una vez que te ve, te persigue siempre


## El enemigo y el jugador se atraviesan: el daño se hace con el ContactArea, no empujándose.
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
		sprite.play("idle")
	else:
		var dist = global_position.distance_to(player.global_position)
		if dist > 24.0:
			velocity = (player.global_position - global_position).normalized() * move_speed
			sprite.play("move")
		else:
			velocity = Vector2.ZERO
			sprite.play("idle")
		_update_facing()
	velocity = EnemyBody.with_spacing(self, velocity)
	move_and_slide()
	_check_contact()


## Voltea el sprite según el lado hacia el que se mueve.
func _update_facing() -> void:
	if absf(velocity.x) <= 5.0:
		return
	var moving_right := velocity.x > 0
	sprite.flip_h = moving_right if sprite_faces_left else not moving_right


func _check_contact() -> void:
	if not _can_hit:
		return
	for body in contact_area.get_overlapping_bodies():
		if body is Player:
			body.take_damage(contact_damage)
			_apply_sticky_slow(body)
			_can_hit = false
			await get_tree().create_timer(contact_cooldown).timeout
			_can_hit = true
			return


## Deja al jugador "pegado": le baja la velocidad y la restaura poco a poco con un tween.
## Se mata el tween anterior antes de crear uno nuevo para que no se apilen (igual que
## StunFlash.gd), de modo que varios toques seguidos no dejan la velocidad bloqueada.
##
## CLAVE: el tween se liga al ÁRBOL de escena con get_tree().create_tween(), NO al chicle
## con create_tween(). Un tween ligado al chicle muere cuando el chicle hace queue_free(),
## dejando speed_factor <1.0 para siempre. Ligado al árbol, el tween sigue vivo y restaura
## la velocidad aunque el chicle haya muerto a mitad. Además _restore_player_speed() cubre
## el caso defensivo (ver take_damage y _exit_tree): pase lo que pase, nunca queda permanente.
func _apply_sticky_slow(target: Player) -> void:
	if _slow_tween != null:
		_slow_tween.kill()
	target.speed_factor = slow_factor
	_slowed_player = target
	_slow_tween = get_tree().create_tween()
	_slow_tween.tween_property(target, "speed_factor", 1.0, slow_recover_time)
	# Al terminar la restauración ya no queda ralentización pendiente que "arreglar".
	_slow_tween.tween_callback(func() -> void: _slowed_player = null)


## Garantía dura: devuelve la velocidad del jugador a 1.0 si este chicle lo había
## ralentizado y la restauración quedó a medias (el chicle murió antes de terminar el
## tween). Mata el tween en curso para que no vuelva a pelear por el valor.
func _restore_player_speed() -> void:
	if _slow_tween != null:
		_slow_tween.kill()
		_slow_tween = null
	if _slowed_player != null and is_instance_valid(_slowed_player):
		_slowed_player.speed_factor = 1.0
	_slowed_player = null


## Red de seguridad extra: si el chicle sale del árbol por cualquier vía (no solo por
## take_damage), igual se restaura la velocidad del jugador.
func _exit_tree() -> void:
	_restore_player_speed()


func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return  # ya murió: el guard evita emitir 'died' y soltar ítems varias veces
	health -= amount
	health_bar.value = health
	if health <= 0:
		_dead = true
		GameFeel.enemy_died(global_position)
		# Antes de desaparecer, garantiza que el jugador recupere su velocidad: si el chicle
		# muere a mitad de la ralentización, speed_factor no debe quedar <1.0 nunca.
		_restore_player_speed()
		died.emit()
		UpgradeManager.drop_xp(self, xp_min, xp_max)
		ItemDrop.try_drop(self)
		queue_free()   # sin _spawn_chicle: el chicle NO se auto-replica
	else:
		GameFeel.enemy_hit(sprite)
