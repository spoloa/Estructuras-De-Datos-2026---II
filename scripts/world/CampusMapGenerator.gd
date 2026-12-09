class_name CampusMapGenerator
extends RefCounted
## Genera el grafo del campus de la UNAL (~30 salas).
##
## Pasos (todo con la misma semilla => mismo mapa):
##   1. Parte del catálogo de CampusData (32 salas con celda en la cuadrícula) y quita al azar las
##      que sobran para llegar a 'target_nodes' (28 a 32), sin romper la conectividad.
##   2. Candidatos a puerta: salas con celdas vecinas (así las puertas siempre coinciden:
##      si A sale por el norte, B entra por el sur; es la MISMA arista).
##   3. La Portería de la Calle 26 (jefe) queda con UNA sola puerta: la puerta bloqueada de la tanqueta.
##   4. Árbol de expansión aleatorio (Kruskal con union-find) => todo el mapa conectado,
##      más algunos ciclos extra (LOOP_CHANCE) para que haya varios caminos.
##   5. Métricas con BFS desde la Plaza Central: distancia, dificultad (1..10).
##   6. Coloca los 5 pedazos de llave lo más lejos posible entre sí y del inicio, en ramas distintas.
##   7. validate() comprueba todo y, si algo falla, se vuelve a generar.

const MIN_NODES: int = 28
const MAX_NODES: int = 32
const KEY_COUNT: int = 5
## Probabilidad de que una puerta candidata que no era necesaria se agregue igual (ciclos).
const LOOP_CHANCE: float = 0.45
const MAX_ATTEMPTS: int = 80
## Mínimo de distancia (en puertas) entre dos pedazos de llave, si el mapa lo permite.
const MIN_KEY_SEPARATION: int = 2
## Exponente de la curva de dificultad por distancia (>1 = las salas lejanas suben más rápido).
const DIFFICULTY_CURVE: float = 1.6


## Genera un grafo válido. seed_value = 0 => semilla aleatoria. El grafo trae RoomData en cada nodo.
static func generate(seed_value: int = 0, target_nodes: int = 30) -> Graph:
	var rng := RandomNumberGenerator.new()
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	var used_seed: int = rng.seed
	var count: int = clampi(target_nodes, MIN_NODES, mini(MAX_NODES, CampusData.room_count()))
	var last: Graph = null
	for attempt in MAX_ATTEMPTS:
		var graph := _build(rng, count)
		if graph == null:
			continue
		last = graph
		if validate(graph).is_empty():
			graph.metadata["seed"] = used_seed
			graph.metadata["attempts"] = attempt + 1
			return graph
	push_warning("CampusMapGenerator: no se logró un mapa válido en %d intentos; se usa el último." % MAX_ATTEMPTS)
	if last != null:
		last.metadata["seed"] = used_seed
	return last


# ------------------------------------------------------------------ construcción

static func _build(rng: RandomNumberGenerator, count: int) -> Graph:
	var all_ids: Array[int] = []
	for i in CampusData.room_count():
		all_ids.append(i)

	# 1) quitar salas sobrantes sin desconectar el mapa ni dejar al jefe sin vecino
	var removable: Array[int] = []
	for id in all_ids:
		if id != CampusData.START_ID and id != CampusData.BOSS_ID:
			removable.append(id)
	_shuffle(removable, rng)
	var kept: Array[int] = all_ids.duplicate()
	var to_remove: int = all_ids.size() - count
	var removed: int = 0
	for id in removable:
		if removed >= to_remove:
			break
		var trial: Array[int] = kept.duplicate()
		trial.erase(id)
		if _is_playable(trial):
			kept = trial
			removed += 1
	if removed < to_remove:
		return null

	# 2) puertas candidatas (celdas vecinas)
	var candidates := _grid_graph(kept)
	var boss_neighbors := candidates.neighbors(CampusData.BOSS_ID)
	if boss_neighbors.is_empty():
		return null

	# 3) grafo final: primero la única puerta del jefe
	var graph := Graph.new()
	for id in kept:
		graph.add_node(id, _make_room(id))
	var link: int = boss_neighbors[rng.randi_range(0, boss_neighbors.size() - 1)]
	var boss_edge := _copy_edge(candidates, graph, CampusData.BOSS_ID, link)
	boss_edge.locked = true
	boss_edge.required_keys = KEY_COUNT

	# 4) árbol de expansión aleatorio (Kruskal) + ciclos extra
	var parent: Dictionary = {}
	for id in kept:
		parent[id] = id
	_union(parent, CampusData.BOSS_ID, link)
	var pool: Array[GraphEdge] = []
	for edge in candidates.all_edges():
		if edge.a != CampusData.BOSS_ID and edge.b != CampusData.BOSS_ID:
			pool.append(edge)
	_shuffle(pool, rng)
	for edge in pool:
		if _find(parent, edge.a) != _find(parent, edge.b):
			_union(parent, edge.a, edge.b)
			_copy_edge(candidates, graph, edge.a, edge.b)
	for edge in pool:
		if not graph.has_edge(edge.a, edge.b) and rng.randf() < LOOP_CHANCE:
			_copy_edge(candidates, graph, edge.a, edge.b)

	# 5) y 6) métricas y llaves
	_assign_metrics(graph)
	_place_keys(graph, rng)
	graph.metadata["start_id"] = CampusData.START_ID
	graph.metadata["boss_id"] = CampusData.BOSS_ID
	return graph


## Grafo con TODAS las puertas posibles entre celdas vecinas de los ids dados.
static func _grid_graph(ids: Array[int]) -> Graph:
	var graph := Graph.new()
	var by_cell: Dictionary = {}
	for id in ids:
		graph.add_node(id)
		by_cell[CampusData.cell_of(id)] = id
	for id in ids:
		var cell: Vector2i = CampusData.cell_of(id)
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next_cell: Vector2i = cell + step
			if by_cell.has(next_cell):
				graph.add_edge(id, by_cell[next_cell], step)
	return graph


## El conjunto de salas es jugable si todas se alcanzan desde el inicio SIN pasar por el jefe
## y el jefe tiene al menos una sala vecina.
static func _is_playable(ids: Array[int]) -> bool:
	var graph := _grid_graph(ids)
	if graph.degree(CampusData.BOSS_ID) == 0:
		return false
	var reach := graph.bfs_distances(CampusData.START_ID, {CampusData.BOSS_ID: true})
	return reach.size() == ids.size() - 1


static func _copy_edge(from_graph: Graph, to_graph: Graph, a: int, b: int) -> GraphEdge:
	var source := from_graph.get_edge(a, b)
	return to_graph.add_edge(a, b, source.direction_from(a))


static func _make_room(id: int) -> RoomData:
	var data: Dictionary = CampusData.ROOMS[id]
	var room := RoomData.new()
	room.id = id
	room.nombre_unal = String(data["nombre"])
	room.zona = String(data["zona"])
	room.descripcion = String(data["desc"])
	room.grid_pos = data["cell"]
	room.layout_key = String(data["key"])
	room.tipo_sala = RoomData.Tipo.COMBATE
	if id == CampusData.START_ID:
		room.tipo_sala = RoomData.Tipo.INICIO
		room.limpiada = true
	elif id == CampusData.BOSS_ID:
		room.tipo_sala = RoomData.Tipo.JEFE
	return room


## Distancia desde la Plaza Central y dificultad 1..10 según esa distancia.
static func _assign_metrics(graph: Graph) -> void:
	var dist := graph.bfs_distances(CampusData.START_ID)
	var max_dist: int = 1
	for id in dist:
		max_dist = maxi(max_dist, int(dist[id]))
	for id in graph.node_ids():
		var room: RoomData = graph.get_payload(id)
		room.distancia_inicio = int(dist.get(id, 0))
		# Curva empinada: se eleva la fracción de distancia a una potencia > 1 (DIFFICULTY_CURVE)
		# para que las salas lejanas sean notablemente más duras mientras las cercanas siguen
		# asequibles. La fracción es 0 en el inicio (dist 0 => dificultad 1) y 1 en la sala más
		# lejana (dist == max_dist => dificultad 10), y es monótona creciente con la distancia
		# porque pow() con exponente positivo preserva el orden.
		var t: float = pow(float(room.distancia_inicio) / float(max_dist), DIFFICULTY_CURVE)
		room.dificultad = clampi(1 + roundi(9.0 * t), 1, 10)
	graph.metadata["max_distance"] = max_dist


## Reparte los 5 pedazos: el primero muy lejos del inicio; cada siguiente maximiza la distancia a los
## ya elegidos (y al inicio) y prefiere ramas que todavía no tienen pedazo.
static func _place_keys(graph: Graph, rng: RandomNumberGenerator) -> void:
	var dist := graph.bfs_distances(CampusData.START_ID)
	var branch := graph.branch_map(CampusData.START_ID)
	var eligible: Array[int] = []
	for id in graph.node_ids():
		if id != CampusData.START_ID and id != CampusData.BOSS_ID and int(dist.get(id, 0)) >= 2:
			eligible.append(id)

	var chosen: Array[int] = []
	var chosen_dist: Array[Dictionary] = []
	var used_branches: Dictionary = {}
	while chosen.size() < KEY_COUNT and chosen.size() < eligible.size():
		var best: int = -1
		var best_score: float = -1.0e9
		for id in eligible:
			if chosen.has(id):
				continue
			var from_start: float = float(dist.get(id, 0))
			var score: float
			if chosen.is_empty():
				# El primer pedazo va lo más lejos posible del inicio (sala más difícil).
				score = from_start * 4.0
			else:
				var nearest: int = 99
				for d in chosen_dist:
					nearest = mini(nearest, int(d.get(id, 99)))
				# Se sube el peso de 'from_start' (1.0 -> 2.5) para que las llaves caigan en las
				# salas MÁS lejanas (que ahora son también las más difíciles por la curva empinada)
				# y así obligar al jugador a recorrer casi todo el mapa; se mantiene el peso de la
				# separación entre llaves y el premio por rama nueva.
				score = float(nearest) * 2.0 + from_start * 2.5
				if not used_branches.has(branch.get(id, -1)):
					score += 3.0
				if nearest < MIN_KEY_SEPARATION:
					score -= 50.0
			score += rng.randf() * 1.5
			if score > best_score:
				best_score = score
				best = id
		if best == -1:
			break
		chosen.append(best)
		chosen_dist.append(graph.bfs_distances(best))
		used_branches[branch.get(best, -1)] = true

	# Respaldo (mapa muy pequeño): completa con cualquier sala que no sea inicio ni jefe.
	if chosen.size() < KEY_COUNT:
		for id in graph.node_ids():
			if chosen.size() >= KEY_COUNT:
				break
			if id != CampusData.START_ID and id != CampusData.BOSS_ID and not chosen.has(id):
				chosen.append(id)

	for i in chosen.size():
		var room: RoomData = graph.get_payload(chosen[i])
		room.tiene_pedazo_llave = true
		room.tipo_sala = RoomData.Tipo.LLAVE
		# Cada sala de llave muestra un snack distinto (0..4), estable para esta partida.
		room.snack_index = i
	graph.metadata["key_ids"] = chosen


# ------------------------------------------------------------------ validación

## Devuelve la lista de problemas del grafo (vacía = mapa válido).
static func validate(graph: Graph) -> Array[String]:
	var errors: Array[String] = []
	if graph == null:
		errors.append("grafo nulo")
		return errors
	var start: int = CampusData.START_ID
	var boss: int = CampusData.BOSS_ID
	if not graph.has_node(start) or not graph.has_node(boss):
		errors.append("faltan la Plaza Central o la Portería de la Calle 26")
		return errors
	if graph.node_count() < MIN_NODES or graph.node_count() > MAX_NODES:
		errors.append("cantidad de nodos fuera de rango: %d" % graph.node_count())
	if not graph.is_fully_connected():
		errors.append("el grafo no es conexo")
		return errors
	if graph.degree(boss) != 1:
		errors.append("la Portería de la Calle 26 debe tener exactamente una puerta")

	# puertas coherentes: una dirección por puerta y la contraria en el otro extremo
	for id in graph.node_ids():
		var seen: Dictionary = {}
		for edge in graph.edges_of(id):
			var dir: Vector2i = edge.direction_from(id)
			if absi(dir.x) + absi(dir.y) != 1:
				errors.append("puerta sin dirección válida en la sala %d" % id)
			if seen.has(dir):
				errors.append("dos puertas en la misma pared de la sala %d" % id)
			seen[dir] = true
			var other: int = edge.other(id)
			var back := graph.get_edge(other, id)
			if back != edge or edge.direction_from(other) != -dir:
				errors.append("puertas desincronizadas entre %d y %d" % [id, other])

	# llaves
	var key_rooms: Array[int] = []
	for id in graph.node_ids():
		var room: RoomData = graph.get_payload(id)
		if room.tiene_pedazo_llave:
			key_rooms.append(id)
	if key_rooms.size() != KEY_COUNT:
		errors.append("debe haber %d pedazos de llave y hay %d" % [KEY_COUNT, key_rooms.size()])
	if key_rooms.has(start) or key_rooms.has(boss):
		errors.append("hay un pedazo de llave en el inicio o en el jefe")
	var dist := graph.bfs_distances(start)
	var max_dist: int = int(graph.metadata.get("max_distance", 1))
	var total: float = 0.0
	var branches: Dictionary = {}
	var branch := graph.branch_map(start)
	for id in key_rooms:
		total += float(dist.get(id, 0))
		branches[branch.get(id, -1)] = true
		if int(dist.get(id, 0)) < 2:
			errors.append("pedazo de llave demasiado cerca del inicio (sala %d)" % id)
	if key_rooms.size() > 0 and total / float(key_rooms.size()) < 0.45 * float(max_dist):
		errors.append("los pedazos de llave están muy cerca del inicio en promedio")
	if branches.size() < mini(3, graph.degree(start)):
		errors.append("los pedazos de llave están en muy pocas ramas")
	return errors


# ------------------------------------------------------------------ utilidades

## Mezcla con la semilla propia (Array.shuffle usaría el generador global).
static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp


static func _find(parent: Dictionary, x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


static func _union(parent: Dictionary, a: int, b: int) -> void:
	parent[_find(parent, a)] = _find(parent, b)
