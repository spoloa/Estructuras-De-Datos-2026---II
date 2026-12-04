class_name KeyPiece
extends Area2D
## Pedazo de llave en el suelo. Se crea desde código (no necesita escena).
## Al tocarlo el jugador emite 'collected' y desaparece. CampusRun cuenta los pedazos.

signal collected(piece: KeyPiece)

const RADIUS: float = 50.0
const GOLD := Color(0.95, 0.78, 0.25)

var _time: float = 0.0
var _taken: bool = false


func _ready() -> void:
	add_to_group("key_piece")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _taken or not (body is Player):
		return
	_taken = true
	AudioManager.play("pickup")
	collected.emit(self)
	queue_free()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
	draw_circle(Vector2.ZERO, RADIUS + 6.0 * pulse, Color(GOLD.r, GOLD.g, GOLD.b, 0.12 + 0.12 * pulse))
	draw_set_transform(Vector2(0.0, sin(_time * 3.0) * 6.0), 0.0, Vector2(1.7, 1.7))
	# cabeza redonda de la llave, caña y dientes
	draw_arc(Vector2(-14, -4), 11.0, 0.0, TAU, 24, GOLD, 5.0)
	draw_line(Vector2(-3, -4), Vector2(26, -4), GOLD, 5.0)
	draw_line(Vector2(16, -4), Vector2(16, 8), GOLD, 5.0)
	draw_line(Vector2(25, -4), Vector2(25, 5), GOLD, 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
