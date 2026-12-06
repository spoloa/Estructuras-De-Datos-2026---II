#!/usr/bin/env python3
"""Genera el sprite de la Cachaza (botella de aguardiente tipo Corote) como PNG 128x128 RGBA.

Pixel art NITIDO: se dibuja sobre una rejilla de pixeles enteros, sin
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria
estandar (zlib + struct), igual de reproducible cada vez que se ejecuta
(un LCG propio da el "ruido" del liquido, sin tocar el random global).

Salida:
  assets/items/Cachaza.png -> botella de vidrio con etiqueta y tapa amarillas.

Uso: python3 tools/make_cachaza_sprite.py
"""
import os
import struct
import zlib

SIZE = 128  # mismo tamano que assets/items/Machete.png y Bate.png (128x128).

# --- Paleta (RGBA, 0-255). Sin medios tonos en el borde: pixel art nitido. ---
TRANSPARENT = (0, 0, 0, 0)
OUTLINE = (26, 22, 34, 255)          # contorno oscuro de toda la silueta.

# Vidrio de la botella (azul-gris translucido, con reflejos verticales).
GLASS_DARK = (74, 104, 112, 255)     # sombra lateral del vidrio.
GLASS_MID = (116, 156, 162, 255)     # cuerpo del vidrio.
GLASS_LIGHT = (176, 214, 216, 255)   # reflejo general.
GLASS_HI = (230, 248, 248, 255)      # brillo vertical fuerte (franja de luz).

# Liquido claro (aguardiente), un poco mas calido que el vidrio.
LIQ_DARK = (198, 196, 150, 255)
LIQ_MID = (224, 222, 176, 255)
LIQ_LIGHT = (244, 242, 210, 255)

# Etiqueta amarilla con barras de "texto".
LABEL_YELLOW = (240, 206, 54, 255)
LABEL_DARK = (196, 158, 28, 255)     # borde/sombra de la etiqueta.
LABEL_HI = (252, 232, 120, 255)      # brillo de la etiqueta.
LABEL_TEXT = (120, 84, 18, 255)      # barras tipo texto.

# Tapa / cuello amarillos.
CAP_YELLOW = (236, 196, 40, 255)
CAP_DARK = (176, 136, 18, 255)
CAP_HI = (250, 226, 96, 255)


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
CX = 64
CAP_TOP = 14      # arriba de la tapa.
CAP_BOTTOM = 26   # fin de la tapa / inicio del cuello.
NECK_BOTTOM = 40  # fin del cuello / inicio del hombro.
SHOULDER_BOTTOM = 52  # fin del hombro / inicio del cuerpo recto.
BODY_BOTTOM = 112 # base de la botella.

CAP_HALF = 9      # media anchura de la tapa.
NECK_HALF = 7     # media anchura del cuello.
BODY_HALF = 22    # media anchura del cuerpo.

# Etiqueta en el centro del cuerpo.
LABEL_TOP = 66
LABEL_BOTTOM = 96
LABEL_MARGIN = 5  # margen respecto al borde del cuerpo.


def _half_width(y):
    """Media anchura de la silueta a la altura y (o None si fuera de la botella)."""
    if y < CAP_TOP or y >= BODY_BOTTOM:
        return None
    if y < CAP_BOTTOM:
        return CAP_HALF
    if y < NECK_BOTTOM:
        return NECK_HALF
    if y < SHOULDER_BOTTOM:
        # Hombro: interpola del cuello al cuerpo (recto, escalonado = pixel art).
        t = (y - NECK_BOTTOM) / float(SHOULDER_BOTTOM - NECK_BOTTOM)
        return int(round(NECK_HALF + (BODY_HALF - NECK_HALF) * t))
    return BODY_HALF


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
            noise = seed % 7

            if is_cap:
                c = _cap_color(rel)
            else:
                c = _glass_color(rel, noise)
            put(px, x, y, c)

    _draw_label(px)
    _draw_cap_ring(px)
    _outline_silhouette(px, OUTLINE)


def _cap_color(rel):
    if rel <= -0.55:
        return CAP_HI
    if rel <= 0.1:
        return CAP_YELLOW
    if rel <= 0.65:
        return CAP_YELLOW
    return CAP_DARK


def _glass_color(rel, noise):
    """Color del vidrio/liquido. Franja de luz vertical a la izquierda del centro."""
    # Franja de brillo vertical (reflejo de botella) en rel ~ -0.45.
    if -0.6 <= rel <= -0.35:
        return GLASS_HI
    if rel <= -0.78:
        return GLASS_DARK
    if rel <= -0.2:
        return GLASS_LIGHT
    if rel <= 0.45:
        return GLASS_MID
    if rel <= 0.8:
        return GLASS_DARK if noise < 2 else GLASS_MID
    return GLASS_DARK


def _draw_label(px):
    """Etiqueta amarilla centrada, con brillo, borde y barras tipo texto."""
    for y in range(LABEL_TOP, LABEL_BOTTOM):
        hw = _half_width(y)
        if hw is None:
            continue
        lx0 = CX - hw + LABEL_MARGIN
        lx1 = CX + hw - LABEL_MARGIN
        for x in range(lx0, lx1 + 1):
            # Borde oscuro de la etiqueta (primera/ultima fila y columna).
            if y <= LABEL_TOP + 1 or y >= LABEL_BOTTOM - 2 or x <= lx0 or x >= lx1:
                put(px, x, y, LABEL_DARK)
            elif y <= LABEL_TOP + 4:
                put(px, x, y, LABEL_HI)  # brillo arriba.
            else:
                put(px, x, y, LABEL_YELLOW)

    # Barras tipo texto (lineas horizontales oscuras en el centro de la etiqueta).
    bar_rows = (LABEL_TOP + 9, LABEL_TOP + 14, LABEL_TOP + 19, LABEL_TOP + 24)
    for i, by in enumerate(bar_rows):
        hw = _half_width(by)
        if hw is None:
            continue
        inset = LABEL_MARGIN + 3 + (2 if i % 2 else 0)
        for x in range(CX - hw + inset, CX + hw - inset + 1):
            put(px, x, by, LABEL_TEXT)
            put(px, x, by + 1, LABEL_TEXT)


def _draw_cap_ring(px):
    """Anillo oscuro entre la tapa y el cuello (rosca) y base de la tapa."""
    for x in range(CX - CAP_HALF, CX + CAP_HALF + 1):
        put(px, x, CAP_BOTTOM - 1, CAP_DARK)
        put(px, x, CAP_BOTTOM, CAP_DARK)
    # Una lineita de brillo arriba de la tapa.
    for x in range(CX - CAP_HALF + 2, CX - 1):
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
