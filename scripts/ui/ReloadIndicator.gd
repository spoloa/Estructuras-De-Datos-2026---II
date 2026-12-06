class_name ReloadIndicator
extends Node2D
## Indicador de recarga estilo Fortnite: círculo gris, arco oscuro de progreso y texto.

var progress: float = 0.0 
var time_left: float = 0.0
var max_time: float = 1.0

const COLOR_BG = Color(0.3, 0.3, 0.3, 0.7)
const COLOR_LINE = Color(0.6, 0.6, 0.6, 1.0)
const COLOR_ARC = Color(0.1, 0.1, 0.1, 1.0)
const RADIUS = 24.0

func _ready() -> void:
	z_index = 200 
	visible = false

func _process(_delta: float) -> void:
	queue_redraw()

func update_indicator(p_left: float, p_max: float) -> void:
	time_left = p_left
	max_time = p_max
	
	if time_left > 0.0 and max_time > 0.0:
		visible = true
		progress = 1.0 - (time_left / max_time)
	else:
		visible = false

func _draw() -> void:
	if not visible:
		return
		
	# 1. Círculo de fondo (gris)
	draw_circle(Vector2.ZERO, RADIUS, COLOR_BG)
	
	# 2. El texto en el centro
	var font = ThemeDB.fallback_font
	var text = "%.1f" % time_left
	var text_size = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
	draw_string(font, Vector2(-text_size.x / 2.0, 6.0), text, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color.WHITE)
	
	# 3. El arco de progreso (gris oscuro)
	var start_angle = -PI / 2.0
	var end_angle = start_angle + (TAU * progress)
	draw_arc(Vector2.ZERO, RADIUS - 3.0, start_angle, end_angle, 32, COLOR_ARC, 5.0)
	
	# 4. Borde exterior
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 32, COLOR_LINE, 2.0)
