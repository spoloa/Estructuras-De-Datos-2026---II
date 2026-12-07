class_name Bullet
extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 600.0
var damage: int = 1
var shooter: Node = null   # quién la disparó
var shooter_is_enemy: bool = false
## Cuántos enemigos más puede atravesar la bala después del primero (mejora de la escopeta).
var pierce_left: int = 0
var pierce_shield: bool = false

## Margen (px) que se agrega al rectángulo del campus para que la bala solo se borre
## cuando de verdad salió del dibujo de la sala, nunca dentro de la zona caminable.
const CAMPUS_MARGIN: float = 300.0
## La arena del jefe está en otro lugar del mundo (centro x = 7000) y mide 1600 x 2560 (BossArena.tscn):
## ocupa x 6200..7800, y -1280..1280. Este rectángulo la cubre entera con margen para que las balas
## no se borren dentro de la pelea (antes cortaba la parte de arriba, y=-1000, donde aparece el jefe).
const BOSS_ARENA := Rect2(5800, -1800, 2400, 3600)
## Una pared solo destruye la bala si ya se alejó esta distancia (px) del punto de disparo.
## Si dispara pegado a la pared, la bala nace tocándola y antes se destruía al instante.
const WALL_GRACE_DISTANCE: float = 60.0

var _start: Vector2 = Vector2.ZERO
## Cuerpos que ya recibieron daño de esta bala (para no golpear dos veces al mismo mientras la atraviesa).
var _already_hit: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_on_body_entered)


func setup(dir: Vector2, spd: float, dmg: int, lifetime: float, from: Node = null) -> void:
	direction = dir
	speed = spd
	damage = dmg
	shooter = from
	shooter_is_enemy = from != null and from.is_in_group("enemy")
	rotation = dir.angle()
	_start = global_position
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	# Respaldo: si salió del dibujo de la sala (por ejemplo atravesó una pared al disparar pegado a ella)
	# se borra. El límite se deriva del rectángulo real de la sala (RoomMap.campus_rect) con un margen,
	# así es un superconjunto estricto de la zona caminable y la bala nunca se destruye donde sí se juega.
	var campus_bound: Rect2 = RoomMap.campus_rect().grow(CAMPUS_MARGIN)
	if not campus_bound.has_point(global_position) and not BOSS_ARENA.has_point(global_position):
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter:
		return
	# Paredes: se ignoran justo al salir del arma (disparo pegado al borde).
	if body is StaticBody2D and global_position.distance_to(_start) < WALL_GRACE_DISTANCE:
		return
	# Sin fuego amigo: las balas de un enemigo atraviesan a otros enemigos
	if shooter_is_enemy and body.is_in_group("enemy"):
		return
	if body.has_method("take_damage"):
		if _already_hit.has(body):
			return
		_already_hit[body] = true
		
		# CONTRATO: toda clase golpeable por una Bullet del jugador debe declarar
		# take_damage(amount: int, pierce_shield: bool = false). El 2º parámetro es
		# opcional; si una clase lo declara con 1 solo argumento, esta llamada
		# crashea en runtime (GDScript no admite pasar args de más).
		body.take_damage(damage, pierce_shield)
		
		if pierce_left > 0 and body.is_in_group("enemy"):
			pierce_left -= 1
			return  # atraviesa al enemigo y sigue su camino
	queue_free()
