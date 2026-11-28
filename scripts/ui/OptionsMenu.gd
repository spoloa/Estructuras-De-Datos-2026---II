class_name OptionsMenu
extends MenuScreen
## Menú de opciones (se abre desde la pausa y desde el menú principal).
##   SONIDO    -> tres barras: volumen general, música y efectos.
##   CONTROLES -> abre ControlsScreen para cambiar las teclas.
## Los valores se guardan solos (ver SettingsManager).

## Barras de volumen: [clave de SettingsManager, texto que se muestra].
const VOLUME_ROWS: Array[Array] = [
	["master", "Volumen general"],
	["music", "Música"],
	["sfx", "Efectos"],
]

var _sliders: Dictionary = {}
var _percent_labels: Dictionary = {}


func _ready() -> void:
	var box := build_layout("OPCIONES")
	(get_child(1).get_child(0) as PanelContainer).custom_minimum_size.x = 600

	add_caption(box, "Sonido")
	for row in VOLUME_ROWS:
		_add_volume_row(box, row[0], row[1])
	add_button(box, "Restablecer sonido", _on_reset_volumes)

	box.add_child(MenuOrnament.new(MenuOrnament.Kind.DIVIDER))
	add_caption(box, "Controles")
	add_button(box, "Cambiar controles", func() -> void: ScreenManager.push_screen(ControlsScreen.new()))

	box.add_child(MenuOrnament.new(MenuOrnament.Kind.DIVIDER))
	var back := add_button(box, "Volver", ScreenManager.pop_screen)
	# El primer elemento seleccionado es la barra del volumen general: se mueve con las flechas.
	(_sliders["master"] as HSlider).grab_focus.call_deferred()
	back.focus_neighbor_top = back.get_path_to(_sliders["master"])


## Una fila: nombre + barra + porcentaje.
func _add_volume_row(parent: Control, key: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(210, 0)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = SettingsManager.get_volume(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(220, 28)
	row.add_child(slider)

	var percent := Label.new()
	percent.custom_minimum_size = Vector2(72, 0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.add_theme_color_override("font_color", COLOR_ACCENT)
	row.add_child(percent)

	_sliders[key] = slider
	_percent_labels[key] = percent
	_update_percent(key)
	slider.value_changed.connect(func(value: float) -> void:
		SettingsManager.set_volume(key, value)
		_update_percent(key))
	# Al soltar la barra suena un efecto, para oír cómo quedó el volumen.
	slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play("pickup", -4.0))


func _update_percent(key: String) -> void:
	var value: float = (_sliders[key] as HSlider).value
	(_percent_labels[key] as Label).text = "%d%%" % roundi(value * 100.0)


func _on_reset_volumes() -> void:
	SettingsManager.reset_volumes()
	for key in _sliders:
		(_sliders[key] as HSlider).set_value_no_signal(1.0)
		_update_percent(key)
