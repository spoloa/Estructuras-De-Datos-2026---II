extends RefCounted
## Desbloqueo de personajes por misiones sencillas (se guarda por perfil en user://skins.cfg).
## No usa class_name a propósito (se carga con preload), igual que Skins.gd.
##
## - "clasico" (El Parcero) y "parcera" (La Parcera) vienen desbloqueados y no llevan habilidad.
## - Los demás se desbloquean al cumplir su misión. El progreso se acumula entre partidas.
##
## Modos de una misión:
##   "sum"  = se suma entre partidas (ej. "Usa 5 corazones").
##   "max"  = cuenta el mejor valor logrado en UNA partida (ej. "Llega a 100 de XP en una partida").

const SAVE_PATH := "user://skins.cfg"
const DEFAULT_IDS: Array[String] = ["clasico", "parcera"]

## skin -> misión. "goal" es la meta y "stat" el contador que la alimenta.
const MISSIONS: Dictionary = {
	"capucho": {"stat": "dashes_used", "goal": 10, "mode": "sum", "text": "Usa el dash 10 veces"},
	"primera_linea": {"stat": "rooms_no_damage", "goal": 3, "mode": "max", "text": "Limpia 3 salas seguidas sin recibir daño"},
	"medicina": {"stat": "hearts_used", "goal": 5, "mode": "sum", "text": "Usa 5 corazones"},
	"hacker": {"stat": "keys_collected", "goal": 3, "mode": "sum", "text": "Recoge 3 pedazos de llave"},
	"profesor": {"stat": "xp_run", "goal": 100, "mode": "max", "text": "Llega a 100 de XP en una partida"},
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


## ¿Ya eligió el personaje inicial este perfil? (sin elegir no se puede jugar)
static func has_chosen() -> bool:
	return bool(_load().get_value("chosen", _key(), false))


static func mark_chosen() -> void:
	var cfg := _load()
	cfg.set_value("chosen", _key(), true)
	cfg.save(SAVE_PATH)


## Informa de un avance. Devuelve la lista de ids de personajes que se acaban de desbloquear.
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
		var old: int = int(cfg.get_value("progress", pkey, 0))
		var now: int = old + value if String(m["mode"]) == "sum" else maxi(old, value)
		if now != old:
			cfg.set_value("progress", pkey, now)
			changed = true
		if now >= int(m["goal"]):
			cfg.set_value("unlocked", skey, true)
			unlocked_now.append(String(skin_id))
			changed = true
	if changed:
		cfg.save(SAVE_PATH)
	return unlocked_now
