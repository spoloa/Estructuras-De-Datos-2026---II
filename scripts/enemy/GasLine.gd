class_name GasLine
extends Node2D
## Línea de gasolina del Gasolinero: se va regando desde su bidón hacia el jugador, espera un
## instante (aviso) y luego se prende: las llamas recorren la línea y queman a quien esté encima.
## Es un nodo "solo código" (sin .tscn). Solo daña al jugador.
##
## Fases: POUR (se riega) -> WAIT (a punto de prenderse) -> BURN (en llamas) -> FADE (se apaga).
## Si el Gasolinero muere antes de prenderla, la gasolina se seca sin incendiarse.

enum Phase { POUR, WAIT, BURN, FADE }

const GAS_DARK: Color = Color(0.16, 0.12, 0.05, 0.80)
const GAS_MID: Color = Color(0.36, 0.28, 0.08, 0.70)
const GAS_SHINE: Color = Color(0.95, 0.85, 0.35, 0.55)
const FIRE_RED: Color = Color(0.85, 0.12, 0.05)
const FIRE_ORANGE: Color = Color(1.0, 0.45, 0.08)
const FIRE_YELLOW: Color = Color(1.0, 0.82, 0.25)
const FIRE_CORE: Color = Color(1.0, 0.97, 0.75)
const TICK: float = 0.35
## Cuánto se corre hacia afuera el borde del jugador al medir si lo toca la línea (px).
const PLAYER_RADIUS: float = 16.0
const SPREAD_TIME: float = 0.3     # tiempo que tardan las llamas en recorrer toda la línea
const FADE_TIME: float = 0.5

var dir: Vector2 = Vector2.RIGHT
var length: float = 500.0
var width: float = 46.0
var pour_time: float = 1.1
var ignite_delay: float = 0.5
var burn_time: float = 1.4
var fire_damage: int = 2
var owner_enemy: Node = null

var phase: Phase = Phase.POUR
var _t: float = 0.0
var _tick_left: float = 0.0
var _seeds: Array[float] = []
var _hit_this_tick: bool = false


## Crea la línea en 'origin' (apuntando a 'direction'). El largo se recorta si hay una pared.
static func spawn(parent: Node, origin: Vector2, direction: Vector2, max_length: float, p_width: float, p_pour: float, p_delay: float, p_burn: float, p_damage: int, p_owner: Node) -> GasLine:
	if parent == null or not parent.is_inside_tree():
		return null
	var line := GasLine.new()
	parent.add_child(line)
	line.global_position = origin
	line.dir = direction.normalized()
	line.width = p_width
	line.pour_time = maxf(0.1, p_pour)
	line.ignite_delay = p_delay
	line.burn_time = p_burn
	line.fire_damage = p_damage
	line.owner_enemy = p_owner
	line.length = line._clip_to_walls(max_length)
	return line


func _clip_to_walls(max_len: float) -> float:
	var space := get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * max_len)
	ray.collision_mask = 1   # paredes
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return max_len
	return maxf(40.0, global_position.distance_to(hit.position) - 8.0)


func _ready() -> void:
	z_index = 2   # sobre el suelo, bajo los personajes
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 64:
		_seeds.append(randf() * TAU)


func _physics_process(delta: float) -> void:
	_t += delta
	match phase:
		Phase.POUR:
			if not _owner_alive():
				_start_fade()   # el Gasolinero murió: la gasolina se seca sin prenderse
			elif _t >= pour_time:
				_set_phase(Phase.WAIT)
		Phase.WAIT:
			if _t >= ignite_delay:
				_ignite()
		Phase.BURN:
			if _t >= burn_time:
				_start_fade()
			else:
				_burn_tick(delta)
		Phase.FADE:
			if _t >= FADE_TIME:
				queue_free()
				return
	queue_redraw()


func _owner_alive() -> bool:
	return owner_enemy != null and is_instance_valid(owner_enemy) and not owner_enemy.is_queued_for_deletion()


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0


func _start_fade() -> void:
	_set_phase(Phase.FADE)


func _ignite() -> void:
	_set_phase(Phase.BURN)
	_tick_left = 0.0
	GameFeel.shake(3.0, 0.15)
	AudioManager.play("explosion", -10.0, 0.2, 1.3)
	GameFeel.burst(global_position, FIRE_ORANGE, 14, 200.0, 4.0)


## Daño por tic al jugador si está sobre la parte de la línea que ya se prendió.
func _burn_tick(delta: float) -> void:
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var lit: float = length * clampf(_t / SPREAD_TIME, 0.0, 1.0)
	var rel: Vector2 = player.global_position - global_position
	var along: float = rel.dot(dir)
	if along < -PLAYER_RADIUS or along > lit + PLAYER_RADIUS:
		return
	var side: float = absf(rel.cross(dir))
	if side <= width * 0.5 + PLAYER_RADIUS and player.has_method("take_damage"):
		player.take_damage(fire_damage)


## Cuánto del largo ya está regado (la gasolina sale poco a poco).
func _poured() -> float:
	if phase == Phase.POUR:
		return length * clampf(_t / pour_time, 0.0, 1.0)
	return length


func _draw() -> void:
	var perp: Vector2 = dir.orthogonal()
	var poured: float = _poured()
	if poured <= 1.0:
		return
	var fade: float = 1.0 if phase != Phase.FADE else 1.0 - clampf(_t / FADE_TIME, 0.0, 1.0)
	# charco: franja oscura con bordes irregulares y brillo aceitoso
	var half: float = width * 0.5
	var steps: int = maxi(2, int(poured / 14.0))
	var top: PackedVector2Array = []
	var bot: PackedVector2Array = []
	for i in steps + 1:
		var f: float = float(i) / steps
		var d: float = poured * f
		var wob: float = 0.85 + 0.15 * sin(_seeds[i % _seeds.size()] + f * 9.0)
		var end_round: float = clampf(minf(d, poured - d) / 14.0, 0.25, 1.0)   # puntas redondeadas
		top.append(dir * d + perp * half * wob * end_round)
		bot.append(dir * d - perp * half * wob * end_round)
	bot.reverse()
	var poly: PackedVector2Array = top + bot
	var dark: Color = GAS_DARK
	dark.a *= fade
	draw_colored_polygon(poly, dark)
	var mid: Color = GAS_MID
	mid.a *= fade
	draw_colored_polygon(_scaled(poly, 0.6), mid)
	for k in 6:   # destellos de la gasolina
		var d2: float = poured * (0.12 + 0.15 * k)
		if d2 > poured:
			break
		var shine: Color = GAS_SHINE
		shine.a *= fade * (0.6 + 0.4 * sin(_seeds[k] + Time.get_ticks_msec() * 0.004))
		draw_circle(dir * d2 + perp * sin(_seeds[k + 10]) * half * 0.4, 3.0, shine)
	# aviso: la línea parpadea en rojo justo antes de prenderse
	if phase == Phase.WAIT:
		var warn: float = 0.25 + 0.25 * absf(sin(_t * 18.0))
		draw_colored_polygon(poly, Color(1.0, 0.35, 0.1, warn))
	if phase == Phase.BURN or phase == Phase.FADE:
		_draw_flames(fade)


func _scaled(poly: PackedVector2Array, k: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var perp: Vector2 = dir.orthogonal()
	for p in poly:
		var along: float = p.dot(dir)
		var side: float = p.dot(perp)
		out.append(dir * along + perp * side * k)
	return out


func _draw_flames(fade: float) -> void:
	var perp: Vector2 = dir.orthogonal()
	var lit: float = length * (clampf(_t / SPREAD_TIME, 0.0, 1.0) if phase == Phase.BURN else 1.0)
	var count: int = int(lit / 16.0)
	var now: float = Time.get_ticks_msec() * 0.012
	for i in count + 1:
		var sd: float = _seeds[i % _seeds.size()]
		var d: float = minf(lit, i * 16.0)
		var flick: float = 0.7 + 0.3 * sin(now + sd * 3.0)
		var h: float = (34.0 + 20.0 * sin(sd * 2.0)) * flick * fade
		var base: Vector2 = dir * d + perp * sin(sd) * width * 0.25
		_flame(base, 15.0 * flick, h, fade)


## Una llama: triángulos apilados rojo -> naranja -> amarillo -> núcleo (hacia "arriba" en pantalla).
func _flame(base: Vector2, w: float, h: float, fade: float) -> void:
	var layers: Array = [[FIRE_RED, 1.0, 1.0], [FIRE_ORANGE, 0.72, 0.8], [FIRE_YELLOW, 0.48, 0.58], [FIRE_CORE, 0.24, 0.34]]
	for l in layers:
		var c: Color = l[0]
		c.a = 0.9 * fade
		var ww: float = w * l[1]
		var hh: float = h * l[2]
		draw_colored_polygon(PackedVector2Array([base + Vector2(-ww, 0), base + Vector2(0, -hh), base + Vector2(ww, 0)]), c)
