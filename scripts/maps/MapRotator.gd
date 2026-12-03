class_name MapRotator
extends Node
## Cambia el mapa de fondo cada cierto número de oleadas, con una transición (fundido a negro).
##
## Qué hace en cada cambio (ocurre entre dos oleadas, sin enemigos vivos):
##   1. la pantalla se oscurece,
##   2. se cambia la imagen del fondo, se reconstruyen las paredes (MapBlockers) y se limpia el gas,
##   3. el jugador queda en el centro del suelo del mapa nuevo,
##   4. la pantalla se aclara.
## Los mapas son los de la carpeta Tilesets/mapas. Si el mapa actual es la versión "_opaco",
## todos los cambios usan también la versión opaca.

## Orden en que rotan los mapas (nombre del archivo sin ".png").
const MAPS: Array[String] = [
	"A_plaza_che", "B_biblioteca_noche", "C_porton_barricadas", "D_jardines_atardecer", "E_mural_neon",
]
const MAPS_DIR := "res://Tilesets/mapas/"
const FADE_SECONDS: float = 0.5

## Cada cuántas oleadas completadas se cambia de mapa (2 = tras la oleada 2, 4, 6...).
@export var waves_per_map: int = 2

var _main: Node
var _wave_manager: WaveManager
var _player: Player
var _background: TextureRect
var _opaque: bool = false
var _index: int = -1
var _busy: bool = false
var _black: ColorRect


func setup(main: Node, wave_manager: WaveManager, player: Player) -> void:
	_main = main
	_wave_manager = wave_manager
	_player = player
	_background = main.get_node_or_null("TextureRect") as TextureRect
	if _background == null or _background.texture == null or wave_manager == null:
		return
	var key: String = _background.texture.resource_path.get_file().get_basename()
	_opaque = key.ends_with("_opaco")
	_index = MAPS.find(key.trim_suffix("_opaco"))   # -1 si es el mapa original: el primer cambio va al mapa A
	wave_manager.wave_completed.connect(_on_wave_completed)
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_black)


func _on_wave_completed(number: int) -> void:
	if _busy or waves_per_map <= 0 or number % waves_per_map != 0:
		return
	if _wave_manager.waves.is_empty():
		return   # era la última oleada: sigue el jefe, no un mapa nuevo
	_change_map()


func _change_map() -> void:
	_busy = true
	_index = (_index + 1) % MAPS.size()
	await _fade(1.0)
	if not is_inside_tree():
		return
	var path: String = MAPS_DIR + MAPS[_index] + ("_opaco" if _opaque else "") + ".png"
	var texture: Texture2D = load(path) as Texture2D
	if texture != null:
		_background.texture = texture
		MapBlockers.clear(_main)
		MapBlockers.setup(_main, _wave_manager)
	for cloud in get_tree().get_nodes_in_group("gas_cloud"):
		cloud.queue_free()
	# Las paredes nuevas se crean "diferidas": se espera un momento antes de buscar un sitio libre.
	await get_tree().create_timer(0.15, false).timeout
	if is_instance_valid(_player):
		# El personaje conserva la posición con la que venía (no vuelve al centro del mapa);
		# solo se corrige si cae fuera del suelo del mapa nuevo o dentro de una pared/obstáculo.
		_player.global_position = _free_spot_near(_player.global_position)
		_player.velocity = Vector2.ZERO
		var camera := _player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			camera.reset_smoothing()
	await _fade(0.0)
	_busy = false


## Punto libre más cercano a "wanted": dentro del suelo del mapa y sin chocar con paredes.
func _free_spot_near(wanted: Vector2) -> Vector2:
	var walk: Rect2 = _wave_manager.arena_rect.grow(-40.0)
	var start := Vector2(clampf(wanted.x, walk.position.x, walk.end.x), clampf(wanted.y, walk.position.y, walk.end.y))
	var shape := CircleShape2D.new()
	shape.radius = 28.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var space := _player.get_world_2d().direct_space_state
	for ring in 12:
		for i in (1 if ring == 0 else 12):
			var p: Vector2 = start + Vector2.RIGHT.rotated(TAU * i / 12.0) * (ring * 40.0)
			if not walk.has_point(p):
				continue
			query.transform = Transform2D(0.0, p)
			if space.intersect_shape(query, 1).is_empty():
				return p
	return walk.get_center()


func _fade(target_alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", target_alpha, FADE_SECONDS)
	await tween.finished
