# Campus spec: lienzo, paleta y gramatica del DSL de mapas

Fuente de verdad: `scripts/world/RoomMap.gd` (docstring superior, el `match` de `_draw`
y `_build_collisions`). Este documento describe como se dibuja cada sala del campus y
no cambia ningun comportamiento del juego; es solo referencia persistente para seguir
mejorando los mapas en `scripts/world/CampusLayouts.gd`.

Vista: **cenital (top-down)**, sin imagenes. Cada sala es una lista (`Array`) de
elementos; cada elemento es a su vez un `Array` que empieza por un string de tipo.
RoomMap los ordena por la capa de `LAYERS` y los dibuja en `_draw`.

> **Nota de esta iteracion:** no se agrego ningun tipo nuevo de elemento al DSL, asi
> que la gramatica de abajo queda igual. Lo que cambio fue el **arte interior** de las
> 32 salas en `CampusLayouts.gd`, que ahora es *neighbor-aware*: cada sala "abre" (sus
> brazos de `path` llegan al borde) solo por los lados N/S/E/O que tienen un vecino real
> segun la cuadricula de `CampusData.gd`, y los lados muertos quedan cerrados con solidos
> en el perimetro (`building2`/`roof`/`poly`) o con arbolado (`trees`). El corredor
> central de combate sigue libre de solidos (ver "Regla de oro" mas abajo). Los lados
> abiertos por nodo estan tabulados en `campus-nodos.md` (columna "abre (lados)").
>
> **Correccion (Tarea B):** como el mapa es procedural y puede conectar por cualquier
> lado, el **hueco de puerta** (centro de cada pared) debe quedar libre de solidos en los
> **4 lados de TODAS las salas**, aunque ese lado sea hoy un "lado muerto". Los cierres de
> borde se hacen ahora **dejando paso central** (edificios partidos en dos alas o
> retranqueados). Ver "Regla del HUECO DE PUERTA" mas abajo.

## Lienzo y medidas (constantes de RoomMap.gd)

- `FULL_SIZE = Vector2(5600, 3200)` : tamano total del dibujo de una sala, en pixeles.
- `BORDER = Vector2(300, 300)` : borde oscurecido en cada lado; queda "fuera" de la sala.
- `CENTER = Vector2(142, 308)` : centro global donde se posiciona el dibujo en la escena.

**Zona caminable** = el lienzo completo menos `BORDER` en cada lado. En pixeles locales
es `Rect2(300, 300, 5000, 2600)` (`FULL_SIZE - BORDER * 2`). El borde se usa para pintar
fachadas de edificios vecinos y se sombrea al final de `_draw`.

Helpers estaticos (globales, en coordenadas de mundo):

- `RoomMap.campus_rect()` = `Rect2(CENTER - FULL_SIZE * 0.5, FULL_SIZE)`.
- `RoomMap.campus_walk_rect()` = `Rect2(campus_rect().position + BORDER, FULL_SIZE - BORDER * 2.0)`.

Usalos para los limites de camara y para la zona de combate; nunca hardcodees un
rectangulo mas pequeno (fue justo ese el bug de disparo arreglado en Bullet.gd).

## Regla de coordenadas (MUY IMPORTANTE)

Hay dos sistemas segun el elemento:

- **Normalizadas 0..1** (se multiplican por `map_size` dentro de `_rect`/`_pt`/`_draw_path`):
  `fill`, `props`, `street`, `path` (incluido el array interno de coordenadas del `path`),
  `trees`, `pond`, `fountain`, `statue`, `diamond`, `mural`, `stairs`, `label`, `fence`,
  y todos los elementos NUEVOS: `building2`, `arcade`, `greenroof`, `sawtooth`,
  `metalroof`, `planter`, `bleachers`.
  Un `0.5` es la mitad del lienzo; `x,y` es la esquina superior izquierda y `w,h` el tamano.
- **Pixeles absolutos dentro de 5600x3200**: `poly`, `ell`, `roof`.
  Aqui los numeros son pixeles directos (p. ej. `x` de 0 a 5600, `y` de 0 a 3200).

Mantener las normalizadas dentro de `0..1` y las de pixeles dentro de `FULL_SIZE`.

## Gramatica del DSL (aridad exacta, copiada de RoomMap.gd)

```
["ground", kind]
["fill", kind, x, y, w, h]
["street", x, y, w, h, "h"|"v", nombre]
["path", style, ancho_px, [x0, y0, x1, y1, ...]]
["bldg", x, y, w, h, style, "rotulo", solid]
["poly", "#fill", "#edge", [px0, py0, px1, py1, ...], solid, shadow]
["ell", "#fill", "#edge", cx, cy, rx, ry, solid, shadow]
["roof", x_px, y_px, w_px, h_px, "#base", "#stripe", "h"|"v", solid, "rotulo"]
["mural", x, y, w, h]
["stairs", x, y, w, h]
["trees", x, y, w, h, count, seed]
["tree", x, y, radio_px]
["pond", x, y, w, h]
["fountain", x, y, radio_px]
["statue", x, y]
["diamond", x, y, radio_px]
["props", kind, x, y, w, h, count, seed]
["fence", x0, y0, x1, y1]
["label", x, y, "texto", size, alpha]
```

### Elementos nuevos (esta iteracion)

Todos usan coordenadas **normalizadas 0..1** (los campos `x, y, w, h` estan en los
indices 1..4). Aridad fija y tomada de `RoomMap.gd`:

```
["building2", x, y, w, h, "#cuerpo", pisos, ventanas_por_fila, techo, "rotulo", solid]  (11)
["arcade", x, y, w, h, n_arcos]                                                          (6)
["greenroof", x, y, w, h, variant, solid]                                               (7)
["sawtooth", x, y, w, h, n_dientes, solid]                                              (7)
["metalroof", x, y, w, h, cols, rows, solid]                                            (8)
["planter", x, y, w, h]                                                                  (5)
["bleachers", x, y, w, h, "h"|"v"]                                                       (6)
```

- **`building2`** (aridad 11, normalizado, puede ser solido en el indice 10): edificio
  parametrico con volumen cenital: sombra proyectada, cornisa/parapeto, filas regulares
  de ventanas iluminadas y juntas. `pisos` = numero de filas de ventanas,
  `ventanas_por_fila` = ventanas por fila, `techo` = `"flat"|"gable"|"clay"|"green"`.
  Ejemplo real (torre blanca de 10 pisos, solida) de `plaza_che`:

  ```gdscript
  ["building2", 0.3, 0.02, 0.12, 0.2, "#eef0f2", 10, 4, "flat", "TORRE DE ENFERMERÍA", true],
  ```

- **`arcade`** (aridad 6, normalizado, DECORATIVO / no solido): columnata de arcos
  blancos de medio punto sobre una fachada de ladrillo (Economicas). `n_arcos` = numero
  de arcos. Ejemplo real de `economicas`:

  ```gdscript
  ["arcade", 0.06, 0.2, 0.28, 0.06, 6],
  ```

- **`greenroof`** (aridad 7, normalizado, puede ser solido en el indice 6): cubierta
  verde plantada. `variant` = `"flat"|"gable"|"dome"` (plana, a dos aguas, cupula).
  Ejemplo real (cupula verde del CyT, decorativa) de `cyt`:

  ```gdscript
  ["greenroof", 0.1, 0.26, 0.1, 0.1, "dome", false],
  ```

- **`sawtooth`** (aridad 7, normalizado, puede ser solido en el indice 6): cubierta en
  serrucho con lucernarios acristalados inclinados (Ingenieria 401). `n_dientes` = numero
  de dientes. Ejemplo real (decorativo) de `ingenieria`:

  ```gdscript
  ["sawtooth", 0.16, 0.12, 0.68, 0.08, 9, false],
  ```

- **`metalroof`** (aridad 8, normalizado, puede ser solido en el indice 7): cubierta
  metalica con rejilla de tragaluces (coliseo / cubierta de vidrio de la biblioteca).
  `cols` x `rows` = rejilla de lucernarios. Ejemplo real (decorativo) de `porteria_26`:

  ```gdscript
  ["metalroof", 0.32, 0.26, 0.36, 0.08, 6, 1, false],
  ```

- **`planter`** (aridad 5, normalizado, DECORATIVO / no solido): jardinera con borde de
  ladrillo, tierra y arbustos. Ejemplo real de `plaza_che`:

  ```gdscript
  ["planter", 0.22, 0.6, 0.1, 0.08],
  ```

- **`bleachers`** (aridad 6, normalizado, DECORATIVO / no solido): gradería escalonada,
  horizontal (`"h"`) o vertical (`"v"`). Ejemplo real (vertical) de `estadio`:

  ```gdscript
  ["bleachers", 0.045, 0.4, 0.07, 0.2, "v"],
  ```

Notas de aridad:

- `path`: el 2.o campo es el ancho en pixeles; el 4.o es un array plano de pares x,y
  **normalizados 0..1** que forman la polilinea.
- `bldg`: `solid` (8.o campo, indice 7) true -> genera colisionador rectangular.
- `poly`: `solid` (indice 4) y `shadow` (indice 5); los puntos son pixeles absolutos.
- `ell`: `solid` (indice 7) y `shadow` (indice 8); `cx,cy,rx,ry` en pixeles.
- `roof`: `solid` (indice 8) -> colisionador; el `rotulo` (indice 9) es opcional, "" = sin texto.
- `tree`, `fountain`, `diamond`: el radio es en pixeles; `x,y` del `tree`/`fountain`/`diamond`
  (como `statue`) son normalizados.
- `trees`/`props`: `count` = cantidad y `seed` = semilla del `RandomNumberGenerator`.

## Valores validos

**fill kinds**: `lawn garden stone concrete brick asphalt gravel dirt sand water track pitch court`.

**bldg styles**: `tower brick glass heritage dome library gym chapel hospital pavilion
greenhouse stand`. Un string vacio `""` (o `"white"`) da el edificio blanco por defecto
(pañete blanco, volumen simple).

**props kinds**: `bench lamp stall bush flowers bike car`.

**building2 techo**: `flat gable clay green`.

**greenroof variant**: `flat gable dome`.

**bleachers dir**: `h v`.

## Orden de dibujo (constante LAYERS de RoomMap.gd)

Menor numero = se dibuja primero (abajo):

```
ground 0
fill 1
street 2
path 3, pond 3, diamond 3, label 3
fence 4
ell 5
bldg 6, building2 6, poly 6, roof 6, greenroof 6, sawtooth 6, metalroof 6, arcade 6
stairs 7, mural 7, bleachers 7
planter 8, props 8, statue 8, fountain 8
tree 9, trees 9
```

Dentro de la misma capa se respeta el orden de aparicion en la lista.

## Ejemplos reales (copiados de CampusLayouts.gd)

Techo con rotulo (pixeles absolutos), de `plaza_che`:

```gdscript
["roof", 4100, 760, 1200, 430, "#c9c6c0", "#a8443c", "v", true, "BIBLIOTECA CAMILO TORRES"],
```

Poligono solido con sombra (pixeles absolutos), el bloque hexagonal del auditorio en `plaza_che`:

```gdscript
["poly", "#8e3b34", "#e9e6df", [1595.0, 775.0, 1347.5, 1203.7, 852.5, 1203.7, 605.0, 775.0, 852.5, 346.3, 1347.5, 346.3], true, true],
```

Elipse (pista ovalada del estadio, pixeles absolutos) en `estadio`:

```gdscript
["ell", "#7d7d74", "#4d4d47", 2800, 1600, 2150, 1230, false, false],
```

Borde de arboles (coordenadas normalizadas 0..1) en `zona_deportiva`:

```gdscript
["trees", 0, 0, 1, 0.0938, 36, 3],
```

## Colisiones (de _build_collisions)

- Siempre se crean **4 paredes** en anillo alrededor de la zona caminable
  (`get_walk_rect_local()`), con grosor `t = 400`.
- Se agrega un colisionador por cada forma con `solid = true`:
  - `bldg` con `solid` true -> `RectangleShape2D` del rectangulo del edificio.
  - `building2` con `solid` true (indice 10) -> `RectangleShape2D` del rectangulo (normalizado).
  - `greenroof` con `solid` true (indice 6) -> `RectangleShape2D` del rectangulo (normalizado).
  - `sawtooth` con `solid` true (indice 6) -> `RectangleShape2D` del rectangulo (normalizado).
  - `metalroof` con `solid` true (indice 7) -> `RectangleShape2D` del rectangulo (normalizado).
  - `roof` con `solid` true -> `RectangleShape2D` del rectangulo del techo (pixeles).
  - `poly` con `solid` true -> `CollisionPolygon2D` con los puntos del poligono.
  - `ell` con `solid` true -> `CollisionPolygon2D` aproximando la elipse.
  - `arcade`, `planter` y `bleachers` son siempre DECORATIVOS (no generan colision).
- Para arenas que ya traen sus propias paredes (p. ej. el jefe), se llama
  `setup(..., with_collisions = false)` y no se crean ni paredes ni sombreado.

**Regla de oro**: NUNCA pongas una forma solida (`bldg/roof/poly/ell` con `solid = true`)
sobre el corredor caminable central. El jugador debe poder cruzar y disparar por el centro;
los solidos van en los bordes/perimetro. Los edificios decorativos se dejan con `solid = false`.

### Regla del HUECO DE PUERTA (door gap)

`CampusRun._build_doors` coloca cada puerta en el **centro de una pared** de la zona
caminable (`door.setup(dir, campus_walk_rect(), ...)` -> `edge = centro + dir * size * 0.5`).
El mapa es **procedural**: cualquier sala puede conectar por N/S/E/O con su vecino de la
cuadricula de `CampusData.gd`. El panel solido de la `Door` se desactiva al abrir, pero la
colision de un `solid=true` encima de ese centro **no** se desactiva nunca: taparia la puerta
y dejaria el nodo vecino inalcanzable.

Por eso **ningun `solid=true` puede invadir las 4 bandas de hueco de puerta en ninguna sala**
(los decorativos `solid=false` si pueden). Bandas, normalizadas a `FULL_SIZE` (fuente de
verdad: `.agents/tasks/_probe_doorgaps.py`):

```
arriba  x[0.42, 0.58]  y[0.09375, 0.21375]
abajo   x[0.42, 0.58]  y[0.78625, 0.90625]
izq     y[0.42, 0.58]  x[0.05357, 0.17357]
der     y[0.42, 0.58]  x[0.77286, 0.94643]
```

Para cerrar un lado con arte UNAL sin tapar la puerta: **parte el edificio en dos alas**
dejando el paso central libre (ej. `uriel`, `ancizar`, `biblioteca`, `auditorio`,
`ingenieria`), o **retranquealo a la esquina / reducelo** (ej. `capilla`, `porteria_26`), o
marcalo `solid=false` si era decorativo. Deja un margen (termina el ala izquierda en
`<= 0.41` y empieza la derecha en `>= 0.59`) para no quedar justo en el borde de la banda.

**Defensa en profundidad** (`RoomMap._build_collisions`): aunque un layout regrese, al
construir la colision de cada solido **rectangular** se recorta la parte que cae dentro de
una banda (`_subtract_gaps` / `_subtract_one`), partiendo el rect en los sub-rects de fuera.
Las 4 paredes perimetrales en anillo **no** se recortan. Para `poly`/`ell` el recorte
rectangular no aplica: su hueco se garantiza solo en el layout.

Verificacion: `python3 .agents/tasks/_probe_doorgaps.py` -> `0 intrusion(s) found`, y el
validador `.agents/tasks/task-machete-doors-dupes/validate_layouts.py` chequea por sala las
4 bandas y la consistencia del hueco entre celdas vecinas de `CampusData`.

## Paleta unificada y estilo

Mantener una paleta coherente, estilo UNAL Bogota, vista cenital. Los hex de referencia
que usa el motor enriquecido (en los `_draw_*` de RoomMap.gd y en `poly/ell/roof/building2`):

- **Ladrillo** `#a8443c` (cara) / `#8e3b34` (junta/sombra), para fachadas de ladrillo y aparejo.
- **Pañete blanco** `#eceae6`, para los volumenes blancos tipicos del campus.
- **Concreto** `#9a9a90`, para bloques modernos y andenes.
- **Verde** `#3f7d36`, para prados, arborizado y cubiertas verdes (`greenroof`).
- **Asfalto** `#26272b`, para calles y parqueaderos.
- **Anden / acera** `#cfccc4`, para senderos y plazas.
- **Teja** `#b24a36`, para cubiertas de teja (clay / `roof`).
- **Vidrio** `#4a6a82`, para ventanales, fachadas acristaladas y lucernarios.

Guia de uso: ladrillo y teja para Economicas, Capilla, Veterinaria, Derecho y la esplanada
de la Plaza Che; pañete para Enfermeria, Ancizar, Uriel y auditorios; concreto para Artes,
CyT y laboratorios; verde para Bienestar (Comedor) y las cubiertas circulares del CyT;
vidrio para la Biblioteca Central y los lucernarios del coliseo.

Los colores concretos de cada `fill`/`bldg`/`roof`/`building2` estan definidos en los
metodos `_draw_*` de RoomMap.gd; al rellenar `#fill`/`#edge`/`#base`/`#stripe`/`#cuerpo`
usa hex coherentes con esta paleta.

## Nota de armas: mecanica del Machete (Tarea A)

No afecta al dibujo del mapa; se anota aqui como referencia persistente del combate. El
**Machete** dejo de ser un clon del Bate: es un arma de **cortes rapidos** (mayor cadencia,
menor alcance/arco que el Bate) con **daño por tiempo**. Cada golpe aplica primero
**sangrado (rojo)** que luego pasa a **veneno (verde)** mediante `PoisonEffect`, ahora
parametrizable (color/daño/intervalo) y retrocompatible (`PoisonEffect.apply`). `Player._melee_attack`
aplica este DoT solo al Machete, leyendo los stats por `weapon_name` via `UpgradeManager.stat`,
sin afectar al Bate ni a las demas armas. Fuente de verdad: `resources/weapons/Machete.tres`,
`scripts/upgrades/UpgradeCatalog.gd` y `scripts/effects/PoisonEffect.gd`.
