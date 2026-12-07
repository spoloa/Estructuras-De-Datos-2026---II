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
BonBonBum gomelo (version CREEPY):
  Un bombon de fresa: esfera ROJA brillante (varios tonos de rojo + un reflejo
  blanco arriba-izquierda) con mejor volumen. Cara SINIESTRA: UN SOLO OJO
  ciclopeo grande y central (esclerotica amarillenta con venas rojas, iris,
  pupila dilatada y un brillo diminuto) con un parpado caido que lo hace mirar
  inquietante; sin gafas. Boca pequena y torcida. El SUETER/SACO (tela azul)
  NO va al cuello: va ANUDADO AL PALITO blanco recto que sale por debajo del
  bombon (una tela colgando y anudada al palo, con dos colas cayendo).
  Contorno oscuro limpio en toda la silueta.

Chicle (fase 2, version FEA):
  Una masa pegajosa ROSADA/roja deforme (no una gota limpia: bordes irregulares
  y chorreones) con MUCHOS OJOS repartidos por el cuerpo, de tamanos distintos
  y mirando a distintos lados = muy creepy. Tiene un brillo de goma y una boca
  pequena irregular. Los ojos parpadean/se mueven un poco entre frames.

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
import math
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

# Ojo ciclopeo creepy.
EYE_WHITE = (226, 220, 176, 255)     # esclerotica amarillenta/enfermiza.
EYE_SHADOW = (176, 168, 120, 255)    # sombra de la esclerotica (abajo-der).
EYE_VEIN = (182, 36, 40, 255)        # venas rojas en el blanco del ojo.
IRIS_OUT = (120, 70, 24, 255)        # iris, borde exterior.
IRIS_IN = (178, 120, 40, 255)        # iris, interior mas claro.
PUPIL = (12, 8, 12, 255)             # pupila dilatada negra.
EYE_GLINT = (255, 252, 240, 255)     # brillo diminuto del ojo.
LID = (150, 20, 32, 255)             # parpado caido (del color del dulce, oscuro).
LID_SHADE = (104, 12, 22, 255)       # sombra bajo el parpado.

# Boca torcida.
MOUTH = (74, 10, 18, 255)

# Sueter/trapo azul anudado al palito (gomelo).
SWEATER_DARK = (24, 48, 104, 255)
SWEATER_BODY = (44, 86, 170, 255)
SWEATER_LIGHT = (86, 134, 222, 255)
KNOT = (64, 112, 200, 255)           # nudo central (un poco mas claro).

# Palito blanco del bombon.
STICK_DARK = (196, 178, 140, 255)
STICK_BODY = (238, 226, 198, 255)
STICK_HI = (255, 250, 236, 255)

# ---------------------------------------------------------------------------
# Paleta Chicle.
# ---------------------------------------------------------------------------
CH_OUTLINE = (74, 18, 52, 255)
PINK_SHADE = (190, 46, 108, 255)
PINK_BODY = (240, 88, 150, 255)
PINK_LIGHT = (252, 146, 192, 255)
PINK_HI = (255, 222, 236, 255)       # brillo de goma.
PINK_DRIP = (210, 60, 124, 255)      # chorreones pegajosos del borde.
CH_WHITE = (238, 232, 206, 255)      # blanco enfermizo de los muchos ojos.
CH_IRIS = (120, 60, 30, 255)         # iris de los ojos pequenos.
CH_EYE = (20, 12, 18, 255)           # pupila.
CH_EYE_HI = (255, 255, 255, 255)     # brillo del ojo.
CH_MOUTH = (140, 20, 64, 255)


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
    _draw_sweater_on_stick(cell, cx, sphere_cy, ry, lean, phase, step)
    _draw_eye(cell, cx, sphere_cy, rx, ry, glint_boost, lean, phase, step)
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


def _draw_sweater_on_stick(cell, cx, cy, ry, lean, phase, step):
    """Tela/sueter azul ANUDADA AL PALITO (no al cuello).

    El palito baja desde top = cy + ry - 2 hasta BB_FRAME - 4, con un leve
    desfase horizontal segun 'lean'. La tela se amarra a mitad del palo: un
    nudo compacto abrazando el palo y dos colas de tela cayendo a los lados,
    de modo que se lea claramente como un trapo anudado al palo.
    """
    stick_top = cy + ry - 2
    stick_bottom = BB_FRAME - 4

    # Posicion del nudo: a media altura del palo visible (debajo de la esfera).
    knot_y = stick_top + 6
    # Un bamboleo diminuto de las colas para que acompanen la animacion.
    tail_sway = 0
    if phase == "walk":
        tail_sway = (-1, 0, 1, 0)[step]
    elif phase == "charge":
        tail_sway = (1, 1, -1)[step]

    def stick_x(y):
        shift = int(round(lean * (y - stick_top) /
                          float(max(1, stick_bottom - stick_top))))
        return cx + shift

    # --- Nudo: bloque redondeado abrazando el palo ---
    nx = stick_x(knot_y)
    for yy in range(knot_y - 2, knot_y + 3):
        for xx in range(nx - 4, nx + 5):
            rel_x = (xx - nx) / 4.0
            rel_y = (yy - knot_y) / 3.0
            if rel_x * rel_x + rel_y * rel_y > 1.0:
                continue
            if rel_x <= -0.35:
                c = SWEATER_LIGHT
            elif rel_x <= 0.35:
                c = SWEATER_BODY
            else:
                c = SWEATER_DARK
            put(cell, xx, yy, c)
    # Pliegue central del nudo (donde se aprieta la tela sobre el palo).
    for yy in range(knot_y - 1, knot_y + 2):
        put(cell, nx, yy, KNOT)
    put(cell, nx - 1, knot_y, SWEATER_DARK)
    put(cell, nx + 1, knot_y, SWEATER_LIGHT)

    # --- Dos colas de tela cayendo a los lados del palo ---
    # Cola izquierda: sale del nudo y baja abriendose un poco.
    for i in range(6):
        ty = knot_y + 2 + i
        base = stick_x(ty)
        off = 2 + (i // 2) + (tail_sway if i >= 2 else 0)
        lx = base - off
        put(cell, lx, ty, SWEATER_BODY)
        put(cell, lx + 1, ty, SWEATER_DARK)
        if i >= 3:
            put(cell, lx - 1, ty, SWEATER_DARK)  # fleco del trapo.
    # Cola derecha: un poco mas corta y clara.
    for i in range(5):
        ty = knot_y + 2 + i
        base = stick_x(ty)
        off = 2 + (i // 2) + (tail_sway if i >= 2 else 0)
        rxp = base + off
        put(cell, rxp, ty, SWEATER_LIGHT)
        put(cell, rxp - 1, ty, SWEATER_BODY)
        if i >= 3:
            put(cell, rxp + 1, ty, SWEATER_DARK)


def _draw_eye(cell, cx, cy, rx, ry, glint_boost, lean, phase, step):
    """UN SOLO OJO ciclopeo grande y central, muy creepy.

    Capas (de fuera hacia dentro): esclerotica amarillenta ovalada con sombra
    abajo-derecha y un par de venas rojas; iris marron; pupila negra dilatada;
    un brillo diminuto. Encima, un PARPADO CAIDO (banda del color del dulce)
    cubre el borde superior del ojo para la mirada inquietante. La pupila se
    mueve un poco entre frames y en 'charge' se dilata (mas siniestro)."""
    ex = cx + int(round(lean * 0.4))
    ey = cy - int(ry * 0.04)
    # Radios del ojo (ovalo ancho).
    erx = max(5, int(rx * 0.56))
    ery = max(4, int(ry * 0.46))

    # Esclerotica (blanco enfermizo) con sombreado.
    for yy in range(ey - ery, ey + ery + 1):
        for xx in range(ex - erx, ex + erx + 1):
            dx = (xx - ex) / float(erx)
            dy = (yy - ey) / float(ery)
            if dx * dx + dy * dy > 1.0:
                continue
            put(cell, xx, yy, EYE_SHADOW if (dx + dy) > 0.5 else EYE_WHITE)

    # Venas rojas que entran desde las esquinas del ojo.
    for i in range(erx - 1):
        vy = ey + int(round(i * 0.35)) - 1
        put(cell, ex - erx + 1 + i, vy, EYE_VEIN)
    for i in range(erx - 2):
        vy = ey - int(round(i * 0.3)) + 1
        put(cell, ex + erx - 1 - i, vy, EYE_VEIN)

    # Desplazamiento de la mirada (pupila) por frame, para inquietar.
    look = {
        "idle": [(0, 0), (0, 0), (1, 0), (0, 1)],
        "walk": [(-1, 0), (0, 0), (1, 0), (0, 0)],
        "charge": [(1, 0), (1, 1), (-1, -1)],
    }[phase][step]
    ix = ex + look[0]
    iy = ey + look[1]

    # Iris marron.
    irx = max(3, int(erx * 0.6))
    iry = max(3, int(ery * 0.72))
    for yy in range(iy - iry, iy + iry + 1):
        for xx in range(ix - irx, ix + irx + 1):
            dx = (xx - ix) / float(irx)
            dy = (yy - iy) / float(iry)
            dd = dx * dx + dy * dy
            if dd > 1.0:
                continue
            put(cell, xx, yy, IRIS_IN if dd < 0.45 else IRIS_OUT)

    # Pupila dilatada (mas grande al embestir).
    pr = max(1, int(irx * (0.72 if phase == "charge" else 0.55)))
    pry = max(1, int(iry * (0.72 if phase == "charge" else 0.55)))
    for yy in range(iy - pry, iy + pry + 1):
        for xx in range(ix - pr, ix + pr + 1):
            dx = (xx - ix) / float(pr)
            dy = (yy - iy) / float(pry)
            if dx * dx + dy * dy <= 1.0:
                put(cell, xx, yy, PUPIL)

    # Brillo diminuto arriba-izquierda de la pupila.
    put(cell, ix - max(1, pr // 2), iy - max(1, pry // 2), EYE_GLINT)
    if glint_boost:
        put(cell, ix - max(1, pr // 2) + 1, iy - max(1, pry // 2), EYE_GLINT)

    # Parpado caido: banda del color del dulce que tapa el borde superior del
    # ojo (cubre mas en 'charge' = mirada mas cerrada y amenazante).
    droop = ery + (1 if phase == "charge" else 0)
    for yy in range(ey - ery - 1, ey - ery + droop):
        for xx in range(ex - erx - 1, ex + erx + 2):
            dx = (xx - ex) / float(erx + 1)
            dy = (yy - ey) / float(ery + 1)
            if dx * dx + dy * dy > 1.05:
                continue
            # Linea inferior del parpado mas oscura (pliegue).
            below = (ey - ery + droop - 1)
            put(cell, xx, yy, LID_SHADE if yy >= below - 0 else LID)


def _draw_mouth(cell, cx, cy, ry, phase):
    """Boca pequena y torcida bajo el ojo, siniestra."""
    my = cy + int(ry * 0.62)
    if phase == "charge":
        # Boca abierta/gruñona durante la embestida (pequeno ovalo oscuro).
        for x in range(cx - 2, cx + 3):
            put(cell, x, my, MOUTH)
        for x in range(cx - 1, cx + 2):
            put(cell, x, my + 1, MOUTH)
    else:
        # Mueca torcida (linea quebrada ladeada), inquietante.
        put(cell, cx - 3, my - 1, MOUTH)
        put(cell, cx - 2, my, MOUTH)
        put(cell, cx - 1, my, MOUTH)
        put(cell, cx, my + 1, MOUTH)
        put(cell, cx + 1, my + 1, MOUTH)
        put(cell, cx + 2, my, MOUTH)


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

    # Masa pegajosa DEFORME: esfera base cuyo radio efectivo ondula con el
    # angulo (funcion fija = mismo contorno irregular en cada ejecucion, PNG
    # determinista). No es una gota limpia: tiene bultos y chorreones.
    for y in range(cy - ry - 1, cy + ry + 3):
        for x in range(cx - rx - 1, cx + rx + 1):
            dx = (x - cx) / float(rx)
            dy = (y - cy) / float(ry)
            dist = math.sqrt(dx * dx + dy * dy)
            ang = math.atan2(dy, dx)
            # Borde irregular: el radio efectivo ondula con el angulo.
            wobble = 0.12 * math.sin(ang * 3.0) + 0.08 * math.sin(ang * 5.0 + 1.3)
            edge = 1.0 + wobble
            if dist > edge:
                # Chorreones pegajosos colgando abajo.
                if y >= cy + ry and abs(dx) <= 0.75 and dist <= edge + 0.35:
                    cell[y][x] = PINK_DRIP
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

    # MUCHOS OJOS repartidos por el cuerpo, tamanos distintos, mirando a
    # distintos lados. Posiciones relativas (dx, dy en fraccion del radio),
    # radio del ojo en px, y direccion de mirada. Parpadean segun el frame.
    eyes = [
        (-0.35, -0.40, 2, (1, 0)),
        (0.40, -0.20, 2, (-1, 0)),
        (-0.10, 0.15, 3, (0, 1)),
        (0.25, 0.45, 1, (0, -1)),
        (-0.50, 0.30, 1, (1, 1)),
        (0.55, 0.30, 2, (-1, 0)),
        (0.05, -0.55, 1, (0, 1)),
    ]
    # Que ojo esta "parpadeando" en este frame (cerrado = solo una raya).
    blink_idx = -1
    if phase == "idle":
        blink_idx = (-1, 2, 5)[step]
    elif phase == "move":
        blink_idx = (-1, 0, -1, 3)[step]

    for i, (fx, fy, er, look) in enumerate(eyes):
        exx = cx + int(round(fx * rx))
        eyy = cy + int(round(fy * ry))
        if i == blink_idx:
            # Ojo cerrado: una rayita oscura.
            for xx in range(exx - er, exx + er + 1):
                put(cell, xx, eyy, CH_EYE)
            continue
        # Blanco enfermizo del ojo (circulo).
        for yy in range(eyy - er, eyy + er + 1):
            for xx in range(exx - er, exx + er + 1):
                if (xx - exx) ** 2 + (yy - eyy) ** 2 <= er * er:
                    put(cell, xx, yy, CH_WHITE)
        # Pupila desplazada en la direccion de mirada.
        prx = exx + look[0] * max(1, er - 1)
        pry = eyy + look[1] * max(1, er - 1)
        if er >= 2:
            # Ojos grandes: iris + pupila.
            put(cell, prx, pry, CH_EYE)
            put(cell, prx - 1, pry, CH_IRIS)
            put(cell, prx + 1, pry, CH_IRIS)
            put(cell, prx, pry - 1, CH_IRIS)
            put(cell, prx, pry + 1, CH_IRIS)
            put(cell, prx, pry, CH_EYE)
        else:
            put(cell, prx, pry, CH_EYE)
        # Brillo diminuto.
        put(cell, exx - er + 1, eyy - er + 1 if er > 1 else eyy, CH_EYE_HI)

    # Boca pequena irregular (torcida), para rematar lo asqueroso.
    sm = cy + ry - 1
    put(cell, cx - 2, sm, CH_MOUTH)
    put(cell, cx - 1, sm + 1, CH_MOUTH)
    put(cell, cx, sm, CH_MOUTH)
    put(cell, cx + 1, sm + 1, CH_MOUTH)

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
