# Regole, missioni, punteggio, partita
## Due strade
- **Con script** (PRO e importati): tutto nello script, vedi [SCRIPT_DEI_TAVOLI](SCRIPT_DEI_TAVOLI.md).
- **Senza script** (Semplice): regole di base più mattoncini.
Altri file: [schema_missioni.gd](../addons/themelooh_pinball_studio/editor/schema_missioni.gd) schema delle missioni · [partita_guidata.gd](../addons/themelooh_pinball_studio/motore/partita_guidata.gd) partita automatica che segue le missioni.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [regole_base.gd](../addons/themelooh_pinball_studio/motore/regole_base.gd) | partita, palline, punti, gettoni, salva-pallina, multiball, tilt | `nuova_partita()` `aggiungi_punti()` `avvia_multiball()` `metti_gettone()` |
| [mattoncini.gd](../addons/themelooh_pinball_studio/motore/mattoncini.gd) | missioni a mattoncini | `evento()` `fasi_di()` |
| [regole_tavolo.gd](../addons/themelooh_pinball_studio/tavoli/base/regole_tavolo.gd) | unisce regole e missioni di un tavolo | `obiettivo()` |
| [modelli_missioni.gd](../addons/themelooh_pinball_studio/editor/modelli_missioni.gd) | missioni pronte | |
| [simulatore.gd](../addons/themelooh_pinball_studio/editor/simulatore.gd) | prova le missioni senza giocare | |
| [conquista.gd](../addons/themelooh_pinball_studio/motore/conquista.gd) · [modalita_battaglie.gd](../addons/themelooh_pinball_studio/motore/modalita_battaglie.gd) · [segreti.gd](../addons/themelooh_pinball_studio/motore/segreti.gd) | modalità speciali | |
| [classifica.gd](../addons/themelooh_pinball_studio/motore/classifica.gd) | dieci migliori con iniziali | |
| [gioco.cfg](../addons/themelooh_pinball_studio/config/gioco.cfg) | palline, rigioco, limiti: sezione `[regole]` | |
## Dipendenze e rischi
- Una regola nuova va azzerata a nuova partita e fra una pallina e l'altra.
- Il multiball finisce contando le palline: una pallina creata e non contata blocca la partita.
- Regole e tabellone leggono gli stessi testi ([testi.gd](../addons/themelooh_pinball_studio/motore/testi.gd)), in italiano e inglese.
## Prove
[test_mattoncini](../tests/test_mattoncini.gd) · [test_collaudo](../tests/test_collaudo.gd) · [test_gettoni_semplice](../tests/test_gettoni_semplice.gd) · [partita_guidata.gd](../tools/partita_guidata.gd)
