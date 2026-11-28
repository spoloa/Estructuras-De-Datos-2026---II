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


func _ready() -> void:
	add_to_group("gas_cloud")
	z_index = 3   # el gas flota por encima de los personajes (es translúcido, el jugador se sigue viendo)
	# Se llena un círculo con cuadros alineados a una rejilla: queda con aspecto "pixel art".
	var steps: int = int(ceil(radius / CELL))
	for gx in range(-steps, steps + 1):
		for gy in range(-steps, steps + 1):
			var p := Vector2(gx, gy) * CELL
			var d: float = p.length() / radius
			# borde irregular: algunos cuadros del borde no aparecen
			if d > 1.0 or (d > 0.78 and randf() < (d - 0.78) * 2.4):
				continue
			_cells.append({
				"pos": p,
				# manchas de color de 2x2 cuadros (queda mas "pixel art" que un color distinto por cuadro)
				"color": COLORS[int(absi(int(floor(gx / 2.0)) * 7 + int(floor(gy / 2.0)) * 13)) % COLORS.size()],
				"phase": randf() * TAU,
				"size": CELL + 1.0,
				"dist": d,
			})


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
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
	var t: float = _age
	# aro tenue en el suelo que marca el límite de la zona (se ve de lejos)
	if visible_alpha > 0.05:
		draw_arc(Vector2.ZERO, radius * grow, 0.0, TAU, 48, Color(0.95, 0.95, 0.55, 0.35 * visible_alpha), 3.0)
	for cell in _cells:
		var d: float = cell["dist"]
		if d > grow:
			continue
		var pos: Vector2 = cell["pos"]
		var wobble := Vector2.ZERO
		# al evaporarse los cuadros suben y se encogen; los del centro duran un poco más
		var rise: float = evap * evap * (60.0 + 40.0 * (1.0 - d))
		var shrink: float = 1.0 - evap * 0.7
		var alpha: float = (0.40 + 0.07 * sin(t * 1.6 + cell["phase"])) * visible_alpha
		var color: Color = cell["color"]
		color.a = alpha
		var size: float = cell["size"] * shrink
		var top_left: Vector2 = pos + wobble + Vector2(0.0, -rise) - Vector2(size, size) * 0.5
		draw_rect(Rect2(top_left, Vector2(size, size)), color)
