class_name PauseMenu
extends MenuScreen
## Menú de pausa: resumen de la partida, Continuar, Mejoras, Opciones, Menú principal y Salir.

## Escena del menú principal.
const MENU_SCENE: String = "res://scenes/MainMenu.tscn"


func _ready() -> void:
	var box := build_layout("PAUSA")
	_add_summary(box)
	add_button(box, "Continuar", ScreenManager.pop_screen).grab_focus()
	add_button(box, "Mejoras  [%s]" % SettingsManager.hint("open_upgrades"), func() -> void: ScreenManager.push_screen(UpgradeScreen.new()))
	add_button(box, "Opciones", func() -> void: ScreenManager.push_screen(OptionsMenu.new()))
	add_button(box, "Menú principal", _on_main_menu_pressed)
	add_button(box, "Salir del juego", get_tree().quit)


## Dos datos de la partida (puntos y XP) con el mismo estilo de los paneles del HUD.
func _add_summary(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	box.add_child(row)
	_add_stat(row, "PUNTOS", str(ScoreManager.score))
	_add_stat(row, "XP", str(UpgradeManager.xp))


func _add_stat(row: HBoxContainer, caption_text: String, value_text: String) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var caption := add_caption(col, caption_text)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var value := Label.new()
	value.text = value_text
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 28)
	value.add_theme_color_override("font_color", COLOR_ACCENT)
	col.add_child(value)


## Abandona la partida y vuelve al menú principal.
func _on_main_menu_pressed() -> void:
	# Se vacía la pila de pantallas (el último pop_screen() reanuda el juego): ScreenManager es un
	# Autoload, así que la pila sobreviviría al cambio de escena.
	while not ScreenManager.is_empty():
		ScreenManager.pop_screen()
	get_tree().change_scene_to_file(MENU_SCENE)
