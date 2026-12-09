class_name BossEncounter
extends Node
## Dirige la pelea contra el jefe. Cuando se terminan las oleadas:
##   1. Muestra el mensaje 'intro_message' en pantalla.
##   2. Funde a negro, teletransporta al jugador a la arena del jefe y vuelve a mostrar el juego.
##   3. Aparece la tanqueta y su barra de vida.
##   4. Al destruir la tanqueta se emite boss_defeated (GameFlow muestra la victoria).

signal started
## Muere un agente de la tanqueta (type para el puntaje).
signal enemy_killed(type: String)
signal boss_defeated

@export var player: Player
@export var wave_manager: WaveManager
## Arena de la pelea (escena BossArena).
@export var arena: BossArena
@export var boss_scene: PackedScene
## Si es false NO se muestran los avisos sueltos del jefe (ni "¡JEFE: TANQUETA!",
## "¡LA TANQUETA SE ACTIVA!" ni "¡TANQUETA DESTRUIDA!"). Ponlo en true para volver a verlos.
@export var show_messages: bool = false
## MENSAJE QUE SE MUESTRA AL TERMINAR LAS OLEADAS. Escríbelo aquí (admite varias líneas).
@export_multiline var intro_message: String = "¿Creías que podías desafiar al Estado?\n\nPues bienvenido..."
## Segundos que el mensaje se queda en pantalla.
@export var message_seconds: float = 4.5
## Puntos extra por destruir la tanqueta.
@export var boss_points: int = 5000

const GOLD := Color(0.85, 0.68, 0.30)
const CREAM := Color(0.95, 0.90, 0.75)

var boss: TankBoss = null
var _running: bool = false
var _layer: CanvasLayer
var _black: ColorRect
var _banner: Label
var _banner_tween: Tween


func _ready() -> void:
	if wave_manager == null or player == null or arena == null or boss_scene == null:
		push_warning("BossEncounter: falta asignar Player, WaveManager, Arena o Boss Scene en el Inspector")
		return
	wave_manager.all_waves_completed.connect(_begin)
	player.died.connect(_on_player_died)


## Lo llama CampusRun al cruzar la puerta de la Portería de la Calle 26 con los 5 pedazos de llave.
func start_boss_fight() -> void:
	_begin()


## Arranca la secuencia (se llama sola al terminar las oleadas; también sirve para probar el jefe).
func _begin() -> void:
	if _running:
		return
	_running = true
	_build_overlay()
	# El mensaje de transición oleadas -> jefe se muestra siempre (show_messages solo controla los avisos sueltos).
	await _show_message()
	if not is_inside_tree():
		return
	await _fade(1.0, 0.6)
	_teleport_player()
	await _fade(0.0, 0.7)
	if not is_inside_tree():
		return
	started.emit()
	_spawn_boss()


# ------------------------------------------------------------------ mensaje y fundidos

func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 80
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_black)
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_theme_font_size_override("font_size", 46)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_layer.add_child(_banner)


## Mensaje del jefe en cuadro de diálogo estilo Undertale (ver DialogBox), sobre un fondo que se oscurece.
## Cada párrafo de 'intro_message' (separados por una línea en blanco) es una línea del diálogo.
func _show_message() -> void:
	AudioManager.play("wave_clear")
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", 0.55, 0.5)
	await tween.finished
	if not is_inside_tree():
		return
	var lines: Array = []
	for part in intro_message.split("\n\n", false):
		lines.append(part.strip_edges())
	var box := DialogBox.play(self, lines, Color(1.0, 0.45, 0.35))
	await box.finished


func _fade(target_alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", target_alpha, seconds)
	await tween.finished


func _teleport_player() -> void:
	player.global_position = arena.player_start.global_position
	player.velocity = Vector2.ZERO
	var rect: Rect2 = arena.get_view_rect()   # la cámara muestra todo el dibujo; solo se camina por el suelo
	var camera: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.limit_left = int(rect.position.x)
		camera.limit_top = int(rect.position.y)
		camera.limit_right = int(rect.end.x)
		camera.limit_bottom = int(rect.end.y)
		camera.reset_smoothing()


# ------------------------------------------------------------------ jefe

func _spawn_boss() -> void:
	boss = boss_scene.instantiate() as TankBoss
	get_parent().add_child(boss)
	boss.global_position = arena.boss_start.global_position
	boss.setup(arena.get_arena_rect(), player)
	boss.agent_defeated.connect(func(type: String) -> void: enemy_killed.emit(type))
	boss.phase_changed.connect(_on_phase_changed)
	boss.enraged.connect(func() -> void: _announce("¡LA TANQUETA SE ENFURECE!", Color(1.0, 0.35, 0.25)))
	boss.defeated.connect(_on_boss_defeated)
	var bar := BossHealthBar.new()
	_layer.add_child(bar)
	bar.bind(boss)
	AudioManager.play("wave_start", 0.0, 0.0, 0.7)
	_announce("¡JEFE: TANQUETA DEL ESIRF!", GOLD)
	boss.start()


func _on_phase_changed(phase: int) -> void:
	if phase == 2:
		_announce("¡LA TANQUETA SE ACTIVA!", Color(1.0, 0.45, 0.3))
	elif phase == 3:
		# La tanqueta cayó: llega el jefe aéreo. La barra sigue enlazada a la tanqueta (que reenvía
		# las señales del jefe aéreo), así que no hay que recablear nada.
		_announce("ENFRENTATE al que ruge y muerde", Color(0.5, 0.85, 0.45))


func _on_boss_defeated() -> void:
	_announce("¡TANQUETA DESTRUIDA!", GOLD)
	ScoreManager.add_points(boss_points)
	await get_tree().create_timer(1.6, false).timeout
	boss_defeated.emit()


func _on_player_died() -> void:
	if boss != null and is_instance_valid(boss):
		boss.halt()


## Aviso corto a mitad de pantalla (se desvanece solo).
func _announce(text: String, color: Color) -> void:
	if not show_messages or _banner == null:
		return
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.text = text
	_banner.offset_top = -150.0   # los avisos van más arriba que el mensaje grande
	_banner.offset_bottom = -150.0
	_banner.add_theme_font_size_override("font_size", 42)
	_banner.add_theme_color_override("font_color", color)
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(1.8)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)
