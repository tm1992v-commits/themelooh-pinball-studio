#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Controlla la mappa tecnica (MAPPA/*.md) e scrive MAPPA/DIPENDENZE.md.

Uso:
    python3 tools/mappa.py controlla
    python3 tools/mappa.py dipendenze
"""

import re
import sys
from pathlib import Path

# Cartella del progetto: quella sopra tools/
RADICE = Path(__file__).resolve().parent.parent
MAPPA = RADICE / "MAPPA"
ADDONS = RADICE / "addons"
PLUGIN = ADDONS / "themelooh_pinball_studio"
TESTS = RADICE / "tests"

RE_LINK = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
RE_FUNZIONE = re.compile(r"^func [A-Za-z_]\w* ?\(", re.M)
RE_FORMATO = re.compile(r"`([A-Za-z_]\w*)\(\)`")
RE_NOME_CHIAMATA = re.compile(r"`([^`]+)\(\)`")
RE_TEST = re.compile(r"`(test_\w*)`")
RE_CLASS_NAME = re.compile(r"^class_name (\w+)", re.M)
RE_RES_GD = re.compile(r"res://[\w./\-]+\.gd")
RE_MAIUSCOLA = re.compile(r"\b[A-Z]\w+\b")
RE_COMMENTO = re.compile(r"#.*")

VIETATI = ("/ho" + "me/", "@gmail", "strumenti_privati")


def leggi_gd(percorso, cache):
    """Testo di un file (con cache in memoria)."""
    percorso = Path(percorso).resolve()
    if percorso not in cache:
        try:
            cache[percorso] = percorso.read_text(encoding="utf-8", errors="replace")
        except OSError:
            cache[percorso] = ""
    return cache[percorso]


def nomi_funzioni(testo):
    """Nomi delle funzioni dichiarate come `func nome(` o `func nome (`."""
    return set(re.findall(r"^(?:static )?func ([A-Za-z_]\w*) ?\(", testo, re.M))


def percorsi_gd(link):
    return str(link).endswith(".gd")


def controlla():
    schede = sorted(MAPPA.glob("*.md"))
    indice = MAPPA / "INDICE.md"
    testo_indice = indice.read_text(encoding="utf-8", errors="replace") if indice.exists() else ""

    cache = {}
    # Funzioni di tutti i .gd dentro addons/ (regola 3)
    funzioni_addons = set()
    for gd in ADDONS.rglob("*.gd"):
        funzioni_addons |= nomi_funzioni(leggi_gd(gd, cache))

    # Voci di tests/
    voci_tests = [p.name for p in TESTS.iterdir()] if TESTS.exists() else []
    nomi_tests = {Path(n).stem for n in voci_tests} | set(voci_tests)

    errori = []
    n_collegamenti = 0
    collegati = set()  # .gd collegati da qualche scheda

    def errore(scheda, riga, testo):
        errori.append("ERRORE %s:%d %s" % (scheda.name, riga, testo))

    for scheda in schede:
        testo = scheda.read_text(encoding="utf-8", errors="replace")
        righe = testo.splitlines()
        gd_scheda = set()  # tutti i .gd collegati nella scheda

        # Collegamenti della scheda (per regola 2 e avvisi)
        for riga in righe:
            for link in RE_LINK.findall(riga):
                if link.startswith("http"):
                    continue
                bersaglio = (scheda.parent / link).resolve()
                if bersaglio.suffix == ".gd":
                    gd_scheda.add(bersaglio)
                    collegati.add(bersaglio)

        if scheda.name not in ("INDICE.md", "DIPENDENZE.md") and len(righe) > 80:
            errore(scheda, 81, "%d righe (massimo 80)" % len(righe))
        if scheda.name not in ("INDICE.md", "DIPENDENZE.md") and scheda.name not in testo_indice:
            errore(scheda, 1, "scheda non citata in INDICE.md")

        for numero, riga in enumerate(righe, 1):
            # Regola 7: testi vietati in qualunque riga
            for vietato in VIETATI:
                if vietato in riga:
                    errore(scheda, numero, riga.strip())

            # Regola 1: ogni collegamento punta a un file esistente
            gd_riga = set()
            for link in RE_LINK.findall(riga):
                if link.startswith("http"):
                    continue
                n_collegamenti += 1
                bersaglio = (scheda.parent / link).resolve()
                if bersaglio.suffix == ".gd":
                    gd_riga.add(bersaglio)
                    collegati.add(bersaglio)
                if not bersaglio.exists():
                    errore(scheda, numero, riga.strip())

            # Regola 5: percorsi `motore_cpp/...`
            for apice in re.findall(r"`([^`]+)`", riga):
                if apice.startswith("motore_cpp/"):
                    if not (RADICE / apice).exists() and not (RADICE.parent / apice).exists():
                        errore(scheda, numero, riga.strip())

            # Regola 4: nomi `test_qualcosa`
            for nome in RE_TEST.findall(riga):
                if nome not in nomi_tests and (nome + ".gd") not in voci_tests:
                    errore(scheda, numero, riga.strip())

            in_tabella = riga.strip().startswith("|")
            if in_tabella:
                # Regola 2: `nome()` nei .gd collegati nella riga (o nella scheda)
                candidate = gd_riga if gd_riga else gd_scheda
                funzioni = set()
                for gd in candidate:
                    funzioni |= nomi_funzioni(leggi_gd(gd, cache))
                for nome in RE_FORMATO.findall(riga):
                    if nome not in funzioni:
                        errore(scheda, numero, riga.strip())
            else:
                # Regola 3: `nome()` fuori dalle tabelle, in un .gd di addons/
                for nome in RE_NOME_CHIAMATA.findall(riga):
                    if "." in nome:
                        continue
                    if not re.match(r"^[A-Za-z_]\w*$", nome):
                        continue
                    if nome not in funzioni_addons:
                        errore(scheda, numero, riga.strip())

    # Avvisi: .gd del plugin non collegati (esclusi tavoli/spazio)
    non_citati = []
    for gd in sorted(PLUGIN.rglob("*.gd")):
        if "tavoli/spazio" in gd.relative_to(RADICE).as_posix():
            continue
        if gd.resolve() not in collegati:
            non_citati.append(gd.relative_to(RADICE).as_posix())

    for errore_riga in errori:
        print(errore_riga)
    for gd in non_citati:
        print("AVVISO non citato: %s" % gd)
    print("==== MAPPA: %d schede, %d collegamenti, %d errori, %d file non citati ===="
          % (len(schede), n_collegamenti, len(errori), len(non_citati)))
    return min(len(errori), 100)


def dipendenze():
    file_gd = sorted(PLUGIN.rglob("*.gd"))
    src = {}
    for f in file_gd:
        testo = f.read_text(encoding="utf-8", errors="replace")
        src[f] = RE_COMMENTO.sub("", testo)

    # class_name -> file (senza .gd)
    cn = {}
    for f, testo in src.items():
        m = RE_CLASS_NAME.search(testo)
        if m:
            cn[m.group(1)] = f

    per_nome = {f.stem: f for f in file_gd}
    posizione = {}  # f -> "res://addons/..." per i .gd citati con res://
    for f in file_gd:
        rel = f.relative_to(RADICE).as_posix()
        posizione["res://" + rel] = f

    usa = {f: set() for f in file_gd}
    for f, testo in src.items():
        # res://...gd citati
        for cit in RE_RES_GD.findall(testo):
            bersaglio = posizione.get(cit)
            if bersaglio and bersaglio != f:
                usa[f].add(bersaglio)
        # class_name di altri file
        for parola in RE_MAIUSCOLA.findall(testo):
            bersaglio = cn.get(parola)
            if bersaglio and bersaglio != f:
                usa[f].add(bersaglio)

    usato_da = {f: set() for f in file_gd}
    for f, bersagli in usa.items():
        for b in bersagli:
            usato_da[b].add(f)

    # Prove: i tests/*.gd che citano il file o il suo class_name
    prove_file = sorted(TESTS.glob("*.gd")) if TESTS.exists() else []
    prove_testo = {t: t.read_text(encoding="utf-8", errors="replace") for t in prove_file}
    classi_di = {}
    for f in file_gd:
        for nome_cn, bersaglio in cn.items():
            if bersaglio == f:
                classi_di.setdefault(f, []).append(nome_cn)

    def prove_di(f):
        nomi = [f.name] + classi_di.get(f, [])
        trovate = []
        for t, testo in prove_testo.items():
            for n in nomi:
                if n.endswith(".gd"):
                    if n in testo:
                        trovate.append(t.stem)
                        break
                elif re.search(r"\b%s\b" % re.escape(n), testo):
                    trovate.append(t.stem)
                    break
        return sorted(set(trovate))

    def elenco(insieme):
        if not insieme:
            return "\u2013"
        nomi = sorted(x.stem if isinstance(x, Path) else x for x in insieme)
        return ", ".join(nomi)

    # Raggruppa per cartella, ordine alfabetico
    cartelle = {}
    for f in file_gd:
        rel = f.relative_to(PLUGIN).as_posix()
        cartella = rel.rsplit("/", 1)[0] if "/" in rel else "."
        cartelle.setdefault(cartella, []).append(f)

    righe = ["# Dipendenze dei file",
             "Scritto da `tools/mappa.py dipendenze`: non modificare a mano. Si cerca il file, non si legge tutto.",
             ""]
    for cartella in sorted(cartelle):
        righe.append("## %s" % cartella)
        righe.append("")
        righe.append("| File | Usa | Usato da | Prove |")
        righe.append("|---|---|---|---|")
        for f in sorted(cartelle[cartella], key=lambda p: p.stem):
            prove = prove_di(f)
            if len(prove) > 12:
                testo_prove = ", ".join(prove[:12]) + " +%d" % (len(prove) - 12)
            else:
                testo_prove = ", ".join(prove) if prove else "\u2013"
            righe.append("| %s | %s | %s | %s |"
                         % (f.stem, elenco(usa[f]), elenco(usato_da[f]), testo_prove))
        righe.append("")

    (MAPPA / "DIPENDENZE.md").write_text("\n".join(righe) + "\n", encoding="utf-8")
    return 0


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("controlla", "dipendenze"):
        print("Uso: python3 tools/mappa.py controlla|dipendenze")
        return 2
    if sys.argv[1] == "controlla":
        return controlla()
    return dipendenze()


if __name__ == "__main__":
    sys.exit(main())
