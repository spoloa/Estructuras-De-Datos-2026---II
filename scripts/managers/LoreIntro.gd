extends Control

## Arrastra aquí las imágenes de LibreSprite en orden.
@export var slide_images: Array[Texture2D] = []

## Escribe aquí los textos para cada imagen (deben coincidir en número).
@export_multiline var slide_texts: Array[String] = []

## Qué tan rápido escribe (letras por segundo).
@export var typing_speed: float = 40.0
## Cada cuántas letras suena el "bip".
@export var beep_interval: int = 3

@onready var texture_rect: TextureRect = $TextureRect
@onready var label: Label = $Label
@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer

var _current_slide: int = -1
var _is_typing: bool = false
var _char_index: float = 0.0
var _beep_counter: int = 0

func _ready() -> void:
	# Permite que la intro funcione incluso si el juego está pausado
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	if slide_images.size() != slide_texts.size():
		push_error("¡ERROR! La cantidad de imágenes y textos no coincide.")
		return
		
	# Empezamos con el primer slide
	_next_slide()

func _process(delta: float) -> void:
	if not _is_typing:
		return
		
	# Avanzar el índice de caracteres según el tiempo
	_char_index += typing_speed * delta
	var total_chars = label.text.length()
	
	if int(_char_index) >= total_chars:
		# Terminó de escribir
		label.visible_characters = -1 # -1 significa "mostrar todos"
		_is_typing = false
	else:
		label.visible_characters = int(_char_index)
		
		# Sonido de "voz" tipo Undertale
		if label.visible_characters > _beep_counter * beep_interval:
			_beep_counter += 1
			var current_char = label.text[label.visible_characters - 1]
			if current_char != " " and current_char != "\n":
				audio_player.pitch_scale = randf_range(0.9, 1.1) # Aleatoriedad para que no suene robótico
				audio_player.play()

func _unhandled_input(event: InputEvent) -> void:
	# 1. Saltar TODA la intro (Tecla Esc)
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled() # <--- PRIMERO consumimos la tecla
		_finish_intro()                       # <--- DESPUÉS cambiamos de escena
		return
		
	# 2. Avanzar o mostrar texto completo (Clic izquierdo, Espacio o Enter)
	var advance_pressed = event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	
	if advance_pressed:
		get_viewport().set_input_as_handled() # <--- PRIMERO consumimos el clic
		
		if _is_typing:
			_char_index = label.text.length()
			label.visible_characters = -1
			_is_typing = false
			audio_player.stop()
		else:
			_next_slide()                     # <--- Aquí puede pasar de slide o terminar la intro

func _next_slide() -> void:
	_current_slide += 1
	
	# Si ya no hay más slides, terminar
	if _current_slide >= slide_images.size():
		_finish_intro()
		return
		
	# Asignar imagen y texto
	texture_rect.texture = slide_images[_current_slide]
	label.text = "* " + slide_texts[_current_slide] # El asterisco es el toque Undertale
	
	# Reiniciar el estado de escritura
	label.visible_characters = 0
	_char_index = 0.0
	_beep_counter = 0
	_is_typing = true

func _finish_intro() -> void:
	# Aquí pones a dónde quieres que vaya después de la intro.
	# Cambia esta ruta por el nombre real de tu escena de juego.
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
