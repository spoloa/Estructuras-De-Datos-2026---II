class_name GasGrenade
extends Node2D
## Granada de gas lanzada por un agente: vuela en arco hasta el punto objetivo y al caer
## deja una nube de gas (GasCloud). El punto de caída se marca en el suelo para poder esquivarla.

const TEXTURE: Texture2D = preload("res://animations/Esirf/granada_gas.png")
## Tamaño del dibujo en pantalla (el sprite es de 12x18 px).
const DRAW_SCALE: float = 3.0
## Altura máxima del arco (px).
const ARC_HEIGHT: float = 170.0
## Altura del arco de ESTA granada (el evento de gas la sube para que venga "de fuera del mapa").
var arc_height: float = ARC_HEIGHT

var _from: Vector2
var _to: Vector2
var _time: float = 0.0
var _flight: float = 1.0
var _cloud_radius: float = 150.0
var _cloud_time: float = 5.0
## Daño por golpe de la nube que suelta esta granada. Por defecto 1 (= GasCloud.damage), lo que
## mantiene el evento de gas (TearGasCanister) igual; el agente del jefe lo sube a 2 (frente 4).
var cloud_damage: int = 1
var _sprite: Sprite2D
var _landed: bool = false


## Lanza la granada desde 'from' hasta 'to' a 'speed' px/s.
func launch(from: Vector2, to: Vector2, speed: float, cloud_radius: float, cloud_time: float) -> void:
	_from = from
	_to = to
	_cloud_radius = cloud_radius
	_cloud_time = cloud_time
	_flight = maxf(0.45, from.distance_to(to) / speed)
	global_position = from
	z_index = 20
	_sprite = Sprite2D.new()
	_sprite.texture = TEXTURE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * DRAW_SCALE
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _landed:
		return
	_time += delta
	var k: float = clampf(_time / _flight, 0.0, 1.0)
	var ground: Vector2 = _from.lerp(_to, k)
	# la granada sube y baja: se mueve el sprite, no la sombra (que queda en el suelo)
	var lift: float = sin(k * PI) * arc_height
	global_position = ground
	_sprite.position = Vector2(0.0, -lift)
	_sprite.rotation = k * TAU * 2.5
	queue_redraw()
	if k >= 1.0:
		_land()


func _land() -> void:
	_landed = true
	var cloud := GasCloud.new()
	cloud.radius = _cloud_radius
	cloud.stay_time = _cloud_time
	cloud.damage = cloud_damage   # frente 4: las nubes del jefe pegan más fuerte (2); el evento sigue en 1
	get_tree().current_scene.add_child(cloud)
	cloud.global_position = _to
	GameFeel.burst(_to, Color(0.9, 0.95, 0.6), 18, 200.0, 6.0)
	GameFeel.shake(5.0, 0.2)
	AudioManager.play("explosion", -10.0, 0.1, 1.7)
	queue_free()


func _draw() -> void:
	# marca del punto de caída: círculo que se llena conforme la granada se acerca
	var k: float = clampf(_time / _flight, 0.0, 1.0)
	var local_target: Vector2 = _to - global_position
	draw_arc(local_target, _cloud_radius * 0.55, 0.0, TAU, 32, Color(0.95, 0.9, 0.3, 0.35 + 0.35 * k), 3.0)
	draw_circle(local_target, _cloud_radius * 0.55 * k, Color(0.95, 0.9, 0.3, 0.12))
	# sombra bajo la granada
	draw_ellipse_shadow()


func draw_ellipse_shadow() -> void:
	var shrink: float = 1.0 - sin(clampf(_time / _flight, 0.0, 1.0) * PI) * 0.4
	var pts := PackedVector2Array()
	for i in 16:
		var a: float = float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * 16.0 * shrink, sin(a) * 7.0 * shrink))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
