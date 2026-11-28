class_name SmokePuff
extends Node2D
## Nubecita de humo que crece y se desvanece (la usa el Dash nivel 3, "Bomba de humo").
##
## Uso:  SmokePuff.spawn(get_tree().current_scene, global_position, 1.0)

## Segundos que dura la nube.
const LIFETIME: float = 0.55
const COLORS: Array[Color] = [Color(0.86, 0.84, 0.80), Color(0.72, 0.70, 0.68), Color(0.95, 0.93, 0.88)]

var _blobs: Array[Dictionary] = []


## Crea una nube en la posición del mundo dada. size = tamaño relativo (1.0 = normal).
static func spawn(parent: Node, world_position: Vector2, size: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var puff := SmokePuff.new()
	puff.z_index = 50
	parent.add_child(puff)
	puff.global_position = world_position
	puff._start(size)


func _start(size: float) -> void:
	# Varias bolitas que se separan un poco del centro, como una nube de humo.
	for i in 7:
		_blobs.append({
			"offset": Vector2.from_angle(randf() * TAU) * randf_range(4.0, 22.0) * size,
			"radius": randf_range(12.0, 24.0) * size,
			"color": COLORS[i % COLORS.size()],
		})
	scale = Vector2(0.5, 0.5)
	modulate.a = 0.85
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.6, 1.6), LIFETIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", position.y - 14.0, LIFETIME)
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME)
	tween.chain().tween_callback(queue_free)
	queue_redraw()


func _draw() -> void:
	for blob in _blobs:
		draw_circle(blob["offset"], blob["radius"], blob["color"])
