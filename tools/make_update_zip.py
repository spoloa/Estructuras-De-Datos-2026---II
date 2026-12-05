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

# Conjunto de instalacion: TODOS los archivos fuente/doc/recurso que esta tanda de cambios
# modifico y que un usuario necesita tener en su proyecto. El zip se descomprime ENCIMA del
# proyecto y reemplaza archivos, asi que debe traer cada archivo cambiado durante toda la tanda
# (las 3 tareas), no solo el ultimo feature:
#   TAREA A (mecanica del Machete, distinto del Bate: cortes rapidos + sangrado->veneno):
#     - resources/weapons/Machete.tres       : stats base nuevos del Machete.
#     - scripts/weapons/WeaponData.gd         : campos de arma (defaults retrocompatibles).
#     - scripts/upgrades/UpgradeCatalog.gd    : arbol de mejoras del Machete rediseñado.
#     - scripts/player/Player.gd              : _melee_attack aplica la mecanica nueva por arma.
#     - scripts/effects/PoisonEffect.gd       : DoT parametrizable (sangrado rojo -> veneno verde).
#     - scripts/data_structures/test_structures.gd : aserciones del Machete acordes a los stats nuevos.
#   TAREA B (puertas tapadas => nodos inalcanzables: liberar el hueco de puerta):
#     - scripts/world/CampusLayouts.gd        : solids fuera de las 4 bandas de hueco en las 32 salas.
#     - scripts/world/RoomMap.gd              : recorte de colision en las 4 bandas de hueco.
#   TAREA C (una de cada arma como maximo: sin recompensas duplicadas):
#     - scripts/items/ItemDrop.gd             : pick_reward_weapon devuelve null con inventario completo.
#     - scripts/items/ItemPickup.gd           : WEAPON bloquea siempre recoger un arma repetida.
#     - scripts/world/CampusRun.gd            : _spawn_weapon_reward ya no usa allow_duplicate.
#   TANDA PREVIA (siguen vigentes, parte de la instalacion):
#     - scripts/world/CampusData.gd, scripts/world/CampusHUD.gd y los 3 docs de steering.
# NO se incluyen tools/make_update_zip.py ni el propio zip (no son parte de la instalacion).
FILES = [
    # Tarea A (Machete)
    "resources/weapons/Machete.tres",
    "scripts/weapons/WeaponData.gd",
    "scripts/upgrades/UpgradeCatalog.gd",
    "scripts/player/Player.gd",
    "scripts/effects/PoisonEffect.gd",
    "scripts/data_structures/test_structures.gd",
    # Tarea B (puertas / huecos de puerta)
    "scripts/world/CampusLayouts.gd",
    "scripts/world/RoomMap.gd",
    # Tarea C (armas de recompensa sin duplicados)
    "scripts/items/ItemDrop.gd",
    "scripts/items/ItemPickup.gd",
    "scripts/world/CampusRun.gd",
    # Tanda previa (siguen vigentes)
    "scripts/world/CampusData.gd",
    "scripts/world/CampusHUD.gd",
    ".kiro/steering/campus-nodos.md",
    ".kiro/steering/campus-spec.md",
    ".kiro/steering/campus-referencias.md",
]

LEEME = """\
Actualizacion del roguelike UNAL (Machete nuevo + puertas liberadas + sin armas duplicadas)
===========================================================================================

Como instalar: descomprime este zip dentro de la carpeta del proyecto (donde
esta project.godot) y acepta reemplazar los archivos; vuelve a abrir el proyecto
en Godot 4.7 y pulsa F5.

Que trae este zip (las 3 tareas de esta tanda)
----------------------------------------------

TAREA A - Mecanica nueva del Machete (distinto del Bate)
    El Machete dejo de ser un clon del Bate. Ahora es un arma de CORTES RAPIDOS
    con DAÑO POR TIEMPO: cada golpe aplica SANGRADO que luego pasa a VENENO.
    - resources/weapons/Machete.tres
        Stats base nuevos, diferenciados del Bate (cadencia/alcance/daño propios).
    - scripts/weapons/WeaponData.gd
        Campos de arma necesarios para la mecanica, con defaults retrocompatibles
        (las demas armas no cambian).
    - scripts/upgrades/UpgradeCatalog.gd
        Arbol de mejoras del Machete (niveles 2 y 3) rediseñado y documentado.
    - scripts/player/Player.gd
        _melee_attack aplica la mecanica nueva segun el arma, sin afectar al Bate
        ni a las demas armas.
    - scripts/effects/PoisonEffect.gd
        DoT parametrizable (sangrado rojo -> veneno verde). PoisonEffect.apply se
        mantiene retrocompatible.
    - scripts/data_structures/test_structures.gd
        Aserciones del Machete ajustadas a los stats nuevos (sin trampas).

TAREA B - Puertas tapadas => nodos inalcanzables (corregido)
    Habia edificios/solidos que caian sobre el hueco de la puerta y bloqueaban el
    paso, dejando nodos a los que no se podia llegar. No era a proposito: se corrigio.
    - scripts/world/CampusLayouts.gd
        Se liberaron las 4 bandas de hueco de puerta (N/S/E/O) en las 32 salas:
        ningun solido invade el hueco por donde pasa el jugador.
    - scripts/world/RoomMap.gd
        Defensa en profundidad: _build_collisions recorta/omite la colision en las
        4 bandas de hueco. Firmas publicas (campus_rect/campus_walk_rect/setup) sin
        cambios.

TAREA C - Una de cada arma como maximo (sin recompensas duplicadas)
    Antes se podian acumular copias de la misma arma (p.ej. 3 escopetas). Ahora si
    ya tienes un arma no puedes conseguir otra igual.
    - scripts/items/ItemDrop.gd
        pick_reward_weapon devuelve null cuando el jugador ya tiene TODAS las armas
        del pool (ya no repite con pick_random).
    - scripts/items/ItemPickup.gd
        Al recoger un arma, si ya la tienes NUNCA se agrega (el bloqueo por
        inventario aplica siempre para WEAPON, aunque allow_duplicate sea true).
    - scripts/world/CampusRun.gd
        _spawn_weapon_reward ya no marca allow_duplicate para las armas; con el
        inventario completo no genera arma.

TANDA PREVIA (siguen vigentes, incluidos para una instalacion completa)
    - scripts/world/CampusData.gd  : celdas/geografia de los 32 nodos segun el mapa oficial UNAL.
    - scripts/world/CampusHUD.gd   : minimapa con brujula N/S/E/O y etiquetas sin solape.
    - .kiro/steering/campus-nodos.md, campus-spec.md, campus-referencias.md : documentacion.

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
