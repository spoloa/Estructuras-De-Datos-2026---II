class_name MenuOrnament
extends Control
## Adornos dibujados por código (no necesitan imágenes) para que los menús combinen con el HUD.
##
##   DIVIDER -> línea dorada con un rombo en el centro (separa el título del contenido).
##   STUDS   -> cuatro remaches en las esquinas de un panel (se pone encima del panel).
##
## Uso:  parent.add_child(MenuOrnament.new(MenuOrnament.Kind.DIVIDER))

enum Kind { DIVIDER, STUDS }

const GOLD: Color = Color(0.85, 0.68, 0.30)
const GOLD_DIM: Color = Color(0.62, 0.50, 0.24)

var kind: Kind = Kind.DIVIDER


func _init(p_kind: Kind = Kind.DIVIDER) -> void:
	kind = p_kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind == Kind.DIVIDER:
		custom_minimum_size = Vector2(0, 16)
	else:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	if kind == Kind.DIVIDER:
		_draw_divider()
	else:
		_draw_studs()


func _draw_divider() -> void:
	var mid := Vector2(size.x / 2.0, size.y / 2.0)
	var gap: float = 14.0
	draw_line(Vector2(0, mid.y), Vector2(mid.x - gap, mid.y), GOLD_DIM, 2.0)
	draw_line(Vector2(mid.x + gap, mid.y), Vector2(size.x, mid.y), GOLD_DIM, 2.0)
	# Rombo central.
	draw_colored_polygon(PackedVector2Array([
		mid + Vector2(0, -6), mid + Vector2(8, 0), mid + Vector2(0, 6), mid + Vector2(-8, 0)
	]), GOLD)
	# Dos rombitos a los lados.
	for side in [-1.0, 1.0]:
		var c: Vector2 = mid + Vector2(side * 24.0, 0)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -3), c + Vector2(4, 0), c + Vector2(0, 3), c + Vector2(-4, 0)
		]), GOLD_DIM)


func _draw_studs() -> void:
	# Este adorno vive dentro del panel (que le deja el margen de contenido); se dibuja hacia
	# afuera de ese margen para que los remaches queden pegados a las esquinas del panel.
	var margin := Vector4(0, 0, 0, 0)  # izquierda, arriba, derecha, abajo
	var panel := get_parent() as PanelContainer
	if panel != null:
		var style: StyleBox = panel.get_theme_stylebox("panel")
		margin = Vector4(style.get_margin(SIDE_LEFT), style.get_margin(SIDE_TOP), style.get_margin(SIDE_RIGHT), style.get_margin(SIDE_BOTTOM))
	var inset: float = 8.0
	var xs: Array[float] = [inset - margin.x, size.x + margin.z - inset]
	var ys: Array[float] = [inset - margin.y, size.y + margin.w - inset]
	for x in xs:
		for y in ys:
			draw_rect(Rect2(Vector2(x - 3, y - 3), Vector2(6, 6)), GOLD)
			draw_rect(Rect2(Vector2(x - 1, y - 1), Vector2(2, 2)), Color(0.07, 0.06, 0.08))
