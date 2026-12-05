# Campus nodos: los 32 nodos del campus (CampusData.gd)

Fuente de verdad: `scripts/world/CampusData.gd`, constante `ROOMS`. El **indice en la
lista es el id del nodo**. Cada nodo tiene `key` (clave de layout en `CampusLayouts.gd`),
`nombre` real UNAL, `zona` y `cell` (`Vector2i` en la cuadricula esquematica).

> **Fuente de la disposicion:** el **mapa oficial del campus de la UNAL Bogota
> (Ciudad Universitaria)** que envio el usuario. Las celdas de cada nodo se
> corrigieron para que "que queda al lado de que" coincida con ese mapa. Esta
> tabla se deriva directamente del volcado de adyacencias del validador
> (`.agents/tasks/task-campus-adjacency/validate_layouts.py`), que lee las celdas
> reales de `CampusData.ROOMS`.

## Geografia de la cuadricula

- **x crece de OESTE a ESTE**: Carrera 45 (occidente) -> Carrera 30 / Av. NQS (oriente).
- **y crece de NORTE a SUR**: Calle 45 / 53 (norte) -> Calle 26 / Av. El Dorado (sur).
- Dos salas con celdas ortogonalmente vecinas (`|dx|+|dy| == 1`, un paso en x o en y)
  pueden tener puerta entre si. Las puertas no se escriben a mano: las deriva
  `CampusMapGenerator` de estas celdas.
- **id 0 `plaza_che` = inicio** (START_ID). **id 1 `porteria_26` = puerta del jefe** (BOSS_ID).

> Nota de orientacion: un texto viejo del repo (`LEEME_ENTREGA3.md`) decia
> "oeste = Cra. 30, este = Cra. 45", que esta AL REVES. La convencion correcta y
> en uso (RoomData.grid_pos, RoomMap y esta cuadricula) es
> **occidente = Carrera 45, oriente = Carrera 30**.

## Mapa ASCII de las celdas (corregido)

Cuadricula de 7 columnas (x = 0 occidente -> 6 oriente) por 6 filas
(y = 0 norte -> 5 sur). No todas las celdas de la reticula estan ocupadas.

```
       x0          x1          x2          x3          x4          x5          x6
  y0   .           estadio     zona_dep    coliseo     cyt         .           .
  y1   .           icn         ciencias    auditorio   ingenieria  labs_ing    museo_arq
  y2   agrarias    medicina    enfermeria  PLAZA*      uriel       economicas  porteria_45
  y3   hemeroteca  veterinaria ancizar     biblioteca  humanas     derecho     artes
  y4   .           bienestar   bosque      observator  espejo      capilla     .
  y5   .           .           port_cra45  PORT_26#    jardines26  .           .
```

`* = inicio Plaza Che`; `# = jefe Porteria de la Calle 26`.

## Tabla de nodos

Columnas: id | key | nombre oficial corregido | zona | cell | vecinos resultantes
(derivados de las celdas: vecinos ortogonales a un paso) | **abre (lados)** | hitos.

La columna **abre (lados)** indica por que bordes N/S/E/O "abre" cada sala tras la
realineacion del arte interior (`CampusLayouts.gd`): cada lado abierto llega a un borde
con vecino real y los lados que NO aparecen quedan cerrados (edificios/muros/arbolado).
Es exactamente el conjunto de vecinos de la columna anterior, expresado como lados
(N = hacia y-1/arriba, S = hacia y+1/abajo, E = hacia x+1/derecha, O = hacia x-1/izquierda),
y coincide con el volcado por sala del validador.

| id | key | nombre oficial corregido | zona | cell | vecinos resultantes (id key) | abre (lados) | hitos |
|----|-----|--------------------------|------|------|------------------------------|--------------|-------|
| 0 | plaza_che | Plaza Central (Plaza Che) | Nucleo central | (3,2) | 10 auditorio, 16 enfermeria, 17 uriel, 22 biblioteca | N,S,E,O | plaza empedrada con fuente y estatua; alrededor Auditorio (N), Enfermeria (O), Uriel (E), Biblioteca (S) |
| 1 | porteria_26 | Porteria de la Calle 26 | Porterias | (3,5) | 5 observatorio, 30 porteria_cra45, 31 jardines26 | N,E,O | acceso sur sobre Av. El Dorado; portico del CUB; es la puerta del jefe (tanqueta) |
| 2 | estadio | Estadio Alfonso Lopez | Deportes y bienestar | (1,0) | 3 zona_deportiva, 6 icn | S,E | ovalo con pista de atletismo y cancha de pasto, graderias |
| 3 | zona_deportiva | Zona Deportiva y Concha Acustica | Deportes y bienestar | (2,0) | 2 estadio, 9 ciencias, 27 coliseo | S,E,O | canchas de futbol, antiguo diamante de beisbol, Concha Acustica |
| 4 | cyt | Edificio de Ciencia y Tecnologia (CyT) | Ciencias e ingenieria | (4,0) | 11 ingenieria, 27 coliseo | S,O | bloques modernos de laboratorios con cubiertas verdes circulares, parqueo |
| 5 | observatorio | Observatorio Astronomico Nacional | Nucleo central | (3,4) | 1 porteria_26, 22 biblioteca, 26 bosque, 28 espejo | N,S,E,O | pequeno edificio historico con cupula, junto al eje central al sur/SE de la plaza, entre jardines |
| 6 | icn | Instituto de Ciencias Naturales (Biologia) | Ciencias e ingenieria | (1,1) | 2 estadio, 9 ciencias, 15 medicina | N,S,E | bloques bajos de biologia y colecciones entre arbolado denso; lado O (occidente) cerrado con arbolado |
| 7 | agrarias | Facultad de Ciencias Agrarias | Salud y agrarias | (0,2) | 14 hemeroteca, 15 medicina | S,E | parcelas, invernaderos y potreros al occidente |
| 8 | veterinaria | Facultad de Medicina Veterinaria y Zootecnia | Salud y agrarias | (1,3) | 14 hemeroteca, 15 medicina, 20 bienestar, 21 ancizar | N,S,E,O | clinicas veterinarias y corrales; techos rojos en U |
| 9 | ciencias | Facultad de Ciencias | Ciencias e ingenieria | (2,1) | 3 zona_deportiva, 6 icn, 10 auditorio, 16 enfermeria | N,S,E,O | quimica, fisica y matematicas entre el nucleo y la franja norte |
| 10 | auditorio | Auditorio Leon de Greiff | Nucleo central | (3,1) | 0 plaza_che, 9 ciencias, 11 ingenieria, 27 coliseo | N,S,E,O | gran muro de murales sobre la plaza (Monumento Nacional), al norte de la plaza |
| 11 | ingenieria | Facultad de Ingenieria (Edificio 401) | Ciencias e ingenieria | (4,1) | 4 cyt, 10 auditorio, 12 labs_ing, 17 uriel | N,S,E,O | Edificio 401 Julio Garavito, bloque largo con celosias, cubierta en serrucho, plaza en ladrillo |
| 12 | labs_ing | Laboratorios y patios tecnicos de Ingenieria | Ciencias e ingenieria | (5,1) | 11 ingenieria, 13 museo_arq, 18 economicas | S,E,O | talleres, patios y laboratorios pesados |
| 13 | museo_arq | Museo de Arquitectura Leopoldo Rother | Humanidades y artes | (6,1) | 12 labs_ing, 19 porteria_45 | S,O | volumen modernista en ladrillo/concreto junto a la Carrera 30 |
| 14 | hemeroteca | Hemeroteca Nacional | Salud y agrarias | (0,3) | 7 agrarias, 8 veterinaria | N,E | archivo de prensa al occidente, rodeado de potreros |
| 15 | medicina | Facultad de Medicina | Salud y agrarias | (1,2) | 6 icn, 7 agrarias, 8 veterinaria, 16 enfermeria | N,S,E,O | bloque largo de aulas/laboratorios de salud con parqueadero |
| 16 | enfermeria | Torre de Enfermeria | Salud y agrarias | (2,2) | 0 plaza_che, 9 ciencias, 15 medicina, 21 ancizar | N,S,E,O | torre blanca que delimita el costado occidental de la plaza |
| 17 | uriel | Edificio Uriel Gutierrez | Nucleo central | (4,2) | 0 plaza_che, 11 ingenieria, 18 economicas, 23 humanas | N,S,E,O | edificio administrativo al oriente de la plaza; su patio es "La Perola" |
| 18 | economicas | Facultad de Ciencias Economicas | Humanidades y artes | (5,2) | 12 labs_ing, 17 uriel, 19 porteria_45, 24 derecho | N,S,E,O | patios en ladrillo con arcadas de arco redondo, escalera monumental y busto |
| 19 | porteria_45 | Porteria Carrera 30 / Calle 45 | Porterias | (6,2) | 13 museo_arq, 18 economicas, 25 artes | N,S,O | acceso oriental sobre la Carrera 30 |
| 20 | bienestar | Bienestar Universitario y Comedor Central | Deportes y bienestar | (1,4) | 8 veterinaria, 26 bosque | N,E | Comedor Central, techo verde musgo a dos aguas, columnata y graderias de ladrillo |
| 21 | ancizar | Edificio Manuel Ancizar | Nucleo central | (2,3) | 8 veterinaria, 16 enfermeria, 22 biblioteca, 26 bosque | N,S,E,O | gran volumen blanco emblematico con fuente central |
| 22 | biblioteca | Biblioteca Central Gabriel Garcia Marquez | Nucleo central | (3,3) | 0 plaza_che, 5 observatorio, 21 ancizar, 23 humanas | N,S,E,O | Edificio 102 con cubierta de vidrio sobre el vestibulo, al sur de la plaza |
| 23 | humanas | Facultad de Ciencias Humanas (Orlando Fals Borda) | Humanidades y artes | (4,3) | 17 uriel, 22 biblioteca, 24 derecho, 28 espejo | N,S,E,O | bloques de ladrillo y pozo de agua estilo Salmona al SE de la plaza |
| 24 | derecho | Facultad de Derecho, Ciencias Politicas y Sociales | Humanidades y artes | (5,3) | 18 economicas, 23 humanas, 25 artes, 29 capilla | N,S,E,O | fachada blanca art-deco con murales rojo/negro, techo rojo en U |
| 25 | artes | Facultad de Artes y Conservatorio de Musica | Humanidades y artes | (6,3) | 19 porteria_45, 24 derecho | N,O | bloques de concreto gris con vidrio negro, patio de cesped rayado |
| 26 | bosque | Bosque de la UN | Zonas verdes | (2,4) | 5 observatorio, 20 bienestar, 21 ancizar, 30 porteria_cra45 | N,S,E,O | zona arbolada con senderos |
| 27 | coliseo | Coliseo y Polideportivo | Deportes y bienestar | (3,0) | 3 zona_deportiva, 4 cyt, 10 auditorio | S,E,O | cubierta abovedada con cerchas y lucernarios, canchas, concha acustica de madera |
| 28 | espejo | Espejo de Agua | Zonas verdes | (4,4) | 5 observatorio, 23 humanas, 29 capilla, 31 jardines26 | N,S,E,O | gran espejo de agua circular en ladrillo con anillo elevado (estilo Salmona) |
| 29 | capilla | Capilla Cristo Maestro y Jardines | Nucleo central | (5,4) | 24 derecho, 28 espejo | N,O | capilla con mural figurativo en el frontis, campanario de ladrillo perforado, jardin |
| 30 | porteria_cra45 | Porteria Carrera 45 | Porterias | (2,5) | 1 porteria_26, 26 bosque | N,E | acceso suroccidental sobre la Carrera 45 |
| 31 | jardines26 | Jardines de la Calle 26 | Zonas verdes | (4,5) | 1 porteria_26, 28 espejo | N,O | jardines y andenes junto a la Avenida El Dorado |

## Hitos arquitectonicos a representar por nodo

Resumen de lo que cada sala debe mostrar en el dibujo cenital. El detalle con referencias
fotograficas vive en `campus-referencias.md`.

- **0 plaza_che**: plaza empedrada central con fuente y estatua; la rodean Auditorio Leon de
  Greiff (N), Torre de Enfermeria (O), Edificio Uriel Gutierrez (E) y Biblioteca Central (S).
- **1 porteria_26**: acceso sur sobre Av. El Dorado; portico del CUB, Filosofia y Lenguas
  Extranjeras; es la puerta del jefe (tanqueta).
- **2 estadio**: ovalo con pista de atletismo y cancha de futbol (pitch), graderias.
- **3 zona_deportiva**: canchas de futbol, antiguo diamante de beisbol y Concha Acustica, en la franja norte.
- **4 cyt**: bloques modernos de laboratorios (concreto) con cubiertas verdes circulares, parqueadero.
- **5 observatorio**: pequeno edificio historico con cupula, junto al eje central al sur/SE de la
  plaza, entre jardines (NO esta en el extremo norte).
- **6 icn**: bloques bajos de biologia y colecciones entre arbolado denso.
- **7 agrarias**: parcelas, invernaderos y potreros al occidente.
- **8 veterinaria**: clinicas veterinarias y corrales; techos rojos en U.
- **9 ciencias**: quimica, fisica y matematicas entre el nucleo y la franja norte.
- **10 auditorio**: Auditorio Leon de Greiff con su gran muro de murales sobre la plaza.
- **11 ingenieria**: Edificio 401 Julio Garavito, bloque largo con celosias y plaza en ladrillo.
- **12 labs_ing**: talleres, patios y laboratorios pesados.
- **13 museo_arq**: Museo de Arquitectura Leopoldo Rother junto a la Carrera 30.
- **14 hemeroteca**: archivo de prensa al occidente, rodeado de potreros.
- **15 medicina**: bloque largo de aulas/laboratorios de salud con parqueadero.
- **16 enfermeria**: torre blanca que delimita el occidente de la plaza.
- **17 uriel**: edificio administrativo al oriente de la plaza; su patio es "La Perola".
- **18 economicas**: patios en ladrillo con arcos redondos, escaleras monumentales y busto.
- **19 porteria_45**: acceso oriental sobre la Carrera 30.
- **20 bienestar**: Comedor Central, techo verde musgo a dos aguas, columnata y graderias de ladrillo.
- **21 ancizar**: edificio emblematico de volumen blanco con fuente central.
- **22 biblioteca**: Edificio 102, cubierta de vidrio sobre el vestibulo, frente a la plaza.
- **23 humanas**: edificios de humanidades al suroriente de la plaza; pozo de agua estilo Salmona.
- **24 derecho**: fachada blanca art-deco con murales rojo/negro y techo rojo en U.
- **25 artes**: musica y artes plasticas; bloques de concreto gris, vidrio negro, patio de cesped rayado.
- **26 bosque**: zona arbolada con senderos.
- **27 coliseo**: cubierta abovedada con cerchas y lucernarios, canchas, concha acustica de madera.
- **28 espejo**: gran espejo de agua circular en ladrillo con anillo elevado (estilo Salmona).
- **29 capilla**: Capilla Cristo Maestro, mural figurativo en el frontis, campanario de ladrillo perforado, jardin.
- **30 porteria_cra45**: acceso occidental sobre la Carrera 45.
- **31 jardines26**: jardines y andenes junto a la Avenida El Dorado.
