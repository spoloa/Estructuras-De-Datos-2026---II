class_name Graph
extends RefCounted
## Grafo no dirigido con listas de adyacencia.
##
## Uso en el juego: el mapa de la UNAL. Cada habitación es un nodo (con un payload, por ejemplo
## un RoomData) y cada puerta es una arista (GraphEdge).
##
## Está separado de la lógica visual: no sabe nada de escenas ni de Godot (solo de enteros y objetos).
##
## Implementación: cada nodo guarda un DynamicArray con sus aristas. Cada arista es un único
## objeto GraphEdge compartido por sus dos extremos. Los recorridos usan las estructuras del
## proyecto: Queue (BFS) y Stack (DFS).
##
## Complejidad (V = nodos, E = aristas, d = grado):
##   add_node -> O(1);  add_edge / has_edge / get_edge / remove_edge -> O(d)
##   neighbors, edges_of -> O(d)
##   bfs_distances, shortest_path, branch_map, dfs_order, is_fully_connected -> O(V + E)
##
## Ejemplo:
##   var g := Graph.new()
##   g.add_node(0); g.add_node(1); g.add_node(2)
##   g.add_edge(0, 1); g.add_edge(1, 2)
##   g.bfs_distances(0)        # {0: 0, 1: 1, 2: 2}
##   g.shortest_path(0, 2)     # [0, 1, 2]

## Datos libres del grafo (semilla usada, id de inicio, id del jefe, etc.).
var metadata: Dictionary = {}

var _payload: Dictionary = {}   # id -> dato del nodo
var _adj: Dictionary = {}       # id -> DynamicArray de GraphEdge
var _edge_count: int = 0


## Agrega un nodo. Devuelve false si el id ya existe.
func add_node(id: int, payload: Variant = null) -> bool:
	if _adj.has(id):
		push_error("Graph.add_node(): ya existe el nodo %d" % id)
		return false
	_adj[id] = DynamicArray.new()
	_payload[id] = payload
	return true


func has_node(id: int) -> bool:
	return _adj.has(id)


## Dato asociado al nodo (null si no existe).
func get_payload(id: int) -> Variant:
	return _payload.get(id)


func node_count() -> int:
	return _adj.size()


func edge_count() -> int:
	return _edge_count


## Ids de todos los nodos, ordenados de menor a mayor.
func node_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in _adj.keys():
		ids.append(k)
	ids.sort()
	return ids


## Conecta a con b. Devuelve la arista, o null si es inválida (nodo inexistente, bucle o repetida).
func add_edge(a: int, b: int, direction_from_a: Vector2i = Vector2i.ZERO) -> GraphEdge:
	if a == b or not _adj.has(a) or not _adj.has(b):
		push_error("Graph.add_edge(): arista inválida (%d, %d)" % [a, b])
		return null
	if has_edge(a, b):
		return null
	var edge := GraphEdge.new(a, b)
	edge.direction_from_a = direction_from_a
	(_adj[a] as DynamicArray).add(edge)
	(_adj[b] as DynamicArray).add(edge)
	_edge_count += 1
	return edge


## La arista entre a y b (null si no están conectados).
func get_edge(a: int, b: int) -> GraphEdge:
	if not _adj.has(a):
		return null
	var list: DynamicArray = _adj[a]
	for i in list.size():
		var edge: GraphEdge = list.get_at(i)
		if edge.other(a) == b:
			return edge
	return null


func has_edge(a: int, b: int) -> bool:
	return get_edge(a, b) != null


## Quita la arista entre a y b. Devuelve false si no existía.
func remove_edge(a: int, b: int) -> bool:
	var edge := get_edge(a, b)
	if edge == null:
		return false
	for id in [a, b]:
		var list: DynamicArray = _adj[id]
		list.remove_at(list.index_of(edge))
	_edge_count -= 1
	return true


## Aristas que salen de id (copia: se puede recorrer mientras se modifica el grafo).
func edges_of(id: int) -> Array[GraphEdge]:
	var out: Array[GraphEdge] = []
	if not _adj.has(id):
		return out
	var list: DynamicArray = _adj[id]
	for i in list.size():
		out.append(list.get_at(i))
	return out


## Ids de los nodos vecinos.
func neighbors(id: int) -> Array[int]:
	var out: Array[int] = []
	for edge in edges_of(id):
		out.append(edge.other(id))
	return out


## Cantidad de aristas del nodo.
func degree(id: int) -> int:
	if not _adj.has(id):
		return 0
	return (_adj[id] as DynamicArray).size()


## Todas las aristas del grafo, cada una una sola vez.
func all_edges() -> Array[GraphEdge]:
	var out: Array[GraphEdge] = []
	for id in node_ids():
		for edge in edges_of(id):
			if edge.a == id:
				out.append(edge)
	return out


## Recorrido en anchura (BFS) desde start. Devuelve {id: distancia en aristas} de todo lo alcanzable.
## 'excluded' = {id: true} de nodos que no se pueden atravesar (sirve para probar si un nodo es puente).
func bfs_distances(start: int, excluded: Dictionary = {}) -> Dictionary:
	var dist: Dictionary = {}
	if not _adj.has(start) or excluded.has(start):
		return dist
	var queue := Queue.new()
	dist[start] = 0
	queue.enqueue(start)
	while not queue.is_empty():
		var current: int = queue.dequeue()
		for edge in edges_of(current):
			var next: int = edge.other(current)
			if dist.has(next) or excluded.has(next):
				continue
			dist[next] = int(dist[current]) + 1
			queue.enqueue(next)
	return dist


## Camino más corto (en aristas) de from a to, ambos incluidos. Vacío si no hay camino.
func shortest_path(from: int, to: int) -> Array[int]:
	var path: Array[int] = []
	if not _adj.has(from) or not _adj.has(to):
		return path
	var parent: Dictionary = {from: -1}
	var queue := Queue.new()
	queue.enqueue(from)
	while not queue.is_empty():
		var current: int = queue.dequeue()
		if current == to:
			break
		for next in neighbors(current):
			if not parent.has(next):
				parent[next] = current
				queue.enqueue(next)
	if not parent.has(to):
		return path
	var step: int = to
	while step != -1:
		path.push_front(step)
		step = parent[step]
	return path


## "Ramas" del grafo vistas desde start: {id: vecino de start por el que se llega por el camino más corto}.
## Dos salas con la misma rama están en la misma dirección de exploración desde el inicio.
func branch_map(start: int) -> Dictionary:
	var branch: Dictionary = {}
	if not _adj.has(start):
		return branch
	var queue := Queue.new()
	branch[start] = start
	queue.enqueue(start)
	while not queue.is_empty():
		var current: int = queue.dequeue()
		for next in neighbors(current):
			if branch.has(next):
				continue
			branch[next] = next if current == start else branch[current]
			queue.enqueue(next)
	return branch


## Recorrido en profundidad (DFS, con una Pila) desde start. Devuelve los ids en orden de visita.
func dfs_order(start: int) -> Array[int]:
	var order: Array[int] = []
	if not _adj.has(start):
		return order
	var visited: Dictionary = {}
	var stack := Stack.new()
	stack.push(start)
	while not stack.is_empty():
		var current: int = stack.pop()
		if visited.has(current):
			continue
		visited[current] = true
		order.append(current)
		var next_ids := neighbors(current)
		next_ids.sort()
		next_ids.reverse()   # así sale primero el vecino de menor id
		for next in next_ids:
			if not visited.has(next):
				stack.push(next)
	return order


## true si desde cualquier nodo se puede llegar a todos los demás.
func is_fully_connected() -> bool:
	if _adj.is_empty():
		return true
	return bfs_distances(node_ids()[0]).size() == _adj.size()


## Texto de depuración: cada nodo con sus vecinos.
func to_text() -> String:
	var lines: Array[String] = []
	for id in node_ids():
		lines.append("%d -> %s" % [id, str(neighbors(id))])
	return "\n".join(lines)
