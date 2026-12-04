class_name WaterJet
extends Node2D
## Chorro de AGUA CON JABÓN del cañón de la tanqueta (espuma y burbujas). Es un Node2D que se orienta con 'rotation' (el chorro
## sale hacia +X). Hace daño y EMPUJA al jugador mientras lo toque. Se dibuja con cuadritos para
## que combine con el pixel art.
##   telegraph = true : muestra la zona roja de aviso (todavía no hace daño)
##   active    = true : chorro encendido (daña y empuja)

@export var length: float = 1150.0
## Ancho del chorro en el extremo lejano (cerca del cañón es más angosto).
@export var width: float = 100.0
@export var damage: int = 1
## Segundos entre un golpe de agua y el siguiente (el empuje es continuo).
@export var hit_interval: float = 0.6
## Velocidad (px/s) con la que empuja al jugador en la dirección del chorro.
@export var push_speed: float = 1000.0

const SEG: float = 26.0
const COLORS: Array[Color] = [
	Color(0.99, 1.00, 1.00, 0.96), Color(0.80, 0.92, 1.00, 0.92), Color(0.55, 0.78, 0.97, 0.90),
	Color(0.97, 0.90, 1.00, 0.92),
]
## Tonos iridiscentes de las burbujas de jabón.
const BUBBLE_TINTS: Array[Color] = [
	Color(0.75, 0.95, 1.0), Color(1.0, 0.80, 0.95), Color(0.80, 1.0, 0.88), Color(0.88, 0.82, 1.0),
]

var active: bool = false:
	set(value):
		active = value
		queue_redraw()
var telegraph: bool = false:
	set(value):
		telegraph = value
		queue_redraw()
## Abanico de aviso (ángulos globales, en radianes). Solo se dibuja si show_fan = true.
var show_fan: bool = false
var fan_from: float = 0.0
var fan_to: float = 0.0

var _t: float = 0.0
var _next_hit: float = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	if active or telegraph:
		queue_redraw()
	if not active:
		return
	_hit_player(delta)


func _half_width(dist: float) -> float:
	return lerpf(10.0, width * 0.5, pow(clampf(dist / length, 0.0, 1.0), 0.8))


func _hit_player(delta: float) -> void:
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if player == null or player.health <= 0:
		return
	var dir: Vector2 = Vector2.RIGHT.rotated(global_rotation)
	var a: Vector2 = global_position
	var b: Vector2 = a + dir * length
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(player.global_position, a, b)
	var dist_along: float = a.distance_to(closest)
	if player.global_position.distance_to(closest) > _half_width(dist_along) * 0.85 + 22.0:
		_next_hit = 0.0   # fuera del chorro: el próximo contacto daña de inmediato
		return
	# empuje continuo en la dirección del chorro (por eso conviene esquivar de lado)
	player.move_and_collide(dir * push_speed * delta)
	_next_hit -= delta
	if _next_hit <= 0.0:
		_next_hit = hit_interval
		player.take_damage(damage)
		GameFeel.burst(player.global_position, Color(0.8, 0.92, 1.0), 10, 260.0, 5.0)


func _draw() -> void:
	var rot: float = global_rotation
	if telegraph and not active:
		_draw_telegraph(rot)
	if active:
		_draw_stream()


func _draw_telegraph(rot: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_t * 22.0)
	if show_fan:
		var a0: float = fan_from - rot
		var a1: float = fan_to - rot
		var pts := PackedVector2Array([Vector2.ZERO])
		var steps: int = 18
		for i in steps + 1:
			pts.append(Vector2.RIGHT.rotated(lerpf(a0, a1, float(i) / steps)) * length)
		draw_colored_polygon(pts, Color(1.0, 0.2, 0.15, 0.07 + 0.05 * pulse))
		draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(a0) * length, Color(1.0, 0.3, 0.2, 0.35), 3.0)
		draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(a1) * length, Color(1.0, 0.3, 0.2, 0.35), 3.0)
	# franja con el ancho real del chorro + línea punteada central
	var hw_far: float = width * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -10), Vector2(length, -hw_far), Vector2(length, hw_far), Vector2(0, 10)]),
		Color(1.0, 0.25, 0.2, 0.10 + 0.10 * pulse))
	var d: float = 40.0
	while d < length:
		draw_rect(Rect2(d, -4.0, 24.0, 8.0), Color(1.0, 0.35, 0.25, 0.55 + 0.35 * pulse))
		d += 60.0


func _draw_stream() -> void:
	# relleno translúcido para que no haya huecos entre los cuadritos
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -9), Vector2(length, -width * 0.5), Vector2(length, width * 0.5), Vector2(0, 9)]),
		Color(0.62, 0.82, 0.97, 0.30))
	var scroll: float = fmod(_t * 760.0, SEG)
	var count: int = int(length / SEG)
	for i in count:
		var d: float = i * SEG + scroll
		var k: float = d / length
		var hw: float = _half_width(d)
		var seed_: int = i * 7 + int(_t * 16.0)
		for lane in 3:
			var offset: float = (float(lane) - 1.0) * hw * 0.62
			offset += sin(float(seed_ + lane * 5) * 1.7) * hw * 0.18
			var size: float = lerpf(12.0, 24.0, k) * (0.8 + 0.4 * absf(sin(float(seed_ * 3 + lane))))
			var color: Color = COLORS[(i + lane) % COLORS.size()]
			color.a *= 1.0 - pow(k, 3.0) * 0.55
			draw_rect(Rect2(d - size * 0.5, offset - size * 0.5, size, size), color)
	# ESPUMA de jabón: manchones blancos en los bordes del chorro
	for i in count:
		if i % 2 != 0:
			continue
		var d2: float = i * SEG + scroll
		var k2: float = d2 / length
		var hw2: float = _half_width(d2)
		for side in [-1.0, 1.0]:
			var wob: float = sin(_t * 5.0 + float(i) * 1.3 + side) * 0.2
			var pos := Vector2(d2, side * hw2 * (0.78 + wob))
			var r: float = lerpf(8.0, 20.0, k2) * (0.8 + 0.4 * absf(sin(float(i) * 2.1 + side)))
			draw_circle(pos, r, Color(1.0, 1.0, 1.0, 0.92 - k2 * 0.3))
			draw_circle(pos + Vector2(-r * 0.25, -r * 0.25), r * 0.45, Color(0.85, 0.95, 1.0, 0.9))
	# BURBUJAS de jabón: círculos con brillo que flotan alrededor del chorro
	for b in 26:
		var bd: float = fmod(float(b) * 61.0 + _t * (380.0 + float(b % 5) * 40.0), length)
		var bk: float = bd / length
		var bh: float = _half_width(bd)
		var by: float = sin(float(b) * 2.3 + _t * 2.5) * bh * (0.9 + bk * 0.9)
		var br: float = 7.0 + float(b % 4) * 4.0 + bk * 6.0
		var tint: Color = BUBBLE_TINTS[b % BUBBLE_TINTS.size()]
		draw_circle(Vector2(bd, by), br, Color(tint.r, tint.g, tint.b, 0.20))
		draw_arc(Vector2(bd, by), br, 0.0, TAU, 14, Color(tint.r, tint.g, tint.b, 0.95), 2.5)
		draw_rect(Rect2(Vector2(bd - br * 0.5, by - br * 0.6), Vector2(4, 4)), Color(1, 1, 1, 0.95))
	# montón de espuma donde cae el chorro
	for j in 9:
		var ang: float = float(j) * 0.7 + _t * 4.0
		var foam := Vector2(length, 0.0) + Vector2(cos(ang), sin(ang)) * (20.0 + 26.0 * absf(sin(_t * 6.0 + float(j))))
		var fr: float = 12.0 + 8.0 * absf(sin(float(j) * 1.9 + _t * 3.0))
		draw_circle(foam, fr, Color(1.0, 1.0, 1.0, 0.95))
		draw_circle(foam + Vector2(-fr * 0.3, -fr * 0.3), fr * 0.4, Color(0.8, 0.93, 1.0, 0.95))
