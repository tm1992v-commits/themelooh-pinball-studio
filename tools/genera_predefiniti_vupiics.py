#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Genera motore_vpx/predefiniti_vpx.gd dai predefiniti di VUPIICS (E12, 20/12/2026).

Regola del progetto (16/12): quando si copiano DATI da VUPIICS si copia il TESTO esatto con uno script, mai a
mano e mai facendoli stampare da Godot. Qui si leggono i file di VUPIICS e si scrivono le costanti GDScript col
testo dei numeri com'e' scritto nella sorgente:
  - src/assets/blankTable.vpz/table.json    predefiniti del TAVOLO nuovo di VUPIICS (File -> New Table carica
                                            questo .vpz; i membri di PinTable pintable.h sono un'altra cosa)
  - src/assets/blankTable.vpz/parts/Gate.json  AngleMax in radianti del pezzo Gate (1.5707963705062866)
  - src/core/Settings_properties.inl        predefiniti dei PEZZI (DefaultPropsWall/Rubber/Ramp/Gate/HitTarget)
  - src/core/generated/vpinball_standalone_i.h  valori dell'enum GateType
  - src/physics/physconst.h                 DEFAULT_BALL_SIZE e GRAVITYCONST

Uso: python3 tools/genera_predefiniti_vupiics.py [VUPIICS] [uscita.gd]
"""
import json
import os
import re
import sys

QUI = os.path.dirname(os.path.abspath(__file__))
VUPIICS_PREDEFINITO = os.path.normpath(os.path.join(QUI, "..", "..", "..", "VPC_VPCommunity", "VUPIICS"))
USCITA_PREDEFINITA = os.path.normpath(os.path.join(QUI, "..", "addons", "themelooh_pinball_studio", "motore_vpx",
                                                   "predefiniti_vpx.gd"))


def leggi(path):
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def token_json(testo, chiave):
    """Testo esatto del valore di una chiave del JSON (senza passare da json.load, che riformatterebbe i numeri)."""
    m = re.search(r'"%s"\s*:\s*([^,\s][^,\n]*)' % re.escape(chiave), testo)
    if not m:
        raise SystemExit("chiave %s non trovata" % chiave)
    v = m.group(1).strip()
    if v.endswith(","):
        v = v[:-1].strip()
    return v


def numero_gd(testo):
    """Testo del numero come letterale GDScript: 0.3f -> 0.3, 25.f -> 25.0, 0.f -> 0.0 (stesso valore)."""
    t = testo.strip()
    if t.endswith("f") or t.endswith("F"):
        t = t[:-1]
    if t.endswith("."):
        t += "0"
    return t


def predefinito_inl(testo, gruppo, prop):
    """Ultimo argomento (il predefinito) di Prop...(DefaultPropsX, Prop, ..., valore); nella Settings_properties.inl."""
    # [^;]*? attraversa gli a capo dell'istruzione (es. ParkPosition) senza uscire dalla chiamata
    pat = re.compile(r"Prop\w+\(\s*%s\s*,\s*%s\s*,[^;]*?,\s*([^,]+?)\s*\)\s*;" % (re.escape(gruppo), re.escape(prop)), re.S)
    m = pat.search(testo)
    if not m:
        raise SystemExit("predefinito %s.%s non trovato" % (gruppo, prop))
    v = m.group(1).strip()
    if v.startswith("(float)(") and v.endswith(")"):
        dentro = v[len("(float)("):-1].strip()
        # espressione di soli numeri (es. (float)(0.5 / 3.0) del ParkPosition): si copia il TESTO esatto
        if re.fullmatch(r"[0-9.+\-*/ ()]+", dentro):
            return ("expr", dentro, v)
        return None  # valore calcolato con costanti (es. M_PI/2): si prende dal JSON del pezzo
    if v in ("true", "false"):
        return v
    if re.fullmatch(r"-?\d+", v):
        return v
    return numero_gd(v)


def main():
    vupiics = sys.argv[1] if len(sys.argv) > 1 else VUPIICS_PREDEFINITO
    uscita = sys.argv[2] if len(sys.argv) > 2 else USCITA_PREDEFINITA
    tavolo_txt = leggi(os.path.join(vupiics, "src", "assets", "blankTable.vpz", "table.json"))
    gate_txt = leggi(os.path.join(vupiics, "src", "assets", "blankTable.vpz", "parts", "Gate.json"))
    inl = leggi(os.path.join(vupiics, "src", "core", "Settings_properties.inl"))
    phys = leggi(os.path.join(vupiics, "src", "physics", "physconst.h"))
    idl_h = leggi(os.path.join(vupiics, "src", "core", "generated", "vpinball_standalone_i.h"))

    righe = []
    righe.append("# SPDX-License-Identifier: GPL-3.0-or-later")
    righe.append("# GENERATO da tools/genera_predefiniti_vupiics.py dai file di VUPIICS: NON si modifica a mano.")
    righe.append("# I numeri sono il TESTO esatto dei file di VUPIICS (regola 16/12): vedi il commento di ogni gruppo.")
    righe.append("class_name PredefinitiVPX")
    righe.append("")
    righe.append("# --- TAVOLO nuovo di VUPIICS: src/assets/blankTable.vpz/table.json (File -> New Table carica questo .vpz).")
    campi_tavolo = [
        ("OVERRIDE_PHYSICS", "override_physics"),
        ("PHYSIC_PROFILE", "physic_profile"),
        ("OVERRIDE_PHYSICS_FLIPPER", "override_physics_flipper"),
        ("GRAVITY", "gravity"),
        ("FRICTION", "friction"),
        ("ELASTICITY", "elasticity"),
        ("ELASTICITY_FALLOFF", "elasticity_falloff"),
        ("SCATTER", "scatter"),
        ("DEFAULT_SCATTER", "default_scatter"),
        ("NUDGE_TIME", "nudge_time"),
        ("PHYSICS_MAX_LOOPS", "physics_max_loops"),
        ("ANGLE_TILT_MAX", "angle_tilt_max"),
        ("ANGLE_TILT_MIN", "angle_tilt_min"),
        ("GLASS_TOP_HEIGHT", "glass_top_height"),
        ("GLASS_BOTTOM_HEIGHT", "glass_bottom_height"),
        ("PLAYFIELD_MATERIAL", "playfield_material"),
        ("DIFFICULTY", "difficulty"),
    ]
    # i membri di PinTable (code defaults) restano documentati per chi confronta:
    righe.append("# (PinTable di codice, src/parts/pintable.h 670-671,690-731: vetro 210/210, pendenze 4.5/6, profilo V10_8;")
    righe.append("#  il tavolo NUOVO di VUPIICS carica blankTable.vpz e prende i valori qui sotto.)")
    for nome, chiave in campi_tavolo:
        righe.append("const TAVOLO_%s := %s" % (nome, token_json(tavolo_txt, chiave)))
    righe.append("")
    righe.append("# --- PinTable di codice, src/parts/pintable.cpp 3786-3787 e 3804 (SetLoadDefaults): pendenza e profilo")
    pin_cpp = leggi(os.path.join(vupiics, "src", "parts", "pintable.cpp"))
    for nome, chiave in (("SLOPE_MIN", "m_angletiltMin"), ("SLOPE_MAX", "m_angletiltMax")):
        m = re.search(r"%s\s*=\s*([0-9.]+f?)\s*;" % chiave, pin_cpp)
        righe.append("const PIN_TABLE_%s := %s" % (nome, numero_gd(m.group(1))))
    righe.append("# PhysicProfile::V10_8 = 0 (src/physics/physconst.h 146)")
    m = re.search(r"V10_8\s*=\s*(\d+)", leggi(os.path.join(vupiics, "src", "physics", "physconst.h")))
    righe.append("const PIN_TABLE_PROFILE := %s" % m.group(1))
    righe.append("")
    righe.append("# --- enum GateType: src/core/generated/vpinball_standalone_i.h 721-726")
    for nome in ("GateWireW", "GateWireRectangle", "GatePlate", "GateLongPlate"):
        m = re.search(r"%s\s*=\s*(\d+)" % nome, idl_h)
        righe.append("const CANCELLO_TIPO_%s := %s" % (re.sub(r"(?<!^)(?=[A-Z])", "_", nome).upper(), m.group(1)))
    righe.append("# AngleMax del pezzo Gate in RADIANTI: src/assets/blankTable.vpz/parts/Gate.json (angle_max)")
    righe.append("const CANCELLO_ANGOLO_MAX_RAD := %s" % token_json(gate_txt, "angle_max"))
    righe.append("const CANCELLO_ANGOLO_MIN_RAD := %s" % token_json(gate_txt, "angle_min"))
    righe.append("")
    righe.append("# --- pallina e gravita': src/physics/physconst.h 45, 58")
    m = re.search(r"#define\s+DEFAULT_BALL_SIZE\s+([0-9.]+f?)", phys)
    righe.append("const PALLINA_RAGGIO := %s  # DEFAULT_BALL_SIZE %s" % (numero_gd(m.group(1)), m.group(1)))
    m = re.search(r"#define\s+GRAVITYCONST\s+([0-9.]+f?)", phys)
    righe.append("const GRAVITYCONST := %s  # GRAVITYCONST %s" % (numero_gd(m.group(1)), m.group(1)))
    righe.append("")

    gruppi = [
        ("MURO", "DefaultPropsWall", [
            ("ELASTICITY", "Elasticity"), ("ELASTICITY_FALLOFF", "ElasticityFallOff"), ("FRICTION", "Friction"),
            ("SCATTER", "Scatter"), ("HIT_EVENT", "HitEvent"), ("THRESHOLD", "HitThreshold"),
            ("SLINGSHOT_THRESHOLD", "SlingshotThreshold"), ("DROPPABLE", "Droppable"), ("IS_BOTTOM_SOLID", "IsBottomSolid"),
            ("HEIGHT_BOTTOM", "HeightBottom"), ("HEIGHT_TOP", "HeightTop"), ("SLINGSHOT_FORCE", "SlingshotForce"),
            ("COLLIDABLE", "Collidable"),
        ]),
        ("GOMMA", "DefaultPropsRubber", [
            ("HIT_HEIGHT", "HitHeight"), ("HEIGHT_TOP", "Height"), ("THICKNESS", "Thickness"), ("HIT_EVENT", "HitEvent"),
            ("COLLIDABLE", "Collidable"), ("STATIC_RENDERING", "EnableStaticRendering"), ("ROT_X", "RotX"),
            ("ROT_Y", "RotY"), ("ROT_Z", "RotZ"), ("ELASTICITY", "Elasticity"), ("ELASTICITY_FALLOFF", "ElasticityFalloff"),
            ("FRICTION", "Friction"), ("SCATTER", "Scatter"),
        ]),
        ("RAMPA", "DefaultPropsRamp", [
            ("HEIGHT_BOTTOM", "HeightBottom"), ("HEIGHT_TOP", "HeightTop"), ("WIDTH_BOTTOM", "WidthBottom"),
            ("WIDTH_TOP", "WidthTop"), ("LEFT_WALL_HEIGHT", "LeftWallHeight"), ("RIGHT_WALL_HEIGHT", "RightWallHeight"),
            ("LEFT_WALL_HEIGHT_VISIBLE", "LeftWallHeightVisible"), ("RIGHT_WALL_HEIGHT_VISIBLE", "RightWallHeightVisible"),
            ("HIT_EVENT", "HitEvent"), ("THRESHOLD", "HitThreshold"), ("COLLIDABLE", "Collidable"),
            ("WIRE_DIAMETER", "WireDiameter"), ("WIRE_DISTANCE_X", "WireDistanceX"),
            ("WIRE_DISTANCE_Y", "WireDistanceY"), ("ELASTICITY", "Elasticity"), ("FRICTION", "Friction"),
            ("SCATTER", "Scatter"),
        ]),
        ("CANCELLO", "DefaultPropsGate", [
            ("LENGTH", "Length"), ("HEIGHT_PIVOT", "Height"), ("ROTATION", "Rotation"), ("SHOW_BRACKET", "ShowBracket"),
            ("COLLIDABLE", "Collidable"), ("ANGLE_MIN", "AngleMin"), ("TWO_WAY", "TwoWay"), ("ELASTICITY", "Elasticity"),
            ("FRICTION", "Friction"), ("ANTI_FRICTION", "AntiFriction"), ("SCATTER", "Scatter"),
            ("GRAVITY_FACTOR", "GravityFactor"),
        ]),
        ("BERSAGLIO", "DefaultPropsHitTarget", [
            ("LEGACY_MODE", "LegacyMode"), ("HIT_EVENT", "HitEvent"), ("VISIBLE", "Visible"), ("IS_DROPPED", "IsDropped"),
            ("POSITION_Z", "Position_Z"), ("SCALE_X", "ScaleX"), ("SCALE_Y", "ScaleY"), ("SCALE_Z", "ScaleZ"),
            ("ORIENTATION", "Orientation"), ("THRESHOLD", "HitThreshold"), ("DROP_SPEED", "DropSpeed"),
            ("COLLIDABLE", "Collidable"), ("RAISE_DELAY", "RaiseDelay"),
            ("ELASTICITY", "Elasticity"), ("ELASTICITY_FALLOFF", "ElasticityFalloff"), ("FRICTION", "Friction"),
            ("SCATTER", "Scatter"),
        ]),
        ("FLIPPER", "DefaultPropsFlipper", [
            ("START_ANGLE", "StartAngle"), ("END_ANGLE", "EndAngle"), ("BASE_RADIUS", "BaseRadius"),
            ("END_RADIUS", "EndRadius"), ("LENGTH", "Length"), ("MAX_DIF_LENGTH", "MaxDifLength"),
            ("HEIGHT", "Height"), ("ENABLED", "Enabled"), ("SCATTER", "Scatter"), ("STRENGTH", "Strength"),
            ("EOS_TORQUE", "EOSTorque"), ("EOS_TORQUE_ANGLE", "EOSTorqueAngle"),
            ("RETURN_STRENGTH", "ReturnStrength"), ("MASS", "Mass"), ("ELASTICITY", "Elasticity"),
            ("ELASTICITY_FALLOFF", "ElasticityFalloff"), ("FRICTION", "Friction"), ("RAMP_UP", "RampUp"),
        ]),
        ("BUMPER", "DefaultPropsBumper", [
            ("RADIUS", "Radius"), ("HEIGHT_SCALE", "HeightScale"), ("RING_SPEED", "RingSpeed"),
            ("ORIENTATION", "Orientation"), ("THRESHOLD", "Threshold"), ("HIT_EVENT", "HasHitEvent"),
            ("COLLIDABLE", "Collidable"), ("FORCE", "Force"), ("SCATTER", "Scatter"),
        ]),
        ("BUCA", "DefaultPropsKicker", [
            ("RADIUS", "Radius"), ("ENABLED", "Enabled"), ("HIT_ACCURACY", "HitAccuracy"),
            ("HIT_HEIGHT", "HitHeight"), ("ORIENTATION", "Orientation"), ("FALL_THROUGH", "FallThrough"),
            ("LEGACY", "Legacy"), ("SCATTER", "Scatter"),
        ]),
        ("SPINNER", "DefaultPropsSpinner", [
            ("LENGTH", "Length"), ("ROTATION", "Rotation"), ("SHOW_BRACKET", "ShowBracket"),
            ("HEIGHT", "Height"), ("ANGLE_MAX", "AngleMax"), ("ANGLE_MIN", "AngleMin"),
            ("VISIBLE", "Visible"), ("ELASTICITY", "Elasticity"), ("ANTI_FRICTION", "AntiFriction"),
        ]),
        ("SENSORE", "DefaultPropsTrigger", [
            ("RADIUS", "Radius"), ("ROTATION", "Rotation"), ("WIRE_THICKNESS", "WireThickness"),
            ("SCALE_X", "ScaleX"), ("SCALE_Y", "ScaleY"), ("ENABLED", "Enabled"), ("VISIBLE", "Visible"),
            ("HIT_HEIGHT", "HitHeight"), ("ANIM_SPEED", "AnimSpeed"),
        ]),
        # E12 Passo 7 (Plunger): nomi e predefiniti di DefaultPropsPlunger (Settings_properties.inl 1152-1183).
        # Il tipo (PlungerTypeModern=1) e l'enum sono sotto, a parte.
        ("MOLLA", "DefaultPropsPlunger", [
            ("HEIGHT", "Height"), ("WIDTH", "Width"), ("Z_ADJUST", "ZAdjust"), ("STROKE", "Stroke"),
            ("PULL_SPEED", "PullSpeed"), ("MECH_PLUNGER", "MechPlunger"), ("AUTO_PLUNGER", "AutoPlunger"),
            ("VISIBLE", "Visible"), ("RELEASE_SPEED", "ReleaseSpeed"), ("MECH_STRENGTH", "MechStrength"),
            ("PARK_POSITION", "ParkPosition"), ("SCATTER_VELOCITY", "ScatterVelocity"),
            ("MOMENTUM_XFER", "MomentumXfer"),
        ]),
    ]
    generate = []   # righe da verificare testo per testo nel file scritto
    for pref, gruppo, campi in gruppi:
        righe.append("# --- %s: src/core/Settings_properties.inl" % gruppo)
        for nome, prop in campi:
            v = predefinito_inl(inl, gruppo, prop)
            if isinstance(v, tuple) and v[0] == "expr":
                # espressione numerica copiata com'e' (es. ParkPosition del Plunger: (float)(0.5 / 3.0))
                riga = "const %s_%s := %s  # (float)(%s) in Settings_properties.inl" % (pref, nome, v[1], v[1])
                righe.append(riga)
                generate.append((riga, v[2], gruppo, prop))
                continue
            if v is None:
                # valore calcolato nell'inl (es. M_PI/2): lo si prende dal JSON del pezzo
                if gruppo == "DefaultPropsGate" and prop == "AngleMax":
                    v = token_json(gate_txt, "angle_max")
                else:
                    raise SystemExit("predefinito calcolato non gestito: %s.%s" % (gruppo, prop))
            riga = "const %s_%s := %s" % (pref, nome, v)
            righe.append(riga)
            generate.append((riga, v, gruppo, prop))
        righe.append("")
    # PlungerType: enum in vpinball_standalone_i.h 678-682 e predefinito in Settings_properties.inl 1158
    righe.append("# --- enum PlungerType (tipo del Plunger): src/core/generated/vpinball_standalone_i.h 678-682")
    for nome in ("PlungerTypeModern", "PlungerTypeFlat", "PlungerTypeCustom"):
        m = re.search(r"%s\s*=\s*(\d+)" % nome, idl_h)
        if not m:
            raise SystemExit("enum PlungerType valore %s non trovato" % nome)
        riga = "const MOLLA_TIPO_%s := %s" % (nome.replace("PlungerType", "").upper(), m.group(1))
        righe.append(riga)
        generate.append((riga, m.group(1), "enum PlungerType", nome))
    m = re.search(r"PropEnum1\(\s*DefaultPropsPlunger\s*,\s*PlungerType\s*,[^;]*?,\s*PlungerType,\s*(PlungerType\w+)\s*,", inl)
    if not m:
        raise SystemExit("predefinito DefaultPropsPlunger.PlungerType non trovato")
    tipo_def = m.group(1)
    numero_tipo = re.search(r"%s\s*=\s*(\d+)" % tipo_def, idl_h)
    if not numero_tipo:
        raise SystemExit("enum PlungerType valore %s non trovato" % tipo_def)
    riga = "const MOLLA_TIPO := %s  # DefaultPropsPlunger.PlungerType = %s" % (numero_tipo.group(1), tipo_def)
    righe.append(riga)
    generate.append((riga, numero_tipo.group(1), "DefaultPropsPlunger", "PlungerType"))
    righe.append("")
    # RampType: enum in vpinball_standalone_i.h 670-677 (tipi di rampa di VUPIICS)
    righe.append("# --- enum RampType (tipo di rampa): src/core/generated/vpinball_standalone_i.h 670-677")
    for nome, corto in (("RampTypeFlat", "PIATTA"), ("RampType4Wire", "4FILI"), ("RampType2Wire", "2FILI"),
                        ("RampType3WireLeft", "3FILI_SX"), ("RampType3WireRight", "3FILI_DX"), ("RampType1Wire", "1FILO")):
        m = re.search(r"%s\s*=\s*(\d+)" % nome, idl_h)
        if not m:
            raise SystemExit("enum RampType valore %s non trovato" % nome)
        riga = "const RAMPA_TIPO_%s := %s" % (corto, m.group(1))
        righe.append(riga)
        generate.append((riga, m.group(1), "enum RampType", nome))
    righe.append("")
    # costanti del pistone in src/physics/hitplunger.cpp: altezza d'urto, massa del pistone, fattore dell'impulso
    righe.append("# --- pistone: src/physics/hitplunger.cpp (PLUNGERHEIGHT, m_mass, fattore dell'impulso di Collide)")
    hitpl = leggi(os.path.join(vupiics, "src", "physics", "hitplunger.cpp"))
    for pref, pat, descr in (
            ("MOLLA_ALTEZZA_URTO", r"#define\s+PLUNGERHEIGHT\s+([0-9.]+f?)", "PLUNGERHEIGHT"),
            ("MOLLA_MASSA", r"m_mass\s*=\s*([0-9.]+f?)\s*;", "PlungerMoverObject::m_mass"),
            ("MOLLA_IMPULSO", r"dot\s*\*\s*-([0-9.]+f?)\s*/", "HitPlunger::Collide dot * -1.45f")):
        m = re.search(pat, hitpl)
        if not m:
            raise SystemExit("costante del pistone non trovata: %s" % descr)
        riga = "const %s := %s  # %s" % (pref, numero_gd(m.group(1)), descr)
        righe.append(riga)
        generate.append((riga, numero_gd(m.group(1)), "hitplunger.cpp", descr))
    righe.append("")
    # GateType dei defaults: GateWireW -> numero
    m = re.search(r"GateWireW\s*=\s*(\d+)", idl_h)
    righe.append("# GateType predefinito del cancello (DefaultPropsGate.GateType = GateWireW): vpinball_standalone_i.h 722")
    righe.append("const CANCELLO_TIPO := %s" % m.group(1))
    righe.append("")
    # enum TriggerShape, TargetType, KickerType (vpinball_standalone_i.h 660-720, 832-840)
    for enum, pref, nomi in (
            ("TriggerShape", "SENSORE_TIPO", ["TriggerNone", "TriggerWireA", "TriggerStar", "TriggerWireB",
                                              "TriggerButton", "TriggerWireC", "TriggerWireD", "TriggerInder"]),
            ("TargetType", "BERSAGLIO_TIPO", ["DropTargetBeveled", "DropTargetSimple", "HitTargetRound",
                                              "HitTargetRectangle", "HitFatTargetRectangle", "HitFatTargetSquare",
                                              "DropTargetFlatSimple", "HitFatTargetSlim", "HitTargetSlim"]),
            ("KickerType", "BUCA_TIPO", ["KickerInvisible", "KickerHole", "KickerCup", "KickerHoleSimple",
                                         "KickerWilliams", "KickerGottlieb", "KickerCup2"])):
        righe.append("# --- enum %s: src/core/generated/vpinball_standalone_i.h" % enum)
        for nome in nomi:
            m = re.search(r"%s\s*=\s*(\d+)" % nome, idl_h)
            if not m:
                raise SystemExit("enum %s valore %s non trovato" % (enum, nome))
            righe.append("const %s_%s := %s" % (pref, re.sub(r"(?<!^)(?=[A-Z])", "_", nome).upper(), m.group(1)))
        righe.append("")
    # predefiniti degli enum dei pezzi (Settings_properties.inl: TriggerShape TriggerWireA, TargetType DropTargetSimple,
    # KickerType KickerHole)
    for pref, gruppo, prop, nome in (
            ("SENSORE_TIPO", "DefaultPropsTrigger", "Shape", "TriggerWireA"),
            ("BERSAGLIO_TIPO", "DefaultPropsHitTarget", "TargetType", "DropTargetSimple"),
            ("BUCA_TIPO", "DefaultPropsKicker", "KickerType", "KickerHole")):
        m = re.search(r"Prop\w+\(\s*%s\s*,\s*%s\s*,[^;]*?,\s*%s\b" % (gruppo, prop, nome), inl)
        if not m:
            raise SystemExit("predefinito enum %s.%s non trovato" % (gruppo, prop))
        righe.append("const %s := %s  # %s.%s = %s" % (pref, re.search(r"%s\s*=\s*(\d+)" % nome, idl_h).group(1), gruppo, prop, nome))
    righe.append("")
    # predefiniti fisici del MATERIALE (src/parts/Material.h, costruttore Material(): tutti 0)
    mat_h = leggi(os.path.join(vupiics, "src", "parts", "Material.h"))
    righe.append("# --- materiale fisico: src/parts/Material.h (costruttore Material(), m_fElasticity ecc.)")
    for pref, campo in (("ELASTICITY", "m_fElasticity"), ("ELASTICITY_FALLOFF", "m_fElasticityFalloff"),
                        ("FRICTION", "m_fFriction"), ("SCATTER", "m_fScatterAngle")):
        m = re.search(r"%s\(([-0-9.f]+)\)" % campo, mat_h)
        if not m:
            raise SystemExit("predefinito Material.%s non trovato" % campo)
        righe.append("const MATERIALE_%s := %s" % (pref, numero_gd(m.group(1))))
    righe.append("")

    testo = "\n".join(righe) + "\n"
    with open(uscita, "w", encoding="utf-8") as f:
        f.write(testo)
    print("scritto %s: %d righe" % (uscita, len(righe) + 1))
    # verifica testo per testo: rilegge il file scritto e controlla i valori del tavolo contro il JSON
    riletto = leggi(uscita)
    for nome, chiave in campi_tavolo:
        tok = token_json(tavolo_txt, chiave)
        riga_attesa = "const TAVOLO_%s := %s" % (nome, tok)
        if riga_attesa not in riletto:
            raise SystemExit("Verifica fallita: manca «%s»" % riga_attesa)
    print("verifica testo per testo: %d costanti del tavolo uguali al token di blankTable.vpz/table.json" % len(campi_tavolo))
    # verifica testo per testo delle costanti dei pezzi: la riga scritta contiene il testo del valore letto in VUPIICS
    for riga, valore, gruppo, prop in generate:
        if riga not in riletto:
            raise SystemExit("Verifica fallita: manca «%s»" % riga)
        if str(valore) not in riga:
            raise SystemExit("Verifica fallita: %s.%s = %s non è in «%s»" % (gruppo, prop, valore, riga))
    print("verifica testo per testo: %d costanti dei pezzi con il valore letto in VUPIICS" % len(generate))


if __name__ == "__main__":
    main()
