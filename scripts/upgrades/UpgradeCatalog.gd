class_name UpgradeCatalog
extends RefCounted
## Catálogo de mejoras: construye el árbol n-ario (NaryTree) con todas las armas, objetos,
## habilidades y el propio personaje, cada uno con sus 5 niveles.
##
## Para AGREGAR o BALANCEAR mejoras solo hay que editar las tablas de abajo (WEAPONS,
## CONSUMABLES, ABILITIES, PLAYER). Cada entrada es una LISTA con 4 niveles (del 2 al 5):
##   "Nombre del objeto": [ nivel 2, nivel 3, nivel 4, nivel 5 ]
## y cada nivel es:
##   {"name": ..., "desc": ..., "cost": XP, "mods": {"stat": valor_a_sumar}}
##
## El nivel 1 es la versión base (sin mods). _add_category encadena un nodo por entrada
## con level = i+2, así que una lista de 4 entradas da 5 niveles. stat() SUMA los mods de
## todos los niveles comprados en el camino, por eso los mods son valores incrementales.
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
##                hurt_iframes (segundos de invencibilidad total tras recibir daño, base 0),
##                move_speed (suma a la velocidad base del jugador, base 300)
## El nivel 1 (base) es lo que ya está en los .tres y no tiene mods. El personaje no tiene
## recurso ni se recoge: su nivel 1 siempre se posee (ver UpgradeManager._has_item).

const WEAPONS: Dictionary = {
	"Pistola": [
		{"name": "Gatillo fino", "desc": "Dispara más rápido.", "cost": 15, "mods": {"fire_rate": 1.0}},
		{"name": "Punta hueca", "desc": "Cada bala hace +1 de daño.", "cost": 35, "mods": {"damage": 1}},
		{"name": "Pólvora negra", "desc": "+2 de daño por bala.", "cost": 75, "mods": {"damage": 2}},
		{"name": "Ráfaga perforante", "desc": "Dispara aún más rápido y cada bala atraviesa un enemigo.", "cost": 130, "mods": {"fire_rate": 1.0, "pierce": 1}},
	],
	"Escopeta": [
		{"name": "Recámara rápida", "desc": "Dispara más del doble de rápido.", "cost": 25, "mods": {"fire_rate": 0.6}},
		{"name": "Doble cañón", "desc": "+4 perdigones y cada uno atraviesa un enemigo.", "cost": 45, "mods": {"bullets_per_shot": 4, "pierce": 1}},
		{"name": "Postas pesadas", "desc": "+1 de daño por perdigón y +2 perdigones.", "cost": 80, "mods": {"damage": 1, "bullets_per_shot": 2}},
		{"name": "Lluvia de plomo", "desc": "+3 perdigones y atraviesan 2 enemigos más.", "cost": 140, "mods": {"bullets_per_shot": 3, "pierce": 2}},
	],
	"Bazuca": [
		{"name": "Ojiva grande", "desc": "Explosión más ancha y +3 de daño.", "cost": 25, "mods": {"blast_radius": 60.0, "damage": 3}},
		{"name": "Recarga turbo", "desc": "Dispara más seguido.", "cost": 45, "mods": {"fire_rate": 0.25}},
		{"name": "Carga termobárica", "desc": "Explosión enorme y +5 de daño.", "cost": 85, "mods": {"blast_radius": 80.0, "damage": 5}},
		{"name": "Artillería pesada", "desc": "+8 de daño y recarga aún más rápida.", "cost": 150, "mods": {"damage": 8, "fire_rate": 0.3}},
	],
	"Bate": [
		{"name": "Madera maciza", "desc": "+3 de daño por golpe.", "cost": 15, "mods": {"damage": 3}},
		{"name": "Swing amplio", "desc": "Más alcance y más cadencia.", "cost": 35, "mods": {"melee_range": 60.0, "fire_rate": 0.5}},
		{"name": "Bate con clavos", "desc": "+5 de daño por golpe.", "cost": 75, "mods": {"damage": 5}},
		{"name": "Tornado de madera", "desc": "Mucho más alcance y cadencia brutal.", "cost": 130, "mods": {"melee_range": 90.0, "fire_rate": 0.6}},
	],
	"Machete": [
		{"name": "Sangría", "desc": "Los cortes sangran más: +1 de daño por tic y duran más.", "cost": 20, "mods": {"bleed": 1, "bleed_duration": 1.5}},
		{"name": "Machete oxidado", "desc": "El óxido infecta la herida: el sangrado se vuelve veneno y pierden mucha más vida con el tiempo.", "cost": 45, "mods": {"poison": 2, "poison_duration": 4.0}},
		{"name": "Filo serrado", "desc": "Cortes más profundos: la infección hace +1 de veneno por tic y los tics llegan más seguido.", "cost": 80, "mods": {"poison": 1, "poison_interval": -0.15}},
		{"name": "Veneno de barrio", "desc": "La infección es letal: +3 de veneno por tic y dura mucho más.", "cost": 135, "mods": {"poison": 3, "poison_duration": 3.0}},
	],
	"Sniper": [
	# Nivel 2: +4 de daño y tiro certero que ignora la invulnerabilidad del tigre en el aire.
	{"name": "Cañón Pes ado", "desc": "Dispara tiros certeros: +4 de daño y derriba al tigre de un tiro aunque esté saltando.", "cost": 150, "mods": {"damage": 4, "pierce_shield": 1}},
	# Nivel 3: Reducción de recarga de 7s a 5s (1/5 = 0.2, 1/7 = 0.1428. La diferencia es 0.0571).
	{"name": "Cargador Rápido", "desc": "Reduce el tiempo de recarga de 7 a 5 segundos.", "cost": 250, "mods": {"fire_rate": 0.0571}},
	# Nivel 4: Perforación total y penetración de escudos.
	{"name": "Bala Perforante", "desc": "Atraviesa enemigos y penetra los escudos (daño reducido al agente).", "cost": 400, "mods": {"pierce": 50, "pierce_shield": 1}},
	# Nivel 5: Munición de calibre monstruoso: muchísimo daño y recarga aún más corta.
	{"name": "Calibre antitanque", "desc": "+10 de daño y la recarga baja todavía más.", "cost": 650, "mods": {"damage": 10, "fire_rate": 0.0857}},
	]
}


const CONSUMABLES: Dictionary = {
	"Corazón": [
		{"name": "Corazón fuerte", "desc": "Se recarga 3 segundos más rápido.", "cost": 15, "mods": {"cooldown": -3.0}},
		{"name": "Corazón doble", "desc": "Cura +1 corazón al usarlo.", "cost": 35, "mods": {"heal_amount": 1}},
		{"name": "Corazón gigante", "desc": "Cura +1 corazón más al usarlo.", "cost": 75, "mods": {"heal_amount": 1}},
		{"name": "Latido eterno", "desc": "Cura +1 corazón y se recarga 3 segundos más rápido.", "cost": 130, "mods": {"heal_amount": 1, "cooldown": -3.0}},
	],
	"Bomba": [
		{"name": "Mecha corta", "desc": "Se recarga 6 segundos más rápido.", "cost": 20, "mods": {"cooldown": -6.0}},
		{"name": "Carga mayor", "desc": "+10 de daño y explosión más grande.", "cost": 40, "mods": {"damage": 10, "blast_radius": 60.0}},
		{"name": "Pólvora extra", "desc": "+15 de daño y explosión aún más ancha.", "cost": 85, "mods": {"damage": 15, "blast_radius": 70.0}},
		{"name": "Bomba de racimo", "desc": "+15 de daño y se recarga 5 segundos más rápido.", "cost": 150, "mods": {"damage": 15, "cooldown": -5.0}},
	],
	"Cachaza": [
		{"name": "Trago doble", "desc": "Vomitas más fuego: +radio y +daño de las llamas.", "cost": 25, "mods": {"flame_radius": 60.0, "flame_range": 50.0, "flame_damage": 10}},
		{"name": "Aguardiente puro", "desc": "El vómito incendia de verdad: quemadura mucho más fuerte y larga, y la ceguera dura un poco menos.", "cost": 40, "mods": {"flame_burn": 4, "flame_burn_duration": 2.0, "flame_duration": 0.4, "blind_time": -0.2}},
		{"name": "Fuego líquido", "desc": "Las llamas abarcan más y pegan más fuerte.", "cost": 85, "mods": {"flame_damage": 12, "flame_radius": 50.0, "flame_range": 40.0}},
		{"name": "Infierno embotellado", "desc": "Quemadura devastadora y más larga, y casi sin ceguera.", "cost": 150, "mods": {"flame_burn": 5, "flame_burn_duration": 2.0, "blind_time": -0.4}},
	],
}

const ABILITIES: Dictionary = {
	"Plantita": [
		{"name": "Raíz profunda", "desc": "Se recarga 8 segundos más rápido y la cámara lenta dura 3 segundos más.", "cost": 25, "mods": {"cooldown": -8.0, "slow_duration": 3.0}},
		{"name": "Fumada gruesa", "desc": "Una nube verde te rodea mientras está activa: los enemigos dentro reciben 2 de daño por segundo.", "cost": 45, "mods": {"smoke_damage": 2.0, "smoke_radius": 230.0}},
		{"name": "Siembra rápida", "desc": "Se recarga 6 segundos más rápido y la cámara lenta dura 2 segundos más.", "cost": 80, "mods": {"cooldown": -6.0, "slow_duration": 2.0}},
		{"name": "Selva tóxica", "desc": "La nube verde es más grande y hace +3 de daño por segundo.", "cost": 140, "mods": {"smoke_damage": 3.0, "smoke_radius": 60.0}},
	],
	"Dash": [
		{"name": "Piernas ligeras", "desc": "Se recarga 1 segundo más rápido.", "cost": 15, "mods": {"cooldown": -1.0}},
		{"name": "Bomba de humo", "desc": "Te vuelves humo: atraviesas balas y enemigos mientras te mueves.", "cost": 35, "mods": {"dash_phase": 1, "dash_distance": 60.0}},
		{"name": "Zancada larga", "desc": "El impulso llega mucho más lejos y se recarga más rápido.", "cost": 75, "mods": {"dash_distance": 80.0, "cooldown": -0.8}},
		{"name": "Teletransporte", "desc": "Cruzas media sala de un salto y casi sin espera.", "cost": 130, "mods": {"dash_distance": 100.0, "cooldown": -0.6}},
	],
}

## Mejoras del propio personaje. El item_key es "Personaje" (siempre poseído en nivel 1).
const PLAYER: Dictionary = {
	"Personaje": [
		{"name": "Mas vida", "desc": "Sube tu vida maxima de 5 a 10.", "cost": 25, "mods": {"max_health": 5}},
		{"name": "Piel dura", "desc": "Al recibir daño quedas invencible 1 segundo.", "cost": 45, "mods": {"hurt_iframes": 1.0}},
		{"name": "Pies ligeros", "desc": "Te mueves mucho más rápido (+80 de velocidad).", "cost": 80, "mods": {"move_speed": 80.0}},
		{"name": "Cuerpo de hierro", "desc": "+5 de vida máxima y medio segundo más de invencibilidad tras recibir daño.", "cost": 140, "mods": {"max_health": 5, "hurt_iframes": 0.5}},
	],
}


## Construye el árbol completo. Raíz -> categorías -> objeto base (nivel 1) -> niveles 2..5.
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
		# Niveles 2 a 5: cada uno cuelga del anterior.
		var levels: Array = table[item_key]
		for i in levels.size():
			var info: Dictionary = levels[i]
			var level: int = i + 2
			var data := UpgradeData.new(str(item_key).to_lower() + "_" + str(level), info["name"], kind, item_key, level, info["cost"], info["desc"], info["mods"])
			node = tree.add_node(node, data)
