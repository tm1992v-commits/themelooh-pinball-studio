# Menu del gioco, tabellone, fondale, schermate
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [menu_comune.gd](../addons/themelooh_pinball_studio/interfaccia/menu_comune.gd) | aspetto e navigazione, uguale per tutti | |
| [menu.gd](../addons/themelooh_pinball_studio/interfaccia/menu.gd) | voci: nuova partita, regole, missioni, crediti | `_costruisci_principale()` `_pagine_crediti()` |
| [hud.gd](../addons/themelooh_pinball_studio/interfaccia/hud.gd) | punti, pallina, messaggi | `prepara()` `scritta_gettoni()` |
| [tabellone_stili.gd](../addons/themelooh_pinball_studio/interfaccia/tabellone_stili.gd) · [tabellone_impagina.gd](../addons/themelooh_pinball_studio/interfaccia/tabellone_impagina.gd) | stili del tabellone e disposizione | |
| [schermi.gd](../addons/themelooh_pinball_studio/interfaccia/schermi.gd) | tabellone dello script e fondale | |
| [tabellone_comandi.gd](../addons/themelooh_pinball_studio/motore_vpx/tabellone_comandi.gd) | comandi del tabellone dallo script | |
| [guida_comandi.gd](../addons/themelooh_pinball_studio/interfaccia/guida_comandi.gd) | tasti disegnati sopra il tavolo | |
| [scheda_gioco_pro.gd](../addons/themelooh_pinball_studio/editor_pro/scheda_gioco_pro.gd) | dove si scelgono nella PRO | |
Altri file: [scena.gd](../addons/themelooh_pinball_studio/grafica/tabellone/scena.gd) pezzi del tabellone · [caratteri.gd](../addons/themelooh_pinball_studio/grafica/tabellone/caratteri.gd) caratteri a punti · [segmenti.gd](../addons/themelooh_pinball_studio/grafica/tabellone/segmenti.gd) cifre a segmenti · [schermo.gd](../addons/themelooh_pinball_studio/grafica/tabellone/schermo.gd) schermo a puntini.
## Regole decise
- Il menu ha la stessa struttura in **tutti** i tavoli, come la versione browser: cambiano colori e testi, non le voci.
- I crediti di un tavolo nato in TPS non dicono «importato»: segno `nato_qui` messo da «Nuovo».
## Dipendenze e rischi
- La scheda Gioco della PRO scrive in `gioco_tps.json`; `applica_gioco()` in [ponte_pro.gd](../addons/themelooh_pinball_studio/editor_pro/ponte_pro.gd) lo porta nel tavolo.
- I testi lunghi vanno provati in italiano e in inglese.
## Prove
[test_menu_uguale](../tests/test_menu_uguale.gd) · [test_scheda_gioco](../tests/test_scheda_gioco.gd) · [test_gioco_pro](../tests/test_gioco_pro.gd) · [test_tabellone_scena](../tests/test_tabellone_scena.gd) · [test_tabellone_comandi](../tests/test_tabellone_comandi.gd) · [test_tabellone_schermo](../tests/test_tabellone_schermo.gd) · [test_tabellone_caratteri](../tests/test_tabellone_caratteri.gd) · foto: [foto_tabellone.gd](../tools/foto_tabellone.gd)
