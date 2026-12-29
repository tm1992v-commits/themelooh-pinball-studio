# Bumper, bersagli, spinner, cancelli, sensori
## Dove si interviene
| Pezzo | Nome VPX | Semplice → VPX, in [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | Script, in [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | Evento |
|---|---|---|---|---|
| Bumper | `bumper` | `bumper()` | `_azione_bumper()` | `_Hit` |
| Bersaglio fisso o che cade | `hittarget` | `bersagli()` | `_azione_bersaglio()` | `_Hit`, `_Dropped`, `_Raised` |
| Spinner | `spinner` | `spinner()` | `_azione_girello()` | `_Spin` |
| Cancelletto | `gate` | `cancelli()` | `_azione_girello()` | `_Hit` |
| Sensore | `trigger` | `sensori()` | | `_Hit`, `_UnHit` |
Forme dei bersagli: [bersagli_mesh_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/bersagli_mesh_vpx.gd). Animazioni in gioco: [play2d_fonte_tps.gd](../addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte_tps.gd). Pose cotte: [mobili_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/mobili_pro.gd).
## Dipendenze e rischi
- `IsDropped` diventa vero solo a caduta finita: mai usarlo dentro `_Hit` per contare un gruppo.
- `HitThreshold` alto = i colpi piano non danno evento: sembra un bersaglio rotto.
- Il lato chiuso di un cancello dipende da come è girato: provarlo da tutti e due i lati.
- Lo spinner manda un evento a ogni mezzo o intero giro secondo il pezzo: contare nel gioco.
- Rialzare un bersaglio con la pallina sopra: provare sempre.
## Guasti già visti
Triangoli dei bersagli e centro dei cancelli tradotti male: corretti il 28/12 in `traduci_editor.gd`; i tavoli preparati prima vanno preparati di nuovo.
## Prove
[test_collaudo](../tests/test_collaudo.gd) · [test_animazioni_vpx](../tests/test_animazioni_vpx.gd) · test_cancello_senso_unico · [test_pezzi_esclusivi](../tests/test_pezzi_esclusivi.gd) · [prova_spinner.gd](../tools/prova_spinner.gd)
La prova «bersagli mobili» di `test_pezzi_esclusivi` può fallire una volta ogni tanto: pretende un tempo fisso. È un difetto della prova.
