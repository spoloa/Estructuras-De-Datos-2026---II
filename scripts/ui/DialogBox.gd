class_name DialogBox
extends CanvasLayer
## Caja de diálogo estilo Undertale: recuadro negro con borde blanco abajo de la pantalla, texto que
## se escribe letra por letra con el "blip" y un triángulo parpadeante cuando la línea termina.
##
## Mientras está abierta el juego queda en pausa y, al cerrarla, vuelve al estado en que estaba.
## No necesita escena: se arma por código, igual que CampusHUD.
##
## Controles: clic izquierdo, Espacio o Enter = mostrar toda la línea / pasar a la siguiente.
##            Esc = saltar todo el diálogo.
##
## Uso:
##   var box := DialogBox.play(self, ["Primera línea.", "Segunda línea."])
##   await box.finished
##   # opcional: DialogBox.play(self, [...], Color(1.0, 0.45, 0.35)) para cambiar el color del texto.

signal finished

const FONT: Font = preload("res://assets/fonts/Perfect DOS VGA 437 Win.ttf")
const BLIP: AudioStream = preload("res://assets/sfx/blip_texto.wav")

## Letras por segundo al escribir.
const TYPING_SPEED: float = 40.0
## Cada cuántas letras suena el "blip".
const BEEP_INTERVAL: int = 3
const FONT_SIZE: int = 32
const BOX_HEIGHT: float = 190.0
const MARGIN: float = 40.0
const BORDER: int = 6
const TEXT_PADDING: float = 24.0
## Segundos al inicio en los que se ignoran los clics: el jugador viene disparando con el clic
## izquierdo y no debe saltarse el diálogo sin querer.
const INPUT_GUARD: float = 0.25

var lines: Array[String] = []
var text_color: Color = Color.WHITE

var _index: int = -1
var _typing: bool = false
var _char_index: float = 0.0
var _beep_counter: int = 0
var _time: float = 0.0
var _closed: bool = false
var _was_paused: bool = false
var _prev_pause_enabled: bool = true

var _panel: Panel
var _label: Label
var _arrow: Polygon2D
var _blip: AudioStreamPlayer


## Crea la caja, la agrega a 'host' y la devuelve. Espera con: await box.finished
static func play(host: Node, new_lines: Array, color: Color = Color.WHITE) -> DialogBox:
	var box := DialogBox.new()
	for line in new_lines:
		box.lines.append(str(line))
	box.text_color = color
	host.add_child(box)
	return box


func _ready() -> void:
	layer = 90   # por encima del HUD y del fundido del jefe (capa 80)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_prev_pause_enabled = ScreenManager.pause_enabled
	get_tree().paused = true
	ScreenManager.pause_enabled = false   # Esc aquí salta el diálogo, no abre la pausa
	_build()
	_next_line()


func _build() -> void:
	_panel = Panel.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = MARGIN
	_panel.offset_right = -MARGIN
	_panel.offset_top = -(BOX_HEIGHT + MARGIN)
	_panel.offset_bottom = -MARGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(BORDER)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_label = Label.new()
	_label.anchor_right = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = TEXT_PADDING
	_label.offset_top = TEXT_PADDING - 4.0
	_label.offset_right = -TEXT_PADDING
	_label.offset_bottom = -TEXT_PADDING
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", text_color)
	_panel.add_child(_label)

	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, 0), Vector2(24, 0), Vector2(12, 14)])
	_arrow.color = text_color
	_arrow.visible = false
	_panel.add_child(_arrow)

	_blip = AudioStreamPlayer.new()
	_blip.stream = BLIP
	if AudioServer.get_bus_index("Efectos") != -1:
		_blip.bus = "Efectos"   # respeta el volumen de efectos de Opciones
	add_child(_blip)


func _process(delta: float) -> void:
	if _closed:
		return
	_time += delta
	# triángulo abajo a la derecha, parpadea cuando la línea ya terminó de escribirse
	_arrow.position = Vector2(_panel.size.x - 52.0, _panel.size.y - 40.0)
	_arrow.visible = (not _typing) and fmod(_time, 0.8) < 0.5
	if not _typing:
		return
	_char_index += TYPING_SPEED * delta
	var total: int = _label.text.length()
	if int(_char_index) >= total:
		_label.visible_characters = -1   # -1 = mostrar todo
		_typing = false
		return
	_label.visible_characters = int(_char_index)
	if _label.visible_characters > _beep_counter * BEEP_INTERVAL:
		_beep_counter += 1
		var current: String = _label.text[_label.visible_characters - 1]
		if current != " " and current != "\n":
			_blip.pitch_scale = randf_range(0.9, 1.1)   # variación para que no suene robótico
			_blip.play()


func _input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	var advance: bool = event.is_action_pressed("ui_accept") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not advance:
		return
	get_viewport().set_input_as_handled()
	if _time < INPUT_GUARD:
		return
	if _typing:
		_char_index = float(_label.text.length())
		_label.visible_characters = -1
		_typing = false
		_blip.stop()
	else:
		_next_line()


func _next_line() -> void:
	_index += 1
	if _index >= lines.size():
		_close()
		return
	_label.text = "* " + lines[_index]   # el asterisco es el toque Undertale
	_label.visible_characters = 0
	_char_index = 0.0
	_beep_counter = 0
	_typing = true


func _close() -> void:
	if _closed:
		return
	_closed = true
	_restore()
	finished.emit()
	queue_free()


## Deja la pausa y el menú de pausa como estaban antes de abrir la caja.
func _restore() -> void:
	get_tree().paused = _was_paused
	ScreenManager.pause_enabled = _prev_pause_enabled


func _exit_tree() -> void:
	# Si la caja se borra desde fuera (cambio de escena) no debe dejar el juego pausado.
	if not _closed:
		_closed = true
		_restore()
