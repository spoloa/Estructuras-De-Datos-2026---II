extends MenuScreen
## Selector de personaje (skins): flechas para cambiar, vista previa caminando y botón para elegir.
## Se abre desde el menú principal. La elección se guarda por perfil (ver Skins.gd).

const SKINS_PATH := "res://scripts/player/Skins.gd"
const UNLOCKS_PATH := "res://scripts/player/SkinUnlocks.gd"
const PREVIEW_SIZE: float = 160.0
const WALK_STEP: float = 0.13

var _skins: GDScript
var _unlocks: GDScript
var _index: int = 0
var _preview: TextureRect
var _name: Label
var _desc: Label
var _ability: Label
var _choose: Button
var _frame: int = 1
var _walk_time: float = 0.0


func _ready() -> void:
	_skins = load(SKINS_PATH) as GDScript
	_unlocks = load(UNLOCKS_PATH) as GDScript
	_index = _skins.index_of(_skins.selected_id())
	var box := build_layout("PERSONAJE")

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)

	var left := add_button(row, "<", func() -> void: _move(-1))
	left.custom_minimum_size = Vector2(56, 56)

	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(PREVIEW_SIZE, PREVIEW_SIZE)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_preview)

	var right := add_button(row, ">", func() -> void: _move(1))
	right.custom_minimum_size = Vector2(56, 56)

	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 26)
	_name.add_theme_color_override("font_color", COLOR_ACCENT)
	box.add_child(_name)

	_desc = Label.new()
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(380, 0)
	_desc.add_theme_font_size_override("font_size", 16)
	_desc.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	box.add_child(_desc)

	_ability = Label.new()
	_ability.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability.custom_minimum_size = Vector2(420, 0)
	_ability.add_theme_font_size_override("font_size", 16)
	_ability.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	box.add_child(_ability)

	_choose = add_button(box, "ELEGIR", _on_choose)
	add_button(box, "Volver", ScreenManager.pop_screen)
	_refresh()


func _process(delta: float) -> void:
	_walk_time += delta
	if _walk_time >= WALK_STEP:
		_walk_time = 0.0
		_frame = (_frame + 1) % _skins.WALK_FRAMES
		_show_frame()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_left"):
		_move(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_move(1)
		get_viewport().set_input_as_handled()


func _move(step: int) -> void:
	_index = posmod(_index + step, _skins.count())
	_refresh()


func _show_frame() -> void:
	var id: String = String(_skins.SKINS[_index]["id"])
	_preview.texture = _skins.preview_frame(id, _frame)
	# bloqueado: se ve en silueta oscura
	_preview.modulate = Color.WHITE if _unlocks.is_unlocked(id) else Color(0.08, 0.08, 0.1, 1.0)


func _refresh() -> void:
	var skin: Dictionary = _skins.SKINS[_index]
	var id: String = String(skin["id"])
	var unlocked: bool = _unlocks.is_unlocked(id)
	_name.text = String(skin["name"]) if unlocked else "%s  (BLOQUEADO)" % String(skin["name"])
	if unlocked:
		_desc.text = String(skin["desc"])
		_desc.add_theme_color_override("font_color", COLOR_TEXT_DIM)
		var chosen: bool = id == _skins.selected_id()
		_choose.text = "ELEGIDO" if chosen else "ELEGIR"
		_choose.disabled = chosen
	else:
		_desc.text = "MISIÓN: %s\nProgreso: %d / %d" % [_unlocks.mission_text(id), _unlocks.progress(id), _unlocks.goal(id)]
		_desc.add_theme_color_override("font_color", COLOR_ACCENT)
		_choose.text = "BLOQUEADO"
		_choose.disabled = true
	# La habilidad se muestra siempre (también bloqueado) para que se sepa qué se gana al desbloquearlo.
	# Los personajes sin habilidad (Parcero y Parcera) no muestran nada.
	_ability.text = "HABILIDAD\n%s" % String(skin["ability"]) if skin.has("ability") else ""
	_ability.visible = skin.has("ability")
	_show_frame()


func _on_choose() -> void:
	_skins.select(String(_skins.SKINS[_index]["id"]))
	_refresh()
	AudioManager.play("pickup", -6.0, 0.0, 1.2)
	# Al elegir personaje se cierra esta pantalla y se vuelve al menú principal (con una pausita
	# para que se alcance a ver el "ELEGIDO").
	_choose.disabled = true
	var timer := get_tree().create_timer(0.35, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_inside_tree():
			ScreenManager.pop_screen())
