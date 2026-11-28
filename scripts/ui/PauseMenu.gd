class_name PauseMenu
extends MenuScreen
## Menú de pausa: Continuar, Reintentar, Opciones, Salir.

var _retry_button: Button
var _retry_armed := false


func _ready() -> void:
	var box := build_layout("PAUSA")
	add_button(box, "Continuar", ScreenManager.pop_screen).grab_focus()
	_retry_button = add_button(box, "Reintentar", _on_retry_pressed)
	add_button(box, "Opciones", func() -> void: ScreenManager.push_screen(OptionsMenu.new()))
	add_button(box, "Salir del juego", get_tree().quit)


## Dos pulsaciones: la primera pide confirmación (se pierde la partida en curso).
func _on_retry_pressed() -> void:
	if not _retry_armed:
		_retry_armed = true
		_retry_button.text = "¿Seguro? Pulsa otra vez"
		return
	# Misma secuencia que el botón Reintentar de la pantalla final.
	while not ScreenManager.is_empty():
		ScreenManager.pop_screen()
	ScreenManager.pause_enabled = true
	get_tree().reload_current_scene()
