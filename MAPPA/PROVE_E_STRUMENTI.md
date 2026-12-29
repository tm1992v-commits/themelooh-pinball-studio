# Prove automatiche e strumenti
## Come si lancia una prova
Dalla cartella del progetto Godot:
```bash
godot --headless --fixed-fps 60 --path . res://tests/test_script_gd.tscn
```
Sempre come **scena** `.tscn`: con `-s` o `--script` Godot rifiuta («doesn't inherit from SceneTree»). L'ultima riga dice quante sono passate; il codice d'uscita è il numero di errori.
Altri file: [fionde_prova.gd](../addons/themelooh_pinball_studio/motore/fionde_prova.gd) trova le fionde per le prove · [prova_fionde_gioco.gd](../addons/themelooh_pinball_studio/motore/prova_fionde_gioco.gd) prova delle fionde nel gioco.
## Quale prova dopo una modifica
| Ho toccato | Lancio |
|---|---|
| motore, traduzione, cancelli, bersagli | [test_traduci](../tests/test_traduci.gd) [test_fisica](../tests/test_fisica.gd) [test_parametri_vpx](../tests/test_parametri_vpx.gd) |
| script | [test_script_tavolo](../tests/test_script_tavolo.gd) [test_script_gd](../tests/test_script_gd.gd) [test_classi_gd](../tests/test_classi_gd.gd) |
| editor PRO | test_documento_pro test_foglio_pro test_ambiente_pro |
| cottura | [test_cuoci_pro](../tests/test_cuoci_pro.gd) [test_ponte_pro](../tests/test_ponte_pro.gd) |
| esportazione | [test_elenco_gioco](../tests/test_elenco_gioco.gd) [test_esporta_gd](../tests/test_esporta_gd.gd) |
| Semplice | [test_editor](../tests/test_editor.gd) [test_collaudo](../tests/test_collaudo.gd) [test_mattoncini](../tests/test_mattoncini.gd) |
Tutto insieme: `tools/prova_tutto.sh`. Ogni scheda elenca le proprie.
## Regole
- Una prova rossa non si «aggiusta» abbassando la soglia: si trova la causa.
- Un difetto corretto lascia una prova che lo intercetta.
- Alcune prove vogliono una finestra (`test_cuoci_pro`, `test_elementi_gioco`) o tavoli che non sono nel repository: in quel caso lo dicono.
- Confronti di fisica: stesso seme, tempo di gioco, una pallina.
## Prove che a volte sbagliano da sole
`test_pezzi_esclusivi` (bersagli mobili, tempo fisso) · `test_collaudo` (immagini a tempo vero, su macchine lente) · `test_traduci` (una partita con esito a caso).
## La mappa
[mappa.py](../tools/mappa.py): `controlla` verifica collegamenti, funzioni e prove citate; `dipendenze` riscrive [DIPENDENZE](DIPENDENZE.md).
