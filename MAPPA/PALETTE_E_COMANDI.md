# Palette, tasti, gettone, colpo al tavolo
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [comandi.gd](../addons/themelooh_pinball_studio/motore/comandi.gd) | tasti, gamepad, cabinato | `predefiniti()` `assegna()` `descrivi()` |
| [main.gd](../addons/themelooh_pinball_studio/motore/main.gd) | dai tasti al gioco, tocco sullo schermo | |
| [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | palette della Semplice → `flipper` VPX | `palette()` |
| `motore_cpp/vpx_originale/vpx/physics/hitflipper.cpp` | fisica della paletta: **non toccare** | |
| [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | `RotateToEnd` e `RotateToStart` dallo script | `_azione_flipper()` `codice_tasto()` |
| [regole_base.gd](../addons/themelooh_pinball_studio/motore/regole_base.gd) | gettoni e START nei tavoli senza script | `metti_gettone()` `avvia_con_gettone()` |
## Regole decise
- Tutti i tavoli: prima il gettone (tasto 5), poi START (1 o Invio), come VUPIICS (28/12).
- Nei tavoli con script le palette le muove **lo script**, alla pressione del tasto.
- Valori di partenza: paletta 117,65, massa 0,7, forza 1800, attrito 0,8 (tavolo di esempio di VUPIICS).
- Nei giochi a tocco un dito che scorre su un pulsante non deve premerlo.
## Guasti già visti
| Sintomo | Causa | Rimedio |
|---|---|---|
| La partita parte senza gettone | script del tavolo che ignora `AddCreditKey` | copiare la parte gettoni dallo script di «Nuovo» |
| Paletta alzata a fine partita | manca `RotateToStart` | abbassarle quando finisce la partita |
## Prove
[test_comandi_cabinato](../tests/test_comandi_cabinato.gd) · [test_gettoni_nuovo](../tests/test_gettoni_nuovo.gd) · [test_gettoni_semplice](../tests/test_gettoni_semplice.gd) · tiri veri: tiri_palette.gd
## Limiti noti
Gamepad fisico e scossa del telefono non provati di recente.
