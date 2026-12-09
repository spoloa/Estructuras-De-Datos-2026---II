class_name KeyPiece
extends Area2D
## Pedazo de "llave" en el suelo: ahora es un SNACK (provisión) que el jugador recoge. Se crea desde
## código (no necesita escena). Al tocarlo el jugador emite 'collected' y desaparece. CampusRun cuenta
## los pedazos. Hay 5 snacks distintos (snack_index 0..4): botella de agua, salchipapa, arepa con
## queso, doritos y gomitas; CampusRun le asigna uno distinto a cada pedazo.

signal collected(piece: KeyPiece)

const RADIUS: float = 50.0
const GOLD := Color(0.95, 0.78, 0.25)

## Texturas de los 5 snacks (pixel art generado por tools/make_snack_sprites.py). El orden coincide
## con snack_index 0..4.
const SNACK_TEXTURES: Array[Texture2D] = [
	preload("res://assets/items/snacks/snack_agua.png"),
	preload("res://assets/items/snacks/snack_salchipapa.png"),
	preload("res://assets/items/snacks/snack_arepa.png"),
	preload("res://assets/items/snacks/snack_doritos.png"),
	preload("res://assets/items/snacks/snack_gomitas.png"),
]

## Nombre legible de cada snack, alineado con SNACK_TEXTURES (índice = snack_index 0..4). Se usa en el
## mensaje "¡CONSEGUISTE <nombre>!" que muestra CampusRun al recoger la provisión.
const SNACK_NAMES: Array[String] = [
	"AGUA CRISTAL",
	"SALCHIPAPA",
	"AREPA CON QUESO",
	"DORITOS",
	"GOMITAS TRULULU",
]

## Cuál de los 5 snacks muestra este pedazo. Lo fija CampusRun antes de añadirlo a la escena.
var snack_index: int = 0

var _time: float = 0.0
var _taken: bool = false
var _sprite: Sprite2D


func _ready() -> void:
	add_to_group("key_piece")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	# Sprite del snack que corresponde (se queda fijo; el bob y el aro dorado se dibujan en _process/_draw).
	_sprite = Sprite2D.new()
	_sprite.texture = SNACK_TEXTURES[clampi(snack_index, 0, SNACK_TEXTURES.size() - 1)]
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	# Bob suave del snack (mismo movimiento que tenía la llave dibujada).
	if _sprite != null:
		_sprite.position = Vector2(0.0, sin(_time * 3.0) * 6.0)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _taken or not (body is Player):
		return
	_taken = true
	AudioManager.play("pickup")
	collected.emit(self)
	queue_free()


func _draw() -> void:
	# Aro/pulso dorado del suelo que marca el pedazo (igual que antes, debajo del snack).
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
	draw_circle(Vector2.ZERO, RADIUS + 6.0 * pulse, Color(GOLD.r, GOLD.g, GOLD.b, 0.12 + 0.12 * pulse))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(GOLD.r, GOLD.g, GOLD.b, 0.35 + 0.25 * pulse), 2.0)
