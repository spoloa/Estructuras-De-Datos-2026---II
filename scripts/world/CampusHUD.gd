class_name CampusHUD
extends CanvasLayer
## HUD del mapa de la UNAL: nombre de la sala, contador de pedazos de llave (0/5 a 5/5),
## minimapa del grafo y mensajes cortos. Se construye con código (no necesita escena).
##
## Minimapa: aparecen las salas visitadas y las que están junto a una visitada. Tecla M = mapa grande.

const GOLD := Color(0.85, 0.68, 0.30)
const CREAM := Color(0.95, 0.90, 0.75)

var _graph: Graph
var _title: Label
var _message: Label
var _message_tween: Tween
var _keys_bar: KeyBar
var _map: MiniMap
var _expanded: bool = false


func _ready() -> void:
	layer = 25
	_title = Label.new()
	_style_label(_title, 22)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)

	_keys_bar = KeyBar.new()
	add_child(_keys_bar)

	_map = MiniMap.new()
	add_child(_map)

	_message = Label.new()
	_style_label(_message, 36)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	add_child(_message)
	_layout()


## Le da el grafo al minimapa.
func bind(graph: Graph) -> void:
	_graph = graph
	if _map != null:
		_map.graph = graph
		_map.invalidate()


func set_room(room: RoomData) -> void:
	_title.text = "%s  ·  %s  ·  Dificultad %d" % [room.nombre_unal.to_upper(), room.zona, room.dificultad]
	_map.set_current(room.id)


func set_keys(count: int, total: int) -> void:
	_keys_bar.total = total
	_keys_bar.queue_redraw()
	_map.keys_complete = count >= total
	_map.invalidate()


## Recibe el CONJUNTO de snacks realmente recogidos (índices 0..4) y el total requerido. El HUD
## ilumina SOLO los iconos de esos índices, en lugar de los primeros N por orden. 'indices' puede
## ser un Array[int] o un Dictionary cuyas claves son los índices.
func set_snacks_collected(indices, total: int) -> void:
	_keys_bar.collected.clear()
	if indices is Dictionary:
		for i in indices.keys():
			_keys_bar.collected[int(i)] = true
	else:
		for i in indices:
			_keys_bar.collected[int(i)] = true
	_keys_bar.total = total
	_keys_bar.queue_redraw()
	_map.keys_complete = _keys_bar.collected.size() >= total
	_map.invalidate()


## Marca un único snack recogido (por su snack_index) y repinta.
func mark_snack(snack_index: int) -> void:
	_keys_bar.collected[snack_index] = true
	_keys_bar.queue_redraw()
	_map.keys_complete = _keys_bar.collected.size() >= _keys_bar.total
	_map.invalidate()


## Vuelve a dibujar el minimapa (al limpiar una sala, recoger una llave...).
func refresh() -> void:
	_map.invalidate()


## Mensaje grande y corto en el centro de la pantalla.
func show_message(text: String, color: Color = GOLD) -> void:
	if _message_tween != null:
		_message_tween.kill()
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(2.0)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.6)


## En la pelea contra el jefe se esconde el minimapa.
func enter_boss_mode() -> void:
	_map.visible = false
	_title.text = "PORTERÍA DE LA CALLE 26"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_map"):
		_expanded = not _expanded
		_map.expanded = _expanded
		_layout()
		_map.queue_redraw()


func _process(_delta: float) -> void:
	_layout()


## Coloca los elementos según el tamaño actual de la ventana.
func _layout() -> void:
	if _title == null:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	_title.position = Vector2(0.0, 6.0)
	_title.size = Vector2(view.x, 30.0)
	_keys_bar.position = Vector2((view.x - _keys_bar.size.x) * 0.5, 40.0)
	_message.position = Vector2(0.0, view.y * 0.28)
	_message.size = Vector2(view.x, 60.0)
	_map.size = _map.wanted_size()
	if _expanded:
		_map.position = (view - _map.size) * 0.5
	else:
		_map.position = view - _map.size - Vector2(14.0, 14.0)


func _style_label(label: Label, font_size: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", CREAM)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)


## Contador de provisiones (antes "llaves"): el rótulo PROVISIONES, los 5 iconos de snack (a color
## los recogidos, apagados los que faltan) y el "%d/%d".
class KeyBar extends Control:
	## Conjunto de snacks recogidos: claves = snack_index (0..4) recogidos. Se ilumina el icono i
	## SOLO si i está aquí, nunca por orden/posición.
	var collected: Dictionary = {}
	var total: int = 5

	## Iconos de los 5 snacks (mini versiones de los sprites de KeyPiece). El orden es el mismo.
	const SNACK_ICONS: Array[Texture2D] = [
		preload("res://assets/items/snacks/snack_agua.png"),
		preload("res://assets/items/snacks/snack_salchipapa.png"),
		preload("res://assets/items/snacks/snack_arepa.png"),
		preload("res://assets/items/snacks/snack_doritos.png"),
		preload("res://assets/items/snacks/snack_gomitas.png"),
	]
	const LABEL := "PROVISIONES"
	const LABEL_FS := 18
	const ICON := 26.0          # lado de cada icono en el HUD
	const ICON_GAP := 4.0       # separación entre iconos
	const PAD := 10.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_resize()

	## Ajusta el ancho para que quepan: rótulo + 5 iconos + "%d/%d".
	func _resize() -> void:
		var font: Font = ThemeDB.fallback_font
		var label_w: float = font.get_string_size(LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS).x
		var icons_w: float = total * ICON + (total - 1) * ICON_GAP
		var count_w: float = font.get_string_size("%d/%d" % [total, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var w: float = PAD + label_w + 12.0 + icons_w + 12.0 + count_w + PAD
		size = Vector2(w, 34)

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(Vector2.ZERO, size), CampusHUD.GOLD, false, 2.0)
		draw_string(font, Vector2(PAD, 23), LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS, CampusHUD.CREAM)
		var label_w: float = font.get_string_size(LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FS).x
		var x0: float = PAD + label_w + 12.0
		var y0: float = (size.y - ICON) * 0.5
		for i in total:
			var rect := Rect2(Vector2(x0 + i * (ICON + ICON_GAP), y0), Vector2(ICON, ICON))
			var tex: Texture2D = SNACK_ICONS[i % SNACK_ICONS.size()]
			# Recogido = a color; pendiente = apagado (gris translúcido). Se enciende el icono i
			# SOLO si ese snack_index está en 'collected', no por posición.
			var tint: Color = Color.WHITE if collected.has(i) else Color(0.35, 0.35, 0.38, 0.75)
			draw_texture_rect(tex, rect, false, tint)
		var icons_w: float = total * ICON + (total - 1) * ICON_GAP
		var count_x: float = x0 + icons_w + 12.0
		draw_string(font, Vector2(count_x, 24), "%d/%d" % [collected.size(), total], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, CampusHUD.GOLD)


## Minimapa del grafo (nodos = salas, líneas = puertas).
##
## Rendimiento: el conjunto de salas "conocidas" y la ruta hacia el jefe se calculan UNA sola vez
## y se guardan en campos (_known, _route_edges). _draw() solo lee esos campos cacheados más el
## pulso animado barato; nunca recorre el grafo cada cuadro. invalidate()/set_current() reconstruyen
## la caché cuando cambian las entradas (sala actual, estado visitada/limpiada, llaves).
class MiniMap extends Control:
	# Paleta de colores por tipo de sala (color base, usado lleno cuando la sala está visitada).
	const COL_INICIO := Color(0.55, 0.80, 1.00)
	const COL_COMBATE := Color(0.95, 0.55, 0.15)
	const COL_LLAVE := Color(0.95, 0.78, 0.25)
	const COL_JEFE := Color(0.90, 0.20, 0.20)
	const COL_LIMPIADA := Color(0.30, 0.78, 0.40)
	const COL_DESCONOCIDA := Color(0.45, 0.45, 0.52)
	const COL_RUTA := Color(1.00, 0.84, 0.35)

	var graph: Graph
	var current_id: int = -1
	var expanded: bool = false
	var keys_complete: bool = false

	var _font: Font
	# Caché recalculada solo cuando cambian las entradas (ver invalidate()).
	var _known: Dictionary = {}          # id -> true  (salas visibles en el mapa)
	var _route: Dictionary = {}          # id -> true  (nodos del camino actual -> jefe)
	var _route_edges: Dictionary = {}    # "min-max" -> true  (aristas del camino)
	var _label_slots: Dictionary = {}    # id -> 0/1 (fila de etiqueta, para no solapar en modo grande)
	var _label_ids: Dictionary = {}      # id -> true (salas a las que SÍ se les dibuja el nombre)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = ThemeDB.fallback_font

	func _cell() -> float:
		return 64.0 if expanded else 26.0

	func _pad() -> float:
		return 14.0 if expanded else 8.0

	## Franja superior (solo modo grande): título 'CAMPUS UNAL' + rótulo N y margen lateral para O/E.
	func _top_band() -> float:
		return 56.0 if expanded else 0.0

	func wanted_size() -> Vector2:
		var grid: Vector2i = CampusData.grid_size()
		var base := Vector2(grid.x, grid.y) * _cell() + Vector2(_pad(), _pad()) * 2.0
		base.y += _top_band()
		if expanded:
			base.y += 96.0   # franja inferior para la leyenda
		return base

	func _center_of(room: RoomData) -> Vector2:
		return Vector2(_pad(), _pad() + _top_band()) + (Vector2(room.grid_pos) + Vector2(0.5, 0.5)) * _cell()

	## Rectángulo que envuelve la cuadrícula de celdas (sin bandas de título/leyenda).
	func _grid_rect() -> Rect2:
		var grid: Vector2i = CampusData.grid_size()
		return Rect2(Vector2(_pad(), _pad() + _top_band()), Vector2(grid.x, grid.y) * _cell())

	## Cambia la sala actual y reconstruye la caché (ruta al jefe, etc.).
	func set_current(id: int) -> void:
		current_id = id
		invalidate()

	## Reconstruye el conjunto conocido y la ruta al jefe. Llamar cuando cambie el estado del mapa.
	func invalidate() -> void:
		_rebuild_cache()
		queue_redraw()

	## Salas conocidas = visitadas + sus vecinas + el jefe (destino siempre visible).
	func _rebuild_cache() -> void:
		_known = {}
		_route = {}
		_route_edges = {}
		_label_slots = {}
		_label_ids = {}
		if graph == null:
			return
		for id in graph.node_ids():
			var room: RoomData = graph.get_payload(id)
			if room.visitada:
				_known[id] = true
				for n in graph.neighbors(id):
					_known[n] = true
		_known[CampusData.BOSS_ID] = true
		_rebuild_route()
		_assign_label_slots()

	## BFS sobre salas CONOCIDAS desde la sala actual hasta el jefe (reusa Queue del proyecto).
	func _rebuild_route() -> void:
		if current_id < 0 or not graph.has_node(current_id):
			return
		if current_id == CampusData.BOSS_ID:
			return
		var parent: Dictionary = {current_id: -1}
		var queue := Queue.new()
		queue.enqueue(current_id)
		var found: bool = false
		while not queue.is_empty():
			var cur: int = queue.dequeue()
			if cur == CampusData.BOSS_ID:
				found = true
				break
			for nxt in graph.neighbors(cur):
				if parent.has(nxt) or not _known.has(nxt):
					continue
				parent[nxt] = cur
				queue.enqueue(nxt)
		if not found:
			return
		var step: int = CampusData.BOSS_ID
		var prev: int = -1
		while step != -1:
			_route[step] = true
			if prev != -1:
				_route_edges[_edge_key(step, prev)] = true
			prev = step
			step = parent[step]

	func _edge_key(x: int, y: int) -> String:
		return "%d-%d" % [mini(x, y), maxi(x, y)]

	## En modo grande asigna a cada etiqueta un "slot" (dirección + fila) para que los nombres
	## de salas contiguas no se solapen. Ahora la cuadrícula es densa (7x6) y dos filas no bastan:
	## se reparten las etiquetas en 4 slots —abajo fila 0, abajo fila 1, arriba fila 0, arriba
	## fila 1— eligiendo, por celda, el primero que no choque con el de un vecino ya colocado en la
	## misma columna/fila visible. Es un cálculo barato hecho UNA vez en invalidate() (no por cuadro).
	## Slots: 0 = abajo·fila0, 1 = abajo·fila1, 2 = arriba·fila0, 3 = arriba·fila1.
	func _assign_label_slots() -> void:
		# Recoge las salas conocidas ordenadas por celda (y luego x) para un reparto estable.
		var ids: Array = []
		for id in graph.node_ids():
			if _known.has(id):
				ids.append(id)
		ids.sort_custom(func(a: int, b: int) -> bool:
			var pa: Vector2i = (graph.get_payload(a) as RoomData).grid_pos
			var pb: Vector2i = (graph.get_payload(b) as RoomData).grid_pos
			return pa.y < pb.y if pa.y != pb.y else pa.x < pb.x)
		# taken[cell] -> slot ocupado, para no repetir slot en celdas adyacentes.
		var taken: Dictionary = {}
		for id in ids:
			var room: RoomData = graph.get_payload(id)
			var cell: Vector2i = room.grid_pos
			var slot: int = 0
			for cand in [0, 1, 2, 3]:
				var clash: bool = false
				# choca si un vecino ortogonal o diagonal inmediato ya usa ese slot.
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if dx == 0 and dy == 0:
							continue
						var nk := Vector2i(cell.x + dx, cell.y + dy)
						if taken.has(nk) and int(taken[nk]) == cand:
							clash = true
							break
					if clash:
						break
				if not clash:
					slot = cand
					break
			_label_slots[id] = slot
			taken[cell] = slot
		# Para no saturar el mapa compacto, solo se rotula la sala actual y sus vecinas conocidas.
		if current_id >= 0 and graph.has_node(current_id):
			_label_ids[current_id] = true
			for n in graph.neighbors(current_id):
				if _known.has(n):
					_label_ids[n] = true

	func _draw() -> void:
		if graph == null:
			return
		var pad := _pad()
		var cell := _cell()
		# panel: fondo oscuro translúcido + marco dorado con un marco interior tenue.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.82))
		draw_rect(Rect2(Vector2.ZERO, size), CampusHUD.GOLD, false, 3.0)
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(0.8, 0.68, 0.30, 0.25), false, 1.0)

		if expanded:
			_draw_orientation()

		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)

		# --- aristas ---
		for edge in graph.all_edges():
			var ra: RoomData = graph.get_payload(edge.a)
			var rb: RoomData = graph.get_payload(edge.b)
			if not (ra.visitada or rb.visitada):
				continue
			var pa := _center_of(ra)
			var pb := _center_of(rb)
			var on_route: bool = _route_edges.has(_edge_key(edge.a, edge.b))
			var width: float = (3.0 if expanded else 2.0)
			var line_color := Color(0.78, 0.80, 0.85, 0.7)
			if edge.locked:
				line_color = Color(0.95, 0.78, 0.25, 0.85)
			if on_route:
				line_color = COL_RUTA
				width = (6.0 if expanded else 3.5)
				# halo tenue bajo la ruta para resaltarla.
				draw_line(pa, pb, Color(COL_RUTA.r, COL_RUTA.g, COL_RUTA.b, 0.25), width + 4.0)
			draw_line(pa, pb, line_color, width)

		# --- nodos ---
		var half: float = cell * (0.26 if expanded else 0.36)
		for id in graph.node_ids():
			if not _known.has(id):
				continue
			var room: RoomData = graph.get_payload(id)
			var c: Vector2 = _center_of(room)
			var visited: bool = room.visitada
			var fill: Color = _fill_for(room, visited, pulse)
			var box := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
			# salas conocidas pero no visitadas: solo contorno tenue (se ven "apagadas").
			if not visited and room.tipo_sala != RoomData.Tipo.JEFE:
				draw_rect(box, Color(fill.r, fill.g, fill.b, 0.18))
				draw_rect(box, Color(fill.r, fill.g, fill.b, 0.75), false, 1.5)
			else:
				draw_rect(box, fill)
				draw_rect(box, Color(0.04, 0.04, 0.07), false, 1.5)
			_draw_glyph(room, c, half, visited)
			# pedazo de llave: punto dorado en la esquina (solo si ya se visitó la sala).
			if room.visitada and room.tiene_pedazo_llave:
				var dot := COL_LLAVE if not room.pedazo_recogido else Color(0.3, 0.3, 0.3)
				draw_circle(box.position + Vector2(box.size.x, 0.0), 5.0 if expanded else 3.5, dot)
			# sala actual: anillo animado brillante.
			if id == current_id:
				var r1: float = half + (6.0 + 3.0 * pulse if expanded else 3.0 + 1.5 * pulse)
				var ring := Color(1.0, 1.0, 0.35, 0.55 + 0.45 * pulse)
				draw_arc(c, r1, 0.0, TAU, 28, ring, 2.5 if expanded else 2.0)
				draw_rect(box, Color(1, 1, 0.3), false, 3.0 if expanded else 2.5)
			if expanded:
				_draw_label(room, c, half)

		if expanded:
			_draw_legend()

	## Color de relleno según tipo y estado de la sala.
	func _fill_for(room: RoomData, visited: bool, pulse: float) -> Color:
		match room.tipo_sala:
			RoomData.Tipo.JEFE:
				var f := COL_JEFE
				if keys_complete:
					f = f.lerp(Color(1.0, 0.85, 0.3), pulse)
				return f
			RoomData.Tipo.INICIO:
				return COL_INICIO
			RoomData.Tipo.LLAVE:
				return COL_LLAVE if not room.limpiada else COL_LIMPIADA
			_:
				if room.limpiada:
					return COL_LIMPIADA
				if visited:
					return COL_COMBATE
				return COL_DESCONOCIDA

	## Pequeño símbolo dibujado dentro del nodo según su tipo (estrella=inicio, llave=llave, X=jefe).
	func _draw_glyph(room: RoomData, c: Vector2, half: float, visited: bool) -> void:
		var ink := Color(0.05, 0.05, 0.08, 1.0 if visited else 0.6)
		match room.tipo_sala:
			RoomData.Tipo.INICIO:
				_draw_diamond(c, half * 0.7, ink)
			RoomData.Tipo.LLAVE:
				_draw_key(c, half * 0.85, ink)
			RoomData.Tipo.JEFE:
				var s := half * 0.6
				draw_line(c + Vector2(-s, -s), c + Vector2(s, s), Color(0.05, 0.05, 0.08), 2.5 if expanded else 2.0)
				draw_line(c + Vector2(-s, s), c + Vector2(s, -s), Color(0.05, 0.05, 0.08), 2.5 if expanded else 2.0)

	## Rombo (convexo) centrado en c.
	func _draw_diamond(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0, -r),
			c + Vector2(r, 0),
			c + Vector2(0, r),
			c + Vector2(-r, 0),
		])
		draw_colored_polygon(pts, col)

	## Llavecita con el mismo estilo que KeyBar (aro + paletón).
	func _draw_key(c: Vector2, r: float, col: Color) -> void:
		var w: float = 2.5 if expanded else 1.8
		draw_arc(c + Vector2(-r * 0.6, 0), r * 0.5, 0.0, TAU, 14, col, w)
		draw_line(c + Vector2(-r * 0.1, 0), c + Vector2(r, 0), col, w)
		draw_line(c + Vector2(r * 0.55, 0), c + Vector2(r * 0.55, r * 0.5), col, w)
		draw_line(c + Vector2(r, 0), c + Vector2(r, r * 0.35), col, w)

	## Nombre de la sala sobre una placa. Se coloca encima o debajo del nodo (y en una de dos filas)
	## según el slot calculado en _assign_label_slots(), de modo que las salas contiguas no se pisen.
	## slot: 0 = abajo·fila0, 1 = abajo·fila1, 2 = arriba·fila0, 3 = arriba·fila1.
	func _draw_label(room: RoomData, c: Vector2, half: float) -> void:
		# Mapa compacto: solo la sala actual y sus vecinas llevan nombre (evita saturar la cuadrícula).
		if not _label_ids.has(room.id):
			return
		var name_text: String = room.nombre_unal
		if name_text.length() > 11:
			name_text = name_text.substr(0, 10) + "…"
		var fs: int = 10
		var text_w: float = _font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# La placa no puede invadir las celdas vecinas: se limita a algo menos de una celda de ancho.
		var max_w: float = _cell() - 6.0
		if text_w + 8.0 > max_w:
			# recorta aún más el texto hasta que quepa dentro de una celda.
			if name_text.ends_with("…"):
				name_text = name_text.substr(0, name_text.length() - 1)
			while name_text.length() > 1 and _font.get_string_size(name_text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0 > max_w:
				name_text = name_text.substr(0, name_text.length() - 1)
			name_text += "…"
			text_w = _font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var slot: int = int(_label_slots.get(room.id, 0))
		var above: bool = slot >= 2
		var row: int = slot % 2
		var plate_h: float = fs + 6.0
		var top: float
		if above:
			# crece hacia arriba: fila 0 pegada al nodo, fila 1 por encima.
			top = c.y - half - 8.0 - plate_h - row * (plate_h + 2.0)
		else:
			top = c.y + half + 8.0 + row * (plate_h + 2.0)
		var plate := Rect2(Vector2(c.x - text_w * 0.5 - 4.0, top), Vector2(text_w + 8.0, plate_h))
		draw_rect(plate, Color(0.02, 0.02, 0.04, 0.80))
		draw_rect(plate, Color(0.8, 0.68, 0.30, 0.35), false, 1.0)
		draw_string(_font, Vector2(c.x - text_w * 0.5, top + fs + 1.0), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CampusHUD.CREAM)

	## Título 'CAMPUS UNAL' y brújula N/S/E/O alrededor de la cuadrícula (solo modo grande).
	## Convención del campus: x crece OESTE→ESTE, y crece NORTE→SUR (igual que grid_pos y las puertas).
	func _draw_orientation() -> void:
		var gr: Rect2 = _grid_rect()
		# Marco tenue de la cuadrícula del campus.
		draw_rect(gr.grow(6.0), Color(0.8, 0.68, 0.30, 0.22), false, 1.0)
		# Título centrado en la franja superior.
		var title := "CAMPUS UNAL · BOGOTÁ"
		var tw: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(_font, Vector2((size.x - tw) * 0.5, 30.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CampusHUD.GOLD)
		# Rótulos cardinales. N arriba, S abajo, O(este) izquierda, E derecha.
		var cx: float = gr.position.x + gr.size.x * 0.5
		var cy: float = gr.position.y + gr.size.y * 0.5
		var card := Color(0.70, 0.86, 1.00, 0.95)
		_draw_cardinal("N", Vector2(cx, gr.position.y - 12.0), card)
		_draw_cardinal("S", Vector2(cx, gr.end.y + 16.0), card)
		_draw_cardinal("O", Vector2(gr.position.x - 14.0, cy), card)
		_draw_cardinal("E", Vector2(gr.end.x + 14.0, cy), card)

	## Dibuja una letra cardinal centrada en 'at'.
	func _draw_cardinal(letter: String, at: Vector2, col: Color) -> void:
		var sz: Vector2 = _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		draw_string(_font, at - sz * 0.5 + Vector2(0, sz.y * 0.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)

	## Leyenda (solo modo grande): color + glifo = significado.
	func _draw_legend() -> void:
		var fs: int = 13
		var x: float = _pad()
		var y: float = size.y - 80.0
		draw_string(_font, Vector2(x, y), "LEYENDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CampusHUD.GOLD)
		var items := [
			["Inicio", COL_INICIO, "inicio"],
			["Combate", COL_COMBATE, ""],
			["Llave", COL_LLAVE, "key"],
			["Salida", COL_JEFE, "boss"],
			["Limpiada", COL_LIMPIADA, ""],
			["No visitada", COL_DESCONOCIDA, "dim"],
		]
		var col_w: float = (size.x - _pad() * 2.0) / 3.0
		for i in items.size():
			var it: Array = items[i]
			var cx: float = x + (i % 3) * col_w + 10.0
			var cy: float = y + 20.0 + float(i / 3) * 28.0
			var col: Color = it[1]
			var box := Rect2(Vector2(cx, cy - 8.0), Vector2(16, 16))
			if String(it[2]) == "dim":
				draw_rect(box, Color(col.r, col.g, col.b, 0.18))
				draw_rect(box, Color(col.r, col.g, col.b, 0.75), false, 1.5)
			else:
				draw_rect(box, col)
				draw_rect(box, Color(0.04, 0.04, 0.07), false, 1.5)
			var center := box.position + box.size * 0.5
			match String(it[2]):
				"inicio":
					_draw_diamond(center, 6.0, Color(0.05, 0.05, 0.08))
				"key":
					_draw_key(center, 7.0, Color(0.05, 0.05, 0.08))
				"boss":
					draw_line(center + Vector2(-4, -4), center + Vector2(4, 4), Color(0.05, 0.05, 0.08), 2.0)
					draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), Color(0.05, 0.05, 0.08), 2.0)
			draw_string(_font, Vector2(cx + 24.0, cy + 5.0), String(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CampusHUD.CREAM)
