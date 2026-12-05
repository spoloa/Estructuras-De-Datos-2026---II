class_name CampusLayouts
extends RefCounted
## Descripción de cada sala del campus de la UNAL (vista cenital, coordenadas normalizadas).
## La dibuja RoomMap. GENERADO: edita los datos con cuidado (ver el esquema en RoomMap.gd).
##
## Regla de oro: los edificios sólidos (bldg/building2/greenroof/sawtooth/metalroof/roof/poly/ell
## con solid=true) viven en la banda superior (y en píxeles < ~1250) y en los bordes; el corredor
## central (cruz de path en x≈0.5 e y≈0.5) y la zona de combate del medio quedan SIEMPRE libres de
## sólidos. El validador exige que ningún sólido cruce la banda ±360 px alrededor de (2800, 1600).
##
## Esta iteración reescribe las 32 salas con el repertorio enriquecido de RoomMap (FEAT-002):
## edificios con volumen (building2), techos realistas (clay/gable/sawtooth/greenroof/metalroof),
## aparejo de ladrillo, arcadas, graderías, jardineras, fuentes y espejos de agua, para que cada
## sala sea RECONOCIBLE y fiel al campus real.

const LAYOUTS := {
	# 0 · Plaza Central (Plaza Che) — celda (3,2), núcleo. Esplanada de ladrillo, Auditorio
	# León de Greiff como volumen blanco bajo con el mural del Che, Torre de Enfermería.
	# abre: N,S,E,W
	"plaza_che": [
		["ground", "lawn"],
		["fill", "stone", 0.16, 0.26, 0.68, 0.5],
		["fill", "brick", 0.3, 0.3, 0.4, 0.42],
		["path", "stone", 180, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 180, [0.0536, 0.5, 0.9464, 0.5]],
		# Auditorio León de Greiff: volumen blanco largo y bajo sobre la plaza, con el mural.
		["poly", "#8e3b34", "#e9e6df", [560, 360, 1320, 360, 1320, 1080, 560, 1080], true, true],
		["mural", 0.105, 0.3, 0.12, 0.2],
		["label", 0.1696, 0.21, "AUDITORIO LEÓN DE GREIFF", 40, 0.9],
		# Torre de Enfermería: volumen blanco alto (~10 pisos) al noroeste del centro.
		["building2", 0.3, 0.02, 0.12, 0.2, "#eef0f2", 10, 4, "flat", "TORRE DE ENFERMERÍA", true],
		# Registro y Matrícula "La Perola": gran techo rectangular oscuro al noreste.
		["roof", 3300, 340, 1000, 360, "#4a4a50", "#3a3a40", "h", true, "REGISTRO Y MATRÍCULA"],
		# Biblioteca Central (borde este), decorativa.
		["roof", 4350, 760, 1050, 430, "#c9c6c0", "#a8443c", "v", false, "BIBLIOTECA CENTRAL"],
		["statue", 0.5, 0.4],
		["fountain", 0.5, 0.5, 120],
		["planter", 0.22, 0.6, 0.1, 0.08],
		["planter", 0.68, 0.6, 0.1, 0.08],
		["trees", 0.0536, 0.0938, 0.1, 0.2, 10, 1],
		["trees", 0.84, 0.0938, 0.1, 0.2, 10, 2],
		["trees", 0.0536, 0.74, 0.14, 0.18, 14, 3],
		["trees", 0.82, 0.74, 0.14, 0.18, 14, 4],
		["props", "stall", 0.34, 0.76, 0.32, 0.03, 12, 5],
		["props", "bench", 0.22, 0.4, 0.1, 0.2, 10, 6],
		["props", "bench", 0.68, 0.4, 0.1, 0.2, 10, 7],
		["props", "lamp", 0.3, 0.3, 0.4, 0.42, 16, 8],
		["props", "bike", 0.72, 0.68, 0.16, 0.05, 10, 9],
		["label", 0.5, 0.62, "PLAZA CHE", 117, 0.2],
		["label", 0.5, 0.66, "(PLAZA SANTANDER)", 50, 0.2],
	],
	# 1 · Portería de la Calle 26 (JEFE) — celda (3,5), sur. Pórtico peatonal del CUB con dosel
	# blanco en voladizo, plaza de ladrillo con mural de piso, glorieta con fuente, Filosofía
	# (casona de teja) y Lenguas Extranjeras. CENTRO MUY LIBRE para el combate de la tanqueta.
	# abre: N,E,W
	"porteria_26": [
		["ground", "lawn"],
		["fill", "concrete", 0.04, 0.13, 0.92, 0.16],
		["fill", "brick", 0.2, 0.4, 0.6, 0.24],
		["mural", 0.36, 0.44, 0.28, 0.16],
		["path", "stone", 150, [0.5, 0.0938, 0.5, 0.82]],
		["path", "stone", 150, [0.0536, 0.5, 0.9464, 0.5]],
		# Pórtico del CUB: dosel blanco en voladizo (techo metálico decorativo, no sólido).
		["metalroof", 0.32, 0.26, 0.36, 0.08, 6, 1, false],
		# Depto. Filosofía: casona roja de teja (noroeste). Retranqueada hacia arriba para dejar
		# libre el hueco de la puerta W (acceso lateral).
		["building2", 0.02, 0.24, 0.2, 0.16, "#b0503c", 2, 4, "clay", "FILOSOFÍA", true],
		# Lenguas Extranjeras (noreste). Igual: libera el hueco de la puerta E.
		["building2", 0.78, 0.24, 0.2, 0.16, "#dfe3e8", 3, 4, "flat", "LENGUAS EXTRANJERAS", true],
		# Portería baja al norte: dos alas que dejan libre la puerta N central.
		["roof", 1700, 300, 650, 200, "#f4f4f2", "#dedede", "h", true, "PORTERÍA CALLE 26"],
		["roof", 3250, 300, 650, 200, "#f4f4f2", "#dedede", "h", true, ""],
		["fill", "asphalt", 0.0, 0.825, 1.0, 0.0813],
		["street", 0.0, 0.825, 1.0, 0.0813, "h", "AV. EL DORADO (CALLE 26)"],
		["fence", 0.0938, 0.82, 0.3, 0.82],
		["fence", 0.7, 0.82, 0.9062, 0.82],
		["fountain", 0.5, 0.5, 70],
		["trees", 0.0536, 0.0938, 0.14, 0.12, 8, 2],
		["trees", 0.82, 0.0938, 0.14, 0.12, 8, 3],
		["props", "lamp", 0.1, 0.68, 0.8, 0.1, 9, 5],
		["props", "bench", 0.3, 0.68, 0.4, 0.04, 6, 6],
		["label", 0.5, 0.72, "PORTERÍA CALLE 26", 70, 0.18],
	],
	# 2 · Estadio Alfonso López — celda (1,0), norte. Óvalo con pista de atletismo rojo-ladrillo,
	# cancha de pasto e infield, graderías laterales. abre: S,E
	"estadio": [
		["ground", "lawn"],
		# Accesos: solo S (hacia icn) y E (hacia zona_deportiva); el cruce queda en el centro.
		["path", "dirt", 150, [0.5, 0.5, 0.5, 0.9062]],
		["path", "dirt", 150, [0.5, 0.5, 0.9464, 0.5]],
		["ell", "#7d7d74", "#4d4d47", 2800, 1600, 2150, 1230, false, false],
		["ell", "#b24a36", "#8c3626", 2800, 1600, 2020, 1130, false, false],
		["ell", "#c25544", "#8c3626", 2800, 1600, 1840, 1010, false, false],
		["ell", "#3f3b44", "#2a2830", 2800, 1600, 1680, 900, false, false],
		["ell", "#3f7d36", "#2b5a27", 2800, 1600, 1520, 760, false, false],
		["fill", "pitch", 0.31, 0.33, 0.38, 0.34],
		["ell", "#3f7d36", "#e8f0e0", 2800, 1600, 150, 150, false, false],
		# Graderías laterales (decorativas, no obstruyen la pista).
		["bleachers", 0.045, 0.4, 0.07, 0.2, "v"],
		["bleachers", 0.885, 0.4, 0.07, 0.2, "v"],
		["poly", "#d8d4cb", "#8f8b80", [2200, 520, 3400, 520, 3400, 720, 2200, 720], false, true],
		["props", "lamp", 0.1, 0.11, 0.8, 0.78, 24, 1],
		["trees", 0.0536, 0.0938, 0.07, 0.8125, 10, 2],
		["trees", 0.8764, 0.0938, 0.07, 0.8125, 10, 3],
		["label", 0.5, 0.5, "ESTADIO ALFONSO LÓPEZ PUMAREJO", 70, 0.38],
	],
	# 3 · Zona Deportiva y Diamante de Béisbol — celda (2,0), norte. abre: S,E,W
	"zona_deportiva": [
		["ground", "lawn"],
		["fill", "pitch", 0.09, 0.13, 0.22, 0.2],
		["fill", "pitch", 0.69, 0.13, 0.22, 0.2],
		["fill", "dirt", 0.62, 0.62, 0.3, 0.28],
		["diamond", 0.77, 0.76, 240],
		["fill", "pitch", 0.09, 0.66, 0.2, 0.2],
		["fence", 0.09, 0.35, 0.31, 0.35],
		["fence", 0.69, 0.35, 0.91, 0.35],
		["bleachers", 0.33, 0.4, 0.34, 0.05, "h"],
		# N cerrado (borde norte del campus): el brazo vertical solo baja al sur.
		["path", "dirt", 143, [0.5, 0.5, 0.5, 0.9062]],
		["path", "dirt", 143, [0.0536, 0.5, 0.9464, 0.5]],
		["label", 0.5, 0.5, "ZONA DEPORTIVA", 85, 0.22],
		["props", "lamp", 0.09, 0.13, 0.82, 0.76, 14, 2],
		["trees", 0, 0, 1, 0.0938, 34, 3],
		["trees", 0, 0.9062, 1, 0.0938, 34, 4],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 5],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 6],
	],
	# 4 · Edificio de Ciencia y Tecnología (CyT) — celda (4,0), norte. Bloque moderno en L con
	# escaleras y varias cubiertas verdes CIRCULARES plantadas (rasgo clave). abre: S,W
	"cyt": [
		["ground", "lawn"],
		["fill", "concrete", 0.1, 0.26, 0.8, 0.16],
		["fill", "asphalt", 0.6, 0.68, 0.34, 0.22],
		# Abre S (ingenieria) y W (coliseo); N y E cerrados con el bloque y arbolado.
		["path", "stone", 150, [0.5, 0.5, 0.5, 0.9062]],
		["path", "stone", 150, [0.0536, 0.5, 0.5, 0.5]],
		# Bloque en L moderno (volumen) partido en dos alas: libre el hueco de la puerta N central.
		["building2", 0.08, 0.06, 0.33, 0.18, "#e8e8e4", 4, 6, "flat", "EDIFICIO 454 · CIENCIA Y TECNOLOGÍA", true],
		["building2", 0.59, 0.06, 0.33, 0.18, "#e8e8e4", 4, 6, "flat", "", true],
		["poly", "#d4d4d0", "#8d8d86", [3350, 700, 3650, 700, 3650, 1120, 3350, 1120], true, true],
		# Cubiertas verdes circulares (domos plantados).
		["greenroof", 0.1, 0.26, 0.1, 0.1, "dome", false],
		["greenroof", 0.24, 0.26, 0.1, 0.1, "dome", false],
		["greenroof", 0.78, 0.26, 0.1, 0.1, "dome", false],
		["stairs", 0.44, 0.26, 0.12, 0.03],
		["props", "car", 0.62, 0.7, 0.3, 0.18, 24, 2],
		["trees", 0.0536, 0.6, 0.3, 0.3, 18, 3],
		# Cierre arbolado del borde E (sin vecino).
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 10],
		["props", "bench", 0.3, 0.6, 0.4, 0.04, 10, 4],
		["props", "lamp", 0.1, 0.6, 0.8, 0.26, 12, 5],
	],
	# 5 · Observatorio Astronómico Nacional — celda (3,4). Edificio bajo de ladrillo con
	# DOS cúpulas plateadas, entre jardines. abre: N,S,E,W
	"observatorio": [
		["ground", "lawn"],
		["fill", "garden", 0.1, 0.66, 0.34, 0.22],
		["fill", "stone", 0.3, 0.3, 0.4, 0.14],
		["path", "stone", 120, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 120, [0.0536, 0.5, 0.9464, 0.5]],
		# Base de ladrillo, retranqueada hacia el centro para dejar libre la puerta N.
		["roof", 1500, 760, 1300, 360, "#a9553a", "#6a3322", "h", true, "OBSERVATORIO"],
		# Dos cúpulas plateadas (sobre la base, debajo del hueco de puerta N).
		["ell", "#c9ccd2", "#7d828a", 1850, 900, 190, 190, true, true],
		["ell", "#e6e8ec", "#9aa0a6", 1850, 880, 110, 110, false, false],
		["ell", "#c9ccd2", "#7d828a", 2450, 920, 160, 160, true, true],
		["ell", "#e6e8ec", "#9aa0a6", 2450, 900, 95, 95, false, false],
		["label", 0.375, 0.28, "OBSERVATORIO ASTRONÓMICO NACIONAL", 39, 0.9],
		["trees", 0.0536, 0.0938, 0.18, 0.4, 24, 2],
		["trees", 0.62, 0.0938, 0.32, 0.26, 24, 3],
		["props", "flowers", 0.1, 0.66, 0.34, 0.22, 36, 4],
		["props", "bench", 0.3, 0.6, 0.4, 0.04, 8, 5],
		["props", "lamp", 0.1, 0.56, 0.8, 0.26, 10, 6],
	],
	# 6 · Instituto de Ciencias Naturales (Biología) — celda (1,1). Bloques bajos entre
	# arbolado muy denso, glorietas, cubiertas verdes. abre: N,S,E
	"icn": [
		["ground", "lawn"],
		["fill", "dirt", 0.68, 0.62, 0.26, 0.28],
		# Abre N (estadio), S (medicina) y E (ciencias); W cerrado con arbolado denso.
		["path", "dirt", 120, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "dirt", 120, [0.5, 0.5, 0.9464, 0.5]],
		["roof", 1300, 420, 1000, 300, "#c9c5bb", "#9a968c", "h", true, "BIOLOGÍA (420)"],
		["roof", 3350, 420, 900, 300, "#c9c5bb", "#9a968c", "h", true, "COLECCIONES"],
		["greenroof", 0.08, 0.24, 0.14, 0.1, "gable", true],
		["label", 0.09, 0.2, "HERBARIO", 38, 0.9],
		["trees", 0.0536, 0.0938, 0.9, 0.16, 70, 2],
		["trees", 0.0536, 0.62, 0.42, 0.28, 44, 3],
		["trees", 0.78, 0.26, 0.16, 0.24, 18, 4],
		["trees", 0.04, 0.3, 0.1, 0.4, 16, 5],
		["props", "bench", 0.3, 0.6, 0.38, 0.04, 8, 6],
		["label", 0.5, 0.52, "INSTITUTO DE CIENCIAS NATURALES", 50, 0.2],
	],
	# 7 · Facultad de Ciencias Agrarias — celda (0,2), occidente. Parcelas, invernaderos, potreros.
	# abre: S,E
	"agrarias": [
		["ground", "lawn"],
		["fill", "dirt", 0.1, 0.62, 0.36, 0.28],
		# Esquina NW del campus: abre S (hemeroteca) y E (medicina); N y W cerrados.
		["path", "dirt", 130, [0.5, 0.5, 0.5, 0.9062]],
		["path", "dirt", 130, [0.5, 0.5, 0.9464, 0.5]],
		["building2", 0.08, 0.06, 0.33, 0.18, "#d6d2c6", 2, 6, "clay", "EDIFICIO GLORIA AMPARO GALEANO", true],
		["bldg", 0.62, 0.09, 0.14, 0.14, "greenhouse", "INVERNADERO", true],
		["bldg", 0.78, 0.09, 0.14, 0.14, "greenhouse", "INVERNADERO", true],
		["fill", "garden", 0.12, 0.66, 0.08, 0.2],
		["fill", "garden", 0.22, 0.66, 0.08, 0.2],
		["fill", "garden", 0.32, 0.66, 0.08, 0.2],
		["planter", 0.56, 0.62, 0.1, 0.1],
		["props", "flowers", 0.1, 0.62, 0.36, 0.28, 40, 2],
		["trees", 0.0536, 0.3, 0.12, 0.4, 14, 3],
		["trees", 0.8, 0.62, 0.14, 0.28, 12, 4],
		["props", "car", 0.56, 0.42, 0.14, 0.04, 6, 5],
		["label", 0.5, 0.5, "FACULTAD DE CIENCIAS AGRARIAS", 55, 0.2],
	],
	# 8 · Medicina Veterinaria y Zootecnia — celda (1,3), occidente. Complejo en U con techos
	# de teja ROJA; corrales. abre: N,S,E,W
	"veterinaria": [
		["ground", "lawn"],
		["path", "dirt", 130, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "dirt", 130, [0.0536, 0.5, 0.9464, 0.5]],
		# Complejo en U de teja roja (barra norte + dos alas).
		["roof", 700, 360, 1600, 280, "#b5533a", "#9c432c", "h", true, "MEDICINA VETERINARIA Y ZOOTECNIA"],
		["roof", 700, 640, 300, 560, "#b5533a", "#9c432c", "v", true, ""],
		["roof", 2000, 640, 300, 560, "#b5533a", "#9c432c", "v", true, ""],
		["building2", 0.6, 0.11, 0.3, 0.16, "#dfe3e8", 3, 5, "clay", "HOSPITAL VETERINARIO", true],
		["fill", "dirt", 0.6, 0.64, 0.3, 0.24],
		["fence", 0.6, 0.64, 0.9, 0.64],
		["fence", 0.6, 0.88, 0.9, 0.88],
		["fence", 0.6, 0.64, 0.6, 0.88],
		["fence", 0.9, 0.64, 0.9, 0.88],
		["poly", "#a48a64", "#5e4f38", [600, 2250, 1900, 2250, 1900, 2680, 600, 2680], false, true],
		["label", 0.2232, 0.78, "ESTABLOS", 44, 0.9],
		["trees", 0.0536, 0.42, 0.1, 0.3, 12, 2],
		["props", "car", 0.14, 0.42, 0.14, 0.04, 6, 4],
		["props", "bench", 0.3, 0.42, 0.3, 0.03, 6, 5],
	],
	# 9 · Facultad de Ciencias — celda (2,1), norte de la plaza. Bloques de laboratorio.
	# abre: N,S,E,W
	"ciencias": [
		["ground", "lawn"],
		["fill", "stone", 0.3, 0.3, 0.4, 0.4],
		["path", "stone", 182, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 182, [0.0536, 0.5, 0.9464, 0.5]],
		["building2", 0.08, 0.06, 0.26, 0.17, "#e9e6df", 4, 5, "flat", "FACULTAD DE CIENCIAS", true],
		["building2", 0.66, 0.06, 0.26, 0.17, "#e9e6df", 4, 5, "flat", "MATEMÁTICAS Y FÍSICA", true],
		["building2", 0.08, 0.72, 0.24, 0.16, "#b9825f", 3, 4, "clay", "QUÍMICA", false],
		["building2", 0.68, 0.72, 0.24, 0.16, "#8d9195", 3, 5, "flat", "LABORATORIOS", false],
		["statue", 0.5, 0.42],
		["props", "bench", 0.34, 0.6, 0.32, 0.03, 8, 1],
		["props", "lamp", 0.3, 0.3, 0.4, 0.4, 12, 2],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 4],
		["trees", 0.34, 0.63, 0.32, 0.04, 10, 5],
	],
	# 10 · Auditorio León de Greiff — celda (3,1), núcleo. El volumen blanco con el gran muro de
	# murales sobre la plaza, en primer plano. abre: N,S,E,W
	"auditorio": [
		["ground", "stone"],
		["fill", "concrete", 0.2, 0.32, 0.6, 0.36],
		["path", "stone", 221, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 221, [0.0536, 0.5, 0.9464, 0.5]],
		# Fachada del auditorio partida en dos cuerpos: libre el hueco de la puerta N central.
		["poly", "#8e3b34", "#e9e6df", [700, 380, 2340, 380, 2340, 820, 700, 820], true, true],
		["poly", "#8e3b34", "#e9e6df", [3260, 380, 4900, 380, 4900, 820, 3260, 820], true, true],
		["mural", 0.14, 0.26, 0.72, 0.05],
		["poly", "#c9c6c0", "#8f8b80", [2200, 820, 3400, 820, 3400, 1120, 2200, 1120], false, true],
		["stairs", 0.42, 0.35, 0.16, 0.025],
		["label", 0.5, 0.205, "AUDITORIO LEÓN DE GREIFF", 50, 0.9],
		["building2", 0.08, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "SALAS DE ENSAYO", false],
		["building2", 0.68, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "TEATRO", false],
		["props", "lamp", 0.2, 0.4, 0.6, 0.22, 16, 1],
		["props", "bush", 0.2, 0.62, 0.6, 0.03, 14, 2],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 4],
		["label", 0.5, 0.5, "MONUMENTO NACIONAL", 60, 0.18],
	],
	# 11 · Facultad de Ingeniería (Edificio 401) — celda (4,1), norte. Bloque larguísimo con
	# cubiertas de teja en SERRUCHO (sawtooth), fachada blanca con celosías, ventanal central,
	# plaza de ladrillo con un gran árbol y cicloparqueaderos. abre: N,S,E,W
	"ingenieria": [
		["ground", "lawn"],
		["fill", "brick", 0.24, 0.33, 0.52, 0.3],
		["path", "stone", 160, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 160, [0.0536, 0.5, 0.9464, 0.5]],
		# Barra blanca con celosías + serrucho encima (en la banda superior, sólido).
		# Partida en dos tramos dejando libre el hueco de la puerta N central.
		["roof", 900, 380, 1440, 220, "#f1efe9", "#cfcabf", "h", true, "EDIFICIO 401 · JULIO GARAVITO ARMERO"],
		["roof", 3260, 380, 1440, 220, "#f1efe9", "#cfcabf", "h", true, ""],
		["sawtooth", 0.16, 0.12, 0.68, 0.08, 9, false],
		# Ventanal central (celosía) decorativo.
		["poly", "#e8e4dc", "#9a968c", [2300, 600, 3300, 600, 3300, 980, 2300, 980], false, true],
		["stairs", 0.44, 0.3, 0.12, 0.02],
		["tree", 0.5, 0.52, 150],
		["trees", 0.0536, 0.62, 0.16, 0.28, 12, 1],
		["trees", 0.78, 0.62, 0.16, 0.28, 12, 2],
		["props", "bike", 0.3, 0.6, 0.4, 0.05, 16, 3],
		["props", "bench", 0.3, 0.42, 0.4, 0.04, 10, 4],
		["props", "lamp", 0.26, 0.4, 0.48, 0.22, 12, 5],
		["label", 0.5, 0.5, "FACULTAD DE INGENIERÍA", 60, 0.2],
	],
	# 12 · Laboratorios y patios técnicos de Ingeniería — celda (5,1), norte. Galpones + patios.
	# abre: S,E,W
	"labs_ing": [
		["ground", "gravel"],
		["fill", "concrete", 0.34, 0.34, 0.32, 0.32],
		# N cerrado (borde norte): el brazo vertical solo baja al sur (economicas).
		["path", "stone", 156, [0.5, 0.5, 0.5, 0.9062]],
		["path", "stone", 156, [0.0536, 0.5, 0.9464, 0.5]],
		["sawtooth", 0.06, 0.1, 0.3, 0.14, 4, true],
		["sawtooth", 0.64, 0.1, 0.3, 0.14, 4, true],
		["label", 0.2, 0.08, "LAB. ESTRUCTURAS", 38, 0.9],
		["label", 0.78, 0.08, "LAB. HIDRÁULICA", 38, 0.9],
		["building2", 0.08, 0.72, 0.24, 0.16, "#9a9ea2", 2, 4, "flat", "TALLERES", false],
		["building2", 0.68, 0.72, 0.24, 0.16, "#cfcabf", 2, 4, "flat", "LABORATORIOS", false],
		["props", "car", 0.36, 0.38, 0.28, 0.24, 10, 1],
		["props", "lamp", 0.1, 0.42, 0.8, 0.2, 10, 2],
		["trees", 0, 0.0938, 0.0536, 0.8125, 14, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 14, 4],
	],
	# 13 · Museo de Arquitectura Leopoldo Rother — celda (6,1), oriente (Carrera 30). Volumen de
	# ladrillo modernista. abre: S,W
	"museo_arq": [
		["ground", "lawn"],
		["fill", "stone", 0.3, 0.3, 0.4, 0.4],
		# Esquina NE: abre S (porteria_45) y W (labs_ing); N y E (Carrera 30) cerrados.
		["path", "brick", 156, [0.5, 0.5, 0.5, 0.9062]],
		["path", "brick", 156, [0.0536, 0.5, 0.5, 0.5]],
		["building2", 0.08, 0.06, 0.32, 0.18, "#b9825f", 2, 5, "flat", "MUSEO LEOPOLDO ROTHER", true],
		["building2", 0.66, 0.06, 0.26, 0.17, "#b9825f", 3, 4, "clay", "ARQUITECTURA", true],
		["pond", 0.14, 0.68, 0.24, 0.16],
		["pond", 0.62, 0.68, 0.24, 0.16],
		["statue", 0.5, 0.42],
		["trees", 0.42, 0.6, 0.16, 0.05, 6, 1],
		["props", "bench", 0.34, 0.6, 0.32, 0.03, 8, 2],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 4],
	],
	# 14 · Hemeroteca Nacional — celda (0,3), occidente. Bloque sobrio entre potreros.
	# abre: N,E
	"hemeroteca": [
		["ground", "lawn"],
		["fill", "stone", 0.32, 0.32, 0.36, 0.36],
		# Borde W del campus: abre N (agrarias) y E (veterinaria); S y W cerrados.
		["path", "stone", 208, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 208, [0.5, 0.5, 0.9464, 0.5]],
		# Dos alas que dejan libre la puerta N central (acceso a agrarias).
		["building2", 0.14, 0.04, 0.26, 0.2, "#d9d6ce", 4, 5, "flat", "HEMEROTECA NACIONAL", true],
		["building2", 0.6, 0.04, 0.26, 0.2, "#d9d6ce", 4, 5, "flat", "", true],
		# Borde S: dos barras bajas de archivo que dejan libre el hueco de la puerta S central.
		["building2", 0.08, 0.78, 0.33, 0.14, "#b9825f", 2, 5, "clay", "ARCHIVO", true],
		["building2", 0.59, 0.78, 0.33, 0.14, "#b9825f", 2, 5, "clay", "SALAS", true],
		["statue", 0.5, 0.42],
		["props", "bench", 0.34, 0.6, 0.32, 0.03, 8, 1],
		# Cierre arbolado del borde W (sin vecino).
		["trees", 0.0536, 0.0938, 0.0536, 0.8125, 16, 2],
		["trees", 0.82, 0.42, 0.12, 0.3, 12, 3],
		["label", 0.5, 0.5, "HEMEROTECA NACIONAL", 55, 0.2],
	],
	# 15 · Facultad de Medicina — celda (1,2), occidente. Bloque largo con parqueadero al frente.
	# abre: N,S,E,W
	"medicina": [
		["ground", "lawn"],
		["fill", "asphalt", 0.1, 0.64, 0.74, 0.22],
		["fill", "concrete", 0.09, 0.3, 0.78, 0.05],
		["path", "stone", 150, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 150, [0.0536, 0.5, 0.9464, 0.5]],
		# Dos alas que dejan libre el hueco de la puerta N central.
		["building2", 0.08, 0.1, 0.33, 0.17, "#8d9195", 4, 7, "flat", "FACULTAD DE MEDICINA", true],
		["building2", 0.59, 0.1, 0.33, 0.17, "#8d9195", 4, 7, "flat", "HOSPITAL UNIVERSITARIO", true],
		["poly", "#b8bcc0", "#55595d", [2352, 440, 3248, 440, 3248, 760, 2352, 760], false, false],
		["props", "car", 0.12, 0.66, 0.7, 0.18, 44, 2],
		["props", "lamp", 0.1, 0.64, 0.74, 0.22, 10, 3],
		["trees", 0.0536, 0.4, 0.08, 0.2, 8, 4],
		["trees", 0.86, 0.4, 0.08, 0.2, 8, 5],
	],
	# 16 · Torre de Enfermería — celda (2,2), occidente de la plaza. Torre blanca alta.
	# abre: N,S,E,W
	"enfermeria": [
		["ground", "lawn"],
		["fill", "stone", 0.32, 0.32, 0.36, 0.36],
		["path", "stone", 169, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 169, [0.0536, 0.5, 0.9464, 0.5]],
		["building2", 0.12, 0.04, 0.16, 0.22, "#eef0f2", 10, 4, "flat", "TORRE DE ENFERMERÍA", true],
		# Facultad partida en dos cuerpos: libre el hueco de la puerta N central.
		["building2", 0.28, 0.06, 0.13, 0.14, "#e9e6df", 3, 6, "flat", "FACULTAD DE ENFERMERÍA", true],
		["building2", 0.59, 0.06, 0.13, 0.14, "#e9e6df", 3, 6, "flat", "", true],
		["building2", 0.72, 0.72, 0.2, 0.16, "#eef0f2", 2, 4, "flat", "CENTRO DE SIMULACIÓN", false],
		["fill", "garden", 0.1, 0.72, 0.22, 0.16],
		["props", "flowers", 0.1, 0.72, 0.22, 0.16, 28, 1],
		["statue", 0.5, 0.42],
		["props", "bench", 0.34, 0.6, 0.32, 0.03, 8, 2],
		["trees", 0.74, 0.42, 0.16, 0.26, 10, 3],
		["label", 0.5, 0.56, "ENFERMERÍA", 60, 0.2],
	],
	# 17 · Edificio Uriel Gutiérrez — celda (4,2), oriente de la plaza. Gran volumen con patio
	# interior de ladrillo escalonado (pirámide invertida). abre: N,S,E,W
	"uriel": [
		["ground", "stone"],
		["fill", "concrete", 0.3, 0.3, 0.4, 0.4],
		["path", "stone", 195, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 195, [0.0536, 0.5, 0.9464, 0.5]],
		# Gran volumen partido en dos cuerpos: libre el hueco de la puerta N central.
		["building2", 0.24, 0.04, 0.17, 0.2, "#e8e8e4", 6, 10, "flat", "EDIFICIO URIEL GUTIÉRREZ", true],
		["building2", 0.59, 0.04, 0.17, 0.2, "#e8e8e4", 6, 10, "flat", "", true],
		# Patio interior de ladrillo escalonado.
		["fill", "brick", 0.4, 0.26, 0.2, 0.08],
		["fill", "brick", 0.43, 0.27, 0.14, 0.05],
		["stairs", 0.42, 0.26, 0.16, 0.025],
		["building2", 0.08, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "AULAS", false],
		["building2", 0.68, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "OFICINAS", false],
		["statue", 0.5, 0.42],
		["props", "bike", 0.34, 0.6, 0.32, 0.03, 12, 1],
		["props", "lamp", 0.3, 0.42, 0.4, 0.18, 10, 2],
		["label", 0.5, 0.56, "EDIFICIO URIEL GUTIÉRREZ", 52, 0.2],
	],
	# 18 · Facultad de Ciencias Económicas — celda (5,2), oriente. Ladrillo con ARCADAS de arcos
	# redondos, escalera monumental de ladrillo, patio-jardín con busto, techos irregulares.
	# abre: N,S,E,W
	"economicas": [
		["ground", "lawn"],
		["fill", "brick", 0.3, 0.32, 0.4, 0.36],
		["path", "brick", 140, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "brick", 140, [0.0536, 0.5, 0.9464, 0.5]],
		# Dos alas de ladrillo con arcadas blancas al frente (noroeste y noreste).
		["building2", 0.06, 0.06, 0.28, 0.14, "#b4533c", 3, 5, "clay", "FACULTAD DE CIENCIAS ECONÓMICAS", true],
		["arcade", 0.06, 0.2, 0.28, 0.06, 6],
		["building2", 0.66, 0.06, 0.28, 0.14, "#b4533c", 3, 5, "clay", "ADMINISTRACIÓN", true],
		["arcade", 0.66, 0.2, 0.28, 0.06, 6],
		# Escalera monumental de ladrillo hacia el patio-jardín.
		["stairs", 0.42, 0.6, 0.16, 0.04],
		["statue", 0.5, 0.56],
		["planter", 0.3, 0.7, 0.1, 0.08],
		["planter", 0.6, 0.7, 0.1, 0.08],
		["props", "bench", 0.32, 0.46, 0.36, 0.03, 8, 2],
		["trees", 0.0536, 0.6, 0.14, 0.28, 10, 3],
		["trees", 0.8, 0.6, 0.14, 0.28, 10, 4],
	],
	# 19 · Portería Carrera 30 / Calle 45 — celda (6,2), acceso oriental sobre la Carrera 30.
	# abre: N,S,W
	"porteria_45": [
		["ground", "stone"],
		["path", "stone", 195, [0.5, 0.0938, 0.5, 0.9062]],
		# E cerrado por la Carrera 30; el acceso horizontal solo va al W (economicas).
		["path", "stone", 195, [0.0536, 0.5, 0.5, 0.5]],
		["fill", "asphalt", 0.9464, 0, 0.0536, 1],
		["street", 0.9464, 0, 0.0536, 1, "v", "CARRERA 30"],
		["fill", "concrete", 0.82, 0.4, 0.12, 0.2],
		["fence", 0.9464, 0.0938, 0.9464, 0.4],
		["fence", 0.9464, 0.6, 0.9464, 0.9062],
		["poly", "#f4f4f2", "#dedede", [4600, 1320, 5050, 1320, 5050, 1880, 4600, 1880], false, true],
		# Edificios al norte dejando libre la puerta N central (acceso a museo_arq).
		["building2", 0.08, 0.06, 0.26, 0.16, "#eef0f2", 2, 5, "flat", "EDIFICIO DE SEGURIDAD", true],
		["building2", 0.64, 0.06, 0.2, 0.16, "#eef0f2", 2, 4, "flat", "OFICINAS", true],
		["building2", 0.08, 0.72, 0.24, 0.16, "#b9825f", 2, 4, "clay", "ADMISIÓN", false],
		["props", "car", 0.9, 0.1, 0.03, 0.8, 10, 1],
		["label", 0.5, 0.56, "PORTERÍA CARRERA 30", 70, 0.22],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 2],
		["trees", 0.34, 0.74, 0.3, 0.14, 12, 3],
	],
	# 20 · Bienestar y Cafetería Central — celda (1,3). Gran techo verde musgo a DOS AGUAS (gable),
	# columnata al frente y GRADERÍAS de ladrillo. abre: N,E
	"bienestar": [
		["ground", "stone"],
		["fill", "concrete", 0.5, 0.3, 0.42, 0.22],
		# Abre N (veterinaria) y E (bosque); S y W cerrados.
		["path", "stone", 150, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 150, [0.5, 0.5, 0.9464, 0.5]],
		# Comedor central: cubierta verde musgo a dos aguas (NW, deja libre la puerta N).
		["greenroof", 0.06, 0.1, 0.3, 0.18, "gable", true],
		["label", 0.1564, 0.21, "COMEDOR CENTRAL", 44, 0.9],
		# Columnata al frente (arcos/porche decorativo).
		["arcade", 0.06, 0.28, 0.3, 0.05, 7],
		# Graderías de ladrillo cerrando el borde S (sin vecino).
		["bleachers", 0.1, 0.78, 0.8, 0.12, "h"],
		# Cierre arbolado del borde W (sin vecino).
		["trees", 0.0536, 0.0938, 0.0536, 0.8125, 16, 5],
		["props", "stall", 0.5, 0.33, 0.42, 0.14, 10, 2],
		["props", "bench", 0.5, 0.6, 0.42, 0.04, 12, 3],
		["trees", 0.42, 0.6, 0.16, 0.18, 8, 4],
		["label", 0.7, 0.5, "BIENESTAR UNIVERSITARIO", 48, 0.2],
	],
	# 21 · Edificio Manuel Ancízar — celda (2,3), núcleo. Gran volumen blanco emblemático.
	# abre: N,S,E,W
	"ancizar": [
		["ground", "lawn"],
		["fill", "stone", 0.3, 0.3, 0.4, 0.4],
		["path", "stone", 195, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 195, [0.0536, 0.5, 0.9464, 0.5]],
		# Gran volumen partido en dos cuerpos: libre el hueco de la puerta N central.
		["building2", 0.22, 0.04, 0.19, 0.2, "#eef0f2", 7, 12, "flat", "EDIFICIO MANUEL ANCÍZAR", true],
		["building2", 0.59, 0.04, 0.19, 0.2, "#eef0f2", 7, 12, "flat", "", true],
		["stairs", 0.42, 0.25, 0.16, 0.025],
		["building2", 0.08, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "AULAS", false],
		["building2", 0.68, 0.72, 0.24, 0.16, "#eef0f2", 2, 4, "flat", "AULAS", false],
		["fountain", 0.5, 0.5, 100],
		["props", "bench", 0.34, 0.62, 0.32, 0.03, 8, 1],
		["props", "lamp", 0.3, 0.42, 0.4, 0.18, 10, 2],
		["label", 0.5, 0.58, "EDIFICIO MANUEL ANCÍZAR", 52, 0.2],
	],
	# 22 · Biblioteca Central Gabriel García Márquez — celda (3,3), núcleo. Edificio 102, gran
	# volumen con cubierta de VIDRIO sobre el vestíbulo. abre: N,S,E,W
	"biblioteca": [
		["ground", "lawn"],
		["fill", "stone", 0.3, 0.34, 0.4, 0.3],
		# Interior: abre a los cuatro lados; el brazo S baja hasta observatorio.
		["path", "stone", 170, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 140, [0.0536, 0.5, 0.9464, 0.5]],
		# Gran volumen partido en dos cuerpos: libre el hueco de la puerta N central.
		["building2", 0.26, 0.04, 0.15, 0.2, "#d9d6ce", 4, 9, "flat", "BIBLIOTECA CENTRAL GABRIEL GARCÍA MÁRQUEZ", true],
		["building2", 0.59, 0.04, 0.15, 0.2, "#d9d6ce", 4, 9, "flat", "", true],
		# Cubierta de vidrio sobre el vestíbulo (lucernario metálico, decorativo).
		["metalroof", 0.38, 0.24, 0.24, 0.06, 5, 1, false],
		["stairs", 0.42, 0.3, 0.16, 0.025],
		# Setos ornamentales a los lados del andén S (no bloquean la puerta central).
		["ell", "#3f7a38", "#2b5a27", 1650, 2600, 320, 120, false, false],
		["ell", "#3f7a38", "#2b5a27", 3950, 2600, 320, 120, false, false],
		["props", "bench", 0.32, 0.6, 0.36, 0.04, 16, 1],
		["props", "lamp", 0.3, 0.42, 0.4, 0.18, 12, 2],
		["trees", 0.0536, 0.42, 0.1, 0.3, 10, 3],
		["trees", 0.84, 0.42, 0.1, 0.3, 10, 4],
		["label", 0.5, 0.58, "EDIFICIO 102", 55, 0.2],
	],
	# 23 · Facultad de Ciencias Humanas — celda (4,3), sur de la plaza. Bloques de ladrillo con
	# patios; pozo de agua al estilo Salmona. abre: N,S,E,W
	"humanas": [
		["ground", "brick"],
		["fill", "lawn", 0.1, 0.6, 0.3, 0.3],
		["path", "brick", 170, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "brick", 150, [0.0536, 0.5, 0.9464, 0.5]],
		["building2", 0.08, 0.06, 0.3, 0.18, "#b9825f", 3, 5, "clay", "POSGRADOS C. HUMANAS (SALMONA)", true],
		["building2", 0.62, 0.06, 0.3, 0.18, "#b9825f", 3, 5, "clay", "FACULTAD DE CIENCIAS HUMANAS", true],
		["ell", "#a96d4c", "#6e4331", 1900, 760, 200, 200, false, true],
		["stairs", 0.52, 0.26, 0.1, 0.02],
		["ell", "#a96d4c", "#6e4331", 4400, 2400, 420, 420, false, false],
		["ell", "#6f9fc4", "#4b7ea3", 4400, 2400, 320, 320, false, false],
		["label", 0.7857, 0.86, "POZO DE AGUA", 46, 0.3],
		["trees", 0.1, 0.6, 0.3, 0.05, 10, 1],
		["props", "bench", 0.34, 0.6, 0.32, 0.04, 12, 2],
		["props", "lamp", 0.3, 0.42, 0.4, 0.18, 10, 3],
	],
	# 24 · Facultad de Derecho — celda (5,3), sur. Fachada blanca art-decó, ventanal central,
	# murales rojo/negro a los lados, escalinata; planta en U con techo rojo. abre: N,S,E,W
	"derecho": [
		["ground", "lawn"],
		["fill", "stone", 0.3, 0.34, 0.4, 0.3],
		["path", "stone", 140, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 140, [0.0536, 0.5, 0.9464, 0.5]],
		# Barra blanca art-decó partida en dos cuerpos: libre el hueco de la puerta N central.
		["building2", 0.1, 0.06, 0.31, 0.14, "#f3f1ea", 3, 10, "clay", "DERECHO Y CIENCIAS POLÍTICAS", true],
		["building2", 0.59, 0.06, 0.11, 0.14, "#f3f1ea", 3, 10, "clay", "", true],
		["roof", 600, 640, 300, 520, "#b5533a", "#9c432c", "v", true, ""],
		["roof", 2000, 640, 300, 520, "#b5533a", "#9c432c", "v", true, ""],
		["mural", 0.1, 0.22, 0.14, 0.14],
		["mural", 0.48, 0.22, 0.14, 0.14],
		["stairs", 0.3, 0.2, 0.12, 0.02],
		["building2", 0.68, 0.06, 0.24, 0.16, "#f3f1ea", 3, 5, "flat", "BIBLIOTECA DE DERECHO", false],
		["statue", 0.5, 0.42],
		["trees", 0.0536, 0.42, 0.14, 0.3, 12, 2],
		["trees", 0.8, 0.42, 0.14, 0.3, 12, 3],
		["props", "bench", 0.32, 0.6, 0.36, 0.03, 10, 4],
	],
	# 25 · Facultad de Artes y Conservatorio — celda (6,3), oriente. Dos bloques de CONCRETO gris
	# claro con vidrio negro, patio de césped rayado con escaleras, Conservatorio. abre: N,W
	"artes": [
		["ground", "lawn"],
		["fill", "lawn", 0.3, 0.32, 0.4, 0.36],
		# Esquina SE: abre N (porteria_45) y W (derecho); S y E cerrados.
		["path", "stone", 150, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 150, [0.0536, 0.5, 0.5, 0.5]],
		# Dos bloques que dejan libre el hueco de la puerta N central.
		["building2", 0.08, 0.06, 0.33, 0.2, "#9fa3a7", 4, 3, "flat", "303C · ESPACIOS PARA LAS ARTES", true],
		["poly", "#2a2d31", "#1a1c1f", [650, 480, 1150, 480, 1150, 980, 650, 980], false, false],
		["building2", 0.59, 0.06, 0.33, 0.2, "#9fa3a7", 4, 3, "flat", "FACULTAD DE ARTES", true],
		["poly", "#2a2d31", "#1a1c1f", [4450, 480, 4950, 480, 4950, 980, 4450, 980], false, false],
		["label", 0.5, 0.74, "CONSERVATORIO DE MÚSICA", 44, 0.2],
		["stairs", 0.44, 0.56, 0.12, 0.025],
		["props", "bench", 0.32, 0.46, 0.36, 0.03, 8, 1],
		["props", "car", 0.0536, 0.1, 0.04, 0.16, 8, 2],
		# Cierre arbolado del borde S (sin vecino) y del borde E (sin vecino).
		["trees", 0.0536, 0.64, 0.9, 0.26, 24, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.56, 12, 4],
	],
	# 26 · Bosque de la UN — celda (2,4). Zona muy arbolada con senderos serpenteantes de tierra.
	# abre: N,S,E,W
	"bosque": [
		["ground", "lawn"],
		["path", "dirt", 130, [0.5, 0.0938, 0.5, 0.4, 0.42, 0.5, 0.58, 0.6, 0.5, 0.9062]],
		["path", "dirt", 130, [0.0536, 0.5, 0.35, 0.44, 0.65, 0.56, 0.9464, 0.5]],
		["trees", 0.06, 0.1, 0.34, 0.26, 44, 1],
		["trees", 0.6, 0.1, 0.34, 0.26, 44, 2],
		["trees", 0.06, 0.64, 0.34, 0.26, 44, 3],
		["trees", 0.6, 0.64, 0.34, 0.26, 44, 4],
		["trees", 0.36, 0.36, 0.1, 0.28, 10, 5],
		["pond", 0.6, 0.4, 0.14, 0.16],
		["props", "bench", 0.42, 0.42, 0.14, 0.02, 4, 6],
		["label", 0.5, 0.52, "BOSQUE DE LA UN", 85, 0.18],
		["trees", 0, 0, 1, 0.0938, 70, 7],
		["trees", 0, 0.9062, 1, 0.0938, 70, 8],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 9],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 10],
	],
	# 27 · Coliseo y Polideportivo — celda (3,0), norte. Cubierta METÁLICA abovedada con rejilla de
	# lucernarios blancos, canchas de baloncesto, concha acústica de madera. abre: S,E,W
	"coliseo": [
		["ground", "lawn"],
		["fill", "concrete", 0.5, 0.3, 0.42, 0.36],
		["fill", "court", 0.52, 0.34, 0.18, 0.14],
		["fill", "court", 0.72, 0.34, 0.18, 0.14],
		# Borde norte del campus: N cerrado; el brazo vertical solo baja al sur (auditorio).
		["path", "stone", 140, [0.5, 0.5, 0.5, 0.9062]],
		["path", "stone", 140, [0.0536, 0.5, 0.9464, 0.5]],
		# Coliseo: cubierta metálica con rejilla de tragaluces (noroeste).
		["metalroof", 0.06, 0.1, 0.34, 0.2, 5, 3, true],
		["label", 0.2232, 0.06, "COLISEO CUBIERTO", 44, 0.9],
		# Concha acústica de madera.
		["poly", "#a8512f", "#5d2a17", [500, 980, 2300, 980, 2300, 1180, 500, 1180], false, true],
		["label", 0.26, 0.4, "CONCHA ACÚSTICA", 44, 0.2],
		# Polideportivo (borde noreste).
		["building2", 0.6, 0.1, 0.3, 0.14, "#d8d4cb", 2, 5, "flat", "POLIDEPORTIVO", false],
		["props", "bench", 0.5, 0.6, 0.42, 0.04, 12, 2],
		["trees", 0.0536, 0.62, 0.42, 0.28, 18, 3],
		# Cierre arbolado del borde N (sin vecino) entre los dos volúmenes.
		["trees", 0.42, 0, 0.16, 0.0938, 10, 4],
	],
	# 28 · Espejo de Agua — celda (4,4). Gran espejo de agua CIRCULAR en ladrillo con anillo
	# elevado (estilo Salmona). abre: N,S,E,W
	"espejo": [
		["ground", "stone"],
		["fill", "brick", 0.14, 0.14, 0.72, 0.72],
		["path", "stone", 160, [0.5, 0.0938, 0.5, 0.9062]],
		["path", "stone", 160, [0.0536, 0.5, 0.9464, 0.5]],
		["ell", "#8a4a3a", "#5e3026", 2800, 1600, 1150, 1000, false, true],
		["ell", "#a05a44", "#5e3026", 2800, 1600, 1020, 880, false, false],
		["ell", "#2f6f9a", "#6f9fc4", 2800, 1600, 880, 760, false, false],
		["ell", "#3f7faa", "#8fbfe0", 2800, 1600, 700, 600, false, false],
		["fountain", 0.5, 0.5, 110],
		["planter", 0.16, 0.16, 0.1, 0.1],
		["planter", 0.74, 0.16, 0.1, 0.1],
		["planter", 0.16, 0.74, 0.1, 0.1],
		["planter", 0.74, 0.74, 0.1, 0.1],
		["label", 0.5, 0.2, "ESPEJO DE AGUA", 85, 0.3],
		["props", "bench", 0.1, 0.2, 0.8, 0.6, 12, 1],
		["props", "lamp", 0.12, 0.16, 0.76, 0.68, 20, 2],
		["trees", 0, 0.0938, 0.0536, 0.8125, 16, 3],
		["trees", 0.9464, 0.0938, 0.0536, 0.8125, 16, 4],
	],
	# 29 · Capilla Cristo Maestro y Jardines — celda (5,4). Nave con gran mural figurativo en el
	# frontis (gable) y campanario de ladrillo perforado, jardín con sendero recto. abre: N,W
	"capilla": [
		["ground", "lawn"],
		# Abre N (derecho) y W (espejo); S (Calle 26) y E cerrados.
		["path", "stone", 130, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 110, [0.0536, 0.5, 0.5, 0.5]],
		["fill", "garden", 0.46, 0.22, 0.03, 0.56],
		["fill", "garden", 0.51, 0.22, 0.03, 0.56],
		# Nave de la capilla con frontis a dos aguas + mural figurativo.
		# Retranqueada hacia el W para dejar libre el hueco de la puerta N central.
		["building2", 0.22, 0.08, 0.19, 0.16, "#7a2f3a", 2, 4, "gable", "CAPILLA CRISTO MAESTRO", true],
		["mural", 0.24, 0.1, 0.15, 0.12],
		# Campanario de ladrillo perforado.
		["building2", 0.58, 0.06, 0.06, 0.26, "#a8443c", 5, 1, "flat", "CAMPANARIO", false],
		["label", 0.6, 0.02, "CAMPANARIO", 36, 0.9],
		["fill", "asphalt", 0.0, 0.825, 1.0, 0.0813],
		["street", 0.0, 0.825, 1.0, 0.0813, "h", "CALLE 26"],
		["trees", 0.0536, 0.0938, 0.18, 0.62, 30, 1],
		["trees", 0.68, 0.26, 0.26, 0.5, 34, 2],
		["props", "flowers", 0.46, 0.22, 0.08, 0.56, 50, 3],
		["props", "bench", 0.34, 0.42, 0.12, 0.03, 6, 4],
		["label", 0.5, 0.7, "CAPILLA Y JARDINES", 85, 0.22],
	],
	# 30 · Portería Carrera 45 — celda (2,5). Acceso occidental sobre la Carrera 45. abre: N,E
	"porteria_cra45": [
		["ground", "stone"],
		# Esquina SW: abre N (bosque) y E (porteria_26); W (Carrera 45) y S cerrados.
		["path", "stone", 195, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 195, [0.5, 0.5, 0.9464, 0.5]],
		["fill", "asphalt", 0, 0, 0.0536, 1],
		["street", 0, 0, 0.0536, 1, "v", "CARRERA 45"],
		["fill", "concrete", 0.06, 0.4, 0.12, 0.2],
		["fence", 0.0536, 0.0938, 0.0536, 0.4],
		["fence", 0.0536, 0.6, 0.0536, 0.9062],
		["poly", "#f4f4f2", "#dedede", [550, 1320, 1000, 1320, 1000, 1880, 550, 1880], false, true],
		# Edificios al norte dejando libre la puerta N central (acceso a bosque).
		["building2", 0.64, 0.06, 0.26, 0.16, "#eef0f2", 2, 5, "flat", "EDIFICIO DE SEGURIDAD", true],
		["building2", 0.12, 0.06, 0.22, 0.16, "#eef0f2", 2, 4, "flat", "OFICINAS", true],
		# Borde S: dos barras bajas que dejan libre el hueco de la puerta S central.
		["building2", 0.12, 0.74, 0.29, 0.14, "#b9825f", 2, 4, "clay", "ADMISIÓN", true],
		["building2", 0.59, 0.74, 0.29, 0.14, "#b9825f", 2, 4, "clay", "", true],
		["props", "car", 0.07, 0.1, 0.03, 0.8, 10, 1],
		["label", 0.5, 0.56, "PORTERÍA CARRERA 45", 70, 0.22],
		["trees", 0.34, 0.6, 0.3, 0.1, 12, 3],
	],
	# 31 · Jardines de la Calle 26 — celda (4,5). Jardines y andenes junto a la Av. El Dorado.
	# abre: N,W
	"jardines26": [
		["ground", "lawn"],
		# Esquina SE: abre N (espejo) y W (porteria_26); S (Calle 26) y E cerrados.
		["path", "stone", 156, [0.5, 0.0938, 0.5, 0.5]],
		["path", "stone", 156, [0.0536, 0.5, 0.5, 0.5]],
		["fill", "garden", 0.1, 0.12, 0.3, 0.16],
		["fill", "garden", 0.6, 0.12, 0.3, 0.16],
		["props", "flowers", 0.1, 0.12, 0.8, 0.16, 90, 1],
		["fill", "asphalt", 0, 0.9062, 1, 0.0938],
		["street", 0, 0.9062, 1, 0.0938, "h", "AV. EL DORADO (CALLE 26)"],
		["fence", 0.0, 0.8962, 1, 0.8962],
		["building2", 0.08, 0.72, 0.2, 0.15, "#cfe0cf", 2, 3, "green", "INVERNADERO", false],
		["building2", 0.7, 0.72, 0.2, 0.15, "#eef0f2", 2, 4, "flat", "EDIFICIO ADMINISTRATIVO", false],
		["fountain", 0.5, 0.5, 100],
		["planter", 0.3, 0.6, 0.12, 0.08],
		["planter", 0.58, 0.6, 0.12, 0.08],
		["fill", "garden", 0.4, 0.6, 0.2, 0.1],
		["props", "flowers", 0.4, 0.6, 0.2, 0.1, 30, 2],
		["trees", 0.0536, 0.42, 0.12, 0.3, 10, 3],
		# Cierre arbolado del borde E (sin vecino).
		["trees", 0.9464, 0.0938, 0.0536, 0.72, 14, 4],
		["props", "bench", 0.34, 0.42, 0.32, 0.03, 8, 5],
		["label", 0.5, 0.62, "JARDINES DE LA CALLE 26", 60, 0.2],
	],
}


static func get_layout(key: String) -> Array:
	if LAYOUTS.has(key):
		return LAYOUTS[key]
	return []
