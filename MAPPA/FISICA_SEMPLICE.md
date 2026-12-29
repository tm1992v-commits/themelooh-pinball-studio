# Fisica vecchia della Semplice (riserva)
Motore scritto sui corpi di Godot. Oggi si usa **solo** se il tavolo ha `motore_fisico` impostato su quello dell'editor o con l'argomento `--motore_editor`; gli altri usano [MOTORE_VPX](MOTORE_VPX.md).
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [tavolo_fisico.gd](../addons/themelooh_pinball_studio/motore/tavolo_fisico.gd) | costruisce e muove tutti i pezzi | `lancia()` `accendi_campo()` `spingi()` |
| [pallina.gd](../addons/themelooh_pinball_studio/motore/pallina.gd) | pallina e rampe | |
| [binario.gd](../addons/themelooh_pinball_studio/motore/binario.gd) | rampe e fili: quota, pendenza | `altezza()` `direzione()` |
| [piani.gd](../addons/themelooh_pinball_studio/motore/piani.gd) | piani rialzati | |
| [gioco.cfg](../addons/themelooh_pinball_studio/config/gioco.cfg) | numeri della fisica, sezione `[fisica]` | |
Altri file: [parametri.gd](../addons/themelooh_pinball_studio/motore/parametri.gd) legge `gioco.cfg` e gli argomenti di avvio.
## Dipendenze e rischi
- `tavolo_vpx.gd` **eredita** da `tavolo_fisico.gd`: porte, luci, prigioni, conteggi e comandi sono in comune. Una modifica qui può cambiare anche i tavoli col motore VPX.
- `magnete_k` e `magnete_smorza` in `gioco.cfg` valgono solo qui. Non si usano mai coi tavoli VPX: lì c'è `cvpmMagnet` ([MAGNETI_E_PIATTI](MAGNETI_E_PIATTI.md)).
## Decisioni
Le due fisiche non si mescolano (27/12/2026). I numeri di `gioco.cfg` sono misure, con la data accanto: non si cambiano a occhio.
## Prove
[test_motore](../tests/test_motore.gd) · [test_fisica](../tests/test_fisica.gd) · [test_incroci_vpx](../tests/test_incroci_vpx.gd)
