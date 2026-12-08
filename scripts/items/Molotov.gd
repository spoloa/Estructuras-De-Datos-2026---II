class_name Molotov
extends Node2D
## Molotov lanzada por el Capucho: una botella que vuela en arco hacia el mouse, se rompe al llegar
## (o al chocar con un enemigo o una pared) y deja un charco de fuego (FirePatch) en el suelo.
## Es un nodo "solo código": la botella se dibuja con píxeles.

const SPEED: float = 560.0
const MIN_RANGE: float = 60.0
const ICON: Texture2D = preload("res://assets/items/molotov.png")

var _from: Vector2
var _target: Vector2
var _thrower: Node = null
var _fire_radius: float = 95.0
var _fire_duration: float = 5.0
var _fire_tick: int = 3
var _fire_burn: int = 2
var _speed: float = SPEED
var _blast_damage: int = 0   # daño inmediato al romperse (el de la bomba, con sus mejoras)
var _t: float = 0.0
var _total: float = 0.4
var _prev: Vector2
var _sprite: Sprite2D
var _shadow: Node2D


## Crea la botella en el origen y la lanza hacia target (llega hasta donde esté el mouse, como la bomba).
static func throw(parent: Node, origin: Vector2, target: Vector2, thrower: Node, radius: float, duration: float, tick_damage: int, burn: int, speed: float = SPEED, blast_damage: int = 0) -> Molotov:
	if parent == null or not parent.is_inside_tree():
		return null
	var m := Molotov.new()
	parent.add_child(m)
	var to_target: Vector2 = target - origin
	if to_target.length() < 1.0:
		to_target = Vector2.RIGHT * MIN_RANGE
	m._from = origin
	m._target = origin + to_target.normalized() * maxf(to_target.length(), MIN_RANGE)
	m._thrower = thrower
	m._fire_radius = radius
	m._fire_duration = duration
	m._fire_tick = tick_damage
	m._fire_burn = burn
	m._speed = maxf(speed, 1.0)
	m._blast_damage = blast_damage
	m._total = maxf(0.18, origin.distance_to(m._target) / m._speed)
	m.global_position = origin
	m._prev = origin
	return m


func _ready() -> void:
	z_index = 60
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = Sprite2D.new()
	_sprite.texture = ICON
	_sprite.scale = Vector2.ONE * 0.2   # el icono mide 256 px: se reduce a una botellita
	add_child(_sprite)
	AudioManager.play("swing", -6.0, 0.15)


func _physics_process(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / _total, 0.0, 1.0)
	var flat: Vector2 = _from.lerp(_target, k)
	var arc: float = sin(k * PI) * 46.0                 # altura del arco (solo visual)
	global_position = flat
	_sprite.position = Vector2(0.0, -arc - 8.0)
	_sprite.rotation += delta * 14.0
	# choque con enemigo o pared antes de llegar
	var space := get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(_prev, flat)
	ray.collision_mask = 0x7FFFFFFF
	ray.exclude = [_thrower.get_rid()] if _thrower is CollisionObject2D else []
	var hit: Dictionary = space.intersect_ray(ray)
	_prev = flat
	if not hit.is_empty():
		var col: Object = hit.collider
		if not (col is Player) and not (col is EnemyBullet) and k > 0.08:
			_shatter(hit.position)
			return
	if k >= 1.0:
		_shatter(_target)


func _shatter(pos: Vector2) -> void:
	GameFeel.burst(pos, Color(0.4, 0.85, 0.5), 10, 200.0, 3.0)   # vidrios verdes
	GameFeel.shake(4.0, 0.15)
	_blast(pos)
	FirePatch.spawn(get_parent(), pos, _fire_radius, _fire_duration, _fire_tick, _fire_burn, _thrower)
	queue_free()


## Daño inmediato en el radio del fuego (igual que la explosión de la bomba). No daña al jugador.
func _blast(pos: Vector2) -> void:
	if _blast_damage <= 0:
		return
	var shape := CircleShape2D.new()
	shape.radius = _fire_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var done: Dictionary = {}
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var t: Object = hit.collider
		if done.has(t) or t == _thrower or t is Player:
			continue
		done[t] = true
		if t != null and t.has_method("take_damage"):
			t.take_damage(_blast_damage)
