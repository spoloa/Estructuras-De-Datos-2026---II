extends Node
## Ajustes del jugador: volumen (general, música y efectos) y controles reasignables.
## Todo se guarda en user://settings.cfg y se carga solo al abrir el juego.
##
## Se registra como Autoload con el nombre "SettingsManager" y debe ir ANTES de AudioManager
## en la lista (Proyecto > Configuración del proyecto > Globales). Por eso este script NO
## declara class_name (igual que ScoreManager y ScreenManager).
##
## Controles:
##   - ACTIONS lista las acciones que el jugador puede reasignar (con su texto y su grupo).
##   - Cada acción tiene UNA sola tecla o botón del mouse (el que aparece en pantalla).
##   - Si el jugador elige una tecla que ya usa otra acción, las dos se INTERCAMBIAN
##     (así nunca queda una acción sin tecla).
##   - Esc no se puede reasignar: siempre es "pausa / volver atrás".
##   - Los textos del HUD y los menús piden la tecla con binding_text(), así que se
##     actualizan solos cuando el jugador cambia un control (señal bindings_changed).
##
## Volumen: las claves son "master", "music" y "sfx" y el valor va de 0.0 a 1.0.

## Se emite cuando cambia cualquier control.
signal bindings_changed
## Se emite cuando cambia un volumen.
signal volume_changed(key: String, value: float)

## Dónde se guardan los ajustes.
const SAVE_PATH: String = "user://settings.cfg"

## Resultado de reasignar un control.
##   OK       -> se asignó
##   SWAPPED  -> se asignó y la otra acción que usaba esa tecla recibió la tecla anterior
##   RESERVED -> esa tecla no se puede usar (Esc)
enum Result { OK, SWAPPED, RESERVED }

## Acciones reasignables, en el orden en que se muestran en la pantalla de controles.
const ACTIONS: Array[Dictionary] = [
	{"id": "move_up", "label": "Mover arriba", "group": "MOVIMIENTO"},
	{"id": "move_down", "label": "Mover abajo", "group": "MOVIMIENTO"},
	{"id": "move_left", "label": "Mover a la izquierda", "group": "MOVIMIENTO"},
	{"id": "move_right", "label": "Mover a la derecha", "group": "MOVIMIENTO"},
	{"id": "shoot", "label": "Disparar", "group": "COMBATE"},
	{"id": "switch_weapon", "label": "Cambiar arma", "group": "COMBATE"},
	{"id": "dash", "label": "Habilidad (dash)", "group": "COMBATE"},
	{"id": "use_item", "label": "Usar objeto", "group": "OBJETOS"},
	{"id": "switch_item", "label": "Cambiar objeto", "group": "OBJETOS"},
	{"id": "open_upgrades", "label": "Abrir mejoras", "group": "OBJETOS"},
	{"id": "toggle_map", "label": "Abrir mapa", "group": "MAPA"},
]

## Volúmenes: clave -> bus de audio.
const VOLUME_BUSES: Dictionary = {
	"master": AudioBuses.MASTER,
	"music": AudioBuses.MUSIC,
	"sfx": AudioBuses.SFX,
}

## Nombres en español de las teclas que en inglés se leen raro.
const KEY_NAMES: Dictionary = {
	KEY_SPACE: "Espacio",
	KEY_ENTER: "Enter",
	KEY_BACKSPACE: "Borrar",
	KEY_ESCAPE: "Esc",
	KEY_UP: "Flecha arriba",
	KEY_DOWN: "Flecha abajo",
	KEY_LEFT: "Flecha izq.",
	KEY_RIGHT: "Flecha der.",
	KEY_CTRL: "Ctrl",
	KEY_ALT: "Alt",
	KEY_CAPSLOCK: "Bloq Mayús",
	KEY_DELETE: "Supr",
	KEY_PAGEUP: "Re Pág",
	KEY_PAGEDOWN: "Av Pág",
}

## Si es false no escribe el archivo (lo usan las pruebas para no tocar los ajustes reales).
var autosave: bool = true
var _save_pending: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBuses.ensure()
	ensure_actions()
	load_settings()


## Crea las acciones que falten (por ejemplo "dash") y les pone su tecla de fábrica si no tienen.
func ensure_actions() -> void:
	for entry in ACTIONS:
		var action: String = entry["id"]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if _current_event(action) == null:
			_apply_event(action, default_event(action))


# ---------------------------------------------------------------------------
# Controles
# ---------------------------------------------------------------------------

## Evento (tecla o botón del mouse) que trae cada acción de fábrica.
func default_event(action: String) -> InputEvent:
	match action:
		"move_up": return _key(KEY_W)
		"move_down": return _key(KEY_S)
		"move_left": return _key(KEY_A)
		"move_right": return _key(KEY_D)
		"shoot": return _mouse(MOUSE_BUTTON_LEFT)
		"use_item": return _mouse(MOUSE_BUTTON_RIGHT)
		"switch_weapon": return _key(KEY_Q)
		"switch_item": return _key(KEY_E)
		"dash": return _key(KEY_SHIFT, KEY_LOCATION_LEFT)
		"open_upgrades": return _key(KEY_U)
		"toggle_map": return _key(KEY_M)
	return null


## Evento que usa ahora la acción (null si no tiene).
func _current_event(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return event
	return null


## Texto corto de la tecla de una acción, para mostrar en pantalla (ej. "E", "Clic izq.", "Shift izq.").
func binding_text(action: String) -> String:
	var event: InputEvent = _current_event(action)
	return event_text(event) if event != null else "---"


## Igual que binding_text() pero en mayúsculas (para los rótulos del HUD).
func hint(action: String) -> String:
	return binding_text(action).to_upper()


## Texto de un evento.
func event_text(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "Clic izq."
			MOUSE_BUTTON_RIGHT: return "Clic der."
			MOUSE_BUTTON_MIDDLE: return "Clic central"
			_: return "Botón %d" % (event as InputEventMouseButton).button_index
	if event is InputEventKey:
		var key_event: InputEventKey = event
		var code: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		var name_text: String = KEY_NAMES.get(code, OS.get_keycode_string(code))
		if code == KEY_SHIFT or code == KEY_CTRL or code == KEY_ALT:
			if key_event.location == KEY_LOCATION_LEFT:
				name_text += " izq."
			elif key_event.location == KEY_LOCATION_RIGHT:
				name_text += " der."
		return name_text
	return "---"


## true si el evento sirve para asignarlo (tecla o botón del mouse; la rueda no).
func is_assignable(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventMouseButton:
		var button: int = (event as InputEventMouseButton).button_index
		return (event as InputEventMouseButton).pressed and button >= MOUSE_BUTTON_LEFT and button <= MOUSE_BUTTON_MIDDLE
	return false


## Asigna un control a una acción. Si otra acción ya usaba esa tecla, se intercambian.
func rebind(action: String, event: InputEvent) -> Result:
	var clean: InputEvent = _clean_copy(event)
	if clean == null:
		return Result.RESERVED
	if clean is InputEventKey and (clean as InputEventKey).physical_keycode == KEY_ESCAPE:
		return Result.RESERVED
	var old: InputEvent = _current_event(action)
	var result: Result = Result.OK
	for entry in ACTIONS:
		var other: String = entry["id"]
		if other != action and same_input(_current_event(other), clean):
			if old != null:
				_apply_event(other, old)  # la otra acción recibe la tecla que tenía esta
			result = Result.SWAPPED
			break
	_apply_event(action, clean)
	if autosave:
		save_settings()
	bindings_changed.emit()
	return result


## Devuelve todos los controles a los de fábrica.
func reset_bindings() -> void:
	for entry in ACTIONS:
		_apply_event(entry["id"], default_event(entry["id"]))
	if autosave:
		save_settings()
	bindings_changed.emit()


## true si los dos eventos son la misma tecla o el mismo botón del mouse.
func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		var ka: InputEventKey = a
		var kb: InputEventKey = b
		if _code(ka) != _code(kb):
			return false
		# Shift/Ctrl/Alt izquierdo y derecho cuentan como teclas distintas.
		if ka.location != KEY_LOCATION_UNSPECIFIED and kb.location != KEY_LOCATION_UNSPECIFIED:
			return ka.location == kb.location
		return true
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


## Convierte un evento en un diccionario simple para guardarlo en el archivo.
func event_to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {"type": "key", "code": int(_code(event as InputEventKey)), "location": int((event as InputEventKey).location)}
	if event is InputEventMouseButton:
		return {"type": "mouse", "button": int((event as InputEventMouseButton).button_index)}
	return {}


## Lo contrario de event_to_dict(). Devuelve null si el diccionario no sirve.
func event_from_dict(data: Variant) -> InputEvent:
	if not data is Dictionary:
		return null
	var d: Dictionary = data
	match d.get("type", ""):
		"key":
			var code: int = int(d.get("code", 0))
			if code <= 0:
				return null
			return _key(code as Key, int(d.get("location", 0)) as KeyLocation)
		"mouse":
			var button: int = int(d.get("button", 0))
			if button < MOUSE_BUTTON_LEFT or button > MOUSE_BUTTON_MIDDLE:
				return null
			return _mouse(button as MouseButton)
	return null


func _key(code: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.location = location
	return event


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	return event


func _code(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


## Copia limpia del evento (solo tecla/botón, sin estado de "presionado" ni modificadores).
func _clean_copy(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var key_event: InputEventKey = event
		var code: Key = _code(key_event)
		if code == KEY_NONE:
			return null
		var loc: KeyLocation = key_event.location if code in [KEY_SHIFT, KEY_CTRL, KEY_ALT] else KEY_LOCATION_UNSPECIFIED
		return _key(code, loc)
	if event is InputEventMouseButton:
		return _mouse((event as InputEventMouseButton).button_index)
	return null


func _apply_event(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action) or event == null:
		return
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)


# ---------------------------------------------------------------------------
# Volumen
# ---------------------------------------------------------------------------

## Volumen de "master", "music" o "sfx" (0.0 a 1.0).
func get_volume(key: String) -> float:
	return AudioBuses.get_linear(VOLUME_BUSES.get(key, AudioBuses.MASTER))


## Cambia un volumen (0.0 a 1.0) y lo guarda.
func set_volume(key: String, value: float) -> void:
	if not VOLUME_BUSES.has(key):
		return
	value = clampf(value, 0.0, 1.0)
	AudioBuses.set_linear(VOLUME_BUSES[key], value)
	volume_changed.emit(key, value)
	_schedule_save()


## Vuelve los tres volúmenes al 100 %.
func reset_volumes() -> void:
	for key in VOLUME_BUSES:
		set_volume(key, 1.0)


# ---------------------------------------------------------------------------
# Guardar y cargar
# ---------------------------------------------------------------------------

## Guarda volumen y controles en SAVE_PATH.
func save_settings() -> void:
	var config := ConfigFile.new()
	for key in VOLUME_BUSES:
		config.set_value("audio", key, get_volume(key))
	for entry in ACTIONS:
		var event: InputEvent = _current_event(entry["id"])
		if event != null:
			config.set_value("controls", entry["id"], event_to_dict(event))
	if config.save(SAVE_PATH) != OK:
		push_warning("SettingsManager: no se pudo guardar %s" % SAVE_PATH)


## Lee SAVE_PATH y aplica lo que encuentre (si no existe, quedan los valores de fábrica).
func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		for key in VOLUME_BUSES:
			AudioBuses.set_linear(VOLUME_BUSES[key], 1.0)
		return
	for key in VOLUME_BUSES:
		AudioBuses.set_linear(VOLUME_BUSES[key], float(config.get_value("audio", key, 1.0)))
	for entry in ACTIONS:
		var event: InputEvent = event_from_dict(config.get_value("controls", entry["id"], null))
		if event != null:
			_apply_event(entry["id"], event)
	bindings_changed.emit()


## Guarda medio segundo después del último cambio (los sliders cambian muchas veces por segundo).
func _schedule_save() -> void:
	if _save_pending or not is_inside_tree():
		return
	_save_pending = true
	await get_tree().create_timer(0.5, true, false, true).timeout
	_save_pending = false
	if autosave:
		save_settings()
