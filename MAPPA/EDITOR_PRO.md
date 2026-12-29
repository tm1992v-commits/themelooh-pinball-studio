# Editor, modalità PRO
Editor di tavoli nel formato di VPX (cartella «pack»: `table.json`, `parts/`, `script.vbs` o `script.gd`, immagini, suoni). Unità VPX: 1 = 0,53975 mm; 50 = una pallina.
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [ambiente_pro.gd](../addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd) | finestra, menu, strumenti, scorciatoie | `voci_menu()` `_su_voce_menu()` `_su_creato()` |
| [documento_pro.gd](../addons/themelooh_pinball_studio/editor_pro/documento_pro.gd) | il pack in memoria: apri, salva, annulla, pezzi, risorse | `apri()` `salva()` `imposta()` `aggiungi()` `importa_mesh()` |
| [foglio_pro.gd](../addons/themelooh_pinball_studio/editor_pro/foglio_pro.gd) | il foglio: disegno, zoom, barre, trascinamento | `colpiti()` `inquadra_tutto()` `_aggiorna_scorrimento()` |
| [proprieta_pro.gd](../addons/themelooh_pinball_studio/editor_pro/proprieta_pro.gd) | pannello dei valori | |
| [elenco_pro.gd](../addons/themelooh_pinball_studio/editor_pro/elenco_pro.gd) | elenco, gruppi, visibile, lucchetto | |
| [gestori_pro.gd](../addons/themelooh_pinball_studio/editor_pro/gestori_pro.gd) | finestra Materiali, Immagini, Suoni, Collezioni, Script, Gioco, Licenze | |
| [scheda_script_pro.gd](../addons/themelooh_pinball_studio/editor_pro/scheda_script_pro.gd) | scrittura dello script | |
| [scheda_gioco_pro.gd](../addons/themelooh_pinball_studio/editor_pro/scheda_gioco_pro.gd) | titolo, colori, regole, crediti, tabellone | |
| [controlla_pro.gd](../addons/themelooh_pinball_studio/editor_pro/controlla_pro.gd) | i controlli sul tavolo: varchi, pezzi fuori, script | `problemi()` |
| [finestra_controlla_pro.gd](../addons/themelooh_pinball_studio/editor_pro/finestra_controlla_pro.gd) | finestra «Controlla» (F7) e «Sistema tu» | `sistema()` |
| [licenze_pro.gd](../addons/themelooh_pinball_studio/editor_pro/licenze_pro.gd) | licenze delle risorse, crediti nel gioco esportato | `risorse()` `non_libere()` `scrivi()` |
| [scheda_licenze_pro.gd](../addons/themelooh_pinball_studio/editor_pro/scheda_licenze_pro.gd) | scheda «Licenze» | `aggiorna()` |
| [ponte_pro.gd](../addons/themelooh_pinball_studio/editor_pro/ponte_pro.gd) | Gioca ed Esporta: cuoce, apre la cottura, lancia | `prepara()` `gioca()` `esporta()` |
| [campi_vpx.json](../addons/themelooh_pinball_studio/dati/campi_vpx.json) | campi di ogni tipo di pezzo (23 tipi) | |
| [partenza_pro.json](../addons/themelooh_pinball_studio/dati/partenza_pro.json) | valori di partenza dei pezzi nuovi | |
Altri file: [anteprima_pro.gd](../addons/themelooh_pinball_studio/editor_pro/anteprima_pro.gd) anteprima di materiali e immagini · [scheda_collezioni_pro.gd](../addons/themelooh_pinball_studio/editor_pro/scheda_collezioni_pro.gd) collezioni.
## Percorso di «Gioca»
`gioca()` → `prepara()` copia il pack in `user://pro/<nome>` → [COTTURA_PRO](COTTURA_PRO.md) → progetto della Semplice → gioco. Se il pack non è cambiato riusa la cottura.
## Dipendenze e rischi
- Le forme dei pezzi le calcola la libreria C++ `motore_cpp/editor_vpx`, non il foglio.
- Ogni file aggiunto alla cottura va scritto **prima** del manifesto (`prima_del_sigillo` in `cuoci_pro.gd`): dopo, il controllo d'integrità lo rifiuta (difetto del 28/12).
- I pezzi bloccati (`ui_locked`) non si toccano da nessun comando: vale anche per quelli nuovi.
## Decisioni
- «Nuovo» è il tavolo di esempio di VUPIICS con gettone e START (script_nuovo_vupiics_gd.txt); i pezzi nuovi partono coi suoi valori (28/12).
- La PRO vuole una finestra: la cottura non gira senza scheda grafica.
## Guasti già visti
| Sintomo | Causa | Rimedio |
|---|---|---|
| Un pezzo creato non si vede | la vista è rimasta sul fondale, o misura zero | `_su_creato()`, valori di partenza |
| «Salva come» rifiuta la cartella | la cartella non è vuota e non è un pack | `_cartella_vuota()` |
| Barre di scorrimento invisibili | colore uguale allo sfondo | `_stile_barra()` in `foglio_pro.gd`; guardare una foto, non solo la prova |
| Un tasto scritto nel menu non fa niente (F7) | manca in `_tasto_breve()` | aggiungerlo: ora avvisa da solo |
| La finestra Script segna in rosso un nome che nel gioco funziona | il controllo non riceveva le collezioni | `_aggiorna_errore()` in `scheda_script_pro.gd` |
| La pallina cade in un buco e sparisce | il gioco la toglie sotto una certa quota | [tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore/tavolo_vpx.gd), `quota_persa`; serve un `playfield_mesh` toccabile |
## Prove
test_ambiente_pro · test_documento_pro · test_foglio_pro · test_gestori_pro · test_risorse_pro · [test_ponte_pro](../tests/test_ponte_pro.gd) · [test_gioco_pro](../tests/test_gioco_pro.gd) · [test_scheda_gioco](../tests/test_scheda_gioco.gd) · test_nuovo_vupiics · test_nuovo_gd · [test_mesh_import_pro](../tests/test_mesh_import_pro.gd) · test_controlla_pro · [test_finestra_controlla](../tests/test_finestra_controlla.gd) · test_licenze_pro · test_scheda_licenze · [test_piano_pro](../tests/test_piano_pro.gd) · [test_fondo_vpx](../tests/test_fondo_vpx.gd) · [test_buche_pro](../tests/test_buche_pro.gd)
## Limiti noti
La seconda immagine del Flasher non si vede, come in VUPIICS 2D. Un `.vpx` esportato e riaperto in VUPIICS non è stato provato.
