class_name CampusData
extends RefCounted
## Datos del campus de la Universidad Nacional de Colombia, sede Bogotá.
##
## Es el "catálogo" de salas posibles: el generador (CampusMapGenerator) elige cuáles usa y cómo
## se conectan. Para AGREGAR o MEJORAR el mapa en el futuro hay que editar esta lista (la sala) y
## CampusLayouts.gd (cómo se ve la sala).
##
## Cuadrícula (esquemática, no a escala) calcada de la geografía real del campus. La fuente de la
## disposición es el MAPA OFICIAL del campus de la UNAL Bogotá (Ciudad Universitaria) que envió el
## usuario; las celdas se corrigieron para que "qué queda al lado de qué" coincida con ese mapa.
##   x crece de OESTE a ESTE: Carrera 45 (occidente) -> Carrera 30 / Av. NQS (oriente)
##   y crece de NORTE a SUR:  Calle 45 / 53 (norte)   -> Calle 26 / Av. El Dorado (sur)
## Dos salas con celdas ortogonalmente vecinas (|dx|+|dy|==1) pueden tener puerta entre sí; las puertas
## no se escriben a mano, las deriva CampusMapGenerator de estas celdas.
##
## NOTA DE ORIENTACIÓN: un texto viejo del repo (LEEME_ENTREGA3.md) decía "oeste = Cra. 30,
## este = Cra. 45", que está AL REVÉS. La convención correcta y en uso (RoomData.grid_pos, RoomMap y
## esta cuadrícula) es occidente = Carrera 45, oriente = Carrera 30.
##
## Agrupación por sectores (según el mapa oficial):
##   NÚCLEO (centro):   plaza_che, auditorio, enfermeria, uriel, biblioteca, ancizar, observatorio
##   NORTE (y=0):       estadio, zona_deportiva, coliseo, cyt
##   OCCIDENTE (x bajo): agrarias, hemeroteca, medicina, veterinaria, bienestar, icn
##   ORIENTE (x alto):  ingenieria, labs_ing, museo_arq, economicas, derecho, artes, porteria_45
##   SUR (y alto):      humanas, capilla, espejo, bosque, porteria_cra45, porteria_26, jardines26
##
## Mapa ASCII de las celdas (columnas x=0 occidente -> 6 oriente; filas y=0 norte -> 5 sur):
##        x0          x1          x2          x3          x4          x5          x6
##   y0  .           estadio     zonadep     coliseo     cyt         .           .
##   y1  .           icn         ciencias    auditorio   ingenieria  labs_ing    museo_arq
##   y2  agrarias    medicina    enfermeria  PLAZA*      uriel       economicas  porteria45
##   y3  hemeroteca  veterinaria ancizar     biblioteca  humanas     derecho     artes
##   y4  .           bienestar   bosque      observator  espejo      capilla     .
##   y5  .           .           porteriaC45 PORT26#     jardines26  .           .
##   (* = inicio Plaza Che;  # = jefe Portería de la Calle 26)
##
## IMPORTANTE: el orden importa: el índice en la lista es el id del nodo.
## Los índices 0 (inicio: Plaza Che) y 1 (jefe: Portería de la Calle 26) están fijos.

const START_ID: int = 0
const BOSS_ID: int = 1

const ROOMS: Array = [
	{"key": "plaza_che", "nombre": "Plaza Central (Plaza Che)", "zona": "Núcleo central", "cell": Vector2i(3, 2),
		"desc": "Plaza Santander (Plaza Che), corazón del campus. Al norte el Auditorio León de Greiff, al occidente la Torre de Enfermería, al oriente el Edificio Uriel Gutiérrez y al sur la Biblioteca Central."},
	{"key": "porteria_26", "nombre": "Portería de la Calle 26", "zona": "Porterías", "cell": Vector2i(3, 5),
		"desc": "Acceso peatonal al extremo sur, sobre la Avenida El Dorado (Calle 26), junto al CUB. La custodia la tanqueta."},
	{"key": "estadio", "nombre": "Estadio Alfonso López", "zona": "Deportes y bienestar", "cell": Vector2i(1, 0),
		"desc": "Estadio de 1938 diseñado por Leopoldo Rother, con cancha de pasto, en el noroccidente del campus."},
	{"key": "zona_deportiva", "nombre": "Zona Deportiva y Concha Acústica", "zona": "Deportes y bienestar", "cell": Vector2i(2, 0),
		"desc": "Canchas de fútbol, el antiguo diamante de béisbol y la Concha Acústica, en la franja norte."},
	{"key": "cyt", "nombre": "Edificio de Ciencia y Tecnología (CyT)", "zona": "Ciencias e ingeniería", "cell": Vector2i(4, 0),
		"desc": "Edificio moderno de laboratorios (Luis Carlos Sarmiento Angulo), al nororiente del campus."},
	{"key": "observatorio", "nombre": "Observatorio Astronómico Nacional", "zona": "Núcleo central", "cell": Vector2i(3, 4),
		"desc": "Pequeño edificio histórico con su cúpula, junto al eje central al sur/suroriente de la plaza, entre jardines."},
	{"key": "icn", "nombre": "Instituto de Ciencias Naturales (Biología)", "zona": "Ciencias e ingeniería", "cell": Vector2i(1, 1),
		"desc": "Edificios de biología y colecciones, al occidente del campus entre arbolado."},
	{"key": "agrarias", "nombre": "Facultad de Ciencias Agrarias", "zona": "Salud y agrarias", "cell": Vector2i(0, 2),
		"desc": "Agronomía: parcelas, invernaderos y potreros en el extremo noroccidental."},
	{"key": "veterinaria", "nombre": "Facultad de Medicina Veterinaria y Zootecnia", "zona": "Salud y agrarias", "cell": Vector2i(1, 3),
		"desc": "Clínicas veterinarias y corrales al occidente del campus."},
	{"key": "ciencias", "nombre": "Facultad de Ciencias", "zona": "Ciencias e ingeniería", "cell": Vector2i(2, 1),
		"desc": "Química, física y matemáticas, entre el núcleo y la franja norte."},
	{"key": "auditorio", "nombre": "Auditorio León de Greiff", "zona": "Núcleo central", "cell": Vector2i(3, 1),
		"desc": "Auditorio de 1.619 sillas (Monumento Nacional), con su gran muro de murales, justo al norte de la plaza."},
	{"key": "ingenieria", "nombre": "Facultad de Ingeniería (Edificio 401)", "zona": "Ciencias e ingeniería", "cell": Vector2i(4, 1),
		"desc": "Edificio 401 Julio Garavito Armero, bloque largo al oriente del núcleo; Bien de Interés Cultural."},
	{"key": "labs_ing", "nombre": "Laboratorios y patios técnicos de Ingeniería", "zona": "Ciencias e ingeniería", "cell": Vector2i(5, 1),
		"desc": "Talleres, patios y laboratorios pesados, al oriente contiguos a Ingeniería."},
	{"key": "museo_arq", "nombre": "Museo de Arquitectura Leopoldo Rother", "zona": "Humanidades y artes", "cell": Vector2i(6, 1),
		"desc": "Museo del edificio de Arquitectura, en el oriente hacia la Carrera 30."},
	{"key": "hemeroteca", "nombre": "Hemeroteca Nacional", "zona": "Salud y agrarias", "cell": Vector2i(0, 3),
		"desc": "Archivo de prensa en el extremo occidental, rodeado de potreros."},
	{"key": "medicina", "nombre": "Facultad de Medicina", "zona": "Salud y agrarias", "cell": Vector2i(1, 2),
		"desc": "Aulas y laboratorios de ciencias de la salud, al occidente hacia el eje de la Calle 45."},
	{"key": "enfermeria", "nombre": "Torre de Enfermería", "zona": "Salud y agrarias", "cell": Vector2i(2, 2),
		"desc": "Torre blanca que delimita el costado noroccidental de la plaza central."},
	{"key": "uriel", "nombre": "Edificio Uriel Gutiérrez", "zona": "Núcleo central", "cell": Vector2i(4, 2),
		"desc": "Edificio administrativo al oriente de la plaza; su patio es \"La Perola\"."},
	{"key": "economicas", "nombre": "Facultad de Ciencias Económicas", "zona": "Humanidades y artes", "cell": Vector2i(5, 2),
		"desc": "Economía y Administración, al oriente del campus."},
	{"key": "porteria_45", "nombre": "Portería Carrera 30 / Calle 45", "zona": "Porterías", "cell": Vector2i(6, 2),
		"desc": "Acceso oriental, sobre la Carrera 30 hacia la Calle 45."},
	{"key": "bienestar", "nombre": "Bienestar Universitario y Comedor Central", "zona": "Deportes y bienestar", "cell": Vector2i(1, 4),
		"desc": "Comedor central y servicios de bienestar, al suroccidente."},
	{"key": "ancizar", "nombre": "Edificio Manuel Ancízar", "zona": "Núcleo central", "cell": Vector2i(2, 3),
		"desc": "Edificio emblemático de volumen blanco en el centro-sur, con los Posgrados de Ciencias Humanas al lado."},
	{"key": "biblioteca", "nombre": "Biblioteca Central Gabriel García Márquez", "zona": "Núcleo central", "cell": Vector2i(3, 3),
		"desc": "Edificio 102, de 10.000 m², con cubierta de vidrio sobre el vestíbulo, justo al sur de la plaza."},
	{"key": "humanas", "nombre": "Facultad de Ciencias Humanas (Orlando Fals Borda)", "zona": "Humanidades y artes", "cell": Vector2i(4, 3),
		"desc": "Edificios de humanidades, al suroriente de la plaza."},
	{"key": "derecho", "nombre": "Facultad de Derecho, Ciencias Políticas y Sociales", "zona": "Humanidades y artes", "cell": Vector2i(5, 3),
		"desc": "Debate, mítines y murales, al oriente sur del campus."},
	{"key": "artes", "nombre": "Facultad de Artes y Conservatorio de Música", "zona": "Humanidades y artes", "cell": Vector2i(6, 3),
		"desc": "Música y artes plásticas, en el extremo oriental."},
	{"key": "bosque", "nombre": "Bosque de la UN", "zona": "Zonas verdes", "cell": Vector2i(2, 4),
		"desc": "Zona arbolada con senderos, al suroccidente del campus."},
	{"key": "coliseo", "nombre": "Coliseo y Polideportivo", "zona": "Deportes y bienestar", "cell": Vector2i(3, 0),
		"desc": "Coliseo cubierto, canchas y gimnasio, en la franja norte."},
	{"key": "espejo", "nombre": "Espejo de Agua", "zona": "Zonas verdes", "cell": Vector2i(4, 4),
		"desc": "Plazoleta con espejo de agua y bloques de posgrado, al sur rumbo a la Calle 26."},
	{"key": "capilla", "nombre": "Capilla Cristo Maestro y Jardines", "zona": "Núcleo central", "cell": Vector2i(5, 4),
		"desc": "Capilla de 1953 con mural y torre campanario, rodeada de jardines al sur."},
	{"key": "porteria_cra45", "nombre": "Portería Carrera 45", "zona": "Porterías", "cell": Vector2i(2, 5),
		"desc": "Acceso suroccidental sobre la Carrera 45."},
	{"key": "jardines26", "nombre": "Jardines de la Calle 26", "zona": "Zonas verdes", "cell": Vector2i(4, 5),
		"desc": "Jardines y andenes al sur, junto a la Avenida El Dorado (Calle 26)."},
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
