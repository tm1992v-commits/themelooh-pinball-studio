# Prestazioni e macchine
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [misura_velocita.gd](../addons/themelooh_pinball_studio/motore/misura_velocita.gd) | misura gli FPS in partita automatica | |
| [fps_fissi.gd](../addons/themelooh_pinball_studio/motore/fps_fissi.gd) | se la macchina non regge abbassa il limite e lo tiene fermo | `passo()` |
| [play2d_vista.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_vista.gd) | tempi del disegno (`--misura_play2d`) | `misura_aggiungi()` |
| [lettura_cottura.gd](../addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd) | legge la cottura una volta sola | |
| [carica_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/carica_vpx.gd) | forme d'urto a blocchi, meno memoria | `blocco_urti()` |
| [velocita_vpx.gd](../tools/velocita_vpx.gd) | velocità del solo motore | |
## Regole
- Si misura **giocando**, col tavolo vero, dopo la prima preparazione: il primo avvio compila e falsa i numeri.
- FPS minimo, non solo la media.
- Obiettivo: 60 FPS sul PC e sul mini PC.
## Dipendenze e rischi
Costano: elementi trasparenti grandi, luci sommate, copie dello schermo (flasher), timer dello script a 1 ms. `vpx` in GDScript aggiunge un interprete: solo per i tavoli che lo usano.
## Limiti noti
Un tavolo molto carico sta sotto i 60 FPS sul mini PC (53, misura del 28/12). Costano anche i puntini del tabellone.
## Prove
[test_fps_fissi](../tests/test_fps_fissi.gd) · [misura_lettura_tavolo.gd](../tools/misura_lettura_tavolo.gd)
