# Motore fisico VPX
Muove la pallina in tutti i tavoli. È il codice originale di Visual Pinball X in C++, chiamato da Godot.
> **NON TOCCARE.** Motore e fisica sono approvati (deciso il 28/12/2026). Un difetto di gioco si cerca prima nei **dati** che arrivano al motore, poi negli script.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| `motore_cpp/vpx_originale/vpx/` | codice VPX originale, identico: mai modificarlo a mano | |
| `motore_cpp/vpx_originale/ponte/mondo_vpx.cpp` | il nostro collegamento fra VPX e Godot | |
| `motore_cpp/src/motore_vpx.cpp` | classe `MotoreVPX` vista da Godot | |
| [fisica_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/fisica_vpx.gd) | usa `MotoreVPX`; se un pezzo non è coperto usa la traduzione in GDScript | `nuova_pallina()` `avanza_ms()` `imposta_paletta()` |
| [carica_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/carica_vpx.gd) | costruisce il motore dai dati della cottura | `da_info()` `da_file()` |
| [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | dai pezzi in millimetri della Semplice ai pezzi VPX | `dati_motore()` `scena_script()` |
| [dati_motore_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/dati_motore_pro.gd) | dal pack della PRO ai dati del motore | `costruisci()` `elementi()` |
| [tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore/tavolo_vpx.gd) | il tavolo in gioco | `possibile()` `scelto()` `descrizione_motore()` |
Altri file: [predefiniti_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd) valori predefiniti · [script_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_vpx.gd) fisica cambiata dallo script, letta dal testo · [urti_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd) traduzione di riserva: forme d'urto · [palla_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/palla_vpx.gd) riserva: pallina · [paletta_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/paletta_vpx.gd) riserva: palette · [pezzi_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/pezzi_vpx.gd) riserva: spinner, cancelli, molla · [bersagli_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/bersagli_vpx.gd) riserva: bersagli · [buca_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/buca_vpx.gd) riserva: buche · [mesh_buca_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/mesh_buca_vpx.gd) riserva: forma della buca.
## Quale motore sta girando?
`descrizione_motore()` lo scrive: «VPX in C++ (codice originale di VPX)» è quello giusto. «VPX in GDScript (…)» dice anche il perché. Il motore vecchio si usa solo se il tavolo lo chiede ([FISICA_SEMPLICE](FISICA_SEMPLICE.md)).
## Dipendenze e rischi
- `traduci_editor.gd` serve alla Semplice **e** alla PRO (cancelli, bersagli, molla): una correzione vale per tutti i tavoli.
- I dati si fissano alla cottura: dopo una correzione i tavoli vanno preparati di nuovo.
- Unità: VPU e VPU ogni 10 ms, non mm e mm/s. `a_mm()` e `a_vpx()` in [tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore/tavolo_vpx.gd).
## Guasti già visti
| Sintomo | Causa | Rimedio |
|---|---|---|
| Il lato chiuso di un cancello non ferma la pallina | barriera calcolata nell'angolo del tavolo | corretto in `traduci_editor.gd` il 28/12 |
| Due partite uguali danno risultati diversi | i rimbalzi hanno un caso, e gli script seguono l'orologio | stesso seme (`--seme`), tempo di gioco, una pallina |
| Un valore cambiato non ha effetto | cottura vecchia | preparare di nuovo il tavolo |
## Prove
[test_fisica](../tests/test_fisica.gd) · [test_traduci](../tests/test_traduci.gd) · [test_parametri_vpx](../tests/test_parametri_vpx.gd) · [test_cottura_fisica](../tests/test_cottura_fisica.gd) · test_dati_motore_pro · [test_caso_rimbalzi](../tests/test_caso_rimbalzi.gd) · [test_angoli_vpx](../tests/test_angoli_vpx.gd) · test_cancello_senso_unico · confronto con VUPIICS: [confronta_fisica_vupiics.gd](../tools/confronta_fisica_vupiics.gd), [confronta_forme_vupiics.gd](../tools/confronta_forme_vupiics.gd)
Ricompilare: `motore_cpp/README.md`. Non serve quasi mai.
## Limiti noti
Vetro inclinato e colpo al tavolo non sono confrontati con VUPIICS.
