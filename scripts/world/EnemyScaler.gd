class_name EnemyScaler
extends RefCounted
## Escalado progresivo de dificultad: cuántos enemigos salen en una sala y qué tan "bufeados" salen.
##
## El nivel de bufeo ("tier") sube con:
##   - la dificultad de la sala (1..10, según la distancia a la Plaza Central en el grafo), y
##   - los pedazos de llave que ya tiene el jugador (KEY_TIER_BONUS niveles por pedazo).
## Todos los números son constantes: ajústalos a gusto.

## Cada nivel de bufeo suma este porcentaje a cada estadística. Subidos para que el juego sea
## más exigente (vida 0.07 -> 0.09, daño 0.05 -> 0.06). La velocidad NO se toca (0.025) y sigue
## con tope MAX_SPEED_MULT=1.35 para que el jugador siempre pueda huir.
const HEALTH_PER_TIER: float = 0.09
const SPEED_PER_TIER: float = 0.025
const DAMAGE_PER_TIER: float = 0.06
const FIRE_RATE_PER_TIER: float = 0.04
## La velocidad nunca pasa de este multiplicador (para que el jugador pueda huir).
const MAX_SPEED_MULT: float = 1.35
## Niveles de bufeo que suma cada pedazo de llave.
const KEY_TIER_BONUS: int = 1
## Desde este nivel los golpes de contacto (perseguidor y tigre) hacen +1 de daño.
const DAMAGE_BONUS_TIER: int = 12


## Nivel de bufeo para una sala.
static func tier_for(dificultad: int, keys: int) -> int:
	return maxi(0, dificultad - 1 + keys * KEY_TIER_BONUS)


## Multiplicadores para un nivel de bufeo.
static func buffs_for(tier: int) -> Dictionary:
	return {
		"tier": tier,
		"health": 1.0 + HEALTH_PER_TIER * tier,
		"speed": minf(1.0 + SPEED_PER_TIER * tier, MAX_SPEED_MULT),
		"damage": 1.0 + DAMAGE_PER_TIER * tier,
		"fire_rate": 1.0 + FIRE_RATE_PER_TIER * tier,
	}


## Qué enemigos salen en una sala de esa dificultad (formato de las oleadas de WaveManager).
static func composition(dificultad: int, key_room: bool = false) -> Dictionary:
	var d: int = clampi(dificultad, 1, 10)
	# Subida moderada de la cantidad por sala (perseguidores 0.6 -> 0.7, tiradores 0.7 -> 0.8)
	# para que el juego deje de sentirse fácil, sin disparar el total.
	var chasers: int = 3 + roundi(d * 0.7) + (2 if key_room else 0)
	var shooters: int = 1 + roundi(d * 0.8) + (1 if key_room else 0)
	var tigers: int = maxi(0, roundi((d - 3) * 0.85))
	# El BonBonBum "gomelo" (embestida + fase 2 con el chicle) solo aparece en salas de
	# dificultad media/alta: a d<=4 da 0, así que NO sale en la dificultad 1 ni compite con la
	# aserción de tigres de test_graph.gd. Como solo se suma en dificultad alta, el total
	# difícil sigue siendo mayor que el fácil (hard_total > easy_total se mantiene).
	# NO se sube su coeficiente (0.5): ahora cada BonBonBum suelta 3 chicles al morir (FEAT-001),
	# así que subirlo multiplicaría demasiado la presión en pantalla.
	var bombombuns: int = maxi(0, roundi((d - 4) * 0.5))
	var wave: Dictionary = {"chaser": chasers, "shooter": shooters}
	if tigers > 0:
		wave["tiger"] = tigers
	if bombombuns > 0:
		wave["bombombun"] = bombombuns
	wave["interval"] = maxf(0.45, 1.1 - 0.06 * d)
	return wave


## Aplica el bufeo a un enemigo recién instanciado. Llamar ANTES de add_child (los enemigos
## copian max_health a health en su _ready).
static func apply(enemy: Object, _type: String, buffs: Dictionary) -> void:
	if enemy == null or buffs.is_empty():
		return
	var hp: float = buffs.get("health", 1.0)
	var speed: float = buffs.get("speed", 1.0)
	var dmg: float = buffs.get("damage", 1.0)
	var rate: float = buffs.get("fire_rate", 1.0)
	var tier: int = buffs.get("tier", 0)
	var contact_bonus: int = 1 if tier >= DAMAGE_BONUS_TIER else 0

	_mul_int(enemy, "max_health", hp)
	_mul_float(enemy, "move_speed", speed)
	_mul_int(enemy, "contact_damage", 1.0, contact_bonus)   # el golpe de contacto solo sube con el bono de nivel alto
	_mul_int(enemy, "land_damage", dmg)
	_mul_float(enemy, "contact_cooldown", 1.0 / rate)
	_mul_float(enemy, "leap_cooldown", 1.0 / rate)
	_mul_float(enemy, "aim_delay", 1.0 / rate)
	# El arma del tirador es un recurso compartido: se copia para no bufear a todos los demás.
	var weapon: Variant = enemy.get("weapon")
	if weapon is WeaponData:
		var copy: WeaponData = (weapon as WeaponData).duplicate() as WeaponData
		copy.fire_rate = (weapon as WeaponData).fire_rate * rate
		enemy.set("weapon", copy)


static func _mul_int(obj: Object, prop: String, mult: float, bonus: int = 0) -> void:
	var value: Variant = obj.get(prop)
	if value == null or typeof(value) != TYPE_INT:
		return
	var base: int = value
	obj.set(prop, maxi(1, roundi(base * mult) + (bonus if base > 0 else 0)))


static func _mul_float(obj: Object, prop: String, mult: float) -> void:
	var value: Variant = obj.get(prop)
	if value == null or typeof(value) != TYPE_FLOAT:
		return
	var base: float = value
	obj.set(prop, base * mult)
