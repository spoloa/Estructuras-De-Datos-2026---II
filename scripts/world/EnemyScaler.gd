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


## Umbrales de dificultad a partir de los cuales cada enemigo "especial" puede aparecer.
## (Igual que el diseño original: tigres a media/alta, BonBonBum a alta.) Esto mantiene
## test_graph.gd verde: composition(1) nunca tiene tiger ni bombombun.
const TIGER_MIN_DIFFICULTY: int = 4
const BOMBOMBUN_MIN_DIFFICULTY: int = 5
## El EnemigoCalvo (mini-jefe que invoca enjambres de esbirros) solo aparece en salas difíciles.
## Está por encima del BonBonBum: nunca sale en dificultad baja, así test_graph.gd (que llama
## composition(1)) sigue verde. Se añade como UN enemigo extra (como mucho 1), no se resta de
## chaser/shooter, así que no descuadra los totales que comprueba el test. Bajado de 6 a 5 y ahora
## también puede salir fuera del arquetipo 'total' (en salas difíciles) para que se vea más seguido.
const CALVO_MIN_DIFFICULTY: int = 5
## A partir de esta dificultad una sala siempre usa el arquetipo 'total' (todos los tipos),
## igual que las salas-llave (key_room). Así la dificultad 10 incluye tigre y BonBonBum.
const TOTAL_ARCHETYPE_MIN_DIFFICULTY: int = 9


## Qué enemigos salen en una sala de esa dificultad (formato de las oleadas de WaveManager).
##
## Frente 5a: la MEZCLA varía por sala según un "arquetipo" elegido con una semilla estable
## (room_seed). El TOTAL de enemigos sigue atado a la dificultad (no cambia el ritmo global,
## solo el reparto entre tipos) y el 'interval' se conserva igual (maxf(0.45, 1.1-0.06*d)).
##
## Arquetipos:
##   - 'enjambre'        : casi todo perseguidores (muchos), pocos tiradores.
##   - 'francotiradores' : mayoría tiradores, algunos perseguidores.
##   - 'caceria'         : tigres (si la dificultad los permite) + algunos perseguidores.
##   - 'dulce'           : BonBonBumes (si la dificultad los permite) + algo de relleno.
##   - 'total'           : todos los tipos disponibles a esa dificultad (salas duras y key_room).
##
## Reglas clave (para no romper test_graph.gd, que llama composition(1) y composition(10) SIN
## room_seed, es decir con room_seed=0):
##   - La dificultad 1 SIEMPRE usa 'enjambre' (sin tigres ni BonBonBum).
##   - Las salas de dificultad muy alta (>= TOTAL_ARCHETYPE_MIN_DIFFICULTY) y las key_room
##     SIEMPRE usan 'total' (con tigre y BonBonBum porque la dificultad lo permite).
##   - Tigres solo desde TIGER_MIN_DIFFICULTY y BonBonBum solo desde BOMBOMBUN_MIN_DIFFICULTY.
static func composition(dificultad: int, key_room: bool = false, room_seed: int = 0) -> Dictionary:
	var d: int = clampi(dificultad, 1, 10)
	var rng := RandomNumberGenerator.new()
	if room_seed == 0:
		rng.seed = d   # determinista por defecto (test_graph depende de ello)
	else:
		rng.seed = room_seed

	# Total base de enemigos por sala, coherente con la dificultad (misma escala que el diseño
	# anterior: chasers 3+0.7d, shooters 1+0.8d, y el extra de key_room). El arquetipo reparte
	# ESTE total entre los tipos; no infla el ritmo global.
	var base_chasers: int = 3 + roundi(d * 0.7)
	var base_shooters: int = 1 + roundi(d * 0.8)
	var key_extra: int = 3 if key_room else 0
	var total: int = base_chasers + base_shooters + key_extra

	var allow_tiger: bool = d >= TIGER_MIN_DIFFICULTY
	var allow_bombombun: bool = d >= BOMBOMBUN_MIN_DIFFICULTY

	# Elegir arquetipo.
	var archetype: String
	if d <= 1:
		archetype = "enjambre"   # dificultad mínima: solo perseguidores (sin tigre/BonBonBum)
	elif key_room or d >= TOTAL_ARCHETYPE_MIN_DIFFICULTY:
		archetype = "total"      # pico de dificultad: todos los tipos disponibles
	else:
		# Sorteo PONDERADO de arquetipos: a mayor dificultad, los arquetipos con tipos especiales
		# ('caceria', 'dulce', 'total') pesan más, para que tigres/BonBonBumes salgan con
		# regularidad en vez de depender de un sorteo uniforme donde casi siempre caía chaser+shooter.
		var options: Array[String] = []
		var weights: Array[float] = []
		options.append("enjambre");        weights.append(2.0)
		options.append("francotiradores"); weights.append(2.0)
		if allow_tiger:
			options.append("caceria");  weights.append(2.0 + 0.6 * (d - TIGER_MIN_DIFFICULTY))
		if allow_bombombun:
			options.append("dulce");    weights.append(2.0 + 0.6 * (d - BOMBOMBUN_MIN_DIFFICULTY))
		options.append("total");        weights.append(1.5 + 0.7 * (d - 2))
		archetype = _weighted_pick(rng, options, weights)

	var chasers: int = 0
	var shooters: int = 0
	var tigers: int = 0
	var bombombuns: int = 0

	match archetype:
		"enjambre":
			shooters = maxi(0, roundi(total * 0.15))
			chasers = maxi(1, total - shooters)
		"francotiradores":
			chasers = maxi(1, roundi(total * 0.3))
			shooters = maxi(1, total - chasers)
		"caceria":
			tigers = maxi(1, roundi((d - TIGER_MIN_DIFFICULTY + 1) * 0.85)) if allow_tiger else 0
			shooters = maxi(0, roundi(total * 0.2))
			chasers = maxi(1, total - shooters - tigers)
		"dulce":
			bombombuns = maxi(1, roundi((d - BOMBOMBUN_MIN_DIFFICULTY + 1) * 0.5)) if allow_bombombun else 0
			shooters = maxi(0, roundi(total * 0.25))
			chasers = maxi(1, total - shooters - bombombuns)
		_:  # "total": todos los tipos permitidos a esta dificultad
			tigers = maxi(1, roundi((d - TIGER_MIN_DIFFICULTY + 1) * 0.85)) if allow_tiger else 0
			bombombuns = maxi(1, roundi((d - BOMBOMBUN_MIN_DIFFICULTY + 1) * 0.5)) if allow_bombombun else 0
			shooters = maxi(1, roundi((total - tigers - bombombuns) * 0.45))
			chasers = maxi(1, total - shooters - tigers - bombombuns)

	# "Sprinkle": aunque el arquetipo no sea el especial, una sala de dificultad media-alta puede
	# traer igual 1-2 de un tipo especial PERMITIDO (tigre o BonBonBum), reemplazando a algunos
	# chasers para no inflar el total. Así el jugador ve tigres/BonBonBumes con regularidad sin
	# depender solo del arquetipo. Nunca toca la dificultad 1 ('enjambre', sin tipos permitidos) ni
	# 'total' (que ya los trae), así composition(1) sigue sin tiger/bombombun.
	if archetype != "total" and chasers > 1:
		if allow_tiger and tigers == 0 and rng.randf() < 0.45:
			var extra_t: int = mini(maxi(1, roundi((d - TIGER_MIN_DIFFICULTY + 1) * 0.4)), chasers - 1)
			tigers += extra_t
			chasers -= extra_t
		if allow_bombombun and bombombuns == 0 and chasers > 1 and rng.randf() < 0.4:
			var extra_b: int = mini(1 + (1 if d >= 8 else 0), chasers - 1)
			bombombuns += extra_b
			chasers -= extra_b

	# EnemigoCalvo: mini-jefe que invoca enjambres. Se añade como UN extra (nunca se resta de los
	# demás tipos) y a lo sumo 1 por sala (cada calvo ya llena la sala de esbirros). Sale a partir
	# de CALVO_MIN_DIFFICULTY: seguro-elegible en el arquetipo 'total', y también en otros
	# arquetipos de dificultad alta con cierta probabilidad. Usa el mismo rng sembrado por sala, así
	# es reproducible y nunca aparece en dificultad baja (d=1 usa 'enjambre', test_graph sigue verde).
	var calvos: int = 0
	if d >= CALVO_MIN_DIFFICULTY:
		var calvo_chance: float
		if archetype == "total":
			# A mayor dificultad, más probable que la sala traiga un calvo (de ~60% a ~100%).
			calvo_chance = clampf(0.6 + 0.1 * (d - CALVO_MIN_DIFFICULTY), 0.0, 1.0)
		else:
			# Fuera de 'total': probabilidad menor pero real, creciente con la dificultad.
			calvo_chance = clampf(0.12 + 0.05 * (d - CALVO_MIN_DIFFICULTY), 0.0, 0.5)
		if rng.randf() < calvo_chance:
			calvos = 1

	# Gasolinero (línea de fuego): desde la dificultad 2, tomando el lugar de algunos perseguidores
	# para no inflar el total de la sala. A d=1 no aparece (test_graph usa composition(1) sin él).
	var gasolineros: int = 0
	if d >= 2:
		gasolineros = mini(maxi(0, roundi((d - 1) * 0.5)), maxi(0, chasers - 1))
		chasers -= gasolineros
	var wave: Dictionary = {"chaser": chasers, "shooter": shooters}
	if gasolineros > 0:
		wave["gasolinero"] = gasolineros
	if tigers > 0:
		wave["tiger"] = tigers
	if bombombuns > 0:
		wave["bombombun"] = bombombuns
	if calvos > 0:
		wave["calvo"] = calvos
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


## Elige un elemento de 'options' con probabilidad proporcional a 'weights' (pesos negativos o 0
## se tratan como mínimos muy pequeños). Usa el rng sembrado para que sea reproducible por sala.
static func _weighted_pick(rng: RandomNumberGenerator, options: Array[String], weights: Array[float]) -> String:
	var total_w: float = 0.0
	for w in weights:
		total_w += maxf(0.01, w)
	var r: float = rng.randf() * total_w
	var acc: float = 0.0
	for i in options.size():
		acc += maxf(0.01, weights[i])
		if r <= acc:
			return options[i]
	return options[options.size() - 1]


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
