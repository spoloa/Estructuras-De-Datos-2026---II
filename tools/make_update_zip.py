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

# Exactamente los archivos que esta iteracion cambio: las celdas/nombres de los nodos
# (CampusData.gd), las dos mejoras de fidelidad (CampusHUD.gd minimapa, RoomMap.gd arbolado)
# y los 3 docs de steering que se actualizaron. CampusLayouts.gd y CampusMapGenerator.gd NO
# se tocaron esta iteracion, por eso NO van en el zip.
FILES = [
    "scripts/world/CampusData.gd",
    "scripts/world/CampusHUD.gd",
    "scripts/world/RoomMap.gd",
    ".kiro/steering/campus-nodos.md",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion de mapas de la UNAL (adyacencias corregidas + mapa/minimapa)
==========================================================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar los archivos; vuelve a abrir el proyecto
en Godot 4.7 y pulsa F5.

Que trae este zip
-----------------
- scripts/world/CampusData.gd
    CORRECCION PRINCIPAL: se reubicaron las celdas de los 32 nodos segun el MAPA
    OFICIAL del campus de la UNAL Bogota que envio el usuario, para que "que queda
    al lado de que" coincida con la realidad. Las puertas no se escriben a mano:
    CampusMapGenerator las deriva de estas celdas, asi que al corregir las celdas
    se corrigen las adyacencias. Cambio mas visible: el Observatorio paso del
    extremo norte a junto al eje central, al sur/SE de la plaza; tambien se
    reacomodaron CyT, Coliseo, Ciencias, ICN y toda la banda occidental/sur, y se
    ajustaron algunos nombres/zonas.
- scripts/world/CampusHUD.gd
    Minimapa mejorado: en el modo expandido (tecla M) ahora dibuja una brujula
    N/S/E/O y coloca las etiquetas de cada sala sin que se solapen; como el
    minimapa ubica cada nodo por su celda, al corregir las celdas el minimapa
    quedo mas fiel automaticamente. Se mantiene el cacheo (no recalcula BFS por
    frame).
- scripts/world/RoomMap.gd
    Mapa mejorado: el arbolado (trees/tree) varia por instancia (tamano, tono y
    forma de copa) para verse menos repetitivo. Sin cambios en el DSL ni en las
    firmas publicas (campus_rect/campus_walk_rect/setup intactos).
- .kiro/steering/campus-nodos.md
    Catalogo de nodos reescrito con la cuadricula corregida: ejes, mapa ASCII de
    la reticula 7x6, tabla por nodo con celda + vecinos derivados + nombres/hitos,
    y la nota de que la fuente es el mapa oficial de la UNAL.
- .kiro/steering/campus-spec.md
- .kiro/steering/campus-referencias.md
    Especificacion del campus (la gramatica del DSL no cambio esta vez; solo se
    anoto la mejora de fidelidad) y el registro de referencias/estado por nodo
    actualizado con las celdas/vecinos corregidos.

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
