class_name Bullet
extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 600.0
var damage: int = 1
var shooter: Node = null   # quién la disparó
var shooter_is_enemy: bool = false
## Cuántos enemigos más puede atravesar la bala después del primero (mejora de la escopeta).
var pierce_left: int = 0
var pierce_shield: bool = false

## Margen (px) que se agrega al rectángulo del campus para que la bala solo se borre
## cuando de verdad salió del dibujo de la sala, nunca dentro de la zona caminable.
const CAMPUS_MARGIN: float = 300.0
## La arena del jefe está en otro lugar del mundo (centro x = 7000) y mide 2000 x 3200 (BossArena.tscn,
## agrandada en el frente 4 desde 1600 x 2560): ocupa x 6000..8000, y -1600..1600. Este rectángulo la
## cubre entera con margen (antes 5800,-1800,2400,3600, para la arena vieja) para que las balas no se
## borren dentro de la pelea más grande (antes cortaba la parte de arriba, donde aparece el jefe).
const BOSS_ARENA := Rect2(5600, -2200, 2800, 4400)
## Una pared solo destruye la bala si ya se alejó esta distancia (px) del punto de disparo.
## Si dispara pegado a la pared, la bala nace tocándola y antes se destruía al instante.
const WALL_GRACE_DISTANCE: float = 60.0

## false = SIEMPRE la misma forma de disparar: cada bala vuela a la misma velocidad y llega exactamente
## a _max_distance px del punto donde nació, sin importar si el jugador se mueve. true = además alarga o
## acorta el vuelo según el movimiento del jugador (se nota raro: cambia la distancia real del tiro).
const COMPENSAR_MOVIMIENTO_JUGADOR: bool = false

var _start: Vector2 = Vector2.ZERO
## Alcance máximo (px) = velocidad x vida, y lo recorrido hasta ahora.
var _max_distance: float = 0.0
var _traveled: float = 0.0
## Cuerpos que ya recibieron daño de esta bala (para no golpear dos veces al mismo mientras la atraviesa).
var _already_hit: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_on_body_entered)


func setup(dir: Vector2, spd: float, dmg: int, lifetime: float, from: Node = null) -> void:
	direction = dir
	speed = spd
	damage = dmg
	shooter = from
	shooter_is_enemy = from != null and from.is_in_group("enemy")
	rotation = dir.angle()
	_start = global_position
	# El alcance es SIEMPRE velocidad x vida, medido en distancia recorrida (no con un temporizador:
	# el temporizador corre en otro "reloj" que la física y el alcance variaba unos píxeles según los fps,
	# sobre todo cuando el jugador se movía). Así cada bala llega exactamente igual de lejos.
	_max_distance = spd * lifetime
	# Alcance medido DESDE EL PERSONAJE: la bala vuela siempre con la misma velocidad y en línea recta
	# (la dispersión queda uniforme), pero se alarga o acorta lo que el jugador se desplaza en la línea del
	# disparo durante el vuelo. Caminando hacia atrás la bala vuela más lejos y caminando hacia adelante
	# menos, justo lo necesario para que, vista desde el personaje, siempre llegue igual de lejos.
	if COMPENSAR_MOVIMIENTO_JUGADOR and not shooter_is_enemy and from is CharacterBody2D and spd > 0.0:
		var bullet_speed: float = spd / maxf(GameFeel.world_speed, 0.05)
		var along: float = (from as CharacterBody2D).velocity.dot(dir)
		# Se resuelve: lo que vuela la bala - lo que avanza el jugador en ese tiempo = alcance base.
		var closing: float = maxf(bullet_speed - along, bullet_speed * 0.5)
		_max_distance = clampf(_max_distance * bullet_speed / closing, _max_distance * 0.4, _max_distance * 2.0)


func _physics_process(delta: float) -> void:
	# Las balas del jugador no se frenan con la cámara lenta de la Plantita.
	var step: float = speed * delta * (1.0 if shooter_is_enemy else 1.0 / maxf(GameFeel.world_speed, 0.05))
	if _max_distance > 0.0:
		step = minf(step, _max_distance - _traveled)   # el último paso no se pasa del alcance
	position += direction * step
	_traveled += step
	if _max_distance > 0.0 and _traveled >= _max_distance - 0.01:
		queue_free()
		return
	# Respaldo: si salió del dibujo de la sala (por ejemplo atravesó una pared al disparar pegado a ella)
	# se borra. El límite se deriva del rectángulo real de la sala (RoomMap.campus_rect) con un margen,
	# así es un superconjunto estricto de la zona caminable y la bala nunca se destruye donde sí se juega.
	var campus_bound: Rect2 = RoomMap.campus_rect().grow(CAMPUS_MARGIN)
	if not campus_bound.has_point(global_position) and not BOSS_ARENA.has_point(global_position):
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter:
		return
	# Paredes: se ignoran justo al salir del arma (disparo pegado al borde).
	if body is StaticBody2D and global_position.distance_to(_start) < WALL_GRACE_DISTANCE:
		return
	# Sin fuego amigo: las balas de un enemigo atraviesan a otros enemigos
	if shooter_is_enemy and body.is_in_group("enemy"):
		return
		
	if body.has_method("take_damage"):
		if _already_hit.has(body):
			return
		_already_hit[body] = true
		
		# 1. Revisamos si el enemigo tiene el escudo arriba
		var has_shield_up := false
		if "shield_up" in body:
			has_shield_up = body.shield_up
			
		# 2. Aplicamos el daño
		body.take_damage(damage, pierce_shield) 
		
		# 3. Si le pegamos a un escudo con la mejora del Sniper, la bala se DETIENE aquí
		if has_shield_up and pierce_shield:
			queue_free()
			return
			
		# 4. Si no es un escudo (o es un enemigo normal), sigue atravesando
		var is_enemy = body.is_in_group("enemy")
		if pierce_left > 0 and is_enemy:
			pierce_left -= 1
			return  # atraviesa al enemigo y sigue su camino
			
	queue_free()
