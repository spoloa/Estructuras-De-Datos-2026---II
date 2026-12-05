#!/usr/bin/env python3
"""Genera los sprites del Machete (y su variante oxidada) como PNG 128x128 RGBA.

Pixel art NITIDO: se dibuja sobre una rejilla de pixeles enteros, sin
antialiasing (bordes duros). No usa Pillow ni numpy; solo la libreria
estandar (zlib + struct), igual de reproducible cada vez que se ejecuta.

Salida:
  assets/items/Machete.png          -> machete de acero con cacha de madera.
  assets/items/MacheteOxidado.png   -> misma silueta, hoja oxidada (marron/verde).

Uso: python3 tools/make_machete_sprite.py
"""
import os
import struct
import zlib

SIZE = 128  # mismo tamano que assets/items/Bate.png (128x128).

# --- Paleta (RGBA, 0-255). Sin medios tonos en el borde: pixel art nitido. ---
TRANSPARENT = (0, 0, 0, 0)

# Hoja de acero.
OUTLINE = (24, 22, 30, 255)        # contorno oscuro de toda la silueta.
BLADE_DARK = (92, 104, 120, 255)   # sombra de la hoja.
BLADE_MID = (138, 150, 166, 255)   # cuerpo de la hoja.
BLADE_LIGHT = (196, 206, 218, 255) # brillo del lomo.
EDGE_HI = (240, 246, 252, 255)     # filo cortante (linea clara brillante).

# Cacha de madera.
WOOD_DARK = (74, 46, 24, 255)
WOOD_MID = (120, 76, 40, 255)
WOOD_LIGHT = (160, 108, 60, 255)
RIVET = (205, 190, 150, 255)       # remaches de laton.

# Variante oxidada (marron/verde, mas apagada y con parches).
RUST_OUTLINE = (28, 24, 18, 255)
RUST_DARK = (78, 58, 34, 255)      # oxido profundo.
RUST_MID = (120, 92, 52, 255)      # oxido medio marron.
RUST_LIGHT = (156, 128, 74, 255)   # oxido claro.
RUST_EDGE = (176, 158, 96, 255)    # filo opaco, ya sin brillo de acero.
RUST_PATCH = (86, 108, 72, 255)    # parche verdoso (verdin/infeccion).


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

    for variant in ("steel", "rust"):
        px = new_canvas()
        _draw_machete(px, variant)
        name = "Machete.png" if variant == "steel" else "MacheteOxidado.png"
        path = os.path.join(out_dir, name)
        _write_png(path, px)
        print("{} -> {}x{}".format(name, SIZE, SIZE))


def _draw_machete(px, variant):
    """Dibuja el machete en diagonal (mango abajo-izquierda, punta arriba-derecha)."""
    if variant == "steel":
        outline = OUTLINE
        dark, mid, light, edge = BLADE_DARK, BLADE_MID, BLADE_LIGHT, EDGE_HI
    else:
        outline = RUST_OUTLINE
        dark, mid, light, edge = RUST_DARK, RUST_MID, RUST_LIGHT, RUST_EDGE

    # La hoja es una banda diagonal. Para cada fila y (de arriba a abajo)
    # definimos el rango de x que ocupa la hoja. La diagonal va de la
    # esquina superior-derecha hacia el centro-abajo-izquierda.
    # Parametrizamos a lo largo del eje de la hoja con t = 0..1.
    tip = (104.0, 20.0)     # punta de la hoja (arriba-derecha).
    heel = (46.0, 78.0)     # talon de la hoja (donde empieza la cacha).
    steps = 900
    half_blade = 11.0       # media anchura de la hoja en pixeles.

    def lerp(a, b, t):
        return a + (b - a) * t

    # Dibujo de la hoja: recorremos el eje y pintamos secciones perpendiculares.
    for i in range(steps + 1):
        t = i / steps
        cx = lerp(tip[0], heel[0], t)
        cy = lerp(tip[1], heel[1], t)
        # La hoja se ensancha un poco hacia el talon (forma de machete).
        hw = half_blade * (0.55 + 0.45 * t)
        # Vector perpendicular al eje (el eje va hacia abajo-izquierda).
        # eje dir = (heel-tip) normalizado -> perp = (-dy, dx).
        axdx = heel[0] - tip[0]
        axdy = heel[1] - tip[1]
        alen = (axdx * axdx + axdy * axdy) ** 0.5
        pdx = -axdy / alen
        pdy = axdx / alen
        # Recorremos de un lado (lomo) al otro (filo) en pasos de 1 px.
        n = int(hw * 2) + 4
        for k in range(-n, n + 1):
            off = k * 0.5
            x = int(round(cx + pdx * off))
            y = int(round(cy + pdy * off))
            d = off  # distancia firmada desde el eje (perp).
            if d < -hw or d > hw:
                continue
            # Sombreado por bandas duras (sin degradado suave):
            rel = d / hw  # -1 (lomo) .. +1 (filo, lado inferior-derecho).
            if rel <= -0.78:
                c = light        # lomo brillante.
            elif rel <= -0.2:
                c = mid
            elif rel <= 0.55:
                c = dark         # centro en sombra.
            elif rel <= 0.85:
                c = mid
            else:
                c = edge         # filo cortante claro.
            put(px, x, y, c)

    # Cacha de madera (rectangulo diagonal grueso desde el talon hacia abajo-izq).
    hstart = (46.0, 78.0)
    hend = (22.0, 102.0)
    hsteps = 600
    half_handle = 9.0
    for i in range(hsteps + 1):
        t = i / hsteps
        cx = lerp(hstart[0], hend[0], t)
        cy = lerp(hstart[1], hend[1], t)
        axdx = hend[0] - hstart[0]
        axdy = hend[1] - hstart[1]
        alen = (axdx * axdx + axdy * axdy) ** 0.5
        pdx = -axdy / alen
        pdy = axdx / alen
        n = int(half_handle * 2) + 4
        for k in range(-n, n + 1):
            off = k * 0.5
            x = int(round(cx + pdx * off))
            y = int(round(cy + pdy * off))
            d = off
            if d < -half_handle or d > half_handle:
                continue
            rel = d / half_handle
            if rel <= -0.6:
                c = WOOD_LIGHT
            elif rel <= 0.35:
                c = WOOD_MID
            else:
                c = WOOD_DARK
            put(px, x, y, c)

    # Remaches de la cacha (dos puntos de laton).
    for (rx, ry) in ((40, 84), (31, 93)):
        for dy in range(-1, 2):
            for dx in range(-1, 2):
                if dx * dx + dy * dy <= 2:
                    put(px, rx + dx, ry + dy, RIVET)

    # Guarda / virola entre hoja y cacha (banda oscura corta).
    gx, gy = 46, 78
    for k in range(-13, 14):
        put(px, gx - k // 2, gy + (k // 3), outline)

    if variant == "rust":
        _apply_rust_patches(px)

    # Contorno oscuro: cualquier pixel transparente adyacente a uno pintado.
    _outline_silhouette(px, outline)


def _apply_rust_patches(px):
    """Mancha parches verdosos y oscuros de oxido de forma determinista."""
    # Patron pseudo-aleatorio reproducible (LCG propio, sin random global).
    seed = 1337
    painted = [(x, y) for y in range(SIZE) for x in range(SIZE) if px[y][x][3] != 0]
    for (x, y) in painted:
        seed = (1103515245 * seed + 12345) & 0x7FFFFFFF
        r = seed % 100
        base = px[y][x]
        # No tocar la cacha de madera (tonos marrones oscuros ya definidos).
        if base in (WOOD_DARK, WOOD_MID, WOOD_LIGHT, RIVET):
            continue
        if r < 14:
            px[y][x] = RUST_PATCH          # verdin (infeccion).
        elif r < 30:
            px[y][x] = RUST_DARK           # oxido profundo.
        elif r < 42:
            px[y][x] = RUST_MID            # oxido medio.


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
