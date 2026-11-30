class_name GasCloud
extends Node2D
## Nube de gas lacrimógeno: se expande, se queda unos segundos haciendo daño a quien esté
## dentro y después se evapora (sube, se encoge y se vuelve transparente).
## Se dibuja con cuadritos grandes para que combine con el pixel art del juego.

## Radio de la nube en píxeles.
@export var radius: float = 150.0
## Segundos que se queda completa (sin contar lo que tarda en expandirse y en evaporarse).
@export var stay_time: float = 5.0
## Daño por cada golpe de gas.
@export var damage: int = 1
## Segundos entre un golpe de gas y el siguiente (aunque haya varias nubes superpuestas).
@export var tick_seconds: float = 1.0

const EXPAND_TIME: float = 0.6
const EVAPORATE_TIME: float = 2.0
const CELL: float = 20.0
const COLORS: Array[Color] = [
	Color(0.94, 0.96, 0.66), Color(0.84, 0.93, 0.56), Color(0.97, 0.98, 0.82),
]

## Instante (ms) a partir del cual cualquier nube puede volver a hacer daño. Compartido entre
## todas las nubes: si el jugador está en dos a la vez no recibe el doble.
static var next_damage_msec: int = 0

var _age: float = 0.0
var _cells: Array[Dictionary] = []   # {"pos": Vector2, "color": Color, "phase": float, "size": float}
var _next_tick: float = 0.0


## Texturas ya horneadas por radio (se dibujan 1 vez; cada nube solo las escala y les cambia el alpha).
static var _baked: Dictionary = {}


## Hornea (si hace falta) la imagen del gas. Se llama antes del combate para evitar tirones.
static func prepare(radius: float) -> Texture2D:
	var key: int = int(radius)
	if _baked.has(key):
		return _baked[key]
	var steps: int = int(ceil(radius / CELL))
	var side: int = int((steps * 2 + 1) * CELL) + 2
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var center := Vector2(side, side) * 0.5
	for gx in range(-steps, steps + 1):
		for gy in range(-steps, steps + 1):
			var p := Vector2(gx, gy) * CELL
			var d: float = p.length() / radius
			# borde irregular: algunos cuadros del borde no aparecen
			if d > 1.0 or (d > 0.78 and randf() < (d - 0.78) * 2.4):
				continue
			# manchas de color de 2x2 cuadros (queda mas "pixel art")
			var color: Color = COLORS[int(absi(int(floor(gx / 2.0)) * 7 + int(floor(gy / 2.0)) * 13)) % COLORS.size()]
			var tl := center + p - Vector2(CELL, CELL) * 0.5
			img.fill_rect(Rect2i(Vector2i(tl), Vector2i(int(CELL) + 1, int(CELL) + 1)), color)
	var tex := ImageTexture.create_from_image(img)
	_baked[key] = tex
	return tex


var _tex: Texture2D


func _ready() -> void:
	add_to_group("gas_cloud")
	z_index = 3   # el gas flota por encima de los personajes (es translúcido, el jugador se sigue viendo)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex = prepare(radius)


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
	return radius


func _draw() -> void:
	var evap: float = clampf((_age - EXPAND_TIME - stay_time) / EVAPORATE_TIME, 0.0, 1.0)
	var grow: float = 1.0 if _age >= EXPAND_TIME else ease(_age / EXPAND_TIME, 0.4)
	var visible_alpha: float = 1.0 - evap
	# aro tenue en el suelo que marca el límite de la zona (se ve de lejos)
	if visible_alpha > 0.05:
		draw_arc(Vector2.ZERO, radius * grow, 0.0, TAU, 48, Color(0.95, 0.95, 0.55, 0.35 * visible_alpha), 3.0)
	# La nube es una sola imagen: se agranda al aparecer, y al evaporarse sube, se encoge y se desvanece.
	var shrink: float = 1.0 - evap * 0.35
	var scale_k: float = maxf(0.02, grow * shrink)
	var rise: float = evap * evap * 80.0
	var alpha: float = (0.42 + 0.06 * sin(_age * 1.6)) * visible_alpha
	var size: Vector2 = _tex.get_size() * scale_k
	draw_texture_rect(_tex, Rect2(Vector2(-size.x * 0.5, -size.y * 0.5 - rise), size), false, Color(1, 1, 1, alpha))
