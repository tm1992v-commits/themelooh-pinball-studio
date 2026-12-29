# Grafica durante il gioco
## Due strade
1. **Play2D**: tavoli cotti con `play2d.json` (PRO e importati). Immagini pronte più pallina.
2. **Disegno della Semplice**: tavoli disegnati, senza cottura.
Sceglie [vista_2d.gd](../addons/themelooh_pinball_studio/grafica/vista_2d.gd).
Altri file: [play2d_fonte.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd) stato letto da Play2D, base · [play2d_fonte_editor.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte_editor.gd) stato di riposo per l'editor · [play2d_velo.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_velo.gd) velo dei flasher · [play2d_foto_tavolo.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_foto_tavolo.gd) foto di prova · [cotto.gd](../addons/themelooh_pinball_studio/grafica/cotto.gd) pezzi a fotogrammi · [guida_tiro_2d.gd](../addons/themelooh_pinball_studio/grafica/guida_tiro_2d.gd) punto da colpire illuminato · [conquista_2d.gd](../addons/themelooh_pinball_studio/grafica/conquista_2d.gd) grafica della conquista · [strato_vernice_2d.gd](../addons/themelooh_pinball_studio/grafica/strato_vernice_2d.gd) macchie di vernice · [barra_caricamento.gd](../addons/themelooh_pinball_studio/motore/barra_caricamento.gd) barra di avvio.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [vista_2d.gd](../addons/themelooh_pinball_studio/grafica/vista_2d.gd) | vista del gioco, sceglie la strada | `prepara()` `aspetta_disegno()` |
| [play2d_vista.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_vista.gd) | elenco dei comandi e disegno | `comandi()` `misura_azzera()` |
| [play2d_dati.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd) | legge la cottura | |
| [play2d_scelte.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_scelte.gd) | quale posa si vede | |
| [play2d_palla.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_palla.gd) | pallina sopra e sotto le plastiche | |
| [play2d_fonte_tps.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte_tps.gd) | stato vivo del tavolo | |
| [pittore_pezzi.gd](../addons/themelooh_pinball_studio/grafica/pittore_pezzi.gd) | disegno dei pezzi della Semplice, in editor e in gioco | `disegna()` `immagine_paletta()` |
| [libreria_pezzi.gd](../addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd) | pezzi già fotografati | |
| [vista_camera.gd](../addons/themelooh_pinball_studio/grafica/vista_camera.gd) | inclinazione della vista | |
| [scene_vive.gd](../addons/themelooh_pinball_studio/grafica/scene_vive.gd) · [stati_fondo.gd](../addons/themelooh_pinball_studio/grafica/stati_fondo.gd) · [led_laterali.gd](../addons/themelooh_pinball_studio/grafica/led_laterali.gd) | animazioni, fondo che cambia, LED | |
## Dipendenze e rischi
- `pittore_pezzi.gd` è lo stesso per editor e gioco: guardare tutti e due.
- Le `play2d_*` sono traduzioni di VUPIICS: si confrontano coi suoi numeri, non si aggiustano a occhio.
- Ogni lavoro per fotogramma pesa sul mini PC ([PRESTAZIONI](PRESTAZIONI.md)).
## Prove
test_play2d_dati · test_play2d_vista · test_play2d_scelte · test_play2d_palla · test_play2d_velo · test_play2d_gioco · test_play2d_fonte_tps · test_editor_play2d · test_vista_camera · [test_scene_vive](../tests/test_scene_vive.gd) · [test_stati_fondo](../tests/test_stati_fondo.gd) · [test_led_laterali](../tests/test_led_laterali.gd)
La grafica si approva guardando una foto dal gioco, ingrandita: le prove non vedono un brutto disegno.
