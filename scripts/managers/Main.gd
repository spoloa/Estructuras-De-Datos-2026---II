extends Node2D
## Puente de señales de la escena Main.

@onready var wave_manager: WaveManager = $WaveManager
@onready var timeline: EventTimeline = $EventTimeline
@export var hud: Control # Control es el padre de Label, así que funcionará

func _ready() -> void:
	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.wave_completed.connect(_on_wave_completed)
	timeline.event_started.connect(_on_event_started)
	timeline.event_ended.connect(_on_event_ended)
	timeline.loot_multiplier_changed.connect(_on_loot_multiplier_changed)

func _on_wave_started(number: int) -> void:
	timeline.start_wave(_events_for_wave(number))

func _on_wave_completed(_number: int) -> void:
	timeline.stop()
	ItemDrop.reset_chances()

func _on_event_started(id: String, data: Dictionary) -> void:
	var nombre = data.get("nombre", "¡EVENTO ESPECIAL!")
	# Hacemos que salga el texto grande usando tu HUD
	if hud != null:
		hud.show_event_banner(nombre)
	print("[Main] Inicia: ", nombre)

func _on_event_ended(id: String, data: Dictionary) -> void:
	var type = data.get("type", "")
	if type == "loot_hour" or type == "bomb_rain":
		ItemDrop.reset_chances()

func _on_loot_multiplier_changed(mult: float) -> void:
	ItemDrop.set_chance_multiplier(mult)

# --- GENERADOR ROGUELIKE ---
func _events_for_wave(number: int) -> Array:
	# Oleada 1: Cero eventos, para que el jugador aprenda
	if number == 1:
		return []
		
	var eventos_generados: Array = []
	var pool = ["frenzy", "loot_hour", "tear_gas", "curfew", "bomb_rain"]
	pool.shuffle() # Aleatoriza el orden
	
	# En oleadas tempranas salen 2 eventos, en las últimas hasta 4
	var cantidad = randi_range(2, mini(4, number))
	var tiempo = 4.0 
	
	for i in range(cantidad):
		var tipo = pool.pop_back()
		var duracion = randf_range(5.0, 8.0)
		
		# Diccionario con los nombres chéveres para el HUD
		var nombres = {
			"frenzy": "¡FRENESÍ!",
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
		
		# Parámetros aleatorios para que cada partida sea distinta
		if tipo == "frenzy":
			evento["params"] = {"speed_mult": randf_range(1.5, 2.2)}
		elif tipo == "loot_hour":
			evento["params"] = {"chance_mult": randf_range(2.0, 3.0)}
		elif tipo == "tear_gas":
			evento["params"] = {"radius": randf_range(90.0, 130.0), "dps": 1.0}
		elif tipo == "bomb_rain":
			evento["params"] = {"bomb_mult": randf_range(2.5, 4.0)}
		
		eventos_generados.append(evento)
		tiempo += duracion + randf_range(3.0, 6.0)
		
	return eventos_generados
