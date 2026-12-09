extends Node
## Sonidos y música del juego.
##
## Se registra como Autoload con el nombre "AudioManager", por eso NO declara class_name.
##
## Uso:
##   AudioManager.play("shoot")                 efecto de sonido (varios a la vez)
##   AudioManager.play("hit", -4.0, 0.1)        volumen en dB y variación de tono (0.1 = ±10 %)
##   AudioManager.play_music("menu")            cambia la música con fundido
##   AudioManager.stop_music()
##
## Los archivos están en assets/sfx y assets/musica. Si falta alguno solo se avisa en consola.
##
## Los efectos suenan por el bus "Efectos" y la música por el bus "Musica" (ver AudioBuses.gd),
## así el menú de opciones puede regular el volumen general, el de la música y el de los efectos.

## Efectos: nombre -> archivo.
const SFX := {
	"shoot": "res://assets/sfx/shoot.wav",
	"swing": "res://assets/sfx/swing.wav",
	"hit": "res://assets/sfx/hit.wav",
	"enemy_die": "res://assets/sfx/enemy_die.wav",
	"player_hurt": "res://assets/sfx/player_hurt.wav",
	"player_death": "res://assets/sfx/player_death.wav",
	"pickup": "res://assets/sfx/pickup.wav",
	"click": "res://assets/sfx/click.wav",
	"wave_start": "res://assets/sfx/wave_start.wav",
	"wave_clear": "res://assets/sfx/wave_clear.wav",
	"explosion": "res://assets/sfx/explosion.wav",
	"combo": "res://assets/sfx/combo.wav",
	"victory": "res://assets/sfx/victory.wav",
	"defeat": "res://assets/sfx/defeat.wav",
	"shotgun": "res://assets/sfx/shotgun.wav",
	"bazooka": "res://assets/sfx/bazooka.wav",
	"sniper": "res://assets/sfx/sniper.wav",
	"dash": "res://assets/sfx/dash.wav",
	"plantita": "res://assets/sfx/plantita.wav",
	"plantita_fin": "res://assets/sfx/plantita_fin.wav",
	"smoke": "res://assets/sfx/smoke.wav",
	"heal": "res://assets/sfx/heal.wav",
	"wave_banner": "res://assets/sfx/wave_banner.wav",
	"stun_bang": "res://assets/sfx/stun_bang.wav",
	"gas_shot": "res://assets/sfx/gas_shot.wav",
	"gas_hiss": "res://assets/sfx/gas_hiss.wav",
	"event_start": "res://assets/sfx/event_start.wav",
}
## Música: nombre -> archivo.
const MUSIC := {
	"menu": "res://assets/musica/menu.wav",
	"game": "res://assets/musica/accion_terror.wav",
	"game_original": "res://assets/musica/bienvenidoalapatriamilagro.mp3",
	"game_ataque": "res://assets/musica/accion_ataque.wav",
	"game_hipnotica": "res://assets/musica/accion_hipnotica.wav",
	"boss": "res://assets/musica/accion_alerta.wav",
}
## Canciones que se mezclan durante la partida normal (NO incluye la del jefe). Suenan en orden
## aleatorio: salen todas una vez antes de repetir y nunca se repite la misma dos veces seguidas.
const GAME_PLAYLIST: Array[String] = ["game", "game_original", "game_ataque", "game_hipnotica"]
## Volumen de cada música en dB (ajusta aquí si alguna suena muy fuerte).
## (las pistas están niveladas para sonar parecido entre sí)
const MUSIC_VOLUME := {"menu": -6.0, "game": -3.0, "game_original": -1.0, "game_ataque": -3.5, "game_hipnotica": 0.0, "boss": -3.0}
## Cuántos efectos pueden sonar a la vez.
const POOL_SIZE: int = 14
## Segundos mínimos entre dos veces el mismo efecto (evita que 10 disparos suenen como ruido).
const MIN_REPEAT: float = 0.04

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _last_played: Dictionary = {}
var _music: AudioStreamPlayer
var _music_name: String = ""
var _music_tween: Tween
## Lista de canciones que se turnan (vacía = la música se repite en bucle).
var _playlist: Array[String] = []
## Canciones de la lista que aún no han sonado en esta vuelta (se reparte al azar).
var _bag: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue sonando con el juego en pausa
	AudioBuses.ensure()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = AudioBuses.SFX
		add_child(player)
		_pool.append(player)
	_music = AudioStreamPlayer.new()
	_music.bus = AudioBuses.MUSIC
	add_child(_music)
	# La música es un bucle: al terminar vuelve a empezar (sirve para .wav y .mp3).
	_music.finished.connect(func() -> void:
		if _music_name == "":
			return
		if _playlist.size() > 1:
			_play_next_in_playlist()   # con lista: sigue la siguiente canción
		else:
			_music.play())


## Reproduce un efecto. volume_db: 0 = normal, negativo = más bajo. pitch_variation: variación aleatoria de tono.
func play(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _get_stream(sound, SFX)
	if stream == null:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sound, -1.0)) < MIN_REPEAT:
		return
	_last_played[sound] = now
	var player: AudioStreamPlayer = _free_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.1, pitch * (1.0 + randf_range(-pitch_variation, pitch_variation)))
	player.play()


## Cambia la música con un fundido corto. Si ya suena esa, no hace nada.
func play_music(music_name: String, fade_time: float = 0.6) -> void:
	if not _playlist.has(music_name):
		_playlist = []   # una música suelta (por ejemplo la del menú) cancela la lista
	if music_name == _music_name and _music.playing:
		return
	var stream: AudioStream = _get_stream(music_name, MUSIC)
	if stream == null:
		return
	_music_name = music_name
	# En la lista cada canción suena UNA vez y pasa a la siguiente: si el .wav está importado en bucle
	# se usa una copia sin bucle (así "finished" se emite y la lista avanza).
	if _playlist.size() > 1 and stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
		stream = stream.duplicate()
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween()
	if _music.playing:
		_music_tween.tween_property(_music, "volume_db", -40.0, fade_time * 0.5)
	_music_tween.tween_callback(func() -> void:
		_music.stream = stream
		_music.volume_db = -40.0
		_music.play())
	_music_tween.tween_property(_music, "volume_db", float(MUSIC_VOLUME.get(music_name, 0.0)), fade_time * 0.5)


## Empieza a mezclar las canciones de la lista (una al azar ahora y, al terminar cada una, otra distinta).
## Si ya suena una de la lista no la corta.
func play_playlist(names: Array[String], fade_time: float = 0.6) -> void:
	_playlist = names.duplicate()
	if _playlist.is_empty():
		return
	if _music.playing and _playlist.has(_music_name):
		return
	_bag.clear()
	play_music(_next_random(""), fade_time)


func _play_next_in_playlist() -> void:
	play_music(_next_random(_music_name), 0.8)


## Saca la siguiente canción de la "bolsa" (todas barajadas); al vaciarse se vuelve a llenar y se evita
## que la primera de la nueva vuelta sea la que acaba de sonar.
func _next_random(last: String) -> String:
	if _bag.is_empty():
		_bag = _playlist.duplicate()
		_bag.shuffle()
		if _bag.size() > 1 and _bag[0] == last:
			_bag.reverse()
	return _bag.pop_front()


## Apaga la música con un fundido.
func stop_music(fade_time: float = 0.8) -> void:
	_music_name = ""
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -40.0, fade_time)
	_music_tween.tween_callback(_music.stop)


## Nombre de la música que suena ("" si ninguna).
func current_music() -> String:
	return _music_name


## Carga (y recuerda) un sonido. Devuelve null si el nombre o el archivo no existen.
func _get_stream(sound: String, table: Dictionary) -> AudioStream:
	if not table.has(sound):
		push_warning("AudioManager: no existe el sonido '%s'" % sound)
		return null
	var path: String = table[sound]
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
		_make_loop(_streams[path])
		if _streams[path] == null:
			push_warning("AudioManager: falta el archivo %s" % path)
	return _streams[path]


## Refuerzo del bucle de un .wav sin comprimir (PCM). Lo normal es que el bucle ya venga del
## archivo .import (edit/loop_mode = Forward, compress/mode = Disabled). Si el .wav se importó
## comprimido no se toca: en ese caso el bucle lo hace la señal "finished" (con un hueco mínimo).
func _make_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV and table_is_music(stream):
		var wav: AudioStreamWAV = stream
		if wav.format == AudioStreamWAV.FORMAT_16_BITS:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = wav.data.size() / (4 if wav.stereo else 2)


## true si el stream pertenece a la tabla de música (los efectos no hacen bucle).
func table_is_music(stream: AudioStream) -> bool:
	for path in MUSIC.values():
		if stream.resource_path == path:
			return true
	return false


## Un reproductor libre del grupo; si todos están ocupados, reutiliza el más antiguo.
func _free_player() -> AudioStreamPlayer:
	for player in _pool:
		if not player.playing:
			return player
	return _pool[0]
