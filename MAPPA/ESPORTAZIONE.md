# Esportare il gioco
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [esportazione.gd](../addons/themelooh_pinball_studio/editor/esportazione.gd) | prepara e lancia l'esportazione | `prepara_gioco()` `esporta()` `copia_cottura_e_pack()` `immagini_inutili()` |
| [elenco_gioco.gd](../addons/themelooh_pinball_studio/editor/elenco_gioco.gd) | elenco dei file che il gioco usa davvero | `calcola()` `cantiere()` `controlla()` |
| [esporta_cartelle_vere.gd](../addons/themelooh_pinball_studio/editor/esporta_cartelle_vere.gd) | file veri accanto all'eseguibile (script, cottura) | |
| [rilascio.gd](../addons/themelooh_pinball_studio/editor/rilascio.gd) | rilascio col sorgente pubblico | |
| [ponte_pro.gd](../addons/themelooh_pinball_studio/editor_pro/ponte_pro.gd) | Esporta dalla PRO | `esporta()` |
Altri file: [dati_android.gd](../addons/themelooh_pinball_studio/motore/dati_android.gd) dati del tavolo per Android · [pubblicita.gd](../addons/themelooh_pinball_studio/motore/pubblicita.gd) pubblicità, solo Android; nella copia pubblica è vuoto.
## Regola decisa
Nel gioco entrano **solo** i file che quel tavolo usa (27/12), più crediti e licenze (sempre).
## Dipendenze e rischi
- `calcola()` segue `preload`, classi e percorsi scritti per intero. Un file caricato con un percorso **composto** non viene visto: aggiungerlo all'elenco e alla prova.
- `scripts/` si copia tutta: serve anche ai tavoli in GDScript che usano `vpx`.
- Suoni e immagini si scelgono dal testo dello script: in caso di dubbio si tengono.
- La libreria `libwinevbs` deve stare accanto all'eseguibile.
- A volte Godot si chiude male durante l'esportazione: `_con_ripresa()` riprova fino a tre volte.
## Guasti già visti
| Sintomo | Causa | Rimedio |
|---|---|---|
| Funziona nell'editor, non nel gioco esportato | file mancante | `controlla()` in [elenco_gioco.gd](../addons/themelooh_pinball_studio/editor/elenco_gioco.gd) e [test_elenco_gioco](../tests/test_elenco_gioco.gd) |
| Suono muto solo nel gioco | nome composto nello script | `nominati()` in [suoni_meccanici.gd](../addons/themelooh_pinball_studio/motore/suoni_meccanici.gd) |
| Nel browser (o Android) una regola propria del tavolo non vale | i dati si scompattano fuori da `res://gioco` e il file nominato non si trova | `script_del_tavolo()` in [file_tavolo.gd](../addons/themelooh_pinball_studio/motore/file_tavolo.gd) lo cerca accanto al tavolo; se manca scrive «SCRIPT DEL TAVOLO NON TROVATO». Prova: [test_regole_accanto](../tests/test_regole_accanto.gd) |
## Prove
[test_elenco_gioco](../tests/test_elenco_gioco.gd) · [test_esporta_gd](../tests/test_esporta_gd.gd) · [test_vpx_esportato](../tests/test_vpx_esportato.gd) · [test_export_cartelle_vere](../tests/test_export_cartelle_vere.gd) · [test_dipendenze_export](../tests/test_dipendenze_export.gd) · test_immagini_esportate · [test_percorsi_disco](../tests/test_percorsi_disco.gd) · [test_esporta_riprova](../tests/test_esporta_riprova.gd) · [test_rilascio](../tests/test_rilascio.gd)
Poi **avviare davvero** il gioco esportato.
## Limiti noti
Solo Linux x86_64: è una scelta. Il pulsante Esporta non mette ancora `CREDITI_E_LICENZE.txt` e `LICENZE/`: per ora si aggiungono a parte, e sono obbligatori.
