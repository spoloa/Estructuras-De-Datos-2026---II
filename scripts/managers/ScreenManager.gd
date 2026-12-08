extends Node
## Gestor de pantallas basado en una PILA (Stack).
##
## Cada menú que se abre se apila encima del anterior (juego -> pausa -> opciones).
## Al cerrar el menú de arriba (pop) se vuelve automáticamente al anterior.
## Cuando la pila queda vacía, el juego se reanuda.
##
## Se registra como Autoload con el nombre "ScreenManager" (Proyecto > Configuración
## del proyecto > Globales), por eso este script NO declara class_name.

## Si es false, la tecla Esc no abre el menú de pausa (útil en el menú principal o game over).
var pause_enabled: bool = true

## Al cerrar el último menú durante la partida, el juego NO arranca de golpe: empieza casi congelado
## y se va acelerando poco a poco hasta la velocidad normal, mientras el HUD pasa de semioscuro a normal.
const RESUME_SECONDS: float = 1.6
const RESUME_START_SCALE: float = 0.03   # casi congelado (0 = parado del todo)
const HUD_DARK: Color = Color(0.35, 0.35, 0.35, 1.0)

var _stack: Stack = Stack.new()
var _layer: CanvasLayer
var _resume_tween: Tween


func _ready() -> void:
	# Debe seguir funcionando mientras el juego está en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100  # siempre por encima del HUD
	add_child(_layer)
	# La intro retro se lanza desde aquí (este Autoload siempre existe al abrir el juego), así sale
	# sea cual sea la escena inicial. Solo se muestra una vez por ejecución.
	preload("res://scripts/ui/Intro.gd").play_once.call_deferred(self)
	# Cada vez que aparece un Player en la escena se le pone la skin elegida en el selector de personaje.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Player:
		preload("res://scripts/player/Skins.gd").apply.call_deferred(node)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _stack.is_empty():
		if pause_enabled:
			push_screen(PauseMenu.new())
	else:
		var top: Control = _stack.peek()
		if top != null and top.get("blocks_cancel") == true:
			get_viewport().set_input_as_handled()   # pantalla obligatoria (nombre, personaje): Esc no la cierra
			return
		pop_screen()  # Esc siempre "vuelve atrás" un nivel
	get_viewport().set_input_as_handled()


## Apila una pantalla encima de la actual y pausa el juego.
func push_screen(screen: Control) -> void:
	_cancel_resume()
	var current: Control = _stack.peek()
	if current != null:
		current.hide()  # la pantalla de abajo se oculta, no se destruye
	_layer.add_child(screen)
	_stack.push(screen)
	get_tree().paused = true
	print("Pantallas en la pila: ", _stack.size())


## Quita la pantalla de arriba. Si no queda ninguna, reanuda el juego con una aceleración suave
## (de casi congelado a velocidad normal). Con instant = true se reanuda de golpe (se usa al
## abandonar la partida: Reintentar, Menú principal...). En los menús sin partida tampoco hay rampa.
func pop_screen(instant: bool = false) -> void:
	if _stack.is_empty():
		return
	var top: Control = _stack.pop()
	top.queue_free()
	var below: Control = _stack.peek()
	if below != null:
		below.show()
	elif instant or not (top is PauseMenu or top is UpgradeScreen) or get_tree().get_first_node_in_group("player") == null:
		# la rampa lenta SOLO se usa al salir del menú de pausa o del de mejoras
		get_tree().paused = false
	else:
		_start_resume_ramp()
	print("Pantallas en la pila: ", _stack.size())


func _start_resume_ramp() -> void:
	_cancel_resume()
	get_tree().paused = false
	Engine.time_scale = RESUME_START_SCALE
	var hud := get_tree().get_first_node_in_group("hud") as CanvasItem
	if hud != null:
		hud.modulate = HUD_DARK
	_resume_tween = create_tween()
	_resume_tween.set_ignore_time_scale(true)   # la rampa dura lo mismo aunque el juego vaya lento
	_resume_tween.set_parallel(true)
	_resume_tween.tween_method(_set_time_scale, RESUME_START_SCALE, GameFeel.world_speed, RESUME_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if hud != null:
		_resume_tween.tween_property(hud, "modulate", Color.WHITE, RESUME_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_resume_tween.chain().tween_callback(_cancel_resume)


func _set_time_scale(value: float) -> void:
	Engine.time_scale = value


## Termina o cancela la rampa: velocidad normal y HUD con su color normal.
func _cancel_resume() -> void:
	if _resume_tween != null and _resume_tween.is_valid():
		_resume_tween.kill()
	_resume_tween = null
	Engine.time_scale = GameFeel.world_speed   # normal (o la cámara lenta de la Plantita si sigue activa)
	var hud := get_tree().get_first_node_in_group("hud") as CanvasItem
	if hud != null:
		hud.modulate = Color.WHITE


## true si no hay ningún menú abierto.
func is_empty() -> bool:
	return _stack.is_empty()


## Pantalla que está arriba de la pila (null si no hay ninguna). No la quita.
func top_screen() -> Control:
	return _stack.peek()
