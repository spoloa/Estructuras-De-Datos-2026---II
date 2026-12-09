class_name TankBoss
extends CharacterBody2D
## Jefe final: la tanqueta del ESIRF.
##
## FASE 1 (blindada): la tanqueta no hace nada y no recibe daño. Por la puerta trasera salen
##   escuadrones de agentes (con escudo y con lanzagás). Hay que derrotarlos a todos.
## FASE 2 (expuesta): se activan los cañones de agua del techo y la tanqueta ataca con chorros
##   (barrido, seguimiento, cruzado) y, cuando está enfurecida (poca vida), embiste.
## FASE 3 (aérea): cuando la tanqueta llega a 0 de vida en la fase 2 NO termina el combate:
##   se retira (sin emitir defeated) y entra el HelicopterBoss (tigre militar frentón en un
##   helicóptero). La VICTORIA real (defeated) solo se emite cuando ese jefe aéreo muere.
##
## Quien la maneja es BossEncounter: llama a setup() y luego a start().
##
## DECISIÓN (fase 3): el jefe aéreo lo instancia y encadena ESTA tanqueta (no BossEncounter), con
## un preload de scenes/boss/HelicopterBoss.tscn, para no tener que tocar la escena ni añadir un
## @export. La tanqueta reenvía las señales del jefe aéreo (health_changed/defeated) como propias
## para que la BossHealthBar ya enlazada a la tanqueta siga funcionando sin recablear nada.
const HELICOPTER_SCENE: PackedScene = preload("res://scenes/boss/HelicopterBoss.tscn")

signal armor_progress(cleared: int, total: int)
signal health_changed(current: int, maximum: int)
signal phase_changed(phase: int)
signal enraged
## Se emite cuando muere un agente de la tanqueta (type = "shooter" para el puntaje).
signal agent_defeated(type: String)
signal defeated

## Vida de la fase 2 (300 -> 420 -> 650 -> 860: jefe bastante más duro pero aún vencible con hasta
## 10 vidas, i-frames y armas nivel 5). Frente dificultad: 650 -> 860 (la fase 2 estaba muy fácil).
@export var max_health: int = 860
@export var agent_shield_scene: PackedScene
@export var agent_gas_scene: PackedScene

## Escuadrones de la fase 1: cuántos agentes de cada tipo salen en cada uno. Edita a gusto.
## Frente dificultad: más agentes por escuadrón (antes 4/3, 5/4, 6/5, 7/6) para que la fase 1 sea
## más dura: ahora 5/4, 6/5, 7/6, 8/7 (de 26 agentes totales a 38).
const SQUADS: Array[Dictionary] = [
	{"shield": 5, "gas": 4},
	{"shield": 6, "gas": 5},
	{"shield": 7, "gas": 6},
	{"shield": 8, "gas": 7},
]
## Segundos entre un agente y el siguiente al salir de la puerta.
const AGENT_INTERVAL: float = 0.7
## Descanso (s) entre escuadrones. Frente dificultad: menos respiro (antes 2.0 -> 1.2).
const SQUAD_BREAK: float = 1.2

## Tamaño de un "píxel" del dibujo en pantalla (el sprite de la tanqueta es de 128x80 px).
const PIXEL: float = 4.0
const CANNON_POS: Array[Vector2] = [Vector2(-144.0, -100.0), Vector2(144.0, -112.0)]
const NOZZLE_DISTANCE: float = 100.0
const HATCH_EXIT := Vector2(262.0, 96.0)
const DRIVE_SPEED: float = 175.0
const CHARGE_SPEED: float = 640.0
## Velocidad lenta con la que la tanqueta recorre el mapa mientras ataca con los chorros.
const ROAM_SPEED: float = 70.0
## Mitad del tamaño del sprite completo (128x80 px a escala 4): toda esta área daña al embestir.
const SPRITE_HALF := Vector2(256.0, 160.0)
## Probabilidad de encadenar ataques: chorros -> embestida y embestida -> chorros.
const COMBO_JETS_TO_CHARGE: float = 0.45
const COMBO_JETS_TO_CHARGE_ENRAGED: float = 0.7
const COMBO_CHARGE_TO_JETS: float = 0.6
const BODY_HALF := Vector2(235.0, 107.0)   # mitad del tamaño del cuerpo (para ariete y chispas)

enum State { IDLE, DRIVE, TELEGRAPH, FIRE, RECOVER, CHARGE_TELE, CHARGE, STUN, DEAD }
enum Pattern { SWEEP, TRACK, CROSS, CHARGE }

var phase: int = 1
var health: int = 0
var enraged_mode: bool = false

var _arena: Rect2 = Rect2(-1200, -700, 2400, 1400)
var _player: Player = null
var _state: State = State.IDLE
var _state_time: float = 0.0
var _halted: bool = false
var _dead: bool = false
var _vulnerable: bool = false
var _agents: Array = []
## Sube cada vez que se salta la fase de los agentes (truco "tanqueta").
var _skip_id: int = 0
var _total_agents: int = 0
var _cleared_agents: int = 0
var _jets: Array[WaterJet] = []
var _pattern: Pattern = Pattern.SWEEP
var _aim_from: Array[float] = [0.0, 0.0]
var _aim_to: Array[float] = [0.0, 0.0]
var _drive_target: Vector2 = Vector2.ZERO
var _charge_dir: Vector2 = Vector2.RIGHT
var _charge_hit: bool = false
var _charge_hit_time: float = 0.0
var _roam_target: Vector2 = Vector2.ZERO
var _quick_charge: bool = false   # embestida encadenada: aviso más corto
var _contact_cooldown: float = 0.0
var _last_ping_msec: int = 0
var _time: float = 0.0
var _sirens: Sirens
var _steam: CPUParticles2D
## Jefe aéreo de la fase 3 (se instancia al caer la tanqueta en la fase 2). null hasta entonces.
var _boss3: HelicopterBoss = null

@onready var body: AnimatedSprite2D = $Body
@onready var hatch: AnimatedSprite2D = $Hatch
@onready var cannons: Array[Node2D] = [$CannonFront, $CannonRear]


func _ready() -> void:
	EnemyBody.link_player(self)   # el jugador no puede empujar a la tanqueta
	add_to_group("boss")
	body.sprite_frames = EsirfSprites.tank()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.play(&"idle")
	hatch.sprite_frames = EsirfSprites.hatch()
	hatch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hatch.play(&"closed")
	for i in cannons.size():
		cannons[i].position = CANNON_POS[i]
		cannons[i].visible = false          # en la fase 1 los cañones están guardados
		cannons[i].scale = Vector2.ZERO
		var jet := WaterJet.new()
		jet.damage = 3          # frente dificultad: los chorros pegan 3 (antes 2)
		jet.hit_interval = 0.4  # frente dificultad: y golpean más seguido (antes 0.5)
		add_child(jet)
		jet.z_index = 6
		_jets.append(jet)
	_sirens = Sirens.new()
	_sirens.position = Vector2((44.0 - 64.0) * PIXEL, (15.5 - 40.0) * PIXEL)
	_sirens.z_index = 5
	add_child(_sirens)
	_steam = _make_steam()
	add_child(_steam)
	health = max_health


## Le dice a la tanqueta dónde está la arena y quién es el jugador.
func setup(arena_rect: Rect2, player: Player) -> void:
	_arena = arena_rect
	_player = player


## Empieza el combate (fase 1).
func start() -> void:
	_run_phase_one()


## Detiene todo (el jugador murió o terminó la partida). Si ya está en la fase 3, también detiene
## el jefe aéreo (para su oleada y lo congela).
func halt() -> void:
	_halted = true
	_set_jets_off()
	velocity = Vector2.ZERO
	set_physics_process(false)
	if _boss3 != null and is_instance_valid(_boss3):
		_boss3.halt()


# ------------------------------------------------------------------ FASE 1

func _run_phase_one() -> void:
	_total_agents = 0
	for squad in SQUADS:
		_total_agents += int(squad.get("shield", 0)) + int(squad.get("gas", 0))
	armor_progress.emit(0, _total_agents)
	phase_changed.emit(1)
	if not await _wait(1.6):
		return
	for i in SQUADS.size():
		var roles: Array[int] = []
		for r in int(SQUADS[i].get("shield", 0)):
			roles.append(EsirfAgent.Role.SHIELD)
		for r in int(SQUADS[i].get("gas", 0)):
			roles.append(EsirfAgent.Role.GAS)
		roles.shuffle()
		hatch.play(&"open")
		AudioManager.play("click", -4.0, 0.0, 0.6)
		if not await _wait(0.7):
			return
		for role in roles:
			_spawn_agent(role)
			if not await _wait(AGENT_INTERVAL):
				return
		hatch.play(&"close")
		# se espera a que no quede ningún agente vivo de este escuadrón
		while not _agents.is_empty():
			if not await _wait(0.25):
				return
		if i < SQUADS.size() - 1:
			if not await _wait(SQUAD_BREAK):
				return
	_start_phase_two()


func _spawn_agent(role: int) -> void:
	var scene: PackedScene = agent_shield_scene if role == EsirfAgent.Role.SHIELD else agent_gas_scene
	if scene == null:
		push_warning("TankBoss: falta asignar las escenas de agente")
		return
	var agent: EsirfAgent = scene.instantiate() as EsirfAgent
	get_parent().add_child(agent)
	# sale desde dentro de la puerta y camina hasta la salida
	var door: Vector2 = global_position + Vector2((116.0 - 64.0) * PIXEL, (35.0 - 40.0) * PIXEL)
	agent.global_position = door
	agent.player = _player
	agent.modulate.a = 0.0
	agent.set_physics_process(false)
	var tween := agent.create_tween().set_parallel(true)
	tween.tween_property(agent, "global_position", global_position + HATCH_EXIT + Vector2(randf_range(-20.0, 40.0), randf_range(-30.0, 30.0)), 0.55)
	tween.tween_property(agent, "modulate:a", 1.0, 0.25)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(agent):
			agent.set_physics_process(true))
	_agents.append(agent)
	agent.died.connect(_on_agent_died.bind(agent))
	GameFeel.burst(door, Color(1.0, 0.85, 0.5), 8, 140.0, 5.0)


func _on_agent_died(agent: Node) -> void:
	_agents.erase(agent)
	_cleared_agents += 1
	agent_defeated.emit("shooter")
	armor_progress.emit(_cleared_agents, _total_agents)


# ------------------------------------------------------------------ FASE 2

## Truco: se salta la fase de los agentes y pasa directo a la tanqueta (fase 2). Solo sirve en la
## fase 1 (el guard `phase != 1` lo impide en cualquier otra fase). NO puede saltar la fase 3:
## la fase 3 solo se alcanza derrotando a la tanqueta en la fase 2 (ver _start_phase_three), nunca
## por este truco.
func skip_to_phase_two() -> bool:
	if _dead or _halted or phase != 1:
		return false
	_skip_id += 1
	for agent in _agents:
		if is_instance_valid(agent):
			agent.queue_free()
	_agents.clear()
	hatch.play(&"closed")
	_cleared_agents = _total_agents
	armor_progress.emit(_total_agents, _total_agents)
	_start_phase_two()
	return true


func _start_phase_two() -> void:
	if _dead or _halted:
		return
	phase = 2
	phase_changed.emit(2)
	AudioManager.play("wave_start", -2.0, 0.0, 0.6)
	_sirens.fast = true
	# la tanqueta tiembla mientras se "activa"
	GameFeel.shake(10.0, 1.4)
	var shake := create_tween()
	for i in 14:
		shake.tween_property(body, "position", Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0)), 0.07)
	shake.tween_property(body, "position", Vector2.ZERO, 0.08)
	GameFeel.flash(body, Color(2.5, 1.2, 1.2), 0.5)
	if not await _wait(1.5):
		return
	# los cañones salen del techo
	for c in cannons:
		c.visible = true
		var t := create_tween()
		t.tween_property(c, "scale", Vector2.ONE * PIXEL, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioManager.play("click", -2.0, 0.0, 0.5)
	if not await _wait(0.9):
		return
	health = max_health
	health_changed.emit(health, max_health)
	_vulnerable = true
	_go_drive()


func _physics_process(delta: float) -> void:
	_time += delta
	_state_time += delta
	_contact_cooldown = maxf(0.0, _contact_cooldown - delta)
	if _player == null or _dead:
		return
	body.position.y = sin(_time * 5.0) * 1.5 if _state != State.STUN else body.position.y
	match _state:
		State.DRIVE:
			_tick_drive(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.FIRE:
			_tick_fire(delta)
		State.RECOVER:
			_tick_recover()
		State.CHARGE_TELE:
			_tick_charge_tele(delta)
		State.CHARGE:
			_tick_charge(delta)
		State.STUN:
			_tick_stun()
		_:
			velocity = Vector2.ZERO
	if phase == 2:
		_check_contact()


func _set_state(s: State) -> void:
	_state = s
	_state_time = 0.0


## Reposicionarse: la tanqueta conduce a un punto de la zona alta de la arena.
func _go_drive() -> void:
	var margin: float = 430.0
	var x: float = randf_range(_arena.position.x + margin, _arena.end.x - margin)
	var y: float = randf_range(_arena.position.y + 230.0, _arena.end.y - 230.0)   # todo el mapa
	_drive_target = Vector2(x, y)
	_set_state(State.DRIVE)
	body.play(&"drive")


func _tick_drive(_delta: float) -> void:
	var to_target: Vector2 = _drive_target - global_position
	if to_target.length() < 30.0 or _state_time > 3.2:
		velocity = Vector2.ZERO
		body.play(&"idle")
		_begin_attack()
		return
	velocity = to_target.normalized() * DRIVE_SPEED
	move_and_slide()


## Al enfurecerse, la tanqueta deja lo que estaba haciendo y embiste de inmediato hacia el jugador.
func _charge_on_enrage() -> void:
	if _dead or health <= 0:
		return
	if _state == State.CHARGE_TELE or _state == State.CHARGE or _state == State.STUN:
		return   # ya está embistiendo o aturdida: no se interrumpe
	_set_jets_off()
	_pattern = Pattern.CHARGE
	_set_state(State.CHARGE_TELE)
	AudioManager.play("wave_start", -6.0, 0.0, 0.5)


func _begin_attack() -> void:
	# CROSS = chorro doble (dos cañones). Ahora también sale antes de enfurecerse y es de los más frecuentes.
	var options: Array[int] = [Pattern.SWEEP, Pattern.SWEEP, Pattern.TRACK, Pattern.TRACK, Pattern.CROSS, Pattern.CROSS,
			Pattern.CHARGE, Pattern.CHARGE]   # la embestida también sale antes de enfurecerse
	if enraged_mode:
		# cada Pattern.CHARGE de esta lista es una "ficha" más: más fichas = embiste más seguido
		options += [Pattern.CHARGE, Pattern.CHARGE, Pattern.CHARGE, Pattern.CHARGE, Pattern.CHARGE]
	_pattern = options[randi() % options.size()] as Pattern
	match _pattern:
		Pattern.CHARGE:
			_set_state(State.CHARGE_TELE)
			AudioManager.play("wave_start", -6.0, 0.0, 0.5)
		_:
			_aim_setup()
			_set_state(State.TELEGRAPH)


func _angle_to_player(cannon_index: int) -> float:
	var origin: Vector2 = global_position + CANNON_POS[cannon_index]
	return (_player.global_position - origin).angle()


## Prepara hacia dónde va a apuntar cada cañón al empezar el ataque.
func _aim_setup() -> void:
	var half: float = deg_to_rad(62.0)
	var sign_: float = 1.0 if randf() < 0.5 else -1.0
	var used: Array[int] = []
	if _pattern == Pattern.CROSS or (enraged_mode and _pattern == Pattern.TRACK):
		used.append(0)
		used.append(1)
	else:
		used.append(randi() % 2)
	for i in 2:
		_jets[i].active = false
		_jets[i].telegraph = false
		_jets[i].show_fan = false
	for i in used:
		var a: float = _angle_to_player(i)
		match _pattern:
			Pattern.SWEEP:
				_aim_from[i] = a - half * sign_
				_aim_to[i] = a + half * sign_
			Pattern.CROSS:
				var s: float = sign_ if i == 0 else -sign_
				_aim_from[i] = a - half * s
				_aim_to[i] = a + half * s
			_:
				_aim_from[i] = a
				_aim_to[i] = a
		_jets[i].telegraph = true
		_jets[i].show_fan = _pattern != Pattern.TRACK
		_jets[i].fan_from = _aim_from[i]
		_jets[i].fan_to = _aim_to[i]
		_point_cannon(i, _aim_from[i])


func _used_cannons() -> Array[int]:
	var out: Array[int] = []
	for i in 2:
		if _jets[i].telegraph or _jets[i].active:
			out.append(i)
	return out


func _point_cannon(i: int, angle: float) -> void:
	cannons[i].rotation = angle
	_jets[i].position = CANNON_POS[i] + Vector2.RIGHT.rotated(angle) * NOZZLE_DISTANCE
	_jets[i].rotation = angle


## Segundos antes de disparar en que el chorro teledirigido deja de seguir al jugador (delay para esquivar).
const TRACK_LOCK_TIME: float = 0.45
## Velocidad (grados/s) con la que el chorro teledirigido sigue al jugador mientras dispara (antes 70 / 95).
const TRACK_RATE_NORMAL: float = 38.0
const TRACK_RATE_ENRAGED: float = 52.0


func _telegraph_time() -> float:
	# frente dificultad: aviso más corto (antes 0.6 / 0.85) para que dispare más seguido, pero sigue
	# dando margen para esquivar (se mantiene el extra de TRACK).
	var t: float = 0.5 if enraged_mode else 0.7
	return t + (0.35 if _pattern == Pattern.TRACK else 0.0)


func _tick_telegraph(delta: float) -> void:
	_roam()
	for i in _used_cannons():
		if _pattern == Pattern.TRACK:
			# durante el aviso el cañón se coloca sobre el jugador, pero se BLOQUEA los últimos
			# TRACK_LOCK_TIME segundos: así hay tiempo de moverse y el chorro falla.
			if _state_time < _telegraph_time() - TRACK_LOCK_TIME:
				_point_cannon(i, rotate_toward(cannons[i].rotation, _angle_to_player(i), deg_to_rad(240.0) * delta))
		else:
			# y para los barridos gira hacia el inicio del recorrido
			_point_cannon(i, rotate_toward(cannons[i].rotation, _aim_from[i], deg_to_rad(320.0) * delta))
	if _state_time >= _telegraph_time():
		for i in _used_cannons():
			_jets[i].telegraph = false
			_jets[i].active = true
		AudioManager.play("swing", -2.0, 0.0, 0.5)
		GameFeel.shake(4.0, 0.3)
		_set_state(State.FIRE)


func _fire_duration() -> float:
	return 2.6 if _pattern == Pattern.TRACK else 2.2


func _tick_fire(delta: float) -> void:
	_roam()
	var dur: float = _fire_duration()
	for i in _used_cannons():
		if _pattern == Pattern.TRACK:
			var rate: float = deg_to_rad(TRACK_RATE_ENRAGED if enraged_mode else TRACK_RATE_NORMAL)
			_point_cannon(i, rotate_toward(cannons[i].rotation, _angle_to_player(i), rate * delta))
		else:
			var k: float = clampf(_state_time / dur, 0.0, 1.0)
			_point_cannon(i, lerp_angle(_aim_from[i], _aim_to[i], k))
	if _state_time >= dur:
		_set_jets_off()
		# COMBO: tras los chorros, a veces embiste de inmediato (aviso corto)
		var chance: float = COMBO_JETS_TO_CHARGE_ENRAGED if enraged_mode else COMBO_JETS_TO_CHARGE
		if randf() < chance:
			_pattern = Pattern.CHARGE
			_quick_charge = true
			AudioManager.play("wave_start", -6.0, 0.0, 0.5)
			_set_state(State.CHARGE_TELE)
		else:
			_set_state(State.RECOVER)


func _tick_recover() -> void:
	_roam()
	var wait: float = 0.35 if enraged_mode else 0.65   # frente dificultad: recuperación más corta (antes 0.5 / 0.9): ataca más seguido
	if _state_time >= wait:
		_go_drive()


## Recorrido lento por todo el mapa mientras ataca: elige un punto al azar y avanza hacia él.
func _roam() -> void:
	if _roam_target == Vector2.ZERO or global_position.distance_to(_roam_target) < 40.0:
		_roam_target = Vector2(
			randf_range(_arena.position.x + 430.0, _arena.end.x - 430.0),
			randf_range(_arena.position.y + 230.0, _arena.end.y - 230.0))
	velocity = (_roam_target - global_position).normalized() * ROAM_SPEED
	move_and_slide()


func _set_jets_off() -> void:
	for j in _jets:
		j.active = false
		j.telegraph = false
		j.show_fan = false


# ---- embestida

func _tick_charge_tele(delta: float) -> void:
	velocity = Vector2.ZERO
	# la tanqueta se sacude y se marca la trayectoria hasta que arranca
	body.position.x = sin(_time * 70.0) * 3.0
	_charge_dir = (_player.global_position - global_position).normalized()
	queue_redraw()
	if _state_time >= (0.6 if _quick_charge else 0.95):
		_quick_charge = false
		body.position.x = 0.0
		_charge_hit = false
		_charge_hit_time = 0.0
		body.play(&"drive")
		AudioManager.play("swing", 0.0, 0.0, 0.4)
		_set_state(State.CHARGE)


func _tick_charge(_delta: float) -> void:
	velocity = _charge_dir * CHARGE_SPEED
	move_and_slide()
	GameFeel.shake(3.0, 0.1)
	_charge_hit_time -= _delta
	# daña con TODA el área del sprite; si sigue encima, vuelve a pegar cada 0.7 s
	if _charge_hit_time <= 0.0 and _player_in_sprite_rect(0.0):
		_charge_hit_time = 0.7
		_player.take_damage(4)   # frente 4: embestida 3 -> 4
		_push_player(_charge_dir * 420.0)
	if _state_time >= 0.9 or get_slide_collision_count() > 0 and _state_time > 0.15:
		velocity = Vector2.ZERO
		body.play(&"idle")
		_steam.emitting = true
		GameFeel.shake(9.0, 0.35)
		AudioManager.play("explosion", -8.0, 0.0, 0.6)
		_set_state(State.STUN)


func _tick_stun() -> void:
	velocity = Vector2.ZERO
	if _state_time >= 1.4:   # frente 4: aturdimiento tras embestir más corto (antes 1.7): vuelve a atacar antes
		_steam.emitting = false
		# COMBO: tras embestir, a veces dispara chorros de inmediato
		if randf() < COMBO_CHARGE_TO_JETS:
			_pattern = [Pattern.SWEEP, Pattern.TRACK, Pattern.CROSS][randi() % 3] as Pattern
			_aim_setup()
			_set_state(State.TELEGRAPH)
		else:
			_go_drive()


func _draw() -> void:
	if _state == State.CHARGE_TELE:
		var pulse: float = 0.5 + 0.5 * sin(_time * 24.0)
		var end: Vector2 = _charge_dir * 900.0
		draw_line(Vector2.ZERO, end, Color(1.0, 0.25, 0.2, 0.25 + 0.25 * pulse), 150.0)
		var d: float = 200.0
		while d < 900.0:
			draw_rect(Rect2(_charge_dir * d - Vector2(12, 12), Vector2(24, 24)), Color(1.0, 0.4, 0.3, 0.8))
			d += 90.0


func _process(_delta: float) -> void:
	if _state == State.CHARGE_TELE or _state == State.CHARGE:
		queue_redraw()


# ---- contacto

func _player_in_body_rect(grow: float) -> bool:
	var rect := Rect2(global_position - BODY_HALF + Vector2(0, 8), BODY_HALF * 2.0).grow(grow)
	return rect.has_point(_player.global_position)


func _player_in_sprite_rect(grow: float) -> bool:
	var rect := Rect2(global_position - SPRITE_HALF, SPRITE_HALF * 2.0).grow(grow)
	return rect.has_point(_player.global_position)


func _check_contact() -> void:
	if _contact_cooldown > 0.0 or _state == State.CHARGE or _state == State.STUN or _player.health <= 0:
		return
	if _player_in_body_rect(34.0):
		_contact_cooldown = 1.1
		_player.take_damage(2)   # frente 4: contacto 1 -> 2 (es frecuente; sube con medida, cooldown 1.1 s intacto)
		var away: Vector2 = (_player.global_position - global_position).normalized()
		_push_player(away * 300.0)


func _push_player(impulse: Vector2) -> void:
	# Un empujón corto repartido en varios pasos (move_and_collide respeta las paredes).
	for i in 6:
		_player.move_and_collide(impulse * 0.016)


# ------------------------------------------------------------------ daño

# Contrato: toda clase golpeable por Bullet.gd debe declarar
# take_damage(amount: int, pierce_shield: bool = false). El jefe no usa
# pierce_shield (su invulnerabilidad es por fase, no un escudo perforable),
# pero acepta el parámetro opcional para que las balas no crasheen al golpearlo.
func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if _dead:
		return
	if not _vulnerable:
		_ping()
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	GameFeel.enemy_hit(body)
	if not enraged_mode and health <= max_health / 2:
		enraged_mode = true
		_sirens.fast = true
		enraged.emit()
		AudioManager.play("wave_start", -2.0, 0.0, 0.45)
		GameFeel.shake(10.0, 0.6)
		_charge_on_enrage()
	if health <= 0:
		# La tanqueta cae en la fase 2 -> NO termina el combate: pasa a la fase 3 (jefe aéreo).
		# El `defeated` del combate solo se emitirá cuando muera el jefe aéreo (señal reenviada).
		_start_phase_three()


## Fase 1: el blindaje rechaza los ataques (chispas y "clang").
func _ping() -> void:
	var near: Vector2 = Vector2(
		clampf(_player.global_position.x, global_position.x - BODY_HALF.x, global_position.x + BODY_HALF.x),
		clampf(_player.global_position.y, global_position.y - BODY_HALF.y, global_position.y + BODY_HALF.y)) if _player != null else global_position
	GameFeel.burst(near, Color(1.0, 0.9, 0.55), 5, 170.0, 4.0)
	var now: int = Time.get_ticks_msec()
	if now - _last_ping_msec > 120:
		_last_ping_msec = now
		AudioManager.play("hit", -10.0, 0.05, 2.2)


# ------------------------------------------------------------------ FASE 3 (jefe aéreo)

## La tanqueta cayó en la fase 2: en vez de terminar el combate, se retira (sin emitir defeated)
## y entra el HelicopterBoss. Reenviamos sus señales (health_changed/defeated) como propias para
## que la BossHealthBar ya enlazada a la tanqueta siga actualizándose con el jefe aéreo.
func _start_phase_three() -> void:
	if _dead or _halted or phase == 3:
		return
	phase = 3
	_retire_tank()
	# Instancia el jefe aéreo en el MISMO padre que la tanqueta (get_parent()).
	var boss3: HelicopterBoss = HELICOPTER_SCENE.instantiate() as HelicopterBoss
	get_parent().add_child(boss3)
	boss3.global_position = Vector2(_arena.get_center().x, _arena.position.y + _arena.size.y * 0.22)
	# Las escenas de refuerzos ya vienen asignadas en HelicopterBoss.tscn (FEAT-004): solo las
	# ponemos si estuvieran vacías, para no pisar la configuración de la escena.
	if boss3.tiger_scene == null:
		boss3.tiger_scene = preload("res://scenes/tiger.tscn")
	if boss3.bombombun_scene == null:
		boss3.bombombun_scene = preload("res://scenes/BonBonBum.tscn")
	# Reenvío de señales: la barra de vida sigue enlazada a la tanqueta, así que re-emitimos.
	boss3.health_changed.connect(func(current: int, maximum: int) -> void:
		health_changed.emit(current, maximum))
	boss3.defeated.connect(func() -> void:
		defeated.emit())   # victoria REAL del combate: solo al morir el jefe aéreo
	_boss3 = boss3
	# ORDEN IMPORTANTE para la barra: primero reenviamos la vida LLENA del jefe aéreo (start() emite
	# health_changed(max, max) -> la barra fija max_value y value con el máximo del jefe aéreo) y
	# LUEGO phase_changed(3) (pinta título/subtítulo de la fase 3 y deja la barra llena). Así la
	# barra muestra el máximo real del jefe aéreo, no el de la tanqueta.
	boss3.setup(_arena, _player)
	boss3.start()
	phase_changed.emit(3)


## Retira la tanqueta al pasar a la fase 3: apaga chorros, esconde cuerpo/cañones, deja de ser
## vulnerable (las balas perdidas rebotan sin efecto) y detiene su máquina de estados y el contacto.
## Un pequeño humo/flash de "se retira", pero NO emite defeated (la victoria la decide el jefe aéreo).
func _retire_tank() -> void:
	_vulnerable = false
	_state = State.DEAD   # frena _physics_process (match cae al default: velocity = 0) y el contacto
	_set_jets_off()
	velocity = Vector2.ZERO
	_sirens.fast = false
	_sirens.visible = false
	for agent in _agents:
		if is_instance_valid(agent):
			agent.queue_free()
	_agents.clear()
	for cloud in get_tree().get_nodes_in_group("gas_cloud"):
		cloud.queue_free()
	# Humo + chispazo de retirada y se desvanece (queda oculta, sin emitir defeated).
	_steam.emitting = true
	GameFeel.flash(body, Color(2.5, 1.5, 1.0), 0.2)
	GameFeel.shake(8.0, 0.4)
	AudioManager.play("explosion", -8.0, 0.1, 0.9)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(self, "modulate:a", 0.0, 0.8)
	fade.tween_property(body, "scale", Vector2(0.9, 0.85), 0.8)
	fade.chain().tween_callback(func() -> void:
		visible = false
		_steam.emitting = false)


# ------------------------------------------------------------------ utilidades

## Espera 'seconds' (se pausa con el juego). Devuelve false si el combate ya terminó o se detuvo.
func _wait(seconds: float) -> bool:
	var id_at_start: int = _skip_id
	await get_tree().create_timer(seconds, false).timeout
	# si se saltó la fase 1 (truco), las esperas de esa fase se cancelan
	return is_inside_tree() and not _dead and not _halted and id_at_start == _skip_id


func _make_steam() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.amount = 24
	p.lifetime = 1.1
	p.direction = Vector2.UP
	p.spread = 35.0
	p.gravity = Vector2(0, -60)
	p.initial_velocity_min = 70.0
	p.initial_velocity_max = 160.0
	p.scale_amount_min = 6.0
	p.scale_amount_max = 12.0
	p.color = Color(0.9, 0.92, 0.95, 0.6)
	p.position = Vector2(-150.0, -60.0)
	p.z_index = 6
	return p


## Luces de la sirena del techo (rojo/azul alternando; más rápido cuando está activa).
class Sirens extends Node2D:
	var fast: bool = false
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var rate: float = 9.0 if fast else 4.0
		var red_on: bool = sin(_t * rate) > 0.0
		var colors: Array[Color] = [Color(1.0, 0.15, 0.15), Color(0.2, 0.45, 1.0)]
		for i in 2:
			var on: bool = red_on if i == 0 else not red_on
			var c: Color = colors[i]
			var pos := Vector2((float(i) - 0.5) * 36.0, 0.0)
			draw_rect(Rect2(pos - Vector2(12, 8), Vector2(24, 16)), c if on else c.darkened(0.7))
			if on:
				draw_circle(pos, 38.0, Color(c.r, c.g, c.b, 0.22))
				draw_circle(pos, 22.0, Color(c.r, c.g, c.b, 0.28))
