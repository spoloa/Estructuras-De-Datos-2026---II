class_name MoneyBag
extends Node2D
## Bolsa de dinero que el tigre militar (jefe de la fase 3) lanza desde el suelo hacia el
## jugador. Vuela en arco hasta el punto objetivo (fijado al lanzarla) y al caer revienta
## con un golpe en área de radio pequeño y un solo impacto. El punto de caída se marca en
## el suelo (como GasGrenade.launch) para que se pueda esquivar.
##
## Modelo: scripts/boss/GasGrenade.gd (arco a objetivo + marca de caída en _draw).

## Tamaño del dibujo en pantalla. El sprite de la bolsa ahora es de 56x56 px (antes 32x32), así que
## se baja la escala para que la bolsa en pantalla quede de un tamaño parecido al anterior.
const DRAW_SCALE: float = 2.0
## Altura máxima del arco (px).
const ARC_HEIGHT: float = 230.0

var _from: Vector2
var _to: Vector2
var _time: float = 0.0
var _flight: float = 1.0
var _radius: float = 160.0
var _damage: int = 3
var _landed: bool = false
var _sprite: AnimatedSprite2D


## Lanza la bolsa desde 'from' hasta 'to' a 'speed' px/s. 'radius' es el radio del reventón
## y 'damage' el daño del único golpe al caer.
func launch(from: Vector2, to: Vector2, speed: float, radius: float, damage: int) -> void:
	_from = from
	_to = to
	_radius = radius
	_damage = damage
	_flight = maxf(0.5, from.distance_to(to) / speed)
	global_position = from
	z_index = 22
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = EsirfSprites.money_bag()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * DRAW_SCALE
	_sprite.play(&"spin")
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _landed:
		return
	_time += delta
	var k: float = clampf(_time / _flight, 0.0, 1.0)
	var ground: Vector2 = _from.lerp(_to, k)
	# la bolsa sube y baja en arco: se mueve el sprite, la sombra queda en el suelo
	var lift: float = sin(k * PI) * ARC_HEIGHT
	global_position = ground
	_sprite.position = Vector2(0.0, -lift)
	_sprite.rotation = k * TAU * 2.0
	queue_redraw()
	if k >= 1.0:
		_land()


func _land() -> void:
	_landed = true
	_sprite.position = Vector2.ZERO
	_sprite.rotation = 0.0
	_sprite.play(&"impact")
	_explode()
	GameFeel.burst(_to, Color(0.95, 0.85, 0.35), 20, 260.0, 6.0)
	GameFeel.shake(7.0, 0.25)
	AudioManager.play("explosion", -7.0, 0.1, 1.4)
	# se deja un instante para que se vea la animación de reventón y luego se libera
	await get_tree().create_timer(0.28, false).timeout
	if is_inside_tree():
		queue_free()


## Golpe en área del reventón: un solo impacto al jugador si está dentro del radio al caer.
## Mismo patrón de dedupe que bombombun._slam_attack (filtra SOLO al jugador).
func _explode() -> void:
	var shape := CircleShape2D.new()
	shape.radius = _radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, _to)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var space := get_world_2d().direct_space_state
	if space == null:
		return
	var hits: Array[Dictionary] = space.intersect_shape(query, 16)
	var already_hit: Dictionary = {}
	for hit in hits:
		var target: Object = hit.collider
		if already_hit.has(target):
			continue
		already_hit[target] = true
		if target is Player and target.has_method("take_damage"):
			target.take_damage(_damage)


func _draw() -> void:
	# marca del punto de caída: anillo que se llena conforme la bolsa se acerca
	var k: float = clampf(_time / _flight, 0.0, 1.0)
	var local_target: Vector2 = _to - global_position
	draw_arc(local_target, _radius, 0.0, TAU, 40, Color(1.0, 0.3, 0.2, 0.4 + 0.4 * k), 3.0)
	draw_circle(local_target, _radius * k, Color(1.0, 0.3, 0.2, 0.14))
	# sombra bajo la bolsa mientras vuela
	if not _landed:
		var shrink: float = 1.0 - sin(k * PI) * 0.4
		var pts := PackedVector2Array()
		for i in 16:
			var a: float = float(i) / 16.0 * TAU
			pts.append(Vector2(cos(a) * 18.0 * shrink, sin(a) * 8.0 * shrink))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
