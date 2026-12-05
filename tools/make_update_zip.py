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

# Conjunto de instalacion: TODOS los archivos fuente/doc que esta tanda de cambios
# (origin/main..HEAD) modifico y que un usuario necesita tener en su proyecto. El zip
# se descomprime ENCIMA del proyecto y reemplaza archivos, asi que debe traer cada
# archivo cambiado durante toda la tanda, no solo el ultimo feature:
#   - CampusData.gd    : celdas/geografia corregidas de los 32 nodos segun el mapa oficial UNAL.
#   - CampusLayouts.gd : arte interior de las 32 salas realineado (senderos solo a vecinos reales, lados muertos cerrados).
#   - CampusHUD.gd     : minimapa con brujula N/S/E/O y etiquetas sin solape.
#   - RoomMap.gd       : arbolado con variacion por instancia (tono/tamano).
#   - los 3 docs de steering actualizados.
# NO se incluyen tools/make_update_zip.py ni el propio zip (no son parte de la instalacion).
FILES = [
    "scripts/world/CampusData.gd",
    "scripts/world/CampusLayouts.gd",
    "scripts/world/CampusHUD.gd",
    "scripts/world/RoomMap.gd",
    ".kiro/steering/campus-nodos.md",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion de mapas de la UNAL (celdas corregidas + arte realineado + minimapa)
==================================================================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar los archivos; vuelve a abrir el proyecto
en Godot 4.7 y pulsa F5.

Que trae este zip (todos los cambios de esta tanda)
---------------------------------------------------
- scripts/world/CampusData.gd
    Se corrigieron las CELDAS y la GEOGRAFIA de los 32 nodos segun el mapa
    oficial de la UNAL: cada nodo quedo en la celda y con los vecinos que
    corresponden a su ubicacion real, y se refresco la prosa de descripciones /
    orientacion y el mapa ASCII de la reticula. icn (Instituto de Ciencias
    Naturales / Biologia) se MANTUVO en (1,1): queda en el cluster
    occidental-norte, contiguo a medicina (que linda con veterinaria y agrarias),
    que es donde Biologia/ICN se ubica en el campus real entre arbolado denso,
    asi que la celda es coherente.
- scripts/world/CampusLayouts.gd
    Se realineo el ARTE INTERIOR de las 32 salas para que los senderos/accesos de
    cada sala lleguen SOLO a los bordes que tienen un vecino real y los lados
    muertos (sin vecino) queden visualmente CERRADOS con edificios, muros o
    arbolado. Antes el eje central (cruz de senderos) llegaba a los cuatro bordes
    en todas las salas aunque no hubiera puerta; ahora cada sala "abre" exactamente
    por los lados N/S/E/O que corresponden a sus vecinos ortogonales (ver
    campus-nodos.md). El corredor central de combate sigue libre de solidos: el
    jugador puede cruzar y disparar por el centro, y los cierres van en el
    perimetro. No se renombro ninguna clave de layout.
- scripts/world/CampusHUD.gd
    Minimapa mejorado: se agrego una BRUJULA N/S/E/O (O a la izquierda/oeste, E a
    la derecha/este) y las ETIQUETAS de los nodos ahora se reparten en varios
    slots para que NO se solapen en la reticula mas densa. El calculo de posicion
    de etiquetas se hace al invalidar (no por frame), conservando el cacheo y la
    API publica (bind/set_room/set_keys/refresh/enter_boss_mode).
- scripts/world/RoomMap.gd
    Arbolado con VARIACION POR INSTANCIA (tono y tamano), para que el bosque y las
    zonas verdes se vean menos repetitivos. Las firmas publicas
    (campus_rect/campus_walk_rect/setup) y las constantes FULL_SIZE/BORDER/CENTER
    no cambiaron.
- .kiro/steering/campus-nodos.md
    Catalogo de nodos: la tabla por nodo indica celda, vecinos y que LADOS
    (N/S/E/O) abre cada sala tras la realineacion, consistente con el volcado del
    validador. Se conserva el mapa ASCII de la reticula y el credito al mapa
    oficial de la UNAL.
- .kiro/steering/campus-spec.md
    La gramatica del DSL no cambio (no se agrego ningun tipo nuevo); solo se anoto
    que los layouts ahora son "neighbor-aware" (abren solo por los lados con
    vecino real).
- .kiro/steering/campus-referencias.md
    Registro de referencias/estado por nodo: la nota "Esta iteracion" describe la
    realineacion del arte interior (abre solo a vecinos reales, lados muertos
    cerrados) y las mejoras del minimapa/arbolado, y deja la justificacion de
    mantener icn en (1,1).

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
