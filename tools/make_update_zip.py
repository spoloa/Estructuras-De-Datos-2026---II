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

# Solo los archivos que esta iteracion realmente cambio: 3 scripts + 2 docs de spec.
# campus-nodos.md NO se incluye: no cambio en esta iteracion (su ultima modificacion fue en
# una entrega anterior), asi que el zip solo lleva lo que esta iteracion de verdad toco.
FILES = [
    "scripts/world/RoomMap.gd",
    "scripts/world/CampusLayouts.gd",
    "scripts/world/CampusRun.gd",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion de mapas de la UNAL (graficos mejorados)
======================================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar los archivos; vuelve a abrir el proyecto
en Godot 4.7 y pulsa F5.

Que trae este zip
-----------------
- scripts/world/RoomMap.gd
    Motor de dibujo mas rico: edificios con VOLUMEN (sombra, cornisa/parapeto y
    filas de ventanas iluminadas), techos realistas de teja (clay), a dos aguas
    (gable), en serrucho (sawtooth), verdes plantados (green) y metalicos con
    rejilla de tragaluces (metal), aparejo de ladrillo real, arcadas de arcos de
    medio punto, arborizado mas vivo, jardineras y graderias. Todo retro-compatible:
    los elementos antiguos se siguen dibujando igual.
- scripts/world/CampusLayouts.gd
    Las 32 salas reescritas con el repertorio nuevo para que cada sala sea
    reconocible y fiel al campus real de la UNAL.
- scripts/world/CampusRun.gd
    Recompensa corregida: una sola cosa por drop. El primer drop (tras ganar la
    primera sala) ahora da el dash O un arma, nunca las dos a la vez. Ademas el
    dash ya no se pierde: si sales de la sala sin recogerlo, al volver se vuelve
    a ofrecer la recompensa hasta que la recojas.
- .kiro/steering/campus-spec.md
- .kiro/steering/campus-referencias.md
    Especificacion del campus (gramatica del DSL con los elementos nuevos y
    referencias por nodo) en .kiro/steering/.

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
