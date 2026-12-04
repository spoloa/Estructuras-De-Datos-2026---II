class_name CampusData
extends RefCounted
## Datos del campus de la Universidad Nacional de Colombia, sede Bogotá.
##
## Es el "catálogo" de salas posibles: el generador (CampusMapGenerator) elige cuáles usa y cómo
## se conectan. Para AGREGAR o MEJORAR el mapa en el futuro hay que editar esta lista (la sala) y
## CampusLayouts.gd (cómo se ve la sala).
##
## Cuadrícula (esquemática, no a escala) según la geografía real del campus:
##   x crece de OESTE a ESTE: Carrera 45 (occidente) -> Carrera 30 / Av. NQS (oriente)
##   y crece de NORTE a SUR:  Calle 45 / 53 (norte)   -> Calle 26 / Av. El Dorado (sur)
## Dos salas con celdas vecinas pueden tener puerta entre sí.
## Fuente de la disposición: occidente = agronomía, medicina y veterinaria; norte = ingeniería, ciencias,
## observatorio, estadio y zona deportiva; oriente = artes, arquitectura y economía; sur = humanidades.
##
## IMPORTANTE: el orden importa: el índice en la lista es el id del nodo.
## Los índices 0 (inicio: Plaza Che) y 1 (jefe: Portería de la Calle 26) están fijos.

const START_ID: int = 0
const BOSS_ID: int = 1

const ROOMS: Array = [
	{"key": "plaza_che", "nombre": "Plaza Central (Plaza Che)", "zona": "Núcleo central", "cell": Vector2i(3, 2),
		"desc": "La plaza principal del campus (Plaza Santander o Plaza Che): la rodean el Auditorio León de Greiff, la Biblioteca Central y la Torre de Enfermería."},
	{"key": "porteria_26", "nombre": "Portería de la Calle 26", "zona": "Porterías", "cell": Vector2i(3, 5),
		"desc": "Entrada sur sobre la Avenida El Dorado (Calle 26). La custodia la tanqueta."},
	{"key": "estadio", "nombre": "Estadio Alfonso López", "zona": "Deportes y bienestar", "cell": Vector2i(1, 0),
		"desc": "Estadio de 1938 diseñado por Leopoldo Rother, con cancha de pasto."},
	{"key": "zona_deportiva", "nombre": "Zona Deportiva y Diamante de Béisbol", "zona": "Deportes y bienestar", "cell": Vector2i(2, 0),
		"desc": "Canchas de fútbol, el antiguo diamante de béisbol y potreros del norte."},
	{"key": "cyt", "nombre": "Edificio de Ciencia y Tecnología (CyT)", "zona": "Ciencias e ingeniería", "cell": Vector2i(3, 0),
		"desc": "Edificio moderno de laboratorios al norte del campus."},
	{"key": "observatorio", "nombre": "Observatorio Astronómico Nacional", "zona": "Ciencias e ingeniería", "cell": Vector2i(4, 0),
		"desc": "Edificio histórico del observatorio, con su cúpula, entre jardines."},
	{"key": "icn", "nombre": "Instituto de Ciencias Naturales (Biología)", "zona": "Ciencias e ingeniería", "cell": Vector2i(5, 0),
		"desc": "Edificios de biología y colecciones, hacia la Carrera 30."},
	{"key": "agrarias", "nombre": "Facultad de Ciencias Agrarias", "zona": "Salud y agrarias", "cell": Vector2i(0, 1),
		"desc": "Agronomía: parcelas, invernaderos y potreros al occidente."},
	{"key": "veterinaria", "nombre": "Facultad de Medicina Veterinaria y Zootecnia", "zona": "Salud y agrarias", "cell": Vector2i(1, 1),
		"desc": "Clínicas veterinarias y corrales al occidente."},
	{"key": "ciencias", "nombre": "Facultad de Ciencias", "zona": "Ciencias e ingeniería", "cell": Vector2i(2, 1),
		"desc": "Química, física y matemáticas, al norte de la plaza."},
	{"key": "auditorio", "nombre": "Auditorio León de Greiff", "zona": "Núcleo central", "cell": Vector2i(3, 1),
		"desc": "Auditorio de 1.619 sillas (Monumento Nacional), con su gran muro de murales sobre la plaza."},
	{"key": "ingenieria", "nombre": "Facultad de Ingeniería (Edificio 401)", "zona": "Ciencias e ingeniería", "cell": Vector2i(4, 1),
		"desc": "Edificio 401 Julio Garavito Armero, de más de 70 años, Bien de Interés Cultural."},
	{"key": "labs_ing", "nombre": "Laboratorios y patios técnicos de Ingeniería", "zona": "Ciencias e ingeniería", "cell": Vector2i(5, 1),
		"desc": "Talleres, patios y laboratorios pesados."},
	{"key": "museo_arq", "nombre": "Museo de Arquitectura Leopoldo Rother", "zona": "Humanidades y artes", "cell": Vector2i(6, 1),
		"desc": "Museo del edificio de Arquitectura, junto a la Carrera 30."},
	{"key": "hemeroteca", "nombre": "Hemeroteca Nacional", "zona": "Núcleo central", "cell": Vector2i(0, 2),
		"desc": "Archivo de prensa al occidente, rodeado de potreros."},
	{"key": "medicina", "nombre": "Facultad de Medicina", "zona": "Salud y agrarias", "cell": Vector2i(1, 2),
		"desc": "Aulas y laboratorios de ciencias de la salud, al occidente."},
	{"key": "enfermeria", "nombre": "Torre de Enfermería", "zona": "Salud y agrarias", "cell": Vector2i(2, 2),
		"desc": "Torre blanca que delimita el occidente de la plaza central."},
	{"key": "uriel", "nombre": "Edificio Uriel Gutiérrez", "zona": "Núcleo central", "cell": Vector2i(4, 2),
		"desc": "Edificio administrativo al oriente de la plaza."},
	{"key": "economicas", "nombre": "Facultad de Ciencias Económicas", "zona": "Humanidades y artes", "cell": Vector2i(5, 2),
		"desc": "Economía y Administración, al oriente."},
	{"key": "porteria_45", "nombre": "Portería Carrera 30 / Calle 45", "zona": "Porterías", "cell": Vector2i(6, 2),
		"desc": "Acceso oriental sobre la Carrera 30."},
	{"key": "bienestar", "nombre": "Bienestar Universitario y Cafetería Central", "zona": "Deportes y bienestar", "cell": Vector2i(1, 3),
		"desc": "Comedor central y servicios de bienestar."},
	{"key": "ancizar", "nombre": "Edificio Manuel Ancízar", "zona": "Núcleo central", "cell": Vector2i(2, 3),
		"desc": "Edificio emblemático de volumen blanco."},
	{"key": "biblioteca", "nombre": "Biblioteca Central Gabriel García Márquez", "zona": "Núcleo central", "cell": Vector2i(3, 3),
		"desc": "Edificio 102, de 10.000 m², con cubierta de vidrio sobre el vestíbulo, frente a la plaza."},
	{"key": "humanas", "nombre": "Facultad de Ciencias Humanas (Orlando Fals Borda)", "zona": "Humanidades y artes", "cell": Vector2i(4, 3),
		"desc": "Edificios de humanidades, al sur de la plaza."},
	{"key": "derecho", "nombre": "Facultad de Derecho, Ciencias Políticas y Sociales", "zona": "Humanidades y artes", "cell": Vector2i(5, 3),
		"desc": "Debate, mítines y murales."},
	{"key": "artes", "nombre": "Facultad de Artes y Conservatorio de Música", "zona": "Humanidades y artes", "cell": Vector2i(6, 3),
		"desc": "Música y artes plásticas, al oriente."},
	{"key": "bosque", "nombre": "Bosque de la UN", "zona": "Zonas verdes", "cell": Vector2i(1, 4),
		"desc": "Zona arbolada con senderos."},
	{"key": "coliseo", "nombre": "Coliseo y Polideportivo", "zona": "Deportes y bienestar", "cell": Vector2i(2, 4),
		"desc": "Coliseo cubierto, canchas y gimnasio."},
	{"key": "espejo", "nombre": "Espejo de Agua", "zona": "Zonas verdes", "cell": Vector2i(3, 4),
		"desc": "Plazoleta con espejo de agua rumbo a la Calle 26."},
	{"key": "capilla", "nombre": "Capilla y Jardines", "zona": "Núcleo central", "cell": Vector2i(4, 4),
		"desc": "Capilla de 1953 con su torre campanario, rodeada de jardín."},
	{"key": "porteria_cra45", "nombre": "Portería Carrera 45", "zona": "Porterías", "cell": Vector2i(2, 5),
		"desc": "Acceso occidental sobre la Carrera 45."},
	{"key": "jardines26", "nombre": "Jardines de la Calle 26", "zona": "Zonas verdes", "cell": Vector2i(4, 5),
		"desc": "Jardines y andenes junto a la Avenida El Dorado."},
]


static func room_count() -> int:
	return ROOMS.size()


static func name_of(id: int) -> String:
	return String(ROOMS[id]["nombre"])


static func key_of(id: int) -> String:
	return String(ROOMS[id]["key"])


static func cell_of(id: int) -> Vector2i:
	return ROOMS[id]["cell"]


## Tamaño de la cuadrícula (columnas, filas) que ocupan las salas.
static func grid_size() -> Vector2i:
	var size := Vector2i.ZERO
	for room in ROOMS:
		var cell: Vector2i = room["cell"]
		size.x = maxi(size.x, cell.x + 1)
		size.y = maxi(size.y, cell.y + 1)
	return size
