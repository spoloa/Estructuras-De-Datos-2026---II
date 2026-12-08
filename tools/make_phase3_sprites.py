#!/usr/bin/env python3
"""Genera las hojas de sprites (sprite sheets) de la FASE 3 del jefe como PNG
RGBA de 8 bits, con calidad de arte fino tipo tanqueta (animations/Esirf/
tanqueta.png) y SEPARADAS en TRES hojas independientes:

  animations/Esirf/helicoptero.png  -> SOLO el helicoptero de combate.
  animations/Esirf/tigre_militar.png -> el TIGRE MILITAR FRENTON como entidad
                                        aparte (de pie, atacando con bolsas).
  animations/Esirf/bolsa_dinero.png  -> el saco de dinero mejorado (proyectil).

Pixel art NITIDO: todo se dibuja sobre una rejilla de pixeles enteros, SIN
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria estandar
(zlib + struct + math + os). Es totalmente reproducible: cualquier "ruido" sale
de un LCG propio con seed fijo, de modo que ejecutar el script dos veces produce
PNG byte-a-byte identicos.

CLAVE DE CALIDAD: el look "chunky" (bloques planos gigantes) del generador
anterior venia de _quantize_cell con bloque 2. Aqui la cuantizacion se deja en
bloque 1 (PIXEL=1), es decir NO se cuantiza: el detalle fino sobrevive. Las
celdas internas son generosas (helicoptero y tigre a 128px por frame, como la
tanqueta; bolsa a 56px) y se usa una paleta rica con bandas de luz, cuerpo,
sombra y realce. El contorno se anade POR CELDA con _outline_silhouette y cada
celda deja 2px de margen, asi no hay sangrado entre frames vecinos.

El estilo de utilidades (new_canvas / put / Lcg / _blit / _outline_silhouette /
_quantize_cell / _write_png) se copia de tools/make_bombombun_sprite.py para que
la fase 3 combine con el arte del jefe.

------------------------------------------------------------------------------
PERSONAJES
------------------------------------------------------------------------------
Helicoptero de combate:
  Burbuja de cabina acristalada al frente (con reflejos de cristal), fuselaje
  oliva militar con panza, botalon/cola trasera con aleta y rotor de cola,
  patines/skids abajo, mastil + ROTOR principal que gira (dos aspas con estela
  translucida). Ya NO lleva al tigre dentro: el tigre es su propia hoja.

Tigre militar frenton (entidad aparte):
  Pelaje NARANJA con RAYAS NEGRAS, una FRENTE EXAGERADAMENTE GRANDE (frenton),
  gorra/casco militar verde oliva con visera y una estrella dorada, uniforme
  oliva con camuflaje, cuello, hocico claro, nariz, ojos fieros amarillos y
  cejas de enojo. De pie empuna BOLSAS DE DINERO: balancea una para golpear en
  area (slam) y lanza la otra (throw); tambien idle y run.

Bolsa de dinero:
  Un SACO de arpillera (burlap) color tostado, atado en el cuello con una cuerda
  oscura, con pliegues y un GLIFO "$" negro bien marcado al frente. Proyectil
  que gira en el aire (spin) y revienta en monedas al impactar (impact).

------------------------------------------------------------------------------
LAYOUT DE LAS HOJAS (lo lee FEAT-002 para armar las regiones Rect2)
------------------------------------------------------------------------------
Todas las hojas son rejillas regulares: todos los frames son cuadrados y del
MISMO tamano dentro de cada hoja. El orden es fila por fila, de izquierda a
derecha. Las filas cortas se rellenan con celdas TRANSPARENTES (no son frames).
La region del frame (col, fila) es:
    Rect2(col * FRAME, fila * FRAME, FRAME, FRAME)

animations/Esirf/helicoptero.png
  FRAME = 128 px, 4 columnas x 4 filas  ->  imagen 512 x 512.
    Fila 0 "fly"     : 4 frames (cols 0..3)  rotor girando + leve wobble.
    Fila 1 "descend" : 4 frames (cols 0..3)  desciende/aterriza (baja y el
                       rotor sigue girando mas lento).
    Fila 2 "shoot"   : 4 frames (cols 0..3)  apunta -> FOGONAZO -> retroceso
                       -> recupera, con el canon apuntando al piso.
    Fila 3 "ascend"  : 4 frames (cols 0..3)  reasciende (descend invertido).
  Orden de animaciones por indice de frame global (fila*4 + col):
    fly     -> 0,1,2,3
    descend -> 4,5,6,7
    shoot   -> 8,9,10,11
    ascend  -> 12,13,14,15

animations/Esirf/tigre_militar.png
  FRAME = 128 px, 4 columnas x 4 filas  ->  imagen 512 x 512.
    Fila 0 "idle" : 4 frames (cols 0..3)  respiracion/leve bamboleo de pie.
    Fila 1 "run"  : 4 frames (cols 0..3)  trote al moverse por el piso.
    Fila 2 "slam" : 4 frames (cols 0..3)  balanceo de la bolsa para golpe en
                    area (anticipacion -> arco arriba -> impacto -> remate).
    Fila 3 "throw": 4 frames (cols 0..3)  lanza la otra bolsa (carga -> suelta
                    -> seguimiento -> recupera).
  Orden de animaciones por indice de frame global (fila*4 + col):
    idle  -> 0,1,2,3
    run   -> 4,5,6,7
    slam  -> 8,9,10,11
    throw -> 12,13,14,15

animations/Esirf/bolsa_dinero.png
  FRAME = 56 px, 4 columnas x 2 filas  ->  imagen 224 x 112.
    Fila 0 "spin"  : 4 frames (cols 0..3)  el saco "$" rotando (proyectil).
    Fila 1 "impact": 3 frames (cols 0..2)  grieta -> estallido -> monedas; la
                     col 3 queda TRANSPARENTE (relleno de rejilla).
  Orden de animaciones por indice de frame global (fila*4 + col):
    spin   -> 0,1,2,3
    impact -> 4,5,6           (el frame 7 esta vacio a proposito).

------------------------------------------------------------------------------
DISPARO AIRE-TIERRA
------------------------------------------------------------------------------
El proyectil del disparo aereo NO lleva hoja propia: el fogonazo va en la fila
"shoot" del helicoptero y el proyectil en si lo dibuja el codigo (un
EnemyBullet / _draw simple), para limitar la cantidad de sprites. Documentado
aqui para FEAT-002.

Uso: python3 tools/make_phase3_sprites.py
"""
import math
import os
import struct
import zlib

TRANSPARENT = (0, 0, 0, 0)

# --- Layout de la hoja del helicoptero (celda generosa como la tanqueta) ---
HELI_FRAME = 128
HELI_COLS = 4
HELI_ROWS = 4
# Bloque de cuantizacion = 1: NO se cuantiza (pixel art fino, nada de bloques
# gruesos). Se conserva el parametro por compatibilidad con _quantize_cell.
HELI_PIXEL = 1

# --- Layout de la hoja del tigre militar ---
TIGER_FRAME = 128
TIGER_COLS = 4
TIGER_ROWS = 4
TIGER_PIXEL = 1

# --- Layout de la hoja de la bolsa de dinero (subida de 32 a 56 por detalle) ---
BAG_FRAME = 56
BAG_COLS = 4
BAG_ROWS = 2
BAG_PIXEL = 1

# Margen perimetral (px) que debe quedar 100% transparente en cada celda para
# que no haya sangrado entre frames vecinos (lo verifica FEAT-001).
MARGIN = 2
# El CONTENIDO se dibuja con un inset mayor (CONTENT_INSET) para que el contorno
# que se anade despues (1px alrededor de la silueta) caiga DENTRO del margen y
# el borde perimetral de MARGIN px siga totalmente transparente.
CONTENT_INSET = MARGIN + 1

# ---------------------------------------------------------------------------
# Paleta (RGBA 0-255). Sin medios tonos en el borde: pixel art nitido, bandas
# duras de sombra (sin antialiasing). Ampliada respecto al generador anterior
# para ganar volumen (mas tonos de cada material).
# ---------------------------------------------------------------------------
OUTLINE = (22, 16, 20, 255)            # contorno oscuro de toda la silueta.

# Casco del helicoptero (metal oliva militar). 5 tonos para volumen.
HELI_DARK = (38, 50, 34, 255)          # sombra profunda del fuselaje.
HELI_SHADE = (56, 70, 46, 255)         # sombra media.
HELI_BODY = (82, 98, 64, 255)          # verde oliva base.
HELI_LIGHT = (120, 138, 92, 255)       # cara iluminada.
HELI_HI = (170, 188, 134, 255)         # realce superior.
HELI_SPEC = (212, 226, 176, 255)       # brillo especular puntual.

# Cristal de la cabina (4 tonos + reflejo).
GLASS_DARK = (40, 86, 112, 255)
GLASS_BODY = (86, 150, 182, 255)
GLASS_LIGHT = (150, 204, 226, 255)
GLASS_HI = (212, 240, 250, 255)
GLASS_SPEC = (246, 252, 255, 255)      # reflejo mas intenso del cristal.

# Rotor / mastil / patines (metal gris).
METAL_DARK = (46, 46, 54, 255)
METAL_BODY = (92, 94, 106, 255)
METAL_LIGHT = (140, 142, 156, 255)
METAL_HI = (190, 192, 204, 255)
ROTOR = (34, 34, 42, 255)              # aspa del rotor (gris muy oscuro).
ROTOR_BLUR = (120, 122, 134, 150)      # estela translucida del aspa al girar.

# Tigre naranja con rayas negras (6 tonos).
TIGER_DARK = (176, 78, 14, 255)        # sombra profunda del pelaje.
TIGER_SHADE = (208, 108, 24, 255)      # sombra media.
TIGER_BODY = (238, 140, 36, 255)       # naranja base.
TIGER_LIGHT = (250, 176, 78, 255)      # pelaje iluminado.
TIGER_HI = (255, 206, 128, 255)        # realce de pelaje.
TIGER_BELLY = (250, 232, 198, 255)     # hocico/zona clara.
TIGER_BELLY_SH = (222, 196, 152, 255)  # sombra del hocico.
TIGER_STRIPE = (34, 24, 22, 255)       # rayas negras.
TIGER_NOSE = (150, 60, 50, 255)        # nariz.
TIGER_NOSE_HI = (192, 104, 92, 255)    # brillo de la nariz.
TIGER_EYE = (252, 232, 128, 255)       # ojo fiero amarillo.
TIGER_EYE_SH = (214, 180, 70, 255)     # sombra del ojo.
TIGER_PUPIL = (22, 16, 16, 255)
TIGER_FANG = (248, 244, 230, 255)      # colmillo.

# Uniforme / gorra militar (verde oliva + camo).
MIL_DARK = (40, 52, 30, 255)
MIL_SHADE = (58, 72, 42, 255)
MIL_BODY = (84, 100, 58, 255)
MIL_LIGHT = (122, 140, 84, 255)
MIL_HI = (156, 172, 110, 255)
MIL_CAMO = (60, 74, 42, 255)           # manchas de camuflaje oscuras.
MIL_CAMO2 = (104, 118, 72, 255)        # manchas de camuflaje claras.
MIL_STAR = (240, 216, 100, 255)        # estrella/insignia dorada.
MIL_STAR_HI = (255, 244, 180, 255)
MIL_BRIM = (34, 44, 26, 255)           # visera de la gorra.
SKIN_DARK = (182, 120, 70, 255)        # manos/antebrazo (piel, por si acaso).

# Bolsa de dinero (saco de arpillera).
BAG_DARK = (138, 98, 48, 255)          # sombra profunda de la tela.
BAG_SHADE = (168, 126, 66, 255)        # sombra media.
BAG_BODY = (200, 158, 90, 255)         # tostado base.
BAG_LIGHT = (228, 194, 130, 255)       # cara iluminada.
BAG_HI = (246, 224, 170, 255)          # realce del saco.
BAG_TIE = (92, 62, 32, 255)            # cuerda del cuello.
BAG_TIE_HI = (140, 100, 56, 255)
BAG_GLYPH = (46, 38, 26, 255)          # glifo "$" oscuro.
BAG_GLYPH_HI = (236, 214, 120, 255)    # brillo dorado del "$".
COIN = (248, 212, 78, 255)             # moneda dorada del reventon.
COIN_DARK = (196, 150, 30, 255)
COIN_HI = (255, 246, 190, 255)
FLASH = (255, 236, 150, 255)           # fogonazo del disparo.
FLASH_HI = (255, 255, 240, 255)
FLASH_CORE = (255, 210, 110, 255)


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

    # --- Hoja 1: helicoptero ---
    heli_w = HELI_COLS * HELI_FRAME
    heli_h = HELI_ROWS * HELI_FRAME
    heli = new_canvas(heli_w, heli_h)
    for col in range(4):
        _draw_heli_cell(heli, col, 0, phase="fly", step=col)
    for col in range(4):
        _draw_heli_cell(heli, col, 1, phase="descend", step=col)
    for col in range(4):
        _draw_heli_cell(heli, col, 2, phase="shoot", step=col)
    for col in range(4):
        _draw_heli_cell(heli, col, 3, phase="ascend", step=col)
    heli_path = os.path.join(out_dir, "helicoptero.png")
    _write_png(heli_path, heli)
    print("helicoptero.png -> {}x{} ({} cols x {} filas de {}px)".format(
        heli_w, heli_h, HELI_COLS, HELI_ROWS, HELI_FRAME))

    # --- Hoja 2: tigre militar frenton ---
    tig_w = TIGER_COLS * TIGER_FRAME
    tig_h = TIGER_ROWS * TIGER_FRAME
    tig = new_canvas(tig_w, tig_h)
    for col in range(4):
        _draw_tiger_cell(tig, col, 0, phase="idle", step=col)
    for col in range(4):
        _draw_tiger_cell(tig, col, 1, phase="run", step=col)
    for col in range(4):
        _draw_tiger_cell(tig, col, 2, phase="slam", step=col)
    for col in range(4):
        _draw_tiger_cell(tig, col, 3, phase="throw", step=col)
    tig_path = os.path.join(out_dir, "tigre_militar.png")
    _write_png(tig_path, tig)
    print("tigre_militar.png -> {}x{} ({} cols x {} filas de {}px)".format(
        tig_w, tig_h, TIGER_COLS, TIGER_ROWS, TIGER_FRAME))

    # --- Hoja 3: bolsa de dinero ---
    bag_w = BAG_COLS * BAG_FRAME
    bag_h = BAG_ROWS * BAG_FRAME
    bag = new_canvas(bag_w, bag_h)
    for col in range(4):
        _draw_bag_cell(bag, col, 0, phase="spin", step=col)
    for col in range(3):
        _draw_bag_cell(bag, col, 1, phase="impact", step=col)
    bag_path = os.path.join(out_dir, "bolsa_dinero.png")
    _write_png(bag_path, bag)
    print("bolsa_dinero.png -> {}x{} ({} cols x {} filas de {}px)".format(
        bag_w, bag_h, BAG_COLS, BAG_ROWS, BAG_FRAME))


# ===========================================================================
# HELICOPTERO (hoja 1)
# ===========================================================================
def _draw_heli_cell(px, col, row, phase, step):
    """Dibuja UN frame del helicoptero dentro de su celda de 128px.

    Se pinta en un sub-canvas local de HELI_FRAME x HELI_FRAME, se le anade el
    contorno POR CELDA (no sangra a vecinas) y se vuelca en la hoja. No se
    cuantiza (HELI_PIXEL=1) para conservar el detalle fino.
    """
    ox = col * HELI_FRAME
    oy = row * HELI_FRAME
    F = HELI_FRAME
    cell = new_canvas(F, F)

    def clip(xx, yy, c):
        """Pinta dejando CONTENT_INSET px libres en los 4 bordes, de modo que el
        contorno posterior caiga dentro del margen y no sangre a la vecina."""
        if CONTENT_INSET <= xx < F - CONTENT_INSET and \
           CONTENT_INSET <= yy < F - CONTENT_INSET:
            put(cell, xx, yy, c)

    _draw_helicopter(cell, clip, phase, step)

    _quantize_cell(cell, HELI_PIXEL)
    _outline_silhouette(cell, OUTLINE)
    _blit(px, cell, ox, oy)


def _draw_helicopter(cell, clip, phase, step):
    """Helicoptero de combate (sin tigre). Fuselaje oliva, cabina de cristal,
    cola con aleta, patines, mastil y rotor girando. El movimiento depende de
    la fase (fly / descend / shoot / ascend) y es determinista."""
    F = HELI_FRAME
    cx = F // 2

    wobble = 0
    body_y = 0
    rotor_phase = 0
    if phase == "fly":
        wobble = (-2, 0, 2, 0)[step]
        body_y = (0, 2, 0, 2)[step]
        rotor_phase = step
    elif phase == "descend":
        body_y = (-8, 0, 8, 16)[step]     # baja progresivamente.
        wobble = (0, -1, 1, 0)[step]
        rotor_phase = (0, 2, 1, 3)[step]
    elif phase == "ascend":
        body_y = (16, 8, 0, -8)[step]     # sube (descend invertido).
        wobble = (0, 1, -1, 0)[step]
        rotor_phase = (3, 1, 2, 0)[step]
    elif phase == "shoot":
        # Mantiene vuelo bajo y retrocede al disparar.
        wobble = (0, 0, 2, 1)[step]       # recoil lateral en el fogonazo.
        body_y = (0, -1, 2, 0)[step]
        rotor_phase = (0, 1, 2, 3)[step]

    bx = cx + wobble
    body_cy = F // 2 + 4 + body_y

    # Escala general (la celda es 128, el dibujo anterior era a 96): radios ~x1.4
    # --- Botalon/cola trasera (va a la derecha) ---
    tail_y = body_cy - 6
    for i in range(26):
        tx = bx + 24 + i
        tw = 6 - i // 7
        for yy in range(tail_y - tw, tail_y + tw + 1):
            if yy <= tail_y - tw + 1:
                c = HELI_HI
            elif yy <= tail_y:
                c = HELI_BODY
            else:
                c = HELI_SHADE
            clip(tx, yy, c)
    # Aleta vertical + rotor de cola al final del botalon.
    fin_x = bx + 24 + 25
    for yy in range(tail_y - 14, tail_y + 3):
        clip(fin_x, yy, HELI_SHADE)
        clip(fin_x + 1, yy, HELI_BODY)
        clip(fin_x + 2, yy, HELI_LIGHT)
    for yy in range(tail_y - 10, tail_y - 2):
        clip(fin_x + 3, yy, METAL_BODY)   # buje del rotor de cola.
    clip(fin_x + 4, tail_y - 7, METAL_HI)

    # --- Fuselaje principal (ovalo con panza) ---
    brx, bry = 28, 20
    for yy in range(body_cy - bry, body_cy + bry + 1):
        for xx in range(bx - brx, bx + brx + 1):
            dx = (xx - bx) / float(brx)
            dy = (yy - body_cy) / float(bry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.45 + dy * 0.82
            if d <= -0.6:
                c = HELI_HI
            elif d <= -0.28:
                c = HELI_LIGHT
            elif d <= 0.25:
                c = HELI_BODY
            elif d <= 0.6:
                c = HELI_SHADE
            else:
                c = HELI_DARK
            clip(xx, yy, c)
    # Brillo especular sobre el lomo del fuselaje.
    for ddx in range(-4, 5):
        clip(bx + ddx, body_cy - bry + 3, HELI_SPEC)
    # Linea de panel (detalle) en el costado.
    for ddx in range(-14, 15):
        clip(bx + ddx, body_cy + 4, HELI_SHADE)

    # --- Burbuja de cabina acristalada (frente, a la izquierda) ---
    gx = bx - 13
    gy = body_cy - 3
    grx, gry = 17, 14
    for yy in range(gy - gry, gy + gry + 1):
        for xx in range(gx - grx, gx + grx + 1):
            dx = (xx - gx) / float(grx)
            dy = (yy - gy) / float(gry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.7 + dy * 0.5
            if d <= -0.55:
                c = GLASS_HI
            elif d <= -0.15:
                c = GLASS_LIGHT
            elif d <= 0.35:
                c = GLASS_BODY
            else:
                c = GLASS_DARK
            clip(xx, yy, c)
    # Reflejos diagonales del cristal (dos rayas claras).
    for i in range(10):
        clip(gx - 8 + i, gy - 8 + i, GLASS_SPEC)
    for i in range(6):
        clip(gx - 2 + i, gy - 1 + i, GLASS_HI)
    # Marco del cristal (separa cabina del morro).
    for yy in range(gy - gry + 2, gy + gry - 1):
        clip(gx + grx - 1, yy, HELI_DARK)

    # --- Morro/canon bajo la cabina (apunta hacia abajo-izquierda) ---
    nose_x = bx - brx + 2
    nose_y = body_cy + 8
    for i in range(10):
        clip(nose_x - i, nose_y + i // 2, METAL_BODY)
        clip(nose_x - i, nose_y + i // 2 + 1, METAL_DARK)
    clip(nose_x - 9, nose_y + 5, METAL_HI)

    # --- Patines/skids abajo ---
    skid_y = body_cy + bry + 6
    for xx in range(bx - 22, bx + 22):
        clip(xx, skid_y, METAL_BODY)
        clip(xx, skid_y + 1, METAL_DARK)
    clip(bx - 22, skid_y, METAL_HI)
    clip(bx + 21, skid_y, METAL_HI)
    for sx in (bx - 16, bx + 14):          # soportes verticales.
        for yy in range(body_cy + bry - 1, skid_y):
            clip(sx, yy, METAL_BODY)
            clip(sx + 1, yy, METAL_DARK)
    # Puntas curvas de los patines.
    clip(bx - 24, skid_y - 1, METAL_BODY)
    clip(bx - 25, skid_y - 2, METAL_DARK)
    clip(bx + 23, skid_y - 1, METAL_BODY)
    clip(bx + 24, skid_y - 2, METAL_DARK)

    # --- Mastil + rotor principal arriba (gira a lo largo de los frames) ---
    mast_y = body_cy - bry - 2
    for yy in range(mast_y - 7, mast_y + 1):
        clip(bx, yy, METAL_BODY)
        clip(bx + 1, yy, METAL_DARK)
        clip(bx - 1, yy, METAL_LIGHT)
    hub_y = mast_y - 7
    _draw_rotor(clip, bx, hub_y, rotor_phase)

    # --- Fogonazo del disparo (solo shoot, en el frame del muzzle flash) ---
    if phase == "shoot" and step == 1:
        mzx = nose_x - 9
        mzy = nose_y + 6
        _draw_flash(clip, mzx, mzy)


def _draw_rotor(clip, hx, hy, rotor_phase):
    """Rotor principal: dos aspas cuya inclinacion cambia por frame para leer
    como giro, con una estela translucida. rotor_phase 0..3."""
    slopes = (0.0, 0.42, 0.9, -0.42)   # pendiente (dy/dx) por posicion.
    s = slopes[rotor_phase % 4]
    span = 42
    for sgn in (-1, 1):                 # las dos mitades del aspa.
        for i in range(0, span):
            x = hx + sgn * i
            yy = hy + int(round(s * i)) * sgn
            clip(x, yy, ROTOR)
            clip(x, yy + 1, ROTOR)      # aspa de 2px de grosor.
            if i % 3 == 0:
                clip(x, yy - 1, ROTOR_BLUR)   # estela translucida.
    # Buje central metalico.
    for ddx in range(-2, 3):
        clip(hx + ddx, hy, METAL_BODY)
    clip(hx, hy - 1, METAL_HI)
    clip(hx - 1, hy, METAL_LIGHT)


def _draw_flash(clip, mzx, mzy):
    """Fogonazo radial del disparo (estrella corta de destello)."""
    clip(mzx, mzy, FLASH_HI)
    for (ddx, ddy) in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1)):
        clip(mzx + ddx, mzy + ddy, FLASH_CORE)
    for (ddx, ddy) in ((-3, 0), (-2, -1), (-2, 1), (-4, 0), (2, 0), (0, 2),
                       (0, -2), (-3, -1)):
        clip(mzx + ddx, mzy + ddy, FLASH)


# ===========================================================================
# TIGRE MILITAR FRENTON (hoja 2)
# ===========================================================================
def _draw_tiger_cell(px, col, row, phase, step):
    """Dibuja UN frame del tigre militar de pie dentro de su celda de 128px."""
    ox = col * TIGER_FRAME
    oy = row * TIGER_FRAME
    F = TIGER_FRAME
    cell = new_canvas(F, F)

    def clip(xx, yy, c):
        if CONTENT_INSET <= xx < F - CONTENT_INSET and \
           CONTENT_INSET <= yy < F - CONTENT_INSET:
            put(cell, xx, yy, c)

    _draw_tiger_body(cell, clip, phase, step)

    _quantize_cell(cell, TIGER_PIXEL)
    _outline_silhouette(cell, OUTLINE)
    _blit(px, cell, ox, oy)


def _draw_tiger_body(cell, clip, phase, step):
    """Tigre militar frenton de pie en tierra, empunando las bolsas.

    Movimiento por fase (determinista):
      idle  -> respiracion y bamboleo suave.
      run   -> trote: piernas alternan, torso sube y baja.
      slam  -> balanceo de bolsa para golpe en area.
      throw -> lanzamiento de la otra bolsa.
    """
    F = TIGER_FRAME
    cx = F // 2

    lean = 0          # inclinacion del torso (desfase horizontal).
    bob = 0           # desplazamiento vertical del cuerpo.
    stride = 0        # separacion de piernas en el trote.
    squash = 1.0
    if phase == "idle":
        bob = (0, -1, 0, 1)[step]
        squash = (1.0, 1.02, 1.0, 0.98)[step]
    elif phase == "run":
        lean = (-2, -1, -2, -1)[step]   # inclinado hacia adelante.
        bob = (0, -3, 0, -3)[step]      # rebote del trote.
        stride = (8, 0, -8, 0)[step]    # piernas alternan.
    elif phase == "slam":
        lean = (-5, 2, 7, 5)[step]
        bob = (0, -2, 2, 3)[step]
    elif phase == "throw":
        lean = (-4, 3, 6, 2)[step]
        bob = (0, 0, 1, 0)[step]

    base_y = F - 16 + bob
    body_cx = cx + lean

    # --- Piernas (uniforme) ---
    if phase == "run":
        leg_cfg = ((body_cx - 9 - stride // 2, -3),
                   (body_cx + 7 + stride // 2, 3))
    else:
        leg_cfg = ((body_cx - 10, -3), (body_cx + 8, 3))
    for (legx, dx) in leg_cfg:
        for yy in range(base_y - 26, base_y):
            t = (yy - (base_y - 26)) / 26.0
            lx = legx + int(round(dx * t))
            for xx in range(lx, lx + 8):
                rel = (xx - lx) / 7.0
                if rel < 0.18:
                    c = MIL_DARK
                elif rel < 0.4:
                    c = MIL_SHADE
                elif rel < 0.72:
                    c = MIL_BODY
                else:
                    c = MIL_LIGHT
                clip(xx, yy, c)
        # Bota militar negra.
        for xx in range(legx + int(round(dx)) - 2, legx + int(round(dx)) + 9):
            clip(xx, base_y, MIL_DARK)
            clip(xx, base_y + 1, MIL_DARK)
            clip(xx, base_y + 2, OUTLINE)
        clip(legx + int(round(dx)) - 2, base_y, METAL_DARK)

    # --- Torso con uniforme + manchas de camo ---
    trx, try_ = 18, 24
    tcx = body_cx
    tcy = base_y - 38
    for yy in range(tcy - try_, tcy + try_ + 1):
        for xx in range(tcx - trx, tcx + trx + 1):
            dx = (xx - tcx) / float(trx)
            dy = (yy - tcy) / float(try_)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.6 + dy * 0.35
            if d <= -0.5:
                c = MIL_HI
            elif d <= -0.15:
                c = MIL_LIGHT
            elif d <= 0.35:
                c = MIL_BODY
            elif d <= 0.6:
                c = MIL_SHADE
            else:
                c = MIL_DARK
            clip(xx, yy, c)
    # Manchas de camuflaje (posiciones fijas = determinista).
    camo = ((-8, -12, MIL_CAMO), (6, -4, MIL_CAMO2), (-3, 8, MIL_CAMO),
            (9, 12, MIL_CAMO), (-11, 3, MIL_CAMO2), (3, -15, MIL_CAMO),
            (11, -8, MIL_CAMO), (-6, 15, MIL_CAMO2))
    for (mx, my, cc) in camo:
        for (ax, ay) in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 0)):
            clip(tcx + mx + ax, tcy + my + ay, cc)
    # Cinturon + hebilla estrella.
    for xx in range(tcx - trx + 3, tcx + trx - 2):
        clip(xx, tcy + try_ - 3, MIL_DARK)
        clip(xx, tcy + try_ - 2, MIL_SHADE)
    _draw_star(clip, tcx, tcy + try_ - 3, MIL_STAR, MIL_STAR_HI, 2)
    # Bandolera cruzada (detalle militar).
    for i in range(34):
        bxp = tcx - trx + 2 + i
        byp = tcy - try_ + 4 + int(round(i * 0.9))
        clip(bxp, byp, MIL_DARK)
        clip(bxp, byp + 1, MIL_SHADE)

    # --- Brazos sosteniendo las bolsas ---
    sh_l = (tcx - trx + 4, tcy - 10)   # hombro izquierdo.
    sh_r = (tcx + trx - 4, tcy - 10)   # hombro derecho.
    if phase == "slam":
        swing = ((tcx - 22, tcy - 14), (tcx - 6, tcy - 30),
                 (tcx + 26, tcy + 6), (tcx + 22, tcy + 14))
        fist = swing[step]
        rest = (tcx + 18, tcy + 12)
        _draw_arm(clip, sh_r, fist)
        _draw_arm(clip, sh_l, rest)
        _draw_hand_bag(clip, fist, scale=1.0)
        _draw_hand_bag(clip, rest, scale=0.9)
    elif phase == "throw":
        swing = ((tcx - 20, tcy - 12), (tcx + 22, tcy - 18),
                 (tcx + 28, tcy - 6), (tcx + 10, tcy - 2))
        fist = swing[step]
        rest = (tcx - 16, tcy + 12)
        _draw_arm(clip, sh_r, fist)
        _draw_arm(clip, sh_l, rest)
        # La bolsa activa solo en el frame de carga; luego "ya salio volando".
        if step == 0:
            _draw_hand_bag(clip, fist, scale=1.0)
        _draw_hand_bag(clip, rest, scale=0.9)
    else:  # idle / run: brazos a los costados con una bolsa en reposo.
        if phase == "run":
            swing_r = ((tcx + 14, tcy + 2), (tcx + 16, tcy + 8),
                       (tcx + 14, tcy + 14), (tcx + 16, tcy + 8))[step]
            swing_l = ((tcx - 16, tcy + 14), (tcx - 14, tcy + 8),
                       (tcx - 16, tcy + 2), (tcx - 14, tcy + 8))[step]
        else:
            yoff = (0, -1, 0, 1)[step]
            swing_r = (tcx + 16, tcy + 12 + yoff)
            swing_l = (tcx - 16, tcy + 12 - yoff)
        _draw_arm(clip, sh_r, swing_r)
        _draw_arm(clip, sh_l, swing_l)
        _draw_hand_bag(clip, swing_r, scale=0.95)

    # --- Cola de tigre asomando por detras ---
    tail_base = (tcx + trx - 2, tcy + try_ - 6)
    tsway = (0, 2, 0, -2)[step] if phase in ("idle", "run") else 0
    for i in range(14):
        txp = tail_base[0] + 2 + i
        typ = tail_base[1] + int(round(2 * i - 0.06 * i * i)) + tsway
        clip(txp, typ, TIGER_BODY)
        clip(txp, typ + 1, TIGER_DARK)
        if i % 3 == 0:
            clip(txp, typ, TIGER_STRIPE)   # rayas de la cola.

    # --- Cabeza del tigre militar (frenton + gorra) encima del torso ---
    head_cy = tcy - try_ - 16
    _draw_tiger_head(cell, clip, tcx, head_cy, scale=1.15,
                     phase=phase, step=step)


def _draw_arm(clip, a, b):
    """Antebrazo (manga de uniforme) de a=(x,y) hombro a b=(x,y) puno, con
    grosor y sombreado, mas un guante/puno al final."""
    ax, ay = a
    bx, by = b
    n = max(abs(bx - ax), abs(by - ay), 1)
    for i in range(n + 1):
        t = i / float(n)
        x = int(round(ax + (bx - ax) * t))
        y = int(round(ay + (by - ay) * t))
        for w in range(-2, 3):
            if w <= -2:
                c = MIL_LIGHT
            elif w <= 0:
                c = MIL_BODY
            elif w <= 1:
                c = MIL_SHADE
            else:
                c = MIL_DARK
            clip(x + w, y, c)
    # Guante/puno oscuro.
    for ddx in range(-2, 3):
        for ddy in range(-2, 3):
            if ddx * ddx + ddy * ddy <= 4:
                clip(bx + ddx, by + ddy, MIL_DARK)
    clip(bx - 1, by - 1, MIL_SHADE)


def _draw_hand_bag(clip, center, scale):
    """Mini-saco $ en el puno del tigre (version pequena de la bolsa grande)."""
    cx, cy = center
    rx = int(round(6 * scale))
    ry = int(round(7 * scale))
    for yy in range(cy - ry, cy + ry + 1):
        for xx in range(cx - rx, cx + rx + 1):
            dx = (xx - cx) / float(rx)
            dy = (yy - cy) / float(ry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.6 + dy * 0.5
            if d <= -0.5:
                c = BAG_HI
            elif d <= -0.1:
                c = BAG_LIGHT
            elif d <= 0.45:
                c = BAG_BODY
            else:
                c = BAG_DARK
            clip(xx, yy, c)
    # Cuello atado arriba.
    for ddx in range(-2, 3):
        clip(cx + ddx, cy - ry, BAG_TIE)
    clip(cx, cy - ry - 1, BAG_TIE_HI)
    # Glifo $ pequeno.
    clip(cx, cy - 2, BAG_GLYPH)
    clip(cx, cy - 1, BAG_GLYPH)
    clip(cx, cy, BAG_GLYPH)
    clip(cx, cy + 1, BAG_GLYPH)
    clip(cx, cy + 2, BAG_GLYPH)
    clip(cx - 1, cy - 2, BAG_GLYPH)
    clip(cx + 1, cy + 2, BAG_GLYPH)
    clip(cx + 1, cy - 1, BAG_GLYPH)
    clip(cx - 1, cy + 1, BAG_GLYPH)


def _draw_star(clip, cx, cy, body, hi, r):
    """Estrella de 5 puntas chunky (insignia / hebilla)."""
    pts = []
    for k in range(5):
        a_out = -math.pi / 2 + k * 2 * math.pi / 5
        a_in = a_out + math.pi / 5
        pts.append((cx + r * math.cos(a_out), cy + r * math.sin(a_out)))
        pts.append((cx + r * 0.45 * math.cos(a_in),
                    cy + r * 0.45 * math.sin(a_in)))
    # Relleno aproximado: pinta el nucleo y los brazos.
    for yy in range(cy - r, cy + r + 1):
        for xx in range(cx - r, cx + r + 1):
            if (xx - cx) ** 2 + (yy - cy) ** 2 <= (r * 0.6) ** 2:
                clip(xx, yy, body)
    for (pxf, pyf) in pts:
        clip(int(round(pxf)), int(round(pyf)), body)
    clip(cx, cy, hi)


def _draw_tiger_head(cell, clip, hx, hy, scale, phase, step):
    """Cabeza del TIGRE MILITAR FRENTON: frente exagerada, rayas, gorra con
    estrella, ojos fieros. hx, hy = centro aproximado de la cara; scale escala
    los radios."""
    rx = int(round(15 * scale))
    ry = int(round(13 * scale))
    fh = int(round(12 * scale))   # altura extra de FRENTE (frenton).

    # --- Craneo/cara naranja (ovalo) con la frente estirada hacia arriba ---
    top = hy - ry - fh
    for yy in range(top, hy + ry + 1):
        for xx in range(hx - rx, hx + rx + 1):
            dx = (xx - hx) / float(rx)
            if yy < hy:
                dy = (yy - hy) / float(ry + fh)
            else:
                dy = (yy - hy) / float(ry)
            if dx * dx + dy * dy > 1.0:
                continue
            d = dx * 0.5 + dy * 0.4
            if d <= -0.5:
                c = TIGER_HI
            elif d <= -0.18:
                c = TIGER_LIGHT
            elif d <= 0.3:
                c = TIGER_BODY
            elif d <= 0.6:
                c = TIGER_SHADE
            else:
                c = TIGER_DARK
            clip(xx, yy, c)

    # --- Hocico/mejillas claras abajo ---
    muz_y = hy + int(round(5 * scale))
    mrx = int(round(10 * scale))
    mry = int(round(7 * scale))
    for yy in range(muz_y - mry, muz_y + mry + 1):
        for xx in range(hx - mrx, hx + mrx + 1):
            dx = (xx - hx) / float(mrx)
            dy = (yy - muz_y) / float(mry)
            if dx * dx + dy * dy > 1.0:
                continue
            clip(xx, yy, TIGER_BELLY_SH if (dx + dy) > 0.5 else TIGER_BELLY)
    # Nariz (triangulo) + boca.
    nz = muz_y - mry + 1
    for i in range(3):
        for xx in range(hx - 2 + i, hx + 3 - i):
            clip(xx, nz + i, TIGER_NOSE)
    clip(hx - 1, nz, TIGER_NOSE_HI)
    for i in range(1, int(round(4 * scale))):
        clip(hx, nz + 2 + i, TIGER_STRIPE)   # surco bajo la nariz.
    # Boca curva.
    for ddx in (-3, -2, 2, 3):
        clip(hx + ddx, muz_y + 2, TIGER_STRIPE)
    clip(hx - 1, muz_y + 3, TIGER_STRIPE)
    clip(hx + 1, muz_y + 3, TIGER_STRIPE)
    # Colmillos al gruñir en ataque.
    if phase in ("slam", "throw"):
        clip(hx - 2, muz_y + 3, TIGER_FANG)
        clip(hx + 2, muz_y + 3, TIGER_FANG)

    # --- Rayas negras en la frente/mejillas (posiciones fijas) ---
    stripes = ((-rx + 3, top + fh // 2, 5), (rx - 4, top + fh // 2, 5),
               (-rx + 6, hy - ry + 2, 6), (rx - 7, hy - ry + 2, 6),
               (0, top + 3, 4), (-rx + 4, hy - 2, 4), (rx - 5, hy - 2, 4))
    for (sxr, syr, slen) in stripes:
        sx = hx + int(round(sxr))
        for k in range(int(round(slen * scale))):
            clip(sx, int(round(syr)) + k, TIGER_STRIPE)
            if k % 2 == 0:
                clip(sx + 1, int(round(syr)) + k, TIGER_STRIPE)

    # --- Orejas (naranja con interior oscuro) a los lados de la frente ---
    for sgn in (-1, 1):
        exx = hx + sgn * (rx - 1)
        eyy = top + fh // 3
        for yy in range(eyy - 4, eyy + 4):
            for xx in range(exx - 3, exx + 4):
                if (xx - exx) ** 2 + (yy - eyy) ** 2 <= 10:
                    clip(xx, yy, TIGER_BODY)
        clip(exx, eyy, TIGER_DARK)
        clip(exx, eyy + 1, TIGER_SHADE)

    # --- Ojos fieros (amarillos con pupila), cejas inclinadas = enojo ---
    eye_dy = hy - int(round(4 * scale))
    eye_dx = int(round(7 * scale))
    look = 0
    if phase == "shoot":
        look = -1
    elif phase in ("slam", "throw"):
        look = (0, 1, 1, 0)[step]
    for sgn in (-1, 1):
        ex = hx + sgn * eye_dx
        for yy in range(eye_dy - 2, eye_dy + 2):
            for xx in range(ex - 2, ex + 3):
                if (xx - ex) ** 2 + ((yy - eye_dy) * 1.3) ** 2 <= 6:
                    clip(xx, yy, TIGER_EYE)
        clip(ex, eye_dy + 1, TIGER_EYE_SH)
        clip(ex + look, eye_dy, TIGER_PUPIL)
        clip(ex + look, eye_dy + 1, TIGER_PUPIL)
        clip(ex + look - 1, eye_dy, TIGER_PUPIL)
        # Ceja inclinada (enojo): raya negra diagonal sobre el ojo.
        clip(hx + sgn * (eye_dx + 2), eye_dy - 3, TIGER_STRIPE)
        clip(hx + sgn * (eye_dx + 1), eye_dy - 3, TIGER_STRIPE)
        clip(hx + sgn * eye_dx, eye_dy - 4, TIGER_STRIPE)
        clip(hx + sgn * (eye_dx - 1), eye_dy - 4, TIGER_STRIPE)

    # --- Gorra/casco militar sobre la frente (visera + estrella) ---
    cap_y = top + int(round(5 * scale))
    cap_rx = rx + 2
    for yy in range(top - 3, cap_y + 1):
        denom = float(cap_y - (top - 3) + 1)
        half = int(round(cap_rx * math.sqrt(max(0.0,
                    1.0 - ((yy - cap_y) / denom) ** 2))))
        for xx in range(hx - half, hx + half + 1):
            dx = (xx - hx) / float(max(1, half))
            if dx < -0.45:
                c = MIL_HI
            elif dx < -0.1:
                c = MIL_LIGHT
            elif dx < 0.4:
                c = MIL_BODY
            else:
                c = MIL_SHADE
            clip(xx, yy, c)
    # Visera (brim) saliente hacia adelante (izquierda).
    for i in range(cap_rx + 4):
        clip(hx - i - 1, cap_y + 1, MIL_BRIM)
        if i < cap_rx:
            clip(hx - i - 1, cap_y + 2, MIL_DARK)
    clip(hx - cap_rx - 3, cap_y, MIL_BRIM)
    # Banda inferior de la gorra.
    for xx in range(hx - cap_rx, hx + cap_rx + 1):
        clip(xx, cap_y, MIL_DARK)
    # Estrella dorada al frente de la copa.
    star_y = cap_y - int(round(4 * scale))
    _draw_star(clip, hx, star_y, MIL_STAR, MIL_STAR_HI, 3)

    # --- Cuello del uniforme ---
    for xx in range(hx - 8, hx + 9):
        clip(xx, hy + ry, MIL_BODY)
        clip(xx, hy + ry + 1, MIL_SHADE)
        clip(xx, hy + ry + 2, MIL_DARK)


# ===========================================================================
# BOLSA DE DINERO (hoja 3)
# ===========================================================================
def _draw_bag_cell(px, col, row, phase, step):
    """Dibuja UN frame de la bolsa de dinero en su celda de 56px."""
    ox = col * BAG_FRAME
    oy = row * BAG_FRAME
    F = BAG_FRAME
    cell = new_canvas(F, F)

    def clip(xx, yy, c):
        if CONTENT_INSET <= xx < F - CONTENT_INSET and \
           CONTENT_INSET <= yy < F - CONTENT_INSET:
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
    cy = F // 2 + 2
    tilt = (-4, 0, 4, 0)[step]
    glyph_shift = (-4, 0, 4, 0)[step]
    rx = (14, 16, 14, 16)[step]
    ry = 18

    # Cuerpo del saco (abultado abajo, cuello arriba).
    for yy in range(cy - ry, cy + ry + 1):
        t = (yy - cy) / float(ry)
        wfac = 0.55 + 0.45 * (t + 1) / 2.0
        half = int(round(rx * wfac))
        off = int(round(tilt * (1.0 - (t + 1) / 2.0)))
        for xx in range(cx - half + off, cx + half + off + 1):
            dx = (xx - (cx + off)) / float(max(1, half))
            d = dx * 0.65 + t * 0.4
            if d <= -0.5:
                c = BAG_HI
            elif d <= -0.12:
                c = BAG_LIGHT
            elif d <= 0.3:
                c = BAG_BODY
            elif d <= 0.6:
                c = BAG_SHADE
            else:
                c = BAG_DARK
            clip(xx, yy, c)
    # Pliegues verticales de la arpillera (textura de tela).
    for fx in (-7, 0, 7):
        for yy in range(cy - 2, cy + ry - 2):
            clip(cx + fx + off_at(tilt, yy, cy, ry), yy, BAG_SHADE)
    # Cuello atado con cuerda (arriba).
    neck_y = cy - ry
    for xx in range(cx - 5 + tilt, cx + 6 + tilt):
        clip(xx, neck_y, BAG_TIE)
        clip(xx, neck_y + 1, BAG_TIE)
    clip(cx - 4 + tilt, neck_y, BAG_TIE_HI)
    # Pliegues de la boca del saco por encima del nudo.
    clip(cx - 3 + tilt, neck_y - 2, BAG_LIGHT)
    clip(cx + 2 + tilt, neck_y - 2, BAG_SHADE)
    clip(cx + tilt, neck_y - 3, BAG_BODY)

    # Glifo "$" grande al frente (se desplaza = rotacion).
    _draw_dollar(clip, cx + glyph_shift, cy + 1)


def off_at(tilt, yy, cy, ry):
    """Desfase horizontal de un pliegue segun la inclinacion del saco."""
    t = (yy - cy) / float(ry)
    return int(round(tilt * (1.0 - (t + 1) / 2.0)))


def _draw_dollar(clip, gx, gy):
    """Glifo $ (barra vertical + dos curvas tipo S) con realce dorado."""
    for yy in range(gy - 7, gy + 8):
        clip(gx, yy, BAG_GLYPH)
        clip(gx - 1, yy, BAG_GLYPH)
    # Curva superior de la S.
    for xx in range(gx - 4, gx + 3):
        clip(xx, gy - 5, BAG_GLYPH)
    for yy in range(gy - 5, gy - 1):
        clip(gx - 4, yy, BAG_GLYPH)
    for xx in range(gx - 4, gx + 3):
        clip(xx, gy - 1, BAG_GLYPH)
    # Curva inferior de la S.
    for yy in range(gy - 1, gy + 5):
        clip(gx + 3, yy, BAG_GLYPH)
    for xx in range(gx - 4, gx + 4):
        clip(xx, gy + 5, BAG_GLYPH)
    # Realce dorado para que el $ brille.
    clip(gx - 3, gy - 4, BAG_GLYPH_HI)
    clip(gx + 2, gy + 4, BAG_GLYPH_HI)
    clip(gx, gy, BAG_GLYPH_HI)


def _draw_bag_impact(clip, step):
    """Reventon de la bolsa al impactar: el saco se abre y saltan monedas.
    3 frames: grieta -> estallido -> monedas dispersas."""
    F = BAG_FRAME
    cx = F // 2
    cy = F // 2 + 3
    lcg = Lcg(90210 + step)           # ruido determinista para las monedas.

    if step == 0:
        # Saco agrietado (aun entero, con una fisura).
        ry, rx = 18, 16
        for yy in range(cy - ry, cy + ry + 1):
            t = (yy - cy) / float(ry)
            half = int(round(rx * (0.6 + 0.4 * (t + 1) / 2.0)))
            for xx in range(cx - half, cx + half + 1):
                dx = (xx - cx) / float(max(1, half))
                d = dx * 0.65 + t * 0.4
                if d <= -0.5:
                    c = BAG_LIGHT
                elif d <= 0.25:
                    c = BAG_BODY
                elif d <= 0.6:
                    c = BAG_SHADE
                else:
                    c = BAG_DARK
                clip(xx, yy, c)
        # Fisura dentada por el centro.
        for yy in range(cy - 7, cy + 7):
            clip(cx + (yy % 3 - 1), yy, BAG_DARK)
            clip(cx + (yy % 3 - 1), yy, OUTLINE)
        _draw_dollar(clip, cx, cy)
        # Unas monedas asomando arriba.
        for (mx, my) in ((-5, -ry - 1), (3, -ry - 1), (0, -ry + 1)):
            _draw_coin(clip, cx + mx, cy + my)
    elif step == 1:
        # Estallido: pedazos de tela + monedas saliendo en abanico.
        for (mx, my) in ((-12, -10), (-5, -15), (3, -17), (10, -12),
                         (14, -3), (-14, -2), (8, 6), (-9, 6), (0, -19),
                         (16, 4), (-16, 5)):
            _draw_coin(clip, cx + mx, cy + my)
        # Restos de arpillera en el centro (patron de tela rota).
        for yy in range(cy - 4, cy + 8):
            for xx in range(cx - 7, cx + 7):
                if (xx + yy) % 2 == 0:
                    clip(xx, yy, BAG_DARK)
                else:
                    clip(xx, yy, BAG_SHADE)
    else:
        # Monedas dispersas cayendo (mas separadas, ya sin saco).
        for _ in range(16):
            mx = int(lcg.frac() * 38) - 19
            my = int(lcg.frac() * 34) - 14
            _draw_coin(clip, cx + mx, cy + my)


def _draw_coin(clip, cx, cy):
    """Moneda dorada de ~4px con brillo."""
    for (ddx, ddy, c) in ((0, 0, COIN), (-1, 0, COIN_DARK), (1, 0, COIN),
                          (0, -1, COIN_HI), (0, 1, COIN_DARK),
                          (-1, -1, COIN), (1, 1, COIN_DARK)):
        clip(cx + ddx, cy + ddy, c)


# ===========================================================================
# UTILIDADES COMUNES (copiadas del estilo de make_bombombun_sprite.py)
# ===========================================================================
def _quantize_cell(cell, block):
    """Reduce la resolucion logica de la celda a bloques block x block = pixel
    art chunky. Toma el color del pixel superior-izquierdo de cada bloque y lo
    aplica a todo el bloque. Idempotente y 100% determinista. Si block <= 1 no
    hace nada (es el caso de la fase 3: PIXEL=1, se conserva el detalle fino).
    El lado de la celda debe ser multiplo de block."""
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
