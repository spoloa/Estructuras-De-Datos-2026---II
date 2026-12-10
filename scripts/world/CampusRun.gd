class_name CampusRun
extends Node
## Dirige la partida sobre el grafo del campus de la UNAL (reemplaza a las oleadas y a MapRotator).
##
## Flujo:
##   - Genera el grafo (CampusMapGenerator) y empieza en la Plaza Central.
##   - Cada sala usa la escena Main: cambia el fondo (mapa), las paredes (MapBlockers) y pone una
##     puerta (Door) por cada arista del grafo.
##   - Entrar a una sala sin limpiar: se cierran las puertas y WaveManager lanza los enemigos de la
##     sala con el escalado de EnemyScaler. Al limpiarla: se abren las puertas y aparece el arma de
##     recompensa (y el pedazo de llave si la sala lo tiene).
##   - Con 5 pedazos de llave la puerta de la Portería de la Calle 26 se abre y empieza el combate
##     contra la tanqueta (BossEncounter), sin reescribir la lógica del jefe.
##
## Depuración: F9 (solo en ejecuciones desde el editor) da los 5 pedazos de llave.

signal room_entered(room: RoomData)
signal room_cleared(room: RoomData)
signal key_collected(total: int)

## Cuántas de las primeras salas limpiadas ofrecen el dash (si no se ha recogido).
const DASH_ROOMS: int = 3
## Después de esas, cada cuántas salas limpiadas vuelve a ofrecerse una habilidad (4.ª, 7.ª, 10.ª...).
## Se ofrece la que NO llevas puesta (primero la Plantita, y luego se van alternando), porque solo se
## puede llevar una habilidad a la vez; la que sueltas parpadea 5 s y desaparece.
const ABILITY_EVERY: int = 3
var _rooms_cleared: int = 0
const KEYS_REQUIRED: int = 5
const FADE_SECONDS: float = 0.3
## Segundos entre entrar a una sala con enemigos y que empiecen a salir.
const ENCOUNTER_DELAY: float = 0.9
## Distancia (px) desde la pared a la que aparece el jugador al cruzar una puerta.
const DOOR_INSET: float = 170.0

var graph: Graph
var current: RoomData
var keys: int = 0
## Índices (0..4) de los snacks realmente recogidos en esta run. Progresa igual que 'keys' pero
## recuerda CUÁLES snacks se tienen, para que el HUD ilumine el icono correcto (no por orden).
var collected_snacks: Array[int] = []

var _main: Node
var _wave_manager: WaveManager
var _player: Player
var _boss: BossEncounter
var _background: TextureRect
var _room_map: RoomMap
var _doors: Array[Door] = []
var _hud: CampusHUD
var _black: ColorRect
var _transitioning: bool = false
var _encounter_active: bool = false
var _boss_started: bool = false
var _last_hint_msec: int = 0


## Llamado por GameFlow. node_count = salas del mapa (28 a 32); seed_value 0 = aleatorio.
func setup(main: Node, wave_manager: WaveManager, player: Player, boss: BossEncounter, node_count: int = 30, seed_value: int = 0) -> void:
	_main = main
	_wave_manager = wave_manager
	_player = player
	_boss = boss
	_background = main.get_node_or_null("TextureRect") as TextureRect
	# Los mapas ya no son imágenes: cada sala se dibuja con código (RoomMap). Se oculta el fondo antiguo
	# y se quitan las paredes del mapa de la escena (RoomMap crea las suyas por sala).
	if _background != null:
		_background.visible = false
	MapBlockers.clear(_main)
	_wave_manager.arena_rect = RoomMap.campus_walk_rect()
	_limit_camera()
	_wave_manager.enter_room_mode()
	_wave_manager.wave_completed.connect(_on_room_wave_completed)

	graph = CampusMapGenerator.generate(seed_value, node_count)
	print("[CampusRun] Mapa generado: %d salas, %d puertas, semilla %s" % [graph.node_count(), graph.edge_count(), str(graph.metadata.get("seed", "?"))])

	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_black)

	add_to_group("campus_run")
	_hud = CampusHUD.new()
	add_child(_hud)
	_hud.bind(graph)
	_setup_skin_missions()
	_hud.set_snacks_collected(collected_snacks, KEYS_REQUIRED)
	# diferido: GameFlow ya pidió las paredes del mapa inicial y se agregan "diferidas"
	call_deferred("_start_run")


# ------------------------------------------------------------------ misiones de desbloqueo de personajes

const SKIN_UNLOCKS := preload("res://scripts/player/SkinUnlocks.gd")
var _streak_no_damage: int = 0   # salas seguidas limpiadas sin recibir daño
var _xp_earned: int = 0          # XP ganada en esta partida (aunque luego se gaste en mejoras)
var _xp_last: int = 0


## Lo que llevas en ESTA partida de cada misión (todas se cumplen en una sola partida).
var _mission_counts: Dictionary = {}


func _setup_skin_missions() -> void:
	SKIN_UNLOCKS.reset_progress()   # partida nueva: las misiones empiezan de cero
	_player.died.connect(func() -> void: SKIN_UNLOCKS.reset_progress())   # si pierdes, se reinician
	_player.damaged.connect(func(_amount: int) -> void:
		_streak_no_damage = 0
		_report_mission("rooms_no_damage", 0, true))
	room_cleared.connect(func(_room: RoomData) -> void:
		_streak_no_damage += 1
		_report_mission("rooms_no_damage", _streak_no_damage, true))
	_player.consumable_used.connect(func(data: ConsumableData) -> void:
		if data != null and data.effect == ConsumableData.Effect.HEAL:
			_report_mission("hearts_used", 1))
	_player.ability_used.connect(func(data: AbilityData) -> void:
		if data != null and data.kind == AbilityData.Kind.DASH:
			_report_mission("dashes_used", 1))
	key_collected.connect(func(_total: int) -> void: _report_mission("keys_collected", 1))
	_wave_manager.enemy_killed.connect(func(_type: String) -> void: _report_mission("enemies_killed", 1))
	_xp_last = UpgradeManager.xp
	UpgradeManager.xp_changed.connect(_on_xp_changed_for_missions)


func _on_xp_changed_for_missions(new_xp: int) -> void:
	if new_xp > _xp_last:
		_xp_earned += new_xp - _xp_last
		_report_mission("xp_run", _xp_earned, true)
	_xp_last = new_xp


## Avisa del avance de una misión y, si desbloquea un personaje, lo anuncia en pantalla.
func _report_mission(stat: String, value: int, absolute: bool = false) -> void:
	# Las misiones de contar (kills, corazones, dashes, llaves) suman dentro de la partida; las de
	# racha y XP ya traen el total de la partida.
	if not absolute:
		_mission_counts[stat] = int(_mission_counts.get(stat, 0)) + value
		value = int(_mission_counts[stat])
	var skins: GDScript = load("res://scripts/player/Skins.gd") as GDScript
	for id in SKIN_UNLOCKS.report(stat, value):
		var skin_name: String = String(skins.SKINS[skins.index_of(id)]["name"])
		_hud.show_message("¡PERSONAJE DESBLOQUEADO: %s!" % skin_name, Color(1.0, 0.85, 0.3))
		AudioManager.play("victory", -4.0)


func _start_run() -> void:
	if not is_inside_tree():
		return
	# por si quedó algo del mapa de imagen: se oculta el fondo y se quitan sus paredes
	if _background != null:
		_background.visible = false
	MapBlockers.clear(_main)
	await _enter_room(CampusData.START_ID, Vector2i.ZERO)
	if not is_inside_tree():
		return
	# Diálogo de arranque (estilo Undertale), justo después de la intro del lore. Edita los textos aquí.
	var intro_box := DialogBox.play(self, [
		"Uff... tengo la de hambre.",
		"Voy a darme un bote por la U a ver qué encuentro para comer.",
	])
	await intro_box.finished
	if not is_inside_tree():
		return
	_hud.show_message("¡BIENVENIDO A LA UNAL!", Color(0.95, 0.9, 0.75))


func _unhandled_input(event: InputEvent) -> void:
	# Depuración: F9 da los 5 pedazos de llave (solo desde el editor).
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		grant_all_snacks()
		_hud.show_message("[DEBUG] 5 pedazos de llave")


## Da los 5 snacks de golpe (HUD 5/5 y puertas abiertas). Lo usan F9 y los trucos que saltan al jefe.
## No cuenta para las misiones de desbloqueo.
func grant_all_snacks() -> void:
	keys = KEYS_REQUIRED
	collected_snacks = [0, 1, 2, 3, 4]
	_hud.set_snacks_collected(collected_snacks, KEYS_REQUIRED)
	_hud.refresh()
	_refresh_door_states()


# ------------------------------------------------------------------ entrar a una sala

## Cambia a la sala id. came_through = dirección de la puerta que se cruzó en la sala anterior
## (Vector2i.ZERO al empezar la partida).
func _enter_room(id: int, came_through: Vector2i) -> void:
	var room: RoomData = graph.get_payload(id)
	current = room
	room.visitada = true
	_encounter_active = false
	_clear_transient()
	_free_doors()
	_apply_skin(room)
	# las paredes nuevas se crean "diferidas": se espera un momento antes de usarlas
	await get_tree().create_timer(0.12, false).timeout
	if not is_inside_tree():
		return
	_build_doors(room)
	_place_player(came_through)
	_hud.set_room(room)
	room_entered.emit(room)
	_player.refill_shield()   # Primera Línea: el escudo de caneca vuelve a aguantar 4 balas

	if _needs_fight(room):
		_encounter_active = true
		_refresh_door_states()
		_begin_encounter(room)
	else:
		_refresh_door_states()
		_spawn_pending_items(room)
	_update_progress()
	_hud.refresh()


func _needs_fight(room: RoomData) -> bool:
	return not room.limpiada and (room.tipo_sala == RoomData.Tipo.COMBATE or room.tipo_sala == RoomData.Tipo.LLAVE)


## Espera un instante y lanza los enemigos de la sala (con escalado según el grafo).
func _begin_encounter(room: RoomData) -> void:
	await get_tree().create_timer(ENCOUNTER_DELAY, false).timeout
	if not is_inside_tree() or current != room or not _encounter_active or _boss_started:
		return
	# Semilla estable por sala: deriva de la semilla del mapa y del id de la sala, así cada sala
	# tiene siempre el mismo arquetipo/mezcla (variedad entre salas, estable dentro de la partida).
	var room_seed: int = int(graph.metadata.get("seed", 0)) * 1000003 + room.id * 97 + 1
	var wave: Dictionary = EnemyScaler.composition(room.dificultad, room.tiene_pedazo_llave, room_seed)
	# Las salas-llave son picos de dificultad también en el bufeo: un tier extra.
	var eff_tier: int = EnemyScaler.tier_for(room.dificultad, keys) + (1 if room.tiene_pedazo_llave else 0)
	var buffs: Dictionary = EnemyScaler.buffs_for(eff_tier)
	_wave_manager.start_room_wave(wave, buffs)


func _on_room_wave_completed(_number: int) -> void:
	if not _encounter_active or current == null:
		return
	_encounter_active = false
	current.limpiada = true
	current.recompensa_pendiente = true
	# El contador de salas limpiadas se incrementa aquí, en el instante en que la sala se limpia
	# por primera vez. Esta señal llega una sola vez por sala (al morir el último enemigo, con
	# _encounter_active aún en true), así que cada sala cuenta exactamente una vez en toda la
	# partida: re-entrar a una sala ya limpiada no vuelve a lanzar esta función (no hay combate),
	# de modo que _rooms_cleared no se infla ni se salta ninguna sala. _should_offer_dash() usa
	# este contador, por eso debe contarse una sola vez por sala.
	_rooms_cleared += 1
	room_cleared.emit(current)
	_refresh_door_states()
	# diferido: esta señal llega desde un callback de física (muere el último enemigo) y
	# no se pueden consultar colisiones ni agregar áreas en ese momento
	_spawn_pending_items.call_deferred(current)
	AudioManager.play("wave_clear")
	_hud.show_message("¡SALA DESPEJADA!", Color(0.5, 1.0, 0.6))
	_hud.refresh()
	_update_progress()


# ------------------------------------------------------------------ fondo y paredes

func _apply_skin(room: RoomData) -> void:
	if is_instance_valid(_room_map):
		_room_map.queue_free()
	_room_map = RoomMap.new()
	_room_map.name = "RoomMap"
	_main.add_child(_room_map)
	_main.move_child(_room_map, 0)   # al fondo, debajo de todo
	_room_map.position = (_main as Node2D).to_local(RoomMap.campus_rect().position)
	_room_map.setup(room.layout_key)
	for cloud in get_tree().get_nodes_in_group("gas_cloud"):
		cloud.queue_free()


## La cámara no sale del dibujo de la sala (no se ve vacío al caminar junto a las paredes).
func _limit_camera() -> void:
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var r: Rect2 = RoomMap.campus_rect()
	camera.limit_left = int(r.position.x)
	camera.limit_top = int(r.position.y)
	camera.limit_right = int(r.end.x)
	camera.limit_bottom = int(r.end.y)


## Borra lo que se queda tirado de la sala anterior (ítems, llaves, balas enemigas, botes de gas).
## Las nubes de gas (grupo gas_cloud) se borran en _apply_skin: desde la v. nueva duran 15 s y no se limpian solas.
func _clear_transient() -> void:
	for child in _main.get_children():
		if child is ItemPickup or child is KeyPiece or child is EnemyBullet or child is TearGasCanister:
			child.queue_free()


# ------------------------------------------------------------------ puertas

func _build_doors(room: RoomData) -> void:
	for edge in graph.edges_of(room.id):
		var target_id: int = edge.other(room.id)
		var target: RoomData = graph.get_payload(target_id)
		var door := Door.new()
		door.setup(edge.direction_from(room.id), _wave_manager.arena_rect, target_id, target.nombre_unal, target_id == CampusData.BOSS_ID)
		door.player_touched.connect(_on_door_touched)
		_main.add_child(door)
		# la puerta se dibuja por debajo del jugador y de los enemigos
		_main.move_child(door, _player.get_index())
		door.global_position = door.edge_global
		_doors.append(door)


func _free_doors() -> void:
	for door in _doors:
		if is_instance_valid(door):
			door.queue_free()
	_doors.clear()


## Pone cada puerta en su estado: cerradas durante el combate; la del jefe bloqueada sin las 5 llaves.
func _refresh_door_states() -> void:
	for door in _doors:
		if not is_instance_valid(door):
			continue
		if door.is_boss_door:
			door.extra_text = "%d/%d" % [keys, KEYS_REQUIRED]
			if _encounter_active:
				door.set_state(Door.State.CLOSED)
			elif keys >= KEYS_REQUIRED:
				door.set_state(Door.State.OPEN)
			else:
				door.set_state(Door.State.LOCKED)
		else:
			door.set_state(Door.State.CLOSED if _encounter_active else Door.State.OPEN)


func _on_door_touched(door: Door) -> void:
	if _transitioning or _boss_started or _encounter_active:
		return
	if door.is_boss_door:
		if keys >= KEYS_REQUIRED:
			_begin_boss()
		else:
			var missing: int = KEYS_REQUIRED - keys
			_hud.show_message("Puerta bloqueada: faltan %d pedazo%s de llave (%d/%d)" % [missing, "" if missing == 1 else "s", keys, KEYS_REQUIRED], Color(1.0, 0.45, 0.3))
		return
	if door.state == Door.State.OPEN:
		_travel(door)


## Cruza una puerta: fundido a negro, cambio de sala y fundido de vuelta.
func _travel(door: Door) -> void:
	_transitioning = true
	var target_id: int = door.target_id
	var direction: Vector2i = door.direction
	_player.set_physics_process(false)
	_player.velocity = Vector2.ZERO
	await _fade(1.0)
	if not is_inside_tree():
		return
	await _enter_room(target_id, direction)
	await _fade(0.0)
	if is_instance_valid(_player) and _player.health > 0:
		_player.set_physics_process(true)
	_transitioning = false


func _fade(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", alpha, FADE_SECONDS)
	await tween.finished


## Con las 5 llaves: se cruza la puerta de la Portería de la Calle 26 y empieza el jefe.
func _begin_boss() -> void:
	_boss_started = true
	_free_doors()
	_hud.enter_boss_mode()
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_wave_panel"):
		hud.set_wave_panel("SALIDA", "¡TANQUETA!")
	if _boss != null:
		_boss.start_boss_fight()
	else:
		push_warning("CampusRun: no hay BossEncounter asignado en GameFlow")


# ------------------------------------------------------------------ jugador

func _place_player(came_through: Vector2i) -> void:
	var area: Rect2 = _wave_manager.arena_rect
	var pos: Vector2 = area.get_center()
	if came_through != Vector2i.ZERO:
		# se entra por la pared contraria a la puerta que se cruzó
		pos = area.get_center() - Vector2(came_through) * (area.size * 0.5 - Vector2(DOOR_INSET, DOOR_INSET))
	_player.global_position = _free_spot_near(pos)
	_player.velocity = Vector2.ZERO
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()


## Punto libre (sin paredes) lo más cerca posible de wanted, dentro del suelo de la sala.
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


# ------------------------------------------------------------------ recompensas y llaves

## Pone en el suelo lo que falte por recoger en la sala.
## Cada sala da UNA sola recompensa: dash O arma (nunca las dos a la vez). El pedazo de llave es
## independiente (es un objetivo, no botín) y puede aparecer junto a la recompensa.
func _spawn_pending_items(room: RoomData) -> void:
	var center: Vector2 = _wave_manager.arena_rect.get_center()
	var has_key: bool = room.tiene_pedazo_llave and not room.pedazo_recogido
	# ¿Esta llamada va a dejar una recompensa (dash o arma) en el suelo? Sirve para separar la
	# recompensa del pedazo de llave y que no se solapen; al re-entrar a una sala ya cobrada
	# (recompensa_pendiente=false) solo puede quedar la llave, que entonces se centra.
	# _clear_transient() ya borró en la entrada cualquier ItemPickup que hubiera quedado tirado,
	# así que re-entrar a una sala con recompensa pendiente vuelve a poner UNA sola recompensa
	# (nunca se acumulan dos); si ya se recogió, recompensa_pendiente es false y no se repone.
	var reward_spawned: bool = room.recompensa_pendiente
	if room.recompensa_pendiente:
		# La recompensa de la sala y, si la hay, el pedazo de llave se separan para que no se solapen.
		var reward_offset := Vector2(-120.0, 0.0) if has_key else Vector2.ZERO
		# La recompensa se decide UNA vez y se guarda en la sala (recompensa_arma / recompensa_habilidad):
		# si el jugador sale sin recogerla, al volver sigue ahí tal cual (el mismo objeto).
		# Solo se vuelve a sortear si ya no tiene sentido (por ejemplo, ya consiguió esa arma en otra sala).
		_validate_saved_reward(room)
		if room.recompensa_arma == null and room.recompensa_habilidad == null:
			var ability_reward: AbilityData = _ability_reward()
			if ability_reward != null:
				room.recompensa_habilidad = ability_reward
			else:
				room.recompensa_arma = ItemDrop.pick_reward_weapon(_player)
		var spot: Vector2 = _free_spot_near(center + reward_offset)
		if room.recompensa_habilidad != null:
			_spawn_ability_reward(room, spot, room.recompensa_habilidad)
		elif room.recompensa_arma != null:
			_spawn_weapon_reward(room, spot, room.recompensa_arma)
		else:
			room.recompensa_pendiente = false   # no queda nada que ofrecer (ya tiene todas las armas)
	if has_key:
		var key_offset := Vector2(120.0, 0.0) if reward_spawned else Vector2.ZERO
		_spawn_key_piece(room, _free_spot_near(center + key_offset))


## El dash es la recompensa de la sala cuando estamos dentro de las primeras DASH_ROOMS salas
## limpiadas y el jugador todavía no lo tiene. Si no, la recompensa es el arma.
## Se llama tras incrementar _rooms_cleared, así que la primera sala limpiada cuenta como 1.
func _should_offer_dash() -> bool:
	return _rooms_cleared <= DASH_ROOMS and _player.ability != ItemDrop.DROP_DASH


## Habilidad que da como recompensa la sala que se acaba de limpiar (null = la recompensa es un arma).
##   - Salas 1 a DASH_ROOMS: el dash (si todavía no lo llevas).
##   - Luego, cada ABILITY_EVERY salas (4.ª, 7.ª, 10.ª...): la habilidad que NO llevas puesta.
## Ya no caen de los enemigos: las habilidades son recompensas de sala.
func _ability_reward() -> AbilityData:
	if _should_offer_dash():
		return ItemDrop.DROP_DASH
	if _rooms_cleared > DASH_ROOMS and (_rooms_cleared - DASH_ROOMS - 1) % ABILITY_EVERY == 0:
		return ItemDrop.DROP_PLANTITA if _player.ability != ItemDrop.DROP_PLANTITA else ItemDrop.DROP_DASH
	return null


## Las habilidades (dash, Plantita) no caen de los enemigos: solo aparecen como recompensa única de la
## sala (ver _ability_reward). Construye y coloca el ItemPickup de la habilidad y conecta picked_up a
## _on_reward_picked para marcar la recompensa de la sala como entregada SOLO al recogerlo
## (igual que el arma): así el dash nunca se pierde si el jugador sale sin recogerlo.
func _spawn_ability_reward(room: RoomData, pos: Vector2, ability: AbilityData) -> void:
	var item := ItemPickup.new()
	item.kind = ItemPickup.Kind.ABILITY
	item.ability = ability
	item.picked_up.connect(_on_reward_picked.bind(room))
	item.add_child(RewardGlow.new())
	ItemPickup.register(item)
	item.position = (_main as Node2D).to_local(pos)
	_main.add_child.call_deferred(item)


## Descarta la recompensa guardada de la sala si el jugador ya la tiene (así no se ofrece algo inútil).
func _validate_saved_reward(room: RoomData) -> void:
	if room.recompensa_arma != null and _player.inventory.contains(room.recompensa_arma):
		room.recompensa_arma = null
	if room.recompensa_habilidad != null and _player.ability == room.recompensa_habilidad:
		room.recompensa_habilidad = null


func _spawn_weapon_reward(room: RoomData, pos: Vector2, weapon: WeaponData) -> void:
	var item := ItemPickup.new()
	item.kind = ItemPickup.Kind.WEAPON
	item.weapon = weapon
	# Una de cada arma como máximo: si el jugador ya las tiene todas, pick_reward_weapon
	# devuelve null (arriba) y no se genera arma. No se marca allow_duplicate para no repetir.
	item.picked_up.connect(_on_reward_picked.bind(room))
	item.add_child(RewardGlow.new())
	ItemPickup.register(item)
	item.position = (_main as Node2D).to_local(pos)
	_main.add_child.call_deferred(item)


## Marca la recompensa de la sala como entregada al recogerla. Sirve tanto para el arma como para
## el dash (ambos conectan picked_up aquí): hasta que el jugador no recoja la recompensa, la sala
## queda pendiente y la vuelve a ofrecer al re-entrar, así que nunca se pierde.
func _on_reward_picked(item: ItemPickup, room: RoomData) -> void:
	room.recompensa_pendiente = false
	room.recompensa_arma = null
	room.recompensa_habilidad = null
	if item.weapon != null:
		_hud.show_message("¡ARMA: %s!" % item.weapon.weapon_name.to_upper(), Color(0.9, 0.9, 0.5))
	elif item.ability == ItemDrop.DROP_DASH:
		_hud.show_message("¡DASH! (Shift para esquivar)", Color(0.6, 0.85, 1.0))
	elif item.ability == ItemDrop.DROP_PLANTITA:
		_hud.show_message("¡PLANTITA! (Shift para activar la cámara lenta)", Color(0.45, 1.0, 0.5))


func _spawn_key_piece(room: RoomData, pos: Vector2) -> void:
	var piece := KeyPiece.new()
	# Cada sala de llave trae un snack distinto (0..4); si por lo que sea no se asignó, usa el
	# contador de llaves recogidas para que igual salgan variados.
	piece.snack_index = room.snack_index if room.snack_index >= 0 else (keys % KeyPiece.SNACK_TEXTURES.size())
	piece.collected.connect(_on_key_collected.bind(room))
	piece.position = (_main as Node2D).to_local(pos)
	_main.add_child.call_deferred(piece)


func _on_key_collected(piece: KeyPiece, room: RoomData) -> void:
	if room.pedazo_recogido:
		return
	room.pedazo_recogido = true
	keys += 1
	# Registra CUÁL snack se recogió (su snack_index) para que el HUD ilumine ese icono y no otro.
	if not collected_snacks.has(piece.snack_index):
		collected_snacks.append(piece.snack_index)
	_hud.mark_snack(piece.snack_index)
	_refresh_door_states()
	key_collected.emit(keys)
	# Nombre de la provisión recogida (alineado con KeyPiece.SNACK_TEXTURES por snack_index).
	var idx: int = clampi(piece.snack_index, 0, KeyPiece.SNACK_NAMES.size() - 1)
	var nombre: String = KeyPiece.SNACK_NAMES[idx]
	_hud.refresh()
	if keys >= KEYS_REQUIRED:
		# Último snack: el personaje dice su frase (diálogo estilo Undertale) y luego se avisa
		# que ya puede ir a la Salida. Edita los textos aquí.
		var done_box := DialogBox.play(self, [
			"¡Uff, severa moncha!",
			"Ya me voy a la casa.",
		])
		await done_box.finished
		if not is_inside_tree():
			return
		_hud.show_message("¡CONSEGUISTE %s! (%d/%d) Ve a la Salida" % [nombre, keys, KEYS_REQUIRED], Color(1.0, 0.85, 0.3))
	else:
		_hud.show_message("¡CONSEGUISTE %s! (%d/%d)" % [nombre, keys, KEYS_REQUIRED], Color(1.0, 0.85, 0.3))


## Salas limpiadas / total de salas de combate, para el panel del HUD.
func _update_progress() -> void:
	var total: int = 0
	var cleared: int = 0
	for id in graph.node_ids():
		var room: RoomData = graph.get_payload(id)
		if room.tipo_sala == RoomData.Tipo.COMBATE or room.tipo_sala == RoomData.Tipo.LLAVE:
			total += 1
			if room.limpiada:
				cleared += 1
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_wave_panel"):
		hud.set_wave_panel("SALAS", "%d / %d" % [cleared, total])


## Aro dorado que late bajo el arma de recompensa.
class RewardGlow extends Node2D:
	var _time: float = 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
		draw_circle(Vector2.ZERO, 70.0 + 8.0 * pulse, Color(1.0, 0.85, 0.3, 0.12 + 0.1 * pulse))
		draw_arc(Vector2.ZERO, 70.0 + 8.0 * pulse, 0.0, TAU, 40, Color(1.0, 0.85, 0.3, 0.8), 3.0)
