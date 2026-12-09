class_name RoomData
extends RefCounted
## Datos de una habitación (el payload de cada nodo del Graph). No tiene nada visual.

enum Tipo { INICIO, COMBATE, LLAVE, JEFE }

var id: int = 0
var nombre_unal: String = ""
var zona: String = ""
var descripcion: String = ""
var tipo_sala: Tipo = Tipo.COMBATE
## Celda en la cuadrícula del campus (x: oeste -> este, y: norte -> sur). Sirve para el minimapa y las puertas.
var grid_pos: Vector2i = Vector2i.ZERO
## Clave del mapa de la sala en CampusLayouts (cada sala tiene su propio mapa dibujado por código).
var layout_key: String = ""
## Aristas (en salas) desde la Plaza Central.
var distancia_inicio: int = 0
var visitada: bool = false
var limpiada: bool = false
## 1 (cerca del inicio) a 10 (lejos del inicio).
var dificultad: int = 1
var tiene_pedazo_llave: bool = false
var pedazo_recogido: bool = false
## Qué snack (provisión) muestra el pedazo de esta sala: 0 agua, 1 salchipapa, 2 arepa, 3 doritos,
## 4 gomitas. Lo fija el generador del mapa para que cada sala de llave tenga un snack distinto y
## estable (ver KeyPiece.SNACK_TEXTURES). -1 = sin asignar.
var snack_index: int = -1
## true si ya se limpió la sala y el arma de recompensa todavía está sin recoger.
var recompensa_pendiente: bool = false
## Recompensa que se le ofreció al jugador en esta sala (arma o habilidad). Se guarda para que, si sale sin
## recogerla y vuelve más tarde, encuentre EXACTAMENTE la misma y no una distinta sorteada otra vez.
var recompensa_arma: WeaponData = null
var recompensa_habilidad: AbilityData = null


func tipo_texto() -> String:
	match tipo_sala:
		Tipo.INICIO:
			return "Inicio"
		Tipo.LLAVE:
			return "Pedazo de llave"
		Tipo.JEFE:
			return "Salida"
	return "Combate"
