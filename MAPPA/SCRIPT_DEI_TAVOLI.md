# Script dei tavoli: VBScript e GDScript
Lo script contiene le **regole** (punti, missioni, tasti). La fisica resta del motore: uno script comanda i pezzi, non li simula.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | carica lo script, risponde a proprietà e metodi, timer, suoni | `carica()` `carica_scena()` `avvia()` `chiama_evento()` `scatta_timer()` `rapporto()` |
| [ponte_script_fisica.gd](../addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd) | dagli urti alle `Sub` (`Bumper1_Hit`…) | |
| [nomi_script.gd](../addons/themelooh_pinball_studio/motore_vpx/nomi_script.gd) | nomi e tipi dei membri, come in VPX | |
| [motore_script_gd.gd](../addons/themelooh_pinball_studio/motore_vpx/motore_script_gd.gd) | motore di `script.gd` | `script_carica()` `script_chiama_args()` `controlla()` |
| [tavolo_gd.gd](../addons/themelooh_pinball_studio/motore_vpx/tavolo_gd.gd) | aiuti per chi scrive in GDScript | `pezzo()` `suona()` `palline()` `tempo()` `caso()` |
| [pezzo_gd.gd](../addons/themelooh_pinball_studio/motore_vpx/pezzo_gd.gd) | un pezzo visto da GDScript | |
| [classi_vpx_gd.gd](../addons/themelooh_pinball_studio/motore_vpx/classi_vpx_gd.gd) | `vpx.magnete`, `vpx.piatto`, `vpx.impulso`, `vpx.prigioniera` | `magnete()` `piatto()` `impulso()` `prigioniera()` `evento()` |
| [core.vbs](../scripts/core.vbs) | carica le nostre classi `tps_*.vbs` | |
| [script_campi.gd](../addons/themelooh_pinball_studio/motore_vpx/script_campi.gd) | script generato per i campi della Semplice | |
## Come si sceglie
Nel pack c'è `script.gd` → GDScript; altrimenti `script.vbs` → VBScript (interprete `libwinevbs`, dentro `MotoreVPX`). Uno solo è attivo.
## Nomi in GDScript
`inizio` all'avvio · `tasto_premuto(tasto)` · `tasto_lasciato(tasto)` · `NomePezzo_Hit`, `_UnHit`, `_Timer`, `_Spin`, `_Slingshot` · i pezzi si usano col loro nome (`Bumper1.Force = 10`).
## Dipendenze e rischi
- `vpx` accende un secondo **interprete**, non un secondo motore: la fisica è una sola. Se lo script non lo usa, non si accende. Interruttore: `classi_vpx_gd=0` in [gioco.cfg](../addons/themelooh_pinball_studio/config/gioco.cfg).
- Un sensore affidato a `vpx.magnete` non può avere una propria `_Timer`: errore chiaro all'avvio.
- L'esportazione legge il **testo** dello script per scegliere suoni e immagini: i nomi composti vanno provati ([ESPORTAZIONE](ESPORTAZIONE.md)).
## Guasti già visti
| Sintomo | Causa | Rimedio |
|---|---|---|
| Premio di un gruppo di bersagli mai dato | dentro `_Hit` `IsDropped` è ancora falso, come in VPX | tenere il conto nello script |
| «cvpmMagnet non dichiarato» in GDScript | è una classe VBScript | usare `vpx.magnete` |
| La buca riprende subito la pallina creata | `Enabled` è rimasto vero | `Enabled = false` dopo `Kick` |
| La memoria cresce a ogni preparazione | qualcosa tiene ancora la chiamata del tavolo dopo la fine | `script_imposta_chiamata(Callable())` deve arrivare anche al compagno di `vpx` (28/12) |
| `palline()` in errore con «int» | chiamata dopo la fine della preparazione (`call_deferred`, `await`) | usare un Timer del tavolo |
| `for x in Raccolta` in errore | corretto il 28/12 in `pezzo_gd.gd` | |
## Prove
[test_script_tavolo](../tests/test_script_tavolo.gd) · [test_ponte_script_fisica](../tests/test_ponte_script_fisica.gd) · [test_script_vbs](../tests/test_script_vbs.gd) · [test_script_gd](../tests/test_script_gd.gd) · test_script_gd_pro · [test_classi_gd](../tests/test_classi_gd.gd) · [test_gioco_script_vero](../tests/test_gioco_script_vero.gd)
## Limiti noti
Membri sconosciuti rispondono «vuoto» invece di dare errore. I plugin esterni (PinUP, B2S) rispondono con oggetti finti.
## Tabellone da GDScript
`dmd = globale("CreatePluginObject", ["FlexDMD.FlexDMD"])`; le proprietà si scrivono (`dmd.Width = 128`), i metodi che `pezzo_gd.gd` non elenca si chiamano con `dmd.chiama("NewLabel", ["riga", font, "testo"])`. Provato nel gioco il 28/12.
