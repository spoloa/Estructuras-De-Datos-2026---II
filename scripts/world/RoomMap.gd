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
## ---------------------------------------------------------------------------------------------
## SISTEMAS DE COORDENADAS (dos convenciones, no se mezclan):
##   NORMALIZADAS 0..1 (se multiplican por map_size):  ground fill street path bldg mural stairs
##       trees tree pond fountain statue diamond props fence label arcade building2 greenroof
##       sawtooth metalroof planter bleachers
##   PÍXELES ABSOLUTOS (en el lienzo 5600x3200):        poly ell roof
## ---------------------------------------------------------------------------------------------
##
## ELEMENTOS ORIGINALES (nombre y aridad NO cambian; sólo se enriqueció su dibujo):
##   ["ground", kind]                          fondo de todo el mapa
##   ["fill", kind, x, y, w, h]                lawn stone brick asphalt concrete gravel dirt sand garden water track pitch court
##   ["street", x, y, w, h, "h"|"v", nombre]   calle con andenes y línea central
##   ["path", style, ancho_px, [x0,y0,x1,y1..]] sendero (stone, brick, dirt)
##   ["bldg", x, y, w, h, style, "rótulo", solid]  edificio (white tower brick glass heritage dome library gym chapel hospital pavilion greenhouse stand)
##   ["mural", x, y, w, h]  ["stairs", x, y, w, h]
##   ["trees", x, y, w, h, cantidad, semilla]  (arbolado con variación por instancia: tamaño y tono de copa jittereados con la semilla)  ["tree", x, y, radio_px]
##   ["pond", x, y, w, h]  ["fountain", x, y, radio_px]  ["statue", x, y]  ["diamond", x, y, radio_px]
##   ["props", kind, x, y, w, h, cantidad, semilla]  bench lamp stall bush flowers bike car
##   ["fence", x0, y0, x1, y1]  ["label", x, y, "texto", tamaño, alpha]
##   ["poly", relleno#hex, borde#hex, [x0,y0,...] px, sólido, sombra]   (PÍXELES)
##   ["ell", relleno#hex, borde#hex, cx, cy, rx, ry, sólido, sombra]    (PÍXELES)
##   ["roof", x, y, w, h, base#hex, franja#hex, "h"|"v", sólido, "rótulo"]  (PÍXELES) teja/lámina con franjas + costillas + cumbrera
##
## ELEMENTOS NUEVOS (añadidos en esta iteración; aridad fija, documentada abajo):
##   ["building2", x, y, w, h, cuerpo#hex, pisos, ventanas_por_fila, techo, "rótulo", solid]
##        (NORM) edificio paramétrico con volumen cenital: sombra proyectada, cornisa/parapeto,
##        filas regulares de ventanas iluminadas, juntas. techo = "flat"|"gable"|"clay"|"green".
##        pisos = nº de filas de ventanas; ventanas_por_fila = nº por fila. solid → colisión.
##   ["arcade", x, y, w, h, n_arcos]   (NORM) columnata de arcos blancos de medio punto sobre
##        fachada de ladrillo (Económicas). DECORATIVO (no sólido).
##   ["greenroof", x, y, w, h, "flat"|"gable"|"dome", solid]  (NORM) cubierta verde plantada
##        (CyT / Comedor). solid → colisión rectangular.
##   ["sawtooth", x, y, w, h, n_dientes, solid]  (NORM) cubierta en serrucho con lucernarios
##        acristalados inclinados (Ingeniería 401). solid → colisión rectangular.
##   ["metalroof", x, y, w, h, cols, rows, solid]  (NORM) cubierta metálica con rejilla de
##        tragaluces (coliseo). solid → colisión rectangular.
##   ["planter", x, y, w, h]   (NORM) jardinera con borde de ladrillo, tierra y arbustos. DECORATIVO.
##   ["bleachers", x, y, w, h, "h"|"v"]  (NORM) gradería escalonada. DECORATIVO.

## Tamaño y posición del dibujo de las salas del campus (cabe dentro de los muros de la escena Main).
const FULL_SIZE := Vector2(5600.0, 3200.0)
const BORDER := Vector2(300.0, 300.0)
const CENTER := Vector2(142.0, 308.0)

const LAYERS := {
	"ground": 0, "fill": 1, "street": 2, "path": 3, "pond": 3, "diamond": 3, "label": 3, "fence": 4,
	"bldg": 6, "building2": 6, "poly": 6, "ell": 5, "roof": 6, "greenroof": 6, "sawtooth": 6, "metalroof": 6, "arcade": 6,
	"stairs": 7, "mural": 7, "bleachers": 7, "planter": 8, "props": 8, "statue": 8, "fountain": 8, "tree": 9, "trees": 9,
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
#
## HUECO DE PUERTA (door gap) — regla de colisión y defensa en profundidad.
##
## CampusRun coloca cada puerta en el CENTRO de una pared de la zona caminable; el mapa es
## procedural y puede conectar por cualquiera de los 4 lados con el vecino. Si un elemento
## solid=true cae encima de ese centro, su colisión (que NUNCA se desactiva, a diferencia del
## panel de la Door) tapa la puerta y deja el nodo vecino inalcanzable.
##
## Por eso _build_collisions NO debe poner colisión dentro de las 4 bandas de hueco de puerta.
## Primera línea de defensa: los layouts de CampusLayouts dejan esos huecos libres de sólidos.
## Segunda línea (ESTA función): al construir la colisión de cada sólido RECTANGULAR
## (bldg/building2/greenroof/sawtooth/metalroof/roof), se RECORTA la parte que cae dentro de una
## banda de hueco partiéndola en los sub-rects que quedan fuera (_subtract_gaps). Un sólido que
## cruce el hueco se parte en dos dejando paso central; uno que sólo lo roce se reduce.
## Las 4 PAREDES PERIMETRALES en anillo NO se recortan (son el borde de la sala, no tapan puertas:
## el hueco de la puerta queda por dentro de ellas, donde la Door abre su propio panel).
## Para poly/ell (formas libres) el recorte rectangular no aplica; su hueco se garantiza sólo en
## el layout (CampusLayouts) y el validador Python lo verifica.
##
## Geometría de las bandas (idéntica al probe _probe_doorgaps.py), normalizada a map_size:
##   arriba  x[0.42,0.58] y[0.09375,0.21375]   abajo x[0.42,0.58] y[0.78625,0.90625]
##   izq     y[0.42,0.58] x[0.05357,0.17357]   der   y[0.42,0.58] x[0.77286,0.94643]

## Las 4 bandas de hueco de puerta en coordenadas LOCALES (px = normalizado * map_size).
func _door_gap_bands() -> Array:
	var bl: float = BORDER.x / FULL_SIZE.x          # 0.05357 borde izq normalizado
	var bt: float = BORDER.y / FULL_SIZE.y          # 0.09375 borde sup normalizado
	var depth := Vector2(0.12 * map_size.x, 0.12 * map_size.y)
	var lat0: float = 0.42
	var lat1: float = 0.58
	var top: float = bt * map_size.y
	var bottom: float = (1.0 - bt) * map_size.y
	var left: float = bl * map_size.x
	var right: float = (1.0 - bl) * map_size.x
	return [
		Rect2(lat0 * map_size.x, top, (lat1 - lat0) * map_size.x, depth.y),
		Rect2(lat0 * map_size.x, bottom - depth.y, (lat1 - lat0) * map_size.x, depth.y),
		Rect2(left, lat0 * map_size.y, depth.x, (lat1 - lat0) * map_size.y),
		Rect2(right - depth.x, lat0 * map_size.y, depth.x, (lat1 - lat0) * map_size.y),
	]


## Resta las bandas de hueco a un rect sólido y devuelve los sub-rects que quedan FUERA de todas
## las bandas. Recorta banda a banda: cada paso parte los rects vigentes en los trozos que no
## solapan con esa banda. Así un edificio que cruza el hueco central queda partido en dos alas.
func _subtract_gaps(r: Rect2, bands: Array) -> Array:
	var pieces: Array = [r]
	for band in bands:
		var next: Array = []
		for p in pieces:
			next.append_array(_subtract_one(p, band))
		pieces = next
	return pieces


## Resta un solo rect (band) de otro (r). Devuelve [r] si no se solapan; si se solapan, devuelve
## los trozos de r fuera de band (hasta 4: izquierda, derecha, arriba, abajo de la intersección).
func _subtract_one(r: Rect2, band: Rect2) -> Array:
	var inter: Rect2 = r.intersection(band)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return [r]
	var out: Array = []
	# franja izquierda
	if inter.position.x > r.position.x:
		out.append(Rect2(r.position.x, r.position.y, inter.position.x - r.position.x, r.size.y))
	# franja derecha
	if inter.end.x < r.end.x:
		out.append(Rect2(inter.end.x, r.position.y, r.end.x - inter.end.x, r.size.y))
	# franja superior (sólo en la banda central x de la intersección)
	if inter.position.y > r.position.y:
		out.append(Rect2(inter.position.x, r.position.y, inter.size.x, inter.position.y - r.position.y))
	# franja inferior
	if inter.end.y < r.end.y:
		out.append(Rect2(inter.position.x, inter.end.y, inter.size.x, r.end.y - inter.end.y))
	return out


func _build_collisions(elements: Array) -> void:
	var body := StaticBody2D.new()
	body.name = "Colisiones"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var walk: Rect2 = get_walk_rect_local()
	var t: float = 400.0
	# Paredes perimetrales en anillo: SIEMPRE, sin recorte.
	var walls: Array = [
		Rect2(walk.position.x - t, walk.position.y - t, walk.size.x + t * 2.0, t),
		Rect2(walk.position.x - t, walk.end.y, walk.size.x + t * 2.0, t),
		Rect2(walk.position.x - t, walk.position.y, t, walk.size.y),
		Rect2(walk.end.x, walk.position.y, t, walk.size.y),
	]
	# Sólidos rectangulares: se recortan contra las bandas de hueco de puerta.
	var solids: Array = []
	for e in elements:
		var kind: String = String(e[0])
		if kind == "bldg" and bool(e[7]):
			solids.append(_rect(e, 1))
		elif kind == "building2" and bool(e[10]):
			solids.append(_rect(e, 1))
		elif kind == "greenroof" and bool(e[6]):
			solids.append(_rect(e, 1))
		elif kind == "sawtooth" and bool(e[6]):
			solids.append(_rect(e, 1))
		elif kind == "metalroof" and bool(e[7]):
			solids.append(_rect(e, 1))
		elif kind == "roof" and bool(e[8]):
			solids.append(Rect2(float(e[1]), float(e[2]), float(e[3]), float(e[4])))
		elif kind == "poly" and bool(e[4]):
			var cp := CollisionPolygon2D.new()
			cp.polygon = _poly_points(e[3])
			body.add_child(cp)
		elif kind == "ell" and bool(e[7]):
			var ce := CollisionPolygon2D.new()
			ce.polygon = _ellipse(Vector2(float(e[3]), float(e[4])), float(e[5]), float(e[6]))
			body.add_child(ce)
	var bands: Array = _door_gap_bands()
	var specs: Array = walls.duplicate()
	for s in solids:
		specs.append_array(_subtract_gaps(s, bands))
	for r in specs:
		var rr: Rect2 = r
		if rr.size.x <= 0.0 or rr.size.y <= 0.0:
			continue
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = rr.size
		shape.shape = rect
		shape.position = rr.get_center()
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
			"building2": _draw_building2(e, font, salt)
			"arcade": _draw_arcade(_rect(e, 1), int(e[5]))
			"poly": _draw_poly(e)
			"ell": _draw_ell(e)
			"roof": _draw_roof(e)
			"greenroof": _draw_greenroof(_rect(e, 1), String(e[5]))
			"sawtooth": _draw_sawtooth(_rect(e, 1), int(e[5]))
			"metalroof": _draw_metalroof(_rect(e, 1), int(e[5]), int(e[6]))
			"stairs": _draw_stairs(_rect(e, 1))
			"mural": _draw_mural(_rect(e, 1), salt)
			"bleachers": _draw_bleachers(_rect(e, 1), String(e[5]))
			"planter": _draw_planter(_rect(e, 1), salt)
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


## Compat: traza las juntas de un muro de ladrillo. Delega en el aparejo rico cuando el
## rectángulo es grande (fachadas) para dar variación tonal por ladrillo.
func _brick_joints(r: Rect2, step: float, color: Color) -> void:
	_brick_bond(r, step, color, color.lightened(0.18), 0)


## Aparejo a soga (running/stretcher bond): hiladas alternas, ladrillos con leve variación
## tonal y juntas de mortero. base_mortar = color de la junta; tint_base = tono medio del ladrillo.
func _brick_bond(r: Rect2, step: float, mortar: Color, tint_base: Color, salt: int) -> void:
	var rng := _seeded(salt + 131)
	var course: float = step * 0.5
	var y: float = r.position.y
	var row: int = 0
	# Sombreado tonal por ladrillo (sólo si el área lo justifica, para no cargar el _draw).
	if r.get_area() < 2_400_000.0:
		while y < r.end.y:
			var off: float = 0.0 if row % 2 == 0 else step * 0.5
			var bx: float = r.position.x - off
			while bx < r.end.x:
				var x0: float = maxf(bx + 3.0, r.position.x)
				var x1: float = minf(bx + step - 3.0, r.end.x)
				var y1: float = minf(y + course - 3.0, r.end.y)
				if x1 > x0 and y1 > y + 2.0:
					var shade: float = rng.randf_range(-0.10, 0.10)
					var c: Color = tint_base.lightened(shade) if shade >= 0.0 else tint_base.darkened(-shade)
					draw_rect(Rect2(x0, y + 2.0, x1 - x0, y1 - (y + 2.0)), Color(c.r, c.g, c.b, 0.55))
				bx += step
			y += course
			row += 1
	# Líneas de mortero encima.
	y = r.position.y
	row = 0
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), mortar, 2.0)
		var x: float = r.position.x + (step if row % 2 == 0 else step * 0.5)
		while x < r.end.x:
			draw_line(Vector2(x, y), Vector2(x, minf(y + course, r.end.y)), mortar, 2.0)
			x += step
		y += course
		row += 1


## Manchas tonales orgánicas (parches de pasto/jardín). Da variación de color a gran escala,
## a diferencia de _speckle que sólo salpica puntos pequeños.
func _patches(r: Rect2, base: Color, alt: Color, area_per: float, salt: int) -> void:
	var rng := _seeded(salt + 57)
	var n: int = mini(int(r.get_area() / area_per), 90)
	for i in n:
		var c: Vector2 = Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var rad: float = rng.randf_range(60.0, 180.0)
		var c2: Color = base if rng.randf() < 0.5 else alt
		draw_circle(c, rad, Color(c2.r, c2.g, c2.b, 0.35))


## Pavimento con despiece (adoquín/piedra) y bisel claro/oscuro para dar relieve.
func _paved(r: Rect2, base: Color, step: float, salt: int) -> void:
	draw_rect(r, base)
	var rng := _seeded(salt + 211)
	var y: float = r.position.y
	while y < r.end.y:
		var x: float = r.position.x
		while x < r.end.x:
			var w: float = minf(step, r.end.x - x)
			var h: float = minf(step, r.end.y - y)
			var shade: float = rng.randf_range(-0.06, 0.06)
			var c: Color = base.lightened(shade) if shade >= 0.0 else base.darkened(-shade)
			draw_rect(Rect2(x + 1.0, y + 1.0, w - 2.0, h - 2.0), c)
			# bisel: borde claro arriba/izq, oscuro abajo/der
			draw_line(Vector2(x + 1.0, y + 1.0), Vector2(x + w - 1.0, y + 1.0), base.lightened(0.22), 1.5)
			draw_line(Vector2(x + 1.0, y + 1.0), Vector2(x + 1.0, y + h - 1.0), base.lightened(0.22), 1.5)
			draw_line(Vector2(x + 1.0, y + h - 1.0), Vector2(x + w - 1.0, y + h - 1.0), base.darkened(0.22), 1.5)
			draw_line(Vector2(x + w - 1.0, y + 1.0), Vector2(x + w - 1.0, y + h - 1.0), base.darkened(0.22), 1.5)
			x += step
		y += step


func _draw_ground(kind: String) -> void:
	_draw_fill(kind, Rect2(Vector2.ZERO, map_size), 0)


func _draw_fill(kind: String, r: Rect2, salt: int) -> void:
	match kind:
		"lawn":
			draw_rect(r, Color(0.37, 0.60, 0.31))
			_patches(r, Color(0.31, 0.53, 0.26), Color(0.46, 0.68, 0.37), 90000.0, salt)
			_speckle(r, Color(0.30, 0.52, 0.25, 0.8), Color(0.47, 0.70, 0.38, 0.7), 2200.0, salt)
		"garden":
			draw_rect(r, Color(0.32, 0.55, 0.28))
			_patches(r, Color(0.28, 0.50, 0.24), Color(0.40, 0.62, 0.32), 80000.0, salt)
			_speckle(r, Color(0.85, 0.35, 0.40, 0.9), Color(0.95, 0.80, 0.30, 0.9), 3000.0, salt)
		"stone":
			_paved(r, Color(0.80, 0.78, 0.72), 110.0, salt)
		"concrete":
			draw_rect(r, Color(0.70, 0.71, 0.72))
			_joints(r, 170.0, Color(0.58, 0.59, 0.60, 0.8))
			draw_rect(r, Color(0.80, 0.81, 0.82, 0.5), false, 3.0)
		"brick":
			draw_rect(r, Color(0.66, 0.40, 0.32))
			_brick_bond(r, 56.0, Color(0.45, 0.25, 0.20, 0.7), Color(0.66, 0.40, 0.32), salt)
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
	# sombra proyectada leve para dar relieve al andén
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(6.0, 8.0))
	draw_polyline(shadow, Color(0, 0, 0, 0.16), width + 10.0, true)
	draw_polyline(pts, edge, width + 8.0, true)
	draw_polyline(pts, base, width, true)
	# coursing: travesaños perpendiculares a lo largo del sendero (losas / ladrillo)
	if style != "dirt":
		var course: Color = edge if style == "brick" else Color(0.70, 0.68, 0.62, 0.7)
		var cstep: float = 46.0 if style == "brick" else 70.0
		for i in range(0, pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg: float = a.distance_to(b)
			if seg < 1.0:
				continue
			var dir: Vector2 = (b - a) / seg
			var perp: Vector2 = Vector2(-dir.y, dir.x) * (width * 0.5)
			var d: float = cstep
			while d < seg:
				var q: Vector2 = a + dir * d
				draw_line(q - perp, q + perp, course, 2.0)
				d += cstep


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 48:
		var a: float = TAU * i / 48.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_pond(r: Rect2) -> void:
	var c: Vector2 = r.get_center()
	# anillo de ladrillo exterior + reborde claro
	draw_colored_polygon(_ellipse(c, r.size.x * 0.5 + 26.0, r.size.y * 0.5 + 26.0), Color(0.56, 0.33, 0.26))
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
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.2))
	var y: float = r.position.y
	var i: int = 0
	var step: float = 28.0
	# huellas visibles: cada peldaño un poco más claro + sombra de contrahuella
	while y < r.end.y:
		var g: float = 0.70 + 0.03 * (i % 4)
		draw_rect(Rect2(r.position.x, y, r.size.x, step), Color(g, g, g - 0.02))
		draw_line(Vector2(r.position.x, y + step), Vector2(r.end.x, y + step), Color(0.45, 0.45, 0.43), 2.5)
		draw_line(Vector2(r.position.x, y + 2.0), Vector2(r.end.x, y + 2.0), Color(0.90, 0.90, 0.88, 0.7), 1.5)
		y += step
		i += 1
	draw_rect(r, Color(0.50, 0.50, 0.48), false, 3.0)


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
	# cornisa / parapeto claro en el borde superior (lectura de volumen cenital)
	if r.size.y > 70.0 and not (style in ["dome", "glass", "greenhouse", "gym", "stand"]):
		var corn_h: float = clampf(r.size.y * 0.06, 8.0, 22.0)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, corn_h), Color(1, 1, 1, 0.28))
		draw_line(Vector2(r.position.x, r.position.y + corn_h), Vector2(r.end.x, r.position.y + corn_h), Color(0, 0, 0, 0.18), 2.0)
	# filas regulares de ventanas iluminadas (relieve de fachada) para fachadas blancas/ladrillo
	if style in ["white", "brick", "heritage", "hospital", "library", "pavilion", ""] and r.size.y > 150.0 and r.size.x > 150.0:
		var win_col := Color(0.30, 0.42, 0.55) if style != "brick" else Color(0.26, 0.36, 0.48)
		_window_grid(r.grow(-inset * 1.4), win_col)
	# franja de fachada (da relieve) con ventanas en la base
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


## Rejilla de ventanas distribuidas regularmente dentro de un rectángulo (relieve de fachada).
func _window_grid(r: Rect2, glass: Color) -> void:
	if r.size.x <= 20.0 or r.size.y <= 20.0:
		return
	var win := Vector2(clampf(r.size.x * 0.12, 16.0, 40.0), clampf(r.size.y * 0.12, 16.0, 44.0))
	var gap := win * 0.8
	var cols: int = maxi(1, int((r.size.x + gap.x) / (win.x + gap.x)))
	var rows: int = maxi(1, int((r.size.y + gap.y) / (win.y + gap.y)))
	var used := Vector2((win.x + gap.x) * cols - gap.x, (win.y + gap.y) * rows - gap.y)
	var origin := r.position + (r.size - used) * 0.5
	for ry in rows:
		for cx in cols:
			var p := origin + Vector2((win.x + gap.x) * cx, (win.y + gap.y) * ry)
			draw_rect(Rect2(p + Vector2(2, 2), win), Color(0, 0, 0, 0.18))
			draw_rect(Rect2(p, win), glass)
			draw_rect(Rect2(p, Vector2(win.x, win.y * 0.4)), Color(1, 1, 1, 0.22))
			draw_rect(Rect2(p, win), Color(0.90, 0.92, 0.95, 0.5), false, 1.5)


## ["building2", x,y,w,h, cuerpo#hex, pisos, ventanas_por_fila, techo, rótulo, solid]
## Edificio paramétrico cenital: sombra proyectada, cuerpo, cornisa/parapeto, filas de ventanas
## y techo ("flat"|"gable"|"clay"|"green"). Coordenadas NORMALIZADAS.
func _draw_building2(e: Array, font: Font, _salt: int) -> void:
	var r: Rect2 = _rect(e, 1)
	var body := Color.html(String(e[5]))
	var floors: int = maxi(1, int(e[6]))
	var per_row: int = maxi(1, int(e[7]))
	var roof_kind: String = String(e[8])
	var label: String = String(e[9])
	# sombra proyectada (altura según nº de pisos)
	var off: float = clampf(float(floors) * 12.0, 24.0, 90.0)
	draw_rect(Rect2(r.position + Vector2(off, off), r.size), Color(0, 0, 0, 0.28))
	# cuerpo
	draw_rect(r, body)
	draw_rect(r, body.darkened(0.4), false, 5.0)
	# parapeto superior claro
	var parH: float = clampf(r.size.y * 0.05, 8.0, 20.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, parH), body.lightened(0.25))
	draw_line(Vector2(r.position.x, r.position.y + parH), Vector2(r.end.x, r.position.y + parH), Color(0, 0, 0, 0.2), 2.0)
	# filas de ventanas
	var area := Rect2(r.position + Vector2(r.size.x * 0.08, parH + r.size.y * 0.06), Vector2(r.size.x * 0.84, r.size.y * 0.84 - parH))
	if area.size.x > 10.0 and area.size.y > 10.0:
		var win := Vector2(area.size.x / (per_row * 1.8), area.size.y / (floors * 1.8))
		win.x = clampf(win.x, 10.0, 60.0)
		win.y = clampf(win.y, 10.0, 60.0)
		var gx: float = (area.size.x - win.x * per_row) / maxf(1.0, float(per_row + 1))
		var gy: float = (area.size.y - win.y * floors) / maxf(1.0, float(floors + 1))
		for fr in floors:
			for c in per_row:
				var p := area.position + Vector2(gx + (win.x + gx) * c, gy + (win.y + gy) * fr)
				draw_rect(Rect2(p, win), Color(0.28, 0.40, 0.53))
				draw_rect(Rect2(p, Vector2(win.x, win.y * 0.42)), Color(0.72, 0.84, 0.95, 0.55))
				# seam / junta de losa entre pisos
			draw_line(area.position + Vector2(0, gy * 0.5 + (win.y + gy) * fr), area.position + Vector2(area.size.x, gy * 0.5 + (win.y + gy) * fr), Color(0, 0, 0, 0.1), 1.5)
	# techo
	match roof_kind:
		"clay": _roof_clay(Rect2(r.position.x, r.position.y - r.size.y * 0.1, r.size.x, r.size.y * 0.16), Color.html("#b24a36"))
		"gable": _roof_gable(Rect2(r.position.x, r.position.y - r.size.y * 0.16, r.size.x, r.size.y * 0.16), Color(0.55, 0.30, 0.25))
		"green": _roof_green(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.3))
		_: pass
	if label != "":
		var fs: int = int(clampf(minf(40.0, r.size.x / (float(maxi(1, label.length())) * 0.56)), 14.0, 40.0))
		var pos := Vector2(r.position.x, r.get_center().y + fs * 0.35)
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 8, Color(1, 1, 1, 0.9))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.10, 0.12, 0.18))


## ["arcade", x,y,w,h, n_arcos]  columnata de arcos de medio punto blancos sobre ladrillo. NORM. Decorativo.
func _draw_arcade(r: Rect2, n: int) -> void:
	n = maxi(1, n)
	draw_rect(Rect2(r.position + Vector2(28, 34), r.size), Color(0, 0, 0, 0.24))
	# fachada de ladrillo al fondo
	draw_rect(r, Color(0.66, 0.40, 0.32))
	_brick_bond(r, 46.0, Color(0.45, 0.25, 0.20, 0.6), Color(0.66, 0.40, 0.32), 0)
	# zócalo y cornisa blancos
	var white := Color(0.93, 0.92, 0.88)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.12), white)
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * 0.1, r.size.x, r.size.y * 0.1), white)
	var bay: float = r.size.x / n
	var pier: float = bay * 0.18
	var arch_top: float = r.position.y + r.size.y * 0.14
	var spring: float = r.position.y + r.size.y * 0.46
	for i in n:
		var x0: float = r.position.x + bay * i
		# pilar
		draw_rect(Rect2(x0, arch_top, pier, r.end.y - r.size.y * 0.1 - arch_top), white)
		draw_rect(Rect2(x0 + bay - pier, arch_top, pier, r.end.y - r.size.y * 0.1 - arch_top), white)
		# vano oscuro (interior sombreado)
		var inner := Rect2(x0 + pier, spring, bay - pier * 2.0, r.end.y - r.size.y * 0.1 - spring)
		draw_rect(inner, Color(0.20, 0.16, 0.14))
		# arco de medio punto
		var cen := Vector2(x0 + bay * 0.5, spring)
		var rad: float = (bay - pier * 2.0) * 0.5
		var pts := PackedVector2Array()
		for k in 19:
			var a: float = PI + PI * k / 18.0
			pts.append(cen + Vector2(cos(a) * rad, sin(a) * rad))
		var fill := pts.duplicate()
		fill.append(Vector2(cen.x + rad, spring))
		fill.append(Vector2(cen.x - rad, spring))
		draw_colored_polygon(fill, Color(0.20, 0.16, 0.14))
		draw_polyline(pts, white, 8.0)


## ---------------- techos nuevos (NORM) ----------------

func _roof_clay(r: Rect2, base: Color) -> void:
	draw_rect(r, base)
	var step: float = 24.0
	var y: float = r.position.y
	var i: int = 0
	while y < r.end.y:
		var band: Color = base if i % 2 == 0 else base.darkened(0.12)
		draw_rect(Rect2(r.position.x, y, r.size.x, step * 0.5), band)
		# costillas (ribs) verticales de la teja
		var x: float = r.position.x
		while x < r.end.x:
			draw_line(Vector2(x, y), Vector2(x, minf(y + step * 0.5, r.end.y)), base.darkened(0.25), 1.5)
			x += 18.0
		y += step * 0.5
		i += 1
	# cumbrera (ridge)
	draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), base.lightened(0.2), 4.0)


func _roof_gable(r: Rect2, base: Color) -> void:
	# dos faldones: triángulos claro/oscuro con cumbrera central horizontal
	var midy: float = r.get_center().y
	var light := base.lightened(0.18)
	var dark := base.darkened(0.2)
	draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, midy), Vector2(r.position.x, midy)]), light)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, midy), Vector2(r.end.x, midy), r.end, Vector2(r.position.x, r.end.y)]), dark)
	draw_line(Vector2(r.position.x, midy), Vector2(r.end.x, midy), base.lightened(0.4), 4.0)
	draw_rect(r, base.darkened(0.3), false, 4.0)


func _roof_green(r: Rect2) -> void:
	var g := Color(0.247, 0.49, 0.212) # #3f7d36-ish
	draw_rect(r, g)
	_patches(r, g.darkened(0.12), g.lightened(0.16), 60000.0, 11)
	# círculos de vegetación / jardineras circulares
	var rng := _seeded(71)
	var n: int = mini(int(r.get_area() / 120000.0) + 2, 24)
	for i in n:
		var c := Vector2(rng.randf_range(r.position.x + 30, r.end.x - 30), rng.randf_range(r.position.y + 30, r.end.y - 30))
		var rad: float = rng.randf_range(20.0, 48.0)
		draw_circle(c, rad, g.darkened(0.18))
		draw_circle(c, rad * 0.65, g.lightened(0.22))
	draw_rect(r, Color(0.30, 0.42, 0.28), false, 4.0)


## ["greenroof", x,y,w,h, "flat"|"gable"|"dome", solid]  NORM
func _draw_greenroof(r: Rect2, variant: String) -> void:
	draw_rect(Rect2(r.position + Vector2(30, 36), r.size), Color(0, 0, 0, 0.22))
	match variant:
		"gable":
			_roof_gable(r, Color(0.247, 0.49, 0.212))
			_patches(r, Color(0.20, 0.42, 0.18), Color(0.34, 0.60, 0.28), 70000.0, 13)
		"dome":
			draw_rect(r, Color(0.86, 0.86, 0.82))
			var cen: Vector2 = r.get_center()
			var rad: float = minf(r.size.x, r.size.y) * 0.46
			draw_circle(cen, rad, Color(0.22, 0.45, 0.20))
			draw_circle(cen, rad * 0.7, Color(0.32, 0.58, 0.28))
			draw_arc(cen, rad, 0.0, TAU, 40, Color(0.16, 0.34, 0.15), 4.0)
		_:
			_roof_green(r)


## ["sawtooth", x,y,w,h, n_dientes, solid]  cubierta en serrucho con lucernarios. NORM
func _draw_sawtooth(r: Rect2, teeth: int) -> void:
	teeth = maxi(1, teeth)
	draw_rect(Rect2(r.position + Vector2(28, 34), r.size), Color(0, 0, 0, 0.22))
	draw_rect(r, Color(0.60, 0.61, 0.63))
	var w: float = r.size.x / teeth
	for i in teeth:
		var x0: float = r.position.x + w * i
		# faldón opaco inclinado
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, r.end.y), Vector2(x0, r.position.y + r.size.y * 0.45),
			Vector2(x0 + w * 0.6, r.end.y)]), Color(0.52, 0.53, 0.56))
		# lucernario acristalado (cara vertical al norte)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0 + w * 0.6, r.end.y), Vector2(x0 + w, r.position.y),
			Vector2(x0 + w, r.end.y)]), Color(0.52, 0.72, 0.84, 0.95))
		draw_line(Vector2(x0 + w * 0.6, r.end.y), Vector2(x0 + w, r.position.y), Color(0.30, 0.42, 0.50), 2.5)
	draw_rect(r, Color(0.30, 0.31, 0.34), false, 4.0)


## ["metalroof", x,y,w,h, cols, rows, solid]  cubierta metálica con rejilla de tragaluces. NORM
func _draw_metalroof(r: Rect2, cols: int, rows: int) -> void:
	cols = maxi(1, cols)
	rows = maxi(1, rows)
	draw_rect(Rect2(r.position + Vector2(34, 40), r.size), Color(0, 0, 0, 0.24))
	draw_rect(r, Color(0.68, 0.69, 0.72))
	# nervaduras metálicas
	var x: float = r.position.x
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0.58, 0.59, 0.62), 2.0)
		x += 40.0
	# rejilla de tragaluces acristalados
	var cw: float = r.size.x / cols
	var ch: float = r.size.y / rows
	for cy in rows:
		for cx in cols:
			var p := r.position + Vector2(cw * cx + cw * 0.2, ch * cy + ch * 0.2)
			var s := Vector2(cw * 0.6, ch * 0.6)
			draw_rect(Rect2(p, s), Color(0.55, 0.74, 0.86, 0.9))
			draw_rect(Rect2(p, Vector2(s.x, s.y * 0.4)), Color(0.85, 0.94, 1.0, 0.5))
			draw_rect(Rect2(p, s), Color(0.35, 0.45, 0.52), false, 2.0)
	draw_rect(r, Color(0.32, 0.33, 0.36), false, 4.0)


## ["planter", x,y,w,h]  jardinera con borde de ladrillo. NORM. Decorativo.
func _draw_planter(r: Rect2, salt: int) -> void:
	draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.2))
	draw_rect(r, Color(0.66, 0.40, 0.32))
	_brick_bond(r, 30.0, Color(0.45, 0.25, 0.20, 0.6), Color(0.66, 0.40, 0.32), salt)
	var soil: Rect2 = r.grow(-clampf(minf(r.size.x, r.size.y) * 0.16, 8.0, 26.0))
	draw_rect(soil, Color(0.34, 0.25, 0.18))
	var rng := _seeded(salt + 303)
	var n: int = mini(int(soil.get_area() / 9000.0) + 2, 40)
	for i in n:
		var p := Vector2(rng.randf_range(soil.position.x, soil.end.x), rng.randf_range(soil.position.y, soil.end.y))
		draw_circle(p, rng.randf_range(10.0, 20.0), Color(0.22, 0.48, 0.24))
		draw_circle(p + Vector2(-3, -4), rng.randf_range(5.0, 9.0), Color(0.34, 0.62, 0.32))


## ["bleachers", x,y,w,h, "h"|"v"]  gradería escalonada. NORM. Decorativo.
func _draw_bleachers(r: Rect2, dir: String) -> void:
	draw_rect(Rect2(r.position + Vector2(10, 12), r.size), Color(0, 0, 0, 0.22))
	draw_rect(r, Color(0.72, 0.72, 0.74))
	var steps: int = 6
	if dir == "v":
		var sw: float = r.size.x / steps
		for i in steps:
			var shade: float = 0.5 + 0.08 * i
			draw_rect(Rect2(r.position.x + sw * i, r.position.y, sw, r.size.y), Color(shade, shade, shade + 0.02))
			draw_line(Vector2(r.position.x + sw * i, r.position.y), Vector2(r.position.x + sw * i, r.end.y), Color(0.40, 0.40, 0.44), 2.0)
	else:
		var sh: float = r.size.y / steps
		for i in steps:
			var g: float = 0.5 + 0.08 * i
			draw_rect(Rect2(r.position.x, r.position.y + sh * i, r.size.x, sh), Color(g, g, g + 0.02))
			draw_line(Vector2(r.position.x, r.position.y + sh * i), Vector2(r.end.x, r.position.y + sh * i), Color(0.40, 0.40, 0.44), 2.0)
	draw_rect(r, Color(0.34, 0.34, 0.38), false, 4.0)


## Un árbol en vista cenital. 'tint' desplaza el tono de la copa (variación por instancia, 0 = base)
## y la sombra cae siempre hacia la MISMA dirección (luz desde arriba-izquierda) para coherencia.
func _draw_tree(c: Vector2, radius: float, tint: float = 0.0) -> void:
	draw_circle(c + Vector2(radius * 0.3, radius * 0.32), radius * 1.02, Color(0, 0, 0, 0.24))
	# tronco
	draw_rect(Rect2(c.x - radius * 0.1, c.y, radius * 0.2, radius * 0.5), Color(0.36, 0.25, 0.15))
	# copa multitono (los tonos se aclaran/oscurecen con 'tint' para dar variedad al follaje)
	var base := Color(0.13, 0.33, 0.15)
	var m1 := Color(0.19, 0.44, 0.20)
	var m2 := Color(0.30, 0.58, 0.29)
	var hi := Color(0.42, 0.70, 0.38, 0.9)
	if tint > 0.0:
		base = base.lightened(tint); m1 = m1.lightened(tint); m2 = m2.lightened(tint); hi = hi.lightened(tint)
	elif tint < 0.0:
		base = base.darkened(-tint); m1 = m1.darkened(-tint); m2 = m2.darkened(-tint); hi = hi.darkened(-tint)
	draw_circle(c, radius, base)
	draw_circle(c + Vector2(-radius * 0.05, -radius * 0.05), radius * 0.85, m1)
	draw_circle(c + Vector2(-radius * 0.18, -radius * 0.22), radius * 0.55, m2)
	draw_circle(c + Vector2(-radius * 0.3, -radius * 0.35), radius * 0.28, hi)


func _draw_trees(e: Array) -> void:
	var r: Rect2 = _rect(e, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e[6]) * 104729 + hash(layout_key)
	for i in int(e[5]):
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		# jitter por instancia: tamaño variado + leve desplazamiento tonal de la copa.
		_draw_tree(p, rng.randf_range(42.0, 72.0), rng.randf_range(-0.12, 0.14))


func _draw_statue(c: Vector2) -> void:
	draw_circle(c + Vector2(10, 10), 44.0, Color(0, 0, 0, 0.25))
	draw_circle(c, 42.0, Color(0.62, 0.62, 0.64))
	draw_circle(c, 28.0, Color(0.46, 0.46, 0.50))
	draw_circle(c, 11.0, Color(0.30, 0.30, 0.34))


func _draw_fountain(c: Vector2, radius: float) -> void:
	draw_circle(c + Vector2(8, 10), radius + 20.0, Color(0, 0, 0, 0.2))
	# anillo de ladrillo (reborde)
	draw_circle(c, radius + 20.0, Color(0.56, 0.33, 0.26))
	draw_arc(c, radius + 10.0, 0.0, TAU, 40, Color(0.40, 0.23, 0.18), 10.0)
	draw_circle(c, radius + 6.0, Color(0.82, 0.80, 0.74))
	# agua
	draw_circle(c, radius, Color(0.30, 0.58, 0.76))
	# reflejo (media luna clara arriba-izq)
	draw_circle(c + Vector2(-radius * 0.28, -radius * 0.3), radius * 0.5, Color(0.55, 0.78, 0.92, 0.5))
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
				draw_circle(p + Vector2(6, 7), 30.0, Color(0, 0, 0, 0.2))
				draw_circle(p, 30.0, Color(0.16, 0.40, 0.19))
				draw_circle(p + Vector2(-10, -4), 20.0, Color(0.22, 0.50, 0.24))
				draw_circle(p + Vector2(12, -6), 17.0, Color(0.26, 0.54, 0.26))
				draw_circle(p + Vector2(-6, -10), 13.0, Color(0.36, 0.64, 0.33))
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
			# banda de teja + sombra inferior (relieve)
			draw_rect(Rect2(r.position.x, r.position.y + t, r.size.x, step * 0.35), stripe)
			draw_line(Vector2(r.position.x, r.position.y + t + step * 0.35), Vector2(r.end.x, r.position.y + t + step * 0.35), base.darkened(0.3), 2.0)
		else:
			draw_rect(Rect2(r.position.x + t, r.position.y, step * 0.35, r.size.y), stripe)
			draw_line(Vector2(r.position.x + t + step * 0.35, r.position.y), Vector2(r.position.x + t + step * 0.35, r.end.y), base.darkened(0.3), 2.0)
		t += step
	# costillas perpendiculares (ribs de la teja)
	if horizontal:
		var rx: float = r.position.x
		while rx < r.end.x:
			draw_line(Vector2(rx, r.position.y), Vector2(rx, r.end.y), base.darkened(0.18), 1.5)
			rx += 20.0
		# cumbrera horizontal
		draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), base.lightened(0.25), 5.0)
	else:
		var ry: float = r.position.y
		while ry < r.end.y:
			draw_line(Vector2(r.position.x, ry), Vector2(r.end.x, ry), base.darkened(0.18), 1.5)
			ry += 20.0
		draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), base.lightened(0.25), 5.0)
	draw_rect(r, base.darkened(0.45), false, 6.0)
	if e.size() > 9 and String(e[9]) != "":
		var font: Font = ThemeDB.fallback_font
		var fs: int = 34
		var pos := Vector2(r.position.x, r.get_center().y + 12.0)
		draw_string_outline(font, pos, String(e[9]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 8, Color(0, 0, 0, 0.9))
		draw_string(font, pos, String(e[9]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1))
