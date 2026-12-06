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
		"id": "capucho",
		"name": "EL CAPUCHO",
		"desc": "Primera línea: todo de negro, capucha, gafas y mascarilla. Totalmente anónimo.",
		"sheet": "res://animations/sprites_jugador/player_capucho.png",
	},
	{
		"id": "primera_linea",
		"name": "PRIMERA LÍNEA",
		"desc": "Casco amarillo, gafas, pañuelo y un escudo hecho con una tapa de caneca.",
		"sheet": "res://animations/sprites_jugador/player_primera_linea.png",
	},
	{
		"id": "medicina",
		"name": "ESTUDIANTE DE MEDICINA",
		"desc": "Bata blanca, uniforme verde azulado y estetoscopio. Lista para atender heridos.",
		"sheet": "res://animations/sprites_jugador/player_medicina.png",
	},
	{
		"id": "hacker",
		"name": "EL HACKER",
		"desc": "Audífonos gigantes, gafas verdes y un portátil bajo el brazo. Entra a cualquier sistema.",
		"sheet": "res://animations/sprites_jugador/player_hacker.png",
	},
	{
		"id": "profesor",
		"name": "EL PROFE DE LA UNAL",
		"desc": "Saco de tweed con parches, corbata verde, barba blanca y su maletín de siempre.",
		"sheet": "res://animations/sprites_jugador/player_profesor.png",
	},
	{
		"id": "estudiante",
		"name": "ESTUDIANTE DE LA UNAL",
		"desc": "Chaqueta verde UNAL, morral de tela con libros y mucho estilo para ir a clase.",
		"sheet": "res://animations/sprites_jugador/player_estudiante.png",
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
	return id if index_of(id) >= 0 and SKINS[index_of(id)]["id"] == id else String(SKINS[0]["id"])


static func select(id: String) -> void:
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
