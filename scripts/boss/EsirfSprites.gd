class_name EsirfSprites
extends RefCounted
## Ayudante estático: arma los SpriteFrames del jefe a partir de las hojas de sprites
## de res://animations/Esirf/. Así las animaciones se editan aquí (índice de cuadro y velocidad)
## sin tener que armarlas a mano en el editor.

const AGENT_SHIELD: Texture2D = preload("res://animations/Esirf/agente_shield.png")
const AGENT_GAS: Texture2D = preload("res://animations/Esirf/agente_gas.png")
const TANK: Texture2D = preload("res://animations/Esirf/tanqueta.png")
const HATCH: Texture2D = preload("res://animations/Esirf/tanqueta_puerta.png")
const CANNON: Texture2D = preload("res://animations/Esirf/canon_agua.png")
const GRENADE: Texture2D = preload("res://animations/Esirf/granada_gas.png")
## Fase 3: hojas SEPARADAS del helicóptero, del tigre militar frentón y de la bolsa de dinero.
const HELICOPTER: Texture2D = preload("res://animations/Esirf/helicoptero.png")
const TIGRE: Texture2D = preload("res://animations/Esirf/tigre_militar.png")
const MONEY_BAG: Texture2D = preload("res://animations/Esirf/bolsa_dinero.png")

## Tamaño de un cuadro (px) de cada hoja.
const AGENT_CELL := Vector2i(52, 52)   # 44x44 + 4 px de margen por lado
const TANK_CELL := Vector2i(128, 80)
const HATCH_CELL := Vector2i(20, 32)
## Fase 3 (las genera tools/make_phase3_sprites.py con la paleta y el contorno de la tanqueta):
## helicóptero 640x480, cuadro 160x96 (4x5). Tigre militar 256x320, cuadro 64x80 (4x4).
## Bolsa de dinero 128x64, cuadro 32 (4x2).
const HELICOPTER_CELL := Vector2i(160, 96)
const TIGRE_CELL := Vector2i(64, 80)
const MONEY_BAG_CELL := Vector2i(32, 32)


## anims: {"nombre": {"frames": [indices], "fps": 8.0, "loop": true}}
static func make(tex: Texture2D, cell: Vector2i, anims: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var cols: int = maxi(1, tex.get_width() / cell.x)
	for anim_name in anims:
		var info: Dictionary = anims[anim_name]
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, info.get("fps", 8.0))
		frames.set_animation_loop(anim_name, info.get("loop", true))
		for index in info["frames"]:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2((index % cols) * cell.x, (index / cols) * cell.y, cell.x, cell.y)
			frames.add_frame(anim_name, atlas)
	return frames


## Agente con escudo: caminar, guardia (escudo arriba) y golpe de bastón.
static func agent_shield() -> SpriteFrames:
	return make(AGENT_SHIELD, AGENT_CELL, {
		&"idle": {"frames": [0], "fps": 1.0, "loop": true},
		&"walk": {"frames": [0, 1, 2, 3], "fps": 8.0, "loop": true},
		&"guard": {"frames": [4, 5, 6, 5], "fps": 4.0, "loop": true},
		&"attack": {"frames": [7, 8, 9], "fps": 8.0, "loop": false},
	})


## Agente lanzagás: caminar, guardia y disparo del lanzagás.
static func agent_gas() -> SpriteFrames:
	return make(AGENT_GAS, AGENT_CELL, {
		&"idle": {"frames": [0], "fps": 1.0, "loop": true},
		&"walk": {"frames": [0, 1, 2, 3], "fps": 8.0, "loop": true},
		&"guard": {"frames": [4, 5, 6, 5], "fps": 4.0, "loop": true},
		&"fire": {"frames": [7, 8, 9], "fps": 7.0, "loop": false},
	})


static func tank() -> SpriteFrames:
	return make(TANK, TANK_CELL, {
		&"idle": {"frames": [0], "fps": 1.0, "loop": true},
		&"drive": {"frames": [0, 1, 2, 3], "fps": 12.0, "loop": true},
	})


## Fase 3: helicóptero de combate (hoja propia, sin el tigre adentro).
## Mapa de cuadros (índice = fila*4 + columna) de res://animations/Esirf/helicoptero.png:
##   fly     = 0,1,2,3    (rotor girando + leve bamboleo)
##   descend = 4,5,6,7    (baja / aterriza, rotor más lento)
##   shoot   = 8,9,10,11  (apunta / FOGONAZO en el 9 / retroceso / recupera)
##   descend = 4,5,6,7    (bajando: luz de aterrizaje parpadea, rotor más lento)
##   shoot   = 8,9,10,11  (apunta / FOGONAZO en el 9 / casquillos / recupera)
##   ascend  = 12,13,14,15 (despega: baliza roja)
##   door    = 16,17,18,19 (posado: la puerta lateral se abre; en el 19 se asoma el tigre)
##   door_close = la misma puerta al revés
static func helicopter() -> SpriteFrames:
	return make(HELICOPTER, HELICOPTER_CELL, {
		&"fly": {"frames": [0, 1, 2, 3], "fps": 18.0, "loop": true},
		&"descend": {"frames": [4, 5, 6, 7], "fps": 14.0, "loop": true},
		&"shoot": {"frames": [8, 9, 10, 11], "fps": 14.0, "loop": false},
		&"ascend": {"frames": [12, 13, 14, 15], "fps": 16.0, "loop": true},
		&"door": {"frames": [16, 17, 18, 19], "fps": 9.0, "loop": false},
		&"door_close": {"frames": [18, 17, 16], "fps": 10.0, "loop": false},
		&"parked": {"frames": [16], "fps": 1.0, "loop": true},
		&"door_open": {"frames": [18], "fps": 1.0, "loop": true},
	})


## Fase 3: tigre militar frentón (entidad vulnerable que sale al aterrizar el heli).
## Mapa de cuadros (índice = fila*4 + columna) de res://animations/Esirf/tigre_militar.png:
##   idle  = 0,1,2,3    (respiración / leve bamboleo de pie)
##   run   = 4,5,6,7    (trote al moverse por el piso)
##   slam  = 8,9,10,11  (carga la bolsa / arriba de la cabeza / la estampa / recupera)
##   throw = 12,13,14,15 (brazo atrás / suelta la bolsa / remate / mano vacía)
## slam y throw se reproducen por partes desde HelicopterBoss (anticipación congelada en el
## cuadro de carga, y el golpe justo en el impacto), por eso aquí van a velocidad baja.
static func tigre_militar() -> SpriteFrames:
	return make(TIGRE, TIGRE_CELL, {
		&"idle": {"frames": [0, 1, 2, 3], "fps": 5.0, "loop": true},
		&"run": {"frames": [4, 5, 6, 7], "fps": 12.0, "loop": true},
		&"slam_windup": {"frames": [8, 9], "fps": 4.0, "loop": false},
		&"slam_hit": {"frames": [10, 11], "fps": 5.0, "loop": false},
		&"throw_windup": {"frames": [12], "fps": 1.0, "loop": false},
		&"throw_release": {"frames": [13, 14, 15], "fps": 9.0, "loop": false},
	})


## Fase 3: bolsa de dinero (sirve como proyectil que se lanza y como objeto del cabezazo).
## Mapa de res://animations/Esirf/bolsa_dinero.png (rejilla 4x2, cuadro 32):
##   spin   = 0,1,2,3  (saco de $ en vuelo; la rotación la pone MoneyBag)
##   impact = 4,5,6    (revienta: billetes y monedas; el frame 7 queda transparente)
static func money_bag() -> SpriteFrames:
	return make(MONEY_BAG, MONEY_BAG_CELL, {
		&"spin": {"frames": [0, 1, 2, 3], "fps": 14.0, "loop": true},
		&"impact": {"frames": [4, 5, 6], "fps": 12.0, "loop": false},
	})


## Puerta trasera: cerrada, abriéndose y cerrándose.
static func hatch() -> SpriteFrames:
	return make(HATCH, HATCH_CELL, {
		&"closed": {"frames": [0], "fps": 1.0, "loop": true},
		&"open": {"frames": [1, 2, 3], "fps": 9.0, "loop": false},
		&"close": {"frames": [3, 2, 1, 0], "fps": 9.0, "loop": false},
	})
