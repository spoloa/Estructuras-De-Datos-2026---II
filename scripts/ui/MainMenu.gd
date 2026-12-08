class_name MainMenu
extends MenuScreen
## Menú principal: Jugar, Ranking, Controles, Opciones, Cambiar nombre y Salir.
##
## Hereda de MenuScreen (igual que PauseMenu y OptionsMenu) para reutilizar
## build_layout() y add_button(). Es la raíz de la escena MainMenu.tscn.
##
## Importante: este menú NO se apila en el ScreenManager (no pausa el juego);
## simplemente es una escena que se cambia por Main.tscn al pulsar Jugar.

## Escena del juego. Cambiar aquí si el nivel principal se mueve o se renombra.
const GAME_SCENE: String = "res://scenes/Main.tscn"

var _player_label: Label
var _pick_open: bool = false


func _ready() -> void:
	# En el menú principal Esc no debe abrir la pausa.
	ScreenManager.pause_enabled = false
	UpgradeManager.reset()  # se descartan las mejoras de la partida anterior; la XP también vuelve a 0
	AudioManager.play_music("menu")

	var game_title: String = ProjectSettings.get_setting("application/config/name", "Juego")
	var box := build_layout(game_title)

	# build_layout() crea primero un fondo semitransparente: aquí lo volvemos sólido.
	(get_child(0) as ColorRect).color = Color(0.03, 0.03, 0.04, 1.0)
	(get_child(1).get_child(0) as PanelContainer).custom_minimum_size.x = 480  # antes de agregar el resplandor (cambia los índices)
	_add_backdrop()
	# El primer hijo de la columna es el título: lo hacemos más grande.
	(box.get_child(0) as Label).add_theme_font_size_override("font_size", 40)

	_player_label = Label.new()
	_player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_label.add_theme_color_override("font_color", COLOR_ACCENT)
	box.add_child(_player_label)
	_refresh_player_label()
	PlayerProfile.nickname_changed.connect(func(_name: String) -> void:
		_refresh_player_label()
		_ask_character_if_needed.call_deferred())

	add_button(box, "Jugar", _on_play_pressed).grab_focus()
	add_button(box, "Ranking", _on_ranking_pressed)
	add_button(box, "Controles", _on_controls_pressed)
	add_button(box, "Personaje", func() -> void: ScreenManager.push_screen(preload("res://scripts/ui/SkinScreen.gd").new()))
	add_button(box, "Opciones", _on_options_pressed)
	add_button(box, "Cambiar nombre", _on_change_name_pressed)
	add_button(box, "Salir", get_tree().quit)

	var footer := Label.new()
	footer.text = "Estructuras de Datos · 2026-II"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 14)
	footer.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	box.add_child(footer)

	# Primera vez (o perfil borrado): se pide el nombre antes de jugar.
	if not PlayerProfile.has_nickname():
		_ask_nickname.call_deferred(true)
	else:
		_ask_character_if_needed.call_deferred()


## Si este perfil todavía no eligió personaje, se abre la pantalla obligatoria (El Parcero / La Parcera).
func _ask_character_if_needed() -> void:
	if not is_inside_tree() or not PlayerProfile.has_nickname():
		return
	if preload("res://scripts/player/SkinUnlocks.gd").has_chosen():
		return
	if _pick_open:
		return
	_pick_open = true
	var screen := CharacterPickScreen.new()
	screen.tree_exited.connect(func() -> void: _pick_open = false)
	ScreenManager.push_screen(screen)


## Muestra "Jugador: nombre" arriba de los botones.
func _refresh_player_label() -> void:
	_player_label.text = "%s" % PlayerProfile.nickname if PlayerProfile.has_nickname() else ""


func _ask_nickname(first_time: bool) -> void:
	ScreenManager.push_screen(NicknameScreen.new(first_time))


func _on_change_name_pressed() -> void:
	_ask_nickname(false)


## Empieza la partida.
func _on_play_pressed() -> void:
	if not PlayerProfile.has_nickname():
		_ask_nickname(true)
		return
	if not preload("res://scripts/player/SkinUnlocks.gd").has_chosen():
		_ask_character_if_needed()   # sin personaje elegido no se puede jugar
		return
	ScreenManager.pause_enabled = true  # ya dentro del juego, Esc vuelve a abrir la pausa
	get_tree().change_scene_to_file("res://scenes/LoreIntro.tscn")


## Abre el ranking de mejores partidas (se apila con ScreenManager; Esc o "Volver" lo cierran).
func _on_ranking_pressed() -> void:
	ScreenManager.push_screen(RankingScreen.new())


## Abre la pantalla para ver y cambiar los controles.
func _on_controls_pressed() -> void:
	ScreenManager.push_screen(ControlsScreen.new())


## Abre las opciones (sonido y acceso a los controles).
func _on_options_pressed() -> void:
	ScreenManager.push_screen(OptionsMenu.new())


## Fondo del menú: un resplandor cálido en el centro que se oscurece hacia los bordes.
func _add_backdrop() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.20, 0.14, 0.07, 1.0))
	gradient.set_color(1, Color(0.02, 0.02, 0.03, 1.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 512
	var glow := TextureRect.new()
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	move_child(glow, 1)  # justo encima del fondo y debajo del panel
