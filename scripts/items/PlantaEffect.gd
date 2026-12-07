extends CanvasLayer
## Efecto de la "Plantita": cámara lenta de TODO el mundo (enemigos, balas, jefes, eventos y hasta la
## música) menos el jugador, y la pantalla se tiñe de un verde suave mientras dura.
##
## Se crea desde Player (al usar el objeto) y se borra solo al terminar. No usa class_name a propósito.
##
## Cómo funciona la lentitud: baja GameFeel.world_speed y Engine.time_scale. El Player compensa su
## propia velocidad (ver Player._physics_process), así que a ti no te afecta.

const RAMP_IN: float = 0.35     # segundos reales que tarda en frenarse el mundo
const RAMP_OUT: float = 0.8     # y en volver a la normalidad
const TINT := Color(0.12, 0.95, 0.30)

var _duration: float = 6.0
var _factor: float = 0.35
var _left: float = 6.0          # segundos REALES que faltan
var _weight: float = 0.0        # 0 = normal, 1 = plena cámara lenta
var _ending: bool = false
var _time: float = 0.0
var _rect: ColorRect


const SMOKE_TICK: float = 0.5   # cada cuántos segundos REALES la nube daña a los enemigos de dentro

var _player: Node2D = null
var _smoke_damage: float = 0.0   # daño por segundo de la nube (0 = sin nube)
var _smoke_radius: float = 230.0
var _smoke: Node2D = null
var _smoke_timer: float = 0.0


func setup(duration: float, factor: float, player: Node = null, smoke_damage: float = 0.0, smoke_radius: float = 230.0) -> void:
	_duration = duration
	_left = duration
	_factor = factor
	_smoke_damage = smoke_damage
	_smoke_radius = smoke_radius
	_player = player as Node2D
	if player != null and player.has_signal("died"):
		player.died.connect(_finish_now)   # si el jugador muere, el mundo vuelve a su velocidad


## Usar la Plantita otra vez con el efecto activo: solo reinicia el tiempo.
func refresh(duration: float, factor: float) -> void:
	_duration = duration
	_left = duration
	_factor = factor
	_ending = false


func _ready() -> void:
	layer = 2   # sobre el juego y el HUD, por debajo de avisos, jefe y menús
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float weight = 0.0;
uniform float time_s = 0.0;
void fragment() {
	float d = distance(UV, vec2(0.5));
	float vig = smoothstep(0.25, 0.85, d);                 // más verde hacia los bordes
	float breathe = 0.5 + 0.5 * sin(time_s * 1.7);         // respira muy suave
	float a = weight * (0.14 + 0.20 * vig + 0.03 * breathe);
	COLOR = vec4(0.12, 0.95, 0.30, a);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_rect.material = mat
	add_child(_rect)
	AudioManager.play("plantita", -2.0)
	if _smoke_damage > 0.0 and _player != null:
		_smoke = SmokeCloud.new()
		_smoke.radius = _smoke_radius
		_player.add_child(_smoke)


func _process(delta: float) -> void:
	# Tiempo REAL (delta ya viene multiplicado por Engine.time_scale).
	var real: float = delta / maxf(Engine.time_scale, 0.001)
	_time += real
	if _ending:
		_weight = maxf(0.0, _weight - real / RAMP_OUT)
		if _weight <= 0.0:
			queue_free()
			return
	else:
		_left -= real
		if _left <= RAMP_OUT * 0.5:   # empieza a soltar un poco antes de terminar
			_ending = true
			AudioManager.play("plantita_fin", -4.0)
		else:
			_weight = minf(1.0, _weight + real / RAMP_IN)
	_apply()
	_smoke_step(real)


## "Fumada gruesa": cada SMOKE_TICK segundos reales, los enemigos dentro de la nube quedan intoxicados
## (daño por el tiempo, con tinte verde). El DoT se mide en tiempo del juego, así que se ajusta a la
## cámara lenta para que el daño por segundo sea real.
func _smoke_step(real: float) -> void:
	if _smoke == null or _player == null or not is_instance_valid(_player):
		return
	_smoke.weight = smoothstep(0.0, 1.0, _weight)
	_smoke_timer -= real
	if _smoke_timer > 0.0 or _ending:
		return
	_smoke_timer = SMOKE_TICK
	var per_tick: int = maxi(1, roundi(_smoke_damage * SMOKE_TICK))
	var slow: float = GameFeel.world_speed
	for group in ["enemy", "boss"]:
		for e in get_tree().get_nodes_in_group(group):
			var body := e as Node2D
			if body == null or not is_instance_valid(body):
				continue
			if body.global_position.distance_to(_player.global_position) <= _smoke_radius:
				PoisonEffect.apply(body, per_tick, SMOKE_TICK * slow, SMOKE_TICK * 1.6 * slow, PoisonEffect.POISON_TINT, "¡INTOXICADO!")


func _apply() -> void:
	var eased: float = smoothstep(0.0, 1.0, _weight)
	var speed: float = lerpf(1.0, _factor, eased)
	if not is_equal_approx(speed, GameFeel.world_speed):
		GameFeel.world_speed = speed
		Engine.time_scale = speed
		AudioServer.playback_speed_scale = speed
	var mat := _rect.material as ShaderMaterial
	mat.set_shader_parameter("weight", eased)
	mat.set_shader_parameter("time_s", _time)


## Termina de golpe (el jugador murió, cambio de escena...).
func _finish_now() -> void:
	_weight = 0.0
	_apply()
	queue_free()


func _exit_tree() -> void:
	if _smoke != null and is_instance_valid(_smoke):
		_smoke.queue_free()
	# Pase lo que pase (cambio de escena, reiniciar), el mundo vuelve a velocidad normal.
	if GameFeel.world_speed != 1.0:
		GameFeel.world_speed = 1.0
		Engine.time_scale = 1.0
		AudioServer.playback_speed_scale = 1.0


## Nube verde que sigue al jugador (hija suya). Solo dibuja; el daño lo aplica PlantaEffect.
class SmokeCloud extends Node2D:
	var radius: float = 230.0
	var weight: float = 0.0     # 0..1: entra y sale suave
	var _t: float = 0.0

	func _ready() -> void:
		z_as_relative = false
		z_index = 2   # sobre el suelo y los enemigos, por debajo del humo de gas (3)

	func _process(delta: float) -> void:
		_t += delta / maxf(Engine.time_scale, 0.001)
		queue_redraw()

	func _draw() -> void:
		if weight <= 0.01:
			return
		var r: float = radius * (0.85 + 0.15 * weight)
		draw_circle(Vector2.ZERO, r, Color(0.2, 0.9, 0.35, 0.10 * weight))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(0.3, 1.0, 0.45, 0.35 * weight), 3.0)
		for i in 9:
			var a: float = _t * (0.35 + 0.05 * i) + i * TAU / 9.0
			var d: float = r * (0.45 + 0.35 * sin(_t * 0.8 + i * 1.7))
			var puff: float = r * (0.22 + 0.06 * sin(_t * 1.3 + i))
			draw_circle(Vector2.from_angle(a) * d, puff, Color(0.35, 1.0, 0.5, 0.09 * weight))
