class_name TearGasEvent
extends RefCounted
## Evento "Gases lacrimógenos": varios botes caen en lugares distintos del mapa, disparados desde
## fuera de la pantalla en parábola. Cada bote deja una nube de gas (GasCloud) que hace daño.
## No usa imágenes grandes: la nube es una textura pequeña horneada una sola vez, así no hay lag.

const CANISTERS: int = 7
const MIN_SEPARATION: float = 260.0   # entre un punto de caída y otro
const MIN_FROM_PLAYER: float = 220.0  # no cae justo encima del jugador
const FLIGHT_SPEED: float = 560.0
const ARC_HEIGHT: float = 420.0
## Cada nube dura 15 s desde que empieza a salir el gas (al caer el bote) hasta que se disuelve.
const CLOUD_LIFETIME: float = 15.0
const STAGGER: float = 0.3           # segundos entre un disparo y el siguiente


## Lanza el evento. 'register' es func(key: String, node: Node) para que EventTimeline limpie todo al terminar.
static func start(host: Node, id: String, params: Dictionary, register: Callable) -> void:
	var scene: Node = host.get_tree().current_scene
	var radius: float = float(params.get("radius", 110.0)) * 1.25
	var duration: float = float(params.get("duration", 6.0))
	GasCloud.prepare(radius)   # se hornea ya, antes del primer bote (evita tirones)
	var player := host.get_tree().get_first_node_in_group("player") as Node2D
	var area: Rect2 = _arena_rect(scene)
	var points: Array[Vector2] = _pick_points(area, player)
	for i in points.size():
		_shoot_later(host, id, i, points[i], radius, duration, register)


static func _shoot_later(host: Node, id: String, i: int, target: Vector2, radius: float,
		duration: float, register: Callable) -> void:
	if i > 0:
		await host.get_tree().create_timer(STAGGER * i, false).timeout
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var from: Vector2 = target + Vector2(randf_range(-520.0, 520.0), -randf_range(760.0, 900.0))
	var canister := TearGasCanister.new()
	canister.arc_height = ARC_HEIGHT
	host.get_tree().current_scene.add_child(canister)
	var flight: float = maxf(0.45, from.distance_to(target) / FLIGHT_SPEED)
	var stay: float = CLOUD_LIFETIME - GasCloud.EXPAND_TIME - GasCloud.EVAPORATE_TIME
	canister.launch(from, target, FLIGHT_SPEED, radius, stay)
	# Ni el bote ni la nube se registran para limpieza: antes, al acabar el evento (5-8 s) la nube
	# se borraba de golpe y "se cortaba". Ahora cada nube termina sola con su animación de salida.
	AudioManager.play("gas_shot", -2.0, 0.08, 1.0)   # "tump" de la pipeta


static func _arena_rect(scene: Node) -> Rect2:
	for n in scene.find_children("*", "WaveManager", true, false):
		return (n as WaveManager).arena_rect
	return Rect2(-600, -300, 1200, 600)


## Puntos de caída repartidos por el mapa (separados entre sí y lejos del jugador).
static func _pick_points(area: Rect2, player: Node2D) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var inner: Rect2 = area.grow(-160.0)
	for n in CANISTERS:
		var best: Vector2 = inner.get_center()
		for attempt in 40:
			var p := Vector2(randf_range(inner.position.x, inner.end.x), randf_range(inner.position.y, inner.end.y))
			var ok: bool = true
			for q in out:
				if p.distance_to(q) < MIN_SEPARATION:
					ok = false
			if player != null and p.distance_to(player.global_position) < MIN_FROM_PLAYER:
				ok = false
			best = p
			if ok:
				break
		out.append(best)
	return out
