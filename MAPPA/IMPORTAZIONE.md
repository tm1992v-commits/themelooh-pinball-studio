# Importare tavoli e cotture
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [importa_cottura.gd](../addons/themelooh_pinball_studio/editor/importa_cottura.gd) | apre una cottura di VUPIICS: forme e grafica insieme | `importa()` |
| [importa_vpx.gd](../addons/themelooh_pinball_studio/editor/importa_vpx.gd) | legge un pack VPX | `leggi()` `converti()` `attribuzione()` |
| [importa_tabellone.gd](../addons/themelooh_pinball_studio/editor/importa_tabellone.gd) | immagine del tabellone | |
| [percorsi_vpx.gd](../addons/themelooh_pinball_studio/motore/percorsi_vpx.gd) | trova cottura e pack: **unico** posto dei percorsi | |
| [trova_pack.gd](../addons/themelooh_pinball_studio/motore_vpx/trova_pack.gd) | trova il pack dal contenuto | |
| [script_vpx_albero.gd](../addons/themelooh_pinball_studio/editor/script_vpx_albero.gd) · [script_vpx_token.gd](../addons/themelooh_pinball_studio/editor/script_vpx_token.gd) | lettore degli script VBScript | |
| [regole_script_vpx.gd](../addons/themelooh_pinball_studio/editor/regole_script_vpx.gd) · [timer_script_vpx.gd](../addons/themelooh_pinball_studio/editor/timer_script_vpx.gd) · [meccaniche_script_vpx.gd](../addons/themelooh_pinball_studio/editor/meccaniche_script_vpx.gd) | punti, timer e meccaniche riconosciuti | |
| [rapporto_script_vpx.gd](../addons/themelooh_pinball_studio/editor/rapporto_script_vpx.gd) · [censimento_vpx.gd](../addons/themelooh_pinball_studio/editor/censimento_vpx.gd) | che cosa è stato capito e che cosa no | |
Verso VPX: [esporta_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/esporta_vpx.gd) scrive un pack da un tavolo disegnato.
Altri file: [azioni_script_vpx.gd](../addons/themelooh_pinball_studio/editor/azioni_script_vpx.gd) azioni dei pezzi lette dallo script · [copertura_vpx.gd](../addons/themelooh_pinball_studio/editor/copertura_vpx.gd) campi letti e non letti.
## Dipendenze e rischi
- I file importati sono dati di altri: non si modificano e gli autori restano nei crediti.
- Nessuna correzione per un solo tavolo: le regole dell'importatore valgono per tutti.
- Percorsi relativi al file del tavolo: mai percorsi del PC dentro un tavolo.
## Decisioni
Quando un tavolo ha lo script vero, le regole riconosciute dall'importatore non si usano: comanda lo script.
## Prove
[test_apri_cottura](../tests/test_apri_cottura.gd) · [test_percorsi_vpx](../tests/test_percorsi_vpx.gd) · [test_trova_pack](../tests/test_trova_pack.gd) · [test_script_vpx_albero](../tests/test_script_vpx_albero.gd) · [test_gruppi_vpx](../tests/test_gruppi_vpx.gd) · [test_esporta_vpx](../tests/test_esporta_vpx.gd)
