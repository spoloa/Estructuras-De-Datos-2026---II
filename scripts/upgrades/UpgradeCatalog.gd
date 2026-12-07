class_name UpgradeCatalog
extends RefCounted
## Catálogo de mejoras: construye el árbol n-ario (NaryTree) con todas las armas, objetos
## y habilidades y sus 3 niveles.
##
## Para AGREGAR o BALANCEAR mejoras solo hay que editar las tablas de abajo (WEAPONS,
## CONSUMABLES, ABILITIES). Cada entrada es:
##   "Nombre del objeto": [ nivel 2, nivel 3 ]
## y cada nivel es:
##   {"name": ..., "desc": ..., "cost": XP, "mods": {"stat": valor_a_sumar}}
##
## El "Nombre del objeto" debe ser EXACTAMENTE el de su recurso (.tres):
##   armas       -> WeaponData.weapon_name      (Pistola, Escopeta, Bazuca, Bate)
##   objetos     -> ConsumableData.display_name (Corazón, Bomba)
##   habilidades -> AbilityData.display_name    (Dash)
##
## Stats que entiende el juego (las lee Player.gd a través de UpgradeManager.stat()):
##   armas:       damage, fire_rate, bullets_per_shot, blast_radius, melee_range,
##                pierce (cuántos enemigos más atraviesa cada bala),
##                bleed (daño por tic del SANGRADO rojo del Machete en cuerpo a cuerpo),
##                bleed_duration (segundos que dura el sangrado),
##                bleed_interval (segundos entre tic y tic del sangrado; por defecto 0.5),
##                poison (daño por tic de la infección/veneno verde en cuerpo a cuerpo),
##                poison_duration (segundos que dura la infección),
##                poison_interval (segundos entre tic y tic; por defecto 0.5)
##   objetos:     heal_amount, cooldown, damage, blast_radius,
##                flame_damage (daño del golpe inicial del vómito de la Cachaza),
##                flame_radius (radio del cono de llamas en píxeles),
##                flame_range (alcance hacia adelante del cono en píxeles),
##                flame_burn (daño por tic de la quemadura/DoT),
##                flame_burn_duration (segundos que dura la quemadura),
##                flame_burn_interval (segundos entre tic y tic de la quemadura),
##                flame_duration (segundos que vive el área de llamas),
##                blind_time (segundos de ceguera/borrosidad al vomitar)
##   habilidades: cooldown, dash_distance,
##                dash_phase (si es mayor que 0 el dash atraviesa balas y enemigos: "bomba de humo")
##   personaje:   max_health (vida máxima, base 5),
##                hurt_iframes (segundos de invencibilidad total tras recibir daño, base 0)
## El nivel 1 (base) es lo que ya está en los .tres y no tiene mods. El personaje no tiene
## recurso ni se recoge: su nivel 1 siempre se posee (ver UpgradeManager._has_item).

const WEAPONS: Dictionary = {
	"Pistola": [
		{"name": "Gatillo fino", "desc": "Dispara más rápido.", "cost": 15, "mods": {"fire_rate": 1.0}},
		{"name": "Punta hueca", "desc": "Cada bala hace +1 de daño.", "cost": 35, "mods": {"damage": 1}},
	],
	"Escopeta": [
		{"name": "Recámara rápida", "desc": "Dispara más del doble de rápido.", "cost": 25, "mods": {"fire_rate": 0.6}},
		{"name": "Doble cañón", "desc": "+4 perdigones y cada uno atraviesa un enemigo.", "cost": 45, "mods": {"bullets_per_shot": 4, "pierce": 1}},
	],
	"Bazuca": [
		{"name": "Ojiva grande", "desc": "Explosión más ancha y +3 de daño.", "cost": 25, "mods": {"blast_radius": 60.0, "damage": 3}},
		{"name": "Recarga turbo", "desc": "Dispara más seguido.", "cost": 45, "mods": {"fire_rate": 0.25}},
	],
	"Bate": [
		{"name": "Madera maciza", "desc": "+3 de daño por golpe.", "cost": 15, "mods": {"damage": 3}},
		{"name": "Swing amplio", "desc": "Más alcance y más cadencia.", "cost": 35, "mods": {"melee_range": 60.0, "fire_rate": 0.5}},
	],
	"Machete": [
		{"name": "Sangría", "desc": "Los cortes sangran más: +1 de daño por tic y duran más.", "cost": 20, "mods": {"bleed": 1, "bleed_duration": 1.5}},
		{"name": "Machete oxidado", "desc": "El óxido infecta la herida: el sangrado se vuelve veneno y pierden mucha más vida con el tiempo.", "cost": 45, "mods": {"poison": 2, "poison_duration": 4.0}},
	],
	"Sniper": [
	# Nivel 2: +15% Daño (de 27 a 31) y tiro certero que ignora la invulnerabilidad del tigre en el aire
	{"name": "Cañón Pes ado", "desc": "Dispara tiros certeros: +4 de daño y derriba al tigre de un tiro aunque esté saltando.", "cost": 150, "mods": {"damage": 4, "pierce_shield": 1}},
	# Nivel 3: Reducción de recarga de 7s a 5s (1/5 = 0.2, 1/7 = 0.1428. La diferencia es 0.057)
	{"name": "Cargador Rápido", "desc": "Reduce el tiempo de recarga de 7 a 5 segundos.", "cost": 250, "mods": {"fire_rate": 0.0571}},
	# Nivel 4: Perforación total y penetración de escudos
	{"name": "Bala Perforante", "desc": "Atraviesa enemigos y penetra los escudos (daño reducido al agente).", "cost": 400, "mods": {"pierce": 50, "pierce_shield": 1}}
	]
}


const CONSUMABLES: Dictionary = {
	"Corazón": [
		{"name": "Corazón fuerte", "desc": "Se recarga 3 segundos más rápido.", "cost": 15, "mods": {"cooldown": -3.0}},
		{"name": "Corazón doble", "desc": "Cura +1 corazón al usarlo.", "cost": 35, "mods": {"heal_amount": 1}},
	],
	"Bomba": [
		{"name": "Mecha corta", "desc": "Se recarga 6 segundos más rápido.", "cost": 20, "mods": {"cooldown": -6.0}},
		{"name": "Carga mayor", "desc": "+10 de daño y explosión más grande.", "cost": 40, "mods": {"damage": 10, "blast_radius": 60.0}},
	],
	"Cachaza": [
		{"name": "Trago doble", "desc": "Vomitas más fuego: +radio y +daño de las llamas.", "cost": 25, "mods": {"flame_radius": 60.0, "flame_range": 50.0, "flame_damage": 10}},
		{"name": "Aguardiente puro", "desc": "El vómito incendia de verdad: quemadura mucho más fuerte y larga, y la ceguera dura un poco menos.", "cost": 40, "mods": {"flame_burn": 4, "flame_burn_duration": 2.0, "flame_duration": 0.4, "blind_time": -0.2}},
	],
}

const ABILITIES: Dictionary = {
	"Plantita": [
		{"name": "Raíz profunda", "desc": "Se recarga 8 segundos más rápido y la cámara lenta dura 3 segundos más.", "cost": 25, "mods": {"cooldown": -8.0, "slow_duration": 3.0}},
		{"name": "Fumada gruesa", "desc": "Una nube verde te rodea mientras está activa: los enemigos dentro reciben 2 de daño por segundo.", "cost": 45, "mods": {"smoke_damage": 2.0, "smoke_radius": 230.0}},
	],
	"Dash": [
		{"name": "Piernas ligeras", "desc": "Se recarga 1 segundo más rápido.", "cost": 15, "mods": {"cooldown": -1.0}},
		{"name": "Bomba de humo", "desc": "Te vuelves humo: atraviesas balas y enemigos mientras te mueves.", "cost": 35, "mods": {"dash_phase": 1, "dash_distance": 60.0}},
	],
}

## Mejoras del propio personaje. El item_key es "Personaje" (siempre poseído en nivel 1).
const PLAYER: Dictionary = {
	"Personaje": [
		{"name": "Mas vida", "desc": "Sube tu vida maxima de 5 a 10.", "cost": 25, "mods": {"max_health": 5}},
		{"name": "Piel dura", "desc": "Al recibir daño quedas invencible 1 segundo.", "cost": 45, "mods": {"hurt_iframes": 1.0}},
	],
}


## Construye el árbol completo. Raíz -> categorías -> objeto base (nivel 1) -> nivel 2 -> nivel 3.
static func build_tree() -> NaryTree:
	var tree := NaryTree.new(UpgradeData.new("root", "Mejoras"))
	_add_category(tree, "Armas", UpgradeData.Kind.WEAPON, WEAPONS)
	_add_category(tree, "Objetos", UpgradeData.Kind.CONSUMABLE, CONSUMABLES)
	_add_category(tree, "Habilidades", UpgradeData.Kind.ABILITY, ABILITIES)
	_add_category(tree, "Personaje", UpgradeData.Kind.PLAYER, PLAYER)
	return tree


static func _add_category(tree: NaryTree, title: String, kind: UpgradeData.Kind, table: Dictionary) -> void:
	var category: NaryNode = tree.add_node(tree.root, UpgradeData.new("cat_" + title.to_lower(), title, UpgradeData.Kind.CATEGORY))
	for item_key in table:
		# Nivel 1: el objeto base (ya existe en el juego, no cuesta XP).
		var base_id: String = str(item_key).to_lower() + "_1"
		var node: NaryNode = tree.add_node(category, UpgradeData.new(base_id, item_key, kind, item_key, 1, 0, "Versión base."))
		# Niveles 2 y 3: cada uno cuelga del anterior.
		var levels: Array = table[item_key]
		for i in levels.size():
			var info: Dictionary = levels[i]
			var level: int = i + 2
			var data := UpgradeData.new(str(item_key).to_lower() + "_" + str(level), info["name"], kind, item_key, level, info["cost"], info["desc"], info["mods"])
			node = tree.add_node(node, data)
