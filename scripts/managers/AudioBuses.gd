class_name AudioBuses
extends RefCounted
## Buses de audio del juego: "Master" (general), "Musica" y "Efectos".
##
## Los dos últimos se crean por código (no hace falta tocar el panel de Audio de Godot) y
## mandan su sonido al Master. Así el volumen general baja todo, y la música y los efectos
## se pueden regular por separado.
##
## Los volúmenes se manejan como número de 0.0 (silencio) a 1.0 (volumen original).

const MASTER: String = "Master"
const MUSIC: String = "Musica"
const SFX: String = "Efectos"


## Crea los buses Musica y Efectos si todavía no existen (se puede llamar varias veces).
static func ensure() -> void:
	for bus_name in [MUSIC, SFX]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, MASTER)


## Pone el volumen de un bus (0.0 a 1.0). En 0 queda silenciado.
static func set_linear(bus_name: String, value: float) -> void:
	ensure()
	var index: int = AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	value = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


## Volumen actual de un bus (0.0 a 1.0).
static func get_linear(bus_name: String) -> float:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index == -1 or AudioServer.is_bus_mute(index):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(index)), 0.0, 1.0)
