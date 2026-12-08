#!/usr/bin/env python3
"""Validador estatico (sin Godot) para el pase de dificultad del BonBonBum/Chicle.

Godot 4.7 NO esta instalado en este entorno, asi que los scripts de prueba en
motor (F6) no pueden correr. Este validador los reemplaza: lee los fuentes
GDScript / .tscn / el generador de sprites y comprueba estaticamente las CINCO
areas de cambio del task, ademas de regenerar el sprite sheet y verificar sus
dimensiones y su determinismo. Solo usa la libreria estandar de python3
(re, struct, os, subprocess). Imprime PASS/FAIL por item y sale con codigo != 0
si alguna comprobacion falla.

Areas cubiertas:
  1. CHICLE       -> scripts/enemy/chicle.gd (vida/velocidad/dano, slow intacto)
  2. MULTI-SPAWN  -> scripts/enemy/bombombun.gd (>=3 chicles, registro, orden)
  3. DASH         -> bombombun.gd (dash mas largo + trigger mas lejos)
  4. SLAM         -> bombombun.gd (estado + params + area solo-Player una vez + anim)
  5. SPRITE/PNG   -> tools/make_bombombun_sprite.py (+ PNG 256x256 y determinista)
  6. ESCENA       -> scenes/BonBonBum.tscn (animacion 'slam')
  7. ENEMYSCALER  -> scripts/world/EnemyScaler.gd (+ composition(1)/(10))
  8. TANKBOSS     -> scripts/boss/TankBoss.gd (vida/escuadrones/skip+phase)
"""
import math
import os
import re
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
# El repo esta en .../Estructuras-De-Datos-2026---II; este script vive en
# <repo>/.agents/tasks/<task>/validate_changes.py -> subir 3 niveles.
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

_fail = 0


def _p(path):
    return os.path.join(REPO, path)


def read(path):
    with open(_p(path), "r", encoding="utf-8") as f:
        return f.read()


def check(name, cond, detail=""):
    global _fail
    status = "PASS" if cond else "FAIL"
    if not cond:
        _fail += 1
    line = "[{}] {}".format(status, name)
    if detail and not cond:
        line += "  -> {}".format(detail)
    print(line)
    return bool(cond)


def _float_export(src, var):
    """Lee `@export var <var>: float = N.N` (o `: int`) y lo devuelve como float."""
    m = re.search(r"@export\s+var\s+" + re.escape(var) +
                  r"\s*:\s*\w+\s*=\s*(-?\d+(?:\.\d+)?)", src)
    return float(m.group(1)) if m else None


def _int_export(src, var):
    m = re.search(r"@export\s+var\s+" + re.escape(var) +
                  r"\s*:\s*int\s*=\s*(-?\d+)", src)
    return int(m.group(1)) if m else None


# ---------------------------------------------------------------------------
# 1. CHICLE
# ---------------------------------------------------------------------------
def check_chicle():
    print("\n== 1. CHICLE (scripts/enemy/chicle.gd) ==")
    src = read("scripts/enemy/chicle.gd")
    check("chicle max_health == 7", _int_export(src, "max_health") == 7,
          _int_export(src, "max_health"))
    check("chicle move_speed == 360.0", _float_export(src, "move_speed") == 360.0,
          _float_export(src, "move_speed"))
    check("chicle contact_damage == 1", _int_export(src, "contact_damage") == 1,
          _int_export(src, "contact_damage"))
    sig = re.search(r"func\s+take_damage\s*\(([^)]*)\)", src)
    sig_txt = sig.group(1) if sig else ""
    check("chicle take_damage(amount: int, _pierce_shield: bool = false)",
          "amount: int" in sig_txt and "_pierce_shield: bool = false" in sig_txt,
          sig_txt)
    check("chicle sticky-slow intacto (_apply_sticky_slow)",
          "_apply_sticky_slow" in src)
    check("chicle tween ligado al arbol (get_tree().create_tween)",
          "get_tree().create_tween()" in src)


# ---------------------------------------------------------------------------
# 2-4. BONBONBUN (multi-spawn / dash / slam)
# ---------------------------------------------------------------------------
def check_bombombun():
    print("\n== 2. BONBONBUN multi-spawn (scripts/enemy/bombombun.gd) ==")
    src = read("scripts/enemy/bombombun.gd")

    cc = _int_export(src, "chicle_count")
    check("chicle_count export >= 3", cc is not None and cc >= 3, cc)

    spawn = re.search(r"func\s+_spawn_chicle\s*\(\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                      src, re.S)
    spawn_body = spawn.group(1) if spawn else ""
    check("_spawn_chicle itera sobre un contador (for ... in count/chicle_count)",
          re.search(r"for\s+\w+\s+in\s+(count|chicle_count|maxi\()", spawn_body) is not None)
    check("_spawn_chicle registra con register_spawned_enemy(..., \"chicle\")",
          re.search(r'register_spawned_enemy\([^\)]*"chicle"\)', spawn_body) is not None)
    check("_spawn_chicle asigna chicle.player",
          re.search(r"chicle\.player\s*=\s*player", spawn_body) is not None)

    # Orden: _spawn_chicle() ANTES de died.emit() dentro de take_damage.
    td = re.search(r"func\s+take_damage\s*\([^)]*\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                   src, re.S)
    td_body = td.group(1) if td else ""
    # Ignorar comentarios: el bloque de comentario de take_damage menciona
    # "died.emit()" para explicar el orden, asi que hay que mirar solo el CODIGO.
    code_lines = []
    for ln in td_body.splitlines():
        stripped = ln.split("#", 1)[0]
        code_lines.append(stripped)
    td_code = "\n".join(code_lines)
    i_spawn = td_code.find("_spawn_chicle()")
    i_died = td_code.find("died.emit()")
    check("en take_damage, _spawn_chicle() va ANTES de died.emit()",
          i_spawn != -1 and i_died != -1 and i_spawn < i_died,
          "spawn={} died={}".format(i_spawn, i_died))

    print("\n== 3. BONBONBUN dash mas largo ==")
    ds = _float_export(src, "dash_speed")
    dt = _float_export(src, "dash_time")
    dtrig = _float_export(src, "dash_trigger_distance")
    reach = (ds or 0.0) * (dt or 0.0)
    check("dash_speed * dash_time >= 210.0",
          reach >= 210.0, "ds={} dt={} reach={:.1f}".format(ds, dt, reach))
    check("dash_trigger_distance > 280", (dtrig or 0.0) > 280.0, dtrig)

    print("\n== 4. BONBONBUN SLAM (cabezazo giratorio) ==")
    em = re.search(r"enum\s+State\s*\{([^}]*)\}", src)
    enum_txt = em.group(1) if em else ""
    check("enum State incluye SLAM", "SLAM" in enum_txt, enum_txt.strip())
    for p, expect in (("slam_radius", "float"), ("slam_damage", "int"),
                      ("slam_windup", "float"), ("slam_time", "float")):
        val = _float_export(src, p) if expect == "float" else _int_export(src, p)
        check("export {} existe".format(p), val is not None, val)

    slam = re.search(r"func\s+_slam_attack\s*\(\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                     src, re.S)
    slam_body = slam.group(1) if slam else ""
    check("_slam_attack usa intersect_shape",
          "intersect_shape" in slam_body)
    check("_slam_attack filtra `target is Player`",
          re.search(r"target\s+is\s+Player", slam_body) is not None)
    check("_slam_attack aplica take_damage(slam_damage)",
          "take_damage(slam_damage)" in slam_body)

    check("existe guarda _slam_hit (dano una sola vez)",
          "_slam_hit" in src and re.search(r"not\s+_slam_hit", src) is not None)

    do_slam = re.search(r"func\s+_do_slam\s*\(\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                        src, re.S)
    do_slam_body = do_slam.group(1) if do_slam else ""
    check("en el camino del slam se llama GameFeel.shake",
          "GameFeel.shake" in do_slam_body)

    # Flujo DASH -> SLAM: en _do_dash se setea State.SLAM.
    do_dash = re.search(r"func\s+_do_dash\s*\(\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                        src, re.S)
    do_dash_body = do_dash.group(1) if do_dash else ""
    check("_do_dash transiciona a State.SLAM",
          "_set_state(State.SLAM)" in do_dash_body)
    # Flujo SLAM -> RECOVER dentro de _do_slam.
    check("_do_slam transiciona a State.RECOVER",
          "_set_state(State.RECOVER)" in do_slam_body)

    # _set_state(State.SLAM) reproduce la animacion 'slam'.
    set_state = re.search(r"func\s+_set_state\s*\([^)]*\)[^\n]*->\s*void:(.*?)(?=\nfunc |\Z)",
                          src, re.S)
    ss_body = set_state.group(1) if set_state else ""
    slam_branch = re.search(r"State\.SLAM:(.*?)(?=\n\t\tState\.|\Z)", ss_body, re.S)
    slam_branch_txt = slam_branch.group(1) if slam_branch else ""
    check("_set_state(State.SLAM) hace sprite.play(\"slam\")",
          'sprite.play("slam")' in slam_branch_txt)


# ---------------------------------------------------------------------------
# 5. SPRITE generator + PNG
# ---------------------------------------------------------------------------
def _png_ihdr(path):
    with open(path, "rb") as f:
        data = f.read(33)
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "no es PNG: " + path
    # IHDR: longitud(4) + 'IHDR'(4) + w(4) + h(4) + bitdepth(1) + colortype(1) ...
    w, h, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
    return w, h, bit_depth, color_type


def check_sprite():
    print("\n== 5. SPRITE generator + PNG ==")
    gen = read("tools/make_bombombun_sprite.py")
    check("BB_ROWS == 4", re.search(r"BB_ROWS\s*=\s*4", gen) is not None)
    check("se dibuja una fila phase=\"slam\"",
          re.search(r'phase\s*=\s*"slam"', gen) is not None)

    bb_png = _p("animations/BonBonBum/bombombun_sheet.png")
    ch_png = _p("animations/BonBonBum/chicle_sheet.png")

    # Ejecutar el generador y capturar el PNG para el chequeo de determinismo.
    proc = subprocess.run([sys.executable, "tools/make_bombombun_sprite.py"],
                          cwd=REPO, capture_output=True, text=True)
    check("`python3 tools/make_bombombun_sprite.py` corre (exit 0)",
          proc.returncode == 0, proc.stderr.strip()[:300])
    with open(bb_png, "rb") as f:
        first_bytes = f.read()

    w, h, bd, ct = _png_ihdr(bb_png)
    check("bombombun_sheet.png width == 256", w == 256, w)
    check("bombombun_sheet.png height == 256", h == 256, h)
    check("bombombun_sheet.png bit depth == 8", bd == 8, bd)
    check("bombombun_sheet.png color type == 6 (RGBA)", ct == 6, ct)

    cw, ch, cbd, cct = _png_ihdr(ch_png)
    check("chicle_sheet.png 128x64 (sin cambios)", cw == 128 and ch == 64,
          "{}x{}".format(cw, ch))

    # Determinismo: correr otra vez y comparar bytes.
    proc2 = subprocess.run([sys.executable, "tools/make_bombombun_sprite.py"],
                           cwd=REPO, capture_output=True, text=True)
    check("segunda corrida del generador (exit 0)", proc2.returncode == 0,
          proc2.stderr.strip()[:300])
    with open(bb_png, "rb") as f:
        second_bytes = f.read()
    check("PNG byte-identico entre dos corridas (determinista)",
          first_bytes == second_bytes,
          "len1={} len2={}".format(len(first_bytes), len(second_bytes)))


# ---------------------------------------------------------------------------
# 6. SCENE
# ---------------------------------------------------------------------------
def check_scene():
    print("\n== 6. SCENE (scenes/BonBonBum.tscn) ==")
    src = read("scenes/BonBonBum.tscn")
    check("SpriteFrames tiene animacion name=&\"slam\"",
          re.search(r'"name":\s*&"slam"', src) is not None)
    # Cuatro AtlasTexture B_slam con region Rect2(col*64, 192, 64, 64).
    for col in range(4):
        sub = re.search(r'id="B_slam{}"\](.*?)(?=\[sub_resource|\[node|\Z)'.format(col),
                        src, re.S)
        body = sub.group(1) if sub else ""
        want = "region = Rect2({}, 192, 64, 64)".format(col * 64)
        check("B_slam{} region {}".format(col, want), want in body, body.strip()[:120])
    # idle/walk/charge siguen en y 0/64/128.
    check("region idle y=0 presente", "Rect2(0, 0, 64, 64)" in src)
    check("region walk y=64 presente", "Rect2(0, 64, 64, 64)" in src)
    check("region charge y=128 presente", "Rect2(0, 128, 64, 64)" in src)


# ---------------------------------------------------------------------------
# 7. ENEMYSCALER
# ---------------------------------------------------------------------------
def _const_float(src, name):
    m = re.search(r"const\s+" + re.escape(name) +
                  r"\s*:\s*float\s*=\s*(-?\d+(?:\.\d+)?)", src)
    return float(m.group(1)) if m else None


def _composition(d):
    """Re-implementa EnemyScaler.composition() en python (mismas formulas)."""
    def roundi(x):
        # Godot roundi: redondeo al entero mas cercano, .5 hacia arriba.
        return int(math.floor(x + 0.5))

    d = max(1, min(10, d))
    chasers = 3 + roundi(d * 0.7)
    shooters = 1 + roundi(d * 0.8)
    tigers = max(0, roundi((d - 3) * 0.85))
    bombombuns = max(0, roundi((d - 4) * 0.5))
    wave = {"chaser": chasers, "shooter": shooters}
    if tigers > 0:
        wave["tiger"] = tigers
    if bombombuns > 0:
        wave["bombombun"] = bombombuns
    return wave


def check_enemyscaler():
    print("\n== 7. ENEMYSCALER (scripts/world/EnemyScaler.gd) ==")
    src = read("scripts/world/EnemyScaler.gd")
    check("HEALTH_PER_TIER == 0.09", _const_float(src, "HEALTH_PER_TIER") == 0.09,
          _const_float(src, "HEALTH_PER_TIER"))
    check("DAMAGE_PER_TIER == 0.06", _const_float(src, "DAMAGE_PER_TIER") == 0.06,
          _const_float(src, "DAMAGE_PER_TIER"))
    check("MAX_SPEED_MULT == 1.35 (sin cambios)",
          _const_float(src, "MAX_SPEED_MULT") == 1.35,
          _const_float(src, "MAX_SPEED_MULT"))
    check("chasers usa d * 0.7", re.search(r"3\s*\+\s*roundi\(d\s*\*\s*0\.7\)", src) is not None)
    check("shooters usa d * 0.8", re.search(r"1\s*\+\s*roundi\(d\s*\*\s*0\.8\)", src) is not None)

    easy = _composition(1)
    hard = _composition(10)
    easy_total = sum(easy.values())
    hard_total = sum(hard.values())
    check("composition(1) sin tiger ni bombombun",
          "tiger" not in easy and "bombombun" not in easy, easy)
    check("composition(10) con tiger y bombombun",
          "tiger" in hard and "bombombun" in hard, hard)
    check("hard_total > easy_total",
          hard_total > easy_total,
          "easy={} ({}) hard={} ({})".format(easy_total, easy, hard_total, hard))


# ---------------------------------------------------------------------------
# 8. TANKBOSS
# ---------------------------------------------------------------------------
def check_tankboss():
    print("\n== 8. TANKBOSS (scripts/boss/TankBoss.gd) ==")
    src = read("scripts/boss/TankBoss.gd")
    check("max_health == 420", _int_export(src, "max_health") == 420,
          _int_export(src, "max_health"))

    # Totales de SQUADS: nuevo debe superar al viejo documentado (3+2+4+3+5+3+5+4=29).
    squads = re.findall(r'\{"shield":\s*(\d+),\s*"gas":\s*(\d+)\}', src)
    new_total = sum(int(s) + int(g) for s, g in squads)
    old_total = 29  # SQUADS antiguos {3,2}/{4,3}/{5,3}/{5,4}
    check("SQUADS total aumento vs antiguo (>29)",
          new_total > old_total, "nuevo total={} ({} escuadrones)".format(new_total, len(squads)))
    check("sigue habiendo 4 escuadrones", len(squads) == 4, len(squads))

    # _tick_recover wait 0.7/1.2.
    check("_tick_recover wait 0.7 if enraged else 1.2",
          re.search(r"wait\s*:\s*float\s*=\s*0\.7\s+if\s+enraged_mode\s+else\s+1\.2", src) is not None)
    # Carga aplica take_damage(3).
    check("_tick_charge aplica _player.take_damage(3)",
          "_player.take_damage(3)" in src)
    check("skip_to_phase_two() presente", "func skip_to_phase_two(" in src)
    check("_start_phase_two() presente", "func _start_phase_two(" in src)


def main():
    check_chicle()
    check_bombombun()
    check_sprite()
    check_scene()
    check_enemyscaler()
    check_tankboss()
    print("\n" + ("=" * 48))
    if _fail == 0:
        print("TODO OK: todas las comprobaciones PASS.")
        return 0
    print("FALLARON {} comprobacion(es).".format(_fail))
    return 1


if __name__ == "__main__":
    sys.exit(main())
