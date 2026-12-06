class_name BlindOverlay
extends CanvasLayer
## Ceguera breve y "justa" del vómito de la Cachaza: una neblina cálida translúcida que
## cubre la pantalla y se desvanece en unos pocos segundos. NUNCA es negra ni opaca, así
## que el jugador puede seguir jugando (solo ve un poco nublado). Va en una capa por debajo
## de la de los menús (ScreenManager usa layer=100) para que pausas/menús se sigan viendo.
##
## Es un nodo "solo código": no necesita .tscn.
## Uso:  BlindOverlay.spawn(self, blind_time)   # el jugador pasa 'self'

## Capa de dibujo: alta (por encima del HUD) pero por debajo de los menús (100).
const LAYER: int = 90
## Color de la neblina: blanco cálido/amarillento, siempre translúcido (alpha <= ~0.8,
## nunca llega a opaco para que el juego siga siendo jugable).
const HAZE_COLOR: Color = Color(1.0, 0.98, 0.9, 0.75)
## Alpha inicial de la segunda capa (un toque más cálida, da sensación de borroso).
const HAZE2_COLOR: Color = Color(1.0, 0.85, 0.55, 0.52)

var _rects: Array[ColorRect] = []


## Crea la neblina en el árbol y la desvanece en "duration" segundos. tree_owner es
## cualquier nodo dentro del árbol (el jugador pasa 'self'). Con duration <= 0 no hace nada.
static func spawn(tree_owner: Node, duration: float) -> void:
	if tree_owner == null or not tree_owner.is_inside_tree() or duration <= 0.0:
		return
	var overlay := BlindOverlay.new()
	overlay.layer = LAYER
	# Colgarla de la raíz del árbol para que viva aunque cambie el nodo que la pidió.
	tree_owner.get_tree().root.add_child(overlay)
	overlay._start(duration)


func _start(duration: float) -> void:
	_add_rect(HAZE_COLOR)
	_add_rect(HAZE2_COLOR)
	# Desvanece ambas capas a transparente y se autodestruye al terminar.
	var tween := create_tween().set_parallel(true)
	for rect in _rects:
		tween.tween_property(rect, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(queue_free)


## Añade un ColorRect a pantalla completa que nunca captura clics.
func _add_rect(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.offset_left = 0.0
	rect.offset_top = 0.0
	rect.offset_right = 0.0
	rect.offset_bottom = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # nunca bloquea clics
	add_child(rect)
	_rects.append(rect)
