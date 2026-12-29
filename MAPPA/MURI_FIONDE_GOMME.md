# Muri, guide, fionde, gomme, paletti
## Dove si interviene
| Passo | File | Funzioni da cui partire |
|---|---|---|
| Disegno a punti | [curve_editor.gd](../addons/themelooh_pinball_studio/grafica/curve_editor.gd) | |
| Semplice → VPX | [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | `muri()` `fionde()` `elastici()` |
| Pack PRO → motore | [dati_motore_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/dati_motore_pro.gd) | `forme_pezzo()` `_fisica_fionde()` |
| Fisica originale | `motore_cpp/vpx_originale/vpx/parts/surface_fisica.cpp` | |
| Gomme, fisica originale | `motore_cpp/vpx_originale/vpx/parts/rubber_fisica.cpp` | |
| Comandi da script | [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | `_azione_superficie()` |
| Animazione della gomma | [vista_2d.gd](../addons/themelooh_pinball_studio/grafica/vista_2d.gd) | `tira_tratto()` |
Nomi VPX: muro = `surface`, gomma = `rubber`. Una fionda è un `surface` con un lato segnato come fionda; il suo evento è `_Slingshot`, **non** `_Hit`.
## Dipendenze e rischi
- `IsDropped = true` abbassa un muro solo se il muro è di tipo abbassabile (campo `droppable`).
- Due muri che si toccano ad angolo stretto fermano la pallina: provare con palline che cadono a caso.
- Forza della fionda: unità diverse fra Semplice e VPX, conversione in `_forza_fionda()` di [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd).
## Prove
[test_traduci](../tests/test_traduci.gd) · [test_fionde](../tests/test_fionde.gd) · [test_prova_fionde](../tests/test_prova_fionde.gd) · [prova_fionde.gd](../tools/prova_fionde.gd) · [caccia_incastri.gd](../tools/caccia_incastri.gd)
## Limiti noti
I muri a senso unico della Semplice non esistono in VPX: si usa un cancello.
