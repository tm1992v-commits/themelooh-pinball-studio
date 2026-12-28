#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Genera addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd
dai valori predefiniti misurati in addons/themelooh_pinball_studio/dati/predefiniti_vpx.json.

Senza argomenti scrive il file; con --controlla non scrive ed esce 1 se il
file sul disco e' diverso da quello che genererebbe.
"""

import json
import struct
import sys
from pathlib import Path

RADICE = Path(__file__).resolve().parent.parent
MISURA = RADICE / "addons/themelooh_pinball_studio/dati/predefiniti_vpx.json"
USCITA = RADICE / "addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd"

# Tabella «prefisso <- pezzo della misura: nomi».
# Senza `=` il campo e' il nome in minuscolo; con `=` e' quello dato;
# il punto entra nelle tabelle annidate.
TABELLA = [
    ("TAVOLO", "table", [
        "OVERRIDE_PHYSICS", "OVERRIDE_PHYSICS_FLIPPER", "GRAVITY", "FRICTION",
        "ELASTICITY", "ELASTICITY_FALLOFF", "SCATTER", "DEFAULT_SCATTER",
        "NUDGE_TIME", "PHYSICS_MAX_LOOPS", "DIFFICULTY",
    ]),
    ("CANCELLO", "gate", [
        "ANGOLO_MAX_RAD=angle_max", "ANGOLO_MIN_RAD=angle_min", "LENGTH",
        "HEIGHT_PIVOT=height", "ROTATION", "SHOW_BRACKET", "COLLIDABLE",
        "ANGLE_MIN", "ELASTICITY", "FRICTION", "ANTI_FRICTION=damping",
        "GRAVITY_FACTOR", "TIPO=type",
    ]),
    ("MURO", "surface", [
        "ELASTICITY", "ELASTICITY_FALLOFF", "FRICTION", "SCATTER",
        "HIT_EVENT=hitEvent", "THRESHOLD", "SLINGSHOT_THRESHOLD", "DROPPABLE",
        "IS_BOTTOM_SOLID", "HEIGHT_BOTTOM", "HEIGHT_TOP", "SLINGSHOT_FORCE",
        "COLLIDABLE",
    ]),
    ("GOMMA", "rubber", [
        "HIT_HEIGHT", "HEIGHT_TOP", "THICKNESS", "HIT_EVENT=hitEvent",
        "COLLIDABLE", "STATIC_RENDERING", "ROT_X", "ROT_Y", "ROT_Z",
        "ELASTICITY", "ELASTICITY_FALLOFF", "FRICTION", "SCATTER",
    ]),
    ("RAMPA", "ramp", [
        "HEIGHT_BOTTOM", "HEIGHT_TOP", "WIDTH_BOTTOM", "WIDTH_TOP",
        "LEFT_WALL_HEIGHT", "RIGHT_WALL_HEIGHT", "HIT_EVENT=hitEvent",
        "THRESHOLD", "COLLIDABLE", "WIRE_DISTANCE_X", "WIRE_DISTANCE_Y",
        "ELASTICITY", "FRICTION", "SCATTER",
    ]),
    ("BERSAGLIO", "hittarget", [
        "LEGACY_MODE", "HIT_EVENT=hitEvent", "VISIBLE", "IS_DROPPED",
        "POSITION_Z=position.z", "SCALE_X=size.x", "SCALE_Y=size.y",
        "SCALE_Z=size.z", "ORIENTATION=rot_z", "THRESHOLD", "COLLIDABLE",
        "RAISE_DELAY", "ELASTICITY", "ELASTICITY_FALLOFF", "FRICTION",
        "SCATTER", "TIPO=target_type",
    ]),
    ("FLIPPER", "flipper", [
        "START_ANGLE", "END_ANGLE", "BASE_RADIUS", "END_RADIUS",
        "LENGTH=flipper_radius_max", "MAX_DIF_LENGTH=flipper_radius_min",
        "HEIGHT", "ENABLED", "SCATTER", "STRENGTH",
        "EOS_TORQUE=torque_damping", "EOS_TORQUE_ANGLE=torque_damping_angle",
        "RETURN_STRENGTH=return", "MASS", "ELASTICITY", "ELASTICITY_FALLOFF",
        "FRICTION", "RAMP_UP",
    ]),
    ("BUMPER", "bumper", [
        "RADIUS", "HEIGHT_SCALE", "RING_SPEED", "ORIENTATION", "THRESHOLD",
        "COLLIDABLE", "FORCE", "SCATTER",
    ]),
    ("BUCA", "kicker", [
        "RADIUS", "ENABLED", "HIT_ACCURACY", "HIT_HEIGHT", "ORIENTATION",
        "FALL_THROUGH", "LEGACY=legacy_mode", "SCATTER", "TIPO=type",
    ]),
    ("SPINNER", "spinner", [
        "LENGTH", "ROTATION", "SHOW_BRACKET", "HEIGHT", "ANGLE_MAX",
        "ANGLE_MIN", "VISIBLE", "ELASTICITY", "ANTI_FRICTION=damping",
    ]),
    ("SENSORE", "trigger", [
        "RADIUS", "ROTATION", "WIRE_THICKNESS", "SCALE_X", "SCALE_Y", "ENABLED",
        "VISIBLE", "HIT_HEIGHT", "ANIM_SPEED", "TIPO=shape",
    ]),
    ("MOLLA", "plunger", [
        "HEIGHT", "WIDTH", "Z_ADJUST", "STROKE", "PULL_SPEED=speed_pull",
        "MECH_PLUNGER", "AUTO_PLUNGER", "VISIBLE", "RELEASE_SPEED=speed_fire",
        "MECH_STRENGTH", "PARK_POSITION", "SCATTER_VELOCITY",
        "MOMENTUM_XFER=momentum_transfer", "TIPO=type",
    ]),
]

# Valori scritti a mano nel generatore (nome, valore letterale GDScript).
TAVOLO_EDITOR = [
    ("TAVOLO_ANGLE_TILT_MAX", "10.0"),
    ("TAVOLO_ANGLE_TILT_MIN", "5.0"),
    ("TAVOLO_GLASS_TOP_HEIGHT", "294.1176452636719"),
    ("TAVOLO_GLASS_BOTTOM_HEIGHT", "117.64705657958984"),
    ("TAVOLO_PLAYFIELD_MATERIAL", '"Playfield"'),
    ("PIN_TABLE_SLOPE_MIN", "4.5"),
    ("PIN_TABLE_SLOPE_MAX", "6.0"),
    ("PIN_TABLE_PROFILE", "0"),
]
TAVOLO_EXTRA = [("TAVOLO_PHYSIC_PROFILE", "1")]
CANCELLO_EXTRA = [("CANCELLO_TWO_WAY", "true"), ("CANCELLO_SCATTER", "0.0")]
RAMPA_EXTRA = [
    ("RAMPA_LEFT_WALL_HEIGHT_VISIBLE", "30.0"),
    ("RAMPA_RIGHT_WALL_HEIGHT_VISIBLE", "30.0"),
    ("RAMPA_WIRE_DIAMETER", "8.0"),
]
BERSAGLIO_EXTRA = [("BERSAGLIO_DROP_SPEED", "0.2")]
BUMPER_EXTRA = [("BUMPER_HIT_EVENT", "true")]

# numerazione dei tipi (_TIPO_)
TIPI = [
    ("CANCELLO_TIPO_GATE_WIRE_W", "1"),
    ("CANCELLO_TIPO_GATE_WIRE_RECTANGLE", "2"),
    ("CANCELLO_TIPO_GATE_PLATE", "3"),
    ("CANCELLO_TIPO_GATE_LONG_PLATE", "4"),
    ("MOLLA_TIPO_MODERN", "1"),
    ("MOLLA_TIPO_FLAT", "2"),
    ("MOLLA_TIPO_CUSTOM", "3"),
    ("RAMPA_TIPO_PIATTA", "0"),
    ("RAMPA_TIPO_4FILI", "1"),
    ("RAMPA_TIPO_2FILI", "2"),
    ("RAMPA_TIPO_3FILI_SX", "3"),
    ("RAMPA_TIPO_3FILI_DX", "4"),
    ("RAMPA_TIPO_1FILO", "5"),
    ("SENSORE_TIPO_TRIGGER_NONE", "0"),
    ("SENSORE_TIPO_TRIGGER_WIRE_A", "1"),
    ("SENSORE_TIPO_TRIGGER_STAR", "2"),
    ("SENSORE_TIPO_TRIGGER_WIRE_B", "3"),
    ("SENSORE_TIPO_TRIGGER_BUTTON", "4"),
    ("SENSORE_TIPO_TRIGGER_WIRE_C", "5"),
    ("SENSORE_TIPO_TRIGGER_WIRE_D", "6"),
    ("SENSORE_TIPO_TRIGGER_INDER", "7"),
    ("BERSAGLIO_TIPO_DROP_TARGET_BEVELED", "1"),
    ("BERSAGLIO_TIPO_DROP_TARGET_SIMPLE", "2"),
    ("BERSAGLIO_TIPO_HIT_TARGET_ROUND", "3"),
    ("BERSAGLIO_TIPO_HIT_TARGET_RECTANGLE", "4"),
    ("BERSAGLIO_TIPO_HIT_FAT_TARGET_RECTANGLE", "5"),
    ("BERSAGLIO_TIPO_HIT_FAT_TARGET_SQUARE", "6"),
    ("BERSAGLIO_TIPO_DROP_TARGET_FLAT_SIMPLE", "7"),
    ("BERSAGLIO_TIPO_HIT_FAT_TARGET_SLIM", "8"),
    ("BERSAGLIO_TIPO_HIT_TARGET_SLIM", "9"),
    ("BUCA_TIPO_KICKER_INVISIBLE", "0"),
    ("BUCA_TIPO_KICKER_HOLE", "1"),
    ("BUCA_TIPO_KICKER_CUP", "2"),
    ("BUCA_TIPO_KICKER_HOLE_SIMPLE", "3"),
    ("BUCA_TIPO_KICKER_WILLIAMS", "4"),
    ("BUCA_TIPO_KICKER_GOTTLIEB", "5"),
    ("BUCA_TIPO_KICKER_CUP2", "6"),
]

# materiale senza valori
MATERIALE = [
    ("MATERIALE_ELASTICITY", "0.0"),
    ("MATERIALE_ELASTICITY_FALLOFF", "0.0"),
    ("MATERIALE_FRICTION", "0.0"),
    ("MATERIALE_SCATTER", "0.0"),
]

# fisica: GRAVITYCONST, PALLINA_RAGGIO, MOLLA_ALTEZZA_URTO, MOLLA_MASSA,
# MOLLA_IMPULSO, dai sorgenti GPL della fisica (physconst.h, hitplunger.cpp)
FISICA = [
    ("GRAVITYCONST", "1.81751"),
    ("PALLINA_RAGGIO", "25.0"),
    ("MOLLA_ALTEZZA_URTO", "50.0"),
    ("MOLLA_MASSA", "30.0"),
    ("MOLLA_IMPULSO", "1.45"),
]


def campo(pezzo, percorso):
    cur = pezzo
    for chiave in percorso.split("."):
        if not isinstance(cur, dict) or chiave not in cur:
            raise KeyError(percorso)
        cur = cur[chiave]
    return cur


def float32_corto(valore):
    """Decimale piu' corto che riportato a 32 bit da' lo stesso numero."""
    pacchetto = struct.pack("f", valore)
    migliore = None
    for cifre in range(0, 10):
        testo = f"{valore:.{cifre}f}"
        if "." not in testo:
            testo += ".0"
        if struct.pack("f", float(testo)) == pacchetto:
            if migliore is None or len(testo) < len(migliore):
                migliore = testo
    if migliore is None:
        raise ValueError(f"nessun decimale corto per {valore!r}")
    return migliore


def letterale(valore, grezzo=False):
    if isinstance(valore, bool):
        return "true" if valore else "false"
    if isinstance(valore, int):
        return str(valore)
    if isinstance(valore, float):
        if grezzo:
            return repr(valore)
        return float32_corto(valore)
    if isinstance(valore, str):
        return json.dumps(valore, ensure_ascii=False)
    raise TypeError(f"tipo non gestito: {type(valore).__name__}")


def genera():
    dati = json.loads(MISURA.read_text(encoding="utf-8"))
    tipi = dati["tipi"]
    righe = [
        "# SPDX-License-Identifier: GPL-3.0-or-later",
        "# GENERATO da tools/genera_predefiniti.py: non si modifica a mano",
        "class_name PredefinitiVPX",
        "",
    ]

    def blocco(titolo, coppie):
        righe.append("")
        righe.append(f"# {titolo}")
        for nome, testo in coppie:
            righe.append(f"const {nome} := {testo}")

    for prefisso, pezzo_nome, nomi in TABELLA:
        if pezzo_nome not in tipi:
            raise KeyError(f"pezzo mancante nella misura: {pezzo_nome}")
        pezzo = tipi[pezzo_nome]
        coppie = []
        for voce in nomi:
            if "=" in voce:
                nome, percorso = voce.split("=", 1)
            else:
                nome = voce
                percorso = voce.lower()
            try:
                valore = campo(pezzo, percorso)
            except KeyError:
                raise SystemExit(
                    f"ERRORE: campo '{percorso}' mancante in "
                    f"'{pezzo_nome}' per {prefisso}_{nome}"
                )
            coppie.append((f"{prefisso}_{nome}",
                           letterale(valore, grezzo=(prefisso == "TAVOLO"))))
        extra = []
        if prefisso == "TAVOLO":
            extra = TAVOLO_EXTRA + TAVOLO_EDITOR
            titolo = f"{pezzo_nome} (misura)"
        elif prefisso == "CANCELLO":
            extra = CANCELLO_EXTRA
            titolo = pezzo_nome
        elif prefisso == "RAMPA":
            extra = RAMPA_EXTRA
            titolo = pezzo_nome
        elif prefisso == "BERSAGLIO":
            extra = BERSAGLIO_EXTRA
            titolo = pezzo_nome
        elif prefisso == "BUMPER":
            extra = BUMPER_EXTRA
            titolo = pezzo_nome
        else:
            titolo = pezzo_nome
        blocco(titolo, coppie)
        if extra:
            commento = "tavolo nuovo: scelte dell'editor" if prefisso == "TAVOLO" \
                else f"{pezzo_nome}: valori scritti a mano"
            righe.append("")
            righe.append(f"# {commento}")
            for nome, testo in extra:
                righe.append(f"const {nome} := {testo}")

    blocco("numerazione dei tipi", TIPI)
    blocco("materiale senza valori", MATERIALE)
    blocco("fisica: GRAVITYCONST, PALLINA_RAGGIO, MOLLA_ALTEZZA_URTO, MOLLA_MASSA, MOLLA_IMPULSO, dai sorgenti GPL della fisica (physconst.h, hitplunger.cpp)", FISICA)
    righe.append("")
    return "\n".join(righe)


def main():
    testo = genera()
    if "--controlla" in sys.argv[1:]:
        if not USCITA.exists():
            print(f"MANCANTE: {USCITA}")
            return 1
        if USCITA.read_text(encoding="utf-8") != testo:
            print(f"DIVERSO: {USCITA}")
            return 1
        print("UGUALE")
        return 0
    USCITA.write_text(testo, encoding="utf-8")
    print(f"scritto {USCITA}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
