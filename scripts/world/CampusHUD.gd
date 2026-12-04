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


func set_room(room: RoomData) -> void:
	_title.text = "%s  ·  %s  ·  Dificultad %d" % [room.nombre_unal.to_upper(), room.zona, room.dificultad]
	_map.current_id = room.id
	_map.queue_redraw()


func set_keys(count: int, total: int) -> void:
	_keys_bar.count = count
	_keys_bar.total = total
	_keys_bar.queue_redraw()
	_map.keys_complete = count >= total
	_map.queue_redraw()


## Vuelve a dibujar el minimapa (al limpiar una sala, recoger una llave...).
func refresh() -> void:
	_map.queue_redraw()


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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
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


## Contador de pedazos de llave: cinco llaves que se iluminan al recogerlas.
class KeyBar extends Control:
	var count: int = 0
	var total: int = 5

	func _init() -> void:
		size = Vector2(330, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(Vector2.ZERO, size), CampusHUD.GOLD, false, 2.0)
		draw_string(font, Vector2(10, 23), "LLAVES", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CampusHUD.CREAM)
		for i in total:
			var c := Vector2(112.0 + i * 34.0, 17.0)
			var col: Color = Color(0.95, 0.78, 0.25) if i < count else Color(0.4, 0.4, 0.4, 0.8)
			draw_arc(c + Vector2(-7, 0), 5.5, 0.0, TAU, 16, col, 3.0)
			draw_line(c + Vector2(-1, 0), c + Vector2(12, 0), col, 3.0)
			draw_line(c + Vector2(8, 0), c + Vector2(8, 6), col, 3.0)
			draw_line(c + Vector2(12, 0), c + Vector2(12, 4), col, 3.0)
		draw_string(font, Vector2(284, 24), "%d/%d" % [count, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, CampusHUD.GOLD)


## Minimapa del grafo (nodos = salas, líneas = puertas).
class MiniMap extends Control:
	var graph: Graph
	var current_id: int = -1
	var expanded: bool = false
	var keys_complete: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _cell() -> float:
		return 76.0 if expanded else 26.0

	func wanted_size() -> Vector2:
		var grid: Vector2i = CampusData.grid_size()
		return Vector2(grid.x, grid.y) * _cell() + Vector2(20.0, 20.0)

	func _center_of(room: RoomData) -> Vector2:
		return Vector2(10.0, 10.0) + (Vector2(room.grid_pos) + Vector2(0.5, 0.5)) * _cell()

	func _draw() -> void:
		if graph == null:
			return
		var font: Font = ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(Vector2.ZERO, size), CampusHUD.GOLD, false, 2.0)

		# salas conocidas: visitadas o vecinas de una visitada
		var known: Dictionary = {}
		for id in graph.node_ids():
			var room: RoomData = graph.get_payload(id)
			if room.visitada:
				known[id] = true
				for n in graph.neighbors(id):
					known[n] = true
		known[CampusData.BOSS_ID] = true   # el destino siempre se ve

		for edge in graph.all_edges():
			var ra: RoomData = graph.get_payload(edge.a)
			var rb: RoomData = graph.get_payload(edge.b)
			if not (ra.visitada or rb.visitada):
				continue
			var line_color := Color(0.8, 0.8, 0.8, 0.7)
			if edge.locked:
				line_color = Color(0.95, 0.78, 0.25, 0.9)
			draw_line(_center_of(ra), _center_of(rb), line_color, 3.0 if expanded else 2.0)

		var half: float = _cell() * (0.32 if expanded else 0.36)
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
		for id in graph.node_ids():
			if not known.has(id):
				continue
			var room: RoomData = graph.get_payload(id)
			var c: Vector2 = _center_of(room)
			var fill := Color(0.45, 0.45, 0.5)
			if room.tipo_sala == RoomData.Tipo.JEFE:
				fill = Color(0.85, 0.15, 0.15)
				if keys_complete:
					fill = fill.lerp(Color(1, 0.85, 0.3), pulse)
			elif room.tipo_sala == RoomData.Tipo.INICIO:
				fill = Color(0.95, 0.9, 0.75)
			elif room.limpiada:
				fill = Color(0.25, 0.7, 0.35)
			elif room.visitada:
				fill = Color(0.95, 0.55, 0.15)
			var box := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
			draw_rect(box, fill)
			var border := Color(0.05, 0.05, 0.08)
			var border_w: float = 2.0
			if id == current_id:
				border = Color(1, 1, 0.2)
				border_w = 4.0
			draw_rect(box, border, false, border_w)
			# pedazo de llave: punto dorado (solo si ya se visitó la sala)
			if room.visitada and room.tiene_pedazo_llave:
				var dot := Color(0.95, 0.78, 0.25) if not room.pedazo_recogido else Color(0.3, 0.3, 0.3)
				draw_circle(box.position + Vector2(box.size.x, 0.0), 5.0 if expanded else 3.5, dot)
			if expanded:
				var short_name: String = room.nombre_unal.substr(0, 15)
				draw_string(font, c + Vector2(-_cell() * 0.5, half + 14.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, _cell(), 11, CampusHUD.CREAM)
