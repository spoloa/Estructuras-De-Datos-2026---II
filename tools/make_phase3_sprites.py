#!/usr/bin/env python3
"""Genera las hojas de sprites (sprite sheets) de la FASE 3 del jefe como PNG
RGBA de 8 bits: el HELICOPTERO que trae al TIGRE MILITAR FRENTON y las BOLSAS
DE DINERO que usa en tierra.

Pixel art NITIDO: todo se dibuja sobre una rejilla de pixeles enteros, SIN
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria estandar
(zlib + struct + math + os). Es totalmente reproducible: cualquier "ruido" sale
de un LCG propio con seed fijo, de modo que ejecutar el script dos veces produce
PNG byte-a-byte identicos. El estilo (new_canvas / put / Lcg / _blit /
_outline_silhouette / _quantize_cell con bloque chunky / _write_png) se copia de
tools/make_bombombun_sprite.py para que la fase 3 combine con el arte del jefe.

------------------------------------------------------------------------------
PERSONAJES
------------------------------------------------------------------------------
Helicoptero + Tigre militar frenton:
  Un HELICOPTERO de combate (burbuja de cabina acristalada, cuerpo con panza,
  botalon/cola trasera con aleta, patines/skids abajo, mastil + ROTOR principal
  que gira). Dentro, asomado por la cabina, va el TIGRE MILITAR "FRENTON":
  pelaje NARANJA con RAYAS NEGRAS, una FRENTE EXAGERADAMENTE GRANDE (frenton),
  gorra/casco militar verde oliva con visera y una estrella, uniforme oliva/
  camuflaje con cuello, hocico claro, nariz y ojos fieros. En las filas de
  TIERRA el tigre esta de pie (sin helicoptero) empunando BOLSAS DE DINERO:
  balancea una para golpear en area y lanza la otra. El tigre se mantiene como
  el MISMO personaje (misma cara frenton + gorra) en aire y en tierra.

Bolsa de dinero:
  Un SACO de arpillera (burlap) color tostado, atado en el cuello con una cuerda
  oscura, con un GLIFO "$" negro bien marcado al frente. Se usa como proyectil
  que gira en el aire y como objeto del golpe en area; tiene frames de giro y de
  impacto (reventon de monedas).

------------------------------------------------------------------------------
LAYOUT DE LAS HOJAS (lo leen FEAT-003/004 para armar las regiones Rect2)
------------------------------------------------------------------------------
Ambas hojas son rejillas regulares: todos los frames son cuadrados y del MISMO
tamano dentro de cada hoja. El orden es fila por fila, de izquierda a derecha.
Las filas cortas se rellenan con celdas TRANSPARENTES (no son frames). La region
del frame (col, fila) es:
    Rect2(col * FRAME, fila * FRAME, FRAME, FRAME)

animations/Esirf/helicoptero_tigre.png
  FRAME = 96 px, 4 columnas x 5 filas  ->  imagen 384 x 480.
    Fila 0 "fly"      : 4 frames (cols 0..3)  rotor girando + leve wobble.
    Fila 1 "descend"  : 4 frames (cols 0..3)  desciende/aterriza (rotor frena,
                        baja y asientan los patines).
    Fila 2 "air_shoot": 3 frames (cols 0..2)  apunta, FOGONAZO, retroceso; la
                        col 3 queda TRANSPARENTE (relleno de rejilla).
    Fila 3 "slam"     : 4 frames (cols 0..3)  en tierra, balanceo de la bolsa
                        para golpear en area (anticipacion -> arco -> impacto).
    Fila 4 "throw"    : 3 frames (cols 0..2)  en tierra, lanza la otra bolsa
                        (carga -> suelta -> seguimiento); la col 3 TRANSPARENTE.
  Orden de animaciones por indice de frame global (fila*4 + col):
    fly       -> 0,1,2,3
    descend   -> 4,5,6,7
    air_shoot -> 8,9,10        (el frame 11 esta vacio a proposito).
    slam      -> 12,13,14,15
    throw     -> 16,17,18      (el frame 19 esta vacio a proposito).

animations/Esirf/bolsa_dinero.png
  FRAME = 32 px, 4 columnas x 2 filas  ->  imagen 128 x 64.
    Fila 0 "spin"  : 4 frames (cols 0..3)  el saco "$" rotando (proyectil).
    Fila 1 "impact": 3 frames (cols 0..2)  reventon/monedas al impactar; la
                     col 3 queda TRANSPARENTE (relleno de rejilla).
  Orden de animaciones por indice de frame global (fila*4 + col):
    spin   -> 0,1,2,3
    impact -> 4,5,6           (el frame 7 esta vacio a proposito).

------------------------------------------------------------------------------
DISPARO AIRE-TIERRA
------------------------------------------------------------------------------
El proyectil del disparo aereo NO lleva hoja propia: el fogonazo va en la fila
"air_shoot" del helicoptero y el proyectil en si lo dibujara el codigo (un
EnemyBullet / _draw simple), para limitar la cantidad de sprites. Documentado
aqui para FEAT-003/004.

Uso: python3 tools/make_phase3_sprites.py
"""
import math
import os
import struct
import zlib

TRANSPARENT = (0, 0, 0, 0)

# --- Layout de la hoja del helicoptero + tigre ---
HELI_FRAME = 96
HELI_COLS = 4
HELI_ROWS = 5
# "Pixel logico" chunky: cada celda se cuantiza sobre bloques HELI_PIXEL x
# HELI_PIXEL (pixel-snap) para que los bordes se lean como bloques gruesos =
# pixel art chunky, igual que BB_PIXEL en make_bombombun_sprite.py. Debe dividir
# a HELI_FRAME.
HELI_PIXEL = 2

# --- Layout de la hoja de la bolsa de dinero ---
BAG_FRAME = 32
BAG_COLS = 4
BAG_ROWS = 2
BAG_PIXEL = 2

# ---------------------------------------------------------------------------
# Paleta (RGBA 0-255). Sin medios tonos en el borde: pixel art nitido, bandas
# duras de sombra (sin antialiasing).
# ---------------------------------------------------------------------------
OUTLINE = (24, 18, 22, 255)            # contorno oscuro de toda la silueta.

# Casco del helicoptero (metal oliva militar).
HELI_DARK = (46, 58, 40, 255)          # sombra del fuselaje.
HELI_BODY = (78, 94, 64, 255)          # verde oliva base.
HELI_LIGHT = (116, 134, 92, 255)       # cara iluminada.
HELI_HI = (168, 182, 132, 255)         # realce superior.
# Cristal de la cabina.
GLASS_DARK = (56, 104, 128, 255)
GLASS_BODY = (110, 170, 198, 255)
GLASS_HI = (196, 232, 244, 255)
# Rotor / mastil / patines (metal gris).
METAL_DARK = (54, 54, 62, 255)
METAL_BODY = (96, 98, 110, 255)
METAL_HI = (168, 170, 182, 255)
ROTOR = (40, 40, 48, 255)              # aspa del rotor (gris muy oscuro).
ROTOR_BLUR = (120, 122, 134, 180)      # estela translucida del aspa al girar.

# Tigre naranja con rayas negras.
TIGER_DARK = (196, 92, 18, 255)        # sombra del pelaje.
TIGER_BODY = (238, 140, 36, 255)       # naranja base.
TIGER_LIGHT = (252, 182, 86, 255)      # pelaje iluminado.
TIGER_BELLY = (250, 232, 198, 255)     # hocico/zona clara.
TIGER_STRIPE = (36, 26, 24, 255)       # rayas negras.
TIGER_NOSE = (120, 48, 40, 255)        # nariz.
TIGER_EYE = (250, 230, 120, 255)       # ojo fiero amarillo.
TIGER_PUPIL = (24, 18, 18, 255)

# Uniforme / gorra militar (verde oliva + camo).
MIL_DARK = (44, 56, 34, 255)
MIL_BODY = (82, 98, 56, 255)
MIL_LIGHT = (120, 136, 82, 255)
MIL_CAMO = (62, 74, 44, 255)           # manchas de camuflaje.
MIL_STAR = (236, 212, 96, 255)         # estrella/insignia dorada.
MIL_BRIM = (38, 46, 30, 255)           # visera de la gorra.

# Bolsa de dinero (saco de arpillera).
BAG_DARK = (150, 110, 56, 255)         # sombra de la tela.
BAG_BODY = (196, 154, 86, 255)         # tostado base.
BAG_LIGHT = (226, 192, 128, 255)       # cara iluminada.
BAG_HI = (244, 222, 168, 255)          # realce del saco.
BAG_TIE = (96, 66, 34, 255)            # cuerda del cuello.
BAG_GLYPH = (40, 34, 24, 255)          # glifo "$" oscuro.
COIN = (248, 212, 78, 255)             # moneda dorada del reventon.
COIN_DARK = (196, 150, 30, 255)
COIN_HI = (255, 244, 180, 255)
FLASH = (255, 236, 150, 255)           # fogonazo del disparo.
FLASH_HI = (255, 255, 240, 255)


def new_canvas(w, h):
    return [[TRANSPARENT for _ in range(w)] for _ in range(h)]


def put(px, x, y, color):
    """Pinta un pixel si cae dentro del lienzo (coordenadas absolutas)."""
    if 0 <= y < len(px) and 0 <= x < len(px[0]):
        px[y][x] = color


# ---------------------------------------------------------------------------
# LCG propio (reproducible) para cualquier ruido, sin tocar el random global.
# Mismo esquema que make_bombombun_sprite.py.
# ---------------------------------------------------------------------------
class Lcg:
    def __init__(self, seed):
        self.state = seed & 0x7FFFFFFF

    def next(self):
        self.state = (1103515245 * self.state + 12345) & 0x7FFFFFFF
        return self.state

    def frac(self):
        """Devuelve un float en [0,1) determinista."""
        return self.next() / float(0x7FFFFFFF)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    out_dir = os.path.join(root, "animations", "Esirf")
    os.makedirs(out_dir, exist_ok=True)

    # --- Hoja del helicoptero + tigre militar ---
    heli_w = HELI_COLS * HELI_FRAME
    heli_h = HELI_ROWS * HELI_FRAME
    heli = new_canvas(heli_w, heli_h)
    # Fila 0: fly (4 frames, rotor girando + wobble).
    for col in range(4):
        _draw_heli_cell(heli, col, 0, phase="fly", step=col)
    # Fila 1: descend/land (4 frames).
    for col in range(4):
        _draw_heli_cell(heli, col, 1, phase="descend", step=col)
    # Fila 2: air_shoot (3 frames); col 3 vacia.
    for col in range(3):
        _draw_heli_cell(heli, col, 2, phase="air_shoot", step=col)
    # Fila 3: slam en tierra (4 frames).
    for col in range(4):
        _draw_heli_cell(heli, col, 3, phase="slam", step=col)
    # Fila 4: throw en tierra (3 frames); col 3 vacia.
    for col in range(3):
        _draw_heli_cell(heli, col, 4, phase="throw", step=col)
    heli_path = os.path.join(out_dir, "helicoptero_tigre.png")
    _write_png(heli_path, heli)
    print("helicoptero_tigre.png -> {}x{} ({} cols x {} filas de {}px)".format(
        heli_w, heli_h, HELI_COLS, HELI_ROWS, HELI_FRAME))

    # --- Hoja de la bolsa de dinero ---
    bag_w = BAG_COLS * BAG_FRAME
    bag_h = BAG_ROWS * BAG_FRAME
    bag = new_canvas(bag_w, bag_h)
    # Fila 0: spin (4 frames de rotacion).
    for col in range(4):
        _draw_bag_cell(bag, col, 0, phase="spin", step=col)
    # Fila 1: impact (3 frames de reventon); col 3 vacia.
    for col in range(3):
        _draw_bag_cell(bag, col, 1, phase="impact", step=col)
    bag_path = os.path.join(out_dir, "bolsa_dinero.png")
    _write_png(bag_path, bag)
    print("bolsa_dinero.png -> {}x{} ({} cols x {} filas de {}px)".format(
        bag_w, bag_h, BAG_COLS, BAG_ROWS, BAG_FRAME))


# ===========================================================================
# HELICOPTERO + TIGRE MILITAR FRENTON
# ===========================================================================
def _draw_heli_cell(px, col, row, phase, step):
    """Dibuja UN frame dentro de su celda de 96px.

    Se pinta en un sub-canvas local de HELI_FRAME x HELI_FRAME, se cuantiza en
    bloques chunky, se le anade el contorno POR CELDA (no sangra a vecinas) y se
    vuelca en la hoja.
    """
    ox = col * HELI_FRAME
    oy = row * HELI_FRAME
    F = HELI_FRAME
    cell = new_canvas(F, F)

    def clip(xx, yy, c):
        """Pinta dejando 2px de margen en los 4 bordes de la celda."""
        if 2 <= xx < F - 2 and 2 <= yy < F - 2:
            put(cell, xx, yy, c)

    if phase in ("fly", "descend", "air_shoot"):
        _draw_air_frame(cell, clip, phase, step)
    else:  # slam / throw -> tigre de pie en tierra.
        _draw_ground_frame(cell, clip, phase, step)

    _quantize_cell(cell, HELI_PIXEL)
    _outline_silhouette(cell, OUTLINE)
    _blit(px, cell, ox, oy)


def _draw_air_frame(cell, clip, phase, step):
    """Helicoptero volando/descendiendo/disparando, con el tigre en la cabina."""
    F = HELI_FRAME
    cx = F // 2

    # Movimiento del cuerpo por fase (determinista).
    wobble = 0
    body_y = 0
    rotor_phase = 0
    if phase == "fly":
        wobble = (-1, 0, 1, 0)[step]
        body_y = (0, 1, 0, 1)[step]
        rotor_phase = step            # 0..3 = cuatro posiciones del aspa.
    elif phase == "descend":
        # Baja a lo largo de los frames; el rotor sigue girando pero mas lento.
        body_y = (0, 4, 8, 12)[step]
        wobble = (0, -1, 1, 0)[step]
        rotor_phase = (0, 2, 1, 3)[step]
    elif phase == "air_shoot":
        # Mantiene vuelo y retrocede al disparar.
        wobble = (0, 0, 1)[step]      # recoil lateral en el frame de retroceso.
        body_y = (0, -1, 1)[step]
        rotor_phase = (0, 1, 2)[step]

    bx = cx + wobble                  # centro horizontal del fuselaje.
    body_cy = 44 + body_y             # centro vertical del fuselaje.

    # --- Botalon/cola trasera (va a la derecha) ---
    tail_y = body_cy - 4
    for i in range(18):
        tx = bx + 16 + i
        tw = 4 - i // 6
        for yy in range(tail_y - tw, tail_y + tw + 1):
            clip(tx, yy, HELI_BODY if yy <= tail_y else HELI_DARK)
        clip(tx, tail_y - tw, HELI_HI)
    # Aleta vertical + rotor de cola al final del botalon.
    fin_x = bx + 16 + 17
    for yy in range(tail_y - 9, tail_y + 2):
        clip(fin_x, yy, HELI_DARK)
        clip(fin_x + 1, yy, HELI_BODY)
    for yy in range(tail_y - 6, tail_y - 1):
        clip(fin_x + 2, yy, METAL_BODY)   # buje del rotor de cola.

    # --- Fuselaje principal (ovalo con panza) ---
    brx, bry = 20, 14
    for yy in range(body_cy - bry, body_cy + bry + 1):
        for xx in range(bx - brx, bx + brx + 1):
            dx = (xx - bx) / float(brx)
            dy = (yy - body_cy) / float(bry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.5 + dy * 0.78
            if d <= -0.55:
                c = HELI_HI
            elif d <= -0.12:
                c = HELI_LIGHT
            elif d <= 0.5:
                c = HELI_BODY
            else:
                c = HELI_DARK
            clip(xx, yy, c)

    # --- Burbuja de cabina acristalada (frente, a la izquierda) ---
    gx = bx - 9
    gy = body_cy - 2
    grx, gry = 12, 10
    for yy in range(gy - gry, gy + gry + 1):
        for xx in range(gx - grx, gx + grx + 1):
            dx = (xx - gx) / float(grx)
            dy = (yy - gy) / float(gry)
            if dx * dx + dy * dy > 1.0:
                continue
            # Solo la mitad frontal-izquierda es cristal; el resto es morro.
            d = dx * 0.7 + dy * 0.5
            if d <= -0.5:
                c = GLASS_HI
            elif d <= 0.1:
                c = GLASS_BODY
            else:
                c = GLASS_DARK
            clip(xx, yy, c)

    # El tigre va DENTRO de la cabina (asomado), un poco mas pequeno.
    _draw_tiger_head(cell, clip, gx + 1, gy + 1, scale=0.80,
                     phase=phase, step=step, seated=True)

    # --- Patines/skids abajo ---
    skid_y = body_cy + bry + 4
    for xx in range(bx - 16, bx + 16):
        clip(xx, skid_y, METAL_BODY)
        clip(xx, skid_y + 1, METAL_DARK)
    for sx in (bx - 12, bx + 10):          # soportes verticales.
        for yy in range(body_cy + bry - 1, skid_y):
            clip(sx, yy, METAL_BODY)
            clip(sx, yy, METAL_BODY)
    clip(bx - 16, skid_y - 1, METAL_HI)
    clip(bx + 15, skid_y - 1, METAL_HI)

    # --- Mastil + rotor principal arriba (gira a lo largo de los frames) ---
    mast_y = body_cy - bry - 1
    for yy in range(mast_y - 5, mast_y + 1):
        clip(bx, yy, METAL_BODY)
        clip(bx + 1, yy, METAL_DARK)
    hub_y = mast_y - 5
    clip(bx, hub_y, METAL_HI)
    clip(bx + 1, hub_y, METAL_BODY)
    _draw_rotor(clip, bx, hub_y, rotor_phase)

    # --- Fogonazo del disparo (solo air_shoot, frame del muzzle flash) ---
    if phase == "air_shoot" and step == 1:
        mzx = bx - 20
        mzy = body_cy + 6
        for (ddx, ddy, c) in (
            (0, 0, FLASH_HI), (-1, 0, FLASH), (-2, 0, FLASH),
            (-1, -1, FLASH), (-1, 1, FLASH), (-3, 0, FLASH),
            (-2, -1, FLASH), (-2, 1, FLASH),
        ):
            clip(mzx + ddx, mzy + ddy, c)


def _draw_rotor(clip, hx, hy, rotor_phase):
    """Rotor principal: dos aspas cuya inclinacion cambia por frame para leer
    como giro, con una estela translucida. rotor_phase 0..3."""
    # Pendientes (dy por cada dx) para las 4 posiciones del aspa.
    slopes = (0.0, 0.5, 1.0, -0.5)
    s = slopes[rotor_phase % 4]
    span = 30
    for sgn in (-1, 1):               # las dos mitades del aspa.
        for i in range(0, span):
            x = hx + sgn * i
            y = hy + int(round(s * sgn * i * 0.0)) + int(round(s * i)) * sgn * 0
            # Aspa recta inclinada: y depende de la distancia con el signo.
            yy = hy + int(round(s * i)) * sgn
            clip(x, yy, ROTOR)
            if i % 3 == 0:
                clip(x, yy - 1, ROTOR_BLUR)   # estela.
    # Buje central.
    clip(hx, hy, METAL_HI)
    clip(hx + 1, hy, METAL_BODY)
    clip(hx - 1, hy, METAL_BODY)


def _draw_ground_frame(cell, clip, phase, step):
    """Tigre militar de pie en tierra, empunando las bolsas (slam / throw)."""
    F = HELI_FRAME
    cx = F // 2

    lean = 0          # inclinacion del torso.
    arm = 0           # fase del brazo (0=atras, 1=arco, 2=adelante).
    bob = 0
    if phase == "slam":
        # Balanceo para golpe en area: anticipacion -> arco arriba -> impacto.
        lean = (-4, 2, 6, 4)[step]
        arm = (0, 1, 2, 2)[step]
        bob = (0, -1, 1, 2)[step]
    elif phase == "throw":
        # Lanzamiento: carga atras -> suelta -> seguimiento.
        lean = (-3, 3, 5)[step]
        arm = (0, 2, 2)[step]
        bob = (0, 0, 1)[step]

    base_y = F - 12 + bob
    body_cx = cx + lean

    # --- Piernas (uniforme) ---
    for (legx, dx) in ((body_cx - 7, -2), (body_cx + 5, 2)):
        for yy in range(base_y - 18, base_y):
            t = (yy - (base_y - 18)) / 18.0
            lx = legx + int(round(dx * t))
            for xx in range(lx, lx + 5):
                c = MIL_BODY
                if xx == lx:
                    c = MIL_DARK
                elif xx == lx + 4:
                    c = MIL_DARK
                clip(xx, yy, c)
        # Bota.
        for xx in range(legx + int(round(dx)) - 1, legx + int(round(dx)) + 6):
            clip(xx, base_y, MIL_DARK)
            clip(xx, base_y + 1, OUTLINE)

    # --- Torso con uniforme + manchas de camo ---
    trx, try_ = 12, 16
    tcx = body_cx
    tcy = base_y - 26
    for yy in range(tcy - try_, tcy + try_ + 1):
        for xx in range(tcx - trx, tcx + trx + 1):
            dx = (xx - tcx) / float(trx)
            dy = (yy - tcy) / float(try_)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.6 + dy * 0.4
            if d <= -0.4:
                c = MIL_LIGHT
            elif d <= 0.4:
                c = MIL_BODY
            else:
                c = MIL_DARK
            clip(xx, yy, c)
    # Manchas de camuflaje (posiciones fijas = determinista).
    for (mx, my) in ((-5, -8), (4, -2), (-2, 6), (6, 8), (-7, 2), (2, -10)):
        clip(tcx + mx, tcy + my, MIL_CAMO)
        clip(tcx + mx + 1, tcy + my, MIL_CAMO)
        clip(tcx + mx, tcy + my + 1, MIL_CAMO)
    # Cinturon.
    for xx in range(tcx - trx + 2, tcx + trx - 1):
        clip(xx, tcy + try_ - 2, MIL_DARK)
    clip(tcx, tcy + try_ - 2, MIL_STAR)   # hebilla.

    # --- Brazos sosteniendo las bolsas ---
    # Brazo trasero (sostiene una bolsa quieta); brazo delantero swinguea.
    # Posiciones del puno segun 'arm'.
    if phase == "slam":
        swing_pts = (
            (tcx - 16, tcy - 6),   # atras arriba (anticipacion).
            (tcx - 4, tcy - 18),   # arco por encima de la cabeza.
            (tcx + 18, tcy + 6),   # baja al area (impacto).
            (tcx + 16, tcy + 10),  # remate.
        )
        fist = swing_pts[step]
        rest = (tcx + 13, tcy + 8)   # la otra bolsa en reposo al costado.
    else:  # throw
        swing_pts = (
            (tcx - 15, tcy - 8),   # carga atras.
            (tcx + 16, tcy - 12),  # suelta hacia adelante-arriba.
            (tcx + 20, tcy - 4),   # seguimiento.
        )
        fist = swing_pts[step]
        rest = (tcx - 12, tcy + 8)

    # Brazo activo (linea de antebrazo desde el hombro al puno).
    sh = (tcx + (4 if fist[0] >= tcx else -4), tcy - 8)
    _draw_arm(clip, sh, fist)
    # Brazo en reposo.
    sh2 = (tcx - 4 if rest[0] < tcx else tcx + 4, tcy - 6)
    _draw_arm(clip, sh2, rest)

    # Bolsas en los punos (mini-saco $). En 'throw' frame 1-2 la bolsa activa
    # ya salio volando, asi que solo se dibuja la de reposo.
    if phase == "slam":
        _draw_mini_bag(clip, fist[0], fist[1])
        _draw_mini_bag(clip, rest[0], rest[1])
    else:
        if step == 0:
            _draw_mini_bag(clip, fist[0], fist[1])
        _draw_mini_bag(clip, rest[0], rest[1])

    # --- Cabeza del tigre militar (frenton + gorra) encima del torso ---
    head_cy = tcy - try_ - 10
    _draw_tiger_head(cell, clip, tcx, head_cy, scale=1.0,
                     phase=phase, step=step, seated=False)


def _draw_arm(clip, a, b):
    """Antebrazo recto (uniforme) de a=(x,y) hombro a b=(x,y) puno."""
    ax, ay = a
    bx, by = b
    n = max(abs(bx - ax), abs(by - ay), 1)
    for i in range(n + 1):
        t = i / float(n)
        x = int(round(ax + (bx - ax) * t))
        y = int(round(ay + (by - ay) * t))
        for w in range(-1, 2):
            clip(x + w, y, MIL_BODY if w == 0 else MIL_DARK)
    # Guante/puno.
    for ddx in range(-1, 2):
        for ddy in range(-1, 2):
            clip(bx + ddx, by + ddy, MIL_DARK)


def _draw_tiger_head(cell, clip, hx, hy, scale, phase, step, seated):
    """Cabeza del TIGRE MILITAR FRENTON: frente exagerada, rayas, gorra con
    estrella, ojos fieros. Mismo personaje en aire (seated) y en tierra.

    hx, hy = centro aproximado de la cara. scale escala los radios."""
    rx = int(round(14 * scale))
    ry = int(round(12 * scale))
    # La FRENTE es exageradamente alta: la caja de la cabeza se alarga hacia
    # arriba. fh = altura extra de frente.
    fh = int(round(10 * scale))

    # --- Craneo/cara naranja (ovalo) con la frente estirada hacia arriba ---
    top = hy - ry - fh
    for yy in range(top, hy + ry + 1):
        for xx in range(hx - rx, hx + rx + 1):
            dx = (xx - hx) / float(rx)
            # Por encima del centro usamos un radio vertical mayor (frenton).
            if yy < hy:
                dy = (yy - hy) / float(ry + fh)
            else:
                dy = (yy - hy) / float(ry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.5 + dy * 0.4
            if d <= -0.45:
                c = TIGER_LIGHT
            elif d <= 0.45:
                c = TIGER_BODY
            else:
                c = TIGER_DARK
            clip(xx, yy, c)

    # --- Hocico/mejillas claras abajo ---
    muz_y = hy + int(round(4 * scale))
    mrx = int(round(8 * scale))
    mry = int(round(6 * scale))
    for yy in range(muz_y - mry, muz_y + mry + 1):
        for xx in range(hx - mrx, hx + mrx + 1):
            dx = (xx - hx) / float(mrx)
            dy = (yy - muz_y) / float(mry)
            if dx * dx + dy * dy <= 1.0:
                clip(xx, yy, TIGER_BELLY)
    # Nariz + boca.
    clip(hx, muz_y - mry + 1, TIGER_NOSE)
    clip(hx - 1, muz_y - mry + 1, TIGER_NOSE)
    clip(hx + 1, muz_y - mry + 1, TIGER_NOSE)
    for i in range(1, int(round(3 * scale))):
        clip(hx, muz_y - mry + 1 + i, TIGER_STRIPE)
    clip(hx - 2, muz_y + 1, TIGER_STRIPE)
    clip(hx + 2, muz_y + 1, TIGER_STRIPE)

    # --- Rayas negras en la frente/mejillas (posiciones fijas) ---
    stripes = [
        (-rx + 2, top + fh // 2, 3),
        (rx - 3, top + fh // 2, 3),
        (-rx + 4, hy - ry + 2, 4),
        (rx - 5, hy - ry + 2, 4),
        (0, top + 2, 3),
    ]
    sc = scale
    for (sxr, syr, slen) in stripes:
        sx = hx + int(round(sxr))
        sy = int(round(syr))
        for k in range(int(round(slen * sc))):
            clip(sx, sy + k, TIGER_STRIPE)

    # --- Ojos fieros (amarillos con pupila), cejas inclinadas = enojo ---
    eye_dy = hy - int(round(4 * scale))
    eye_dx = int(round(6 * scale))
    look = 0
    if phase == "air_shoot":
        look = (0, -1, 0)[step]       # mira hacia el disparo (abajo-izq).
    for sgn in (-1, 1):
        ex = hx + sgn * eye_dx
        for yy in range(eye_dy - 1, eye_dy + 2):
            for xx in range(ex - 1, ex + 2):
                clip(xx, yy, TIGER_EYE)
        clip(ex + look, eye_dy, TIGER_PUPIL)
        clip(ex + look, eye_dy + 1, TIGER_PUPIL)
        # Ceja inclinada (enojo): raya negra diagonal sobre el ojo.
        clip(hx + sgn * (eye_dx + 1), eye_dy - 2, TIGER_STRIPE)
        clip(hx + sgn * eye_dx, eye_dy - 2, TIGER_STRIPE)
        clip(hx + sgn * (eye_dx - 1), eye_dy - 3, TIGER_STRIPE)

    # --- Orejas (naranja con interior oscuro) a los lados de la frente ---
    for sgn in (-1, 1):
        exx = hx + sgn * (rx - 2)
        eyy = top + fh // 3
        for yy in range(eyy - 3, eyy + 3):
            for xx in range(exx - 2, exx + 3):
                clip(xx, yy, TIGER_BODY)
        clip(exx, eyy, TIGER_DARK)

    # --- Gorra/casco militar sobre la frente (visera + estrella) ---
    cap_y = top + int(round(4 * scale))
    cap_rx = rx + 1
    # Copa de la gorra (banda oliva curvada sobre la frente).
    for yy in range(top - 2, cap_y + 1):
        half = int(round(cap_rx * math.sqrt(max(0.0,
                    1.0 - ((yy - cap_y) / float(cap_y - (top - 2) + 1)) ** 2))))
        for xx in range(hx - half, hx + half + 1):
            dx = (xx - hx) / float(max(1, half))
            if dx < -0.4:
                c = MIL_LIGHT
            elif dx < 0.4:
                c = MIL_BODY
            else:
                c = MIL_DARK
            clip(xx, yy, c)
    # Visera (brim) saliente hacia adelante.
    for i in range(cap_rx + 3):
        clip(hx - i - 1, cap_y + 1, MIL_BRIM)
    clip(hx - cap_rx - 2, cap_y, MIL_BRIM)
    # Banda inferior de la gorra.
    for xx in range(hx - cap_rx, hx + cap_rx + 1):
        clip(xx, cap_y, MIL_DARK)
    # Estrella/insignia dorada al frente de la copa.
    star_y = cap_y - int(round(3 * scale))
    clip(hx, star_y, MIL_STAR)
    clip(hx - 1, star_y, MIL_STAR)
    clip(hx + 1, star_y, MIL_STAR)
    clip(hx, star_y - 1, MIL_STAR)
    clip(hx, star_y + 1, MIL_STAR)

    # --- Cuello del uniforme (solo en tierra; en cabina lo tapa el casco) ---
    if not seated:
        for xx in range(hx - 6, hx + 7):
            clip(xx, hy + ry, MIL_BODY)
            clip(xx, hy + ry + 1, MIL_DARK)


def _draw_mini_bag(clip, cx, cy):
    """Mini-saco $ en el puno del tigre (version pequena de la bolsa)."""
    for yy in range(cy - 4, cy + 5):
        for xx in range(cx - 4, cx + 4):
            dx = (xx - cx) / 4.0
            dy = (yy - cy) / 4.5
            if dx * dx + dy * dy > 1.0:
                continue
            c = BAG_BODY
            if dx + dy < -0.5:
                c = BAG_LIGHT
            elif dx + dy > 0.5:
                c = BAG_DARK
            clip(xx, yy, c)
    # Cuello atado.
    clip(cx - 1, cy - 4, BAG_TIE)
    clip(cx, cy - 4, BAG_TIE)
    clip(cx + 1, cy - 4, BAG_TIE)
    # Glifo $ simplificado.
    clip(cx, cy - 1, BAG_GLYPH)
    clip(cx, cy, BAG_GLYPH)
    clip(cx, cy + 1, BAG_GLYPH)
    clip(cx - 1, cy - 1, BAG_GLYPH)
    clip(cx + 1, cy + 1, BAG_GLYPH)


# ===========================================================================
# BOLSA DE DINERO
# ===========================================================================
def _draw_bag_cell(px, col, row, phase, step):
    """Dibuja UN frame de la bolsa de dinero en su celda de 32px."""
    ox = col * BAG_FRAME
    oy = row * BAG_FRAME
    F = BAG_FRAME
    cell = new_canvas(F, F)
    MARGIN = 2

    def clip(xx, yy, c):
        if MARGIN <= xx < F - MARGIN and MARGIN <= yy < F - MARGIN:
            put(cell, xx, yy, c)

    if phase == "spin":
        _draw_bag_spin(clip, step)
    else:
        _draw_bag_impact(clip, step)

    _quantize_cell(cell, BAG_PIXEL)
    _outline_silhouette(cell, OUTLINE)
    _blit(px, cell, ox, oy)


def _draw_bag_spin(clip, step):
    """Saco de arpillera con glifo $ girando. El 'giro' se simula inclinando el
    saco y moviendo el glifo/nudo entre los 4 frames."""
    F = BAG_FRAME
    cx = F // 2
    cy = F // 2 + 1
    tilt = (-2, 0, 2, 0)[step]        # inclinacion del saco.
    glyph_shift = (-2, 0, 2, 0)[step]  # el $ se corre = sensacion de rotacion.
    # Mas angosto en los frames inclinados (como visto de canto).
    rx = (8, 9, 8, 9)[step]
    ry = 10

    # Cuerpo del saco (abultado abajo, cuello arriba).
    for yy in range(cy - ry, cy + ry + 1):
        t = (yy - cy) / float(ry)
        # ancho crece hacia abajo (forma de saco).
        wfac = 0.55 + 0.45 * (t + 1) / 2.0
        half = int(round(rx * wfac))
        off = int(round(tilt * (1.0 - (t + 1) / 2.0)))
        for xx in range(cx - half + off, cx + half + off + 1):
            dx = (xx - (cx + off)) / float(max(1, half))
            d = dx * 0.7 + t * 0.4
            if d <= -0.45:
                c = BAG_HI
            elif d <= -0.05:
                c = BAG_LIGHT
            elif d <= 0.5:
                c = BAG_BODY
            else:
                c = BAG_DARK
            clip(xx, yy, c)
    # Cuello atado con cuerda (arriba).
    neck_y = cy - ry
    for xx in range(cx - 3 + tilt, cx + 4 + tilt):
        clip(xx, neck_y, BAG_TIE)
        clip(xx, neck_y + 1, BAG_TIE)
    # Pliegues de la boca del saco por encima del nudo.
    clip(cx - 2 + tilt, neck_y - 1, BAG_LIGHT)
    clip(cx + 1 + tilt, neck_y - 1, BAG_DARK)
    clip(cx + tilt, neck_y - 2, BAG_BODY)

    # Glifo "$" grande y oscuro al frente (se desplaza = rotacion).
    gx = cx + glyph_shift
    gy = cy + 1
    _draw_dollar(clip, gx, gy)


def _draw_dollar(clip, gx, gy):
    """Glifo $ chunky (barra vertical + dos curvas tipo S)."""
    for yy in range(gy - 4, gy + 5):
        clip(gx, yy, BAG_GLYPH)          # barra vertical.
    # S superior.
    for xx in range(gx - 2, gx + 2):
        clip(xx, gy - 3, BAG_GLYPH)
    clip(gx - 2, gy - 2, BAG_GLYPH)
    # S media.
    for xx in range(gx - 2, gx + 3):
        clip(xx, gy, BAG_GLYPH)
    # S inferior.
    clip(gx + 2, gy + 1, BAG_GLYPH)
    for xx in range(gx - 2, gx + 2):
        clip(xx, gy + 3, BAG_GLYPH)


def _draw_bag_impact(clip, step):
    """Reventon de la bolsa al impactar: el saco se abre y saltan monedas.
    3 frames: grieta -> estallido -> monedas dispersas."""
    F = BAG_FRAME
    cx = F // 2
    cy = F // 2 + 2
    lcg = Lcg(90210 + step)           # ruido determinista para las monedas.

    if step == 0:
        # Saco agrietado (aun entero, con una fisura).
        ry, rx = 10, 9
        for yy in range(cy - ry, cy + ry + 1):
            t = (yy - cy) / float(ry)
            half = int(round(rx * (0.6 + 0.4 * (t + 1) / 2.0)))
            for xx in range(cx - half, cx + half + 1):
                dx = (xx - cx) / float(max(1, half))
                d = dx * 0.7 + t * 0.4
                c = BAG_BODY if d <= 0.4 else BAG_DARK
                if d <= -0.4:
                    c = BAG_LIGHT
                clip(xx, yy, c)
        # Fisura.
        for yy in range(cy - 4, cy + 4):
            clip(cx + (yy % 2), yy, BAG_GLYPH)
        _draw_dollar(clip, cx, cy)
        # Unas monedas asomando arriba.
        for (mx, my) in ((-3, -ry - 1), (2, -ry - 1), (0, -ry)):
            _draw_coin(clip, cx + mx, cy + my)
    elif step == 1:
        # Estallido: pedazos de tela + monedas saliendo en abanico.
        for (mx, my) in ((-7, -6), (-3, -9), (2, -10), (6, -7),
                         (8, -2), (-8, -1), (5, 3), (-5, 3)):
            _draw_coin(clip, cx + mx, cy + my)
        # Restos de arpillera en el centro.
        for yy in range(cy - 2, cy + 5):
            for xx in range(cx - 4, cx + 4):
                if (xx + yy) % 2 == 0:
                    clip(xx, yy, BAG_DARK)
                else:
                    clip(xx, yy, BAG_BODY)
    else:
        # Monedas dispersas cayendo (mas separadas, ya sin saco).
        n = 10
        for _ in range(n):
            mx = int(lcg.frac() * 22) - 11
            my = int(lcg.frac() * 20) - 8
            _draw_coin(clip, cx + mx, cy + my)


def _draw_coin(clip, cx, cy):
    """Moneda dorada chunky de ~3px."""
    clip(cx, cy, COIN)
    clip(cx - 1, cy, COIN_DARK)
    clip(cx + 1, cy, COIN_DARK)
    clip(cx, cy - 1, COIN_HI)
    clip(cx, cy + 1, COIN_DARK)


# ===========================================================================
# UTILIDADES COMUNES (copiadas del estilo de make_bombombun_sprite.py)
# ===========================================================================
def _quantize_cell(cell, block):
    """Reduce la resolucion logica de la celda a bloques block x block = pixel
    art chunky. Toma el color del pixel superior-izquierdo de cada bloque y lo
    aplica a todo el bloque. Idempotente y 100% determinista. Si block <= 1 no
    hace nada. El lado de la celda debe ser multiplo de block."""
    if block <= 1:
        return
    h = len(cell)
    w = len(cell[0])
    for by in range(0, h, block):
        for bx in range(0, w, block):
            anchor = cell[by][bx]
            for yy in range(by, min(by + block, h)):
                row = cell[yy]
                for xx in range(bx, min(bx + block, w)):
                    row[xx] = anchor


def _blit(dst, src, ox, oy):
    """Vuelca un sub-canvas src en dst a partir de (ox, oy), solo pixeles opacos."""
    for y in range(len(src)):
        for x in range(len(src[0])):
            if src[y][x][3] != 0:
                dst[oy + y][ox + x] = src[y][x]


def _outline_silhouette(cell, outline):
    """Pinta de contorno los pixeles vacios que tocan la silueta (borde duro).
    Opera sobre una sola celda para que el contorno no 'sangre' hacia frames
    vecinos de la hoja."""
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
