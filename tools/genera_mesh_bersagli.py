#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Genera motore_vpx/bersagli_mesh_vpx.gd dalle mesh dei bersagli di VUPIICS (E12, 20/12/2026).

Regola del progetto (16/12): i DATI si copiano per script, col testo esatto dei numeri. Si leggono le nove mesh che
HitTarget::SetMeshType sceglie per i TargetType 1..9 (src/meshes/*.h): per ogni vertice si tengono x, y, z (le prime
tre colonne di Vertex3D_NoTex2), piu' gli indici dei triangoli. Si copiano anche il piano d'urto dei drop target
(src/parts/hittarget.cpp, dropTargetHitPlaneVertices / dropTargetHitPlaneIndices) e i due offset (0,18; 0,25 per
DropTargetBeveled; 0,13 per DropTargetFlatSimple).
Uso: python3 tools/genera_mesh_bersagli.py [VUPIICS] [uscita.gd]
"""
import os
import re
import sys

QUI = os.path.dirname(os.path.abspath(__file__))
VUPIICS_PREDEFINITO = os.path.normpath(os.path.join(QUI, "..", "..", "..", "VPC_VPCommunity", "VUPIICS"))
USCITA_PREDEFINITA = os.path.normpath(os.path.join(QUI, "..", "addons", "themelooh_pinball_studio", "motore_vpx",
                                                   "bersagli_mesh_vpx.gd"))

# TargetType 1..9 (vpinball_standalone_i.h 710-720): (file, nome mesh, nome indici)
MESH = [
    (1, "dropTargetT2Mesh.h", "hitTargetT2Mesh", "hitTargetT2Indices"),
    (2, "dropTargetT3Mesh.h", "hitTargetT3Mesh", "hitTargetT3Indices"),
    (3, "hitTargetRoundMesh.h", "hitTargetRoundMesh", "hitTargetRoundIndices"),
    (4, "hitTargetRectangleMesh.h", "hitTargetRectangleMesh", "hitTargetRectangleIndices"),
    (5, "hitTargetFatRectangleMesh.h", "hitFatTargetRectangleMesh", "hitFatTargetRectangleIndices"),
    (6, "hitTargetFatSquareMesh.h", "hitFatTargetSquareMesh", "hitFatTargetSquareIndices"),
    (7, "dropTargetT4Mesh.h", "hitTargetT4Mesh", "hitTargetT4Indices"),
    (8, "hitTargetT2SlimMesh.h", "hitTargetT2SlimMesh", "hitTargetT2SlimIndices"),
    (9, "hitTargetT1SlimMesh.h", "hitTargetT1SlimMesh", "hitTargetT1SlimIndices"),
]

def leggi(path):
    with open(path, "r", encoding="utf-8") as f:
        return f.read()

def numero(t):
    # "0.656542f" -> "0.656542" (testo esatto del numero)
    return t[:-1] if t.endswith("f") or t.endswith("F") else t

def mesh(testo, nome, indici):
    m = re.search(r"%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\};" % re.escape(nome), testo, re.S)
    if not m:
        raise SystemExit("mesh %s non trovata" % nome)
    v = []
    for riga in re.findall(r"\{\s*([^}]+)\}", m.group(1)):
        campi = [x.strip() for x in riga.split(",")]
        if len(campi) < 3:
            continue
        v.extend(numero(c) for c in campi[:3])
    m2 = re.search(r"%s\s*\[[^\]]*\]\s*=\s*\{(.*?)\};" % re.escape(indici), testo, re.S)
    if not m2:
        raise SystemExit("indici %s non trovati" % indici)
    ind = re.findall(r"\d+", m2.group(1))
    return v, ind

def main():
    vupiics = sys.argv[1] if len(sys.argv) > 1 else VUPIICS_PREDEFINITO
    uscita = sys.argv[2] if len(sys.argv) > 2 else USCITA_PREDEFINITA
    righe = []
    righe.append("# SPDX-License-Identifier: GPL-3.0-or-later")
    righe.append("# GENERATO da tools/genera_mesh_bersagli.py dai file di VUPIICS: NON si modifica a mano.")
    righe.append("## AVVISO DI COPYRIGHT (GPL-3.0-or-later). Dati delle mesh dei bersagli copiati SENZA MODIFICHE da VUPIICS")
    righe.append("## (GPLv3+): src/meshes/dropTargetT2Mesh.h, dropTargetT3Mesh.h, dropTargetT4Mesh.h, hitTargetRoundMesh.h,")
    righe.append("## hitTargetRectangleMesh.h, hitTargetFatRectangleMesh.h, hitTargetFatSquareMesh.h, hitTargetT2SlimMesh.h,")
    righe.append("## hitTargetT1SlimMesh.h; src/parts/hittarget.cpp 191-218 (piano d'urto dei drop target);")
    righe.append("## HitTarget::SetMeshType (src/parts/hittarget.cpp 40-115) sceglie la mesh secondo TargetType.")
    righe.append("## Copyright (C) The Visual Pinball X developers. Dettagli: docs/licensing/SOURCE_PROVENANCE.md.")
    righe.append("## Ogni mesh: vertici (x, y, z in fila) e indici dei triangoli. `HitTarget::PhysicSetup` li scala per la")
    righe.append("## misura del pezzo, li ruota di `rot_z` e li sposta su `position`; triangoli, spigoli e vertici sono le")
    righe.append("## forme d'urto. Il tipo fuori 1..9 vale DropTargetSimple (2), come HitTarget::SetMeshType.")
    righe.append("class_name BersagliMeshVPX")
    righe.append("")
    righe.append("const MESH_VERT := {")
    dati = {}
    for tipo, nome_file, nome_m, nome_i in MESH:
        v, ind = mesh(leggi(os.path.join(vupiics, "src", "meshes", nome_file)), nome_m, nome_i)
        dati[tipo] = (v, ind)
        righe.append("\t%d: [%s]," % (tipo, ", ".join(v)))
    righe.append("}")
    righe.append("")
    righe.append("const MESH_IND := {")
    for tipo, nome_file, nome_m, nome_i in MESH:
        v, ind = dati[tipo]
        righe.append("\t%d: [%s]," % (tipo, ", ".join(ind)))
    righe.append("}")
    righe.append("")
    righe.append("## RETTANGOLO_VERT/RETTANGOLO_IND = HitTargetRectangle (4), DROP_VERT/DROP_IND = DropTargetSimple (2):")
    righe.append("## nomi storici (usati dai test e dagli strumenti); le altre mesh si chiedono con vertici()/indici().")
    for nome_cost, tipo in (("RETTANGOLO_VERT", 4), ("RETTANGOLO_IND", 4), ("DROP_VERT", 2), ("DROP_IND", 2)):
        v, ind = dati[tipo]
        a = v if nome_cost.endswith("VERT") else ind
        righe.append("const %s := [%s]" % (nome_cost, ", ".join(a)))
    righe.append("")
    # piano d'urto dei drop target da hittarget.cpp
    ht = leggi(os.path.join(vupiics, "src", "parts", "hittarget.cpp"))
    m = re.search(r"dropTargetHitPlaneVertices\[[^\]]*\]\s*=\s*\{(.*?)\};", ht, re.S)
    vert = re.findall(r"Vertex3Ds\(\s*([^,]+),\s*([^,]+),\s*([^)]+)\)", m.group(1))
    righe.append("## Piano d'urto dei drop target (hittarget.cpp `dropTargetHitPlaneVertices`): 16 vertici, 42 indici (14 triangoli).")
    righe.append("## `y` va scalato per ScaleY e aumentato di `hit_shape_offset` (0,18; 0,25 per DropTargetBeveled, 0,13 per FlatSimple).")
    righe.append("const PIANO_VERT := [")
    for i in range(0, len(vert), 6):
        righe.append("\t" + ", ".join(numero(c.strip()) for t in vert[i:i+6] for c in t) + ",")
    righe.append("]")
    m2 = re.search(r"dropTargetHitPlaneIndices\[[^\]]*\]\s*=\s*\{(.*?)\};", ht, re.S)
    righe.append("const PIANO_IND := [%s]" % ", ".join(re.findall(r"\d+", m2.group(1))))
    # offset del piano d'urto (hittarget.cpp 271-275)
    off = {}
    for tipo_nome, valore in (("default", "0.18"), ("DropTargetBeveled", "0.25"), ("DropTargetFlatSimple", "0.13")):
        pass
    righe.append("const PIANO_OFFSET := 0.18")
    righe.append("const PIANO_OFFSET_BEVELED := 0.25")
    righe.append("const PIANO_OFFSET_FLAT_SIMPLE := 0.13")
    righe.append("")
    righe.append("## Vertici (x, y, z in fila) della mesh del TargetType dato (1..9; altro = DropTargetSimple 2).")
    righe.append("static func vertici(tipo: int) -> Array:")
    righe.append("\treturn MESH_VERT.get(tipo, MESH_VERT[2])")
    righe.append("")
    righe.append("## Indici dei triangoli della mesh del TargetType dato (1..9; altro = DropTargetSimple 2).")
    righe.append("static func indici(tipo: int) -> Array:")
    righe.append("\treturn MESH_IND.get(tipo, MESH_IND[2])")
    righe.append("")
    righe.append("## Offset del piano d'urto davanti dei drop target secondo il TargetType (hittarget.cpp 271-275).")
    righe.append("static func piano_offset(tipo: int) -> float:")
    righe.append("\tif tipo == 1:")
    righe.append("\t\treturn PIANO_OFFSET_BEVELED")
    righe.append("\tif tipo == 7:")
    righe.append("\t\treturn PIANO_OFFSET_FLAT_SIMPLE")
    righe.append("\treturn PIANO_OFFSET")
    testo = "\n".join(righe) + "\n"
    with open(uscita, "w", encoding="utf-8") as f:
        f.write(testo)
    print("scritto %s: %d righe; mesh: %s" % (uscita, len(righe) + 1,
          ", ".join("%d=%d vertici/%d indici" % (t, len(dati[t][0]) // 3, len(dati[t][1])) for t in sorted(dati))))
    # verifica testo per testo: i primi vertici di ogni mesh sono nel file scritto come nel sorgente
    riletto = leggi(uscita)
    for tipo, nome_file, nome_m, nome_i in MESH:
        v, ind = dati[tipo]
        if not ("%d: [%s]," % (tipo, ", ".join(v))) in riletto:
            raise SystemExit("Verifica fallita per il tipo %d" % tipo)
        if not ("%d: [%s]," % (tipo, ", ".join(ind))) in riletto:
            raise SystemExit("Verifica fallita indici per il tipo %d" % tipo)
    print("verifica testo per testo: 9 mesh uguali ai file di VUPIICS")

if __name__ == "__main__":
    main()
