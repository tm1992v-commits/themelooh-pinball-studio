# Luci, flasher, sequenze
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [luci_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/luci_pro.gd) | foto della luce nella cottura PRO | `intensita()` `fotografa()` |
| [play2d_luci.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_luci.gd) | luci e flasher dei tavoli cotti | |
| [regia_luci_2d.gd](../addons/themelooh_pinball_studio/grafica/regia_luci_2d.gd) | luci della Semplice | `stato_vpx()` |
| [regia_dati.gd](../addons/themelooh_pinball_studio/motore/regia_dati.gd) | che cosa segue ogni luce, scritto nel tavolo | `stato_luce()` |
| [sequenze_luci.gd](../addons/themelooh_pinball_studio/grafica/sequenze_luci.gd) | sequenze come LightSeq di VPX | |
| [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | stato e lampeggio dallo script | `scritture_luci()` `comandi_sequenze()` |
| [tps_luci.vbs](../scripts/tps_luci.vbs) | `vpmMapLights` | |
| [luci_script_vpx.gd](../addons/themelooh_pinball_studio/editor/luci_script_vpx.gd) | luci riconosciute importando | |
Stati: 0 spenta, 1 accesa, 2 lampeggia (`BlinkPattern`, `BlinkInterval`).
Altri file: [maschere_luci.gd](../addons/themelooh_pinball_studio/grafica/maschere_luci.gd) maschere delle luci · [effetti_luci.gd](../addons/themelooh_pinball_studio/motore/effetti_luci.gd) sequenze chieste dalle regole · [sequenze_script_vpx.gd](../addons/themelooh_pinball_studio/editor/sequenze_script_vpx.gd) sequenze lette importando · [luci_tavolo.gd](../addons/themelooh_pinball_studio/tavoli/base/luci_tavolo.gd) luci del tavolo della Semplice.
## Dipendenze e rischi
- Con lo script vero acceso le luci le comanda **solo** lo script.
- All'inizio vale lo State messo nell'editor, poi lo script. Per tornare a prima: argomento `--luci_nascono_spente`.
- Le luci si sommano al fondo: troppe insieme bruciano l'immagine e costano FPS.
## Prove
[test_luci_pro](../tests/test_luci_pro.gd) · test_luci_script · [test_stato_luci](../tests/test_stato_luci.gd) · test_play2d_luci · test_flasher_vivi · [prova_luci_vpx.gd](../tools/prova_luci_vpx.gd)
## Limiti noti
Nella PRO i flasher non si fotografano: il gioco li disegna dal vivo, con immagine (`image`) e opacità. Un flasher senza immagine non si vede.
