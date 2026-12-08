extends Label
const PERKS := preload("res://scripts/player/CharacterPerks.gd")

## Nodo Player (de él se lee la vida y las armas).
@export var player: Player
## Nodo WaveManager (de él se lee la oleada actual).
@export var wave_manager: WaveManager

# --- Paleta (cambiar aquí para cambiar los colores de todo el HUD) ---
const GOLD: Color = Color(0.85, 0.68, 0.30)
const GOLD_DIM: Color = Color(0.62, 0.50, 0.24)
const CREAM: Color = Color(0.95, 0.90, 0.75)
const PANEL_BG: Color = Color(0.07, 0.06, 0.08, 0.35)  # el último número es la opacidad (0 = invisible, 1 = sólido)
const PIP_OFF: Color = Color(0.25, 0.22, 0.20)
const HEALTH_BG: Color = Color(0.20, 0.04, 0.06)
const HEALTH_FILL: Color = Color(0.80, 0.12, 0.16)
const HEALTH_FILL_DARK: Color = Color(0.50, 0.06, 0.09)

## Separación del HUD con el borde de la pantalla.
const MARGIN: int = 16
## Ancho de la columna izquierda (barra de vida y arma).
const COLUMN_WIDTH: float = 180.0
## Ancho FIJO de la columna de arriba a la izquierda (arma, objeto...). Antes se ajustaba al texto
## y al cambiar de objeto (corazón <-> bomba) el HUD "se movía"; ahora siempre mide lo mismo.
const LEFT_WIDTH: float = 200.0
## Ancho fijo de la columna de la derecha (oleada, combo y barras de eventos).
const RIGHT_WIDTH: float = 200.0
## Tamaño del icono de la habilidad (abajo a la izquierda) en píxeles.
const ABILITY_ICON_SIZE: float = 40.0
## Tamaño del icono del objeto (corazón, bomba...) en píxeles.
const ICON_SIZE: float = 45.0

var _event_container: VBoxContainer
var _active_events: Dictionary = {}
## Columna de la derecha (oleada, combo...): ahí van también las barras de "Hora del botín" y XP doble.
var _right_col: VBoxContainer
var _health_bar: ProgressBar
var _health_label: Label
var _weapon_name: Label
var _weapon_icon: TextureRect
var _weapon_pips: HBoxContainer
var _item_icon: TextureRect
var _item_name: Label
var _item_bar: ProgressBar
var _item_status: Label
var _item_pips: HBoxContainer
var _item: ConsumableData  # objeto usable que se muestra (null = casilla vacía)
var _ability_frame: PanelContainer
var _ability_icon: TextureRect
var _ability_name: Label
var _ability_bar: ProgressBar
var _ability_status: Label
var _ability: AbilityData  # habilidad que se muestra (null = el panel está oculto)
var _wave_value: Label
var _score_value: Label
var _combo_frame: PanelContainer
var _combo_label: Label
var _combo_bar: ProgressBar
var _xp_value: Label
## true cuando ya se enseñó el aviso de [E] con todos los objetos recogidos (no se repite).
## Consejos de objetos ya mostrados. Son estáticos: no se repiten al reintentar (solo al reabrir el juego).
static var _use_hint_done := false
static var _switch_hint_done := false
var _banner: Label
var _health_tween: Tween
var _banner_tween: Tween
## Aviso de recolección (ítems, armas, instrucciones): abajo y centrado, para no pisar los avisos
## de oleadas y eventos que salen arriba.
var _pickup_banner: Label
var _wave_caption: Label
var _pickup_tween: Tween
var _last_weapon_total: int = 0
static var _switch_weapon_hint_done := false
var _last_health: int = -1


## Textos de teclas que se actualizan solos cuando el jugador cambia un control.
var _weapon_key_caption: Label
var _item_key_caption: Label
var _upgrades_key_caption: Label


func _refresh_key_hints() -> void:
	if _weapon_key_caption != null:
		_weapon_key_caption.text = "[%s] CAMBIAR" % SettingsManager.hint("switch_weapon")
	if _item_key_caption != null:
		_item_key_caption.text = "[%s] CAMBIAR" % SettingsManager.hint("switch_item")
	if _upgrades_key_caption != null:
		_upgrades_key_caption.text = "[%s] MEJORAS" % SettingsManager.hint("open_upgrades")


func _ready() -> void:
	add_to_group("hud") # <--- ESTA LÍNEA ES VITAL PARA LOS EVENTOS Y EL TRUCO
	text = ""
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	SettingsManager.bindings_changed.connect(_refresh_key_hints)
	call_deferred("_refresh_key_hints")

	# Estructura: margen > fila [ columna izquierda | espacio | columna derecha ]
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)

	var row := HBoxContainer.new()
	margin.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(LEFT_WIDTH, 0)
	row.add_child(left)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var right := VBoxContainer.new()
	row.add_child(right)
	_right_col = right
	right.custom_minimum_size = Vector2(RIGHT_WIDTH, 0)   # ancho fijo: el panel de oleada no se mueve cuando salen eventos

	_build_health(left)
	_build_weapon(left)
	_build_item(left)
	_build_ability()
	_build_wave(right)
	_build_combo(right)
	_build_event_panel()
	_build_banner()
	_build_pickup_banner()
	_ignore_mouse(self)  # el HUD nunca debe bloquear clics

	_connect_signals()
	_show_banner("¡PREPÁRATE!")


# ---------------------------------------------------------------------------
# Construcción de la interfaz
# ---------------------------------------------------------------------------

## Barra de vida roja con un corazón y el número de corazones ("3 / 5") dentro.
func _build_health(parent: Control) -> void:
	var frame := _make_frame()
	parent.add_child(frame)

	_health_bar = ProgressBar.new()
	_health_bar.custom_minimum_size = Vector2(COLUMN_WIDTH - 20.0, 32)
	_health_bar.show_percentage = false
	_health_bar.min_value = 0

	var background := StyleBoxFlat.new()
	background.bg_color = HEALTH_BG
	background.set_border_width_all(2)
	background.border_color = Color(0, 0, 0, 0.8)

	var fill := StyleBoxFlat.new()
	fill.bg_color = HEALTH_FILL
	fill.border_width_bottom = 5  # franja oscura abajo: da relieve a la barra
	fill.border_color = HEALTH_FILL_DARK

	_health_bar.add_theme_stylebox_override("background", background)
	_health_bar.add_theme_stylebox_override("fill", fill)
	frame.add_child(_health_bar)

	# Corazón dibujado a la izquierda, dentro de la barra.
	var heart := HeartIcon.new()
	heart.custom_minimum_size = Vector2(22, 22)
	heart.size = Vector2(22, 22)
	heart.position = Vector2(8, 5)
	_health_bar.add_child(heart)

	# Texto centrado dentro de la barra.
	_health_label = Label.new()
	_health_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_health_label.add_theme_font_size_override("font_size", 18)
	_health_label.add_theme_color_override("font_color", CREAM)
	_health_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_health_label.add_theme_constant_override("outline_size", 4)
	_health_bar.add_child(_health_label)


## Arma equipada + una casilla por cada arma del inventario (la dorada es la equipada).
func _build_weapon(parent: Control) -> void:
	var frame := _make_bare_frame()
	parent.add_child(frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	frame.add_child(col)

	# Encabezado: "ARMA ........ [Q] CAMBIAR" (la tecla arriba, como en el panel de objeto, para que el
	# panel no se ensanche con las casillas de las armas).
	var weapon_header := HBoxContainer.new()
	col.add_child(weapon_header)
	weapon_header.add_child(_make_caption("ARMA"))
	var weapon_header_spacer := Control.new()
	weapon_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_header.add_child(weapon_header_spacer)
	_weapon_key_caption = _make_caption("")
	weapon_header.add_child(_weapon_key_caption)

	# Igual que el panel de objeto: miniatura a la izquierda y, a su lado, nombre + casillas.
	var weapon_row := HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 8)
	col.add_child(weapon_row)

	_weapon_icon = TextureRect.new()
	_weapon_icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_row.add_child(_weapon_icon)

	var weapon_info := VBoxContainer.new()
	weapon_info.add_theme_constant_override("separation", 4)
	weapon_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_info.alignment = BoxContainer.ALIGNMENT_CENTER
	weapon_row.add_child(weapon_info)

	_weapon_name = Label.new()
	_weapon_name.clip_text = true   # un nombre largo no ensancha el HUD
	_weapon_name.add_theme_font_size_override("font_size", 22)
	_weapon_name.add_theme_color_override("font_color", CREAM)
	weapon_info.add_child(_weapon_name)

	var bottom := HBoxContainer.new()
	weapon_info.add_child(bottom)

	_weapon_pips = HBoxContainer.new()
	_weapon_pips.add_theme_constant_override("separation", 4)
	_weapon_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_weapon_pips)



## Objeto usable (corazón): icono, nombre, barra de recarga y tecla para usarlo.
func _build_item(parent: Control) -> void:
	var frame := _make_bare_frame()
	parent.add_child(frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	frame.add_child(col)

	var header := HBoxContainer.new()
	col.add_child(header)
	header.add_child(_make_caption("OBJETO"))
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_item_key_caption = _make_caption("")
	header.add_child(_item_key_caption)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	_item_icon = TextureRect.new()
	_item_icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_item_icon)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)

	_item_name = Label.new()
	_item_name.clip_text = true   # un nombre largo no ensancha el HUD
	_item_name.add_theme_font_size_override("font_size", 18)
	_item_name.add_theme_color_override("font_color", CREAM)
	info.add_child(_item_name)

	# Barra de recarga: se va llenando hasta que el objeto está listo.
	_item_bar = ProgressBar.new()
	_item_bar.custom_minimum_size = Vector2(0, 8)
	_item_bar.show_percentage = false
	_item_bar.min_value = 0.0
	_item_bar.max_value = 1.0
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = PIP_OFF
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GOLD
	_item_bar.add_theme_stylebox_override("background", bar_bg)
	_item_bar.add_theme_stylebox_override("fill", bar_fill)
	info.add_child(_item_bar)

	_item_status = _make_caption("")
	_item_status.clip_text = true
	_item_status.add_theme_font_size_override("font_size", 14)
	info.add_child(_item_status)

	# Una casilla por objeto del inventario (dorada = seleccionado).
	_item_pips = HBoxContainer.new()
	_item_pips.add_theme_constant_override("separation", 4)
	info.add_child(_item_pips)

	_refresh_item()


## Actualiza icono, nombre y estado del panel de objeto.
func _refresh_item() -> void:
	_rebuild_item_pips()
	if _item == null:
		_item_icon.texture = null
		_item_name.text = "VACÍO"
		_item_name.modulate = Color(1, 1, 1, 0.4)
		_item_bar.value = 0.0
		_item_status.text = "---"
		return
	_item_icon.texture = _item.get_icon()
	_item_name.text = "%s  x%d" % [PERKS.item_label(_item.display_name).to_upper(), player.get_consumable_count(_item)]
	_item_name.modulate = Color.WHITE
	_update_item_cooldown()


## Dibuja una casilla por objeto del inventario (dorada = el seleccionado).
func _rebuild_item_pips() -> void:
	if _item_pips == null:
		return
	for pip in _item_pips.get_children():
		_item_pips.remove_child(pip)
		pip.queue_free()
	if player == null:
		return
	var selected: int = player.consumables.find(_item)
	for i in player.consumables.size():
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 14)
		pip.color = GOLD if i == selected else PIP_OFF
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_item_pips.add_child(pip)


## Barra y texto de recarga (se llama cada frame desde _process).
func _update_item_cooldown() -> void:
	if _item == null or player == null:
		return
	var left: float = player.get_item_cooldown_left(_item)
	var total: float = player.get_item_cooldown(_item)  # con las mejoras compradas
	if player.get_consumable_count(_item) <= 0:
		_item_bar.value = 0.0
		_item_status.text = "SIN UNIDADES"
		_item_icon.modulate = Color(0.45, 0.45, 0.45)
	elif left > 0.0 and total > 0.0:
		_item_bar.value = 1.0 - minf(left / total, 1.0)
		_item_status.text = "%.1fs" % left
		_item_icon.modulate = Color(0.45, 0.45, 0.45)  # apagado mientras recarga
	else:
		_item_bar.value = 1.0
		_item_status.text = "LISTO"
		_item_icon.modulate = Color.WHITE


func _process(_delta: float) -> void:
	if _combo_frame != null and _combo_frame.visible:
		_combo_bar.value = ScoreManager.combo_fraction()
	_update_item_cooldown()
	_update_ability_cooldown()
	
	# --- ACTUALIZAR TIEMPO DE EVENTOS ---
	for id in _active_events.keys():
		var info = _active_events[id]
		info["time_left"] -= _delta   # mismo reloj que el EventTimeline (así la barra y el evento terminan juntos)
		if info["time_left"] <= 0:
			info["frame"].queue_free()
			_active_events.erase(id)
		else:
			info["time_label"].text = "%.1fs" % info["time_left"]
			info["bar"].value = info["time_left"] / info["total_time"]


## Habilidad (dash): panel pequeño abajo a la izquierda. Solo se ve cuando el jugador tiene una.
func _build_ability() -> void:
	var box := MarginContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		box.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(box)

	_ability_frame = _make_bare_frame()
	_ability_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # pegado a la izquierda
	_ability_frame.size_flags_vertical = Control.SIZE_SHRINK_END      # pegado abajo
	_ability_frame.visible = false
	box.add_child(_ability_frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_ability_frame.add_child(col)
	col.add_child(_make_caption("HABILIDAD"))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	_ability_icon = TextureRect.new()
	_ability_icon.custom_minimum_size = Vector2(ABILITY_ICON_SIZE, ABILITY_ICON_SIZE)
	_ability_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ability_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_ability_icon)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)

	_ability_name = Label.new()
	_ability_name.add_theme_font_size_override("font_size", 16)
	_ability_name.add_theme_color_override("font_color", CREAM)
	info.add_child(_ability_name)

	# Barra de recarga: se va llenando hasta que la habilidad está lista.
	_ability_bar = ProgressBar.new()
	_ability_bar.custom_minimum_size = Vector2(0, 6)
	_ability_bar.show_percentage = false
	_ability_bar.min_value = 0.0
	_ability_bar.max_value = 1.0
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = PIP_OFF
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GOLD
	_ability_bar.add_theme_stylebox_override("background", bar_bg)
	_ability_bar.add_theme_stylebox_override("fill", bar_fill)
	info.add_child(_ability_bar)

	_ability_status = _make_caption("")
	_ability_status.add_theme_font_size_override("font_size", 12)
	info.add_child(_ability_status)


## Muestra u oculta el panel y actualiza el icono y el nombre de la habilidad.
func _refresh_ability() -> void:
	if _ability_frame == null:
		return
	_ability_frame.visible = _ability != null
	if _ability == null:
		return
	_ability_icon.texture = _ability.get_icon()
	_ability_name.text = _ability.display_name.to_upper()
	_update_ability_cooldown()


## Barra y texto de recarga de la habilidad (se llama cada frame desde _process).
func _update_ability_cooldown() -> void:
	if _ability == null or player == null:
		return
	var left: float = player.get_ability_cooldown_left()
	var total: float = player.get_ability_cooldown()  # con las mejoras compradas
	if player.is_plantita_active():
		_ability_bar.value = 1.0
		_ability_status.text = "ACTIVA"
		_ability_icon.modulate = Color(0.6, 1.0, 0.65)
	elif left > 0.0 and total > 0.0:
		_ability_bar.value = 1.0 - minf(left / total, 1.0)
		_ability_status.text = "%.1fs" % left
		_ability_icon.modulate = Color(0.45, 0.45, 0.45)  # apagada mientras recarga
	else:
		_ability_bar.value = 1.0
		_ability_status.text = "LISTO [%s]" % SettingsManager.hint("dash")
		_ability_icon.modulate = Color.WHITE


## Panel de la oleada actual (esquina superior derecha).
func _build_wave(parent: Control) -> void:
	var frame := _make_bare_frame()
	frame.custom_minimum_size = Vector2(150, 0)
	parent.add_child(frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	frame.add_child(col)

	var caption := _make_caption("OLEADA")
	_wave_caption = caption
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)

	_wave_value = Label.new()
	_wave_value.text = "- / -"
	_wave_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_value.add_theme_font_size_override("font_size", 30)
	_wave_value.add_theme_color_override("font_color", CREAM)
	col.add_child(_wave_value)

	# Puntaje de la partida en curso (lo calcula ScoreManager).
	var score_caption := _make_caption("PUNTOS")
	score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score_caption)

	_score_value = Label.new()
	_score_value.text = "0"
	_score_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_value.add_theme_font_size_override("font_size", 24)
	_score_value.add_theme_color_override("font_color", GOLD)
	col.add_child(_score_value)

	# XP para comprar mejoras (la gasta la pantalla de mejoras, tecla F).
	var xp_caption := _make_caption("XP")
	xp_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(xp_caption)

	_xp_value = Label.new()
	_xp_value.text = "0"
	_xp_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_value.add_theme_font_size_override("font_size", 24)
	_xp_value.add_theme_color_override("font_color", CREAM)
	col.add_child(_xp_value)

	var upgrades_hint := _make_caption("")
	_upgrades_key_caption = upgrades_hint
	upgrades_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(upgrades_hint)


## Aviso grande que aparece arriba al centro y se desvanece solo.
## Marco del combo (debajo de la oleada): "COMBO 4 x1.5" y una barra que se vacía hasta romperse.
func _build_combo(parent: Control) -> void:
	_combo_frame = _make_bare_frame()
	_combo_frame.custom_minimum_size = Vector2(150, 0)
	_combo_frame.visible = false
	parent.add_child(_combo_frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_combo_frame.add_child(col)

	var caption := _make_caption("COMBO")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)

	_combo_label = Label.new()
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.add_theme_font_size_override("font_size", 26)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.15))
	col.add_child(_combo_label)

	_combo_bar = ProgressBar.new()
	_combo_bar.show_percentage = false
	_combo_bar.max_value = 1.0
	_combo_bar.custom_minimum_size = Vector2(0, 8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.55, 0.15)
	var back := StyleBoxFlat.new()
	back.bg_color = PIP_OFF
	_combo_bar.add_theme_stylebox_override("fill", fill)
	_combo_bar.add_theme_stylebox_override("background", back)
	col.add_child(_combo_bar)


func _build_banner() -> void:
	var box := MarginContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("margin_top", 110)
	add_child(box)

	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_banner.add_theme_font_size_override("font_size", 40)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.modulate.a = 0.0
	box.add_child(_banner)


func _build_pickup_banner() -> void:
	var box := MarginContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("margin_bottom", 72)
	add_child(box)

	_pickup_banner = Label.new()
	_pickup_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_banner.size_flags_vertical = Control.SIZE_SHRINK_END
	_pickup_banner.add_theme_font_size_override("font_size", 30)
	_pickup_banner.add_theme_color_override("font_color", GOLD)
	_pickup_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_pickup_banner.add_theme_constant_override("outline_size", 7)
	_pickup_banner.modulate.a = 0.0
	box.add_child(_pickup_banner)


## Marco retro: fondo oscuro, borde dorado, esquinas rectas y sombra desplazada.
## Igual que _make_frame() pero SIN cuadro (sin fondo, borde ni sombra): solo el contenido, para
## no tapar la vista del mapa. Los textos conservan su contorno oscuro para leerse bien.
func _make_bare_frame() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_frame() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_content_margin_all(8)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 2
	style.shadow_offset = Vector2(3, 3)
	panel.add_theme_stylebox_override("panel", style)
	return panel


## Rótulo pequeño en dorado apagado (ARMA, OLEADA...).
func _make_caption(caption_text: String) -> Label:
	var label := Label.new()
	label.text = caption_text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", GOLD_DIM)
	return label


## Tema del HUD: letra monoespaciada (Courier/Consolas) en negrita.
## Si el sistema no tiene esas fuentes, Godot usa la suya por defecto.
func _make_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Courier New", "Consolas", "Lucida Console", "monospace"])
	font.font_weight = 700
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 18
	# Contorno oscuro en todos los textos: se leen bien aunque el panel sea transparente.
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "Label", 4)
	return t


## Hace que ningún elemento del HUD capture el mouse.
func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


# ---------------------------------------------------------------------------
# Señales
# ---------------------------------------------------------------------------

func _connect_signals() -> void:
	if player == null:
		push_warning("HUD: falta asignar el Player en el Inspector")
	else:
		player.health_changed.connect(_on_health_changed)
		player.weapon_changed.connect(_on_weapon_changed)
		player.consumable_added.connect(_on_consumable_added)
		player.consumable_selected.connect(_on_consumable_selected)
		player.consumable_count_changed.connect(_on_consumable_count_changed)
		_item = player.get_selected_consumable()
		_refresh_item()
		player.ability_changed.connect(_on_ability_changed)
		_ability = player.ability
		_refresh_ability()
		# El Player ya se inicializó antes que el HUD, así que leemos su estado actual.
		_on_health_changed(player.health, player.max_health)
		_on_weapon_changed(player.weapon, 0, player.inventory.size())

	if wave_manager == null:
		push_warning("HUD: falta asignar el WaveManager en el Inspector")
	else:
		wave_manager.wave_started.connect(_on_wave_started)
		wave_manager.all_waves_completed.connect(_on_all_waves_completed)

	ScoreManager.score_changed.connect(_on_score_changed)
	ScoreManager.combo_changed.connect(_on_combo_changed)
	_on_score_changed(ScoreManager.score)
	UpgradeManager.xp_changed.connect(_on_xp_changed)
	_on_xp_changed(UpgradeManager.xp)


func _on_score_changed(new_score: int) -> void:
	_score_value.text = str(new_score)


## Muestra u oculta el marco del combo y actualiza su texto ("4  x1.5").
func _on_combo_changed(kills: int, multiplier: float) -> void:
	_combo_frame.visible = kills > 0
	if kills > 0:
		_combo_label.text = "%d  x%s" % [kills, ScoreManager.multiplier_text(multiplier)]


func _on_xp_changed(new_xp: int) -> void:
	_xp_value.text = str(new_xp)


## La barra se llena/vacía con una animación corta y parpadea al recibir daño.
func _on_health_changed(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_label.text = "%d / %d" % [current, maximum]

	if _health_tween != null:
		_health_tween.kill()
	_health_tween = create_tween()
	_health_tween.tween_property(_health_bar, "value", float(current), 0.25)

	if _last_health >= 0 and current < _last_health:
		_health_bar.modulate = Color(1.8, 1.8, 1.8)  # destello al recibir daño
		_health_tween.parallel().tween_property(_health_bar, "modulate", Color.WHITE, 0.25)
	_last_health = current


## Muestra el nombre del arma y dibuja una casilla por arma (dorada = equipada).
func _on_weapon_changed(weapon: WeaponData, slot: int, total: int) -> void:
	_weapon_name.text = "SIN ARMA" if weapon == null else weapon.weapon_name.to_upper()
	if weapon == null:
		_weapon_icon.texture = null
	elif weapon.icon != null:
		_weapon_icon.texture = weapon.icon
	else:
		_weapon_icon.texture = load("res://assets/items/escopeta.png")   # misma imagen de respaldo que el arma en el suelo

	# Si el número de armas subió, se recogió una nueva: aviso abajo (con la instrucción solo la 1.ª vez).
	if total > _last_weapon_total and _last_weapon_total > 0 and player != null:
		var picked: WeaponData = player.inventory.get_at(total - 1)
		var msg: String = "¡%s!" % (picked.weapon_name.to_upper() if picked != null else "ARMA")
		if not _switch_weapon_hint_done and total >= 2:
			_switch_weapon_hint_done = true
			msg += "  [%s] CAMBIAR DE ARMA" % SettingsManager.hint("switch_weapon")
		_show_pickup(msg)
	_last_weapon_total = total

	for pip in _weapon_pips.get_children():
		_weapon_pips.remove_child(pip)
		pip.queue_free()
	for i in total:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 14)
		pip.color = GOLD if i == slot else PIP_OFF
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_weapon_pips.add_child(pip)


## Al recoger un objeto usable se muestra en el panel y se avisa con el banner.
func _on_consumable_added(data: ConsumableData) -> void:
	_refresh_item()
	var text: String = "¡%s!" % PERKS.item_label(data.display_name).to_upper()
	# Cada consejo sale UNA sola vez: "clic derecho" al recoger el primer objeto, y "[E] cambiar"
	# la primera vez que se tienen dos objetos distintos. Después solo sale el nombre del objeto.
	if not _use_hint_done:
		_use_hint_done = true
		text += "  [%s] USAR" % SettingsManager.hint("use_item")
	elif not _switch_hint_done and player != null and player.consumables.size() >= 2:
		_switch_hint_done = true
		text += "  [%s] CAMBIAR DE OBJETO" % SettingsManager.hint("switch_item")
	_show_pickup(text)


## Al recoger o usar una unidad se actualiza el número del panel.
func _on_consumable_count_changed(_data: ConsumableData, _count: int) -> void:
	_refresh_item()


## Al cambiar de objeto con la tecla E se actualiza el panel.
func _on_consumable_selected(data: ConsumableData) -> void:
	_item = data
	_refresh_item()


## Al conseguir una habilidad aparece el panel y se avisa con el banner.
func _on_ability_changed(data: AbilityData) -> void:
	_ability = data
	_refresh_ability()
	if data != null:
		_show_pickup("¡%s!  [%s] PARA USAR" % [data.display_name.to_upper(), SettingsManager.hint("dash")])


## Cuando empieza una oleada, el WaveManager ya sacó esa oleada de su cola (Queue),
## así que las que quedan en la cola + la actual = total de oleadas.
func _on_wave_started(number: int) -> void:
	if wave_manager.room_mode:
		return   # en el mapa de la UNAL el panel lo maneja CampusRun (set_wave_panel)
	var total: int = number + wave_manager.waves.size()
	_wave_value.text = "%d / %d" % [number, total]
	_show_banner("¡OLEADA %d!" % number)


## Cambia el título y el valor del panel de oleada (CampusRun lo usa para mostrar "SALAS 3 / 25" o "JEFE").
func set_wave_panel(caption_text: String, value_text: String) -> void:
	if _wave_caption != null:
		_wave_caption.text = caption_text
	_wave_value.text = value_text


func _on_all_waves_completed() -> void:
	_wave_value.text = "¡JEFE!"


## Aviso de recolección (abajo, centrado). Se desvanece solo.
func _show_pickup(message: String) -> void:
	_pickup_banner.text = message
	_pickup_banner.modulate.a = 1.0
	if _pickup_tween != null:
		_pickup_tween.kill()
	_pickup_tween = create_tween()
	_pickup_tween.tween_interval(1.8)
	_pickup_tween.tween_property(_pickup_banner, "modulate:a", 0.0, 0.6)


## Muestra un aviso grande que se desvanece solo.
func _show_banner(message: String) -> void:
	_banner.text = message
	_banner.modulate.a = 1.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(1.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)

## Crea el contenedor para los eventos activos (abajo a la derecha).
func _build_event_panel() -> void:
	var box := MarginContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		box.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(box)
	
	_event_container = VBoxContainer.new()
	_event_container.size_flags_horizontal = Control.SIZE_SHRINK_END
	_event_container.size_flags_vertical = Control.SIZE_SHRINK_END
	_event_container.add_theme_constant_override("separation", 8)
	box.add_child(_event_container)

## Agrega un panelito para un evento que acaba de empezar.
## Los eventos que dan una ventaja (Hora del botín y XP doble) van en la columna derecha, justo debajo
## del combo, como una barra de tiempo con el nombre del evento. Los demás van abajo a la derecha.
const BUFF_EVENTS: Array = ["loot_hour", "frenzy"]

func add_event_ui(event_id: String, event_name: String, duration: float, event_type: String = "") -> void:
	var is_buff: bool = event_type in BUFF_EVENTS and _right_col != null
	var frame: PanelContainer = _make_bare_frame() if is_buff else _make_frame()
	frame.custom_minimum_size = Vector2(RIGHT_WIDTH, 0)
	
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	frame.add_child(col)
	
	var header := HBoxContainer.new()
	col.add_child(header)
	
	var name_label := Label.new()
	name_label.text = event_name
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", GOLD)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var bar_color: Color = GOLD
	if event_type == "frenzy":
		bar_color = Color(0.35, 0.85, 1.0)   # XP doble: celeste, para distinguirlo del botín (dorado)
		name_label.add_theme_color_override("font_color", bar_color)
	
	var time_label := Label.new()
	time_label.text = "%.1fs" % duration
	time_label.add_theme_font_size_override("font_size", 14)
	time_label.add_theme_color_override("font_color", CREAM)
	header.add_child(time_label)
	
	# Barrita que se va vaciando
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.max_value = 1.0
	bar.value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_color
	var back := StyleBoxFlat.new()
	back.bg_color = PIP_OFF
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	col.add_child(bar)
	
	if is_buff:
		_right_col.add_child(frame)   # debajo del combo
	else:
		_event_container.add_child(frame)
	_active_events[event_id] = {
		"frame": frame, 
		"time_label": time_label, 
		"bar": bar,
		"time_left": duration,
		"total_time": duration
	}

## Quita el panelito cuando el evento termina.
func remove_event_ui(event_id: String) -> void:
	if _active_events.has(event_id):
		_active_events[event_id]["frame"].queue_free()
		_active_events.erase(event_id)

## Corazón dibujado con dos círculos y un triángulo (no necesita imagen ni fuente).
class HeartIcon extends Control:
	var color: Color = Color(1.0, 0.88, 0.88)

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		draw_circle(Vector2(s * 0.30, s * 0.32), s * 0.26, color)
		draw_circle(Vector2(s * 0.70, s * 0.32), s * 0.26, color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(s * 0.06, s * 0.42),
			Vector2(s * 0.94, s * 0.42),
			Vector2(s * 0.50, s * 0.94),
		]), color)

## Muestra un aviso grande en el centro de la pantalla (lo usa el sistema de eventos).
func show_event_banner(message: String) -> void:
	_show_banner(message)
