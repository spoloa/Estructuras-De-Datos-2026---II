#!/usr/bin/env python3
"""Genera las hojas de sprites (sprite sheets) del enemigo "BonBonBum gomelo" y
de su fase 2, el "Chicle", como PNG RGBA de 8 bits.

Pixel art NITIDO: todo se dibuja sobre una rejilla de pixeles enteros, SIN
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria estandar
(zlib + struct). Es totalmente reproducible: cualquier "ruido" sale de un LCG
propio con seed fijo, de modo que ejecutar el script dos veces produce PNG
byte-a-byte identicos. Estilo copiado de tools/make_cachaza_sprite.py y
tools/make_machete_sprite.py (new_canvas/put/_write_png/_outline_silhouette).

------------------------------------------------------------------------------
PERSONAJES
------------------------------------------------------------------------------
BonBonBum gomelo:
  Un bombon de fresa: esfera ROJA brillante (varios tonos de rojo + un reflejo
  blanco arriba-izquierda), con cara arrogante: GAFAS DE SOL oscuras (banda
  negra con dos lentes y un reflejo blanco diminuto) y boca pequena de "creido".
  Lleva un SUETER/SACO azul ANUDADO al cuello estilo "gomelo" (las dos mangas
  cruzadas sobre el pecho rematadas en un nudo). Por debajo sale el PALITO
  blanco recto del bombon de palo. Contorno oscuro limpio en toda la silueta.

Chicle (fase 2):
  Una gota/bolita ROSADA pequena, pegajosa y traviesa, con cara picara (dos
  ojitos y una sonrisa ladeada) y un brillo de goma arriba-izquierda. Rebota.

------------------------------------------------------------------------------
LAYOUT DE LAS HOJAS (lo lee FEAT-002 para armar las regiones Rect2)
------------------------------------------------------------------------------
Ambas hojas son rejillas regulares: todos los frames son cuadrados y del MISMO
tamano dentro de cada hoja. El orden es fila por fila, de izquierda a derecha.
La region del frame (col, fila) es:
    Rect2(col * FRAME, fila * FRAME, FRAME, FRAME)

animations/BonBonBum/bombombun_sheet.png
  FRAME = 64 px, 4 columnas x 3 filas  ->  imagen 256 x 192.
    Fila 0 "idle"  : 4 frames (cols 0..3)  respiracion/squash-stretch suave.
    Fila 1 "walk"  : 4 frames (cols 0..3)  bamboleo lateral sobre el palito.
    Fila 2 "charge": 3 frames (cols 0..2)  anticipacion de embestida; la col 3
                     queda TRANSPARENTE (relleno de rejilla, no es un frame).
  Orden de animaciones por indice de frame global (fila*4 + col):
    idle   -> 0,1,2,3
    walk   -> 4,5,6,7
    charge -> 8,9,10   (el frame 11 esta vacio a proposito).

animations/BonBonBum/chicle_sheet.png
  FRAME = 32 px, 4 columnas x 2 filas  ->  imagen 128 x 64.
    Fila 0 "idle": 3 frames (cols 0..2)  pulsacion pegajosa; col 3 TRANSPARENTE.
    Fila 1 "move": 4 frames (cols 0..3)  squash-stretch saltarin (rebote).
  Orden de animaciones por indice de frame global (fila*4 + col):
    idle -> 0,1,2   (el frame 3 esta vacio a proposito).
    move -> 4,5,6,7

Uso: python3 tools/make_bombombun_sprite.py
"""
import os
import struct
import zlib

TRANSPARENT = (0, 0, 0, 0)

# --- Layout de la hoja del BonBonBum ---
BB_FRAME = 64
BB_COLS = 4
BB_ROWS = 3

# --- Layout de la hoja del Chicle ---
CH_FRAME = 32
CH_COLS = 4
CH_ROWS = 2

# ---------------------------------------------------------------------------
# Paleta BonBonBum (RGBA 0-255). Sin medios tonos en el borde: pixel art nitido.
# ---------------------------------------------------------------------------
OUTLINE = (28, 18, 26, 255)          # contorno oscuro de toda la silueta.

# Esfera roja de fresa: varios tonos para dar volumen.
RED_SHADE = (138, 18, 30, 255)       # sombra inferior-derecha.
RED_BODY = (196, 32, 44, 255)        # rojo base.
RED_LIGHT = (228, 70, 78, 255)       # zona iluminada.
RED_HI = (248, 150, 150, 255)        # brillo arriba-izquierda.
RED_GLINT = (255, 245, 240, 255)     # punto de reflejo mas intenso.

# Gafas de sol oscuras.
SHADE_FRAME = (18, 14, 22, 255)      # montura/banda negra.
SHADE_GLASS = (36, 40, 58, 255)      # vidrio oscuro de las lentes.
SHADE_GLINT = (210, 224, 240, 255)   # destello blanco diminuto en la lente.

# Boca arrogante.
MOUTH = (96, 14, 24, 255)

# Sueter/saco azul anudado al cuello (gomelo).
SWEATER_DARK = (26, 52, 110, 255)
SWEATER_BODY = (44, 86, 170, 255)
SWEATER_LIGHT = (84, 132, 220, 255)
KNOT = (62, 108, 196, 255)           # nudo central (un poco mas claro).

# Palito blanco del bombon.
STICK_DARK = (196, 178, 140, 255)
STICK_BODY = (238, 226, 198, 255)
STICK_HI = (255, 250, 236, 255)

# ---------------------------------------------------------------------------
# Paleta Chicle.
# ---------------------------------------------------------------------------
CH_OUTLINE = (74, 18, 52, 255)
PINK_SHADE = (196, 54, 120, 255)
PINK_BODY = (244, 96, 160, 255)
PINK_LIGHT = (252, 150, 196, 255)
PINK_HI = (255, 222, 236, 255)       # brillo de goma.
CH_EYE = (34, 20, 30, 255)
CH_EYE_HI = (255, 255, 255, 255)
CH_MOUTH = (150, 24, 70, 255)


def new_canvas(w, h):
    return [[TRANSPARENT for _ in range(w)] for _ in range(h)]


def put(px, x, y, color):
    """Pinta un pixel si cae dentro del lienzo (coordenadas absolutas)."""
    if 0 <= y < len(px) and 0 <= x < len(px[0]):
        px[y][x] = color


# ---------------------------------------------------------------------------
# LCG propio (reproducible) para cualquier ruido, sin tocar el random global.
# ---------------------------------------------------------------------------
class Lcg:
    def __init__(self, seed):
        self.state = seed & 0x7FFFFFFF

    def next(self):
        self.state = (1103515245 * self.state + 12345) & 0x7FFFFFFF
        return self.state


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    out_dir = os.path.join(root, "animations", "BonBonBum")
    os.makedirs(out_dir, exist_ok=True)

    # --- Hoja del BonBonBum ---
    bb_w = BB_COLS * BB_FRAME
    bb_h = BB_ROWS * BB_FRAME
    bb = new_canvas(bb_w, bb_h)
    # Fila 0: idle (4 frames de respiracion/squash-stretch).
    for col in range(4):
        _draw_bombombun(bb, col, 0, phase="idle", step=col)
    # Fila 1: walk (4 frames de bamboleo lateral).
    for col in range(4):
        _draw_bombombun(bb, col, 1, phase="walk", step=col)
    # Fila 2: charge (3 frames de anticipacion de embestida); col 3 vacia.
    for col in range(3):
        _draw_bombombun(bb, col, 2, phase="charge", step=col)
    bb_path = os.path.join(out_dir, "bombombun_sheet.png")
    _write_png(bb_path, bb)
    print("bombombun_sheet.png -> {}x{} ({} cols x {} filas de {}px)".format(
        bb_w, bb_h, BB_COLS, BB_ROWS, BB_FRAME))

    # --- Hoja del Chicle ---
    ch_w = CH_COLS * CH_FRAME
    ch_h = CH_ROWS * CH_FRAME
    ch = new_canvas(ch_w, ch_h)
    # Fila 0: idle (3 frames de pulsacion); col 3 vacia.
    for col in range(3):
        _draw_chicle(ch, col, 0, phase="idle", step=col)
    # Fila 1: move (4 frames de squash-stretch saltarin).
    for col in range(4):
        _draw_chicle(ch, col, 1, phase="move", step=col)
    ch_path = os.path.join(out_dir, "chicle_sheet.png")
    _write_png(ch_path, ch)
    print("chicle_sheet.png -> {}x{} ({} cols x {} filas de {}px)".format(
        ch_w, ch_h, CH_COLS, CH_ROWS, CH_FRAME))


# ===========================================================================
# BONBONBUM
# ===========================================================================
def _draw_bombombun(px, col, row, phase, step):
    """Dibuja UN frame del BonBonBum dentro de su celda de la rejilla.

    ox, oy = esquina superior-izquierda de la celda (coordenadas absolutas).
    Se dibuja en un sub-canvas local de BB_FRAME x BB_FRAME y luego se vuelca,
    asi el contorno (_outline_silhouette) no "sangra" entre celdas vecinas.
    """
    ox = col * BB_FRAME
    oy = row * BB_FRAME
    cell = new_canvas(BB_FRAME, BB_FRAME)

    # --- Parametros de animacion por fase (todo determinista) ---
    # squash: >1 = estirado en alto; <1 = aplastado. sway: desplazamiento en x.
    # bob: desplazamiento vertical del cuerpo. tilt: no se usa (silueta simple).
    squash = 1.0
    sway = 0
    bob = 0
    glint_boost = False
    lean = 0  # inclinacion del cuerpo (desfase horizontal segun altura).

    if phase == "idle":
        # Respiracion suave: estira/encoge y el brillo late.
        squash = (1.03, 1.0, 0.97, 1.0)[step]
        bob = (0, 0, 1, 0)[step]
        glint_boost = (step == 0)
    elif phase == "walk":
        # Bamboleo lateral sobre el palito.
        sway = (-2, 0, 2, 0)[step]
        bob = (0, 1, 0, 1)[step]
        lean = (-1, 0, 1, 0)[step]
    elif phase == "charge":
        # Anticipacion de embestida: se comprime hacia atras y luego se estira.
        squash = (0.9, 0.86, 1.14)[step]  # aplasta, aplasta mas, estira.
        sway = (3, 4, -4)[step]           # retrocede y luego embiste a la izq.
        lean = (2, 3, -3)[step]
        glint_boost = (step == 2)         # gafas destellan al embestir.

    # Geometria base del bombon dentro de la celda de 64px.
    # Centro de la esfera, radio, y posicion del palito.
    cx = BB_FRAME // 2 + sway
    sphere_cy = 25 + bob
    base_r = 17
    rx = int(round(base_r / squash))   # mas ancho si esta aplastado.
    ry = int(round(base_r * squash))   # mas alto si esta estirado.

    _draw_stick(cell, cx, sphere_cy, ry, lean)
    _draw_sphere(cell, cx, sphere_cy, rx, ry)
    _draw_sweater(cell, cx, sphere_cy, rx, ry, lean)
    _draw_glasses(cell, cx, sphere_cy, rx, ry, glint_boost, lean)
    _draw_mouth(cell, cx, sphere_cy, ry, phase)

    _outline_silhouette(cell, OUTLINE)
    _blit(px, cell, ox, oy)


def _draw_sphere(cell, cx, cy, rx, ry):
    """Esfera roja de fresa con sombreado por bandas duras y brillo arriba-izq."""
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            dx = (x - cx) / float(rx)
            dy = (y - cy) / float(ry)
            if dx * dx + dy * dy > 1.0:
                continue
            # Direccion de luz: arriba-izquierda. d < 0 => iluminado.
            d = dx * 0.72 + dy * 0.72
            if d <= -0.62:
                c = RED_HI
            elif d <= -0.22:
                c = RED_LIGHT
            elif d <= 0.45:
                c = RED_BODY
            else:
                c = RED_SHADE
            cell[y][x] = c
    # Punto de reflejo intenso arriba-izquierda (glint fijo de la fresa).
    gx = cx - int(rx * 0.42)
    gy = cy - int(ry * 0.5)
    for (ddx, ddy) in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 0)):
        put(cell, gx + ddx, gy + ddy, RED_GLINT)


def _draw_stick(cell, cx, cy, ry, lean):
    """Palito blanco recto que sale por debajo de la esfera."""
    top = cy + ry - 2
    bottom = BB_FRAME - 4
    half = 2
    for y in range(top, bottom):
        # Ligera inclinacion acompanando al cuerpo.
        shift = int(round(lean * (y - top) / float(max(1, bottom - top))))
        sx = cx + shift
        for x in range(sx - half, sx + half + 1):
            rel = (x - sx) / float(half)
            if rel <= -0.4:
                c = STICK_HI
            elif rel <= 0.4:
                c = STICK_BODY
            else:
                c = STICK_DARK
            put(cell, x, y, c)


def _draw_sweater(cell, cx, cy, rx, ry, lean):
    """Suéter azul anudado al cuello: banda bajo la esfera + mangas cruzadas
    sobre el pecho rematadas en un nudo central (estilo 'gomelo')."""
    neck_y = cy + int(ry * 0.52)
    # Banda del cuello (hombros del saco) siguiendo la curva de la esfera.
    for y in range(neck_y, neck_y + 4):
        span = int(rx * 0.92)
        for x in range(cx - span, cx + span + 1):
            dx = (x - cx) / float(rx)
            dy = (y - cy) / float(ry)
            if dx * dx + dy * dy > 1.05:
                continue
            rel = (x - cx) / float(max(1, span))
            if rel <= -0.4:
                c = SWEATER_LIGHT
            elif rel <= 0.45:
                c = SWEATER_BODY
            else:
                c = SWEATER_DARK
            put(cell, x, y, c)

    # Mangas cruzadas: dos diagonales que bajan desde los hombros hacia el
    # centro del pecho formando una "V" invertida que se cruza en el nudo.
    knot_x = cx + lean
    knot_y = neck_y + 5
    for i in range(7):
        # Manga izquierda (de arriba-izq hacia el nudo).
        lx = cx - int(rx * 0.74) + i
        ly = neck_y + 1 + i
        put(cell, lx, ly, SWEATER_BODY)
        put(cell, lx, ly + 1, SWEATER_DARK)
        # Manga derecha (de arriba-der hacia el nudo).
        rxp = cx + int(rx * 0.74) - i
        ry2 = neck_y + 1 + i
        put(cell, rxp, ry2, SWEATER_LIGHT)
        put(cell, rxp, ry2 + 1, SWEATER_BODY)

    # Nudo central (bloque con brillo) donde se cruzan las mangas.
    for yy in range(knot_y - 1, knot_y + 3):
        for xx in range(knot_x - 2, knot_x + 3):
            rel = (xx - knot_x) / 2.0
            if yy == knot_y - 1 and abs(rel) >= 0.9:
                continue  # redondear las esquinas superiores del nudo.
            c = KNOT if rel <= 0.0 else SWEATER_BODY
            put(cell, xx, yy, c)
    # Dos colas del nudo cayendo.
    put(cell, knot_x - 1, knot_y + 3, SWEATER_DARK)
    put(cell, knot_x + 1, knot_y + 3, SWEATER_DARK)
    put(cell, knot_x - 1, knot_y + 4, SWEATER_DARK)
    put(cell, knot_x + 1, knot_y + 4, SWEATER_DARK)


def _draw_glasses(cell, cx, cy, rx, ry, glint_boost, lean):
    """Gafas de sol: banda negra horizontal con dos lentes y un reflejo diminuto."""
    gy = cy - int(ry * 0.08)
    span = int(rx * 0.82)
    bx = cx + int(lean * 0.5)
    # Banda/montura (linea gruesa que cruza la cara).
    for x in range(bx - span, bx + span + 1):
        dx = (x - bx) / float(rx)
        dy = (gy - cy) / float(ry)
        if dx * dx + dy * dy > 0.98:
            continue
        put(cell, x, gy - 1, SHADE_FRAME)
        put(cell, x, gy, SHADE_FRAME)

    # Dos lentes (rectangulos redondeados de vidrio oscuro).
    lens_w = max(3, int(rx * 0.34))
    lens_h = 4
    for side in (-1, 1):
        lcx = bx + side * int(rx * 0.4)
        for yy in range(gy, gy + lens_h):
            for xx in range(lcx - lens_w // 2, lcx - lens_w // 2 + lens_w):
                dx = (xx - cx) / float(rx)
                dy = (yy - cy) / float(ry)
                if dx * dx + dy * dy > 1.0:
                    continue
                # Esquinas superiores exteriores recortadas (lente ovalada).
                if yy == gy and (xx == lcx - lens_w // 2 or
                                 xx == lcx - lens_w // 2 + lens_w - 1):
                    continue
                put(cell, xx, yy, SHADE_GLASS)
        # Reflejo blanco diminuto en la parte alta-izquierda de cada lente.
        put(cell, lcx - lens_w // 2 + 1, gy, SHADE_GLINT)
        if glint_boost:
            put(cell, lcx - lens_w // 2 + 2, gy, SHADE_GLINT)
            put(cell, lcx - lens_w // 2 + 1, gy + 1, SHADE_GLINT)


def _draw_mouth(cell, cx, cy, ry, phase):
    """Boca pequena y arrogante bajo las gafas."""
    my = cy + int(ry * 0.3)
    if phase == "charge":
        # Boca apretada/gruñona durante la embestida.
        for x in range(cx - 2, cx + 3):
            put(cell, x, my, MOUTH)
    else:
        # Media sonrisa de creido (ladeada).
        put(cell, cx - 2, my, MOUTH)
        put(cell, cx - 1, my + 1, MOUTH)
        put(cell, cx, my + 1, MOUTH)
        put(cell, cx + 1, my, MOUTH)
        put(cell, cx + 2, my - 1, MOUTH)


# ===========================================================================
# CHICLE
# ===========================================================================
def _draw_chicle(px, col, row, phase, step):
    """Dibuja UN frame del Chicle dentro de su celda de la rejilla de 32px."""
    ox = col * CH_FRAME
    oy = row * CH_FRAME
    cell = new_canvas(CH_FRAME, CH_FRAME)

    squash = 1.0
    bob = 0
    sway = 0
    if phase == "idle":
        # Pulsacion pegajosa.
        squash = (1.0, 0.92, 1.06)[step]
        bob = (0, 1, 0)[step]
    elif phase == "move":
        # Rebote saltarin: estira en el aire, aplasta al tocar suelo.
        squash = (1.12, 0.9, 1.12, 0.96)[step]
        bob = (-2, 2, -2, 1)[step]
        sway = (-1, 0, 1, 0)[step]

    cx = CH_FRAME // 2 + sway
    cy = 18 + bob
    base_r = 9
    rx = int(round(base_r / squash))
    ry = int(round(base_r * squash))

    # Gota/bolita rosada (una esfera con "cola" plana abajo tipo gota).
    for y in range(cy - ry, cy + ry + 2):
        for x in range(cx - rx, cx + rx + 1):
            dx = (x - cx) / float(rx)
            dy = (y - cy) / float(ry)
            if dx * dx + dy * dy > 1.0:
                # Base pegajosa: una fila extra achatada abajo.
                if y == cy + ry and abs(dx) <= 0.6:
                    cell[y][x] = PINK_SHADE
                continue
            d = dx * 0.7 + dy * 0.7
            if d <= -0.6:
                c = PINK_HI
            elif d <= -0.2:
                c = PINK_LIGHT
            elif d <= 0.45:
                c = PINK_BODY
            else:
                c = PINK_SHADE
            cell[y][x] = c
    # Brillo de goma arriba-izquierda.
    put(cell, cx - int(rx * 0.4), cy - int(ry * 0.5), PINK_HI)
    put(cell, cx - int(rx * 0.4) + 1, cy - int(ry * 0.5), PINK_HI)

    # Cara picara: dos ojitos y sonrisa ladeada.
    ey = cy - 1
    put(cell, cx - 3, ey, CH_EYE)
    put(cell, cx - 3, ey - 1, CH_EYE)
    put(cell, cx + 2, ey, CH_EYE)
    put(cell, cx + 2, ey - 1, CH_EYE)
    put(cell, cx - 3, ey - 1, CH_EYE_HI if phase == "move" else CH_EYE)
    # Sonrisa picara (curva corta ladeada).
    sm = cy + 3
    put(cell, cx - 2, sm, CH_MOUTH)
    put(cell, cx - 1, sm + 1, CH_MOUTH)
    put(cell, cx, sm + 1, CH_MOUTH)
    put(cell, cx + 1, sm, CH_MOUTH)

    _outline_silhouette(cell, CH_OUTLINE)
    _blit(px, cell, ox, oy)


# ===========================================================================
# UTILIDADES COMUNES
# ===========================================================================
def _blit(dst, src, ox, oy):
    """Vuelca un sub-canvas src en dst a partir de (ox, oy), solo pixeles opacos."""
    for y in range(len(src)):
        for x in range(len(src[0])):
            if src[y][x][3] != 0:
                dst[oy + y][ox + x] = src[y][x]


def _outline_silhouette(cell, outline):
    """Pinta de contorno los pixeles vacios que tocan la silueta (borde duro).

    Opera sobre un sub-canvas de una sola celda para que el contorno no
    'sangre' hacia frames vecinos de la hoja.
    """
    h = len(cell)
    w = len(cell[0])
    to_paint = []
    for y in range(h):
        for x in range(w):
            if cell[y][x][3] != 0:
                continue
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and cell[ny][nx][3] != 0:
                    to_paint.append((x, y))
                    break
    for (x, y) in to_paint:
        cell[y][x] = outline


def _write_png(path, px):
    """Escribe un PNG RGBA de 8 bits con solo stdlib (zlib + struct)."""
    h = len(px)
    w = len(px[0])

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        c += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        return c

    raw = bytearray()
    for y in range(h):
        raw.append(0)  # filtro 0 (None) por fila.
        for x in range(w):
            r, g, b, a = px[y][x]
            raw += bytes((r, g, b, a))

    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)  # 8-bit, RGBA (color type 6).
    idat = zlib.compress(bytes(raw), 9)
    with open(path, "wb") as f:
        f.write(sig)
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", idat))
        f.write(chunk(b"IEND", b""))


if __name__ == "__main__":
    main()
