"""Mini librería PNG + lienzo de pixel art, solo con la librería estándar (zlib + struct).

La usan los generadores de sprites de tools/ (por ejemplo make_phase3_sprites.py).
No depende de Pillow ni numpy, así que corre en cualquier python3.

- read_png(path)  -> (w, h, pixels)  con pixels = lista de tuplas RGBA (fila por fila)
- write_png(path, w, h, pixels)
- upscale(w, h, pixels, k)            escalado nearest-neighbor (para vistas previas)
- Canvas: lienzo RGBA con primitivas de pixel art (sin antialias) y contorno automático.
"""
import struct
import zlib

TRANSPARENT = (0, 0, 0, 0)


# ------------------------------------------------------------------ PNG

def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png(path):
    """Lee un PNG de 8 bits RGBA o RGB (sin entrelazado). Devuelve (w, h, pixels RGBA)."""
    data = open(path, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "no es PNG"
    pos = 8
    idat = b""
    w = h = ctype = 0
    palette = []
    trns = b""
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            w, h, depth, ctype = struct.unpack(">IIBB", body[:10])
            assert depth == 8, "solo 8 bits"
        elif kind == b"PLTE":
            palette = [tuple(body[i:i + 3]) for i in range(0, len(body), 3)]
        elif kind == b"tRNS":
            trns = body
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
    raw = zlib.decompress(idat)
    bpp = {6: 4, 2: 3, 3: 1, 4: 2, 0: 1}[ctype]
    stride = w * bpp
    rows = []
    prev = bytearray(stride)
    i = 0
    for _y in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                line[x] = (line[x] + _paeth(a, b, c)) & 255
        rows.append(line)
        prev = line
    px = []
    for line in rows:
        for x in range(w):
            if ctype == 6:
                px.append(tuple(line[x * 4:x * 4 + 4]))
            elif ctype == 2:
                px.append(tuple(line[x * 3:x * 3 + 3]) + (255,))
            elif ctype == 3:
                idx = line[x]
                alpha = trns[idx] if idx < len(trns) else 255
                px.append(palette[idx] + (alpha,))
            elif ctype == 4:
                g, al = line[x * 2], line[x * 2 + 1]
                px.append((g, g, g, al))
            else:
                g = line[x]
                px.append((g, g, g, 255))
    return w, h, px


def write_png(path, w, h, px):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            raw.extend(bytes(px[y * w + x]))

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    out = b"\x89PNG\r\n\x1a\n"
    out += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    out += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    out += chunk(b"IEND", b"")
    with open(path, "wb") as fh:
        fh.write(out)


def upscale(w, h, px, k, bg=None):
    """Nearest-neighbor x k. bg = color para pintar lo transparente (vista previa)."""
    out = []
    for y in range(h * k):
        sy = y // k
        for x in range(w * k):
            p = px[sy * w + x // k]
            if bg is not None and p[3] == 0:
                # tablero de ajedrez para distinguir transparencia
                cell = ((x // (k * 4)) + (y // (k * 4))) % 2
                p = bg[cell]
            out.append(p)
    return w * k, h * k, out


# ------------------------------------------------------------------ lienzo

class Canvas:
    """Lienzo RGBA de pixel art. Coordenadas enteras, sin antialias."""

    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.px = [TRANSPARENT] * (w * h)

    # --- básicos
    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y * self.w + x]
        return TRANSPARENT

    def put(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and c is not None:
            self.px[y * self.w + x] = c

    def opaque(self, x, y):
        return self.get(x, y)[3] > 0

    def rect(self, x0, y0, x1, y1, c):
        """Rellena [x0..x1] x [y0..y1] (inclusive)."""
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.put(x, y, c)

    def hline(self, x0, x1, y, c):
        for x in range(int(min(x0, x1)), int(max(x0, x1)) + 1):
            self.put(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(int(min(y0, y1)), int(max(y0, y1)) + 1):
            self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.put(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def ellipse(self, cx, cy, rx, ry, c):
        """Elipse rellena (centro y radios pueden ser .5 para tamaños pares)."""
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx = (x + 0.5 - cx - 0.5) / rx
                dy = (y + 0.5 - cy - 0.5) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.put(x, y, c)

    def poly(self, pts, c):
        """Polígono relleno (scanline, regla par-impar)."""
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            yc = y + 0.5
            xs = []
            n = len(pts)
            for i in range(n):
                (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % n]
                if (ya <= yc < yb) or (yb <= yc < ya):
                    xs.append(xa + (yc - ya) * (xb - xa) / (yb - ya))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(int(round(xs[i])), int(round(xs[i + 1]))):
                    self.put(x, y, c)

    # --- recolor dentro de la silueta (para sombrear sin salirse)
    def shade_where(self, pred, c):
        """Pinta c en los píxeles opacos (x, y) donde pred(x, y) es True."""
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y * self.w + x][3] > 0 and pred(x, y):
                    self.px[y * self.w + x] = c

    def replace(self, old, new, region=None):
        x0, y0, x1, y1 = region if region else (0, 0, self.w - 1, self.h - 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.get(x, y) == old:
                    self.put(x, y, new)

    def outline(self, c, region=None):
        """Contorno de 1 px por FUERA de la silueta (4-vecinos), como la tanqueta."""
        x0, y0, x1, y1 = region if region else (0, 0, self.w - 1, self.h - 1)
        add = []
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.opaque(x, y):
                    continue
                for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + ddx, y + ddy
                    if x0 <= nx <= x1 and y0 <= ny <= y1 and self.opaque(nx, ny) and self.get(nx, ny) != c:
                        add.append((x, y))
                        break
        for x, y in add:
            self.put(x, y, c)

    # --- composición
    def blit(self, src, dx, dy):
        for y in range(src.h):
            for x in range(src.w):
                p = src.px[y * src.w + x]
                if p[3] > 0:
                    self.put(dx + x, dy + y, p)

    def flipped(self):
        out = Canvas(self.w, self.h)
        for y in range(self.h):
            for x in range(self.w):
                out.px[y * self.w + (self.w - 1 - x)] = self.px[y * self.w + x]
        return out

    def save(self, path):
        write_png(path, self.w, self.h, self.px)


def palette_of(px):
    counts = {}
    for p in px:
        if p[3] > 0:
            counts[p] = counts.get(p, 0) + 1
    return sorted(counts.items(), key=lambda kv: -kv[1])
