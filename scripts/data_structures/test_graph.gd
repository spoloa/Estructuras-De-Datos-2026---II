extends Node
## Pruebas del grafo, del generador del mapa de la UNAL y del escalado de enemigos.
## Uso: crea una escena con un Node, adjúntale este script y ejecútala (F6).
## La salida aparece en el panel "Output" de Godot.

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	_test_graph_basic()
	_test_graph_traversals()
	_test_campus_data()
	_test_generator_many_seeds()
	_test_generator_sizes()
	_test_same_seed_same_map()
	_test_boss_and_keys()
	_test_enemy_scaler()
	print("--- Resultado grafo/mapa: %d OK, %d fallos ---" % [_passed, _failed])


func _check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FALLO: ", name)


# ------------------------------------------------------------------ Graph

func _test_graph_basic() -> void:
	var g := Graph.new()
	for i in 4:
		g.add_node(i, "n%d" % i)
	_check(g.node_count() == 4, "4 nodos")
	_check(g.add_edge(0, 1, Vector2i(1, 0)) != null, "arista 0-1")
	_check(g.add_edge(1, 0) == null, "no se repite la arista (orden inverso)")
	_check(g.add_edge(2, 2) == null, "no hay bucles")
	_check(g.has_edge(1, 0), "las aristas son bidireccionales")
	_check(g.get_edge(0, 1) == g.get_edge(1, 0), "ambos lados comparten el MISMO objeto arista")
	_check(g.get_edge(0, 1).direction_from(0) == Vector2i(1, 0), "dirección desde a")
	_check(g.get_edge(0, 1).direction_from(1) == Vector2i(-1, 0), "dirección desde b es la contraria")
	g.add_edge(1, 2)
	_check(g.degree(1) == 2 and g.degree(0) == 1, "grados")
	_check(g.edge_count() == 2, "2 aristas")
	_check(g.get_payload(3) == "n3", "payload")
	_check(not g.is_fully_connected(), "el nodo 3 está aislado")
	g.add_edge(2, 3)
	_check(g.is_fully_connected(), "ahora es conexo")
	_check(g.remove_edge(2, 3), "quitar arista")
	_check(not g.has_edge(3, 2) and g.degree(3) == 0 and g.edge_count() == 2, "se quitó de los dos lados")
	_check(not g.remove_edge(2, 3), "no se puede quitar dos veces")


func _test_graph_traversals() -> void:
	# 0-1-2-3 y un atajo 0-3, más el nodo 4 colgando de 2
	var g := Graph.new()
	for i in 5:
		g.add_node(i)
	g.add_edge(0, 1)
	g.add_edge(1, 2)
	g.add_edge(2, 3)
	g.add_edge(0, 3)
	g.add_edge(2, 4)
	var dist := g.bfs_distances(0)
	_check(dist[0] == 0 and dist[1] == 1 and dist[3] == 1 and dist[2] == 2 and dist[4] == 3, "BFS distancias")
	var path := g.shortest_path(0, 4)
	_check(path.size() == 4 and path[0] == 0 and path[3] == 4, "camino más corto 0 -> 4 (%s)" % str(path))
	_check(g.shortest_path(0, 0).size() == 1, "camino a sí mismo")
	var blocked := g.bfs_distances(0, {2: true})
	_check(not blocked.has(4), "sin pasar por el nodo 2 no se llega al 4")
	var order := g.dfs_order(0)
	_check(order.size() == 5 and order[0] == 0, "DFS visita todo")
	var branch := g.branch_map(0)
	_check(branch[1] == 1 and branch[3] == 3 and branch[2] != 0, "ramas desde el inicio")


# ------------------------------------------------------------------ datos y generador

func _test_campus_data() -> void:
	_check(CampusData.room_count() == 32, "el catálogo tiene 32 salas")
	_check(CampusData.name_of(CampusData.START_ID) == "Plaza Central (Plaza Che)", "id 0 = Plaza Central (Plaza Che)")
	_check(CampusData.name_of(CampusData.BOSS_ID) == "Portería de la Calle 26", "id 1 = Portería de la Calle 26")
	var cells: Dictionary = {}
	for i in CampusData.room_count():
		var cell: Vector2i = CampusData.cell_of(i)
		_check(not cells.has(cell), "celda repetida %s" % str(cell))
		cells[cell] = true
		var key: String = CampusData.key_of(i)
		_check(not CampusLayouts.get_layout(key).is_empty(), "la sala %s tiene mapa dibujado" % key)


func _test_generator_many_seeds() -> void:
	var bad: int = 0
	for s in range(1, 201):
		var g := CampusMapGenerator.generate(s, 30)
		var errors := CampusMapGenerator.validate(g)
		if not errors.is_empty():
			bad += 1
			print("  semilla %d: %s" % [s, str(errors)])
	_check(bad == 0, "200 semillas generan mapas válidos (inválidos: %d)" % bad)


func _test_generator_sizes() -> void:
	for n in range(28, 33):
		var g := CampusMapGenerator.generate(1234 + n, n)
		_check(g.node_count() == n, "se generan exactamente %d nodos (hay %d)" % [n, g.node_count()])
		_check(g.is_fully_connected(), "%d nodos: conexo" % n)
	_check(CampusMapGenerator.generate(7, 10).node_count() == 28, "pedir 10 nodos se limita a 28")
	_check(CampusMapGenerator.generate(7, 99).node_count() == 32, "pedir 99 nodos se limita a 32")


func _test_same_seed_same_map() -> void:
	var a := CampusMapGenerator.generate(42, 30)
	var b := CampusMapGenerator.generate(42, 30)
	_check(a.to_text() == b.to_text(), "misma semilla = mismo mapa")
	_check(a.metadata["key_ids"] == b.metadata["key_ids"], "misma semilla = mismas llaves")


func _test_boss_and_keys() -> void:
	for s in range(1, 51):
		var g := CampusMapGenerator.generate(s * 31, 30)
		var dist := g.bfs_distances(CampusData.START_ID)
		_check(g.has_node(CampusData.START_ID), "inicio en la Plaza Central (semilla %d)" % s)
		_check(g.degree(CampusData.BOSS_ID) == 1, "la Portería de la 26 tiene una sola puerta (semilla %d)" % s)
		var door: GraphEdge = g.edges_of(CampusData.BOSS_ID)[0]
		_check(door.locked and door.required_keys == 5, "la puerta del jefe pide 5 llaves (semilla %d)" % s)
		var keys: Array = g.metadata["key_ids"]
		_check(keys.size() == 5, "5 pedazos de llave (semilla %d)" % s)
		var min_dist: int = 99
		for k in keys:
			min_dist = mini(min_dist, int(dist[k]))
			_check(k != CampusData.START_ID and k != CampusData.BOSS_ID, "llave fuera del inicio y del jefe")
		_check(min_dist >= 2, "ninguna llave a menos de 2 puertas del inicio (semilla %d)" % s)
		# el jefe se alcanza sin pasar por salas bloqueadas distintas a su puerta
		_check(dist.has(CampusData.BOSS_ID), "el jefe es alcanzable (semilla %d)" % s)


# ------------------------------------------------------------------ escalado

func _test_enemy_scaler() -> void:
	var easy := EnemyScaler.composition(1)
	var hard := EnemyScaler.composition(10)
	var easy_total: int = int(easy["chaser"]) + int(easy["shooter"]) + int(easy.get("tiger", 0)) + int(easy.get("gasolinero", 0))
	var hard_total: int = int(hard["chaser"]) + int(hard["shooter"]) + int(hard.get("tiger", 0)) + int(hard.get("gasolinero", 0))
	_check(hard_total > easy_total, "más enemigos en las salas difíciles (%d vs %d)" % [easy_total, hard_total])
	_check(not easy.has("tiger") and hard.has("tiger"), "los tigres aparecen solo lejos del inicio")
	_check(not easy.has("bombombun") and hard.has("bombombun"), "el BonBonBum sale en salas difíciles, no en la dificultad 1")
	_check(EnemyScaler.tier_for(5, 3) > EnemyScaler.tier_for(5, 0), "las llaves suben el nivel de bufeo")
	var low := EnemyScaler.buffs_for(0)
	var high := EnemyScaler.buffs_for(14)
	_check(float(low["health"]) == 1.0 and float(high["health"]) > 1.5, "vida bufeada")
	_check(float(high["speed"]) <= EnemyScaler.MAX_SPEED_MULT, "la velocidad tiene tope")
	# un enemigo de prueba (un Node con las mismas propiedades de EnemyChaser)
	var dummy := _Dummy.new()
	EnemyScaler.apply(dummy, "chaser", high)
	_check(dummy.max_health > 6, "apply sube la vida (%d)" % dummy.max_health)
	_check(dummy.move_speed > 140.0 and dummy.move_speed <= 140.0 * EnemyScaler.MAX_SPEED_MULT + 0.01, "apply sube la velocidad")
	_check(dummy.contact_damage == 2, "a nivel 14 el contacto hace +1 de daño (%d)" % dummy.contact_damage)
	_check(dummy.contact_cooldown < 1.0, "golpea con más cadencia")
	dummy.free()


## Enemigo falso con las mismas propiedades que EnemyChaser.
class _Dummy extends Node:
	var max_health: int = 6
	var move_speed: float = 140.0
	var contact_damage: int = 1
	var contact_cooldown: float = 1.0
