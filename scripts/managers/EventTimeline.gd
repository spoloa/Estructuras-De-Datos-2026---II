class_name EventTimeline
extends Node
## Gestiona los eventos temporales usando un IntervalTree.

signal event_started(event_id: String, data: Dictionary)
signal event_ended(event_id: String, data: Dictionary)
signal loot_multiplier_changed(mult: float)

@export var tick_interval: float = 1.0
@export var max_simultaneous: int = 2
@export var allow_overlap: bool = true

var tree: IntervalTree = IntervalTree.new()
var _active: Dictionary = {}
var _event_nodes: Dictionary = {} # Separado para evitar errores de objetos
var _elapsed: float = 0.0
var _next_tick: float = 0.0
## Multiplicador de botín de cada evento activo (Hora del botín, Lluvia de bombas). Se usa el MAYOR de los
## activos, y al terminar uno se recalcula: antes, al acabar uno, el otro quedaba sin efecto.
var _loot_mults: Dictionary = {}
var _running: bool = false

## Textura del cono de la linterna: se crea UNA sola vez al cargar el juego (antes se dibujaba
## píxel a píxel justo al empezar el evento y eso congelaba la pantalla un momento).
const CONE_SIZE: int = 128
const CONE_SCALE: float = 8.0   # 128 px x 8 = lo mismo que 256 px x 4 de antes
var _cone_texture: ImageTexture = null


func _ready() -> void:
	set_process(false)
	_cone_texture = _create_cone_texture()

func start_wave(events: Array) -> void:
	stop()
	_elapsed = 0.0
	_next_tick = tick_interval
	_running = true

	for ev in events:
		var start: float
		var end: float
		var id: String
		var data: Dictionary

		if ev is GameEvent:
			start = ev.start_sec
			end = ev.end_sec
			id = ev.id
			data = ev.to_data()
			data["start_sec"] = start
			data["end_sec"] = end
		else:
			start = float(ev.get("start_sec", 0.0))
			end = float(ev.get("end_sec", 5.0))
			id = String(ev.get("id", "ev_" + str(randi())))
			data = {
				"type": String(ev.get("effect_type", "")),
				"nombre": String(ev.get("nombre", id)),
				"params": ev.get("params", {}),
				# La duración la necesita el HUD para su barra de tiempo (antes no se guardaba y la barra
				# del evento aparecía con 0 segundos y se borraba al instante).
				"start_sec": start,
				"end_sec": end
			}

		var overlaps: Array[Dictionary] = tree.query_overlap(start, end)
		if overlaps.size() >= max_simultaneous:
			continue
		tree.insert(start, end, id, data)

	set_process(true)
	print("EventTimeline: %d eventos cargados para esta oleada" % tree.size)

func stop() -> void:
	if not _running:
		tree.clear()
		_active.clear()
		for node in _event_nodes.values():
			if is_instance_valid(node): node.queue_free()
		_event_nodes.clear()
		return
		
	for id in _active.keys():
		event_ended.emit(id, _active[id])
		_cleanup_node(id)
		
	_active.clear()
	_loot_mults.clear()
	loot_multiplier_changed.emit(1.0)
	tree.clear()
	_running = false
	set_process(false)

func _process(delta: float) -> void:
	if not _running: return
	_elapsed += delta
	while _elapsed >= _next_tick:
		_update_active(_next_tick)
		_next_tick += tick_interval

func _update_active(t: float) -> void:
	var now: Array[Dictionary] = tree.query_point(t)
	var now_ids: Dictionary = {}
	for e in now:
		now_ids[e["id"]] = e["data"]

	# 1. Eventos que TERMINAN
	for id in _active.keys():
		if not now_ids.has(id):
			event_ended.emit(id, _active[id])
			_cleanup_node(id)
			_active.erase(id)
			_drop_loot_mult(id)

	# 2. Eventos que EMPIEZAN
	for id in now_ids.keys():
		if not _active.has(id):
			_active[id] = now_ids[id]
			_apply_effect(id, now_ids[id])
			event_started.emit(id, now_ids[id])

## Emite el multiplicador de botín actual: el mayor de los eventos activos (1.0 si no hay ninguno).
func _emit_loot_multiplier() -> void:
	var best: float = 1.0
	for m in _loot_mults.values():
		best = maxf(best, float(m))
	loot_multiplier_changed.emit(best)


func _drop_loot_mult(id: String) -> void:
	if _loot_mults.erase(id):
		_emit_loot_multiplier()


func _cleanup_node(id: String) -> void:
	if _event_nodes.has(id):
		var node = _event_nodes[id]
		if is_instance_valid(node): node.queue_free()
		_event_nodes.erase(id)
		
	for key in _event_nodes.keys():
		if key.begins_with(id):
			var node = _event_nodes[key]
			if is_instance_valid(node): node.queue_free()
			_event_nodes.erase(key)

# ... (todo tu código anterior de EventTimeline se mantiene igual hasta el _apply_effect)

func _apply_effect(id: String, data: Dictionary) -> void:
	var effect: String = data.get("type", "")
	var params: Dictionary = data.get("params", {})
	
	match effect:
		"frenzy":
			# En lugar de hacerlos rápidos, duplicamos la XP
			UpgradeManager.xp_multiplier = 2.0
			print("[Evento] ¡XP Doble Activada!")
		"loot_hour", "bomb_rain":
			var mult: float = params.get("chance_mult", params.get("bomb_mult", 2.0))
			_loot_mults[id] = mult
			_emit_loot_multiplier()
			print("[Evento] Botín aumentado (x%.2f)" % mult)
			if effect == "bomb_rain":
				# Caen bombas del cielo (se ven y se recogen). Ver BombRainEvent.
				BombRainEvent.start(self, id, params, func(key: String, node: Node) -> void: _event_nodes[key] = node)
		"danger_zone":
			_spawn_danger_zone(id, params, false)
		"tear_gas":
			# Botes de gas que caen en parábola en varios puntos del mapa (ver TearGasEvent).
			TearGasEvent.start(self, id, params, func(key: String, node: Node) -> void: _event_nodes[key] = node)
			print("[Evento] ¡Gases!")
			
		"curfew":
			# 1. Oscurecer el mundo con un tinte traslúcido (más oscuro que antes)
			var dark = CanvasModulate.new()
			dark.color = Color(0.06, 0.06, 0.10) # <-- Tinte azul aún más oscuro traslúcido
			get_tree().current_scene.add_child(dark)
			_event_nodes[id + "_dark"] = dark
			
			# 2. Crear la linterna y pegarla al jugador
			var player = get_tree().get_first_node_in_group("player")
			if player != null:
				var flashlight = Flashlight.new()
				flashlight.texture = _cone_texture if _cone_texture != null else _create_cone_texture()
				flashlight.texture_scale = CONE_SCALE 
				flashlight.energy = 2.0 
				player.add_child(flashlight)
				_event_nodes[id + "_light"] = flashlight
			print("[Evento] Toque de queda (Linterna)")

# ... (abajo del todo, fuera de _apply_effect, pega estas dos funciones)

## Genera una textura de luz en forma de cono de manera procedural.
func _create_cone_texture() -> ImageTexture:
	var size: int = CONE_SIZE
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0)) # Transparente por defecto
	var center = Vector2(size / 2.0, size / 2.0)
	var radius = size / 2.0
	
	for x in size:
		for y in size:
			var pos = Vector2(x, y)
			var dist = center.distance_to(pos)
			if dist <= radius:
				# Calcula el ángulo (0 grados = derecha, 90 = abajo, etc.)
				var angle = rad_to_deg(center.angle_to_point(pos))
				# Si el ángulo está entre -45 y 45 grados (apunta a la derecha)
				if angle > -45.0 and angle < 45.0:
					# Hace que se desvanezca hacia los bordes
					var alpha = 1.0 - (dist / radius)
					alpha = alpha * alpha 
					img.set_pixel(x, y, Color(1, 1, 1, alpha))
	return ImageTexture.create_from_image(img)

## Clase interna para que la luz apunte siempre hacia el mouse.
class Flashlight extends PointLight2D:
	func _process(_delta: float) -> void:
		# Calcula el ángulo desde el jugador hasta el mouse
		var mouse_pos = get_global_mouse_position()
		var player_pos = get_parent().global_position
		rotation = (mouse_pos - player_pos).angle()
func _spawn_danger_zone(id: String, params: Dictionary, random_pos: bool) -> void:
	var scene: PackedScene = load("res://scenes/DangerZone.tscn")
	if scene == null: return
	var zone: Node2D = scene.instantiate()
	zone.setup(params.get("radius", 100.0), params.get("dps", 1.0))
	if random_pos:
		zone.position = Vector2(randf_range(-600, 600), randf_range(-300, 300))
	get_tree().current_scene.add_child(zone)
	_event_nodes[id] = zone
