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
- Coi tavoli che hanno lo script vero `--gioca` non basta: resta in attesa. Prima gettone e START, poi si misura (in attesa gli FPS sono più alti).
- Si misura **giocando**, col tavolo vero, dopo la prima preparazione: il primo avvio compila e falsa i numeri.
- FPS minimo, non solo la media.
- Obiettivo: 60 FPS sul PC e sul mini PC.
## Risparmi attivi (29/12/2026) e come spegnerli per capire un difetto
| Cosa fa | Dove | Per spegnerlo |
|---|---|---|
| lo script chiede ora, luci, bersagli, tabellone: risponde il C++ | `motore_cpp/src/motore_vpx.cpp`, `risposta_veloce()` | `script_consenti_veloci(false)` |
| quadri vicini con la stessa immagine disegnati insieme | `play2d_disegno.cpp` | `usa_lotti(false)` |
| bagliori disegnati solo dove sono accesi | grafica play2d | `--senza_accesi` |

Prima di toccarli: partita uguale riga per riga sui tavoli (prova ripetibile). Fisica e motore VPX non si modificano.
**Browser:** i suoi risparmi stanno in una copia separata, mai qui.
Problema tipico: la pallina si comporta uguale ma una luce è diversa → spegnere uno alla volta i tre risparmi e rifare la stessa partita.
## Dipendenze e rischi
Costano: elementi trasparenti grandi, luci sommate, copie dello schermo (flasher), timer dello script a 1 ms. `vpx` in GDScript aggiunge un interprete: solo per i tavoli che lo usano.
## Limiti noti
Un tavolo con regole molto pesanti sta sotto i 60 FPS sul mini PC (39 in partita dopo i risparmi del 29/12; prima 21). Costa lo script del tavolo.
## Prove
[test_fps_fissi](../tests/test_fps_fissi.gd) · [misura_lettura_tavolo.gd](../tools/misura_lettura_tavolo.gd)
