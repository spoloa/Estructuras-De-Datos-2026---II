class_name ControlsScreen
extends MenuScreen
## Pantalla de controles: cada acción se muestra con su tecla dibujada como una tecla de teclado.
## Haz clic en una tecla y luego pulsa la nueva (tecla o botón del mouse). Esc cancela.
## Si eliges una tecla que ya usa otra acción, las dos se intercambian (ver SettingsManager).
##
## Se abre desde el menú principal y desde las opciones de la pausa.

const KEYCAP_SIZE: Vector2 = Vector2(176, 38)
const COLOR_KEY_BG: Color = Color(0.17, 0.15, 0.16)

## Acciones de cada columna: [título del grupo, ids de acción].
const LEFT_COLUMN: Array[Array] = [
	["MOVIMIENTO", ["move_up", "move_down", "move_left", "move_right"]],
	["COMBATE", ["shoot", "switch_weapon", "dash"]],
]
const RIGHT_COLUMN: Array[Array] = [
	["OBJETOS Y MEJORAS", ["use_item", "switch_item", "open_upgrades"]],
	["MAPA", ["toggle_map"]],
]

var _keycaps: Dictionary = {}     # id de la acción -> botón con la tecla
var _capturing: String = ""       # acción que está esperando una tecla ("" = ninguna)
var _message: Label
var _blink: Tween


func _ready() -> void:
	var box := build_layout("CONTROLES")
	(get_child(1).get_child(0) as PanelContainer).custom_minimum_size.x = 800
	(get_child(1).get_child(0) as PanelContainer).add_theme_stylebox_override("panel", _compact_panel())

	var hint := Label.new()
	hint.text = "Haz clic en una tecla y pulsa la nueva. Esc cancela."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 16)
	box.add_child(hint)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	box.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)
	for group in LEFT_COLUMN:
		_add_group(left, group[0], group[1])
	for group in RIGHT_COLUMN:
		_add_group(right, group[0], group[1])
	_add_fixed_group(right)

	# Aviso (conflictos, tecla reservada...). Reserva su espacio para que nada salte.
	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", COLOR_ACCENT)
	_message.add_theme_font_size_override("font_size", 16)
	_message.custom_minimum_size = Vector2(0, 24)
	box.add_child(_message)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	var reset := add_button(buttons, "Restablecer", _on_reset_pressed)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := add_button(buttons, "Volver", ScreenManager.pop_screen)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.grab_focus()

	SettingsManager.bindings_changed.connect(_refresh_keycaps)


func _exit_tree() -> void:
	if _blink != null:
		_blink.kill()


## Mientras espera una tecla, atrapa el evento antes que el resto del juego (incluido Esc).
func _input(event: InputEvent) -> void:
	if _capturing == "":
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_stop_capture()
		_message.text = ""
		get_viewport().set_input_as_handled()
		return
	if not SettingsManager.is_assignable(event):
		return
	get_viewport().set_input_as_handled()
	var action: String = _capturing
	var other: String = _action_using(event, action)
	var result: SettingsManager.Result = SettingsManager.rebind(action, event)
	_stop_capture()
	match result:
		SettingsManager.Result.SWAPPED:
			_message.text = "«%s» usaba esa tecla: se intercambiaron." % _label_of(other)
		SettingsManager.Result.RESERVED:
			_message.text = "Esa tecla está reservada."
		_:
			_message.text = ""
	_refresh_keycaps()


## Un grupo: título dorado + una fila por acción.
func _add_group(parent: Control, title: String, actions: Array) -> void:
	add_caption(parent, title)
	for action in actions:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		parent.add_child(row)
		var label := Label.new()
		label.text = _label_of(action)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var keycap := _make_keycap()
		keycap.pressed.connect(_start_capture.bind(action))
		keycap.pressed.connect(func() -> void: AudioManager.play("click", -4.0))
		row.add_child(keycap)
		_keycaps[action] = keycap
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	parent.add_child(gap)
	_refresh_keycaps()


## Controles que no se pueden cambiar (Esc), mostrados en gris.
func _add_fixed_group(parent: Control) -> void:
	add_caption(parent, "FIJOS")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := Label.new()
	label.text = "Pausa / volver atrás"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var keycap := _make_keycap()
	keycap.text = "ESC"
	keycap.disabled = true
	row.add_child(keycap)


## Una tecla dibujada como tecla de teclado: caja con el borde de abajo más grueso.
func _make_keycap() -> Button:
	var keycap := Button.new()
	keycap.custom_minimum_size = KEYCAP_SIZE
	keycap.add_theme_font_size_override("font_size", 17)
	keycap.add_theme_stylebox_override("normal", _keycap_style(COLOR_KEY_BG, COLOR_GOLD_DIM))
	keycap.add_theme_stylebox_override("hover", _keycap_style(COLOR_BUTTON_HOVER, COLOR_ACCENT))
	keycap.add_theme_stylebox_override("pressed", _keycap_style(COLOR_BUTTON_PRESSED, COLOR_ACCENT, 2))
	keycap.add_theme_stylebox_override("disabled", _keycap_style(COLOR_KEY_BG.darkened(0.35), COLOR_GOLD_DIM.darkened(0.55)))
	var focus := _keycap_style(COLOR_KEY_BG, COLOR_ACCENT)
	focus.draw_center = false
	keycap.add_theme_stylebox_override("focus", focus)
	return keycap


func _keycap_style(bg: Color, border: Color, bottom: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(4)
	s.set_border_width_all(2)
	s.border_width_bottom = bottom
	s.border_color = border
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


## Panel con menos relleno para que quepan las dos columnas en pantalla.
func _compact_panel() -> StyleBoxFlat:
	var s := _panel_style()
	s.set_content_margin_all(22)
	return s


func _label_of(action: String) -> String:
	for entry in SettingsManager.ACTIONS:
		if entry["id"] == action:
			return entry["label"]
	return action


## Otra acción (distinta de `except`) que ya use ese evento, o "".
func _action_using(event: InputEvent, except: String) -> String:
	for entry in SettingsManager.ACTIONS:
		var id: String = entry["id"]
		if id == except:
			continue
		var current: Array[InputEvent] = InputMap.action_get_events(id)
		for e in current:
			if SettingsManager.same_input(e, event):
				return id
	return ""


func _start_capture(action: String) -> void:
	_stop_capture()
	_capturing = action
	_message.text = ""
	var keycap: Button = _keycaps[action]
	keycap.text = "PULSA UNA TECLA"
	keycap.add_theme_stylebox_override("normal", _keycap_style(Color(0.35, 0.26, 0.08), COLOR_ACCENT))
	keycap.add_theme_color_override("font_color", COLOR_ACCENT)
	_blink = create_tween().set_loops()
	_blink.tween_property(keycap, "modulate:a", 0.55, 0.4)
	_blink.tween_property(keycap, "modulate:a", 1.0, 0.4)


func _stop_capture() -> void:
	if _capturing != "" and _keycaps.has(_capturing):
		var keycap: Button = _keycaps[_capturing]
		keycap.modulate.a = 1.0
		keycap.add_theme_stylebox_override("normal", _keycap_style(COLOR_KEY_BG, COLOR_GOLD_DIM))
		keycap.remove_theme_color_override("font_color")
	if _blink != null:
		_blink.kill()
		_blink = null
	_capturing = ""
	_refresh_keycaps()


## Pone en cada tecla el texto de su control actual.
func _refresh_keycaps() -> void:
	for action in _keycaps:
		if action != _capturing:
			(_keycaps[action] as Button).text = SettingsManager.binding_text(action).to_upper()


func _on_reset_pressed() -> void:
	_stop_capture()
	SettingsManager.reset_bindings()
	_message.text = "Controles restablecidos."
