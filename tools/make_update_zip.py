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

# Exactamente los archivos que esta iteracion (realineacion del arte interior) cambio:
# el arte interior de las 32 salas (CampusLayouts.gd), que se realineo para que los
# senderos/accesos de cada sala lleguen solo a los bordes con vecino real y los lados
# muertos queden cerrados; y los 3 docs de steering que se actualizaron con los lados
# abiertos por nodo. CampusData.gd NO cambio (icn se mantuvo en (1,1) con justificacion),
# y CampusMapGenerator.gd / RoomMap.gd / CampusHUD.gd tampoco se tocaron, por eso NO van
# en el zip.
FILES = [
    "scripts/world/CampusLayouts.gd",
    ".kiro/steering/campus-nodos.md",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion de mapas de la UNAL (arte interior realineado a los vecinos reales)
=================================================================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar los archivos; vuelve a abrir el proyecto
en Godot 4.7 y pulsa F5.

Que trae este zip
-----------------
- scripts/world/CampusLayouts.gd
    CAMBIO PRINCIPAL: se realineo el ARTE INTERIOR de las 32 salas para que los
    senderos/accesos de cada sala lleguen SOLO a los bordes que tienen un vecino
    real y los lados muertos (sin vecino) queden visualmente CERRADOS con
    edificios, muros o arbolado. Antes el eje central (cruz de senderos) llegaba
    a los cuatro bordes en todas las salas aunque no hubiera puerta; ahora cada
    sala "abre" exactamente por los lados N/S/E/O que corresponden a sus vecinos
    ortogonales segun el mapa oficial de la UNAL (ver campus-nodos.md). El
    corredor central de combate sigue libre de solidos: el jugador puede cruzar y
    disparar por el centro, y los cierres de los lados muertos van en el perimetro.
    Se corrigieron tambien los comentarios de cabecera stale de observatorio
    (celda (3,4)) e icn (celda (1,1)). No se renombro ninguna clave de layout.
    Decision de ubicacion: icn (Instituto de Ciencias Naturales / Biologia) se
    MANTUVO en (1,1); queda en el cluster occidental-norte, contiguo a medicina
    (que linda con veterinaria y agrarias), que es donde Biologia/ICN se ubica en
    el campus real entre arbolado denso, asi que la celda es coherente.
- .kiro/steering/campus-nodos.md
    Catalogo de nodos: la tabla por nodo ahora indica, ademas de celda y vecinos,
    que LADOS (N/S/E/O) abre cada sala tras la realineacion, consistente con el
    volcado del validador. Se conserva el mapa ASCII de la reticula 7x6 y el
    credito al mapa oficial de la UNAL.
- .kiro/steering/campus-spec.md
    La gramatica del DSL no cambio esta vez (no se agrego ningun tipo nuevo); solo
    se anoto que los layouts ahora son "neighbor-aware" (abren solo por los lados
    con vecino real).
- .kiro/steering/campus-referencias.md
    Registro de referencias/estado por nodo: la nota "Esta iteracion" ahora
    describe la realineacion del arte interior (ya NO dice que los layouts quedaron
    igual), se anotan los lados abiertos/cerrados por nodo y se deja la
    justificacion de mantener icn en (1,1).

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
