class_name CharacterPickScreen
extends MenuScreen
## Elección obligatoria del personaje inicial (la primera vez que un perfil entra al juego):
## "El Parcero" o "La Parcera". Sin elegir no se puede jugar ni cerrar esta pantalla (igual que el nickname).
## Los dos vienen desbloqueados y no llevan habilidad; los demás personajes se ganan con misiones
## (ver SkinUnlocks.gd) y se eligen luego desde "Personaje".

const SKINS_PATH := "res://scripts/player/Skins.gd"
const UNLOCKS_PATH := "res://scripts/player/SkinUnlocks.gd"
const CHOICES: Array[String] = ["clasico", "parcera"]
const PREVIEW_SIZE: float = 200.0
const WALK_STEP: float = 0.13

## ScreenManager: Esc no cierra esta pantalla.
var blocks_cancel: bool = true

var _skins: GDScript
var _previews: Array[TextureRect] = []
var _frame: int = 1
var _walk_time: float = 0.0
var _picked: bool = false


func _ready() -> void:
	_skins = load(SKINS_PATH) as GDScript
	var box: VBoxContainer = build_layout("ELIGE A TU PERSONAJE")
	(get_child(0) as ColorRect).color = Color(0.07, 0.07, 0.1, 0.97)
	(get_child(1).get_child(0) as PanelContainer).custom_minimum_size.x = 620

	var info := Label.new()
	info.text = "Con ellos empiezas a jugar. Los demás personajes\nse desbloquean cumpliendo misiones."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	box.add_child(info)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	box.add_child(row)

	var first_button: Button = null
	for id in CHOICES:
		var skin: Dictionary = _skins.SKINS[_skins.index_of(id)]
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 8)
		row.add_child(col)

		var preview := TextureRect.new()
		preview.custom_minimum_size = Vector2(PREVIEW_SIZE, PREVIEW_SIZE)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		col.add_child(preview)
		_previews.append(preview)

		var name_label := Label.new()
		name_label.text = String(skin["name"])
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 22)
		name_label.add_theme_color_override("font_color", COLOR_ACCENT)
		col.add_child(name_label)

		var button := add_button(col, "ELEGIR", _on_pick.bind(id))
		if first_button == null:
			first_button = button
	_show_frames()
	first_button.grab_focus.call_deferred()


func _process(delta: float) -> void:
	_walk_time += delta
	if _walk_time >= WALK_STEP:
		_walk_time = 0.0
		_frame = (_frame + 1) % _skins.WALK_FRAMES
		_show_frames()


func _show_frames() -> void:
	for i in CHOICES.size():
		_previews[i].texture = _skins.preview_frame(CHOICES[i], _frame)


func _on_pick(id: String) -> void:
	if _picked:
		return
	_picked = true
	_skins.select(id)
	(load(UNLOCKS_PATH) as GDScript).mark_chosen()
	AudioManager.play("pickup", -6.0, 0.0, 1.2)
	ScreenManager.pop_screen()
