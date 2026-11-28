class_name MenuScreen
extends Control
## Base para los menús: oscurece la escena, centra un panel con título y aplica un
## estilo común que combina con el HUD (marco dorado de esquinas rectas, letra
## monoespaciada en negrita y botones oscuros que se iluminan en dorado).
## PauseMenu, OptionsMenu, ControlsScreen, MainMenu, EndScreen... heredan de aquí
## para no repetir código.
##
## Para cambiar el aspecto de TODOS los menús, basta con editar las constantes de abajo.

## Qué tan oscuro queda el fondo (0.0 = nada, 1.0 = negro total).
const DIM_ALPHA: float = 0.72
## Ancho mínimo del panel en píxeles.
const PANEL_MIN_WIDTH: float = 360.0
## Tamaño de la letra del título.
const TITLE_FONT_SIZE: int = 34
## Duración del fundido de entrada en segundos.
const FADE_TIME: float = 0.15

# --- Paleta (la misma del HUD) ---
const COLOR_PANEL: Color = Color(0.07, 0.06, 0.08, 0.97)
const COLOR_PANEL_BORDER: Color = Color(0.62, 0.50, 0.24)  # dorado apagado
const COLOR_BUTTON: Color = Color(0.13, 0.11, 0.12)
const COLOR_BUTTON_HOVER: Color = Color(0.27, 0.20, 0.09)
const COLOR_BUTTON_PRESSED: Color = Color(0.09, 0.07, 0.05)
const COLOR_ACCENT: Color = Color(0.85, 0.68, 0.30)  # dorado
const COLOR_GOLD_DIM: Color = Color(0.62, 0.50, 0.24)
const COLOR_TEXT: Color = Color(0.95, 0.90, 0.75)  # crema
const COLOR_TEXT_DIM: Color = Color(0.62, 0.58, 0.50)


## Crea el diseño base y devuelve la columna donde se agregan los elementos.
## Estructura: [fondo oscuro] + [CenterContainer > PanelContainer > VBoxContainer].
## El primer hijo de la columna es siempre el título (un Label) y el segundo, el adorno que lo separa.
func build_layout(title_text: String) -> VBoxContainer:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()  # los hijos heredan este estilo

	# Capa oscura que cubre toda la pantalla (y bloquea los clics hacia el juego).
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, DIM_ALPHA)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)

	# Centra el panel en la pantalla.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = title_text.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", COLOR_ACCENT)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 6)
	box.add_child(title)
	box.add_child(MenuOrnament.new(MenuOrnament.Kind.DIVIDER))

	# Remaches dorados en las esquinas del panel (encima del contenido, sin bloquear clics).
	panel.add_child(MenuOrnament.new(MenuOrnament.Kind.STUDS))

	# Aparece con un fundido suave.
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE_TIME)
	return box


## Agrega un botón a la columna y lo conecta a la función callback.
func add_button(parent: Control, button_text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = button_text.to_upper()
	button.custom_minimum_size = Vector2(0, 46)
	button.pressed.connect(callback)
	button.pressed.connect(func() -> void: AudioManager.play("click", -4.0))
	parent.add_child(button)
	return button


## Rótulo pequeño en dorado apagado, como los del HUD (ARMA, OLEADA...). Sirve para separar secciones.
func add_caption(parent: Control, caption_text: String) -> Label:
	var label := Label.new()
	label.text = caption_text.to_upper()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", COLOR_GOLD_DIM)
	parent.add_child(label)
	return label


## Tema común de los menús: letra monoespaciada en negrita (como el HUD) y estilos de botón,
## campo de texto, barra deslizante y separador.
func _make_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Courier New", "Consolas", "Lucida Console", "monospace"])
	font.font_weight = 700

	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 18

	# Botones: oscuros, con borde dorado apagado que se enciende al pasar el mouse.
	t.set_stylebox("normal", "Button", _button_style(COLOR_BUTTON, COLOR_GOLD_DIM.darkened(0.35)))
	t.set_stylebox("hover", "Button", _button_style(COLOR_BUTTON_HOVER, COLOR_ACCENT))
	t.set_stylebox("pressed", "Button", _button_style(COLOR_BUTTON_PRESSED, COLOR_ACCENT))
	t.set_stylebox("disabled", "Button", _button_style(COLOR_BUTTON.darkened(0.3), COLOR_GOLD_DIM.darkened(0.6)))
	# Botón seleccionado con teclado: solo un borde dorado grueso, sin relleno.
	var focus := _button_style(COLOR_BUTTON_HOVER, COLOR_ACCENT)
	focus.draw_center = false
	focus.set_border_width_all(3)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", COLOR_ACCENT)
	t.set_color("font_focus_color", "Button", COLOR_ACCENT)
	t.set_color("font_pressed_color", "Button", COLOR_ACCENT)
	t.set_color("font_disabled_color", "Button", COLOR_TEXT_DIM)
	t.set_font_size("font_size", "Button", 19)

	# Textos: crema con contorno oscuro (igual que el HUD).
	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "Label", 4)
	t.set_font_size("font_size", "Label", 19)

	# Campo de texto (nickname).
	var field := _button_style(Color(0.05, 0.04, 0.05), COLOR_GOLD_DIM)
	var field_focus := _button_style(Color(0.08, 0.06, 0.05), COLOR_ACCENT)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field_focus)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_DIM)
	t.set_color("caret_color", "LineEdit", COLOR_ACCENT)
	t.set_color("selection_color", "LineEdit", Color(0.85, 0.68, 0.30, 0.35))
	t.set_font_size("font_size", "LineEdit", 20)

	# Barra deslizante (volumen): pista oscura, parte llena dorada y un "tirador" cuadrado.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.04, 0.05)
	track.set_border_width_all(2)
	track.border_color = COLOR_GOLD_DIM.darkened(0.35)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	var filled := StyleBoxFlat.new()
	filled.bg_color = COLOR_ACCENT.darkened(0.15)
	filled.content_margin_top = 6
	filled.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", filled)
	var filled_hi := filled.duplicate() as StyleBoxFlat
	filled_hi.bg_color = COLOR_ACCENT
	t.set_stylebox("grabber_area_highlight", "HSlider", filled_hi)
	t.set_icon("grabber", "HSlider", _square_icon(COLOR_TEXT, Vector2i(14, 28)))
	t.set_icon("grabber_highlight", "HSlider", _square_icon(Color.WHITE, Vector2i(14, 28)))
	t.set_icon("grabber_disabled", "HSlider", _square_icon(COLOR_TEXT_DIM, Vector2i(14, 28)))

	# Separador y barra de desplazamiento.
	var line := StyleBoxLine.new()
	line.color = COLOR_GOLD_DIM
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 12)
	var scroll_back := StyleBoxFlat.new()
	scroll_back.bg_color = Color(0.05, 0.04, 0.05)
	var scroll_grab := StyleBoxFlat.new()
	scroll_grab.bg_color = COLOR_GOLD_DIM
	var scroll_grab_hi := StyleBoxFlat.new()
	scroll_grab_hi.bg_color = COLOR_ACCENT
	t.set_stylebox("scroll", "VScrollBar", scroll_back)
	t.set_stylebox("grabber", "VScrollBar", scroll_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", scroll_grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", scroll_grab_hi)
	return t


## Fondo rectangular para un botón (esquinas casi rectas, como los marcos del HUD).
func _button_style(color: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(2)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


## Estilo del panel central: oscuro, esquinas rectas, borde dorado y sombra desplazada (como el HUD).
func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COLOR_PANEL
	s.set_corner_radius_all(2)
	s.set_border_width_all(3)
	s.border_color = COLOR_PANEL_BORDER
	s.set_content_margin_all(30)
	s.shadow_size = 3
	s.shadow_offset = Vector2(6, 6)
	s.shadow_color = Color(0, 0, 0, 0.6)
	return s


## Imagen de un solo color (para el tirador de las barras deslizantes).
func _square_icon(color: Color, icon_size: Vector2i) -> ImageTexture:
	var image := Image.create(icon_size.x, icon_size.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	# Borde oscuro de 2 px para que se vea sobre la barra dorada.
	for x in icon_size.x:
		for y in icon_size.y:
			if x < 2 or y < 2 or x >= icon_size.x - 2 or y >= icon_size.y - 2:
				image.set_pixel(x, y, Color(0.07, 0.06, 0.08))
	return ImageTexture.create_from_image(image)
