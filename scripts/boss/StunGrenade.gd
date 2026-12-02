class_name StunGrenade
extends GasGrenade
## Granada aturdidora: vuela en arco como la de gas, queda unos instantes en el suelo parpadeando
## (aviso) y explota con un destello que ciega un momento al jugador si está cerca. No hace daño.
## Se esquiva alejándose del círculo blanco que marca el punto de caída.

## Radio de la explosión (px). Dentro de este círculo se recibe el destello.
const BLIND_RADIUS: float = 380.0
const FUSE_SECONDS: float = 0.9

var _fuse_t: float = 0.0


func _land() -> void:
	_landed = true
	_sprite.position = Vector2.ZERO
	_sprite.rotation = 0.0
	AudioManager.play("hit", -8.0, 0.05, 1.6)
	var steps: int = int(FUSE_SECONDS / 0.1)
	for i in steps:
		_fuse_t = float(i + 1) / steps
		_sprite.modulate = Color(2.5, 2.5, 2.5) if i % 2 == 0 else Color.WHITE
		queue_redraw()
		await get_tree().create_timer(0.1, false).timeout
		if not is_inside_tree():
			return
	_bang()


func _bang() -> void:
	GameFeel.burst(_to, Color(1, 1, 0.9), 22, 340.0, 7.0)
	GameFeel.shake(8.0, 0.3)
	AudioManager.play("stun_bang", 6.0, 0.0, 1.0)   # estallido fuerte: crack + golpe grave + pitido de oídos
	AudioManager.play("explosion", 0.0, 0.0, 1.6)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.global_position.distance_to(_to) <= BLIND_RADIUS:
		StunFlash.hit(get_tree())
	queue_free()


func _draw() -> void:
	var local_target: Vector2 = _to - global_position
	if _landed:
		var blink: float = 0.25 + 0.35 * _fuse_t
		draw_arc(local_target, BLIND_RADIUS, 0.0, TAU, 48, Color(1, 1, 0.85, blink + 0.2), 3.0)
		draw_circle(local_target, BLIND_RADIUS * _fuse_t, Color(1, 1, 0.9, 0.10))
		return
	var k: float = clampf(_time / _flight, 0.0, 1.0)
	draw_arc(local_target, BLIND_RADIUS, 0.0, TAU, 48, Color(1, 1, 0.85, 0.2 + 0.25 * k), 3.0)
	draw_ellipse_shadow()
