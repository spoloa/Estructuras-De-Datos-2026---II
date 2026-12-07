extends Node2D
## Puente de señales de la escena Main.

@onready var wave_manager: WaveManager = $WaveManager
@onready var timeline: EventTimeline = $EventTimeline
@export var hud: Control # Control es el padre de Label, así que funcionará

func _ready() -> void:
	randomize() # <--- Agrega esta línea para que Godot genere una semilla nueva cada vez
	
	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.wave_completed.connect(_on_wave_completed)
	timeline.event_started.connect(_on_event_started)
	timeline.event_ended.connect(_on_event_ended)
	timeline.loot_multiplier_changed.connect(_on_loot_multiplier_changed)

## El HUD de verdad (el del grupo "hud"). La variable "hud" de arriba apunta a un Label de la escena,
## que no tiene los métodos de los eventos; por eso el panel de eventos no aparecía.
func _get_game_hud() -> Node:
	var h: Node = get_tree().get_first_node_in_group("hud")
	if h != null and h.has_method("add_event_ui"):
		return h
	return null

func _on_wave_started(number: int) -> void:
	timeline.start_wave(_events_for_wave(number))

func _on_wave_completed(_number: int) -> void:
	timeline.stop()
	ItemDrop.reset_chances()

func _on_event_started(id: String, data: Dictionary) -> void:
	var nombre = data.get("nombre", "¡EVENTO ESPECIAL!")
	EventBanner.show_event(get_tree(), nombre, String(data.get("type", "")))   # aviso corto y llamativo
	
	var game_hud: Node = _get_game_hud()
	if game_hud != null:
		# Calculamos la duración y se la pasamos al HUD
		var duration = float(data.get("end_sec", 0.0)) - float(data.get("start_sec", 0.0))
		game_hud.add_event_ui(id, nombre, duration, String(data.get("type", "")))
		
		# NOTA: Quité el hud.show_event_banner(nombre) para que no salga el letrero gigante.
	print("[Main] Inicia: ", nombre)

func _on_event_ended(id: String, data: Dictionary) -> void:
	var game_hud: Node = _get_game_hud()
	if game_hud != null:
		game_hud.remove_event_ui(id) # Lo borra de la pantalla
		
	# Las probabilidades de botín las recalcula el EventTimeline al terminar cada evento.

func _on_loot_multiplier_changed(mult: float) -> void:
	ItemDrop.set_chance_multiplier(mult)

# --- GENERADOR ROGUELIKE ---
func _events_for_wave(number: int) -> Array:
	# Oleada 1: Cero eventos, para que el jugador aprenda
	if number == 1:
		return []
		
	var eventos_generados: Array = []
	var pool = ["frenzy", "loot_hour", "curfew", "bomb_rain"]
	pool.shuffle() # Mezcla el mazo de eventos
	
	# En oleadas tempranas salen 2 eventos, en las últimas hasta 4
	var cantidad = randi_range(2, mini(4, number))
	
	# Gases lacrimógenos: salen SIEMPRE una vez por oleada (desde la 2) y, si hay 3 o más eventos,
	# con 40 % de probabilidad una segunda vez. Los demás eventos no se repiten en la oleada.
	var tipos: Array = []
	for i in range(cantidad - 1):
		tipos.append(pool.pop_back())
	tipos.append("tear_gas")
	if cantidad >= 3 and randf() < 0.4:
		tipos[0] = "tear_gas"
	tipos.shuffle()
	
	# El primer evento puede salir entre el segundo 2 y el 6
	var tiempo = randf_range(2.0, 6.0)
	
	for i in range(cantidad):
		var tipo = tipos[i]
		var duracion = 10.0 if tipo == "curfew" else randf_range(5.0, 8.0)
		
		var nombres = {
			"frenzy": "¡CONOCIMIENTO DOBLE!",
			"loot_hour": "¡HORA DEL BOTÍN!",
			"tear_gas": "¡GASES LACRIMÓGENOS!",
			"curfew": "¡TOQUE DE QUEDA!",
			"bomb_rain": "¡LLUVIA DE BOMBAS!"
		}
		
		var evento = {
			"id": "oleada%d_evento%d" % [number, i],
			"nombre": nombres[tipo],
			"start_sec": tiempo,
			"end_sec": tiempo + duracion,
			"effect_type": tipo,
			"params": {}
		}
		
		if tipo == "frenzy":
			evento["params"] = {"speed_mult": 2.0} # (Aunque ya no se usa, es bueno dejarlo por si acaso)
		elif tipo == "loot_hour":
			evento["params"] = {"chance_mult": randf_range(2.0, 3.0)}
		elif tipo == "tear_gas":
			evento["params"] = {"radius": randf_range(90.0, 130.0), "dps": 1.0, "duration": duracion}
		elif tipo == "bomb_rain":
			evento["params"] = {"bomb_mult": randf_range(2.5, 4.0), "duration": duracion}
		
		eventos_generados.append(evento)
		
		# El siguiente evento saldrá después de que termine el actual, 
		# más un espacio aleatorio de entre 2 y 5 segundos.
		tiempo += duracion + randf_range(2.0, 5.0)
		
	return eventos_generados
