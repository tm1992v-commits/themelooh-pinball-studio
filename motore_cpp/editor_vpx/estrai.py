#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Copies UNCHANGED functions and data classes of VPX (GPLv3+ files only) into estratti/ for the PRO editor library.
Usage: estrai.py VUPIICS_FOLDER [--verifica]     (--verifica: writes nothing, says whether every extract is identical)
28/12/2026. A source file without the GPLv3 line in its first 3 lines is refused. estratti/parts/ramp_mesh.cpp was
made earlier with the same rule and is checked line by line too."""
import os, re, sys, subprocess
QUI = os.path.dirname(os.path.abspath(__file__))
# part: (class, functions in order, static blocks by first text, data class, mesh headers)
PEZZI = {
 "surface": ("Surface", ["GenerateMesh", "ExportMesh"], [], "SurfaceData", []),
 "rubber": ("Rubber", ["GetEditorWireframe", "GetEditorOutline", "GetSplineVertex", "GetCentralCurve", "ExportMesh", "GenerateMesh", "UpdateRubber"], [], "RubberData", []),
 "flipper": ("Flipper", ["GetVertices", "ExportMesh", "GenerateBaseMesh"], ["static constexpr float vertsTipBottomf", "static const Vertex3Ds* const vertsTipBottom ",
   "static constexpr float vertsTipTopf", "static const Vertex3Ds* const vertsTipTop ", "static constexpr float vertsBaseBottomf",
   "static const Vertex3Ds* const vertsBaseBottom ", "static constexpr float vertsBaseTopf", "static const Vertex3Ds* const vertsBaseTop ",
   "static void ApplyFix("], "FlipperData", ["flipperBase"]),
 "bumper": ("Bumper", ["ExportMesh", "GenerateBaseMesh", "GenerateSocketMesh", "GenerateRingMesh", "GenerateCapMesh"], [], "BumperData",
   ["bumperBaseMesh", "bumperCapMesh", "bumperRingMesh", "bumperSocketMesh"]),
 "gate": ("Gate", ["SetGateType", "ExportMesh", "GenerateBracketMesh", "GenerateWireMesh"], [], "GateData",
   ["gateBracketMesh", "gateLongPlateMesh", "gatePlateMesh", "gateWireMesh", "gateWireRectangleMesh"]),
 "spinner": ("Spinner", ["ExportMesh", "UpdatePlate"], [], "SpinnerData", ["spinnerBracketMesh", "spinnerPlateMesh"]),
 "hittarget": ("HitTarget", ["SetMeshType", "GenerateMesh", "TransformVertices", "GetEditorWireframe", "ExportMesh"], [], "HitTargetData", ["dropTargetT2Mesh", "dropTargetT3Mesh",
   "dropTargetT4Mesh", "hitTargetFatRectangleMesh", "hitTargetFatSquareMesh", "hitTargetRectangleMesh", "hitTargetRoundMesh",
   "hitTargetT1SlimMesh", "hitTargetT2SlimMesh"]),
 "kicker": ("Kicker", ["ExportMesh", "GenerateMesh"], [], "KickerData", ["kickerCupMesh", "kickerGottlieb", "kickerHitMesh", "kickerHoleMesh",
   "kickerSimpleHoleMesh", "kickerT1Mesh", "kickerWilliams"]),
 "trigger": ("Trigger", ["SetupMeshData", "GetWireOutline", "ExportMesh", "GenerateMesh"], [], "TriggerData", ["triggerButtonMesh", "triggerInderMesh",
   "triggerSimpleMesh", "triggerStarMesh", "triggerWireDMesh"]),
 "primitive": ("Primitive", ["RecalculateMatrices", "TransformVertices", "GetEditorTriangles", "GetEditorWireframe", "CalculateBuiltinOriginal", "ExportMesh"], [], "PrimitiveData", []),
 # parts without a 3D shape of their own: only the data and what the drawing from above asks
 "decal": ("Decal", ["GetEditorQuad"], [], "DecalData", []),
 "light": ("Light", [], [], "LightData", ["bulbLightMesh", "bulbSocketMesh"]),
 "plunger": ("Plunger", ["RenderSetup"], ["static constexpr PlungerCoord modernCoords", "static const PlungerDesc modernDesc",
   "constexpr static PlungerDesc flatDesc", "static const char *nextTipToken", "#define PLUNGER_FRAME_COUNT"], "PlungerData", []),
 "flasher": ("Flasher", [], [], "FlasherData", []),
 "dispreel": ("DispReel", [], [], "DispReelData", []),
 "textbox": ("Textbox", [], [], "TextboxData", []),
 "lightseq": ("LightSeq", [], [], "LightSeqData", []),
 "timer": ("Timer", [], [], "TimerData", []),
 "ball": ("Ball", [], [], "BallData", []),
}
# small structures the data header needs before the data class
STRUTTURE = {"plunger": ["struct PlungerCoord", "struct PlungerDesc"]}
# drawing from above of the classic VPX editor (src/ui/win/parts, GPLv3+): file prefix -> functions
DISEGNO = {p: ["UIRenderPass1", "UIRenderPass2"] for p in ("Ball", "Bumper", "Decal", "DispReel", "Flasher", "Flipper", "Gate", "HitTarget",
   "Kicker", "Light", "LightSeq", "Plunger", "Primitive", "Ramp", "Rubber", "Spinner", "Surface", "Textbox", "Timer", "Trigger")}
DISEGNO["Light"] = DISEGNO["Light"] + ["RenderOutline"]
DISEGNO["LightSeq"] = DISEGNO["LightSeq"] + ["RenderOutline"]

def leggi(src, rel):
    t = open(os.path.join(src, rel), encoding="utf-8", errors="replace").read().replace("\r\n", "\n").split("\n")
    if not any("GPLv3" in r for r in t[:3]):
        sys.exit("RIFIUTATO (manca la riga GPLv3+): " + rel)
    return t

def blocco(righe, i):
    """from line i to the end of the block: a line closed by ';' on its own, or the first '}' at column 0"""
    j = i
    if righe[i].startswith("#") or (righe[i].count("{") == righe[i].count("}") and righe[i].rstrip().endswith(";")):
        return i, j
    while not righe[j].startswith("}"):
        j += 1
        if j >= len(righe): sys.exit("fine del blocco non trovata: " + righe[i])
    return i, j

def trova(righe, regola, nome):
    v = [i for i, r in enumerate(righe) if regola(r)]
    if not v: sys.exit("non trovato: " + nome)
    return v

def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    base = sys.argv[1]; src = os.path.join(base, "src"); solo = "--verifica" in sys.argv
    commit = subprocess.run(["git", "-C", base, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    fuori = {}
    ie = leggi(src, "core/ieditable.h")
    a, b = blocco(ie, trova(ie, lambda r: r.startswith("class BaseProperty"), "BaseProperty")[0])
    fuori["estratti/core/base_property.h"] = (["core/ieditable.h %d-%d" % (a+1, b+1)], ["#pragma once", "#include \"core/stdafx.h\""], [ie[a:b+1]])
    for pezzo, (cl, funzioni, statici, dati, mesh) in PEZZI.items():
        h = leggi(src, "parts/%s.h" % pezzo)
        righe, pezzi = [], []
        for inizio in STRUTTURE.get(pezzo, []) + ["class %s final" % dati]:
            a, b = blocco(h, trova(h, lambda r, s=inizio: r.startswith(s), inizio)[0])
            righe.append("parts/%s.h %d-%d %s" % (pezzo, a+1, b+1, inizio.split()[1])); pezzi.append(h[a:b+1])
        fuori["estratti/parts/%s_dati.h" % pezzo] = (righe, ["#pragma once", "#include \"core/base_property.h\""], pezzi)
        c = leggi(src, "parts/%s.cpp" % pezzo)
        righe, pezzi = [], []
        voci = [(s, trova(c, lambda r, s=s: r.startswith(s), s)) for s in statici]
        for f in funzioni:
            regola = re.compile(r"^[A-Za-z].*\b%s::%s\(" % (cl, f))
            voci.append((cl + "::" + f, trova(c, lambda r, g=regola: bool(g.match(r)), cl + "::" + f)))
        for nome, inizi in voci:
            for i in inizi:
                a, b = blocco(c, i)
                while a > 0 and c[a-1].startswith("//"): a -= 1
                righe.append("parts/%s.cpp %d-%d %s" % (pezzo, a+1, b+1, nome.strip())); pezzi.append(c[a:b+1])
        fuori["estratti/parts/%s_mesh.cpp" % pezzo] = (righe, ["#include \"core/stdafx.h\"", "#include \"parts/%s.h\"" % pezzo]
            + ["#include \"meshes/%s.h\"" % m for m in mesh], pezzi)
        if not pezzi: del fuori["estratti/parts/%s_mesh.cpp" % pezzo]
        for m in mesh:
            fuori["estratti/meshes/%s.h" % m] = (None, None, [leggi(src, "meshes/%s.h" % m)])
    for p, funzioni in DISEGNO.items():
        c = leggi(src, "ui/win/parts/%sWinUIPart.cpp" % p); righe, pezzi = [], []
        for f in funzioni:
            for i in trova(c, lambda r, f=f: r.startswith("void %sWinUIPart::%s(" % (p, f)), p + "::" + f):
                a, b = blocco(c, i); righe.append("ui/win/parts/%sWinUIPart.cpp %d-%d %s" % (p, a+1, b+1, f)); pezzi.append(c[a:b+1])
        fuori["estratti/disegno/%s_disegno.cpp" % p.lower()] = (righe, ["#include \"core/stdafx.h\"", "#include \"disegno/%sWinUIPart.h\"" % p], pezzi)
    # texture coordinates of the walls: the physics library of TPS does not need them, the shape of a wall does
    c = leggi(src, "math/dragpoint.cpp")
    a, b = blocco(c, trova(c, lambda r: r.startswith("void DragPointCurve::GetTextureCoords("), "GetTextureCoords")[0])
    fuori["estratti/math/dragpoint_uv.cpp"] = (["math/dragpoint.cpp %d-%d DragPointCurve::GetTextureCoords" % (a+1, b+1)],
        ["#include \"core/stdafx.h\"", "#include \"math/dragpoint.h\""], [c[a:b+1]])
    # tone curves and bloom of the baking (VUPIICS), used by src/foto_luci_vpx.cpp
    c = leggi(src, "renderer/Export2D.cpp"); righe, pezzi = [], []
    for f in ("AgX", "Reinhard", "Filmic", "Neutral", "Tonemap", "FBToneMapVpx", "BloomCutoffVpx", "BloomSample", "static constexpr float BLOOM_REACH", "BloomVPX"):
        inizio = f if f.startswith("static") else "static void %s(" % f
        a, b = blocco(c, trova(c, lambda r, s=inizio: r.startswith(s), f)[0])
        righe.append("renderer/Export2D.cpp %d-%d %s" % (a+1, b+1, f.split()[-1])); pezzi.append(c[a:b+1])
    fuori["estratti/renderer/bagliore.h"] = (righe, ["#pragma once", "#include <algorithm>", "#include <cmath>", "#include <cstdint>", "#include <cstring>", "#include <vector>"], pezzi)
    male = 0
    for nome, (righe, inc, pezzi) in sorted(fuori.items()):
        if righe is None:
            testo = "\n".join(pezzi[0])
        else:
            testo = "// license:GPLv3+\n// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X\n" \
                "// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).\n" \
                "// Source lines in src/:\n" + "".join("//   %s\n" % r for r in righe) + "\n".join(inc) + "\n\n" \
                + "\n\n".join("\n".join(p) for p in pezzi) + "\n"
        p = os.path.join(QUI, nome)
        if solo:
            ok = os.path.isfile(p) and open(p, encoding="utf-8").read() == testo
            male += not ok
            if not ok: print("DIVERSO:", nome)
        else:
            os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "w", encoding="utf-8").write(testo)
    ramp = "\n".join(leggi(src, "parts/ramp.cpp")); mio = open(os.path.join(QUI, "estratti/parts/ramp_mesh.cpp"), encoding="utf-8").read()
    for r in ((165,172),(187,347),(351,388),(982,989),(991,1043),(1045,1168),(1948,2114),(2118,2314)):
        if "\n".join(ramp.split("\n")[r[0]-1:r[1]]) not in mio: male += 1; print("DIVERSO: ramp_mesh.cpp righe", r)
    print("==== ESTRATTI: %d file, %d diversi (VUPIICS %s) ====" % (len(fuori) + 1, male, commit)); sys.exit(1 if male else 0)
main()
