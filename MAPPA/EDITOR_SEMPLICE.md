# Editor, modalità Semplice
L'editor di sempre: si disegna in millimetri con pezzi pronti e missioni a mattoncini, senza scrivere script.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [editor.gd](../addons/themelooh_pinball_studio/editor/editor.gd) | finestra, pannelli, pulsanti | `rendi_pezzo()` `riquadro_pezzo()` `in_pro()` |
| [progetto_editor.gd](../addons/themelooh_pinball_studio/editor/progetto_editor.gd) | il documento: ogni modifica passa da qui, anche annulla | `esegui()` `annulla()` `salva()` `apri()` `trova()` |
| [vista_tavolo.gd](../addons/themelooh_pinball_studio/editor/vista_tavolo.gd) | il foglio: mouse, zoom, scelta dei pezzi | `pezzo_in()` `adatta()` `mm()` `px()` `finisci_muro()` |
| [schede.gd](../addons/themelooh_pinball_studio/motore/schede.gd) | elenco dei tipi di pezzo e delle loro proprietà | `scheda()` `campi()` |
| [controlli_editor.gd](../addons/themelooh_pinball_studio/editor/controlli_editor.gd) | pulsante CONTROLLA: varchi e geometria | |
| [file_tavolo.gd](../addons/themelooh_pinball_studio/motore/file_tavolo.gd) | formato del file `.tavolo` | |
| [comandi_ai.gd](../addons/themelooh_pinball_studio/editor/comandi_ai.gd) | gli stessi comandi senza finestra | |
Altri file: [icone_editor.gd](../addons/themelooh_pinball_studio/editor/icone_editor.gd) icone · [guida.gd](../addons/themelooh_pinball_studio/editor/guida.gd) manuale dentro l'editor · [tracciatore.gd](../addons/themelooh_pinball_studio/editor/tracciatore.gd) traiettorie · [forma_tavolo.gd](../addons/themelooh_pinball_studio/tavoli/base/forma_tavolo.gd) forma esterna del tavolo · [layout_base.gd](../addons/themelooh_pinball_studio/tavoli/base/layout_base.gd) tavolo vuoto di partenza · [plugin.gd](../addons/themelooh_pinball_studio/plugin.gd) aggancio a Godot.
## Aggiungere o cambiare un tipo di pezzo
`schede.gd` (proprietà) → [pittore_pezzi.gd](../addons/themelooh_pinball_studio/grafica/pittore_pezzi.gd) (disegno) → [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) (fisica VPX) → [tavolo_fisico.gd](../addons/themelooh_pinball_studio/motore/tavolo_fisico.gd) (motore di riserva) → [guida_pezzi.gd](../addons/themelooh_pinball_studio/editor/guida_pezzi.gd) (testo della guida). Se ne manca uno il pezzo si vede ma non funziona, o il contrario.
## Dipendenze e rischi
- `progetto_editor.gd` è usato anche dalla PRO (`ponte_pro.gd`), da esportazione, rilascio e simulatore: una modifica qui va provata in entrambe le modalità.
- Mai cambiare i dati del tavolo senza passare da `esegui()`: annulla e «modificato» smettono di funzionare.
- I campi nuovi devono avere un valore quando mancano: i tavoli vecchi non li hanno.
## Decisioni
- L'aspetto dell'editor è approvato: non si cambia senza richiesta.
- Le regole libere non ci sono: solo missioni a mattoncini ([REGOLE_E_MISSIONI](REGOLE_E_MISSIONI.md)).
## Prove
[test_editor](../tests/test_editor.gd) · [test_collaudo](../tests/test_collaudo.gd) (ogni tipo di pezzo) · [test_modalita](../tests/test_modalita.gd) · test_libreria_pezzi
## Limiti noti
Finestra e velocità su tavoli molto grandi non misurate in questa modalità.
