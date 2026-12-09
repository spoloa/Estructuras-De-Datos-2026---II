class_name GameFlow
extends Node
## Controla cómo empieza y termina la partida y conecta los sistemas entre sí:
##   - Al empezar            -> reinicia puntaje y efectos, y pone la música del juego
##   - Mientras se juega     -> le pasa al puntaje los enemigos derrotados, las oleadas completadas
##                              y el daño recibido; avisa cuando sube el nivel del combo
##   - Si el jugador muere   -> guarda la partida en el ranking y muestra "GAME OVER"
##   - Si se completan las oleadas -> guarda la partida en el ranking y muestra "¡VICTORIA!"

## Nodo Player (lee las señales died y damaged).
@export var player: Player
## Nodo WaveManager (lee las señales de oleadas y enemigos).
@export var wave_manager: WaveManager
## Segundos de espera antes de mostrar la pantalla final (para ver la muerte/el último enemigo).
## Jefe final (opcional). Si se asigna, la victoria llega al destruirlo y no al acabar las oleadas.
@export var boss_encounter: BossEncounter
@export var end_delay: float = 1.2
@export var timeline: EventTimeline
## true = la partida se juega por habitaciones sobre el grafo del campus de la UNAL (CampusRun).
## false = flujo antiguo de 7 oleadas con rotación de mapas.
@export var use_campus_map: bool = true
## Cantidad de salas del mapa de la UNAL (se limita a 28-32).
@export_range(28, 32) var campus_nodes: int = 30
## Semilla del mapa (0 = distinto en cada partida). Sirve para repetir un mapa al probar.
@export var campus_seed: int = 0

const COLOR_COMBO: Color = Color(1.0, 0.55, 0.15)
## Segundos que dura la animación de muerte antes de mostrar "GAME OVER" (en la victoria se usa end_delay).
const DEATH_DELAY: float = 2.2

var _finished: bool = false
var _last_multiplier: float = 1.0


func _ready() -> void:
	if player == null or wave_manager == null:
		push_warning("GameFlow: falta asignar Player o WaveManager en el Inspector")
		return
	GameFeel.reset()
	if not use_campus_map:
		MapBlockers.setup(get_parent(), wave_manager)   # (en el mapa del campus lo hace RoomMap) solo se camina por el suelo del mapa (no por paredes ni edificios)
	if use_campus_map:
		_add_campus_run()
	else:
		_add_map_rotator()
	ScoreManager.start_run()
	AudioManager.play_playlist(AudioManager.GAME_PLAYLIST)
	wave_manager.enemy_killed.connect(ScoreManager.add_kill)
	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.wave_completed.connect(ScoreManager.add_wave_bonus)
	ScoreManager.combo_changed.connect(_on_combo_changed)
	player.damaged.connect(func(_amount: int) -> void: ScoreManager.on_player_hit())
	player.died.connect(_on_player_died)
	if boss_encounter != null:
		boss_encounter.enemy_killed.connect(ScoreManager.add_kill)
		boss_encounter.boss_defeated.connect(_on_victory)
		boss_encounter.started.connect(func() -> void: AudioManager.play_music("boss", 1.0))   # solo el jefe tiene su música
	else:
		wave_manager.all_waves_completed.connect(_on_victory)


## Al empezar la oleada el puntaje arranca su cronómetro de bonos.
## current_fast_time lo calcula WaveManager (segundos que tardan en salir todos los enemigos).
## Cambia de mapa cada cierto número de oleadas, con fundido a negro (ver MapRotator).
func _add_map_rotator() -> void:
	var rotator := MapRotator.new()
	rotator.name = "MapRotator"
	add_child(rotator)
	rotator.setup(get_parent(), wave_manager, player)


## Mapa de la UNAL por habitaciones (grafo): reemplaza a las oleadas y a MapRotator.
func _add_campus_run() -> void:
	var run := CampusRun.new()
	run.name = "CampusRun"
	add_child(run)
	run.setup(get_parent(), wave_manager, player, boss_encounter, campus_nodes, campus_seed)


func _on_wave_started(number: int) -> void:
	AudioManager.play("wave_banner", -2.0)   # suena junto al aviso "¡OLEADA n!" del HUD
	var fast_time: Variant = wave_manager.get("current_fast_time")
	ScoreManager.start_wave(number, float(fast_time) if fast_time != null else 0.0)


## Al subir de nivel de combo suena una nota más aguda y aparece un aviso sobre el jugador.
## (Es el único texto flotante del puntaje: los puntos de cada enemigo no se muestran.)
func _on_combo_changed(kills: int, multiplier: float) -> void:
	if multiplier > _last_multiplier and is_instance_valid(player):
		AudioManager.play("combo", 0.0, 0.0, multiplier / 1.5)
		ComboPopup.spawn(get_tree().current_scene, player.global_position + Vector2(0, -50), "¡COMBO x%s!" % ScoreManager.multiplier_text(multiplier), COLOR_COMBO, 34)
	_last_multiplier = multiplier if kills > 0 else 1.0


func _on_player_died() -> void:
	if _finished:
		return
	PlayerDeathEffect.play(player)
	# El mundo se congela mientras el personaje cae: los enemigos dejan de moverse y atacar.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		enemy.set_physics_process(false)
	_finish("GAME OVER", false)


func _on_victory() -> void:
	_finish("¡VICTORIA!", true)


## Guarda la partida y muestra la pantalla final una sola vez, aunque lleguen dos señales seguidas.
func _finish(title: String, victory: bool) -> void:
	if _finished:
		return
	_finished = true
	
	if timeline != null:
		timeline.stop()
		
	# Se guarda de inmediato (antes de la espera): si cierran el juego en ese momento no se pierde.
	var result: Dictionary = ScoreManager.submit(victory, PlayerProfile.nickname)
	ScreenManager.pause_enabled = false  # ya no tiene sentido pausar
	AudioManager.stop_music(1.0)
	if victory:
		AudioManager.play("victory")
	else:
		# La melodía de derrota entra después del efecto de muerte, para que no se pisen los sonidos.
		get_tree().create_timer(1.4, true, false, true).timeout.connect(func() -> void: AudioManager.play("defeat", -3.0))
	await get_tree().create_timer(end_delay if victory else DEATH_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	ScreenManager.push_screen(EndScreen.new(title, result))
