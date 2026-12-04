class_name RoomMap
extends Node2D
## Mapa de una sala dibujado por código (sin imágenes), en vista cenital. Lee la descripción de
## CampusLayouts (una lista de elementos con coordenadas normalizadas 0..1) y la dibuja:
## suelo, calles, senderos, edificios con sombra, árboles, estanques, canchas, props...
##
## Además crea las colisiones: paredes alrededor de la zona caminable y los edificios marcados "solid".
##
## Zona caminable = el dibujo completo menos un borde (border) en cada lado. El borde se ve oscurecido
## (es lo que queda "fuera" de la sala) y sirve para dibujar las fachadas de los edificios vecinos.
##
## Elementos (cada uno es un Array; x, y, w, h normalizados al tamaño del dibujo):
##   ["ground", kind]                          fondo de todo el mapa
##   ["fill", kind, x, y, w, h]                lawn stone brick asphalt concrete gravel dirt sand garden water track pitch court
##   ["street", x, y, w, h, "h"|"v", nombre]   calle con andenes y línea central
##   ["path", style, ancho_px, [x0,y0,x1,y1..]] sendero (stone, brick, dirt)
##   ["bldg", x, y, w, h, style, "rótulo", solid]  edificio (white tower brick glass heritage dome library gym chapel hospital pavilion greenhouse stand)
##   ["mural", x, y, w, h]  ["stairs", x, y, w, h]
##   ["trees", x, y, w, h, cantidad, semilla]  ["tree", x, y, radio_px]
##   ["pond", x, y, w, h]  ["fountain", x, y, radio_px]  ["statue", x, y]  ["diamond", x, y, radio_px]
##   ["props", kind, x, y, w, h, cantidad, semilla]  bench lamp stall bush flowers bike car
##   ["fence", x0, y0, x1, y1]  ["label", x, y, "texto", tamaño, alpha]

## Tamaño y posición del dibujo de las salas del campus (cabe dentro de los muros de la escena Main).
const FULL_SIZE := Vector2(5600.0, 3200.0)
const BORDER := Vector2(300.0, 300.0)
const CENTER := Vector2(142.0, 308.0)

const LAYERS := {
	"ground": 0, "fill": 1, "street": 2, "path": 3, "pond": 3, "diamond": 3, "label": 3, "fence": 4,
	"bldg": 6, "poly": 6, "ell": 5, "roof": 6, "stairs": 7, "mural": 7, "props": 8, "statue": 8, "fountain": 8, "tree": 9, "trees": 9,
}

var layout_key: String = ""
var map_size: Vector2 = FULL_SIZE
var border: Vector2 = BORDER
var ring_shade: bool = true
var _items: Array = []


## Rectángulo global del dibujo de las salas del campus.
static func campus_rect() -> Rect2:
	return Rect2(CENTER - FULL_SIZE * 0.5, FULL_SIZE)


## Zona caminable (global) de las salas del campus.
static func campus_walk_rect() -> Rect2:
	return Rect2(campus_rect().position + BORDER, FULL_SIZE - BORDER * 2.0)


## Prepara el mapa. with_collisions = false para arenas que ya traen sus propias paredes (jefe).
func setup(key: String, size: Vector2 = FULL_SIZE, edge: Vector2 = BORDER, with_collisions: bool = true) -> void:
	layout_key = key
	map_size = size
	border = edge
	ring_shade = with_collisions
	var elements: Array = CampusLayouts.get_layout(key)
	var order: int = 0
	for e in elements:
		var layer: int = int(LAYERS.get(String(e[0]), 5))
		_items.append([layer, order, e])
		order += 1
	_items.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	if with_collisions:
		_build_collisions(elements)
	queue_redraw()


func get_walk_rect_local() -> Rect2:
	return Rect2(border, map_size - border * 2.0)


# ------------------------------------------------------------------ colisiones

func _build_collisions(elements: Array) -> void:
	var body := StaticBody2D.new()
	body.name = "Colisiones"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var walk: Rect2 = get_walk_rect_local()
	var t: float = 400.0
	var specs: Array = [
		Rect2(walk.position.x - t, walk.position.y - t, walk.size.x + t * 2.0, t),
		Rect2(walk.position.x - t, walk.end.y, walk.size.x + t * 2.0, t),
		Rect2(walk.position.x - t, walk.position.y, t, walk.size.y),
		Rect2(walk.end.x, walk.position.y, t, walk.size.y),
	]
	for e in elements:
		var kind: String = String(e[0])
		if kind == "bldg" and bool(e[7]):
			specs.append(_rect(e, 1))
		elif kind == "roof" and bool(e[8]):
			specs.append(Rect2(float(e[1]), float(e[2]), float(e[3]), float(e[4])))
		elif kind == "poly" and bool(e[4]):
			var cp := CollisionPolygon2D.new()
			cp.polygon = _poly_points(e[3])
			body.add_child(cp)
		elif kind == "ell" and bool(e[7]):
			var ce := CollisionPolygon2D.new()
			ce.polygon = _ellipse(Vector2(float(e[3]), float(e[4])), float(e[5]), float(e[6]))
			body.add_child(ce)
	for r in specs:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = (r as Rect2).size
		shape.shape = rect
		shape.position = (r as Rect2).get_center()
		body.add_child(shape)


# ------------------------------------------------------------------ dibujo

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	for item in _items:
		var e: Array = item[2]
		var salt: int = int(item[1])
		match String(e[0]):
			"ground": _draw_ground(String(e[1]))
			"fill": _draw_fill(String(e[1]), _rect(e, 2), salt)
			"street": _draw_street(e, font)
			"path": _draw_path(e)
			"pond": _draw_pond(_rect(e, 1))
			"diamond": _draw_diamond(_pt(e, 1), float(e[3]))
			"label": _draw_ground_label(e, font)
			"fence": _draw_fence(_pt(e, 1), _pt(e, 3))
			"bldg": _draw_building(e, font, salt)
			"poly": _draw_poly(e)
			"ell": _draw_ell(e)
			"roof": _draw_roof(e)
			"stairs": _draw_stairs(_rect(e, 1))
			"mural": _draw_mural(_rect(e, 1), salt)
			"props": _draw_props(e, salt)
			"statue": _draw_statue(_pt(e, 1))
			"fountain": _draw_fountain(_pt(e, 1), float(e[3]))
			"tree": _draw_tree(_pt(e, 1), float(e[3]))
			"trees": _draw_trees(e)
	if ring_shade:
		var walk: Rect2 = get_walk_rect_local()
		var shade := Color(0.0, 0.0, 0.05, 0.34)
		draw_rect(Rect2(0, 0, map_size.x, walk.position.y), shade)
		draw_rect(Rect2(0, walk.end.y, map_size.x, map_size.y - walk.end.y), shade)
		draw_rect(Rect2(0, walk.position.y, walk.position.x, walk.size.y), shade)
		draw_rect(Rect2(walk.end.x, walk.position.y, map_size.x - walk.end.x, walk.size.y), shade)
		draw_rect(walk, Color(0.08, 0.09, 0.12, 0.9), false, 8.0)


func _rect(e: Array, i: int) -> Rect2:
	return Rect2(float(e[i]) * map_size.x, float(e[i + 1]) * map_size.y, float(e[i + 2]) * map_size.x, float(e[i + 3]) * map_size.y)


func _pt(e: Array, i: int) -> Vector2:
	return Vector2(float(e[i]) * map_size.x, float(e[i + 1]) * map_size.y)


func _seeded(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(layout_key) + salt * 7919
	return rng


## Puntitos de color repartidos por un rectángulo (textura de pasto, asfalto, tierra...).
func _speckle(r: Rect2, c1: Color, c2: Color, area_per: float, salt: int) -> void:
	var rng := _seeded(salt)
	var n: int = mini(int(r.get_area() / area_per), 3500)
	for i in n:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x - 8.0), rng.randf_range(r.position.y, r.end.y - 6.0))
		draw_rect(Rect2(p, Vector2(rng.randf_range(4.0, 9.0), rng.randf_range(3.0, 6.0))), c1 if rng.randf() < 0.5 else c2)


func _joints(r: Rect2, step: float, color: Color) -> void:
	var x: float = r.position.x + step
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), color, 2.0)
		x += step
	var y: float = r.position.y + step
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), color, 2.0)
		y += step


func _brick_joints(r: Rect2, step: float, color: Color) -> void:
	var y: float = r.position.y
	var row: int = 0
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), color, 2.0)
		var x: float = r.position.x + (step if row % 2 == 0 else step * 0.5)
		while x < r.end.x:
			draw_line(Vector2(x, y), Vector2(x, minf(y + step * 0.5, r.end.y)), color, 2.0)
			x += step
		y += step * 0.5
		row += 1


func _draw_ground(kind: String) -> void:
	_draw_fill(kind, Rect2(Vector2.ZERO, map_size), 0)


func _draw_fill(kind: String, r: Rect2, salt: int) -> void:
	match kind:
		"lawn":
			draw_rect(r, Color(0.37, 0.60, 0.31))
			_speckle(r, Color(0.30, 0.52, 0.25, 0.8), Color(0.47, 0.70, 0.38, 0.7), 2200.0, salt)
		"garden":
			draw_rect(r, Color(0.32, 0.55, 0.28))
			_speckle(r, Color(0.85, 0.35, 0.40, 0.9), Color(0.95, 0.80, 0.30, 0.9), 3000.0, salt)
		"stone":
			draw_rect(r, Color(0.80, 0.78, 0.72))
			_joints(r, 110.0, Color(0.66, 0.64, 0.58, 0.8))
		"concrete":
			draw_rect(r, Color(0.70, 0.71, 0.72))
			_joints(r, 170.0, Color(0.58, 0.59, 0.60, 0.8))
		"brick":
			draw_rect(r, Color(0.66, 0.40, 0.32))
			_brick_joints(r, 56.0, Color(0.45, 0.25, 0.20, 0.7))
		"asphalt":
			draw_rect(r, Color(0.24, 0.25, 0.28))
			_speckle(r, Color(0.30, 0.31, 0.34, 0.8), Color(0.18, 0.19, 0.21, 0.8), 3000.0, salt)
		"gravel":
			draw_rect(r, Color(0.68, 0.64, 0.56))
			_speckle(r, Color(0.55, 0.51, 0.44, 0.9), Color(0.80, 0.77, 0.70, 0.9), 1800.0, salt)
		"dirt":
			draw_rect(r, Color(0.55, 0.44, 0.30))
			_speckle(r, Color(0.45, 0.35, 0.23, 0.9), Color(0.65, 0.54, 0.38, 0.8), 2000.0, salt)
		"sand":
			draw_rect(r, Color(0.86, 0.78, 0.58))
			_speckle(r, Color(0.78, 0.69, 0.48, 0.9), Color(0.93, 0.87, 0.70, 0.9), 2000.0, salt)
		"water":
			draw_rect(r, Color(0.27, 0.53, 0.72))
			var rng := _seeded(salt)
			for i in int(r.get_area() / 30000.0) + 4:
				var p := Vector2(rng.randf_range(r.position.x + 20, r.end.x - 90), rng.randf_range(r.position.y + 20, r.end.y - 20))
				draw_line(p, p + Vector2(rng.randf_range(30.0, 80.0), 0.0), Color(0.75, 0.90, 1.0, 0.55), 3.0)
			draw_rect(r, Color(0.85, 0.85, 0.80), false, 10.0)
		"track":
			_draw_track(r)
		"pitch":
			_draw_pitch(r)
		"court":
			_draw_court(r)
		_:
			draw_rect(r, Color(0.5, 0.5, 0.5))


func _draw_track(r: Rect2) -> void:
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color(0.72, 0.31, 0.24)
	outer.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(outer, r)
	var lane: float = r.size.y * 0.16
	for k in 3:
		var line := StyleBoxFlat.new()
		line.draw_center = false
		line.set_border_width_all(3)
		line.border_color = Color(1, 1, 1, 0.75)
		line.set_corner_radius_all(int((r.size.y - 2.0 * lane * (k + 1) * 0.5) * 0.5))
		draw_style_box(line, r.grow(-lane * 0.5 * (k + 1)))
	var inner: Rect2 = r.grow(-lane * 2.0)
	var infield := StyleBoxFlat.new()
	infield.bg_color = Color(0.30, 0.55, 0.28)
	infield.set_corner_radius_all(int(inner.size.y * 0.5))
	draw_style_box(infield, inner)


func _draw_pitch(r: Rect2) -> void:
	var stripes: int = 12
	for i in stripes:
		var c := Color(0.27, 0.55, 0.26) if i % 2 == 0 else Color(0.31, 0.60, 0.29)
		draw_rect(Rect2(r.position.x + r.size.x * i / stripes, r.position.y, r.size.x / stripes + 1.0, r.size.y), c)
	var white := Color(1, 1, 1, 0.85)
	var inner: Rect2 = r.grow(-r.size.y * 0.04)
	draw_rect(inner, white, false, 4.0)
	draw_line(Vector2(inner.get_center().x, inner.position.y), Vector2(inner.get_center().x, inner.end.y), white, 4.0)
	draw_arc(inner.get_center(), inner.size.y * 0.14, 0.0, TAU, 40, white, 4.0)
	var box := Vector2(inner.size.x * 0.14, inner.size.y * 0.5)
	draw_rect(Rect2(inner.position.x, inner.get_center().y - box.y * 0.5, box.x, box.y), white, false, 4.0)
	draw_rect(Rect2(inner.end.x - box.x, inner.get_center().y - box.y * 0.5, box.x, box.y), white, false, 4.0)


func _draw_court(r: Rect2) -> void:
	draw_rect(r, Color(0.24, 0.42, 0.62))
	var white := Color(1, 1, 1, 0.85)
	var inner: Rect2 = r.grow(-minf(r.size.x, r.size.y) * 0.06)
	draw_rect(inner, white, false, 3.0)
	draw_line(Vector2(inner.get_center().x, inner.position.y), Vector2(inner.get_center().x, inner.end.y), white, 3.0)
	draw_arc(inner.get_center(), inner.size.y * 0.16, 0.0, TAU, 32, white, 3.0)


func _draw_street(e: Array, font: Font) -> void:
	var r: Rect2 = _rect(e, 1)
	var horizontal: bool = String(e[5]) == "h"
	draw_rect(r, Color(0.23, 0.24, 0.27))
	_speckle(r, Color(0.30, 0.31, 0.34, 0.8), Color(0.18, 0.19, 0.21, 0.8), 3500.0, 3)
	var walk := Color(0.78, 0.76, 0.70)
	var curb: float = 34.0
	if horizontal:
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, curb), walk)
		draw_rect(Rect2(r.position.x, r.end.y - curb, r.size.x, curb), walk)
		var x: float = r.position.x + 20.0
		while x < r.end.x:
			draw_rect(Rect2(x, r.get_center().y - 4.0, 70.0, 8.0), Color(0.90, 0.75, 0.20))
			x += 150.0
	else:
		draw_rect(Rect2(r.position.x, r.position.y, curb, r.size.y), walk)
		draw_rect(Rect2(r.end.x - curb, r.position.y, curb, r.size.y), walk)
		var y: float = r.position.y + 20.0
		while y < r.end.y:
			draw_rect(Rect2(r.get_center().x - 4.0, y, 8.0, 70.0), Color(0.90, 0.75, 0.20))
			y += 150.0
	var name_text: String = String(e[6])
	if name_text != "":
		var pos: Vector2 = r.get_center() + (Vector2(-300.0, 60.0) if horizontal else Vector2(40.0, 0.0))
		draw_string(font, pos, name_text, HORIZONTAL_ALIGNMENT_LEFT, 600.0, 30, Color(1, 1, 1, 0.55))


func _draw_path(e: Array) -> void:
	var style: String = String(e[1])
	var width: float = float(e[2])
	var coords: Array = e[3]
	var pts := PackedVector2Array()
	for i in range(0, coords.size() - 1, 2):
		pts.append(Vector2(float(coords[i]) * map_size.x, float(coords[i + 1]) * map_size.y))
	var base := Color(0.88, 0.86, 0.80)
	var edge := Color(0.62, 0.60, 0.54)
	if style == "brick":
		base = Color(0.72, 0.44, 0.35)
		edge = Color(0.45, 0.26, 0.20)
	elif style == "dirt":
		base = Color(0.64, 0.52, 0.36)
		edge = Color(0.48, 0.38, 0.26)
	draw_polyline(pts, edge, width + 8.0, true)
	draw_polyline(pts, base, width, true)


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 48:
		var a: float = TAU * i / 48.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_pond(r: Rect2) -> void:
	var c: Vector2 = r.get_center()
	draw_colored_polygon(_ellipse(c, r.size.x * 0.5 + 14.0, r.size.y * 0.5 + 14.0), Color(0.80, 0.80, 0.74))
	draw_colored_polygon(_ellipse(c, r.size.x * 0.5, r.size.y * 0.5), Color(0.27, 0.53, 0.72))
	draw_colored_polygon(_ellipse(c + Vector2(-r.size.x * 0.08, -r.size.y * 0.1), r.size.x * 0.3, r.size.y * 0.25), Color(0.40, 0.66, 0.84, 0.6))
	for i in 5:
		var a: float = TAU * i / 5.0 + 0.4
		var p: Vector2 = c + Vector2(cos(a) * r.size.x * 0.22, sin(a) * r.size.y * 0.2)
		draw_line(p, p + Vector2(36, 0), Color(0.85, 0.95, 1.0, 0.6), 3.0)


func _draw_diamond(c: Vector2, radius: float) -> void:
	draw_circle(c, radius, Color(0.34, 0.58, 0.30))
	var pts := PackedVector2Array([c + Vector2(0, -radius * 0.62), c + Vector2(radius * 0.62, 0), c + Vector2(0, radius * 0.62), c + Vector2(-radius * 0.62, 0)])
	draw_colored_polygon(pts, Color(0.66, 0.50, 0.33))
	var inner := PackedVector2Array([c + Vector2(0, -radius * 0.38), c + Vector2(radius * 0.38, 0), c + Vector2(0, radius * 0.38), c + Vector2(-radius * 0.38, 0)])
	draw_colored_polygon(inner, Color(0.38, 0.62, 0.33))
	for p in pts:
		draw_rect(Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color(1, 1, 1))
	draw_arc(c, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.8), 4.0)


func _draw_ground_label(e: Array, font: Font) -> void:
	var size_px: int = int(e[4])
	var text: String = String(e[3])
	var pos: Vector2 = _pt(e, 1) + Vector2(-map_size.x * 0.3, 0.0)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, map_size.x * 0.6, size_px, Color(0.35, 0.32, 0.28, float(e[5])))


func _draw_fence(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(0.20, 0.22, 0.25), 6.0)
	var length: float = a.distance_to(b)
	var steps: int = int(length / 70.0)
	for i in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / maxf(1.0, float(steps)))
		draw_circle(p, 9.0, Color(0.12, 0.13, 0.15))


func _draw_stairs(r: Rect2) -> void:
	draw_rect(r, Color(0.82, 0.82, 0.80))
	var y: float = r.position.y
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.55, 0.55, 0.53), 3.0)
		y += 26.0


func _draw_mural(r: Rect2, salt: int) -> void:
	var rng := _seeded(salt)
	var palette: Array = [Color(0.85, 0.25, 0.22), Color(0.95, 0.75, 0.2), Color(0.2, 0.45, 0.75), Color(0.25, 0.6, 0.35), Color(0.55, 0.3, 0.6), Color(0.9, 0.5, 0.15)]
	var n: int = maxi(3, int(r.size.x / 110.0))
	var w: float = r.size.x / n
	for i in n:
		var c: Color = palette[rng.randi() % palette.size()]
		var panel := Rect2(r.position.x + w * i, r.position.y, w - 6.0, r.size.y)
		draw_rect(panel, c)
		draw_circle(panel.get_center() + Vector2(0, -panel.size.y * 0.15), minf(panel.size.x, panel.size.y) * 0.22, Color(0.96, 0.85, 0.72))
		draw_rect(Rect2(panel.position.x + panel.size.x * 0.18, panel.get_center().y + panel.size.y * 0.05, panel.size.x * 0.64, panel.size.y * 0.3), c.darkened(0.35))


func _draw_building(e: Array, font: Font, salt: int) -> void:
	var r: Rect2 = _rect(e, 1)
	var style: String = String(e[5])
	var label: String = String(e[6])
	var shadow_off: float = 70.0 if style == "tower" else 34.0
	draw_rect(Rect2(r.position + Vector2(shadow_off, shadow_off), r.size), Color(0, 0, 0, 0.26))
	var inset: float = clampf(minf(r.size.x, r.size.y) * 0.1, 10.0, 40.0)
	match style:
		"tower":
			draw_rect(r, Color(0.94, 0.94, 0.94))
			draw_rect(r, Color(0.42, 0.42, 0.46), false, 5.0)
			draw_rect(r.grow(-inset), Color(0.86, 0.86, 0.88))
			draw_rect(r.grow(-inset * 2.2), Color(0.78, 0.78, 0.82))
			draw_rect(r.grow(-inset * 3.2), Color(0.70, 0.72, 0.78))
		"brick":
			draw_rect(r, Color(0.68, 0.40, 0.32))
			_brick_joints(r, 44.0, Color(0.48, 0.27, 0.21, 0.55))
			draw_rect(r, Color(0.35, 0.20, 0.16), false, 5.0)
			draw_rect(r.grow(-inset), Color(0.60, 0.35, 0.28), false, 4.0)
		"glass":
			draw_rect(r, Color(0.46, 0.68, 0.80))
			_joints(r, 64.0, Color(0.85, 0.94, 0.98, 0.7))
			draw_rect(r, Color(0.25, 0.35, 0.42), false, 5.0)
		"heritage":
			draw_rect(r, Color(0.95, 0.93, 0.87))
			draw_rect(r.grow(-inset), Color(0.72, 0.36, 0.26))
			draw_line(Vector2(r.position.x + inset, r.get_center().y), Vector2(r.end.x - inset, r.get_center().y), Color(0.50, 0.22, 0.16), 6.0)
			draw_rect(r, Color(0.45, 0.40, 0.34), false, 5.0)
		"dome":
			draw_rect(r, Color(0.94, 0.93, 0.89))
			draw_rect(r, Color(0.45, 0.43, 0.40), false, 5.0)
			var c: Vector2 = r.get_center()
			var rad: float = minf(r.size.x, r.size.y) * 0.32
			draw_circle(c + Vector2(10, 10), rad, Color(0, 0, 0, 0.22))
			draw_circle(c, rad, Color(0.62, 0.68, 0.74))
			draw_circle(c, rad * 0.78, Color(0.74, 0.79, 0.84))
			draw_rect(Rect2(c.x - rad * 0.09, c.y - rad, rad * 0.18, rad * 2.0), Color(0.25, 0.30, 0.36))
		"library":
			draw_rect(r, Color(0.93, 0.93, 0.91))
			draw_rect(r, Color(0.45, 0.45, 0.48), false, 5.0)
			var sky: Rect2 = Rect2(r.position + r.size * 0.25, r.size * 0.5)
			draw_rect(sky, Color(0.52, 0.74, 0.84))
			_joints(sky, 54.0, Color(0.9, 0.96, 1.0, 0.7))
			draw_rect(sky, Color(0.30, 0.40, 0.46), false, 4.0)
		"gym":
			draw_rect(r, Color(0.80, 0.82, 0.85))
			var x: float = r.position.x + 60.0
			while x < r.end.x:
				draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0.60, 0.62, 0.66), 4.0)
				x += 70.0
			draw_rect(r, Color(0.38, 0.40, 0.44), false, 5.0)
		"chapel":
			draw_rect(r, Color(0.94, 0.91, 0.82))
			var cx: Rect2 = Rect2(r.position.x + r.size.x * 0.38, r.position.y, r.size.x * 0.24, r.size.y)
			draw_rect(cx, Color(0.62, 0.32, 0.24))
			draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.36, r.size.x, r.size.y * 0.26), Color(0.62, 0.32, 0.24))
			draw_rect(r, Color(0.45, 0.40, 0.34), false, 5.0)
		"hospital":
			draw_rect(r, Color(0.95, 0.95, 0.95))
			draw_rect(r, Color(0.45, 0.45, 0.48), false, 5.0)
			draw_rect(r.grow(-inset), Color(0.88, 0.89, 0.91))
			var cc: Vector2 = r.get_center()
			draw_rect(Rect2(cc.x - 14.0, cc.y - 44.0, 28.0, 88.0), Color(0.82, 0.15, 0.15))
			draw_rect(Rect2(cc.x - 44.0, cc.y - 14.0, 88.0, 28.0), Color(0.82, 0.15, 0.15))
		"pavilion":
			draw_rect(r, Color(0.46, 0.48, 0.52))
			draw_rect(r, Color(0.25, 0.26, 0.30), false, 5.0)
			draw_rect(r.grow(-inset), Color(0.52, 0.54, 0.58))
		"greenhouse":
			draw_rect(r, Color(0.62, 0.82, 0.70, 0.95))
			_joints(r, 50.0, Color(1, 1, 1, 0.65))
			draw_rect(r, Color(0.30, 0.42, 0.34), false, 5.0)
		"stand":
			draw_rect(r, Color(0.74, 0.74, 0.76))
			var step: float = 30.0
			var y: float = r.position.y + step
			while y < r.end.y:
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.50, 0.50, 0.54), 4.0)
				y += step
			draw_rect(r, Color(0.30, 0.30, 0.34), false, 5.0)
		_:
			# edificio blanco típico del campus (pañete blanco, volumen simple)
			draw_rect(r, Color(0.93, 0.93, 0.91))
			draw_rect(r, Color(0.45, 0.45, 0.48), false, 5.0)
			draw_rect(r.grow(-inset), Color(0.87, 0.87, 0.85))
			var rng := _seeded(salt)
			for i in 4:
				var u := Vector2(rng.randf_range(r.position.x + inset * 2.0, r.end.x - inset * 3.0), rng.randf_range(r.position.y + inset * 2.0, r.end.y - inset * 3.0))
				draw_rect(Rect2(u, Vector2(26, 20)), Color(0.72, 0.72, 0.74))
	# franja de fachada (da relieve) con ventanas
	if style in ["white", "brick", "heritage", "chapel", ""] or style == "white":
		var strip := Rect2(r.position.x, r.end.y - 26.0, r.size.x, 26.0)
		if r.size.y > 80.0:
			draw_rect(strip, Color(0.76, 0.76, 0.74) if style != "brick" else Color(0.55, 0.32, 0.26))
			var wx: float = strip.position.x + 14.0
			while wx < strip.end.x - 20.0:
				draw_rect(Rect2(wx, strip.position.y + 7.0, 16.0, 12.0), Color(0.30, 0.40, 0.52))
				wx += 34.0
	if label != "":
		var fs: int = int(clampf(minf(40.0, r.size.x / (float(label.length()) * 0.56)), 14.0, 40.0))
		var pos := Vector2(r.position.x, r.get_center().y + fs * 0.35)
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 8, Color(1, 1, 1, 0.9))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.10, 0.12, 0.18))


func _draw_tree(c: Vector2, radius: float) -> void:
	draw_circle(c + Vector2(radius * 0.25, radius * 0.25), radius, Color(0, 0, 0, 0.22))
	draw_circle(c, radius, Color(0.15, 0.36, 0.17))
	draw_circle(c + Vector2(-radius * 0.08, -radius * 0.08), radius * 0.8, Color(0.21, 0.46, 0.21))
	draw_circle(c + Vector2(-radius * 0.25, -radius * 0.3), radius * 0.42, Color(0.32, 0.60, 0.30, 0.85))


func _draw_trees(e: Array) -> void:
	var r: Rect2 = _rect(e, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e[6]) * 104729 + hash(layout_key)
	for i in int(e[5]):
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		_draw_tree(p, rng.randf_range(42.0, 72.0))


func _draw_statue(c: Vector2) -> void:
	draw_circle(c + Vector2(10, 10), 44.0, Color(0, 0, 0, 0.25))
	draw_circle(c, 42.0, Color(0.62, 0.62, 0.64))
	draw_circle(c, 28.0, Color(0.46, 0.46, 0.50))
	draw_circle(c, 11.0, Color(0.30, 0.30, 0.34))


func _draw_fountain(c: Vector2, radius: float) -> void:
	draw_circle(c, radius + 14.0, Color(0.80, 0.80, 0.74))
	draw_circle(c, radius, Color(0.30, 0.58, 0.76))
	draw_arc(c, radius * 0.6, 0.0, TAU, 32, Color(0.85, 0.95, 1.0, 0.8), 4.0)
	draw_circle(c, radius * 0.18, Color(0.92, 0.97, 1.0))


func _draw_props(e: Array, salt: int) -> void:
	var kind: String = String(e[1])
	var r: Rect2 = _rect(e, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e[7]) * 15485863 + hash(layout_key)
	for i in int(e[6]):
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		match kind:
			"bench":
				draw_rect(Rect2(p + Vector2(4, 6), Vector2(76, 22)), Color(0, 0, 0, 0.22))
				draw_rect(Rect2(p, Vector2(76, 22)), Color(0.55, 0.38, 0.22))
				draw_line(p + Vector2(0, 11), p + Vector2(76, 11), Color(0.38, 0.25, 0.14), 3.0)
			"lamp":
				draw_circle(p, 34.0, Color(1.0, 0.92, 0.55, 0.16))
				draw_circle(p, 9.0, Color(0.95, 0.85, 0.35))
				draw_circle(p, 4.0, Color(0.25, 0.25, 0.28))
			"stall":
				var c: Color = [Color(0.88, 0.25, 0.22), Color(0.95, 0.72, 0.18), Color(0.22, 0.52, 0.80), Color(0.30, 0.65, 0.38)][rng.randi() % 4]
				draw_rect(Rect2(p + Vector2(8, 8), Vector2(100, 64)), Color(0, 0, 0, 0.22))
				draw_rect(Rect2(p, Vector2(100, 64)), Color(0.95, 0.95, 0.92))
				for k in 5:
					draw_rect(Rect2(p.x + k * 20.0, p.y, 20, 64), c if k % 2 == 0 else Color(1, 1, 1, 0.9))
				draw_rect(Rect2(p, Vector2(100, 64)), Color(0.25, 0.25, 0.28), false, 3.0)
			"bush":
				draw_circle(p + Vector2(5, 5), 28.0, Color(0, 0, 0, 0.2))
				draw_circle(p, 28.0, Color(0.20, 0.46, 0.22))
				draw_circle(p + Vector2(-6, -7), 15.0, Color(0.32, 0.60, 0.30))
			"flowers":
				for k in 7:
					draw_circle(p + Vector2(rng.randf_range(-40, 40), rng.randf_range(-30, 30)), 7.0, [Color(0.92, 0.35, 0.45), Color(0.98, 0.82, 0.25), Color(0.95, 0.95, 0.95), Color(0.65, 0.40, 0.80)][rng.randi() % 4])
			"bike":
				draw_rect(Rect2(p, Vector2(84, 14)), Color(0.35, 0.37, 0.40))
				for k in 5:
					draw_line(p + Vector2(8 + k * 16, 0), p + Vector2(8 + k * 16, 14), Color(0.8, 0.8, 0.82), 3.0)
			"car":
				var cc: Color = [Color(0.80, 0.82, 0.85), Color(0.15, 0.18, 0.25), Color(0.75, 0.15, 0.15), Color(0.9, 0.9, 0.3)][rng.randi() % 4]
				draw_rect(Rect2(p + Vector2(6, 6), Vector2(130, 62)), Color(0, 0, 0, 0.25))
				draw_rect(Rect2(p, Vector2(130, 62)), cc)
				draw_rect(Rect2(p + Vector2(86, 8), Vector2(26, 46)), Color(0.55, 0.72, 0.82))
				draw_rect(Rect2(p, Vector2(130, 62)), Color(0.1, 0.1, 0.12), false, 3.0)


# ------------------------------------------------------------------ formas libres (coordenadas en píxeles)

func _poly_points(flat: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return pts


## ["poly", relleno "#hex", borde "#hex", [x0,y0,x1,y1...] px, sólido, sombra]
func _draw_poly(e: Array) -> void:
	var pts: PackedVector2Array = _poly_points(e[3])
	if bool(e[5]):
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(34.0, 40.0))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.24))
	draw_colored_polygon(pts, Color.html(String(e[1])))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color.html(String(e[2])), 7.0)


## ["ell", relleno, borde, cx, cy, rx, ry, sólido, sombra]
func _draw_ell(e: Array) -> void:
	var pts: PackedVector2Array = _ellipse(Vector2(float(e[3]), float(e[4])), float(e[5]), float(e[6]))
	if bool(e[8]):
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(26.0, 30.0))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.22))
	draw_colored_polygon(pts, Color.html(String(e[1])))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color.html(String(e[2])), 6.0)


## Techo de lámina o teja con franjas: ["roof", x, y, w, h, base, franja, "h"|"v", sólido, "rótulo"]
func _draw_roof(e: Array) -> void:
	var r := Rect2(float(e[1]), float(e[2]), float(e[3]), float(e[4]))
	var base := Color.html(String(e[5]))
	var stripe := Color.html(String(e[6]))
	var horizontal: bool = String(e[7]) == "h"
	draw_rect(Rect2(r.position + Vector2(30.0, 36.0), r.size), Color(0, 0, 0, 0.24))
	draw_rect(r, base)
	var step: float = 46.0
	var t: float = step * 0.5
	var span: float = r.size.y if horizontal else r.size.x
	while t < span:
		if horizontal:
			draw_rect(Rect2(r.position.x, r.position.y + t, r.size.x, step * 0.35), stripe)
		else:
			draw_rect(Rect2(r.position.x + t, r.position.y, step * 0.35, r.size.y), stripe)
		t += step
	draw_rect(r, base.darkened(0.45), false, 6.0)
	if e.size() > 9 and String(e[9]) != "":
		var font: Font = ThemeDB.fallback_font
		var fs: int = 34
		var pos := Vector2(r.position.x, r.get_center().y + 12.0)
		draw_string_outline(font, pos, String(e[9]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 8, Color(0, 0, 0, 0.9))
		draw_string(font, pos, String(e[9]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1))
