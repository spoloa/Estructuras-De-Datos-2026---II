class_name FlameArea
extends Node2D
## Vómito flamígero de la Cachaza: un cono de llamas que sale de la boca del jugador
## hacia el mouse. Da un golpe fuerte una sola vez al aparecer y prende a los enemigos
## con una quemadura (DoT de PoisonEffect en naranja). Vive unos instantes dibujando un
## abanico de fuego parpadeante (naranja/amarillo/rojo) con núcleo caliente y brasas, y
## se desvanece al final de su vida. NO daña nunca al jugador que lo lanza.
##
## Es un nodo "solo código" (como SmokePuff/GasCloud): no necesita .tscn.
## Uso:
##   FlameArea.spawn(get_tree().current_scene, origin, aim, damage, radius, reach,
##       duration, burn_dmg, burn_interval, burn_duration, self)

## Capas de física que el golpe puede alcanzar (por defecto todas).
const HIT_MASK: int = 0x7FFFFFFF
## Colores base del fuego (de fuera hacia dentro: rojo -> naranja -> amarillo -> blanco).
const FIRE_RED: Color = Color(0.85, 0.12, 0.05)
const FIRE_ORANGE: Color = Color(1.0, 0.45, 0.08)
const FIRE_YELLOW: Color = Color(1.0, 0.82, 0.25)
const FIRE_CORE: Color = Color(1.0, 0.97, 0.75)
## Humo oscuro tenue detrás de las llamas.
const SMOKE: Color = Color(0.12, 0.08, 0.06)
## Apertura del cono (medio ángulo), en radianes.
const HALF_ANGLE: float = 0.62
## Fracción final de la vida en la que el fuego se apaga (se desvanece).
const FADE_FROM: float = 0.6

var _aim: Vector2 = Vector2.RIGHT
var _damage: int = 22
var _radius: float = 190.0
var _reach: float = 220.0
var _duration: float = 0.9
var _burn_dmg: int = 4
var _burn_interval: float = 0.5
var _burn_duration: float = 3.0
var _thrower: Node = null

var _age: float = 0.0
var _did_initial_hit: bool = false
## Semillas de parpadeo de cada "lengua" de fuego (se refrescan cada frame).
var _flicker: Array[float] = []


## Crea el cono de llamas en el mundo y lo pone en marcha. aim es la dirección (sin normalizar
## importa poco, se normaliza aquí). thrower es el jugador, que queda inmune al daño.
static func spawn(parent: Node, origin: Vector2, aim: Vector2, damage: int, radius: float, reach: float, duration: float, burn_dmg: int, burn_interval: float, burn_duration: float, thrower: Node) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var flame := FlameArea.new()
	parent.add_child(flame)
	flame.global_position = origin
	flame._aim = aim.normalized() if aim.length() > 0.001 else Vector2.RIGHT
	flame.rotation = flame._aim.angle()
	flame._damage = damage
	flame._radius = radius
	flame._reach = reach
	flame._duration = maxf(0.1, duration)
	flame._burn_dmg = burn_dmg
	flame._burn_interval = burn_interval
	flame._burn_duration = burn_duration
	flame._thrower = thrower
	flame._start()


func _ready() -> void:
	z_index = 40  # por encima de los enemigos, pero translúcido (se siguen viendo)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 14:
		_flicker.append(randf())


## Suena y sacude al salir el vómito de fuego; emite brasas y da el golpe inicial.
func _start() -> void:
	AudioManager.play("gas_hiss", -2.0, 0.1)
	AudioManager.play("explosion", -10.0, 0.15)
	GameFeel.shake(5.0, 0.18)
	# Brasas naranja/amarillo disparadas hacia el frente del cono.
	var center: Vector2 = global_position + _aim * _reach * 0.5
	GameFeel.burst(center, FIRE_ORANGE, 22, 260.0, 5.0)
	GameFeel.burst(center, FIRE_YELLOW, 14, 180.0, 3.5)
	_damage_area()


func _process(delta: float) -> void:
	# El vómito de fuego sigue al jugador y apunta al mouse mientras el jugador exista.
	# Si el jugador murió/fue liberado, el fuego termina su vida en el último sitio conocido.
	if is_instance_valid(_thrower) and _thrower is Node2D:
		var player_pos: Vector2 = (_thrower as Node2D).global_position
		var to_mouse: Vector2 = get_global_mouse_position() - player_pos
		if to_mouse.length() > 0.001:
			_aim = to_mouse.normalized()
		# Pequeño desplazamiento "boca" hacia adelante desde el jugador.
		global_position = player_pos + _aim * (_reach * 0.18)
		rotation = _aim.angle()
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	# Refresca el parpadeo de las lenguas de fuego (se mueven cada frame).
	for i in _flicker.size():
		_flicker[i] = randf()
	queue_redraw()


## Golpe en área una sola vez: todo lo que tenga take_damage() dentro del círculo,
## centrado un poco por delante del jugador, recibe daño y queda EN LLAMAS.
## Nunca golpea al jugador ni al que lanza (igual que Bomb._damage_area).
func _damage_area() -> void:
	if _did_initial_hit:
		return
	_did_initial_hit = true
	var center: Vector2 = global_position + _aim * _reach * 0.5
	var shape := CircleShape2D.new()
	shape.radius = _radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, center)
	query.collision_mask = HIT_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var space := get_world_2d().direct_space_state
	var hits: Array[Dictionary] = space.intersect_shape(query, 64)
	var already_hit: Dictionary = {}  # un cuerpo con varias colisiones solo recibe el daño una vez
	for hit in hits:
		var target: Object = hit.collider
		if already_hit.has(target):
			continue
		already_hit[target] = true
		if target == _thrower or target is Player:
			continue  # el fuego NUNCA daña al jugador
		if target != null and target.has_method("take_damage"):
			target.take_damage(_damage)
			# Los prende: quemadura (DoT) naranja de PoisonEffect.
			if is_instance_valid(target as Node):
				PoisonEffect.apply(target, _burn_dmg, _burn_interval, _burn_duration, PoisonEffect.FIRE_TINT, PoisonEffect.BURN_LABEL)


## Alpha global del fuego: lleno al principio, se apaga en el último tramo de vida.
func _life_alpha() -> float:
	var t: float = _age / _duration
	if t < FADE_FROM:
		return 1.0
	return clampf(1.0 - (t - FADE_FROM) / (1.0 - FADE_FROM), 0.0, 1.0)


## Dibuja el cono de llamas. Como el nodo está rotado hacia el mouse, aquí trabajamos en
## coordenadas locales: +X es "hacia adelante". Capas de dentro hacia fuera para que el
## núcleo quede caliente y los bordes rojos/translúcidos.
func _draw() -> void:
	var a: float = _life_alpha()
	if a <= 0.01:
		return
	var reach: float = _reach
	# Humo oscuro de fondo, un abanico un poco más ancho y corto.
	_draw_fan(reach * 0.85, HALF_ANGLE * 1.15, Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.22 * a), 0.0)
	# Capas de fuego: rojo (fuera) -> naranja -> amarillo (dentro).
	_draw_fan(reach, HALF_ANGLE, Color(FIRE_RED.r, FIRE_RED.g, FIRE_RED.b, 0.40 * a), 1.0)
	_draw_fan(reach * 0.82, HALF_ANGLE * 0.9, Color(FIRE_ORANGE.r, FIRE_ORANGE.g, FIRE_ORANGE.b, 0.55 * a), 1.0)
	_draw_fan(reach * 0.6, HALF_ANGLE * 0.72, Color(FIRE_YELLOW.r, FIRE_YELLOW.g, FIRE_YELLOW.b, 0.70 * a), 1.0)
	# Lenguas de fuego parpadeantes (triángulos finos a lo largo del cono).
	_draw_tongues(reach, a)
	# Núcleo caliente cerca de la boca.
	draw_circle(Vector2(reach * 0.12, 0.0), reach * 0.16, Color(FIRE_CORE.r, FIRE_CORE.g, FIRE_CORE.b, 0.85 * a))
	draw_circle(Vector2(reach * 0.12, 0.0), reach * 0.1, Color(1.0, 1.0, 0.95, 0.9 * a))


## Un abanico (triángulo relleno) desde el origen hacia +X con medio ángulo "half".
## wobble escala cuánto tiemblan los bordes del abanico con el parpadeo.
func _draw_fan(length: float, half: float, color: Color, wobble: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(Vector2.ZERO)
	var steps: int = 10
	for i in steps + 1:
		var f: float = float(i) / float(steps)
		var ang: float = lerp(-half, half, f)
		var flick: float = 1.0 + (_flicker[i % _flicker.size()] - 0.5) * 0.25 * wobble
		var r: float = length * flick
		pts.append(Vector2(cos(ang), sin(ang)) * r)
	draw_colored_polygon(pts, color)


## Lenguas de fuego: triángulos finos que brotan a distintos ángulos y largos, con el
## largo modulado por el parpadeo (parecen llamas vivas).
func _draw_tongues(length: float, a: float) -> void:
	var count: int = _flicker.size()
	for i in count:
		var f: float = float(i) / float(count - 1)
		var ang: float = lerp(-HALF_ANGLE * 0.9, HALF_ANGLE * 0.9, f)
		var flick: float = _flicker[i]
		var tip_r: float = length * (0.55 + 0.45 * flick)
		var base_r: float = length * 0.18
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var width: float = length * 0.06 * (0.6 + 0.8 * flick)
		var tri: PackedVector2Array = PackedVector2Array()
		tri.append(dir * base_r + perp * width)
		tri.append(dir * base_r - perp * width)
		tri.append(dir * tip_r)
		var hot: float = 0.5 + 0.5 * flick
		var col := Color(1.0, lerp(0.45, 0.9, hot), lerp(0.1, 0.35, hot), 0.6 * a)
		draw_colored_polygon(tri, col)
