class_name FirePatch
extends Node2D
## Charco de fuego que deja una Molotov al romperse: arde en el suelo unos segundos, hace daño cada
## medio segundo a los enemigos que estén dentro y los deja EN LLAMAS (quemadura de PoisonEffect).
## No daña nunca al jugador. Es un nodo "solo código" (sin .tscn), igual que FlameArea.

const FIRE_RED: Color = Color(0.85, 0.12, 0.05)
const FIRE_ORANGE: Color = Color(1.0, 0.45, 0.08)
const FIRE_YELLOW: Color = Color(1.0, 0.82, 0.25)
const FIRE_CORE: Color = Color(1.0, 0.97, 0.75)
const TICK: float = 0.5

var radius: float = 95.0
var duration: float = 5.0
var tick_damage: int = 3
var burn_dmg: int = 2
var burn_duration: float = 2.0
var thrower: Node = null

var _age: float = 0.0
var _tick_left: float = 0.0
var _seeds: Array[float] = []


static func spawn(parent: Node, pos: Vector2, p_radius: float, p_duration: float, p_tick_damage: int, p_burn: int, p_thrower: Node) -> FirePatch:
	if parent == null or not parent.is_inside_tree():
		return null
	var patch := FirePatch.new()
	parent.add_child(patch)
	patch.global_position = pos
	patch.radius = p_radius
	patch.duration = p_duration
	patch.tick_damage = p_tick_damage
	patch.burn_dmg = p_burn
	patch.thrower = p_thrower
	return patch


func _ready() -> void:
	z_index = 3   # sobre el suelo, bajo los personajes
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 18:
		_seeds.append(randf() * TAU)
	GameFeel.burst(global_position, FIRE_ORANGE, 24, 240.0, 5.0)
	GameFeel.burst(global_position, FIRE_YELLOW, 14, 160.0, 3.5)
	AudioManager.play("explosion", -8.0, 0.15)
	_hit_area()


func _process(delta: float) -> void:
	_age += delta
	if _age >= duration:
		queue_free()
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = TICK
		_hit_area()
	queue_redraw()


func _hit_area() -> void:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 0x7FFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 48)
	var done: Dictionary = {}
	for hit in hits:
		var target: Object = hit.collider
		if done.has(target) or target == thrower or target is Player:
			continue
		done[target] = true
		if target != null and target.has_method("take_damage"):
			target.take_damage(tick_damage)
			if is_instance_valid(target as Node):
				PoisonEffect.apply(target, burn_dmg, 0.5, burn_duration, PoisonEffect.FIRE_TINT, PoisonEffect.BURN_LABEL)


func _fade() -> float:
	var left: float = duration - _age
	return clampf(left / 1.2, 0.0, 1.0) * clampf(_age / 0.15, 0.0, 1.0)


func _draw() -> void:
	var a: float = _fade()
	draw_circle(Vector2.ZERO, radius, Color(0.12, 0.05, 0.02, 0.28 * a))                  # suelo chamuscado
	draw_circle(Vector2.ZERO, radius * 0.92, Color(FIRE_RED.r, FIRE_RED.g, FIRE_RED.b, 0.22 * a))
	var t: float = _age * 9.0
	for i in _seeds.size():
		var ang: float = _seeds[i] + float(i) * 0.9
		var dist: float = radius * (0.15 + 0.78 * fmod(float(i) * 0.37 + 0.11, 1.0))
		var pos := Vector2(cos(ang), sin(ang)) * dist
		var h: float = (20.0 + 22.0 * (0.5 + 0.5 * sin(t + _seeds[i] * 5.0))) * (1.0 - dist / (radius * 1.4))
		var w: float = 11.0 + 5.0 * sin(t * 0.7 + float(i))
		_flame(pos, w, h, a)
	# núcleo caliente
	draw_circle(Vector2.ZERO, radius * 0.22 * (0.9 + 0.1 * sin(t)), Color(FIRE_YELLOW.r, FIRE_YELLOW.g, FIRE_YELLOW.b, 0.35 * a))


func _flame(base: Vector2, w: float, h: float, a: float) -> void:
	var sway: float = sin(_age * 11.0 + base.x * 0.07) * 4.0
	var layers: Array = [[FIRE_RED, 1.0], [FIRE_ORANGE, 0.72], [FIRE_YELLOW, 0.46], [FIRE_CORE, 0.22]]
	for layer in layers:
		var c: Color = layer[0]
		var k: float = layer[1]
		var pts := PackedVector2Array([
			base + Vector2(-w * 0.5 * k, 0.0),
			base + Vector2(w * 0.5 * k, 0.0),
			base + Vector2(sway * k, -h * k),
		])
		draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.85 * a))
