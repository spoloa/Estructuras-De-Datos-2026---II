extends RefCounted
## Catálogo de skins (aspectos) del personaje y su selección guardada por perfil.
## No usa class_name a propósito (se carga con preload) para no depender del caché de clases.
##
## Para agregar una skin nueva: dibuja una hoja igual a player1.png (3x3 cuadros de 1792 px, mismos
## cuadros y misma posición) y agrégala a SKINS.
##
## La elección se guarda en user://skins.cfg, una por nickname.

const SKINS: Array[Dictionary] = [
	{
		"id": "clasico",
		"name": "EL PARCERO",
		"desc": "El de siempre: camiseta verde y chaqueta negra.",
		"sheet": "res://animations/sprites_jugador/player1.png",
	},
	{
		"id": "parcera",
		"ability": "PUNTERÍA: es muy hábil con la pistola, el arma con la que empieza: dispara 50 % más rápido y hace +1 de daño.",
		"name": "LA PARCERA",
		"desc": "Cabello castaño con lazo rosado, aretes dorados, camiseta negra, chaqueta blanca y pantalón beige. La pareja del Parcero.",
		"sheet": "res://animations/sprites_jugador/player_parcera.png",
	},
	{
		"id": "capucho",
		"ability": "MOLOTOV: sus bombas se convierten en molotovs, con el mismo alcance, radio y mejoras que la bomba, y además dejan fuego en el suelo que quema a los enemigos 5 segundos.",
		"name": "EL CAPUCHO",
		"desc": "Primera línea: todo de negro, capucha, gafas y mascarilla. Totalmente anónimo.",
		"sheet": "res://animations/sprites_jugador/player_capucho.png",
	},
	{
		"id": "primera_linea",
		"ability": "ESCUDO DE CANECA: las primeras 4 balas que reciba en cada sala no le hacen daño, vengan de donde vengan. Se recarga al entrar a una sala nueva.",
		"name": "PRIMERA LÍNEA",
		"desc": "Casco amarillo, gafas, pañuelo y un escudo hecho con una tapa de caneca.",
		"sheet": "res://animations/sprites_jugador/player_primera_linea.png",
	},
	{
		"id": "medicina",
		"ability": "MÉDICO: el doble de probabilidad de que los enemigos suelten corazones.",
		"name": "ESTUDIANTE DE MEDICINA",
		"desc": "Bata blanca, uniforme verde azulado y estetoscopio. Lista para atender heridos.",
		"sheet": "res://animations/sprites_jugador/player_medicina.png",
	},
	{
		"id": "hacker",
		"ability": "BALAS RÁPIDAS: las balas de todas sus armas van un 40 % más rápidas.",
		"name": "EL HACKER",
		"desc": "Audífonos gigantes, gafas verdes y un portátil bajo el brazo. Entra a cualquier sistema.",
		"sheet": "res://animations/sprites_jugador/player_hacker.png",
	},
	{
		"id": "profesor",
		"ability": "SABIO: los enemigos sueltan el doble de XP.",
		"name": "EL PROFE DE LA UNAL",
		"desc": "Saco de tweed con parches, corbata verde, barba blanca y su maletín de siempre.",
		"sheet": "res://animations/sprites_jugador/player_profesor.png",
	},
]

const SAVE_PATH := "user://skins.cfg"
const FRAME: int = 1792
const WALK_FRAMES: int = 9


static func count() -> int:
	return SKINS.size()


static func index_of(id: String) -> int:
	for i in SKINS.size():
		if SKINS[i]["id"] == id:
			return i
	return 0


## Id de la skin elegida por el perfil actual (la clásica si no hay ninguna guardada).
static func selected_id() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return SKINS[0]["id"]
	var id: String = String(cfg.get_value("skins", _profile_key(), SKINS[0]["id"]))
	if index_of(id) < 0 or SKINS[index_of(id)]["id"] != id:
		return String(SKINS[0]["id"])
	# Un personaje bloqueado (misión sin cumplir) no se puede usar: se vuelve al Parcero.
	if not preload("res://scripts/player/SkinUnlocks.gd").is_unlocked(id):
		return String(SKINS[0]["id"])
	return id


static func select(id: String) -> void:
	if not preload("res://scripts/player/SkinUnlocks.gd").is_unlocked(id):
		return   # bloqueado
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)   # si no existe todavía, empieza vacío
	cfg.set_value("skins", _profile_key(), id)
	cfg.save(SAVE_PATH)


static func _profile_key() -> String:
	var name_: String = String(PlayerProfile.nickname)
	return name_ if name_ != "" else "_sin_nombre"


## Pone en el jugador la hoja de sprites de la skin elegida.
static func apply(player: Node) -> void:
	var sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	var sheet := load(String(SKINS[index_of(selected_id())]["sheet"])) as Texture2D
	if sheet == null:
		return
	var frames: SpriteFrames = sprite.sprite_frames
	for anim in frames.get_animation_names():
		for i in frames.get_frame_count(anim):
			var tex := frames.get_frame_texture(anim, i)
			if tex is AtlasTexture:
				(tex as AtlasTexture).atlas = sheet


## Cuadro de la hoja (fila/columna) como textura, para mostrarlo en el selector.
static func preview_frame(id: String, frame: int) -> Texture2D:
	var sheet := load(String(SKINS[index_of(id)]["sheet"])) as Texture2D
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2((frame % 3) * FRAME, (frame / 3) * FRAME, FRAME, FRAME)
	return at
