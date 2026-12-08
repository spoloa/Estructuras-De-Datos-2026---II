class_name BossHealthBar
extends Control
## Barra del jefe (abajo al centro, para no tapar a la tanqueta). Fase 1: barra de "blindaje" que se llena al derrotar a los
## agentes. Fase 2: barra roja con la vida de la tanqueta. Se construye por código con los
## colores dorados del HUD.

const GOLD := Color(0.85, 0.68, 0.30)
const CREAM := Color(0.95, 0.90, 0.75)
const STEEL := Color(0.45, 0.58, 0.78)
const STEEL_DARK := Color(0.25, 0.33, 0.48)
const RED := Color(0.80, 0.12, 0.16)
const RED_DARK := Color(0.50, 0.06, 0.09)
const BAR_SIZE := Vector2(620, 24)

var _title: Label
var _subtitle: Label
var _bar: ProgressBar
var _fill: StyleBoxFlat
var _boss: TankBoss
var _total: int = 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN   # crece hacia arriba desde el borde inferior
	box.offset_top = -16.0
	box.offset_bottom = -16.0
	box.offset_left = -BAR_SIZE.x * 0.5
	box.offset_right = BAR_SIZE.x * 0.5
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	_title = _make_label(28, GOLD)
	_title.text = "TANQUETA DEL ESIRF"
	box.add_child(_title)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.06, 0.08, 0.85)
	back.set_border_width_all(3)
	back.border_color = GOLD
	_fill = StyleBoxFlat.new()
	_fill.bg_color = STEEL
	_fill.border_width_bottom = 4
	_fill.border_color = STEEL_DARK
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", _fill)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar)

	_subtitle = _make_label(18, CREAM)
	box.add_child(_subtitle)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func _make_label(size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func bind(boss: TankBoss) -> void:
	_boss = boss
	boss.armor_progress.connect(_on_armor_progress)
	boss.health_changed.connect(_on_health_changed)
	boss.phase_changed.connect(_on_phase_changed)
	boss.defeated.connect(_on_defeated)


func _on_phase_changed(phase: int) -> void:
	if phase == 1:
		_fill.bg_color = STEEL
		_fill.border_color = STEEL_DARK
		_subtitle.text = "BLINDAJE ACTIVO  -  derrota a los agentes del ESIRF"
	elif phase == 3:
		# Fase 3: jefe aéreo (helicóptero + tigre militar frentón). La tanqueta reenvía las señales
		# del jefe aéreo, así que la barra sigue enlazada a la tanqueta. El max del jefe aéreo NO es
		# _boss.max_health (esa es la vida de la tanqueta): se toma del health_changed reenviado
		# (su `maximum`), que _on_health_changed ya aplica a _bar.max_value. El jefe aéreo emite su
		# health_changed con la vida llena ANTES de este phase_changed(3)? No garantizado, así que
		# dejamos la barra llena de momento y el primer health_changed reenviado fijará el max real.
		_fill.bg_color = RED
		_fill.border_color = RED_DARK
		if _bar.max_value > 0.0:
			_bar.value = _bar.max_value
		_title.text = "TIGRE MILITAR EN HELICÓPTERO"
		_subtitle.text = "¡Baja del aire para golpearlo! Esquiva disparos y bolsas de dinero"
	else:
		_fill.bg_color = RED
		_fill.border_color = RED_DARK
		_bar.max_value = _boss.max_health
		_bar.value = _boss.max_health
		_subtitle.text = "¡Expuesta! Esquiva el chorro de agua con jabón"


func _on_armor_progress(cleared: int, total: int) -> void:
	_total = maxi(1, total)
	_bar.max_value = _total
	create_tween().tween_property(_bar, "value", float(cleared), 0.25)
	_subtitle.text = "BLINDAJE ACTIVO  -  agentes derrotados %d / %d" % [cleared, _total]


func _on_health_changed(current: int, maximum: int) -> void:
	_bar.max_value = maximum
	create_tween().tween_property(_bar, "value", float(current), 0.15)


func _on_defeated() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)
