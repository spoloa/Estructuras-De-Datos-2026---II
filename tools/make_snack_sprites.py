#!/usr/bin/env python3
"""Genera los 5 sprites de SNACK que reemplazan a los pedazos de llave del campus.

Cada snack es un PNG RGBA de 96x96, pixel art nítido (sin antialias), con contorno
oscuro de 1 px por fuera (igual que la tanqueta/Cachaza). Solo usa la librería
estándar a través de tools/pixpng.py (determinista: mismo PNG en cada ejecución).

Los 5 snacks (el orden es el de KeyPiece.snack_index 0..4), fieles a las marcas
colombianas reales:
  0 Agua Cristal (botella)   1 salchipapa   2 arepa con queso
  3 bolsa de Doritos nacho   4 bolsa de gomitas Trululu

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


# ------------------------------------------------------------------ 0: Agua Cristal (botella)
def botella_agua():
    c = Canvas(SIZE, SIZE)
    cx = 48
    water = (150, 214, 240, 255)
    water_d = (104, 182, 220, 255)
    water_hi = (206, 238, 252, 255)
    plastic = (224, 242, 250, 255)
    plastic_hi = (248, 253, 255, 255)
    cap = (54, 138, 214, 255)       # tapa azul Cristal
    cap_d = (34, 96, 162, 255)
    cap_hi = (130, 190, 240, 255)
    label = (248, 250, 253, 255)    # etiqueta blanca
    label_blue = (28, 108, 196, 255)  # franja azul Cristal
    txt = (28, 108, 196, 255)

    # Perfil de la botella por fila (half-width). Botella alta y esbelta.
    def hw(y):
        if y < 10 or y >= 90:
            return None
        if y < 16:            # tapa
            return 9
        if y < 22:            # cuello estrecho
            return 6
        if y < 32:            # hombro que se abre
            t = (y - 22) / 10.0
            return int(round(6 + 14 * (t * t * (3 - 2 * t))))
        if y < 84:            # cuerpo recto
            return 20
        return 20 - (y - 84) * 3  # base recogida

    for y in range(10, 90):
        w = hw(y)
        if w is None or w <= 0:
            continue
        for x in range(cx - w, cx + w + 1):
            rel = (x - cx) / float(w)
            if y < 16:  # tapa azul con estrías
                col = cap_hi if rel < -0.35 else (cap if rel < 0.5 else cap_d)
            elif y < 22:  # cuello plástico
                col = plastic_hi if rel < -0.2 else plastic
            else:
                # plástico transparente con agua: reflejo claro a la izquierda.
                if -0.65 <= rel <= -0.4:
                    col = plastic_hi
                elif rel < -0.75:
                    col = water_d
                elif rel < -0.1:
                    col = water_hi
                elif rel < 0.55:
                    col = water
                else:
                    col = water_d
            c.put(x, y, col)
    # estrías verticales de la tapa
    for sx in (cx - 5, cx, cx + 5):
        c.vline(sx, 11, 15, cap_d)
    # anillo del cuello
    for x in range(cx - 7, cx + 8):
        c.put(x, 16, cap_d)
    # surcos de agarre del cuerpo (dos pliegues horizontales)
    for gy in (70, 76):
        w = hw(gy)
        for x in range(cx - w, cx + w + 1):
            c.put(x, gy, water_d)
        c.put(cx - w + 1, gy - 1, water_hi)
    # etiqueta azul con "CRISTAL" sugerido en blanco
    ly0, ly1 = 44, 62
    c.rect(cx - 20, ly0, cx + 20, ly1, label_blue)
    c.rect(cx - 20, ly0, cx + 20, ly0 + 1, label)       # filo blanco arriba
    c.rect(cx - 20, ly1 - 1, cx + 20, ly1, label)       # filo blanco abajo
    # "CRISTAL": 7 bloquecitos blancos (letras sugeridas) centrados
    word_y = 50
    letters_x = [cx - 18, cx - 13, cx - 8, cx - 3, cx + 2, cx + 7, cx + 12]
    for lx in letters_x:
        c.rect(lx, word_y, lx + 2, word_y + 4, label)
        c.put(lx + 1, word_y + 2, label_blue)            # hueco para que lea "letra"
    # gotita/onda azul clara bajo el texto (identidad de agua)
    c.line(cx - 10, word_y + 7, cx + 10, word_y + 7, (120, 190, 235, 255))
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 1: salchipapa
def salchipapa():
    c = Canvas(SIZE, SIZE)
    tray = (236, 214, 170, 255)   # bandeja de cartón
    tray_d = (196, 168, 120, 255)
    tray_hi = (250, 236, 206, 255)
    fry = (244, 206, 96, 255)     # papa a la francesa
    fry_d = (204, 158, 52, 255)
    fry_hi = (252, 232, 150, 255)
    saus = (222, 96, 78, 255)     # salchicha rosada
    saus_d = (176, 62, 50, 255)
    saus_hi = (244, 148, 128, 255)
    ketchup = (208, 36, 32, 255)
    mustard = (248, 204, 36, 255)
    garlic = (250, 250, 240, 255)  # salsa de ajo blanca

    # bandeja trapezoidal baja (ancha arriba)
    top_y, bot_y = 66, 86
    for y in range(top_y, bot_y):
        t = (y - top_y) / float(bot_y - top_y)
        w = int(round(34 - 10 * t))
        for x in range(48 - w, 48 + w + 1):
            rel = (x - 48) / float(w)
            col = tray_hi if rel < -0.6 else (tray if rel < 0.55 else tray_d)
            c.put(x, y, col)
    for x in range(48 - 34, 48 + 34 + 1):  # borde superior de la bandeja
        c.put(x, top_y - 1, tray_hi)
        c.put(x, top_y, tray)

    # montaña de papas: muchos palitos inclinados y cruzados saliendo de la bandeja.
    fries = [
        (-24, 64, -20, 34), (-18, 64, -22, 30), (-14, 64, -8, 28),
        (-9, 64, -14, 26), (-4, 64, -2, 24), (0, 64, -7, 22),
        (4, 64, 9, 26), (9, 64, 2, 24), (13, 64, 18, 28),
        (18, 64, 12, 30), (23, 64, 21, 34), (-11, 64, 6, 20),
    ]
    for (bx0, by0, bx1, by1) in fries:
        x0, y0, x1, y1 = 48 + bx0, by0, 48 + bx1, by1
        c.line(x0, y0, x1, y1, fry)
        c.line(x0 - 1, y0, x1 - 1, y1, fry_hi)   # cara iluminada
        c.line(x0 + 1, y0, x1 + 1, y1, fry_d)    # cara en sombra
        c.put(x1, y1, fry_hi)                      # puntita clara
    # rodajas de salchicha encima (óvalos marcados, color salchicha)
    for (sx, sy) in [(-14, 44), (-2, 38), (9, 46), (17, 40), (3, 52), (-8, 54)]:
        c.ellipse(48 + sx, sy, 5, 4, saus_d)
        c.ellipse(48 + sx, sy, 4, 3, saus)
        c.put(48 + sx - 1, sy - 1, saus_hi)
    # chorros de salsa en zig-zag sobre todo el montón.
    def squiggle(pts, col):
        for i in range(len(pts) - 1):
            ax, ay = pts[i]
            bxp, byp = pts[i + 1]
            c.line(48 + ax, ay, 48 + bxp, byp, col)
            c.line(48 + ax, ay + 1, 48 + bxp, byp + 1, col)
    squiggle([(-20, 40), (-8, 46), (2, 38), (14, 46), (22, 38)], ketchup)
    squiggle([(-18, 50), (-6, 42), (6, 50), (18, 42)], mustard)
    squiggle([(-14, 36), (-2, 44), (10, 34)], garlic)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 2: arepa con queso
def arepa():
    c = Canvas(SIZE, SIZE)
    corn = (226, 198, 120, 255)    # masa de maíz asada (beige-dorado, da contraste al queso)
    corn_d = (188, 158, 84, 255)
    corn_hi = (242, 222, 160, 255)
    toast = (204, 150, 76, 255)    # tostado dorado del asado
    toast_d = (150, 100, 46, 255)  # marca de parrilla más oscura
    cheese = (255, 252, 226, 255)  # queso derretido blanco-cremoso
    cheese_d = (242, 228, 168, 255)
    cheese_hi = (255, 255, 252, 255)

    cx, cy = 48, 49
    rx, ry = 32, 26
    # disco de arepa (gordito)
    c.ellipse(cx, cy, rx, ry, corn)
    # volumen: borde inferior más oscuro
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            if c.opaque(x, y):
                dx = (x - cx) / float(rx)
                dy = (y - cy) / float(ry)
                if dx * dx + dy * dy <= 1.0 and dy > 0.4:
                    c.put(x, y, corn_d)
    # brillo arriba-izquierda
    c.ellipse(cx - 11, cy - 12, 12, 7, corn_hi)
    # MARCAS DE PARRILLA: líneas diagonales doradas/tostadas que cruzan la cara superior.
    for off in (-20, -10, 0, 10, 20):
        for t in range(0, 44):
            x = cx - 20 + off + t
            y = cy - 14 + t
            if c.opaque(x, y):
                dx = (x - cx) / float(rx)
                dy = (y - cy) / float(ry)
                if dx * dx + dy * dy <= 0.85 and dy < 0.3:
                    c.put(x, y, toast if (t % 2 == 0) else toast_d)
    # canto tostado del borde (asado)
    for ang_i in range(96):
        a = ang_i / 96.0 * 2 * math.pi
        ex = cx + int(round((rx - 1) * math.cos(a)))
        ey = cy + int(round((ry - 1) * math.sin(a)))
        if c.opaque(ex, ey):
            c.put(ex, ey, toast_d)
    # QUESO DERRETIDO: banda clara y gruesa rebosando por la grieta del medio.
    for y in range(cy - 4, cy + 9):
        for x in range(cx - 27, cx + 28):
            dx = (x - cx) / 27.0
            dy = (y - (cy + 2)) / 8.0
            if dx * dx + dy * dy <= 1.0:
                c.put(x, y, cheese)
    # borde inferior del queso en tono crema más marcado (lee como queso, no masa)
    for x in range(cx - 24, cx + 25):
        dx = (x - cx) / 24.0
        yb = int(cy + 2 + 7 * math.sqrt(max(0.0, 1.0 - dx * dx)))
        c.put(x, yb, cheese_d)
        c.put(x, yb - 1, cheese_d)
    for x in range(cx - 21, cx + 14):     # brillo del queso
        c.put(x, cy - 2, cheese_hi)
        c.put(x, cy - 1, cheese_hi)
    c.line(cx - 26, cy - 4, cx + 26, cy - 4, toast_d)  # sombra de la grieta
    # HILOS DE QUESO estirándose: colgajos gruesos por el borde inferior.
    for (gx, gl, gw) in [(-18, 8, 2), (-7, 13, 2), (4, 10, 2), (15, 12, 2), (23, 6, 1)]:
        c.rect(cx + gx - gw, cy + 8, cx + gx + gw, cy + 8 + gl, cheese)
        c.ellipse(cx + gx, cy + 9 + gl, gw + 2, gw + 2, cheese)     # goterón gordo al final
        c.vline(cx + gx - gw, cy + 8, cy + 8 + gl, cheese_hi)
        c.vline(cx + gx + gw, cy + 8, cy + 8 + gl, cheese_d)
    # hilos finos estirándose hacia arriba (queso que se despega al partir la arepa)
    c.line(cx - 11, cy + 1, cx - 13, cy - 8, cheese)
    c.line(cx + 9, cy + 1, cx + 12, cy - 9, cheese)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 3: bolsa de Doritos Nacho
def doritos():
    c = Canvas(SIZE, SIZE)
    bag = (214, 32, 42, 255)        # rojo Doritos
    bag_d = (164, 20, 30, 255)
    bag_hi = (240, 78, 76, 255)
    seal = (150, 156, 164, 255)     # sello plateado
    seal_hi = (200, 206, 212, 255)
    black = (24, 20, 24, 255)       # triángulo del logo
    chip = (232, 168, 60, 255)      # nacho naranja
    chip_d = (196, 128, 40, 255)
    chip_hi = (248, 200, 104, 255)
    white = (248, 248, 250, 255)

    # bolsa: rectángulo vertical con sellos dentados arriba y abajo.
    x0, x1, y0, y1 = 22, 74, 12, 80
    for y in range(y0, y1):
        for x in range(x0, x1):
            rel = (x - 48) / float((x1 - x0) / 2)
            col = bag_hi if rel < -0.55 else (bag if rel < 0.45 else bag_d)
            c.put(x, y, col)
    # sellos dentados (franjas plateadas con zig-zag)
    for x in range(x0, x1):
        d = 2 if (x // 2) % 2 == 0 else 4
        c.vline(x, y0, y0 + d, seal)
        c.vline(x, y1 - 1 - d, y1 - 1, seal)
        c.put(x, y0, seal_hi)
    # reflejo diagonal de la bolsa
    for i in range(26):
        c.put(28 + i, 20 + i // 2, bag_hi)
        c.put(29 + i, 20 + i // 2, bag_hi)
    # LOGO: triángulo negro característico (apunta hacia abajo) arriba del centro.
    tri = [(36, 20), (60, 20), (48, 40)]
    c.poly(tri, black)
    # borde interior naranja del triángulo (como el empaque)
    c.line(36, 20, 48, 40, chip)
    c.line(60, 20, 48, 40, chip)
    c.line(36, 20, 60, 20, chip)
    # "DORITOS" sugerido: letras blancas en una franja bajo el triángulo.
    word_y = 46
    for i in range(7):
        lx = 28 + i * 6
        c.rect(lx, word_y, lx + 3, word_y + 6, white)
        c.put(lx + 1, word_y + 2, bag)   # hueco para sugerir letra
        c.put(lx + 2, word_y + 4, bag)
    # NACHOS triangulares naranjas asomando por abajo.
    for base in [(30, 46), (48, 54), (66, 46)]:
        bxp, half = base
        tip_y = 78
        pts = [(bxp - half + 48 - 48, 68), (bxp + half + 48 - 48, 68), (bxp, tip_y)]
        # (simplificado) nacho como triángulo apuntando abajo
        tri_n = [(bxp - 10, 66), (bxp + 10, 66), (bxp, 80)]
        c.poly(tri_n, chip)
        c.line(bxp - 10, 66, bxp, 80, chip_d)
        c.line(bxp + 10, 66, bxp, 80, chip_d)
        c.line(bxp - 10, 66, bxp + 10, 66, chip_hi)
        # chispitas de condimento
        for (dx, dy) in [(-3, 70), (2, 71), (0, 74), (-5, 72), (4, 73)]:
            c.put(bxp + dx, dy, chip_d)
    c.outline(OUTLINE)
    return c


# ------------------------------------------------------------------ 4: bolsa de gomitas Trululu
def gomitas():
    c = Canvas(SIZE, SIZE)
    bag = (128, 66, 196, 255)       # empaque morado
    bag_d = (92, 44, 150, 255)
    bag_hi = (170, 108, 228, 255)
    blue = (64, 120, 224, 255)      # parte baja azulada
    band = (250, 212, 48, 255)      # franja amarilla superior
    band_d = (214, 168, 30, 255)
    seal = (150, 156, 164, 255)
    seal_hi = (204, 210, 216, 255)
    white = (250, 250, 252, 255)
    # colores de gomitas
    g_red = (236, 60, 70, 255)
    g_grn = (92, 204, 98, 255)
    g_yel = (250, 208, 56, 255)
    g_blu = (82, 150, 240, 255)

    x0, x1, y0, y1 = 20, 76, 12, 82
    # fondo de la bolsa: morado arriba, azul hacia abajo.
    for y in range(y0, y1):
        for x in range(x0, x1):
            rel = (x - 48) / float((x1 - x0) / 2)
            if y < 52:
                base = bag
                hi = bag_hi
                dk = bag_d
            else:
                t = (y - 52) / float(y1 - 52)
                base = tuple(int(bag[i] + (blue[i] - bag[i]) * t) for i in range(3)) + (255,)
                hi = base
                dk = base
            col = hi if rel < -0.55 else (base if rel < 0.45 else dk)
            c.put(x, y, col)
    # FRANJA AMARILLA superior
    c.rect(x0, y0, x1 - 1, y0 + 9, band)
    for x in range(x0, x1):
        c.put(x, y0 + 9, band_d)
    # sellos dentados
    for x in range(x0, x1):
        d = 2 if (x // 2) % 2 == 0 else 4
        c.vline(x, y0, y0 + d, seal)
        c.vline(x, y1 - 1 - d, y1 - 1, seal)
        c.put(x, y1 - 1, seal_hi)
    # "TRULULU" sugerido en blanco sobre la franja amarilla.
    word_y = y0 + 3
    for i in range(7):
        lx = 26 + i * 6
        c.rect(lx, word_y, lx + 3, word_y + 4, white)
        c.put(lx + 1, word_y + 1, band)
    # reflejo diagonal
    for i in range(22):
        c.put(26 + i, 30 + i // 2, bag_hi)
    # GOMITAS (ositos) de colores visibles en la ventana del empaque.
    bears = [
        (36, 42, g_red), (58, 44, g_grn),
        (34, 62, g_yel), (60, 64, g_blu),
        (47, 54, g_red),
    ]
    for (bx, by, col) in bears:
        _bear(c, bx, by, col)
    c.outline(OUTLINE)
    return c


def _bear(c, bx, by, col):
    """Osito de goma pequeño: cabeza, orejas, cuerpo, brillo gelatinoso."""
    dk = tuple(max(0, v - 55) if i < 3 else v for i, v in enumerate(col))
    hi = tuple(min(255, v + 70) if i < 3 else v for i, v in enumerate(col))
    c.ellipse(bx, by + 4, 5, 6, col)        # cuerpo
    c.ellipse(bx, by - 4, 4, 4, col)        # cabeza
    c.ellipse(bx - 3, by - 7, 2, 2, col)    # orejas
    c.ellipse(bx + 3, by - 7, 2, 2, col)
    c.ellipse(bx - 5, by + 2, 2, 2, col)    # bracitos
    c.ellipse(bx + 5, by + 2, 2, 2, col)
    c.ellipse(bx - 3, by + 9, 2, 2, col)    # piernitas
    c.ellipse(bx + 3, by + 9, 2, 2, col)
    c.ellipse(bx + 1, by + 6, 3, 3, dk)     # sombra inferior
    c.put(bx - 2, by - 4, (40, 30, 30, 255))  # ojitos
    c.put(bx + 2, by - 4, (40, 30, 30, 255))
    c.ellipse(bx - 2, by + 1, 1.5, 2, hi)   # brillo
    c.put(bx - 2, by - 6, hi)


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
