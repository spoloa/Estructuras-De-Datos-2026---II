#!/usr/bin/env python3
"""Genera los sprites de la FASE 3 del jefe con el MISMO estilo que la tanqueta del ESIRF.

Estilo (copiado de animations/Esirf/tanqueta.png y agente_shield.png):
  - Se dibuja a 1 píxel real (sin bloques gordos) y la escena lo escala x4 / x3.
  - Paleta corta y coherente: azul-negro del ESIRF, contorno casi negro de 1 px por fuera,
    banda de luz arriba, sombra abajo, vidrio con reflejos diagonales, franja roja y letras.
  - Sombra suave en el suelo (negro con alpha 80), como la tanqueta.

Salidas (layout fijo, lo leen scripts/boss/EsirfSprites.gd):
  animations/Esirf/helicoptero.png   640x480, celda 160x96, 4 col x 5 filas
      fila 0 fly      rotor girando (4 fases)
      fila 1 descend  rotor + luz de aterrizaje encendida
      fila 2 shoot    ametralladora: apunta, FOGONAZO, casquillos, recupera
      fila 3 ascend   rotor + baliza roja
      fila 4 door     la puerta lateral se abre (0 cerrada -> 3 abierta, tigre asomado)
  animations/Esirf/tigre_militar.png  256x256, celda 64x64, 4 col x 4 filas
      fila 0 idle   respira, las bolsas se mecen
      fila 1 run    trote
      fila 2 slam   alza la bolsa sobre la cabeza y la estampa contra el piso
      fila 3 throw  echa el brazo atrás, lanza la bolsa y queda con la mano vacía
  animations/Esirf/bolsa_dinero.png   128x64, celda 32x32, 4 col x 2 filas
      fila 0 spin    bolsa en vuelo (bamboleo; la rotación la pone el código)
      fila 1 impact  revienta: billetes y monedas (el cuadro 7 queda vacío)

Solo usa la librería estándar (ver tools/pixpng.py). Determinista: mismo PNG en cada ejecución.
Uso: python3 tools/make_phase3_sprites.py           (genera los PNG)
     python3 tools/make_phase3_sprites.py --preview (además deja vistas ampliadas en /projects/sandbox/.preview)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixpng import Canvas, upscale, write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "animations", "Esirf")

# ------------------------------------------------------------------ paleta (la de la tanqueta)
OUTLINE = (10, 10, 14, 255)
D0 = (16, 17, 24, 255)      # sombra profunda / líneas de panel
D1 = (36, 38, 50, 255)      # cuerpo
D2 = (60, 64, 82, 255)      # luz
D3 = (98, 104, 130, 255)    # brillo
D4 = (140, 146, 170, 255)   # brillo fuerte
WHITE = (222, 224, 232, 255)
GLASS = (46, 58, 74, 255)
GLASS_HI = (120, 160, 180, 255)
GLASS_HI2 = (176, 212, 228, 255)
RED = (214, 44, 44, 255)
RED_D = (150, 26, 30, 255)
YELLOW = (244, 226, 70, 255)
YELLOW_D = (190, 150, 40, 255)
SHADOW = (0, 0, 0, 80)
BLUR = (16, 17, 24, 70)
BLUR2 = (60, 64, 82, 50)

# tigre
OR0 = (120, 56, 24, 255)    # naranja muy oscuro (sombra profunda)
OR1 = (186, 92, 32, 255)    # sombra
OR2 = (232, 136, 48, 255)   # base
OR3 = (248, 176, 88, 255)   # luz
OR4 = (252, 214, 150, 255)  # brillo
STRIPE = (44, 26, 22, 255)
FUR_W = (246, 242, 232, 255)
FUR_W2 = (204, 198, 188, 255)
PINK = (228, 132, 140, 255)
NOSE = (60, 30, 30, 255)
EYE = (250, 214, 60, 255)
# uniforme (verde militar del lanzagás del ESIRF)
OL0 = (40, 48, 22, 255)
OL1 = (58, 70, 30, 255)
OL2 = (88, 104, 48, 255)
OL3 = (120, 138, 70, 255)
OL4 = (160, 176, 104, 255)
LEATHER = (92, 58, 34, 255)
LEATHER_D = (60, 36, 22, 255)
# bolsa de arpillera
BG0 = (92, 64, 34, 255)
BG1 = (142, 104, 58, 255)
BG2 = (190, 150, 92, 255)
BG3 = (222, 190, 132, 255)
BG4 = (240, 218, 170, 255)
ROPE = (120, 84, 44, 255)
DOLLAR = (46, 120, 62, 255)
DOLLAR_D = (26, 78, 40, 255)
BILL = (112, 176, 96, 255)
BILL_D = (64, 128, 70, 255)
BILL_HI = (176, 222, 150, 255)

# fuente 3x5 para el rótulo (igual de gruesa que la de la tanqueta, a escala)
FONT = {
    "E": ["###", "#..", "##.", "#..", "###"],
    "S": [".##", "#..", ".#.", "..#", "##."],
    "I": ["###", ".#.", ".#.", ".#.", "###"],
    "R": ["##.", "#.#", "##.", "#.#", "#.#"],
    "F": ["###", "#..", "##.", "#..", "#.."],
}


def text(c, x, y, s, col, px=1):
    for ch in s:
        g = FONT[ch]
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == "#":
                    c.rect(x + gx * px, y + gy * px, x + gx * px + px - 1, y + gy * px + px - 1, col)
        x += 4 * px


# ================================================================== HELICÓPTERO (160x96)

HW, HH = 160, 96


def _heli_body(c, door=0.0, light=False, beacon=False):
    """Fuselaje del helicóptero del ESIRF mirando a la izquierda (como la tanqueta).
    door: 0 = puerta cerrada, 1 = abierta del todo (con el tigre asomado)."""
    # --- motor/carenado superior
    c.poly([(58, 30), (64, 21), (112, 21), (120, 30)], D1)
    c.rect(66, 22, 110, 23, D2)
    for x in range(74, 106, 6):                     # rejillas del motor
        c.rect(x, 25, x + 3, 26, D0)
    c.rect(112, 23, 117, 27, D0)                    # tobera de escape
    c.rect(113, 24, 116, 26, D2)
    # --- botalón de cola (se afina hacia atrás)
    c.poly([(112, 34), (150, 40), (150, 47), (112, 54)], D1)
    c.line(114, 36, 148, 41, D2)
    c.line(114, 52, 148, 46, D0)
    # aleta de cola vertical
    c.poly([(140, 41), (148, 18), (156, 18), (154, 46), (146, 47)], D1)
    c.line(148, 20, 155, 20, D2)
    c.line(146, 24, 141, 40, D2)
    c.rect(149, 20, 151, 21, RED)                   # baliza de cola
    # estabilizador horizontal
    c.rect(132, 47, 144, 49, D1)
    c.hline(132, 144, 47, D2)
    # --- fuselaje principal: un solo polígono con la nariz redondeada a la izquierda
    c.poly([(46, 27), (36, 28), (28, 31), (22, 35), (17, 41), (14, 48), (14, 55), (17, 60),
            (23, 64), (31, 67), (118, 67), (121, 60), (121, 33), (116, 27)], D1)
    # vientre más oscuro y banda de luz arriba (volumen como la tanqueta)
    c.shade_where(lambda x, y: y >= 62 and x < 122, D0)
    c.shade_where(lambda x, y: 28 <= y <= 30 and 30 < x < 120 and c.get(x, y) == D1, D2)
    c.shade_where(lambda x, y: y == 28 and 46 < x < 114, D3)
    # --- cabina de vidrio (frente)
    c.poly([(16, 50), (18, 40), (26, 31), (42, 28), (50, 28), (50, 52)], GLASS)
    c.line(26, 31, 42, 28, D0)
    c.line(16, 50, 50, 52, D0)
    c.vline(33, 30, 51, D0)                         # montante del parabrisas
    c.vline(50, 28, 52, D0)
    for k in range(3):                              # reflejos diagonales (como la tanqueta)
        c.line(22 + k * 3, 46, 30 + k * 3, 34, GLASS_HI)
    c.line(39, 44, 45, 33, GLASS_HI)
    c.put(24, 37, GLASS_HI2)
    c.put(40, 32, GLASS_HI2)
    # --- puerta lateral corrediza
    dx0, dx1 = 56, 86
    c.rect(dx0, 33, dx1, 58, D1)
    c.rect(dx0, 33, dx1, 33, D0)
    c.rect(dx0, 58, dx1, 58, D0)
    c.vline(dx0, 33, 58, D0)
    c.vline(dx1, 33, 58, D0)
    open_w = int(round((dx1 - dx0 - 2) * door))
    if open_w > 0:
        # hueco oscuro de la cabina de carga
        c.rect(dx0 + 1, 34, dx0 + open_w, 57, (8, 8, 12, 255))
        c.rect(dx0 + 1, 34, dx0 + open_w, 35, D0)
        if door >= 0.99:
            _tiger_peek(c, dx0 + 4, 36)
    # hoja de la puerta (se corre hacia atrás)
    leaf_x = dx0 + 1 + open_w
    c.rect(leaf_x, 34, min(leaf_x + 28, 110), 57, D1)
    c.vline(leaf_x, 34, 57, D0)
    c.rect(leaf_x + 3, 37, min(leaf_x + 14, 110), 44, GLASS)
    c.line(leaf_x + 5, 43, leaf_x + 9, 38, GLASS_HI)
    c.rect(leaf_x + 22, 46, leaf_x + 24, 47, D3)    # manija
    # --- rótulo ESIRF (como la tanqueta) y franja roja
    text(c, 90, 38, "ESIRF", WHITE)
    c.hline(90, 108, 44, D0)
    c.rect(14, 56, 116, 57, RED)
    c.hline(14, 116, 58, RED_D)
    # remaches / paneles
    for x in range(54, 114, 10):
        c.put(x, 62, D2)
    c.vline(52, 30, 60, D0)
    c.vline(112, 30, 60, D0)
    # --- torreta con ametralladora bajo la nariz, apuntando al piso (abajo-izquierda)
    c.ellipse(26, 67, 5, 3.5, D1)
    c.hline(23, 30, 66, D2)
    for t in range(3):
        c.line(24 - t, 69 + t // 2, 10 - t, 75 + t // 2, D1 if t else D2)
    c.rect(8, 74, 10, 77, D0)
    # faros
    c.rect(14, 54, 16, 55, YELLOW if light else YELLOW_D)
    c.put(118, 58, RED if beacon else RED_D)
    # --- patines de aterrizaje
    for sx in (40, 98):
        c.line(sx, 66, sx - 4, 76, D1)
        c.line(sx + 1, 66, sx - 3, 76, D0)
    c.rect(26, 76, 112, 78, D1)
    c.hline(26, 112, 76, D2)
    c.line(26, 76, 20, 73, D1)
    c.line(26, 77, 20, 74, D1)
    c.line(26, 78, 21, 75, D0)
    # --- mástil y cabeza del rotor
    c.rect(84, 14, 90, 21, D1)
    c.rect(84, 14, 90, 14, D2)
    c.rect(82, 11, 92, 13, D2)
    c.rect(82, 13, 92, 13, D0)


def _tiger_peek(c, x, y):
    """El tigre militar asomado en la puerta: la MISMA cabeza del sprite grande, recortada al hueco."""
    hole = (x - 3, y - 2, x + 26, y + 21)          # zona visible de la puerta abierta
    tmp = Canvas(c.w, c.h)
    # hombros con uniforme
    tmp.rect(hole[0], y + 15, hole[2], hole[3], OL1)
    tmp.rect(hole[0] + 3, y + 16, hole[2] - 3, hole[3], OL2)
    tmp.rect(x + 2, y + 16, x + 4, y + 17, YELLOW)
    tmp.rect(x + 19, y + 16, x + 21, y + 17, YELLOW)
    hd = head_sprite(0)
    tmp.blit(hd, x + 12 - hd.w // 2, y - 6)
    tmp.outline(OUTLINE)
    for yy in range(hole[1], hole[3] + 1):
        for xx in range(hole[0], hole[2] + 1):
            p = tmp.get(xx, yy)
            if p[3] > 0:
                c.put(xx, yy, p)


def _rotor(c, phase, slow=False):
    """Rotor principal visto de lado: cambia el largo aparente de las palas (giro) + estela."""
    cx, y = 87, 9
    span = [72, 44, 10, 44][phase % 4] if not slow else [72, 58, 28, 58][phase % 4]
    # disco de giro: franja tenue continua (se ve por dónde barre la pala)
    for x in range(cx - 74, cx + 75):
        c.put(x, y + 1, BLUR)
    # pala sólida con su contorno propio
    c.hline(cx - span - 1, cx + span + 1, y - 1, OUTLINE)
    c.hline(cx - span - 1, cx + span + 1, y + 2, OUTLINE)
    c.put(cx - span - 1, y, OUTLINE)
    c.put(cx - span - 1, y + 1, OUTLINE)
    c.put(cx + span + 1, y, OUTLINE)
    c.put(cx + span + 1, y + 1, OUTLINE)
    c.hline(cx - span, cx + span, y, D2)
    c.hline(cx - span, cx + span, y + 1, D1)
    if span > 20:
        c.hline(cx - span, cx - span + 5, y, D4)        # punta iluminada
        c.hline(cx + span - 5, cx + span, y + 1, D0)


def _tail_rotor(c, phase):
    cx, cy = 152, 30
    # disco borroso de la hélice de cola (relleno translúcido, sin puntos)
    for yy in range(cy - 9, cy + 10):
        for xx in range(cx - 9, cx + 10):
            if (xx - cx) ** 2 + (yy - cy) ** 2 <= 81 and not c.opaque(xx, yy):
                c.put(xx, yy, (60, 64, 82, 90))
    ang = phase * 45
    dx = int(round(math.cos(math.radians(ang)) * 9))
    dy = int(round(math.sin(math.radians(ang)) * 9))
    c.line(cx - dx, cy - dy, cx + dx, cy + dy, D3)
    c.rect(cx - 1, cy - 1, cx + 1, cy + 1, D4)


def _muzzle(c, size):
    if size <= 0:
        return
    # el cañón apunta hacia abajo-izquierda: el fogonazo sale por la boca (x~8, y~78)
    mx, my = 8, 79
    if size == 2:
        c.poly([(mx + 3, my - 3), (mx - 7, my - 1), (mx - 8, my + 8), (mx - 1, my + 13),
                (mx + 6, my + 8), (mx + 5, my + 2)], (255, 140, 40, 255))
        c.poly([(mx + 2, my - 1), (mx - 4, my + 1), (mx - 4, my + 7), (mx + 1, my + 9), (mx + 4, my + 5)], YELLOW)
        c.poly([(mx + 1, my + 1), (mx - 2, my + 3), (mx - 1, my + 6), (mx + 2, my + 4)], (255, 255, 230, 255))
        for (sx, sy) in [(mx - 9, my - 4), (mx + 8, my + 12), (mx - 10, my + 11)]:
            c.put(sx, sy, YELLOW)
    else:
        c.poly([(mx + 2, my - 1), (mx - 3, my + 1), (mx - 2, my + 6), (mx + 3, my + 4)], (255, 140, 40, 255))
        c.poly([(mx + 1, my + 1), (mx - 1, my + 2), (mx, my + 4)], YELLOW)


def heli_frame(kind, i):
    c = Canvas(HW, HH)
    door = 0.0
    if kind == "door":
        door = [0.0, 0.35, 0.7, 1.0][i]
    _heli_body(c, door=door, light=(kind == "descend" and i % 2 == 0), beacon=(i % 2 == 0))
    c.outline(OUTLINE)
    # posado con la puerta abierta el motor queda en ralentí: rotor quieto y a lo largo
    _rotor(c, 0 if kind == "door" else i, slow=(kind == "descend"))
    _tail_rotor(c, i)
    # sombra en el suelo (como la tanqueta): solo cuando está posado / bajando
    if kind in ("descend", "door"):
        sh = Canvas(HW, HH)
        sh.ellipse(70, 88, 52, 3.5, SHADOW)
        sh.blit(c, 0, 0)
        c = sh
    if kind == "shoot":
        _muzzle(c, [0, 2, 1, 0][i])
        if i == 2:
            for k, (sx, sy) in enumerate([(22, 72), (27, 76), (19, 79)]):
                c.rect(sx, sy, sx + 1, sy, YELLOW_D)
    return c


# ================================================================== BOLSA DE DINERO

def draw_bag(c, cx, cy, s=1.0, squash=1.0, flip=False, tilt=0):
    """Saco de arpillera con cuello amarrado y signo $. (cx, cy) = centro del cuerpo."""
    rx = 9.5 * s * squash
    ry = 8.5 * s / squash
    body_y = cy + 2 * s
    top = int(round(body_y - ry - 5 * s))
    # cuerpo
    c.ellipse(cx, body_y, rx, ry, BG2)
    # cuello fruncido y penacho de tela arriba
    nw = max(2, int(round(3 * s)))
    c.rect(int(cx - nw) + tilt, int(body_y - ry - 2 * s), int(cx + nw) + tilt, int(body_y - ry + 1), BG1)
    tuft = [(-5, 0), (-3, -2), (0, -3), (3, -2), (5, 0)]
    pts = [(cx + tilt + dx * s, top + 1 * s + dy * s) for dx, dy in tuft]
    pts += [(cx + tilt + 3 * s, top + 3 * s), (cx + tilt - 3 * s, top + 3 * s)]
    c.poly(pts, BG2)
    # sombreado: luz arriba-izquierda, sombra abajo-derecha
    lx = -1 if not flip else 1

    def shade(px, py):
        dx = (px - cx) / max(rx, 1)
        dy = (py - body_y) / max(ry, 1)
        return dx, dy

    def pick(px, py):
        dx, dy = shade(px, py)
        v = dx * lx + dy
        return v

    for py in range(int(body_y - ry) - 1, int(body_y + ry) + 2):
        for px in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if c.get(px, py) == BG2:
                v = pick(px, py)
                if v > 0.75:
                    c.put(px, py, BG0)
                elif v > 0.35:
                    c.put(px, py, BG1)
                elif v < -0.75:
                    c.put(px, py, BG4)
                elif v < -0.35:
                    c.put(px, py, BG3)
    # cuerda del cuello
    c.hline(int(cx - nw - 1) + tilt, int(cx + nw + 1) + tilt, int(body_y - ry - 1), ROPE)
    c.put(int(cx + nw + 2) + tilt, int(body_y - ry), ROPE)
    c.put(int(cx + nw + 2) + tilt, int(body_y - ry + 1), ROPE)
    # pliegues de la tela
    if s >= 1.0:
        c.line(int(cx - 4 * s), int(body_y - 3 * s), int(cx - 6 * s), int(body_y + 3 * s), BG1)
        c.line(int(cx + 5 * s), int(body_y - 2 * s), int(cx + 6 * s), int(body_y + 4 * s), BG0)
    # signo $
    if s >= 0.9:
        g = ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."]
        ox = int(round(cx - 2))
        oy = int(round(body_y - 2))
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == "#":
                    c.put(ox + gx, oy + gy, DOLLAR)
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == "#" and gx + 1 < 5 and row[gx + 1] != "#":
                    c.put(ox + gx + 1, oy + gy, DOLLAR_D) if c.get(ox + gx + 1, oy + gy) != DOLLAR else None
    else:
        c.rect(int(cx), int(body_y - 1), int(cx), int(body_y + 2), DOLLAR)
        c.put(int(cx) - 1, int(body_y), DOLLAR)
        c.put(int(cx) + 1, int(body_y + 1), DOLLAR)


def _bill(c, x, y, w=6, h=3, flip=False):
    c.rect(x, y, x + w - 1, y + h - 1, BILL)
    c.hline(x, x + w - 1, y, BILL_HI)
    c.hline(x, x + w - 1, y + h - 1, BILL_D)
    c.put(x + w // 2, y + h // 2, BILL_D)


def _coin(c, x, y):
    c.rect(x, y, x + 1, y + 1, YELLOW)
    c.put(x + 1, y + 1, YELLOW_D)


def bag_frame(i):
    c = Canvas(32, 32)
    if i < 4:
        squash = [1.0, 1.12, 1.0, 0.9][i]
        draw_bag(c, 16, 16, 1.0, squash=squash, flip=(i == 2), tilt=[0, 1, 0, -1][i])
        c.outline(OUTLINE)
        if i in (1, 3):
            c.put(25, 8, (255, 250, 210, 255))   # destello
            c.put(24, 9, YELLOW)
    elif i == 4:
        # la bolsa revienta: se abre y escupe billetes
        draw_bag(c, 16, 19, 1.0, squash=1.2)
        c.rect(13, 9, 19, 12, (8, 8, 12, 255))
        c.outline(OUTLINE)
        _bill(c, 6, 6)
        _bill(c, 19, 4)
        _bill(c, 12, 2, 5, 3)
        _coin(c, 4, 12)
        _coin(c, 26, 11)
        _coin(c, 22, 8)
    elif i == 5:
        for (x, y) in [(3, 6), (20, 3), (11, 12), (23, 15), (5, 19)]:
            _bill(c, x, y)
        for (x, y) in [(14, 4), (28, 9), (2, 14), (17, 20), (26, 23), (9, 25)]:
            _coin(c, x, y)
        c.outline(OUTLINE)
    elif i == 6:
        for (x, y) in [(2, 22), (21, 24), (12, 27)]:
            _bill(c, x, y, 5, 2)
        for (x, y) in [(8, 18), (25, 19), (16, 23), (4, 27), (28, 28)]:
            _coin(c, x, y)
        c.outline(OUTLINE)
    return c


# ================================================================== TIGRE MILITAR (64x80)

TW, TH = 64, 80


def _paw(c, x, y):
    c.rect(x - 2, y - 1, x + 2, y + 2, OR2)
    c.hline(x - 2, x + 2, y - 1, OR3)
    c.hline(x - 2, x + 2, y + 2, OR1)
    c.put(x - 1, y + 2, STRIPE)
    c.put(x + 1, y + 2, STRIPE)


def _arm(c, sx, sy, ex, ey, side):
    """Brazo con manga de uniforme desde el hombro (sx, sy) hasta la mano (ex, ey)."""
    for t in range(0, 11):
        k = t / 10.0
        x = sx + (ex - sx) * k
        y = sy + (ey - sy) * k
        c.rect(int(round(x)) - 3, int(round(y)) - 2, int(round(x)) + 3, int(round(y)) + 2, OL2)
    # sombra del lado de abajo / afuera
    for t in range(0, 11):
        k = t / 10.0
        x = int(round(sx + (ex - sx) * k))
        y = int(round(sy + (ey - sy) * k))
        c.put(x + 3 * side, y, OL1)
        c.put(x + 3 * side, y + 1, OL1)
        c.put(x - 3 * side, y - 1, OL3)
    # puño de la manga
    c.rect(int(ex) - 3, int(ey) - 1, int(ex) + 3, int(ey), OL0)


# Cabeza del tigre dibujada A MANO, píxel a píxel (mitad izquierda; se espeja).
# La FRENTE ocupa las filas 0-15 (la mitad de la cabeza): es el chiste del "frentón".
# Leyenda: 0-4 naranjas (oscuro->claro), k raya negra, y ojo, Y sombra del ojo, e brillo,
#          w hocico blanco, v blanco sombreado, n nariz, m boca, p rosado.
HEAD_HALF = [
    "..........22222222",
    "........2233333333",
    "......223334444444",
    ".....2333444444444",
    "....233444k4444444",
    "....2334444k44444k",
    "...23344444k4444kk",
    "...233444444k444kk",
    "..2k3344444444444k",
    "..2kk334k444444444",
    "..22k3334k44444444",
    "..22233334k4444444",
    ".2k2233333344k4444",
    ".2kk223333333k4444",
    ".222k2223333333333",
    ".22222222233333333",
    ".2k222222222223333",
    ".2kk22222222222222",
    ".2222kk22222222222",
    ".2222kkkkk22222222",
    ".22222kkkkkkk22222",
    "2k222yeykyyyk22222",
    "2k222yyykyyyk22222",
    "22k222yyyyk2222222",
    "2k22222kk222222222",
    "22222222222wwwwwnn",
    ".2k22222wwwwwwwnnn",
    "222k222wwwwwwwwwnn",
    ".22222wwwwwwwwwwwn",
    ".1222wwwwwwvwwwwwm",
    "..122wwwwwwwmmmmmm",
    "..112wvwwwwwmwwwww",
    "...111vvvvvvvvvvvv",
    ".....1111vvvvvvvvv",
]
HEAD_KEY = {
    "0": OR0, "1": OR1, "2": OR2, "3": OR3, "4": OR4, "k": STRIPE,
    "y": EYE, "Y": (190, 150, 40, 255), "e": (255, 255, 240, 255),
    "w": FUR_W, "v": FUR_W2, "n": NOSE, "m": NOSE, "p": PINK,
}


def head_sprite(mood=0):
    """Devuelve un Canvas 36x32 con la cabeza (sin gorra ni orejas)."""
    half = HEAD_HALF
    w = len(half[0]) * 2
    c = Canvas(w, len(half))
    for y, row in enumerate(half):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            col = HEAD_KEY[ch]
            c.put(x, y, col)
            c.put(w - 1 - x, y, col)
    # volumen: el lado derecho queda en sombra (luz de arriba-izquierda, como la tanqueta)
    darker = {OR4: OR3, OR3: OR2, OR2: OR1, OR1: OR0, FUR_W: FUR_W2}
    for y in range(c.h):
        for x in range(w // 2 + 6, w):
            p = c.get(x, y)
            if p in darker and (x - w // 2) + (y // 3) > 9:
                c.put(x, y, darker[p])
    # cicatriz sobre el ojo derecho (asimetría a propósito)
    for k in range(6):
        c.put(w - 10 + (k // 2), 15 + k, PINK)
    if mood == 1:
        # boca abierta gritando: colmillos + lengua
        for x in range(13, w - 13):
            for y in range(29, 32):
                c.put(x, y, (90, 20, 26, 255))
        for x in range(15, w - 15):
            c.put(x, 31, PINK)
        for x in (13, w - 14):
            c.put(x, 29, FUR_W)
            c.put(x, 30, FUR_W)
    return c


def _ears(c, cx, top):
    for side in (-1, 1):
        bx = cx + side * 12
        tip = (cx + side * 17, top - 6)
        c.poly([(bx - 5, top + 6), tip, (bx + 5, top + 3)] if side < 0 else
               [(bx - 5, top + 3), tip, (bx + 5, top + 6)], OR2)
        inner = (cx + side * 16, top - 3)
        c.poly([(bx - 2, top + 4), inner, (bx + 2, top + 3)] if side < 0 else
               [(bx - 2, top + 3), inner, (bx + 2, top + 4)], PINK)


def _cap(c, cx, top, tilt=0):
    """Gorra militar pequeña encaramada ATRÁS de la cabeza (deja ver toda la frente)."""
    x0 = cx - 9 + tilt
    c.rect(x0 + 2, top - 6, x0 + 16, top - 1, OL2)
    c.rect(x0 + 1, top - 5, x0 + 1, top - 1, OL1)
    c.rect(x0 + 17, top - 5, x0 + 17, top - 1, OL1)
    c.hline(x0 + 3, x0 + 15, top - 6, OL3)
    c.hline(x0 + 3, x0 + 15, top - 5, OL4)
    c.rect(x0 + 13, top - 4, x0 + 16, top - 1, OL1)
    # cinta y visera
    c.hline(x0 + 1, x0 + 17, top - 1, OL0)
    c.rect(x0 - 1, top, x0 + 19, top + 1, D0)
    c.hline(x0, x0 + 12, top, D2)
    # insignia dorada (estrella)
    sx = x0 + 9
    c.rect(sx - 1, top - 4, sx + 1, top - 2, YELLOW)
    c.put(sx, top - 5, YELLOW)
    c.put(sx - 2, top - 3, YELLOW)
    c.put(sx + 2, top - 3, YELLOW_D)
    c.put(sx, top - 2, YELLOW_D)


def _head(c, cx, top, mood=0):
    h = head_sprite(mood)
    _ears(c, cx, top + 2)
    c.blit(h, cx - h.w // 2, top)
    _cap(c, cx, top + 1)


def _uniform(c, cx, top, breathe=0):
    """Torso con uniforme camuflado, charreteras, medallas, correaje y cinturón."""
    y0 = top
    c.poly([(cx - 12, y0), (cx + 12, y0), (cx + 13, y0 + 18 + breathe), (cx - 13, y0 + 18 + breathe)], OL2)
    # camuflaje (manchas fijas, deterministas)
    for (dx, dy, w, h, col) in [(-9, 3, 5, 3, OL1), (3, 2, 6, 3, OL3), (-4, 9, 6, 3, OL1),
                                (6, 10, 4, 4, OL1), (-11, 13, 4, 3, OL3), (1, 14, 5, 2, OL3)]:
        c.rect(cx + dx, y0 + dy, cx + dx + w - 1, y0 + dy + h - 1, col)
    c.shade_where(lambda x, y: y0 <= y <= y0 + 18 + breathe and x >= cx + 9 and c.get(x, y) in (OL2, OL3), OL1)
    # cuello de la camisa en V
    c.poly([(cx - 5, y0), (cx + 5, y0), (cx, y0 + 5)], OR2)
    c.line(cx - 5, y0, cx, y0 + 5, OL0)
    c.line(cx + 5, y0, cx, y0 + 5, OL0)
    # charreteras doradas
    c.rect(cx - 13, y0, cx - 8, y0 + 1, YELLOW)
    c.rect(cx + 8, y0, cx + 13, y0 + 1, YELLOW)
    c.hline(cx - 13, cx - 8, y0 + 2, YELLOW_D)
    c.hline(cx + 8, cx + 13, y0 + 2, YELLOW_D)
    # correaje en diagonal (bandolera de cuero)
    c.line(cx - 11, y0 + 1, cx + 9, y0 + 15 + breathe, LEATHER)
    c.line(cx - 10, y0 + 1, cx + 10, y0 + 15 + breathe, LEATHER_D)
    # medallas en el pecho
    for k, col in enumerate([RED, YELLOW, (70, 110, 200, 255)]):
        x = cx - 9 + k * 3
        c.rect(x, y0 + 5, x + 1, y0 + 6, col)
        c.put(x, y0 + 8, YELLOW)
        c.put(x + 1, y0 + 8, YELLOW_D)
    # bolsillo
    c.rect(cx + 3, y0 + 5, cx + 7, y0 + 8, OL1)
    c.hline(cx + 3, cx + 7, y0 + 5, OL0)
    # cinturón con hebilla
    by = y0 + 17 + breathe
    c.rect(cx - 13, by, cx + 13, by + 2, D0)
    c.hline(cx - 13, cx + 13, by, D2)
    c.rect(cx - 2, by, cx + 2, by + 2, YELLOW)
    c.put(cx, by + 1, YELLOW_D)


def _legs(c, cx, top, phase=0):
    """Pantalón camuflado y botas negras. phase: -1/0/1 para el trote."""
    for side in (-1, 1):
        lift = 0
        if phase != 0:
            lift = 2 if side == phase else 0
        x = cx + side * 6
        c.rect(x - 4, top, x + 4, top + 8 - lift, OL2)
        c.vline(x + 4 * side, top, top + 8 - lift, OL1)
        c.rect(x - 2, top + 2, x, top + 4, OL1)
        # bota
        c.rect(x - 4, top + 8 - lift, x + 5 * (1 if side > 0 else 1), top + 12 - lift, D0)
        c.hline(x - 4, x + 4, top + 8 - lift, D1)
        c.hline(x - 3, x + 1, top + 9 - lift, D2)
        c.hline(x - 4, x + 5, top + 12 - lift, OUTLINE)


def _tail(c, cx, y, sway=0):
    pts = [(cx + 13, y), (cx + 18, y - 2), (cx + 21 + sway, y - 7), (cx + 21 + sway, y - 12)]
    for i in range(len(pts) - 1):
        (xa, ya), (xb, yb) = pts[i], pts[i + 1]
        for t in range(6):
            k = t / 5.0
            x = int(round(xa + (xb - xa) * k))
            yy = int(round(ya + (yb - ya) * k))
            c.rect(x - 1, yy - 1, x + 1, yy + 1, OR2)
    for (x, yy) in [(cx + 17, y - 2), (cx + 20 + sway, y - 6), (cx + 21 + sway, y - 10)]:
        c.put(x, yy, STRIPE)
        c.put(x + 1, yy, STRIPE)
    c.rect(cx + 20 + sway, y - 14, cx + 22 + sway, y - 12, STRIPE)


def tiger_frame(kind, i):
    """Un cuadro 64x80 del tigre militar. Proporción chibi: la cabeza (con la frente enorme)
    mide casi lo mismo que el cuerpo, como un jefe caricaturesco."""
    c = Canvas(TW, TH)
    cx = 32
    HEAD_TOP, BODY_TOP = 10, 41
    bob = breathe = leg_phase = mood = 0
    sway = [0, 1, 0, -1][i]
    # manos relativas al hombro: (dx, dy) desde (cx -/+ 11, BODY_TOP + 2)
    lh, rh = (-6, 12), (6, 12)
    l_bag = r_bag = True
    extra = []   # ("bag", x, y, scale, squash) dibujadas fuera de las manos
    dust = speed = None

    if kind == "idle":
        breathe = [0, 1, 1, 0][i]
        bob = [0, 0, 1, 0][i]
        lh, rh = (-6, 12 + sway), (6, 12 - sway)
    elif kind == "run":
        bob = [0, -2, 0, -2][i]
        leg_phase = [1, 0, -1, 0][i]
        lh, rh = (-6, [10, 8, 13, 8][i]), (6, [13, 8, 10, 8][i])
    elif kind == "slam":
        mood = 1 if i >= 1 else 0
        if i == 0:      # se agacha y carga la bolsa derecha al hombro
            bob, rh = 2, (4, -4)
        elif i == 1:    # bolsa arriba de la cabeza
            bob, rh, r_bag = -2, (-2, -16), False
            extra.append(("bag", cx + 9 + 2, HEAD_TOP - 6, 0.9, 1.0))
        elif i == 2:    # la estampa contra el piso, la pantalla tiembla
            bob, rh, r_bag = 3, (8, 18), False
            extra.append(("bag", cx + 23, 70, 0.9, 1.4))
            dust = (cx + 23, 74)
        else:           # recupera la postura
            bob, rh = 1, (7, 13)
    elif kind == "throw":
        mood = 1 if i in (1, 2) else 0
        if i == 0:      # echa el brazo izquierdo atrás (wind-up)
            bob, lh = 1, (-10, -6)
        elif i == 1:    # suelta la bolsa hacia adelante
            lh, l_bag = (4, 2), False
            extra.append(("bag", cx - 22, 30, 0.9, 1.0))
            speed = (cx - 14, 30)
        elif i == 2:
            lh, l_bag = (-2, 8), False
        else:
            lh, l_bag = (-6, 12), False

    ht = HEAD_TOP + bob
    bt = BODY_TOP + bob
    ls = (cx - 11, bt + 2)
    rs = (cx + 11, bt + 2)
    lhand = (ls[0] + lh[0], ls[1] + lh[1])
    rhand = (rs[0] + rh[0], rs[1] + rh[1])

    _tail(c, cx, bt + 14, sway=sway)
    _legs(c, cx, bt + 18 + breathe, leg_phase)
    _uniform(c, cx, bt, breathe)
    # brazo derecho detrás de la cabeza cuando la bolsa va arriba
    if kind == "slam" and i == 1:
        _arm(c, rs[0], rs[1], rhand[0], rhand[1], 1)
    _head(c, cx, ht, mood)
    _arm(c, ls[0], ls[1], lhand[0], lhand[1], -1)
    if not (kind == "slam" and i == 1):
        _arm(c, rs[0], rs[1], rhand[0], rhand[1], 1)
    if l_bag:
        draw_bag(c, lhand[0] - 1, lhand[1] + 8, 0.8)
    if r_bag:
        draw_bag(c, rhand[0] + 1, rhand[1] + 8, 0.8, flip=True)
    for (_k, x, y, s, sq) in extra:
        draw_bag(c, x, y, s, squash=sq)
    _paw(c, lhand[0], lhand[1] + 1)
    _paw(c, rhand[0], rhand[1] + 1)
    c.outline(OUTLINE)
    if speed:
        for k in range(3):
            c.hline(speed[0] + 2, speed[0] + 6 + k * 2, speed[1] - 4 + k * 4, (255, 255, 255, 170))
    if dust:
        for (dx, dy) in [(-9, 0), (8, -1), (-12, -3), (12, -4), (-4, -6), (4, -7)]:
            c.rect(dust[0] + dx, dust[1] + dy, dust[0] + dx + 1, dust[1] + dy + 1, (214, 200, 172, 210))
    out = Canvas(TW, TH)
    out.ellipse(cx, 75, 19, 2.5, SHADOW)   # sombra en el suelo, como la tanqueta
    out.blit(c, 0, 0)
    return out


# ================================================================== armado de hojas

def sheet(frames, cw, ch, cols, rows):
    s = Canvas(cw * cols, ch * rows)
    for idx, fr in enumerate(frames):
        if fr is None:
            continue
        s.blit(fr, (idx % cols) * cw, (idx // cols) * ch)
    return s


def build():
    heli = []
    for kind in ("fly", "descend", "shoot", "ascend", "door"):
        for i in range(4):
            heli.append(heli_frame(kind, i))
    tiger = []
    for kind in ("idle", "run", "slam", "throw"):
        for i in range(4):
            tiger.append(tiger_frame(kind, i))
    bags = [bag_frame(i) for i in range(7)] + [None]
    return (sheet(heli, HW, HH, 4, 5), sheet(tiger, TW, TH, 4, 4), sheet(bags, 32, 32, 4, 2))


def main():
    h, t, b = build()
    h.save(os.path.join(OUT, "helicoptero.png"))
    t.save(os.path.join(OUT, "tigre_militar.png"))
    b.save(os.path.join(OUT, "bolsa_dinero.png"))
    print("helicoptero.png", h.w, h.h)
    print("tigre_militar.png", t.w, t.h)
    print("bolsa_dinero.png", b.w, b.h)
    if "--preview" in sys.argv:
        prev = "/projects/sandbox/.preview"
        os.makedirs(prev, exist_ok=True)
        bg = ((200, 200, 200, 255), (230, 230, 230, 255))
        for name, cv, k in (("heli", h, 2), ("tigre", t, 3), ("bolsa", b, 4)):
            W, H, up = upscale(cv.w, cv.h, cv.px, k, bg=bg)
            write_png(os.path.join(prev, name + ".png"), W, H, up)


if __name__ == "__main__":
    main()
