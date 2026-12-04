# Campus nodos: los 32 nodos del campus (CampusData.gd)

Fuente de verdad: `scripts/world/CampusData.gd`, constante `ROOMS`. El **indice en la
lista es el id del nodo**. Cada nodo tiene `key` (clave de layout en `CampusLayouts.gd`),
`nombre` real UNAL, `zona` y `cell` (`Vector2i` en la cuadricula esquematica).

## Geografia de la cuadricula

- **x crece de OESTE a ESTE**: Carrera 45 (occidente) -> Carrera 30 / Av. NQS (oriente).
- **y crece de NORTE a SUR**: Calle 45 / 53 (norte) -> Calle 26 / Av. El Dorado (sur).
- Dos salas con celdas vecinas (a un paso en x o en y) pueden tener puerta entre si.
- **id 0 `plaza_che` = inicio** (START_ID). **id 1 `porteria_26` = puerta del jefe** (BOSS_ID).

Los **vecinos** listados son las celdas que difieren en exactamente un paso en x o en y
entre los 32 nodos (no todas las celdas de la reticula estan ocupadas).

## Tabla de nodos

| id | key | nombre real | zona | cell | vecinos (id key) |
|----|-----|-------------|------|------|------------------|
| 0 | plaza_che | Plaza Central (Plaza Che) | Nucleo central | (3,2) | 16 enfermeria, 17 uriel, 10 auditorio, 22 biblioteca |
| 1 | porteria_26 | Porteria de la Calle 26 | Porterias | (3,5) | 30 porteria_cra45, 31 jardines26, 28 espejo |
| 2 | estadio | Estadio Alfonso Lopez | Deportes y bienestar | (1,0) | 3 zona_deportiva, 8 veterinaria |
| 3 | zona_deportiva | Zona Deportiva y Diamante de Beisbol | Deportes y bienestar | (2,0) | 2 estadio, 4 cyt, 9 ciencias |
| 4 | cyt | Edificio de Ciencia y Tecnologia (CyT) | Ciencias e ingenieria | (3,0) | 3 zona_deportiva, 5 observatorio, 10 auditorio |
| 5 | observatorio | Observatorio Astronomico Nacional | Ciencias e ingenieria | (4,0) | 4 cyt, 6 icn, 11 ingenieria |
| 6 | icn | Instituto de Ciencias Naturales (Biologia) | Ciencias e ingenieria | (5,0) | 5 observatorio, 12 labs_ing |
| 7 | agrarias | Facultad de Ciencias Agrarias | Salud y agrarias | (0,1) | 8 veterinaria, 14 hemeroteca |
| 8 | veterinaria | Facultad de Medicina Veterinaria y Zootecnia | Salud y agrarias | (1,1) | 7 agrarias, 9 ciencias, 2 estadio, 15 medicina |
| 9 | ciencias | Facultad de Ciencias | Ciencias e ingenieria | (2,1) | 8 veterinaria, 10 auditorio, 3 zona_deportiva, 16 enfermeria |
| 10 | auditorio | Auditorio Leon de Greiff | Nucleo central | (3,1) | 9 ciencias, 11 ingenieria, 4 cyt, 0 plaza_che |
| 11 | ingenieria | Facultad de Ingenieria (Edificio 401) | Ciencias e ingenieria | (4,1) | 10 auditorio, 12 labs_ing, 5 observatorio, 17 uriel |
| 12 | labs_ing | Laboratorios y patios tecnicos de Ingenieria | Ciencias e ingenieria | (5,1) | 11 ingenieria, 13 museo_arq, 6 icn, 18 economicas |
| 13 | museo_arq | Museo de Arquitectura Leopoldo Rother | Humanidades y artes | (6,1) | 12 labs_ing, 19 porteria_45 |
| 14 | hemeroteca | Hemeroteca Nacional | Nucleo central | (0,2) | 15 medicina, 7 agrarias |
| 15 | medicina | Facultad de Medicina | Salud y agrarias | (1,2) | 14 hemeroteca, 16 enfermeria, 8 veterinaria, 20 bienestar |
| 16 | enfermeria | Torre de Enfermeria | Salud y agrarias | (2,2) | 15 medicina, 0 plaza_che, 9 ciencias, 21 ancizar |
| 17 | uriel | Edificio Uriel Gutierrez | Nucleo central | (4,2) | 0 plaza_che, 18 economicas, 11 ingenieria, 23 humanas |
| 18 | economicas | Facultad de Ciencias Economicas | Humanidades y artes | (5,2) | 17 uriel, 19 porteria_45, 12 labs_ing, 24 derecho |
| 19 | porteria_45 | Porteria Carrera 30 / Calle 45 | Porterias | (6,2) | 18 economicas, 13 museo_arq, 25 artes |
| 20 | bienestar | Bienestar Universitario y Cafeteria Central | Deportes y bienestar | (1,3) | 21 ancizar, 15 medicina, 26 bosque |
| 21 | ancizar | Edificio Manuel Ancizar | Nucleo central | (2,3) | 20 bienestar, 22 biblioteca, 16 enfermeria, 27 coliseo |
| 22 | biblioteca | Biblioteca Central Gabriel Garcia Marquez | Nucleo central | (3,3) | 21 ancizar, 23 humanas, 0 plaza_che, 28 espejo |
| 23 | humanas | Facultad de Ciencias Humanas (Orlando Fals Borda) | Humanidades y artes | (4,3) | 22 biblioteca, 24 derecho, 17 uriel, 29 capilla |
| 24 | derecho | Facultad de Derecho, Ciencias Politicas y Sociales | Humanidades y artes | (5,3) | 23 humanas, 25 artes, 18 economicas |
| 25 | artes | Facultad de Artes y Conservatorio de Musica | Humanidades y artes | (6,3) | 24 derecho, 19 porteria_45 |
| 26 | bosque | Bosque de la UN | Zonas verdes | (1,4) | 27 coliseo, 20 bienestar |
| 27 | coliseo | Coliseo y Polideportivo | Deportes y bienestar | (2,4) | 26 bosque, 28 espejo, 21 ancizar, 30 porteria_cra45 |
| 28 | espejo | Espejo de Agua | Zonas verdes | (3,4) | 27 coliseo, 29 capilla, 22 biblioteca, 1 porteria_26 |
| 29 | capilla | Capilla y Jardines | Nucleo central | (4,4) | 28 espejo, 23 humanas, 31 jardines26 |
| 30 | porteria_cra45 | Porteria Carrera 45 | Porterias | (2,5) | 1 porteria_26, 27 coliseo |
| 31 | jardines26 | Jardines de la Calle 26 | Zonas verdes | (4,5) | 1 porteria_26, 29 capilla |

## Hitos arquitectonicos a representar por nodo

Resumen de lo que cada sala debe mostrar en el dibujo cenital. El detalle con referencias
fotograficas vive en `campus-referencias.md`.

- **0 plaza_che**: plaza empedrada central con fuente y estatua; la rodean torre central,
  Registro y Matricula, Biblioteca Camilo Torres, bloque Plaza Che, Biblioteca Central y aulas.
- **1 porteria_26**: acceso sur sobre Av. El Dorado; porteria baja, Filosofia, Lenguas
  Extranjeras; es la puerta del jefe (tanqueta).
- **2 estadio**: ovalo con pista de atletismo y cancha de futbol (pitch), graderias.
- **3 zona_deportiva**: canchas de futbol, antiguo diamante de beisbol, potreros del norte.
- **4 cyt**: edificio moderno de laboratorios (bloques de concreto), parqueadero.
- **5 observatorio**: edificio historico con cupula, entre jardines.
- **6 icn**: bloques bajos de biologia y colecciones entre arbolado denso.
- **7 agrarias**: parcelas, invernaderos y potreros al occidente.
- **8 veterinaria**: clinicas veterinarias y corrales; techos rojos en U.
- **9 ciencias**: quimica, fisica y matematicas al norte de la plaza.
- **10 auditorio**: Auditorio Leon de Greiff con su gran muro de murales sobre la plaza.
- **11 ingenieria**: Edificio 401 Julio Garavito, bloque largo con celosias y plaza en ladrillo.
- **12 labs_ing**: talleres, patios y laboratorios pesados.
- **13 museo_arq**: Museo de Arquitectura Leopoldo Rother junto a la Carrera 30.
- **14 hemeroteca**: archivo de prensa al occidente, rodeado de potreros.
- **15 medicina**: bloque largo de aulas/laboratorios de salud con parqueadero.
- **16 enfermeria**: torre blanca que delimita el occidente de la plaza.
- **17 uriel**: edificio administrativo al oriente de la plaza.
- **18 economicas**: patios en ladrillo con arcos redondos, escaleras monumentales y busto.
- **19 porteria_45**: acceso oriental sobre la Carrera 30.
- **20 bienestar**: Comedor Central, techo verde musgo a dos aguas, columnata y graderias de ladrillo.
- **21 ancizar**: edificio emblematico de volumen blanco.
- **22 biblioteca**: Edificio 102, cubierta de vidrio sobre el vestibulo, frente a la plaza.
- **23 humanas**: edificios de humanidades al sur de la plaza.
- **24 derecho**: fachada blanca art-deco con murales rojo/negro y techo rojo en U.
- **25 artes**: musica y artes plasticas; bloques de concreto gris, vidrio negro, patio de cesped rayado.
- **26 bosque**: zona arbolada con senderos.
- **27 coliseo**: cubierta abovedada con cerchas y lucernarios, canchas, concha acustica de madera.
- **28 espejo**: gran espejo de agua circular en ladrillo con anillo elevado (estilo Salmona).
- **29 capilla**: Capilla Cristo Maestro, mural figurativo en el frontis, campanario de ladrillo perforado, jardin.
- **30 porteria_cra45**: acceso occidental sobre la Carrera 45.
- **31 jardines26**: jardines y andenes junto a la Avenida El Dorado.
