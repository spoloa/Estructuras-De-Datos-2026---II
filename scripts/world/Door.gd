class_name Door
extends Node2D
## Puerta de una habitación (una arista del grafo vista desde uno de sus extremos).
##
## Se compone de: un cuerpo sólido que bloquea el paso mientras está CLOSED o LOCKED, y una zona
## que avisa (player_touched) cuando el jugador la toca. Se dibuja con código (no usa escena).
##   OPEN   -> se puede cruzar.
##   CLOSED -> hay combate en la sala.
##   LOCKED -> necesita pedazos de llave (puerta de la Portería de la Calle 26).

signal player_touched(door: Door)

enum State { OPEN, CLOSED, LOCKED }

const THICKNESS: float = 36.0
const LENGTH: float = 220.0
## Hasta dónde llega (hacia dentro de la sala) la zona que detecta al jugador.
const ZONE_DEPTH: float = THICKNESS + 34.0
const TOUCH_COOLDOWN: float = 0.8

## Hacia dónde está la puerta: (0,-1) arriba, (0,1) abajo, (-1,0) izquierda, (1,0) derecha.
var direction: Vector2i = Vector2i.ZERO
## Id de la sala a la que lleva.
var target_id: int = -1
var target_name: String = ""
var is_boss_door: bool = false
## Posición global del punto de la pared donde va la puerta (la pone setup()).
var edge_global: Vector2 = Vector2.ZERO
var state: State = State.OPEN
## Texto extra (por ejemplo "2 / 5" en la puerta del jefe).
var extra_text: String = ""

var _inward: Vector2 = Vector2.ZERO
var _panel_size: Vector2 = Vector2.ZERO
var _shape: CollisionShape2D
var _zone: Area2D
var _cooldown: float = 0.0
var _time: float = 0.0


## Prepara la puerta. area = suelo jugable de la sala (coordenadas globales). Llamar antes de add_child.
func setup(dir: Vector2i, area: Rect2, to_id: int, to_name: String, boss_door: bool) -> void:
	direction = dir
	target_id = to_id
	target_name = to_name
	is_boss_door = boss_door
	_inward = -Vector2(dir)
	edge_global = area.get_center() + Vector2(dir) * area.size * 0.5
	_panel_size = Vector2(LENGTH, THICKNESS) if dir.x == 0 else Vector2(THICKNESS, LENGTH)


func _ready() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1   # igual que las paredes
	body.collision_mask = 0
	add_child(body)
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = _panel_size
	_shape.shape = rect
	_shape.position = _inward * THICKNESS * 0.5
	body.add_child(_shape)

	_zone = Area2D.new()
	_zone.collision_layer = 0
	_zone.collision_mask = 1
	add_child(_zone)
	var zone_shape := CollisionShape2D.new()
	var zone_rect := RectangleShape2D.new()
	zone_rect.size = Vector2(LENGTH, ZONE_DEPTH) if direction.x == 0 else Vector2(ZONE_DEPTH, LENGTH)
	zone_shape.shape = zone_rect
	zone_shape.position = _inward * ZONE_DEPTH * 0.5
	_zone.add_child(zone_shape)
	_apply_state()


func set_state(new_state: State) -> void:
	state = new_state
	if is_node_ready():
		_apply_state()
	queue_redraw()


func _apply_state() -> void:
	# diferido: puede llamarse durante un callback de física (al morir el último enemigo)
	_shape.set_deferred("disabled", state == State.OPEN)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _zone == null or _cooldown > 0.0:
		return
	for body in _zone.get_overlapping_bodies():
		if body is Player:
			_cooldown = TOUCH_COOLDOWN
			player_touched.emit(self)
			return


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# Se dibuja como puerta horizontal (hacia dentro de la sala = +y) y se gira según la pared.
	var rot: float = 0.0
	if direction.y > 0:
		rot = PI
	elif direction.x < 0:
		rot = -PI * 0.5
	elif direction.x > 0:
		rot = PI * 0.5
	draw_set_transform(Vector2.ZERO, rot, Vector2.ONE)
	_draw_gate()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_sign()


func _pulse(speed: float) -> float:
	return 0.5 + 0.5 * sin(_time * speed)


## Portón al estilo de las porterías de la UNAL: marquesina blanca, columnas redondas y rejas blancas
## corredizas. Cerrado = rejas juntas con luces rojas; abierto = rejas recogidas y flechas verdes.
func _draw_gate() -> void:
	var half: float = LENGTH * 0.5
	var depth: float = THICKNESS
	var white := Color(0.95, 0.95, 0.93)
	var grey := Color(0.55, 0.56, 0.58)
	var line := Color(0.22, 0.23, 0.26, 0.95)
	var lamp: Color
	match state:
		State.OPEN:
			lamp = Color(0.30, 0.95, 0.50)
		State.CLOSED:
			lamp = Color(1.0, 0.25, 0.20).lerp(Color(0.55, 0.06, 0.06), _pulse(6.0))
		_:
			lamp = Color(1.0, 0.80, 0.30).lerp(Color(0.85, 0.55, 0.12), _pulse(3.0))
	# piso del umbral: adoquín claro con juntas
	var floor_rect := Rect2(-half + 8.0, 0.0, LENGTH - 16.0, depth)
	draw_rect(floor_rect, Color(0.80, 0.74, 0.66))
	var jx: float = floor_rect.position.x + 22.0
	while jx < floor_rect.end.x:
		draw_line(Vector2(jx, 0.0), Vector2(jx, depth), Color(0.62, 0.56, 0.48, 0.6), 2.0)
		jx += 22.0
	draw_line(Vector2(floor_rect.position.x, depth * 0.5), Vector2(floor_rect.end.x, depth * 0.5), Color(0.62, 0.56, 0.48, 0.6), 2.0)
	# rejas
	var leaf_w: float = half - 18.0
	if state == State.OPEN:
		# recogidas junto a las columnas; flechas verdes hacia la salida
		for sx in [-1.0, 1.0]:
			var x0: float = (half - 34.0) if sx > 0.0 else (-half + 10.0)
			_draw_bars(Rect2(x0, 2.0, 24.0, depth - 4.0), 5, white, grey)
		for k in 3:
			var cx: float = (k - 1) * 44.0
			var pts := PackedVector2Array([Vector2(cx - 14.0, 24.0), Vector2(cx, 10.0), Vector2(cx + 14.0, 24.0), Vector2(cx, 19.0)])
			draw_colored_polygon(pts, Color(lamp.r, lamp.g, lamp.b, 0.55 + 0.3 * _pulse(3.0)))
	else:
		for sx in [-1.0, 1.0]:
			var r := Rect2(0.0 if sx > 0.0 else -leaf_w, 2.0, leaf_w, depth - 4.0)
			_draw_bars(r, 11, white, grey)
		draw_line(Vector2(0.0, 2.0), Vector2(0.0, depth - 2.0), line, 3.0)
		if state == State.LOCKED:
			_draw_padlock(depth, lamp)
	# columnas redondas
	for cx2 in [-half + 12.0, -half * 0.34, half * 0.34, half - 12.0]:
		draw_circle(Vector2(cx2, depth * 0.5) + Vector2(5.0, 6.0), 12.0, Color(0, 0, 0, 0.22))
		draw_circle(Vector2(cx2, depth * 0.5), 12.0, white)
		draw_arc(Vector2(cx2, depth * 0.5), 12.0, 0.0, TAU, 20, line, 2.0)
	# marquesina (losa blanca) con su sombra
	draw_rect(Rect2(-half - 8.0, -2.0 + 18.0, LENGTH + 16.0, 16.0), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(-half - 8.0, -14.0, LENGTH + 16.0, 18.0), white)
	draw_rect(Rect2(-half - 8.0, -14.0, LENGTH + 16.0, 18.0), line, false, 2.0)
	draw_rect(Rect2(-half - 8.0, 1.0, LENGTH + 16.0, 3.0), grey)
	# luces de estado sobre la marquesina
	for sx2 in [-1.0, 1.0]:
		var c := Vector2((half - 6.0) * sx2, -5.0)
		draw_circle(c, 10.0, Color(lamp.r, lamp.g, lamp.b, 0.25))
		draw_circle(c, 5.0, lamp)


func _draw_bars(r: Rect2, count: int, bar: Color, rail: Color) -> void:
	draw_rect(r, Color(0.35, 0.36, 0.40, 0.35))
	for b in count:
		var bx: float = r.position.x + (b + 0.5) * r.size.x / count
		draw_line(Vector2(bx, r.position.y), Vector2(bx, r.end.y), bar, 3.0)
	draw_line(Vector2(r.position.x, r.position.y + 3.0), Vector2(r.end.x, r.position.y + 3.0), rail, 3.0)
	draw_line(Vector2(r.position.x, r.end.y - 3.0), Vector2(r.end.x, r.end.y - 3.0), rail, 3.0)


func _draw_padlock(depth: float, lamp: Color) -> void:
	var c := Vector2(0.0, depth * 0.5)
	# cadena dorada cruzada y candado
	draw_line(Vector2(-80.0, 8.0), Vector2(80.0, depth - 8.0), Color(0.85, 0.68, 0.25, 0.95), 3.0)
	draw_line(Vector2(80.0, 8.0), Vector2(-80.0, depth - 8.0), Color(0.85, 0.68, 0.25, 0.95), 3.0)
	draw_arc(c + Vector2(0.0, -3.0), 8.0, PI, TAU, 14, Color(0.9, 0.9, 0.9), 3.0)
	draw_rect(Rect2(c + Vector2(-11.0, -3.0), Vector2(22.0, 17.0)), lamp)
	draw_rect(Rect2(c + Vector2(-11.0, -3.0), Vector2(22.0, 17.0)), Color(0.12, 0.09, 0.04), false, 2.0)
	draw_circle(c + Vector2(0.0, 5.0), 2.5, Color(0.12, 0.09, 0.04))


## Cartel con el destino (y las llaves si es la puerta del jefe), sobre una placa oscura.
func _draw_sign() -> void:
	var font: Font = ThemeDB.fallback_font
	var text: String = target_name if not is_boss_door else "PORTERÍA CALLE 26"
	if extra_text != "":
		text += "  " + extra_text
	var width: float = 520.0
	var distance: float = THICKNESS + 44.0
	if direction.x != 0:
		distance += width * 0.5 - 60.0
	var pos: Vector2 = _inward * distance + Vector2(-width * 0.5, 0.0)
	var tw: float = minf(width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 28.0)
	var plate := Rect2(pos.x + (width - tw) * 0.5, pos.y - 26.0, tw, 36.0)
	draw_rect(plate, Color(0.08, 0.09, 0.11, 0.82))
	draw_rect(plate, Color(0.9, 0.88, 0.82, 0.9), false, 2.0)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, 24, Color(1, 0.96, 0.85))
