class_name EventBanner
extends CanvasLayer
## Aviso corto cuando empieza un evento. Discreto, como el aviso de "¡OLEADA n!" (texto con borde,
## arriba y centrado, que se desvanece solo), pero con una letra cómica (Bangers) y en rojo alarma
## para que se note el peligro. Va un poco más abajo que el de oleadas y no tapa el centro.

const FONT_PATH := "res://assets/fonts/Bangers-Regular.woff2"
## Tono del sonido según el evento (el de gases es grave y amenazante; el de XP doble, agudo).
const PITCHES: Dictionary = {
	"frenzy": 1.25, "loot_hour": 1.0, "tear_gas": 0.8, "curfew": 0.65, "bomb_rain": 1.1,
}
const ALARM := Color(1.0, 0.22, 0.1)
const TOP_Y: float = 172.0
const SIZE: int = 46
const HOLD_SECONDS: float = 1.2

var _label: Label
var _tween: Tween


## Muestra el aviso. Si ya había uno en pantalla, lo reemplaza.
static func show_event(tree: SceneTree, event_name: String, event_type: String) -> void:
	if tree.get_first_node_in_group("boss") != null:
		return   # durante la pelea del jefe no se anuncian eventos
	var banner: EventBanner = tree.get_first_node_in_group("event_banner") as EventBanner
	if banner == null:
		banner = EventBanner.new()
		tree.current_scene.add_child(banner)
	banner.play(event_name, event_type)


func _ready() -> void:
	add_to_group("event_banner")
	layer = 60
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", SIZE)
	_label.add_theme_color_override("font_color", ALARM)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 10)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_label.add_theme_constant_override("shadow_offset_x", 3)
	_label.add_theme_constant_override("shadow_offset_y", 4)
	var font: Font = load(FONT_PATH) as Font
	if font != null:
		_label.add_theme_font_override("font", font)
	_label.modulate.a = 0.0
	add_child(_label)
	get_viewport().size_changed.connect(_place)


func _place() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_label.size = Vector2(vp.x, 70.0)
	_label.position = Vector2(0.0, TOP_Y)
	_label.pivot_offset = _label.size * 0.5


func play(event_name: String, event_type: String) -> void:
	_label.text = event_name
	_place()
	if _tween != null:
		_tween.kill()
	_label.modulate.a = 1.0
	_label.scale = Vector2(1.6, 1.6)
	_label.rotation = 0.0
	AudioManager.play("event_start", -4.0, 0.0, PITCHES.get(event_type, 1.0))
	_tween = create_tween()
	# golpe de entrada: llega grande y se asienta, con un temblor corto de alarma
	_tween.tween_property(_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 6:
		var a: float = deg_to_rad(2.5 if i % 2 == 0 else -2.5) * (1.0 - float(i) / 6.0)
		_tween.tween_property(_label, "rotation", a, 0.04)
	_tween.tween_property(_label, "rotation", 0.0, 0.04)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(_label, "modulate:a", 0.0, 0.4)
