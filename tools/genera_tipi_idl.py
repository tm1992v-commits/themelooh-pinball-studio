#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Genera motore_vpx/tipi_vpx.gd dall'IDL di VUPIICS (S3b, 17/12/2026).

Legge `src/core/vpinball.idl` di VUPIICS e scrive per ogni tipo di pezzo TPS (`$type` dei parts/*.json, più
«globale» per l'oggetto parte 0 e «ball» per le palline) il membro in minuscolo -> tipo COM del valore di ritorno:
  "r4"   float                     -> VT_R4 (Single)
  "i4"   long / int / OLE_COLOR    -> VT_I4 (Long)
  "bool" VARIANT_BOOL              -> VT_BOOL (Boolean)
  "str"  BSTR                      -> VT_BSTR (String)
Tutto il resto (VARIANT, double, enum, interfacce, SAFEARRAY, …) resta come oggi e NON entra nella tabella.

La corrispondenza interfaccia IDL -> tipo pezzo TPS e' scritta qui sotto (tabella CORRISPONDENZA) e viene dagli
$type veri dei pack di VUPIICS (`JSONSerializer::GetPartTypeName`) e dei pezzi di TPS (`_pezzi[parte]["tipo"]`).
Un'interfaccia senza corrispondenza si elenca e si lascia fuori.

Uso: python3 tools/genera_tipi_idl.py [vpinball.idl] [tipi_vpx.gd]
"""
import os
import re
import sys
from collections import Counter

QUI = os.path.dirname(os.path.abspath(__file__))
IDL_PREDEFINITO = os.path.normpath(os.path.join(QUI, "..", "..", "..", "VPC_VPCommunity", "VUPIICS", "src", "core",
                                                "vpinball.idl"))
USCITA_PREDEFINITA = os.path.normpath(os.path.join(QUI, "..", "addons", "themelooh_pinball_studio", "motore_vpx",
                                                   "tipi_vpx.gd"))

# Corrispondenza interfaccia IDL -> tipi pezzo TPS (`$type` di parts/*.json; «table» = tavolo, «collection» =
# raccolta, «ball» = palline, «globale» = oggetto globale parte 0 / ScriptGlobalTable).
# IWall: nei pack di VUPIICS il muro e' `$type` «surface» (JSONSerializer::GetPartTypeName, ItemTypeEnum eItemSurface);
# TPS accetta anche l'alias «wall» (script_tavolo_vpx.gd, _azione_fisica), quindi valgono tutte e due.
# IVPDebug: non e' un pezzo di TPS (oggetto di debug, ha solo Print senza [out, retval]) -> elencata e lasciata fuori.
CORRISPONDENZA = {
    "IBall": ["ball"],
    "IBumper": ["bumper"],
    "ICollection": ["collection"],
    "IDecal": ["decal"],
    "IDispReel": ["dispreel"],
    "IFlasher": ["flasher"],
    "IFlipper": ["flipper"],
    "IGate": ["gate"],
    "IHitTarget": ["hittarget"],
    "IKicker": ["kicker"],
    "ILight": ["light"],
    "ILightSeq": ["lightseq"],
    "IPartGroup": ["partgroup"],
    "IPlunger": ["plunger"],
    "IPrimitive": ["primitive"],
    "IRamp": ["ramp"],
    "IRubber": ["rubber"],
    "ISpinner": ["spinner"],
    "ITable": ["table"],
    "ITableGlobal": ["globale"],
    "ITextbox": ["textbox"],
    "ITimer": ["timer"],
    "ITrigger": ["trigger"],
    "IWall": ["surface", "wall"],
}

# Nome della classe dato da TypeName() (ITypeInfo::GetDocumentation(MEMBERID_NIL)); di norma e' il nome della coclass
# dell'IDL che ha per [default] l'interfaccia. Eccezioni verificate sul proxy di VUPIICS
# (src/core/generated/vpinball_standalone_i_proxy.cpp, che e' quello che gira davvero):
#  - IBall: il proxy da' L"IBall" (non la coclass «Ball»);
#  - ITableGlobal: nessuna coclass nell'IDL, il proxy (ScriptGlobalTable) da' L"TableGlobal";
#  - ICollection -> «Collection» e IPartGroup -> «PartGroup»: come il proxy (gli helpstring dell'IDL sono invertiti,
#    si usano i nomi delle coclass).
ECCEZIONI_CLASSE = {
    "IBall": "IBall",
    "ITableGlobal": "TableGlobal",
}

# Tipo COM del valore di ritorno ([out, retval]) -> chiave della tabella. Gli altri tipi restano come oggi.
TIPI = {
    "float": "r4",
    "long": "i4",
    "int": "i4",
    "OLE_COLOR": "i4",
    "VARIANT_BOOL": "bool",
    "BSTR": "str",
}

# Eccezioni per singolo membro (25/12/2026): HitTarget::get_IsDropped (hittarget.cpp 1077) restituisce apposta 1
# invece di -1 («don't use FTOVB here because it converts a TRUE to -1 instead to 1»), quindi e' un i4 e non un bool.
ECCEZIONI_TIPO = {
    ("IHitTarget", "IsDropped"): "i4",
}


def togli_commenti(testo):
    testo = re.sub(r"/\*.*?\*/", "", testo, flags=re.S)
    return re.sub(r"//[^\n]*", "", testo)


def togli_win64(testo):
    # GetPlayerHWnd (ITableGlobal) e' dichiarato per _WIN64 (SIZE_T) e per gli altri (long): vale il ramo #else,
    # quello della compilazione Linux di VUPIICS.
    testo = re.sub(r"#ifdef\s+_WIN64\b(.*?)#else(.*?)#endif", lambda m: m.group(2), testo, flags=re.S)
    return re.sub(r"#[^\n]*", "", testo)


def interfacce(testo):
    """[(nome, corpo)] di ogni `interface IX : Base { ... }` (le dispinterface degli eventi non hanno `: Base`)."""
    out = []
    for m in re.finditer(r"\binterface\s+(I\w+)\s*:\s*(\w+)\s*\{", testo):
        i = m.end() - 1
        livello = 0
        while i < len(testo):
            if testo[i] == "{":
                livello += 1
            elif testo[i] == "}":
                livello -= 1
                if livello == 0:
                    break
            i += 1
        out.append((m.group(1), testo[m.end():i]))
    return out


def coclassi(testo):
    """{interfaccia: nome coclass} per ogni `coclass Nome { [default] interface IX; ... }`."""
    out = {}
    for m in re.finditer(r"\bcoclass\s+(\w+)\s*\{([^}]*)\}", testo):
        interf = re.search(r"\binterface\s+(I\w+)\s*;", m.group(2))
        if interf:
            out[interf.group(1)] = m.group(1)
    return out


def membri(corpo):
    """[(membro, tipo_ritorno)] per ogni HRESULT con [out, retval] (propget e metodi)."""
    out = []
    for istruzione in corpo.split(";"):
        if "HRESULT" not in istruzione:
            continue
        m = re.search(r"HRESULT\s+(\w+)\s*\((.*)\)", istruzione, flags=re.S)
        if not m:
            continue
        membro, argomenti = m.group(1), m.group(2)
        r = re.search(r"\[out,\s*retval\]\s*([^*]+?)\s*\**\s*(\w+)\s*$", argomenti.strip(), flags=re.S)
        if not r:
            continue
        tipo = re.sub(r"\s+", " ", r.group(1)).strip()
        out.append((membro, tipo))
    return out


def genera(idl):
    testo = togli_win64(togli_commenti(open(idl, encoding="utf-8", errors="replace").read()))
    tabella = {}
    nomi_classe = {}
    conteggi = Counter()
    senza = []
    trovati = set()
    eccezioni_tipo_usate = set()
    per_interf = coclassi(testo)
    for nome, corpo in interfacce(testo):
        trovati.add(nome)
        tipi_tps = CORRISPONDENZA.get(nome)
        if not tipi_tps:
            senza.append(nome)
            continue
        for membro, tipo_com in membri(corpo):
            chiave = ECCEZIONI_TIPO.get((nome, membro)) or TIPI.get(tipo_com)
            if not chiave:
                continue
            if (nome, membro) in ECCEZIONI_TIPO:
                eccezioni_tipo_usate.add((nome, membro))
            for tipo_tps in tipi_tps:
                tabella.setdefault(tipo_tps, {})[membro.lower()] = chiave
            conteggi[chiave] += 1
        classe = ECCEZIONI_CLASSE.get(nome) or per_interf.get(nome)
        if classe:
            for tipo_tps in tipi_tps:
                nomi_classe[tipo_tps] = classe
        else:
            print("ATTENZIONE: nessuna classe per l'interfaccia %s" % nome, file=sys.stderr)
    for nome in CORRISPONDENZA:
        if nome not in trovati:
            raise SystemExit("interfaccia dichiarata nella tabella ma assente nell'IDL: %s" % nome)
    for nome in ECCEZIONI_CLASSE:
        if nome not in trovati:
            raise SystemExit("eccezione di classe per interfaccia assente dall'IDL: %s" % nome)
    for chiave_eccezione in ECCEZIONI_TIPO:
        if chiave_eccezione not in eccezioni_tipo_usate:
            raise SystemExit("eccezione di tipo per membro assente dall'IDL: %s.%s" % chiave_eccezione)
    return tabella, nomi_classe, conteggi, senza


def scrivi(tabella, nomi_classe, uscita):
    righe = [
        "# SPDX-License-Identifier: GPL-3.0-or-later",
        "## TIPI COM DEL VALORE DI RITORNO DEI MEMBRI DEI PEZZI (S3b, 17/12/2026): tipo del pezzo TPS (lo `$type` dei",
        "## parts/*.json di VUPIICS, «table» per il tavolo, «collection» per le raccolte, «ball» per le palline, «globale»",
        "## per l'oggetto globale parte 0) -> membro in minuscolo -> tipo dichiarato dall'IDL:",
        "##   \"r4\" = float -> VT_R4 (Single)     \"i4\" = long/int/OLE_COLOR -> VT_I4 (Long)",
        "##   \"bool\" = VARIANT_BOOL -> VT_BOOL   \"str\" = BSTR -> VT_BSTR (String)",
        "## Quello che qui non c'e' (VARIANT, double, enum, oggetti, metodi senza [out, retval]) resta come oggi.",
        "## NOMI_CLASSE (F1a2, 18/12/2026): tipo pezzo TPS -> nome della classe (coclass dell'IDL) che VBScript",
        "## TypeName() restituisce (ITypeInfo::GetDocumentation(MEMBERID_NIL)), come in VPX/VUPIICS.",
        "## GENERATO da tools/genera_tipi_idl.py leggendo vpinball.idl di VUPIICS: NON modificare a mano.",
        "class_name TipiVPX",
        "",
        "## Chiave tipo pezzo TPS -> membro minuscolo -> \"r4\"|\"i4\"|\"bool\"|\"str\".",
        "const VALORI := {",
    ]
    for tipo in sorted(tabella):
        righe.append('\t"%s": {' % tipo)
        voci = tabella[tipo]
        for k in sorted(voci):
            righe.append('\t\t"%s": "%s",' % (k, voci[k]))
        righe.append("\t},")
    righe.append("}")
    righe.append("")
    righe.append("## Chiave tipo pezzo TPS -> nome della classe per TypeName() dell'oggetto script (= nome coclass IDL).")
    righe.append("const NOMI_CLASSE := {")
    for tipo in sorted(nomi_classe):
        righe.append('\t"%s": "%s",' % (tipo, nomi_classe[tipo]))
    righe.append("}")
    righe.append("")
    with open(uscita, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(righe))


def main():
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        return
    idl = sys.argv[1] if len(sys.argv) > 1 else IDL_PREDEFINITO
    uscita = sys.argv[2] if len(sys.argv) > 2 else USCITA_PREDEFINITA
    tabella, nomi_classe, conteggi, senza = genera(idl)
    scrivi(tabella, nomi_classe, uscita)
    print("IDL letto: %s" % idl)
    print("scritto:   %s" % uscita)
    print("tipi pezzo TPS: %d, membri in tabella: %d" % (len(tabella), sum(conteggi.values())))
    for chiave in ["r4", "i4", "bool", "str"]:
        print("  %-4s %d" % (chiave, conteggi.get(chiave, 0)))
    print("classi TypeName: %d -> %s" % (len(nomi_classe), ", ".join(
        "%s=%s" % (k, nomi_classe[k]) for k in sorted(nomi_classe))))
    print("interfacce senza corrispondenza (lasciate fuori): %s" % (", ".join(senza) if senza else "nessuna"))


if __name__ == "__main__":
    main()
