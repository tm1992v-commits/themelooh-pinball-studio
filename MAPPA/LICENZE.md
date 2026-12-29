# Licenze e provenienza del codice
TPS è GPL-3.0-or-later. I tavoli e i contenuti hanno le licenze dei loro autori.
## Dove guardare
| Domanda | Risposta |
|---|---|
| Testi delle licenze | cartella `LICENSES/` e `THIRD_PARTY_LICENSES.md` |
| Da dove viene un file | `docs/licensing/SOURCE_PROVENANCE.md` |
| Licenze, crediti e manifesto di un gioco | [licenze_progetto.gd](../addons/themelooh_pinball_studio/editor/licenze_progetto.gd) |
| Codice che non deve rientrare | codice_escluso.csv, controllato da controlla_codice_escluso.py |
| Diario dei pezzi riscritti | `docs/project/REWRITE_LOG.it.md` |
## Regole
- Ogni file nuovo ha la riga `SPDX-License-Identifier`.
- Codice tradotto da VPX: tenere l'avviso di copyright in testa.
- Il codice VPX senza riga GPL **non** si copia e non si traduce. Si riscrive in «camera bianca»: chi scrive riceve solo misure e comportamento, mai il testo vecchio. Riscritti così: magneti, piatto, prigioniera, impulso, timer, luci, `controller.vbs`.
- Niente immagini, suoni o script di tavoli altrui.
- Ogni gioco esportato contiene `CREDITI_E_LICENZE.txt` e `LICENZE/`.
## Prove
[test_licenze](../tests/test_licenze.gd) · `python3 tools/controlla_codice_escluso.py` (0 = pulito)
