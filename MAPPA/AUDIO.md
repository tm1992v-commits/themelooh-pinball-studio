# Suoni, musica, voci
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [audio.gd](../addons/themelooh_pinball_studio/motore/audio.gd) | canali Musica, Effetti, Voci, Ambiente | `suona()` `musica()` `suona_script()` `ferma_script()` |
| [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | `PlaySound` dallo script | `calcola_suono()` `suoni_mancanti()` |
| [suoni_meccanici.gd](../addons/themelooh_pinball_studio/motore/suoni_meccanici.gd) | rumori meccanici di TPS | `per_nome()` `nominati()` |
| [suoni_pezzi.gd](../addons/themelooh_pinball_studio/motore/suoni_pezzi.gd) · [musiche_pezzi.gd](../addons/themelooh_pinball_studio/motore/musiche_pezzi.gd) · [suoni_regole.gd](../addons/themelooh_pinball_studio/motore/suoni_regole.gd) | suoni dei tavoli senza script vero | |
| [suoni_script_vpx.gd](../addons/themelooh_pinball_studio/editor/suoni_script_vpx.gd) · [suoni_regole_vpx.gd](../addons/themelooh_pinball_studio/editor/suoni_regole_vpx.gd) | suoni riconosciuti importando | |
## Dipendenze e rischi
- `suoni_dallo_script()` in [tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore/tavolo_vpx.gd) è l'interruttore unico: se lo script vero è acceso, gli altri suoni tacciono. Senza questo si sentono doppi.
- L'esportazione porta solo i suoni **nominati** nello script: controllare dopo ogni nome nuovo.
- `suoni_mancanti()` elenca i suoni chiesti e non trovati.
- Ogni suono e musica va dichiarato nelle licenze ([LICENZE](LICENZE.md)).
## Prove
test_suoni_script · [test_suoni_regole](../tests/test_suoni_regole.gd) · [test_suoni_meccanici](../tests/test_suoni_meccanici.gd) · [test_voci_musica](../tests/test_voci_musica.gd)
## Limiti noti
Le prove controllano che il suono parta, non come si sente: serve ascoltare.
