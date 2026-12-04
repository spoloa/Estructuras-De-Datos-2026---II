# Campus spec: lienzo, paleta y gramatica del DSL de mapas

Fuente de verdad: `scripts/world/RoomMap.gd` (docstring superior, el `match` de `_draw`
y `_build_collisions`). Este documento describe como se dibuja cada sala del campus y
no cambia ningun comportamiento del juego; es solo referencia persistente para seguir
mejorando los mapas en `scripts/world/CampusLayouts.gd`.

Vista: **cenital (top-down)**, sin imagenes. Cada sala es una lista (`Array`) de
elementos; cada elemento es a su vez un `Array` que empieza por un string de tipo.
RoomMap los ordena por la capa de `LAYERS` y los dibuja en `_draw`.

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
  `trees`, `pond`, `fountain`, `statue`, `diamond`, `mural`, `stairs`, `label`, `fence`.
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

## Orden de dibujo (constante LAYERS de RoomMap.gd)

Menor numero = se dibuja primero (abajo):

```
ground 0
fill 1
street 2
path 3, pond 3, diamond 3, label 3
fence 4
ell 5
bldg 6, poly 6, roof 6
stairs 7, mural 7
props 8, statue 8, fountain 8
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
  - `roof` con `solid` true -> `RectangleShape2D` del rectangulo del techo (pixeles).
  - `poly` con `solid` true -> `CollisionPolygon2D` con los puntos del poligono.
  - `ell` con `solid` true -> `CollisionPolygon2D` aproximando la elipse.
- Para arenas que ya traen sus propias paredes (p. ej. el jefe), se llama
  `setup(..., with_collisions = false)` y no se crean ni paredes ni sombreado.

**Regla de oro**: NUNCA pongas una forma solida (`bldg/roof/poly/ell` con `solid = true`)
sobre el corredor caminable central. El jugador debe poder cruzar y disparar por el centro;
los solidos van en los bordes/perimetro. Los edificios decorativos se dejan con `solid = false`.

## Paleta unificada y estilo

Mantener una paleta coherente, estilo UNAL Bogota, vista cenital:

- **Rojo ladrillo / terracota** para edificios de ladrillo y techos de teja.
- **Blanco pañete** para los volumenes blancos tipicos del campus.
- **Gris concreto** para bloques modernos y andenes.
- **Verdes de Bogota** (`lawn`, `garden`, arboles) para prados y arborizado denso.
- **Asfalto gris oscuro** para calles y parqueaderos.
- **Andenes/aceras claros** (tonos `stone`/`concrete` claros) para senderos y plazas.

Los colores concretos de cada `fill`/`bldg`/`roof` estan definidos en los metodos
`_draw_*` de RoomMap.gd; al rellenar `#fill`/`#edge`/`#base`/`#stripe` en `poly/ell/roof`
usa hex coherentes con esta paleta.
