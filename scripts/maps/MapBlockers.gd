class_name MapBlockers
extends RefCounted
## Hace que solo se pueda caminar por el SUELO de cada mapa.
##
## Las paredes, edificios y bordes que están dibujados en el mapa (arriba, a los lados, abajo)
## reciben colisión, y la zona de aparición de enemigos se limita al suelo.
## Los objetos de decoración del suelo (barricadas, árboles...) NO bloquean: los enemigos no
## rodean obstáculos y se atascarían.
##
## Se activa solo (lo llama GameFlow) y solo para los mapas de la carpeta Tilesets/mapas. El
## nombre del archivo decide qué preset usar (el sufijo "_opaco" se ignora). Con cualquier otro
## mapa (por ejemplo el original) no hace nada.

## Tamaño con el que están dibujados los mapas (px del dibujo).
const MAP_SIZE_PX := Vector2(960, 540)
## Grosor del borde no caminable de los mapas (px del dibujo).
const BORDER_PX: float = 16.0

## Por mapa (todo en px del dibujo de 960x540):
##   "top"    alto de la pared/edificio de arriba, que no se pisa.
##   "solids" otros rectángulos no caminables (portón, pilares...).
##   "walk"   rectángulo del suelo usado para hacer aparecer enemigos (si no, lo calcula con "top").
const PRESETS := {
	"A_plaza_che": {"top": 112.0},
	"B_biblioteca_noche": {"top": 172.0},
	"C_porton_barricadas": {"top": 82.0, "solids": [Rect2(0, 82, 60, 284)], "walk": Rect2(60, 82, 884, 442)},
	"D_jardines_atardecer": {"top": 114.0},
	"E_mural_neon": {"top": 108.0},
}


## Quita las colisiones del mapa anterior (se usa al cambiar de mapa, ver MapRotator).
static func clear(main: Node) -> void:
	var old: Node = main.get_node_or_null("ParedesDelMapa")
	if old != null:
		main.remove_child(old)
		old.queue_free()


## Busca el fondo del mapa dentro de la escena principal y crea las colisiones.
static func setup(main: Node, wave_manager: Node) -> void:
	var background := main.get_node_or_null("TextureRect") as TextureRect
	if background == null or background.texture == null:
		return
	var key: String = background.texture.resource_path.get_file().get_basename().trim_suffix("_opaco")
	if not PRESETS.has(key):
		return
	var preset: Dictionary = PRESETS[key]
	var area: Rect2 = background.get_global_rect()
	var scale_px: Vector2 = area.size / MAP_SIZE_PX
	var top: float = preset["top"]

	var rects: Array[Rect2] = [
		Rect2(0, 0, MAP_SIZE_PX.x, top),                                           # pared / edificio de arriba
		Rect2(0, MAP_SIZE_PX.y - BORDER_PX, MAP_SIZE_PX.x, BORDER_PX),             # borde de abajo
		Rect2(0, 0, BORDER_PX, MAP_SIZE_PX.y),                                     # borde izquierdo
		Rect2(MAP_SIZE_PX.x - BORDER_PX, 0, BORDER_PX, MAP_SIZE_PX.y),             # borde derecho
	]
	for extra: Rect2 in preset.get("solids", []):
		rects.append(extra)

	var body := StaticBody2D.new()
	body.name = "ParedesDelMapa"
	for r in rects:
		var shape := CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		var world: Rect2 = _to_world(r, area, scale_px)
		rect_shape.size = world.size
		shape.shape = rect_shape
		shape.position = world.get_center()
		body.add_child(shape)
	# diferido: la escena principal todavía está montando sus hijos cuando GameFlow llama a esto
	main.add_child.call_deferred(body)

	# Los enemigos solo aparecen sobre el suelo.
	if wave_manager != null and "arena_rect" in wave_manager:
		var walk: Rect2 = preset.get("walk", Rect2(BORDER_PX, top, MAP_SIZE_PX.x - 2.0 * BORDER_PX, MAP_SIZE_PX.y - top - BORDER_PX))
		wave_manager.arena_rect = _to_world(walk, area, scale_px)


static func _to_world(r: Rect2, area: Rect2, scale_px: Vector2) -> Rect2:
	return Rect2(area.position + r.position * scale_px, r.size * scale_px)
