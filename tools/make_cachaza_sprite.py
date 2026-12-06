#!/usr/bin/env python3
"""Genera el sprite de la Cachaza (botella de cachaca tipo "Corote") como PNG 128x128 RGBA.

Pixel art NITIDO: se dibuja sobre una rejilla de pixeles enteros, sin
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria
estandar (zlib + struct), igual de reproducible cada vez que se ejecuta
(un LCG propio da el "ruido" del liquido, sin tocar el random global).

La botella real (fotos de referencia) es una garrafa de plastico/vidrio
TRANSPARENTE e incoloro (el liquido se ve casi como agua, con reflejos
verticales claros), con costillas/gajos verticales y base abombada tipo
barril, tapa de rosca AMARILLA gruesa arriba y una ETIQUETA AMARILLA grande
al centro: arriba la palabra "CACHACA", al centro un BARRIL de madera con
hojas de CANA verdes a los lados, y abajo el nombre "Corote" en ROJO.

Salida:
  assets/items/Cachaza.png -> botella transparente con tapa y etiqueta amarillas.

Uso: python3 tools/make_cachaza_sprite.py
"""
import os
import struct
import zlib

SIZE = 128  # mismo tamano que assets/items/Machete.png y Bate.png (128x128).

# --- Paleta (RGBA, 0-255). Sin medios tonos en el borde: pixel art nitido. ---
TRANSPARENT = (0, 0, 0, 0)
OUTLINE = (26, 22, 34, 255)          # contorno oscuro de toda la silueta.

# Vidrio/plastico TRANSPARENTE e incoloro: grises muy claros, casi blancos,
# con un leve tinte frio. Los reflejos verticales son blancos.
GLASS_SHADE = (176, 190, 196, 255)   # sombra lateral del vidrio claro.
GLASS_BODY = (210, 222, 226, 255)    # cuerpo del vidrio (claro).
GLASS_LIGHT = (232, 240, 242, 255)   # reflejo general claro.
GLASS_HI = (252, 254, 255, 255)      # brillo vertical fuerte (franja blanca).

# Liquido casi transparente (aguardiente), tinte calido muy leve.
LIQ_SHADE = (224, 224, 206, 255)
LIQ_BODY = (240, 240, 224, 255)
LIQ_LIGHT = (250, 250, 240, 255)

# Etiqueta amarilla.
LABEL_YELLOW = (244, 206, 46, 255)
LABEL_DARK = (190, 150, 24, 255)     # borde/sombra de la etiqueta.
LABEL_HI = (252, 230, 112, 255)      # brillo de la etiqueta.
LABEL_TEXT = (96, 70, 16, 255)       # "CACHACA" y textos finos oscuros.
LABEL_RED = (206, 44, 36, 255)       # nombre "Corote" en rojo.
LABEL_RED_DK = (150, 26, 22, 255)    # sombra del rojo.

# Barril de la etiqueta (madera) + hojas de cana.
WOOD = (158, 104, 46, 255)
WOOD_DK = (112, 70, 28, 255)
WOOD_HI = (196, 142, 74, 255)
HOOP = (74, 54, 30, 255)             # aros del barril.
LEAF = (86, 160, 58, 255)
LEAF_DK = (52, 118, 40, 255)

# Tapa / cuello amarillos (amarillo-naranja fuerte).
CAP_YELLOW = (244, 180, 24, 255)
CAP_DARK = (184, 120, 10, 255)
CAP_HI = (252, 216, 90, 255)


def new_canvas():
    return [[TRANSPARENT for _ in range(SIZE)] for _ in range(SIZE)]


def put(px, x, y, color):
    if 0 <= x < SIZE and 0 <= y < SIZE:
        px[y][x] = color


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    out_dir = os.path.join(root, "assets", "items")
    os.makedirs(out_dir, exist_ok=True)

    px = new_canvas()
    _draw_bottle(px)
    path = os.path.join(out_dir, "Cachaza.png")
    _write_png(path, px)
    print("Cachaza.png -> {}x{}".format(SIZE, SIZE))


# --- Geometria vertical de la botella (en pixeles enteros) ---------------------
# La botella esta centrada horizontalmente (cx=64) y es una silueta simetrica.
# Deja margen transparente arriba/abajo/lados (se recorta por contenido).
CX = 64
CAP_TOP = 12      # arriba de la tapa.
CAP_BOTTOM = 26   # fin de la tapa / inicio del cuello.
NECK_BOTTOM = 36  # fin del cuello / inicio del hombro.
SHOULDER_BOTTOM = 56  # fin del hombro redondeado.
BODY_BOTTOM = 116 # base abombada de la botella.

CAP_HALF = 11     # media anchura de la tapa (rosca ancha).
NECK_HALF = 7     # media anchura del cuello corto.
SHOULDER_HALF = 24  # media anchura maxima del hombro.

# Nivel del liquido dentro de la botella.
LIQUID_TOP = 44

# Etiqueta en el centro del cuerpo.
LABEL_TOP = 64
LABEL_BOTTOM = 102
LABEL_MARGIN = 4  # margen respecto al borde del cuerpo.

# Franja de brillo vertical (reflejo blanco) a la izquierda del centro.
HI_LO = -0.58
HI_HI = -0.40


def _half_width(y):
    """Media anchura de la silueta a la altura y (o None si fuera de la botella).

    Base abombada tipo barril: el cuerpo se ensancha hacia el centro-bajo y
    se estrecha un poco cerca de la base, con hombros redondeados arriba.
    """
    if y < CAP_TOP or y >= BODY_BOTTOM:
        return None
    if y < CAP_BOTTOM:
        return CAP_HALF
    if y < NECK_BOTTOM:
        return NECK_HALF
    if y < SHOULDER_BOTTOM:
        # Hombro redondeado: interpola suave del cuello al cuerpo.
        t = (y - NECK_BOTTOM) / float(SHOULDER_BOTTOM - NECK_BOTTOM)
        t = t * t * (3 - 2 * t)  # smoothstep -> hombro curvo.
        return int(round(NECK_HALF + (SHOULDER_HALF - NECK_HALF) * t))
    # Cuerpo abombado: barril. Mas ancho en el medio-bajo, base un poco mas
    # estrecha que el punto mas ancho.
    span = BODY_BOTTOM - SHOULDER_BOTTOM
    t = (y - SHOULDER_BOTTOM) / float(span)  # 0 arriba del cuerpo .. 1 base.
    # Curva: ancho crece hasta ~60% y baja un poco hacia la base.
    bulge = SHOULDER_HALF + 3.0 * (1.0 - (2.0 * t - 0.62) ** 2 / 0.62 ** 2)
    if t > 0.9:  # ligero achaflanado de la base.
        bulge -= (t - 0.9) * 40.0
    return max(NECK_HALF, int(round(bulge)))


def _draw_bottle(px):
    seed = 20240607  # LCG propio reproducible para el ruido del liquido.

    for y in range(CAP_TOP, BODY_BOTTOM):
        hw = _half_width(y)
        if hw is None:
            continue
        is_cap = y < CAP_BOTTOM
        for x in range(CX - hw, CX + hw + 1):
            rel = (x - CX) / float(hw)  # -1 (izq) .. +1 (der).
            seed = (1103515245 * seed + 12345) & 0x7FFFFFFF
            noise = seed % 9

            if is_cap:
                c = _cap_color(rel)
            else:
                c = _glass_color(rel, y, hw, noise)
            put(px, x, y, c)

    _draw_ribs(px)
    _draw_label(px)
    _draw_cap_ring(px)
    _outline_silhouette(px, OUTLINE)


def _cap_color(rel):
    """Tapa de rosca amarilla con brillo a la izquierda y sombra a la derecha."""
    if rel <= -0.6:
        return CAP_HI
    if rel <= 0.45:
        return CAP_YELLOW
    if rel <= 0.75:
        return CAP_DARK
    return CAP_DARK


def _glass_color(rel, y, hw, noise):
    """Color del vidrio/liquido claro. Franja de luz blanca vertical a la izq."""
    below_liquid = y >= LIQUID_TOP
    # Franja de brillo vertical (reflejo blanco de botella).
    if HI_LO <= rel <= HI_HI:
        return GLASS_HI
    # Segundo reflejo fino a la derecha.
    if 0.28 <= rel <= 0.40:
        return GLASS_LIGHT

    if below_liquid:
        if rel <= -0.78:
            return LIQ_SHADE
        if rel <= -0.1:
            return LIQ_LIGHT
        if rel <= 0.55:
            return LIQ_BODY if noise else LIQ_LIGHT
        if rel <= 0.8:
            return LIQ_SHADE if noise < 3 else LIQ_BODY
        return LIQ_SHADE
    # Zona de vidrio sobre el nivel del liquido (hombro/cuello), mas clara.
    if rel <= -0.78:
        return GLASS_SHADE
    if rel <= -0.1:
        return GLASS_LIGHT
    if rel <= 0.55:
        return GLASS_BODY
    if rel <= 0.8:
        return GLASS_SHADE if noise < 3 else GLASS_BODY
    return GLASS_SHADE


def _draw_ribs(px):
    """Costillas/gajos verticales: franjas finas de sombra que sugieren acanaladuras.

    Se dibujan como columnas de sombra a intervalos regulares en el cuerpo,
    respetando la silueta y saltandose la franja de brillo principal.
    """
    rib_rels = (-0.85, -0.05, 0.18, 0.62, 0.88)
    for y in range(SHOULDER_BOTTOM, BODY_BOTTOM):
        hw = _half_width(y)
        if hw is None:
            continue
        below_liquid = y >= LIQUID_TOP
        for rr in rib_rels:
            x = CX + int(round(rr * hw))
            rel = (x - CX) / float(hw)
            if HI_LO <= rel <= HI_HI:
                continue  # no pisar el reflejo blanco principal.
            if px[y][x][3] == 0:
                continue
            shade = LIQ_SHADE if below_liquid else GLASS_SHADE
            put(px, x, y, shade)


def _draw_label(px):
    """Etiqueta amarilla centrada y reconocible: palabra arriba, barril de cana
    al centro y nombre rojo abajo, con borde oscuro y brillo superior."""
    # Fondo de la etiqueta con borde y brillo.
    for y in range(LABEL_TOP, LABEL_BOTTOM):
        hw = _half_width(y)
        if hw is None:
            continue
        lx0 = CX - hw + LABEL_MARGIN
        lx1 = CX + hw - LABEL_MARGIN
        for x in range(lx0, lx1 + 1):
            if y <= LABEL_TOP + 1 or y >= LABEL_BOTTOM - 2 or x <= lx0 or x >= lx1:
                put(px, x, y, LABEL_DARK)          # borde oscuro.
            elif y <= LABEL_TOP + 3:
                put(px, x, y, LABEL_HI)            # brillo arriba.
            else:
                put(px, x, y, LABEL_YELLOW)

    _draw_label_word(px)
    _draw_label_barrel(px)
    _draw_label_name(px)
    _draw_label_side_text(px)


def _label_bounds(y):
    """Rango horizontal interior de la etiqueta a la altura y."""
    hw = _half_width(y)
    if hw is None:
        return None
    return (CX - hw + LABEL_MARGIN + 2, CX + hw - LABEL_MARGIN - 2)


def _draw_label_word(px):
    """Palabra oscura 'CACHACA' arriba, sugerida con barritas finas."""
    row = LABEL_TOP + 6
    b = _label_bounds(row)
    if b is None:
        return
    lx0, lx1 = b
    # Centrar una tira de letras-barras cubriendo el ancho interior.
    x = lx0 + 3
    letters = 0
    while x < lx1 - 2 and letters < 7:
        for dx in range(2):  # cada "letra" = barra de 2px.
            put(px, x + dx, row, LABEL_TEXT)
            put(px, x + dx, row + 1, LABEL_TEXT)
        x += 4  # hueco entre letras.
        letters += 1


def _draw_label_barrel(px):
    """Barril de madera al centro con dos hojas de cana verdes a los lados."""
    cy = (LABEL_TOP + LABEL_BOTTOM) // 2 - 1
    bw = 7   # media anchura del barril.
    bh = 8   # media altura del barril.
    for yy in range(cy - bh, cy + bh + 1):
        # Los lados del barril se curvan (mas ancho al centro).
        t = abs(yy - cy) / float(bh)
        w = int(round(bw * (1.0 - 0.28 * t)))
        for xx in range(CX - w, CX + w + 1):
            relx = (xx - CX) / float(max(1, w))
            if abs(yy - (cy - bh)) <= 0 or abs(yy - (cy + bh)) <= 0:
                c = WOOD_DK                      # tapas del barril.
            elif yy in (cy - bh + 1, cy, cy + bh - 1):
                c = HOOP                         # aros horizontales.
            elif relx <= -0.55:
                c = WOOD_HI                      # luz izquierda.
            elif relx >= 0.55:
                c = WOOD_DK                      # sombra derecha.
            else:
                c = WOOD
            put(px, xx, yy, c)

    # Dos hojas de cana verdes saliendo por arriba a los lados del barril.
    _leaf(px, CX - bw - 1, cy - bh + 1, -1)
    _leaf(px, CX + bw + 1, cy - bh + 1, +1)


def _leaf(px, x0, y0, direction):
    """Hoja de cana: una tira diagonal verde que sube y se aleja del centro."""
    x, y = x0, y0
    for i in range(7):
        put(px, x, y, LEAF)
        put(px, x, y + 1, LEAF_DK)
        if i % 2 == 0:
            put(px, x + direction, y, LEAF)
        x += direction
        y -= 1


def _draw_label_name(px):
    """Nombre 'Corote' en rojo, grande, en la parte baja de la etiqueta."""
    row0 = LABEL_BOTTOM - 10
    for dy in range(5):
        row = row0 + dy
        b = _label_bounds(row)
        if b is None:
            continue
        lx0, lx1 = b
        x = lx0 + 2
        while x <= lx1 - 2:
            # Bloque rojo con sombra abajo, dejando pequenos huecos (letras).
            if (x - lx0) % 5 != 4:
                put(px, x, row, LABEL_RED if dy < 4 else LABEL_RED_DK)
            x += 1


def _draw_label_side_text(px):
    """Textos finos a los lados ('500 ml', '39% vol') como barritas tenues."""
    for row in (LABEL_TOP + 11, LABEL_TOP + 14):
        b = _label_bounds(row)
        if b is None:
            continue
        lx0, lx1 = b
        for x in range(lx0 + 1, lx0 + 5):
            put(px, x, row, LABEL_TEXT)
        for x in range(lx1 - 4, lx1):
            put(px, x, row, LABEL_TEXT)


def _draw_cap_ring(px):
    """Lineas de rosca de la tapa y anillo oscuro entre tapa y cuello."""
    # Lineas horizontales de rosca dentro de la tapa.
    for ry in (CAP_TOP + 4, CAP_TOP + 8):
        for x in range(CX - CAP_HALF + 1, CX + CAP_HALF):
            if px[ry][x][3] != 0:
                put(px, x, ry, CAP_DARK)
    # Anillo oscuro (union tapa-cuello).
    for x in range(CX - CAP_HALF, CX + CAP_HALF + 1):
        put(px, x, CAP_BOTTOM - 1, CAP_DARK)
        put(px, x, CAP_BOTTOM, CAP_DARK)
    # Lineita de brillo arriba de la tapa.
    for x in range(CX - CAP_HALF + 2, CX - 2):
        put(px, x, CAP_TOP + 1, CAP_HI)


def _outline_silhouette(px, outline):
    """Pinta de contorno los pixeles vacios que tocan la silueta (borde duro)."""
    to_paint = []
    for y in range(SIZE):
        for x in range(SIZE):
            if px[y][x][3] != 0:
                continue
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < SIZE and 0 <= ny < SIZE and px[ny][nx][3] != 0:
                    to_paint.append((x, y))
                    break
    for (x, y) in to_paint:
        px[y][x] = outline


def _write_png(path, px):
    """Escribe un PNG RGBA de 8 bits con solo stdlib (zlib + struct)."""
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        c += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        return c

    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)  # filtro 0 (None) por fila.
        for x in range(SIZE):
            r, g, b, a = px[y][x]
            raw += bytes((r, g, b, a))

    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)  # 8-bit, RGBA.
    idat = zlib.compress(bytes(raw), 9)
    with open(path, "wb") as f:
        f.write(sig)
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", idat))
        f.write(chunk(b"IEND", b""))


if __name__ == "__main__":
    main()
