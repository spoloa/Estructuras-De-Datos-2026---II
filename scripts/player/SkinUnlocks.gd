extends RefCounted
## Desbloqueo de personajes por misiones sencillas (se guarda por perfil en user://skins.cfg).
## No usa class_name a propósito (se carga con preload), igual que Skins.gd.
##
## - Solo "clasico" (El Parcero) viene desbloqueado y no lleva habilidad.
## - Los demás (incluida La Parcera) se desbloquean al cumplir su misión; La Parcera es la más fácil. El progreso se acumula entre partidas.
##
## TODAS las misiones se tienen que cumplir en UNA sola partida: el progreso cuenta lo que llevas en la
## partida actual y se reinicia a 0 al empezar una partida nueva y al perder (reset_progress).
## Una vez desbloqueado, el personaje queda desbloqueado para siempre.

const SAVE_PATH := "user://skins.cfg"
const DEFAULT_IDS: Array[String] = ["clasico"]

## skin -> misión. "goal" es la meta y "stat" el contador que la alimenta.
const MISSIONS: Dictionary = {
	# La más fácil: el primer personaje que se desbloquea.
	"parcera": {"stat": "enemies_killed", "goal": 10, "text": "Elimina 10 enemigos en una partida"},
	"medicina": {"stat": "hearts_used", "goal": 8, "text": "Usa 8 corazones en una partida"},
	"capucho": {"stat": "dashes_used", "goal": 25, "text": "Usa el dash 25 veces en una partida"},
	"hacker": {"stat": "keys_collected", "goal": 5, "text": "Consigue las 5 provisiones (snacks) en una partida"},
	"profesor": {"stat": "xp_run", "goal": 300, "text": "Llega a 300 de XP en una partida"},
	"primera_linea": {"stat": "rooms_no_damage", "goal": 5, "text": "Limpia 5 salas seguidas sin recibir daño"},
}


static func _key() -> String:
	var n: String = String(PlayerProfile.nickname)
	return n if n != "" else "_sin_nombre"


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)   # si no existe todavía, empieza vacío
	return cfg


static func has_mission(skin_id: String) -> bool:
	return MISSIONS.has(skin_id)


static func mission_text(skin_id: String) -> String:
	return String(MISSIONS[skin_id]["text"]) if MISSIONS.has(skin_id) else ""


static func goal(skin_id: String) -> int:
	return int(MISSIONS[skin_id]["goal"]) if MISSIONS.has(skin_id) else 0


static func progress(skin_id: String) -> int:
	if not MISSIONS.has(skin_id):
		return 0
	var v: int = int(_load().get_value("progress", "%s/%s" % [_key(), MISSIONS[skin_id]["stat"]], 0))
	return mini(v, goal(skin_id))


static func is_unlocked(skin_id: String) -> bool:
	if DEFAULT_IDS.has(skin_id):
		return true
	if not MISSIONS.has(skin_id):
		return false
	return bool(_load().get_value("unlocked", "%s/%s" % [_key(), skin_id], false))


## Truco "volamos": desbloquea TODOS los personajes de este perfil de golpe (sin pasar las misiones).
## Devuelve los ids que se acaban de desbloquear.
static func unlock_all() -> Array[String]:
	var cfg := _load()
	var now: Array[String] = []
	for skin_id in MISSIONS:
		var skey := "%s/%s" % [_key(), skin_id]
		if not bool(cfg.get_value("unlocked", skey, false)):
			cfg.set_value("unlocked", skey, true)
			now.append(String(skin_id))
	cfg.save(SAVE_PATH)
	return now


## Reinicia el progreso de las misiones de este perfil (al empezar una partida y al perder).
## Los personajes ya desbloqueados se quedan desbloqueados.
static func reset_progress() -> void:
	var cfg := _load()
	var prefix := "%s/" % _key()
	if cfg.has_section("progress"):
		for k in cfg.get_section_keys("progress"):
			if String(k).begins_with(prefix):
				cfg.set_value("progress", k, 0)
	cfg.save(SAVE_PATH)


## Informa del progreso de la partida actual: 'value' es el total que llevas en esta partida
## (no un incremento). Devuelve la lista de ids de personajes que se acaban de desbloquear.
static func report(stat: String, value: int) -> Array[String]:
	var unlocked_now: Array[String] = []
	var cfg := _load()
	var changed := false
	for skin_id in MISSIONS:
		var m: Dictionary = MISSIONS[skin_id]
		if String(m["stat"]) != stat:
			continue
		var skey := "%s/%s" % [_key(), skin_id]
		if bool(cfg.get_value("unlocked", skey, false)):
			continue
		var pkey := "%s/%s" % [_key(), stat]
		if int(cfg.get_value("progress", pkey, 0)) != value:
			cfg.set_value("progress", pkey, value)
			changed = true
		if value >= int(m["goal"]):
			cfg.set_value("unlocked", skey, true)
			unlocked_now.append(String(skin_id))
			changed = true
	if changed:
		cfg.save(SAVE_PATH)
	return unlocked_now
