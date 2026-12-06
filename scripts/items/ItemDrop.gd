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
## Objeto usable que se puede encontrar en el suelo (corazón con cooldown).
const DROP_CONSUMABLE: ConsumableData = preload("res://resources/consumables/Corazon.tres")
## Cachaza: al usarla el jugador vomita un área flamígera (ver FLAME_VOMIT).
const DROP_CACHAZA: ConsumableData = preload("res://resources/consumables/Cachaza.tres")


## Multiplica las probabilidades base (ej. 2.0 para duplicar en "Hora del botín").
func set_chance_multiplier(mult: float) -> void:
	WEAPON_CHANCE = _BASE_WEAPON * mult
	BOMB_CHANCE = _BASE_BOMB * mult
	DASH_CHANCE = _BASE_DASH * mult
	HEART_CHANCE = _BASE_HEART * mult
	CACHAZA_CHANCE = _BASE_CACHAZA * mult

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
		if _stack_full(source, DROP_BOMB):
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = DROP_BOMB
	elif roll < limit_dash:
		var player := _get_player(source)
		if (player != null and player.ability == DROP_DASH) or ItemPickup.is_on_floor(ItemPickup.Kind.ABILITY, DROP_DASH):
			item.free()
			return
		item.kind = ItemPickup.Kind.ABILITY
		item.ability = DROP_DASH
	elif roll < limit_heart:
		if _stack_full(source, DROP_CONSUMABLE):
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = DROP_CONSUMABLE
	elif roll < limit_cachaza:
		if _stack_full(source, DROP_CACHAZA):
			item.free()
			return
		item.kind = ItemPickup.Kind.CONSUMABLE
		item.consumable = DROP_CACHAZA
	else:
		item.free()
		return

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


## true si el jugador ya lleva el máximo de unidades de ese objeto.
func _stack_full(source: Node2D, data: ConsumableData) -> bool:
	var player := _get_player(source)
	return player != null and player.get_consumable_count(data) >= Player.MAX_CONSUMABLE_STACK


## El jugador de la partida (null si no se encuentra).
func _get_player(source: Node2D) -> Player:
	return source.get_tree().get_first_node_in_group("player") as Player
