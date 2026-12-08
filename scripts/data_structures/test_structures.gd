extends Node
## Pruebas rápidas de las estructuras (pila, cola, cola con prioridad, arreglo dinámico
## y árbol AVL del ranking).
## Uso: crea una escena con un Node, adjúntale este script y ejecútala (F6).
## La salida aparece en el panel "Output" de Godot.

const ScoreManagerScript := preload("res://scripts/managers/ScoreManager.gd")
const PlayerProfileScript := preload("res://scripts/managers/PlayerProfile.gd")
const UpgradeManagerScript := preload("res://scripts/managers/UpgradeManager.gd")
const SettingsManagerScript := preload("res://scripts/managers/SettingsManager.gd")

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	_test_stack()
	_test_queue()
	_test_priority_queue()
	_test_dynamic_array()
	_test_avl_rotations()
	_test_avl_height()
	_test_avl_random_insert_remove()
	_test_avl_rank_select_top()
	_test_avl_ties()
	_test_avl_preorder_rebuild()
	_test_score_manager()
	_test_player_profile()
	_test_combo_and_bonus()
	_test_ranking_limit()
	_test_interval_tree()
	_test_upgrade_changes()
	_test_settings()
	print("--- Resultado: %d OK, %d fallos ---" % [_passed, _failed])


func _check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FALLÓ: " + name)


func _test_stack() -> void:
	var s := Stack.new()
	_check(s.is_empty(), "Stack: nueva está vacía")
	s.push(1)
	s.push(2)
	s.push(3)
	_check(s.peek() == 3, "Stack: peek devuelve el tope")
	_check(s.pop() == 3, "Stack: pop devuelve 3")
	_check(s.pop() == 2, "Stack: pop devuelve 2")
	_check(s.size() == 1, "Stack: size == 1")
	s.pop()
	_check(s.pop() == null, "Stack: pop en vacía devuelve null")


func _test_queue() -> void:
	var q := Queue.new()
	for i in 100:
		q.enqueue(i)
	var en_orden := true
	for i in 60:
		if q.dequeue() != i:
			en_orden = false
	_check(en_orden, "Queue: respeta FIFO (con compactación)")
	_check(q.size() == 40, "Queue: size == 40")
	_check(q.peek() == 60, "Queue: peek == 60")
	q.clear()
	_check(q.is_empty() and q.dequeue() == null, "Queue: clear y vacía")


func _test_priority_queue() -> void:
	var pq := PriorityQueue.new()
	pq.enqueue("baja", 1)
	pq.enqueue("alta", 10)
	pq.enqueue("media", 5)
	pq.enqueue("alta 2", 10)
	_check(pq.dequeue() == "alta", "PQ: sale primero la mayor prioridad")
	_check(pq.dequeue() == "alta 2", "PQ: desempate por orden de llegada")
	_check(pq.dequeue() == "media", "PQ: luego la media")
	_check(pq.dequeue() == "baja", "PQ: al final la baja")
	_check(pq.is_empty(), "PQ: queda vacía")


func _test_dynamic_array() -> void:
	var a := DynamicArray.new()
	for i in 10:
		a.add(i)
	_check(a.size() == 10 and a.capacity() >= 10, "DynArray: crece automáticamente")
	_check(a.get_at(5) == 5, "DynArray: get_at")
	a.insert(0, 99)
	_check(a.get_at(0) == 99 and a.get_at(1) == 0, "DynArray: insert desplaza")
	_check(a.remove_at(0) == 99, "DynArray: remove_at devuelve el eliminado")
	_check(a.index_of(7) == 7 and a.contains(7), "DynArray: index_of / contains")
	for i in 9:
		a.remove_at(0)
	_check(a.size() == 1 and a.capacity() < 16, "DynArray: se reduce al vaciarse")
	_check(a.get_at(50) == null, "DynArray: índice inválido devuelve null")


# ---------------------------------------------------------------------------
# Árbol AVL (ranking)
# ---------------------------------------------------------------------------

## Claves de una lista de entradas, en el mismo orden.
func _keys(entries: Array) -> Array:
	var keys: Array = []
	for e in entries:
		keys.append(e["key"])
	return keys


## Las cuatro rotaciones: tres claves que desbalancean el árbol de cuatro formas
## distintas deben terminar con la misma forma (2 en la raíz, 1 a la izquierda, 3 a la derecha).
func _test_avl_rotations() -> void:
	var casos := {
		"izquierda-izquierda (3, 2, 1)": [3, 2, 1],
		"derecha-derecha (1, 2, 3)": [1, 2, 3],
		"izquierda-derecha (3, 1, 2)": [3, 1, 2],
		"derecha-izquierda (1, 3, 2)": [1, 3, 2],
	}
	for nombre in casos:
		var t := AVLTree.new()
		for k in casos[nombre]:
			t.insert(k)
		_check(_keys(t.to_array_preorder()) == [2, 1, 3], "AVL: rotación " + nombre)
		_check(t.height() == 2 and t.validate(), "AVL: " + nombre + " queda balanceado")


## Con puntajes crecientes (el peor caso de un BST simple) el AVL debe mantenerse
## bajo, mientras que un BST sin balancear se vuelve una lista.
func _test_avl_height() -> void:
	var n := 1000
	var t := AVLTree.new()
	var keys: Array = []
	for i in n:
		t.insert(i)
		keys.append(i)
	_check(t.size() == n, "AVL: size tras 1000 inserciones crecientes")
	_check(t.height() <= 14, "AVL: altura O(log n) con claves crecientes (altura %d)" % t.height())
	_check(_plain_bst_height(keys) == n, "AVL: un BST sin balancear tendría altura %d" % n)
	_check(t.validate(), "AVL: válido tras claves crecientes")

	var d := AVLTree.new()
	for i in n:
		d.insert(n - i)
	_check(d.height() <= 14 and d.validate(), "AVL: altura O(log n) con claves decrecientes")


## Altura de un árbol binario de búsqueda simple (sin rotaciones), solo para comparar.
func _plain_bst_height(keys: Array) -> int:
	var left: Array = []
	var right: Array = []
	var depth: Array = []
	var best := 0
	for i in keys.size():
		left.append(-1)
		right.append(-1)
		depth.append(1)
		if i == 0:
			best = 1
			continue
		var cur := 0
		while true:
			var next: int = left[cur] if keys[i] < keys[cur] else right[cur]
			if next == -1:
				if keys[i] < keys[cur]:
					left[cur] = i
				else:
					right[cur] = i
				depth[i] = depth[cur] + 1
				best = maxi(best, depth[i])
				break
			cur = next
	return best


## Inserciones y borrados al azar: después de cada paso el árbol debe seguir válido.
func _test_avl_random_insert_remove() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var t := AVLTree.new()
	var vivos: Array = []  # [clave, id] de lo que debería haber dentro
	var siempre_valido := true
	for i in 400:
		var k: int = rng.randi_range(0, 60)
		vivos.append([k, t.insert(k)])
		if not t.validate():
			siempre_valido = false
	_check(siempre_valido and t.size() == 400, "AVL: 400 inserciones al azar siempre válidas")

	var borrados_bien := true
	while vivos.size() > 0:
		var idx: int = rng.randi_range(0, vivos.size() - 1)
		var par: Array = vivos[idx]
		vivos.remove_at(idx)
		if not t.remove(par[0], par[1]) or not t.validate() or t.size() != vivos.size():
			borrados_bien = false
			break
	_check(borrados_bien, "AVL: borrar todo en orden aleatorio deja el árbol válido")
	_check(t.is_empty() and t.height() == 0, "AVL: vacío tras borrar todo")
	_check(not t.remove(5, 0), "AVL: remove de algo inexistente devuelve false")
	_check(t.find(5, 0) == null and t.rank(5, 0) == -1 and t.select(1) == null, "AVL: consultas en árbol vacío")


## rank, select y get_top deben coincidir con ordenar todo a mano (puntajes con muchos empates).
func _test_avl_rank_select_top() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var t := AVLTree.new()
	var todos: Array = []
	for i in 200:
		var k: int = rng.randi_range(0, 50)
		todos.append({"key": k, "id": t.insert(k, "p%d" % i)})
	# Referencia: mayor clave primero; a igual clave, el que llegó antes.
	todos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["key"] != b["key"]:
			return a["key"] > b["key"]
		return a["id"] < b["id"])

	var rank_ok := true
	var select_ok := true
	for i in todos.size():
		if t.rank(todos[i]["key"], todos[i]["id"]) != i + 1:
			rank_ok = false
		var e: Variant = t.select(i + 1)
		if e == null or e["key"] != todos[i]["key"] or e["id"] != todos[i]["id"]:
			select_ok = false
	_check(rank_ok, "AVL: rank coincide con ordenar a mano (200 entradas con empates)")
	_check(select_ok, "AVL: select coincide con ordenar a mano")
	_check(t.select(0) == null and t.select(201) == null, "AVL: select fuera de rango devuelve null")

	var top: Array = t.get_top(10)
	var top_ok := top.size() == 10
	for i in mini(10, top.size()):
		if top[i]["id"] != todos[i]["id"]:
			top_ok = false
	_check(top_ok, "AVL: get_top(10) devuelve los 10 mejores en orden")
	_check(t.get_top(0).is_empty(), "AVL: get_top(0) devuelve vacío")
	_check(t.get_top(1000).size() == 200, "AVL: get_top mayor que el tamaño devuelve todo")


## Con el mismo puntaje queda mejor el que llegó primero.
func _test_avl_ties() -> void:
	var t := AVLTree.new()
	var primero: int = t.insert(500, "primero")
	var segundo: int = t.insert(500, "segundo")
	var mayor: int = t.insert(900, "mayor")
	_check(t.rank(900, mayor) == 1, "AVL empates: el mayor puntaje es 1.º")
	_check(t.rank(500, primero) == 2 and t.rank(500, segundo) == 3, "AVL empates: el que llegó antes queda mejor")
	_check(t.select(2)["value"] == "primero", "AVL empates: select(2) es el primero en llegar")
	_check(t.insert(500, "otra vez", primero) == -1 and t.size() == 3, "AVL: no acepta (clave, id) repetido")


## Guardar en preorden y reinsertar (con los ids originales) reconstruye un árbol con
## las mismas entradas en las mismas posiciones. La forma exacta puede cambiar (al
## cargar, el árbol parcial se desbalancea y rota), pero sigue siendo un AVL válido.
func _test_avl_preorder_rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var t := AVLTree.new()
	for i in 150:
		t.insert(rng.randi_range(0, 40), {"oleadas": i % 4})
	var guardado: Array = t.to_array_preorder()

	var copia := AVLTree.new()
	for e in guardado:
		copia.insert(e["key"], e["value"], e["id"])
	_check(copia.get_top(copia.size()) == t.get_top(t.size()), "AVL: reinsertar en preorden conserva entradas y posiciones")
	_check(copia.validate() and copia.size() == t.size(), "AVL: la copia cargada es un AVL válido del mismo tamaño")
	_check(copia.rank(guardado[0]["key"], guardado[0]["id"]) == t.rank(guardado[0]["key"], guardado[0]["id"]), "AVL: rank igual en la copia")
	var nuevo_id: int = copia.insert(10)
	_check(nuevo_id > 149, "AVL: un id nuevo no choca con los cargados (id %d)" % nuevo_id)


# ---------------------------------------------------------------------------
# Puntaje y guardado del ranking (ScoreManager)
# ---------------------------------------------------------------------------

## Puntos, posición en el ranking, guardado en disco y archivo dañado.
func _test_score_manager() -> void:
	var path := "user://test_ranking.save"
	var sm: Node = ScoreManagerScript.new()  # sin añadir al árbol: no carga nada ni cuenta tiempo
	sm.save_path = path

	sm.start_run()
	sm.add_kill("chaser")
	sm.add_kill("shooter")
	sm.add_kill("tipo desconocido")
	sm.add_wave_bonus(1)
	_check(sm.score == 100 + 150 + 75 + 200, "Puntaje: enemigos (la 3.ª kill ya va con combo x1.5) y bono de oleada suman bien")
	sm.run_time = 65.0
	var r1: Dictionary = sm.submit(true)
	_check(r1["score"] == 525 + 1000, "Puntaje: la victoria suma su bono")
	_check(r1["rank"] == 1 and r1["total"] == 1 and not r1["new_record"], "Ranking: primera partida es 1.ª pero no es 'récord'")
	_check(sm.submit(true)["id"] == r1["id"] and sm.ranking.size() == 1, "Ranking: submit dos veces no duplica la partida")
	sm.add_points(999)
	_check(sm.score == 1525, "Puntaje: tras terminar la partida ya no suma")

	sm.start_run()
	sm.add_kill("chaser")
	var r2: Dictionary = sm.submit(false)
	_check(r2["score"] == 100 and r2["rank"] == 2 and r2["total"] == 2, "Ranking: una partida peor queda 2.ª")
	_check(not r2["victory"] and r2["waves"] == 0, "Ranking: la derrota guarda 0 oleadas y victory = false")

	sm.start_run()
	sm.add_points(1525)
	var r3: Dictionary = sm.submit(false)
	_check(r3["rank"] == 2, "Ranking: empate con el 1.º queda detrás (llegó después)")
	sm.start_run()
	sm.add_points(2000)
	var r4: Dictionary = sm.submit(false)
	_check(r4["rank"] == 1 and r4["new_record"], "Ranking: nuevo mejor puntaje es récord")
	_check(sm.format_time(65.0) == "01:05" and sm.format_time(3599.9) == "59:59", "Tiempo: formato mm:ss")

	# Lo guardado en disco se recupera igual.
	_check(FileAccess.file_exists(path), "Guardado: se creó el archivo")
	var sm2: Node = ScoreManagerScript.new()
	_check(sm2.load_from(path), "Guardado: se carga sin error")
	_check(sm2.ranking.size() == 4 and sm2.ranking.validate(), "Guardado: se recuperan las 4 partidas en un AVL válido")
	_check(sm2.ranking.get_top(4) == sm.ranking.get_top(4), "Guardado: mismas partidas en las mismas posiciones")
	var viejo: Variant = sm2.ranking.find(r1["score"], r1["id"])
	_check(viejo != null and viejo["value"]["time"] == 65.0 and viejo["value"]["victory"], "Guardado: conserva tiempo y victoria")
	# Orden final: 2000 (r4), 1525 (r1, llegó antes), 1525 (r3), 100 (r2).
	_check(sm2.ranking.rank(r4["score"], r4["id"]) == 1, "Guardado: el mejor puntaje sigue 1.º")
	_check(sm2.ranking.rank(r1["score"], r1["id"]) == 2 and sm2.ranking.rank(r3["score"], r3["id"]) == 3, "Guardado: el empate conserva su orden de llegada")

	# Archivo dañado: no debe romper el juego.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("esto no es un ranking {")
	file.close()
	var sm3: Node = ScoreManagerScript.new()
	_check(not sm3.load_from(path) and sm3.ranking.is_empty(), "Guardado: archivo dañado -> ranking vacío, sin romperse")
	_check(sm3.load_from("user://no_existe.save") and sm3.ranking.is_empty(), "Guardado: sin archivo (primera vez) -> ranking vacío")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	sm.free()
	sm2.free()
	sm3.free()


# ---------------------------------------------------------------------------
# Nickname del jugador (PlayerProfile)
# ---------------------------------------------------------------------------

## Limpieza del nombre, guardado entre aperturas del juego y nickname dentro del ranking.
func _test_player_profile() -> void:
	var path := "user://test_profile.save"
	var p: Node = PlayerProfileScript.new()
	p.save_path = path
	_check(p.load_profile() and not p.has_nickname(), "Perfil: sin archivo (primera vez) no hay nickname")
	_check(p.clean("  Gabo   Yo  ") == "Gabo Yo", "Perfil: quita espacios sobrantes")
	_check(p.clean("Ga<b>o;") == "Gabo", "Perfil: quita caracteres raros")
	_check(p.clean("Ñandú_9-x") == "Ñandú_9-x", "Perfil: permite tildes, ñ, números, _ y -")
	_check(p.clean("ABCDEFGHIJKLMNOPQRST").length() == p.MAX_LENGTH, "Perfil: recorta al largo máximo")
	_check(not p.set_nickname("   ") and not p.set_nickname("a") and not p.has_nickname(), "Perfil: vacío o muy corto se rechaza")
	_check(p.set_nickname("  Gabo ") and p.nickname == "Gabo", "Perfil: guarda el nombre limpio")

	# "Cerrar y abrir el juego": otro perfil lee el mismo archivo.
	var p2: Node = PlayerProfileScript.new()
	p2.save_path = path
	_check(p2.load_profile() and p2.nickname == "Gabo", "Perfil: el nickname se recuerda al volver a abrir")

	# Archivo dañado: se pide el nombre de nuevo, sin romperse.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{esto no es json")
	file.close()
	var p3: Node = PlayerProfileScript.new()
	p3.save_path = path
	_check(not p3.load_profile() and not p3.has_nickname(), "Perfil: archivo dañado -> sin nickname, sin romperse")

	# El nickname viaja con la partida y se recupera del disco.
	var rpath := "user://test_ranking_nick.save"
	var sm: Node = ScoreManagerScript.new()
	sm.save_path = rpath
	sm.start_run()
	sm.add_points(700)
	var r: Dictionary = sm.submit(false, "Gabo")
	_check(r["nickname"] == "Gabo", "Ranking: el resultado trae el nickname")
	var sm2: Node = ScoreManagerScript.new()
	sm2.load_from(rpath)
	var e: Variant = sm2.ranking.find(r["score"], r["id"])
	_check(e != null and e["value"]["nickname"] == "Gabo", "Ranking: el nickname se guarda y se carga")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(rpath))
	for n in [p, p2, p3, sm, sm2]:
		n.free()

# ---------------------------------------------------------------------------
# Árbol de intervalos (eventos temporales)
# ---------------------------------------------------------------------------

func _test_interval_tree() -> void:
	var t := IntervalTree.new()
	t.insert(1.0, 4.0, "A", {"type": "frenzy"})
	t.insert(3.0, 7.0, "B", {"type": "loot"})
	t.insert(10.0, 12.0, "C", {"type": "danger"})

	var p := t.query_point(3.5)
	_check(p.size() == 2, "Interval: 2 eventos activos en 3.5")

	var ov := t.query_overlap(2.0, 5.0)
	_check(ov.size() == 2, "Interval: solape con A y B")

	var none := t.query_point(20.0)
	_check(none.is_empty(), "Interval: nadie activo en 20")

	var intervals := [Vector2(1, 4), Vector2(3, 7), Vector2(10, 12)]
	for i in range(30):
		var a := randf() * 12.0
		var b := a + randf() * 4.0
		var expected := 0
		for v in intervals:
			if v.x <= b and v.y >= a:
				expected += 1
		var got := t.query_overlap(a, b).size()
		if got != expected:
			_check(false, "Interval: solape aleatorio %f-%f (esperado %d, obtuvo %d)" % [a, b, expected, got])
			return
	_check(true, "Interval: solapes aleatorios coinciden con la búsqueda lineal")

	for i in range(200):
		t.insert(float(i * 2), float(i * 2 + 1), "ev%d" % i, {})
	_check(t.root.height <= 12, "Interval: altura AVL acotada (%d)" % t.root.height)

	var removed := t.remove("A")
	_check(removed and t.query_point(3.5).size() == 1, "Interval: remove A deja solo B en 3.5")


# ---------------------------------------------------------------------------
# Combos, bonos y límite de partidas
# ---------------------------------------------------------------------------

## Multiplicador por kills seguidas, combo roto por daño o por tiempo, bonos de oleada.
func _test_combo_and_bonus() -> void:
	var sm: Node = ScoreManagerScript.new()
	sm.save_path = "user://test_combo.save"
	_check(sm.multiplier_for(0) == 1.0 and sm.multiplier_for(2) == 1.0, "Combo: 0 a 2 kills no multiplican")
	_check(sm.multiplier_for(3) == 1.5 and sm.multiplier_for(5) == 1.5, "Combo: 3 kills dan x1.5")
	_check(sm.multiplier_for(6) == 2.0 and sm.multiplier_for(9) == 2.0, "Combo: 6 kills dan x2")
	_check(sm.multiplier_for(10) == 3.0 and sm.multiplier_for(99) == 3.0, "Combo: 10 kills o más dan x3")

	_check(sm.add_kill("chaser") == 0, "Combo: sin partida en curso no suma")
	sm.start_run()
	var total: int = 0
	for i in 10:
		total += sm.add_kill("chaser")
	# 2 kills x1 (200) + 3 x1.5 (450) + 4 x2 (800) + 1 x3 (300)
	_check(total == 1750 and sm.score == 1750, "Combo: 10 kills seguidas suman 1750")
	_check(sm.combo_kills == 10 and sm.best_combo == 10, "Combo: cuenta las kills seguidas")

	sm.on_player_hit()
	_check(sm.combo_kills == 0 and sm.best_combo == 10, "Combo: el daño lo rompe pero se recuerda el mejor")
	_check(sm.add_kill("chaser") == 100, "Combo: tras romperse vuelve a x1")

	sm.add_kill("chaser")
	sm._process(sm.COMBO_WINDOW - 0.5)
	_check(sm.combo_kills == 2, "Combo: sigue vivo antes de que pase la ventana")
	sm._process(1.0)
	_check(sm.combo_kills == 0, "Combo: se rompe si pasa mucho tiempo sin matar")

	# Bono de rapidez: máximo si termina a tiempo, baja hasta 0 pasados 30 s.
	_check(sm.time_bonus(0.0, 10.0) == 300 and sm.time_bonus(10.0, 10.0) == 300, "Bono de tiempo: terminar rápido da el máximo")
	_check(sm.time_bonus(25.0, 10.0) == 150, "Bono de tiempo: a mitad de la ventana da la mitad")
	_check(sm.time_bonus(40.0, 10.0) == 0 and sm.time_bonus(999.0, 10.0) == 0, "Bono de tiempo: muy lento no da nada")

	# Oleada rápida y sin daño: base + rapidez + sin daño.
	sm.start_run()
	sm.start_wave(1, 10.0)
	sm._process(10.0)
	var b1: Dictionary = sm.add_wave_bonus(1)
	_check(b1["base"] == 200 and b1["time"] == 300 and b1["clean"] == 300 and b1["total"] == 800, "Bono de oleada: base + rapidez + sin daño = 800")
	_check(sm.score == 800 and sm.waves_completed == 1, "Bono de oleada: se suma al puntaje")
	# Oleada con daño y lenta.
	sm.start_wave(2, 10.0)
	sm.on_player_hit()
	sm._process(25.0)
	var b2: Dictionary = sm.add_wave_bonus(2)
	_check(b2["clean"] == 0 and b2["time"] == 150 and b2["total"] == 350, "Bono de oleada: con daño no hay bono sin daño")
	sm.free()


## Con el límite de partidas guardadas se borran las peores y el AVL sigue válido.
func _test_ranking_limit() -> void:
	var path := "user://test_limit.save"
	var sm: Node = ScoreManagerScript.new()
	sm.save_path = path
	sm.max_saved = 3
	var results: Array[Dictionary] = []
	for score in [300, 100, 500, 200, 400]:
		sm.start_run()
		sm.add_points(score)
		results.append(sm.submit(false))
	_check(sm.ranking.size() == 3 and sm.ranking.validate(), "Límite: solo quedan 3 partidas y el AVL es válido")
	var top: Array = sm.ranking.get_top(3)
	_check(top[0]["key"] == 500 and top[1]["key"] == 400 and top[2]["key"] == 300, "Límite: se quedan las 3 mejores")
	_check(results[3]["in_ranking"] and results[4]["in_ranking"], "Límite: una partida mejor que la peor entra y desplaza a la peor")

	# Una partida peor que todas queda fuera, pero el resultado sigue diciendo su posición.
	sm.start_run()
	sm.add_points(50)
	var peor: Dictionary = sm.submit(false)
	_check(not peor["in_ranking"] and peor["rank"] == 4 and sm.ranking.size() == 3, "Límite: una partida pésima queda fuera (puesto 4)")

	# Un archivo con más partidas que el límite se recorta al cargar.
	var big: Node = ScoreManagerScript.new()
	big.save_path = path
	big.max_saved = 10
	for score in [10, 20, 30, 40, 50]:
		big.start_run()
		big.add_points(score)
		big.submit(false)
	var small: Node = ScoreManagerScript.new()
	small.max_saved = 3
	small.load_from(path)
	_check(small.ranking.size() == 3 and small.ranking.validate(), "Límite: al cargar se recorta al máximo")
	_check(small.ranking.get_top(3)[2]["key"] == 30 and small.ranking.get_top(1)[0]["key"] == 50, "Límite: al recortar se conservan las mejores (50, 40, 30)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for n in [sm, big, small]:
		n.free()


## Árbol de mejoras de 5 niveles: comprueba que stat() SUMA los mods del camino hasta el
## nivel 5 en escopeta, machete y personaje (incluida la nueva mejora de velocidad move_speed).
func _test_upgrade_changes() -> void:
	var tree: NaryTree = UpgradeCatalog.build_tree()
	var um: Node = UpgradeManagerScript.new()
	um.tree = tree
	var shotgun_base: NaryNode = tree.find(func(n: NaryNode) -> bool: return (n.value as UpgradeData).id == "escopeta_1")
	um._base_nodes["Escopeta"] = shotgun_base
	um._purchased["escopeta_2"] = true
	_check(is_equal_approx(um.stat("Escopeta", "fire_rate", 0.5), 1.1), "Escopeta nivel 2: la cadencia sube de 0.5 a 1.1 disparos/s")
	_check(um.stat("Escopeta", "damage", 2.0) == 2.0 and um.stat("Escopeta", "pierce", 0.0) == 0.0, "Escopeta nivel 2: no toca daño ni perforación")
	um._purchased["escopeta_3"] = true
	_check(um.stat("Escopeta", "bullets_per_shot", 5.0) == 9.0 and um.stat("Escopeta", "pierce", 0.0) == 1.0, "Escopeta nivel 3: 9 perdigones que atraviesan 1 enemigo")
	_check(um.stat("Escopeta", "damage", 2.0) == 2.0, "Escopeta nivel 3: ya no es solo +1 de daño")
	# Niveles 4 y 5 de la Escopeta: los mods se SUMAN a lo largo del camino.
	um._purchased["escopeta_4"] = true
	_check(um.stat("Escopeta", "bullets_per_shot", 5.0) == 11.0 and um.stat("Escopeta", "damage", 2.0) == 3.0, "Escopeta nivel 4 (Postas pesadas): 11 perdigones y +1 de daño (daño=3)")
	um._purchased["escopeta_5"] = true
	_check(um.stat("Escopeta", "bullets_per_shot", 5.0) == 14.0 and um.stat("Escopeta", "pierce", 0.0) == 3.0, "Escopeta nivel 5 (Lluvia de plomo): 14 perdigones que atraviesan 3 enemigos")
	var dash_base: NaryNode = tree.find(func(n: NaryNode) -> bool: return (n.value as UpgradeData).id == "dash_1")
	um._base_nodes["Dash"] = dash_base
	_check(um.stat("Dash", "dash_phase", 0.0) == 0.0, "Dash: sin la mejora 3 no atraviesa nada")
	um._purchased["dash_2"] = true
	_check(um.stat("Dash", "dash_phase", 0.0) == 0.0, "Dash nivel 2: tampoco")
	um._purchased["dash_3"] = true
	_check(um.stat("Dash", "dash_phase", 0.0) > 0.0 and ((dash_base.children[0].children[0].value as UpgradeData).display_name == "Bomba de humo"), "Dash nivel 3: bomba de humo (atraviesa)")
	var machete_base: NaryNode = tree.find(func(n: NaryNode) -> bool: return (n.value as UpgradeData).id == "machete_1")
	um._base_nodes["Machete"] = machete_base
	# El Machete ya sangra de base (bleed=1 en el .tres, que aquí pasamos como default) pero no envenena.
	_check(um.stat("Machete", "bleed", 1.0) == 1.0 and um.stat("Machete", "poison", 0.0) == 0.0, "Machete base: sangra (bleed=1) pero no envenena")
	um._purchased["machete_2"] = true
	# Nivel 2 'Sangría': refuerza el sangrado (bleed 1->2) sin envenenar todavía.
	_check(um.stat("Machete", "bleed", 1.0) == 2.0 and um.stat("Machete", "poison", 0.0) == 0.0, "Machete nivel 2 (Sangría): más sangrado (bleed=2), aún sin veneno")
	um._purchased["machete_3"] = true
	# Nivel 3 'Machete oxidado': el DoT sube a veneno potenciado (poison y poison_duration mayores que antes).
	_check(um.stat("Machete", "poison", 0.0) == 2.0 and um.stat("Machete", "poison_duration", 0.0) == 4.0, "Machete nivel 3 (oxidado): el óxido infecta (poison=2, poison_duration=4.0)")
	# Nivel 4 'Filo serrado': refuerza el veneno activo (poison 2+1=3) y acelera sus tics
	# (poison_interval 0.5 base -0.15 = 0.35). Es la rama que el juego sí lee desde el nivel 3.
	um._purchased["machete_4"] = true
	_check(um.stat("Machete", "poison", 0.0) == 3.0 and is_equal_approx(um.stat("Machete", "poison_interval", 0.5), 0.35), "Machete nivel 4 (Filo serrado): veneno más fuerte (poison=3) y tics más seguidos (0.35s)")
	# Nivel 5 'Veneno de barrio': el veneno se acumula (poison 2+1+3=6, poison_duration 4.0+3.0=7.0).
	um._purchased["machete_5"] = true
	_check(um.stat("Machete", "poison", 0.0) == 6.0 and um.stat("Machete", "poison_duration", 0.0) == 7.0, "Machete nivel 5 (Veneno de barrio): veneno letal (poison=6, poison_duration=7.0)")
	# Personaje: nivel 2 'Mas vida' sube la vida máxima de 5 a 10; nivel 3 'Piel dura' da 1s de i-frames.
	var player_base: NaryNode = tree.find(func(n: NaryNode) -> bool: return (n.value as UpgradeData).id == "personaje_1")
	um._base_nodes["Personaje"] = player_base
	_check(um.stat("Personaje", "max_health", 5.0) == 5.0 and um.stat("Personaje", "hurt_iframes", 0.0) == 0.0, "Personaje base: 5 de vida máxima y sin invencibilidad tras daño")
	um._purchased["personaje_2"] = true
	_check(um.stat("Personaje", "max_health", 5.0) == 10.0, "Personaje nivel 2 (Mas vida): la vida máxima sube de 5 a 10")
	_check(um.stat("Personaje", "hurt_iframes", 0.0) == 0.0, "Personaje nivel 2: todavía sin invencibilidad tras daño")
	um._purchased["personaje_3"] = true
	_check(um.stat("Personaje", "hurt_iframes", 0.0) == 1.0, "Personaje nivel 3 (Piel dura): 1 segundo de invencibilidad tras daño")
	# Nivel 4 'Pies ligeros': la nueva mejora de velocidad. La velocidad base es 300.
	_check(um.stat("Personaje", "move_speed", 300.0) == 300.0, "Personaje: sin la mejora la velocidad es la base (300)")
	um._purchased["personaje_4"] = true
	_check(um.stat("Personaje", "move_speed", 300.0) == 380.0, "Personaje nivel 4 (Pies ligeros): la velocidad sube de 300 a 380")
	# Nivel 5 'Cuerpo de hierro': suma vida máxima (5+5+5=15) e i-frames (1.0+0.5=1.5).
	um._purchased["personaje_5"] = true
	_check(um.stat("Personaje", "max_health", 5.0) == 15.0 and um.stat("Personaje", "hurt_iframes", 0.0) == 1.5, "Personaje nivel 5 (Cuerpo de hierro): vida máxima 15 e invencibilidad 1.5s")
	um.reset()
	_check(um.stat("Escopeta", "bullets_per_shot", 5.0) == 5.0 and um.stat("Dash", "dash_phase", 0.0) == 0.0, "reset borra las mejoras compradas")
	um.free()


## Controles reasignables y volumen (sin escribir el archivo de ajustes real).
func _test_settings() -> void:
	var sm: Node = SettingsManagerScript.new()
	sm.autosave = false
	sm.ensure_actions()
	sm.reset_bindings()
	# Guardar y leer un control.
	var shift: InputEvent = sm.default_event("dash")
	var back: InputEvent = sm.event_from_dict(sm.event_to_dict(shift))
	_check(back != null and sm.same_input(shift, back), "Ajustes: un control se guarda y se lee igual (Shift izq.)")
	var mouse: InputEvent = sm.event_from_dict(sm.event_to_dict(sm.default_event("shoot")))
	_check(mouse is InputEventMouseButton and (mouse as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT, "Ajustes: el clic izquierdo se guarda y se lee igual")
	_check(sm.event_from_dict({"type": "key", "code": 0}) == null and sm.event_from_dict("basura") == null, "Ajustes: datos dañados se ignoran")
	# Textos.
	_check(sm.binding_text("switch_item") == "E" and sm.binding_text("shoot") == "Clic izq." and sm.binding_text("dash") == "Shift izq.", "Ajustes: textos de las teclas de fábrica")
	# Reasignar a una tecla libre.
	var key_f := InputEventKey.new()
	key_f.physical_keycode = KEY_F
	_check(sm.rebind("switch_item", key_f) == SettingsManager.Result.OK and sm.binding_text("switch_item") == "F", "Ajustes: reasignar a una tecla libre")
	# Tecla repetida: se intercambian.
	var key_w := InputEventKey.new()
	key_w.physical_keycode = KEY_W
	_check(sm.rebind("switch_item", key_w) == SettingsManager.Result.SWAPPED, "Ajustes: usar la tecla de otra acción las intercambia")
	_check(sm.binding_text("switch_item") == "W" and sm.binding_text("move_up") == "F", "Ajustes: la otra acción recibe la tecla anterior")
	# Esc reservado.
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	_check(sm.rebind("shoot", esc) == SettingsManager.Result.RESERVED and sm.binding_text("shoot") == "Clic izq.", "Ajustes: Esc no se puede asignar")
	# Un botón del mouse sí.
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	_check(sm.rebind("dash", right) == SettingsManager.Result.SWAPPED and sm.binding_text("dash") == "Clic der.", "Ajustes: el mouse también se puede asignar")
	sm.reset_bindings()
	_check(sm.binding_text("move_up") == "W" and sm.binding_text("dash") == "Shift izq.", "Ajustes: restablecer vuelve a los controles de fábrica")
	# Volumen.
	AudioBuses.ensure()
	sm.set_volume("music", 0.5)
	_check(is_equal_approx(sm.get_volume("music"), 0.5), "Ajustes: volumen de la música")
	sm.set_volume("sfx", 2.0)
	_check(is_equal_approx(sm.get_volume("sfx"), 1.0), "Ajustes: el volumen no pasa de 100 %")
	sm.set_volume("master", 0.0)
	_check(sm.get_volume("master") == 0.0, "Ajustes: volumen 0 silencia")
	sm.reset_volumes()
	_check(is_equal_approx(sm.get_volume("master"), 1.0) and is_equal_approx(sm.get_volume("music"), 1.0), "Ajustes: restablecer sonido deja todo al 100 %")
	sm.free()
