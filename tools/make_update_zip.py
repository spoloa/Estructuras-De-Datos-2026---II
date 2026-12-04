#!/usr/bin/env python3
"""Construye mapas_unal_update.zip con los archivos cambiados por esta tarea.

Reproducible: usa el modulo zipfile de python. Cada archivo se guarda con su
ruta relativa a la raiz del proyecto, de modo que descomprimir el zip dentro
de la carpeta del proyecto (donde esta project.godot) reemplaza los archivos
en su lugar. Incluye ademas un LEEME.txt con el detalle y los pasos de uso.

Uso (desde la raiz del repo):
    python3 tools/make_update_zip.py
"""

import os
import zipfile

# Raiz del proyecto = carpeta padre de tools/
PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIP_NAME = "mapas_unal_update.zip"

# Solo los archivos que esta tarea realmente cambio: 3 scripts + 3 docs de spec.
FILES = [
    "scripts/world/CampusLayouts.gd",
    "scripts/world/CampusHUD.gd",
    "scripts/weapons/Bullet.gd",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-nodos.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion de mapas de la UNAL
=================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar; abre en Godot 4.7 y pulsa F5.

Que trae este zip
-----------------
- scripts/world/CampusLayouts.gd
    Mapas de las 32 salas reescritos para que coincidan con el campus real.
- scripts/weapons/Bullet.gd
    Bug de disparo corregido: el limite de borrado de la bala se deriva de la
    sala (RoomMap.campus_rect().grow(300)) en vez de un tamano fijo; la arena
    del jefe se conserva.
- scripts/world/CampusHUD.gd
    Minimapa mejorado (mas contraste, glifos de tipo/estado, leyenda, aro de la
    sala actual y ruta al jefe en cache).
- .kiro/steering/campus-spec.md
- .kiro/steering/campus-nodos.md
- .kiro/steering/campus-referencias.md
    Especificacion del campus (referencias y nodos) en .kiro/steering/.

Nota: cada archivo se guarda con su ruta relativa al proyecto, asi que al
descomprimir sobre la carpeta del proyecto cada archivo cae en su lugar.
"""


def build():
    zip_path = os.path.join(PROJECT_ROOT, ZIP_NAME)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
        for rel in FILES:
            abs_path = os.path.join(PROJECT_ROOT, rel)
            if not os.path.isfile(abs_path):
                raise SystemExit("Falta el archivo esperado: %s" % rel)
            zf.write(abs_path, arcname=rel)
        zf.writestr("LEEME.txt", LEEME)
    return zip_path


if __name__ == "__main__":
    path = build()
    print("Creado:", path)
    with zipfile.ZipFile(path) as zf:
        for name in zf.namelist():
            print("  ", name)
