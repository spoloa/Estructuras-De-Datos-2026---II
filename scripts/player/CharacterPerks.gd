extends RefCounted
## Ventajas propias de cada personaje (se cargan con preload, sin class_name).
## Player.gd pone aquí quién es el personaje activo al empezar la partida.
##
##   capucho       -> habilidad Molotov (la equipa Player.gd al empezar)
##   primera_linea -> habilidad Escudo de caneca (la equipa Player.gd al empezar)
##   medicina      -> más probabilidad de que los enemigos suelten corazones
##   hacker        -> las balas y cohetes de TODAS las armas vuelan más rápido (el alcance no cambia)
##   profesor      -> los enemigos sueltan el doble de XP
##   parcera       -> muy hábil con la pistola: dispara 50 % más rápido y +1 de daño
##   clasico       -> sin ventajas

const HEART_DROP_MULT: float = 2.0   # Medicina: x2 de probabilidad de corazón
const BULLET_SPEED_MULT: float = 1.4 # Hacker: +40 % de velocidad de balas
const XP_DROP_MULT: float = 2.0      # Profe: x2 de XP por enemigo
const PISTOL_RATE_MULT: float = 1.5  # Parcera: la pistola dispara 50 % más rápido
const PISTOL_BONUS_DAMAGE: int = 1   # Parcera: +1 de daño con la pistola
const PISTOL_NAME: String = "Pistola"

static var current: String = ""


static func heart_drop_mult() -> float:
	return HEART_DROP_MULT if current == "medicina" else 1.0


static func bullet_speed_mult() -> float:
	return BULLET_SPEED_MULT if current == "hacker" else 1.0


static func pistol_rate_mult(weapon_name: String) -> float:
	return PISTOL_RATE_MULT if current == "parcera" and weapon_name == PISTOL_NAME else 1.0


static func pistol_bonus_damage(weapon_name: String) -> int:
	return PISTOL_BONUS_DAMAGE if current == "parcera" and weapon_name == PISTOL_NAME else 0


static func xp_drop_mult() -> float:
	return XP_DROP_MULT if current == "profesor" else 1.0


## Texto que se muestra para un objeto o su mejora: para el Capucho las bombas son "Molotov"
## (nombre del objeto y textos de sus mejoras). Para los demás personajes devuelve el texto igual.
## Solo cambia lo que se ve: las estadísticas y mejoras internas siguen llamándose "Bomba".
static func item_label(text: String) -> String:
	if current != "capucho":
		return text
	# "Bomba de humo" es una mejora del Dash: no se toca.
	return text.replace("Bomba de humo", "\u0001").replace("explosión más grande", "fuego más grande").replace("Bomba", "Molotov").replace("\u0001", "Bomba de humo")
