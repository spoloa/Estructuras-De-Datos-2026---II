class_name GasCloud
extends Node2D
## Nube de gas lacrimógeno: se expande, se queda unos segundos haciendo daño a quien esté
## dentro y después se evapora (sube, se encoge y se vuelve transparente).
## Se dibuja con el humo pixel art del juego (ver SMOKE_SHEET).

## Radio de la nube en píxeles.
@export var radius: float = 150.0
## Segundos que se queda completa (sin contar lo que tarda en expandirse y en evaporarse).
@export var stay_time: float = 5.0
## Daño por cada golpe de gas.
@export var damage: int = 1
## Segundos entre un golpe de gas y el siguiente (aunque haya varias nubes superpuestas).
@export var tick_seconds: float = 1.0

const EXPAND_TIME: float = 0.6
## La salida es el "reverso" de la entrada: el humo se encoge y se desvanece con la misma curva con la que se expandió.
const EVAPORATE_TIME: float = 1.6

## Instante (ms) a partir del cual cualquier nube puede volver a hacer daño. Compartido entre
## todas las nubes: si el jugador está en dos a la vez no recibe el doble.
static var next_damage_msec: int = 0

var _age: float = 0.0
var _next_tick: float = 0.0


## Humo: 5 cuadros del mismo dibujo del humo original (smokescreen.png), pero reducidos al tamaño
## con el que se ven en pantalla. El archivo original pesa ~115 MB en memoria y congelaba el juego
## al cargarse; este pesa unos KB y se ve igual.
const SMOKE_SHEET := "res://animations/smokescreen_small.png"
const SMOKE_FRAMES: int = 5
## Segundos que dura cada cuadro antes de pasar (con fundido) al siguiente.
const FRAME_SECONDS: float = 0.8
## Radio de nube con el que el humo se dibuja a tamaño 1.
const BASE_RADIUS: float = 125.0
const SMOKE_ALPHA: float = 0.82

static var _frames: Array[AtlasTexture] = []


## Carga los cuadros del humo (una sola vez). Se llama antes del combate/evento para evitar tirones.
static func prepare(_radius: float = 0.0) -> Texture2D:
	if _frames.is_empty():
		var sheet: Texture2D = load(SMOKE_SHEET) as Texture2D
		var w: float = sheet.get_width() / float(SMOKE_FRAMES)
		for i in SMOKE_FRAMES:
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(w * i, 0.0, w, sheet.get_height())
			_frames.append(at)
	return _frames[0]


func _ready() -> void:
	add_to_group("gas_cloud")
	z_index = 3   # el gas flota por encima de los personajes (es translúcido, el jugador se sigue viendo)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prepare()
	_age = randf() * FRAME_SECONDS * SMOKE_FRAMES   # cada nube empieza en un cuadro distinto


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()   # 1 sola textura: es barato
	var total: float = EXPAND_TIME + stay_time + EVAPORATE_TIME
	if _age >= total:
		queue_free()
		return
	_tick_damage()


func _tick_damage() -> void:
	# Mientras se evapora (último tramo) deja de hacer daño un poco antes: se siente justo.
	if _age > EXPAND_TIME + stay_time + EVAPORATE_TIME * 0.45:
		return
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if player == null or player.health <= 0:
		return
	if player.global_position.distance_to(global_position) > _current_radius() * 0.92:
		return
	if Time.get_ticks_msec() < next_damage_msec:
		return
	next_damage_msec = Time.get_ticks_msec() + int(tick_seconds * 1000.0)
	player.take_damage(damage)


func _current_radius() -> float:
	if _age < EXPAND_TIME:
		return radius * ease(_age / EXPAND_TIME, 0.4)
	var evap: float = clampf((_age - EXPAND_TIME - stay_time) / EVAPORATE_TIME, 0.0, 1.0)
	return radius * ease(1.0 - evap, 0.4)


## true si el punto está dentro de la nube (la usan los ítems del suelo para marcarse "detrás del gas").
func contains_point(p: Vector2) -> bool:
	return p.distance_to(global_position) <= _current_radius()


func _draw() -> void:
	var evap: float = clampf((_age - EXPAND_TIME - stay_time) / EVAPORATE_TIME, 0.0, 1.0)
	var grow: float = 1.0 if _age >= EXPAND_TIME else ease(_age / EXPAND_TIME, 0.4)
	var visible_alpha: float = 1.0 - evap * evap   # se mantiene densa y se disuelve al final, como al entrar
	# aro tenue en el suelo que marca el límite de la zona (se ve de lejos)
	if visible_alpha > 0.05:
		draw_arc(Vector2.ZERO, radius * (grow if evap <= 0.0 else shrink_ring(evap)), 0.0, TAU, 48, Color(0.95, 0.95, 0.55, 0.35 * visible_alpha), 3.0)
	# El humo se agranda al aparecer; al salir hace lo contrario (se encoge y se desvanece).
	var shrink: float = grow if evap <= 0.0 else ease(1.0 - evap, 0.4)
	var scale_k: float = maxf(0.02, shrink) * radius / BASE_RADIUS
	var rise: float = 0.0
	# Cuadro actual y el siguiente, con fundido entre ambos (se ve como humo que se mueve).
	var pos: float = fposmod(_age / FRAME_SECONDS, float(SMOKE_FRAMES))
	var i: int = int(pos)
	var f: float = pos - float(i)
	var a: float = SMOKE_ALPHA * visible_alpha
	_draw_frame(_frames[i], scale_k, rise, a * (1.0 - f * 0.55))
	_draw_frame(_frames[(i + 1) % SMOKE_FRAMES], scale_k, rise, a * f * 0.9)


func shrink_ring(evap: float) -> float:
	return ease(1.0 - evap, 0.4)


func _draw_frame(tex: Texture2D, scale_k: float, rise: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var size: Vector2 = tex.get_size() * scale_k
	draw_texture_rect(tex, Rect2(Vector2(-size.x * 0.5, -size.y * 0.5 - rise), size), false, Color(1.0, 1.0, 0.92, alpha))
