class_name StunFlash
extends CanvasLayer
## Destello de granada aturdidora: la pantalla se pone blanca un instante y se aclara despacio
## (el jugador queda "enceguecido" un momento, sin daño). Solo hay uno a la vez.

const PEAK_ALPHA: float = 0.8
const HOLD_SECONDS: float = 0.3

var _rect: ColorRect
var _tween: Tween


## Lanza el destello. 'seconds' es lo que tarda en aclararse del todo.
static func hit(tree: SceneTree, seconds: float = 2.2) -> void:
	var flash: StunFlash = tree.get_first_node_in_group("stun_flash") as StunFlash
	if flash == null:
		flash = StunFlash.new()
		tree.current_scene.add_child(flash)
	flash.play(seconds)


func _ready() -> void:
	add_to_group("stun_flash")
	layer = 85
	_rect = ColorRect.new()
	_rect.color = Color(1.0, 1.0, 0.95)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.modulate.a = 0.0
	add_child(_rect)


func play(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_rect.modulate.a = PEAK_ALPHA
	_tween = create_tween()
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(_rect, "modulate:a", 0.0, seconds).set_ease(Tween.EASE_OUT)
