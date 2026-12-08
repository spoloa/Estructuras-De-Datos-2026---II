extends Node
## Autoload "ItemDrop". Decide si un enemigo suelta un ítem al morir.
## OJO: Al ser Autoload, NO lleva "class_name ItemDrop" para no chocar con el nombre global.

# --- Probabilidades base (no cambian) ---
# Armas y dash ya NO caen de los enemigos: las armas son la recompensa de cada sala y el dash
# se entrega en las primeras salas (ver CampusRun). Por eso sus probabilidades son 0.
const _BASE_WEAPON: float = 0.0
const _BASE_BOMB: float = 0.16
const _BASE_DASH: float = 0.0
const _BASE_HEART: float = 0.18
const _BASE_CACHAZA: float = 0.12

# --- Probabilidades actuales (pueden cambiar por eventos) ---
var WEAPON_CHANCE: float = _BASE_WEAPON
var BOMB_CHANCE: float = _BASE_BOMB
var DASH_CHANCE: float = _BASE_DASH
var HEART_CHANCE: float = _BASE_HEART
var CACHAZA_CHANCE: float = _BASE_CACHAZA

## Armas que se pueden encontrar en el suelo
const DROP_WEAPONS := [
	preload("res://resources/weapons/Escopeta.tres"),
	preload("res://resources/weapons/Bazuca.tres"),
	preload("res://resources/weapons/Bate.tres"),
	preload("res://resources/weapons/Machete.tres"),
	preload("res://resources/weapons/Sniper.tres"),
]
## Bomba que se puede encontrar en el suelo.
const DROP_BOMB: ConsumableData = preload("res://resources/consumables/BombaObjeto.tres")
## Habilidad (dash) que se puede encontrar en el suelo.
const DROP_DASH: AbilityData = preload("res://resources/abilities/Dash.tres")
## Plantita (habilidad de cámara lenta con tinte verde). Como el dash, NO cae de los enemigos:
## solo aparece como recompensa de sala (ver CampusRun._ability_reward).
const DROP_PLANTITA: AbilityData = preload("res://resources/abilities/Plantita.tres")
## Parámetros del fuego de la Molotov del Capucho (sus bombas se convierten en molotovs).
const ABILITY_MOLOTOV: AbilityData = preload("res://resources/abilities/Molotov.tres")
const PERKS := preload("res://scripts/player/CharacterPerks.gd")
## Objeto usable que se puede encontrar en el suelo (corazón con cooldown).
const DROP_CONSUMABLE: ConsumableData = preload("res://resources/consumables/Corazon.tres")
## Cachaza: al usarla el jugador vomita un área flamígera (ver FLAME_VOMIT).
const DROP_CACHAZA: ConsumableData = preload("res://resources/consumables/Cachaza.tres")


## Máxima probabilidad TOTAL de que un enemigo suelte algo durante la "Hora del botín".
const MAX_TOTAL_CHANCE: float = 0.95
## true mientras hay un evento de botín activo (los ítems que caen brillan en dorado).
var loot_boost_active: bool = false


## Multiplica las probabilidades base (ej. 2.5 para multiplicar por 2.5 en "Hora del botín").
## La suma de todas las probabilidades nunca pasa de MAX_TOTAL_CHANCE, y se conserva la proporción
## entre ellas (antes, con multiplicadores altos, la suma pasaba de 1 y un tipo de ítem "se comía" al otro).
func set_chance_multiplier(mult: float) -> void:
	var heart_base: float = _BASE_HEART * PERKS.heart_drop_mult()   # Medicina: más corazones
	var base_total: float = _BASE_WEAPON + _BASE_BOMB + _BASE_DASH + heart_base + _BASE_CACHAZA
	var k: float = mult
	if base_total * k > MAX_TOTAL_CHANCE:
		k = MAX_TOTAL_CHANCE / base_total
	WEAPON_CHANCE = _BASE_WEAPON * k
	BOMB_CHANCE = _BASE_BOMB * k
	DASH_CHANCE = _BASE_DASH * k
	HEART_CHANCE = heart_base * k
	CACHAZA_CHANCE = _BASE_CACHAZA * k
	loot_boost_active = mult > 1.001

## Restaura las probabilidades a la normalidad.
func reset_chances() -> void:
	set_chance_multiplier(1.0)


## Tira los dados y, si toca, deja un ítem en la posición de source.
func try_drop(source: Node2D) -> void:
	var roll: float = randf()
	var item := ItemPickup.new()
	
	# Calculamos los límites acumulados basados en las variables actuales
	var limit_weapon: float = WEAPON_CHANCE
	var limit_bomb: float = limit_weapon + BOMB_CHANCE
	var limit_dash: float = limit_bomb + DASH_CHANCE
	var limit_heart: float = limit_dash + HEART_CHANCE
	var limit_cachaza: float = limit_heart + CACHAZA_CHANCE

	if roll < limit_weapon:
		var weapon: WeaponData = _pick_weapon(source)
		if weapon == null:
			item.free()
			return
		item.kind = ItemPickup.Kind.WEAPON
		item.weapon = weapon
	elif roll < limit_bomb:
		# Si ya llevas el máximo de bombas, cae un corazón en su lugar (y si tampoco, nada).
		var pick: ConsumableData = _first_not_full(source, [DROP_BOMB, DROP_CONSUMABLE])
		if pick == null:
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = pick
	elif roll < limit_dash:
		var player := _get_player(source)
		if (player != null and player.ability == DROP_DASH) or ItemPickup.is_on_floor(ItemPickup.Kind.ABILITY, DROP_DASH):
			item.free()
			return
		item.kind = ItemPickup.Kind.ABILITY
		item.ability = DROP_DASH
	elif roll < limit_heart:
		var pick2: ConsumableData = _first_not_full(source, [DROP_CONSUMABLE, DROP_BOMB])
		if pick2 == null:
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = pick2
	elif roll < limit_cachaza:
		if _stack_full(source, DROP_CACHAZA):
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = DROP_CACHAZA
	else:
		item.free()
		return

	if loot_boost_active:
		item.add_child(LootGlow.new())   # durante la Hora del botín, lo que cae brilla en dorado
	var position: Vector2 = source.global_position
	ItemPickup.register(item)
	source.get_tree().current_scene.add_child.call_deferred(item)
	item.set_deferred("global_position", position)


## Arma de recompensa por limpiar una sala: una que el jugador todavía no tenga.
## Regla: una de cada arma como máximo. Si el jugador ya tiene TODAS las armas del pool
## (no falta ninguna), devuelve null para que no salgan armas repetidas; CampusRun lo trata
## como "sin recompensa de arma" y no genera nada.
func pick_reward_weapon(player: Player) -> WeaponData:
	var missing: Array[WeaponData] = []
	for w in DROP_WEAPONS:
		if player == null or not player.inventory.contains(w):
			missing.append(w)
	if not missing.is_empty():
		return missing.pick_random()
	return null


## Elige al azar un arma de DROP_WEAPONS que el jugador todavía no tenga.
func _pick_weapon(source: Node2D) -> WeaponData:
	var player := _get_player(source)
	var candidates: Array[WeaponData] = []
	for w in DROP_WEAPONS:
		var already_has: bool = player != null and player.inventory.contains(w)
		if not already_has and not ItemPickup.is_on_floor(ItemPickup.Kind.WEAPON, w):
			candidates.append(w)
	if candidates.is_empty():
		return null
	return candidates.pick_random()


## El primer objeto de la lista del que el jugador todavía no lleva el máximo (null si todos están llenos).
func _first_not_full(source: Node2D, options: Array) -> ConsumableData:
	for data in options:
		if not _stack_full(source, data):
			return data
	return null


## Aro dorado que late bajo un ítem soltado durante la "Hora del botín".
class LootGlow extends Node2D:
	var _time: float = 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.5 + 0.5 * sin(_time * 6.0)
		draw_circle(Vector2.ZERO, 34.0 + 5.0 * pulse, Color(1.0, 0.85, 0.2, 0.16 + 0.12 * pulse))
		draw_arc(Vector2.ZERO, 34.0 + 5.0 * pulse, 0.0, TAU, 40, Color(1.0, 0.9, 0.35, 0.5), 2.0)


## true si el jugador ya lleva el máximo de unidades de ese objeto.
func _stack_full(source: Node2D, data: ConsumableData) -> bool:
	var player := _get_player(source)
	return player != null and player.get_consumable_count(data) >= Player.MAX_CONSUMABLE_STACK


## El jugador de la partida (null si no se encuentra).
func _get_player(source: Node2D) -> Player:
	return source.get_tree().get_first_node_in_group("player") as Player
