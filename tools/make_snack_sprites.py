#!/usr/bin/env python3
"""Genera los 5 sprites de SNACK que reemplazan a los pedazos de llave del campus.

Cada snack es un PNG RGBA de 96x96, pixel art nítido (sin antialias), con contorno
oscuro de 1 px por fuera (igual que la tanqueta/Cachaza). Solo usa la librería
estándar a través de tools/pixpng.py (determinista: mismo PNG en cada ejecución).

Los 5 snacks (el orden es el de KeyPiece.snack_index 0..4):
  0 botella de agua     1 salchipapa     2 arepa con queso     3 doritos     4 gomitas

Salidas:
  assets/items/snacks/snack_agua.png
  assets/items/snacks/snack_salchipapa.png
  assets/items/snacks/snack_arepa.png
  assets/items/snacks/snack_doritos.png
  assets/items/snacks/snack_gomitas.png

Uso: python3 tools/make_snack_sprites.py           (genera los PNG)
     python3 tools/make_snack_sprites.py --preview (además deja vistas x6 en /projects/sandbox/.preview)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixpng import Canvas, upscale, write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "items", "snacks")
SIZE = 96
OUTLINE = (28, 22, 30, 255)


# ------------------------------------------------------------------ 0: botella de agua
def botella_agua():
    c = Canvas(SIZE, SIZE)
    cx = 48
    # agua azul clara dentro del plástico transparente.
    water = (120, 200, 236, 255)
    water_d = (84, 168, 212, 255)
    water_hi = (190, 232, 250, 255)
    plastic = (214, 238, 246, 255)
    plastic_hi = (245, 252, 255, 255)
    cap = (70, 150, 220, 255)
    cap_d = (44, 108, 170, 255)
    cap_hi = (150, 200, 245, 255)
    label = (250, 250, 252, 255)
    label_blue = (40, 120, 200, 255)

    # cuerpo de la botella (barril suave). half-width por fila.
    def hw(y):
        if y < 20 or y >= 86:
            return None
        if y < 26:            # tapa
            return 9
        if y < 34:            # cuello
            return 6
        if y < 44:            # hombro (se ensancha)
            t = (y - 34) / 10.0
            return int(round(6 + 13 * (t * t * (3 - 2 * t))))
        if y < 80:            # cuerpo
            return 19
        # base ligeramente más angosta
        return 19 - (y - 80) * 2

    for y in range(20, 86):
        w = hw(y)
        if w is None:
            continue
        for x in range(cx - w, cx + w + 1):
            rel = (x - cx) / float(w)
            if y < 26:  # tapa azul
                col = cap_hi if rel < -0.4 else (cap if rel < 0.5 else cap_d)
            else:
                # plástico con agua
                if -0.6 <= rel <= -0.35:
                    col = plastic_hi            # reflejo vertical
                elif rel < -0.75:
                    col = water_d
                elif rel < 0.0:
                    col = water_hi
                elif rel < 0.6:
                    col = water
                else:
                    col = water_d
                if y < 34:                       # cuello: plástico claro, no agua
                    col = plastic_hi if rel < -0.2 else plastic
            c.put(x, y, col)
    # franjas de agarre (dos surcos horizontales)
    for gy in (58, 66):
        w = hw(gy)
        for x in range(cx - w, cx + w + 1):
            c.put(x, gy, water_d)
    # etiqueta blanca con banda azul y gota
    c.rect(cx - 17, 46, cx + 17, 56, label)
    c.rect(cx - 17, 46, cx + 17, 47, label_blue)
    c.rect(cx - 17, 55, cx + 17, 56, label_blue)
    # gotita azul en la etiqueta
    c.ellipse(cx, 51, 2.5, 3.5, label_blue)
    c.put(cx, 49, (190, 225, 250, 255))
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 1: salchipapa
def salchipapa():
    c = Canvas(SIZE, SIZE)
    cup = (226, 60, 48, 255)      # vasito rojo
    cup_d = (176, 36, 30, 255)
    cup_hi = (248, 120, 104, 255)
    fry = (244, 206, 96, 255)     # papa a la francesa
    fry_d = (206, 160, 54, 255)
    fry_hi = (252, 230, 150, 255)
    saus = (214, 92, 70, 255)     # salchicha
    saus_d = (170, 60, 46, 255)
    saus_hi = (240, 140, 120, 255)
    ketchup = (210, 40, 36, 255)
    mustard = (248, 206, 40, 255)

    # vaso trapezoidal (más ancho arriba)
    top_y, bot_y = 52, 84
    for y in range(top_y, bot_y):
        t = (y - top_y) / float(bot_y - top_y)
        w = int(round(26 - 8 * t))
        for x in range(48 - w, 48 + w + 1):
            rel = (x - 48) / float(w)
            col = cup_hi if rel < -0.55 else (cup if rel < 0.5 else cup_d)
            c.put(x, y, col)
    # borde del vaso
    for x in range(48 - 26, 48 + 26 + 1):
        c.put(x, top_y, cup_hi)
        c.put(x, top_y + 1, cup)

    # papas fritas que sobresalen: palitos rectos y separados, de distintas alturas.
    fries = [(-19, 26), (-13, 34), (-7, 29), (-1, 36), (5, 30), (11, 35), (17, 27)]
    for fx, h in fries:
        bx = 48 + fx
        top = 52 - h
        c.rect(bx - 1, top, bx + 1, 54, fry)        # palito de 3 px de ancho
        c.vline(bx - 1, top, 54, fry_hi)            # cara iluminada
        c.vline(bx + 1, top, 54, fry_d)             # cara en sombra
        c.put(bx, top, fry_hi)                       # puntita clara
    # rodajas de salchicha encima de las papas (óvalos bien marcados)
    for (sx, sy) in [(-10, 40), (7, 36), (0, 46), (15, 44)]:
        c.ellipse(48 + sx, sy, 5, 4, saus_d)         # borde oscuro
        c.ellipse(48 + sx, sy, 4, 3, saus)           # carne
        c.put(48 + sx - 1, sy - 1, saus_hi)          # brillo
    # chorros de salsa limpios: una raya de ketchup y una de mostaza.
    for (sx0, sy0, sx1, sy1, col) in [
        (-16, 38, 16, 44, ketchup),
        (-14, 45, 14, 39, mustard)]:
        c.line(48 + sx0, sy0, 48 + sx1, sy1, col)
        c.line(48 + sx0, sy0 + 1, 48 + sx1, sy1 + 1, col)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 2: arepa con queso
def arepa():
    c = Canvas(SIZE, SIZE)
    corn = (228, 182, 92, 255)     # masa de maíz dorada (más tostada para que el queso resalte)
    corn_d = (188, 144, 64, 255)
    corn_hi = (244, 210, 130, 255)
    toast = (150, 104, 44, 255)    # tostado del asado
    cheese = (255, 250, 214, 255)  # queso derretido (casi blanco cremoso)
    cheese_d = (240, 224, 150, 255)
    cheese_hi = (255, 255, 244, 255)

    cx, cy = 48, 50
    # arepa redonda y gordita (dos tapas: la masa de maíz)
    c.ellipse(cx, cy, 31, 25, corn)
    # sombreado del borde inferior (da volumen de "disco grueso")
    for y in range(cy - 25, cy + 26):
        for x in range(cx - 31, cx + 32):
            if c.opaque(x, y):
                dx = (x - cx) / 31.0
                dy = (y - cy) / 25.0
                if dx * dx + dy * dy <= 1.0 and dy > 0.45:
                    c.put(x, y, corn_d)
    # canto tostado en todo el borde (marca de asado)
    for ang_i in range(72):
        a = ang_i / 72.0 * 2 * math.pi
        ex = cx + int(round(30 * math.cos(a)))
        ey = cy + int(round(24 * math.sin(a)))
        if c.opaque(ex, ey):
            c.put(ex, ey, toast)
    # brillo arriba-izquierda
    c.ellipse(cx - 10, cy - 11, 11, 7, corn_hi)
    # queso derretido rebosando por la ABERTURA del centro (banda clara + goteo)
    # banda de queso que sale por la grieta horizontal del medio
    for y in range(cy - 3, cy + 7):
        for x in range(cx - 24, cx + 25):
            dx = (x - cx) / 25.0
            dy = (y - (cy + 1)) / 6.0
            if dx * dx + dy * dy <= 1.0:
                c.put(x, y, cheese)
    # brillo del queso
    for x in range(cx - 18, cx + 10):
        c.put(x, cy - 1, cheese_hi)
        c.put(x, cy, cheese_hi)
    # sombra de la grieta (línea tostada arriba y abajo de la banda)
    c.line(cx - 23, cy - 3, cx + 23, cy - 3, toast)
    c.line(cx - 22, cy + 7, cx + 22, cy + 7, corn_d)
    # goterones de queso colgando por el borde (gotas gordas, claramente queso)
    for (gx, gl) in [(-15, 6), (-5, 10), (6, 8), (16, 5)]:
        c.rect(cx + gx - 2, cy + 6, cx + gx + 2, cy + 6 + gl, cheese)
        c.ellipse(cx + gx, cy + 8 + gl, 4, 4, cheese)      # gota gorda al final
        c.vline(cx + gx - 2, cy + 6, cy + 7 + gl, cheese_hi)
        c.vline(cx + gx + 2, cy + 6, cy + 7 + gl, cheese_d)
        c.put(cx + gx - 1, cy + 8 + gl, cheese_hi)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 3: doritos (paquete)
def doritos():
    c = Canvas(SIZE, SIZE)
    bag = (196, 32, 36, 255)       # bolsa roja
    bag_d = (150, 20, 26, 255)
    bag_hi = (236, 70, 64, 255)
    silver = (206, 210, 216, 255)  # franja superior sellada
    silver_d = (150, 156, 164, 255)
    chip = (246, 198, 70, 255)     # triángulo de nacho
    chip_d = (206, 156, 44, 255)
    chip_hi = (252, 224, 130, 255)

    # bolsa (rectángulo con sellos dentados arriba y abajo)
    x0, x1, y0, y1 = 24, 72, 16, 84
    for y in range(y0, y1):
        for x in range(x0, x1):
            rel = (x - 48) / float((x1 - x0) / 2)
            col = bag_hi if rel < -0.5 else (bag if rel < 0.45 else bag_d)
            c.put(x, y, col)
    # sellos dentados (arriba y abajo) en plateado
    for x in range(x0, x1):
        top = y0 + (1 if (x // 3) % 2 == 0 else 3)
        bot = y1 - 1 - (1 if (x // 3) % 2 == 0 else 3)
        c.vline(x, y0, top, silver)
        c.vline(x, bot, y1 - 1, silver_d)
    # reflejo diagonal brillante de la bolsa
    for i in range(30):
        c.put(30 + i, 24 + i // 2, bag_hi)
        c.put(31 + i, 24 + i // 2, bag_hi)
    # un nacho grande saliendo por arriba (triángulo)
    tri = [(48, 8), (36, 30), (60, 30)]
    c.poly(tri, chip)
    c.poly([(48, 12), (40, 28), (56, 28)], chip_hi)
    c.line(48, 10, 42, 28, chip_d)
    c.line(48, 10, 54, 28, chip_d)
    # chispitas de condimento en el nacho
    for (dx, dy) in [(-3, 22), (2, 20), (0, 25), (-6, 26), (5, 25)]:
        c.put(48 + dx, dy, chip_d)
    # "letra" sugerida en la bolsa (una D amarilla simple)
    c.rect(40, 50, 42, 66, chip)
    c.rect(42, 50, 52, 52, chip)
    c.rect(42, 64, 52, 66, chip)
    c.rect(50, 52, 52, 64, chip)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 4: gomitas
def gomitas():
    c = Canvas(SIZE, SIZE)
    # ositos de goma de colores, translúcidos y brillantes.
    bears = [
        (34, 42, (236, 64, 72, 255), (255, 140, 140, 255)),    # rojo
        (58, 36, (90, 200, 96, 255), (170, 245, 170, 255)),    # verde
        (46, 58, (250, 196, 50, 255), (255, 232, 140, 255)),   # amarillo
        (66, 62, (90, 150, 240, 255), (170, 200, 250, 255)),   # azul
        (30, 66, (210, 110, 230, 255), (240, 190, 250, 255)),  # morado
    ]
    for (bx, by, col, hi) in bears:
        _bear(c, bx, by, col, hi)
    c.outline(OUTLINE)
    return c


def _bear(c, bx, by, col, hi):
    """Osito de goma pequeño (~18 px): cabeza, orejas, cuerpo, bracitos, brillo."""
    dk = tuple(max(0, v - 50) if i < 3 else v for i, v in enumerate(col))
    # cuerpo
    c.ellipse(bx, by + 5, 6, 7, col)
    # cabeza
    c.ellipse(bx, by - 4, 5, 5, col)
    # orejas
    c.ellipse(bx - 4, by - 8, 2, 2, col)
    c.ellipse(bx + 4, by - 8, 2, 2, col)
    # bracitos y piernitas
    c.ellipse(bx - 6, by + 3, 2.5, 2.5, col)
    c.ellipse(bx + 6, by + 3, 2.5, 2.5, col)
    c.ellipse(bx - 4, by + 11, 2.5, 2.5, col)
    c.ellipse(bx + 4, by + 11, 2.5, 2.5, col)
    # sombra inferior
    c.ellipse(bx + 1, by + 7, 4, 4, dk)
    # ojitos + hocico
    c.put(bx - 2, by - 4, (40, 30, 30, 255))
    c.put(bx + 2, by - 4, (40, 30, 30, 255))
    c.put(bx, by - 2, dk)
    # brillo gelatinoso
    c.ellipse(bx - 2, by + 2, 2, 3, hi)
    c.put(bx - 3, by - 6, hi)


# ------------------------------------------------------------------ main
SNACKS = [
    ("snack_agua", botella_agua),
    ("snack_salchipapa", salchipapa),
    ("snack_arepa", arepa),
    ("snack_doritos", doritos),
    ("snack_gomitas", gomitas),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    preview = "--preview" in sys.argv
    prev_dir = "/projects/sandbox/.preview"
    if preview:
        os.makedirs(prev_dir, exist_ok=True)
    bg = [(60, 60, 70, 255), (80, 80, 92, 255)]
    for name, fn in SNACKS:
        canvas = fn()
        path = os.path.join(OUT, name + ".png")
        canvas.save(path)
        print("%s -> %dx%d" % (name, SIZE, SIZE))
        if preview:
            w, h, px = upscale(canvas.w, canvas.h, canvas.px, 6, bg=bg)
            write_png(os.path.join(prev_dir, name + "_x6.png"), w, h, px)


if __name__ == "__main__":
    main()
