# Dipendenze dei file
Scritto da `tools/mappa.py dipendenze`: non modificare a mano. Si cerca il file, non si legge tutto.

## .

| File | Usa | Usato da | Prove |
|---|---|---|---|
| plugin | esporta_cartelle_vere | – | test_elenco_gioco, test_export_cartelle_vere |

## cottura_pro

| File | Usa | Usato da | Prove |
|---|---|---|---|
| camera_pro | – | cuoci_pro, fotografo_pro, mobili_pro, ponte_pro, scheda_gioco_pro | test_camera_pro, test_cuoci_pro, test_fotografo_pro, test_mobili_pro |
| cuoci_pro | camera_pro, dati_motore_pro, decal_pro, esporta_vpx, fotografo_pro, luci_pro, materiali_pro, mesh_pro, mobili_pro, pacchetto_cottura, script_pro | ponte_pro | test_buche_pro, test_cuoci_pro, test_cuoci_tavoli_veri |
| dati_motore_pro | mesh_pro, predefiniti_vpx, traduci_editor | cuoci_pro, script_pro | test_cancello_senso_unico, test_dati_motore_pro, test_esporta_gd, test_piano_pro, test_script_pro |
| decal_pro | – | cuoci_pro | test_decal_pro |
| fotografo_pro | camera_pro, materiali_pro | cuoci_pro | test_fotografo_pro |
| luci_pro | – | cuoci_pro | test_luci_pro |
| materiali_pro | – | cuoci_pro, fotografo_pro | test_fotografo_pro |
| mesh_pro | – | cuoci_pro, dati_motore_pro, documento_pro, foglio_pro | test_forme_tavoli_veri, test_mesh_import_pro, test_mesh_pro |
| mobili_pro | camera_pro | cuoci_pro | test_mobili_pro |
| script_pro | carica_vpx, dati_motore_pro, ponte_script_fisica, script_tavolo_vpx | cuoci_pro | test_esporta_gd, test_script_gd_pro, test_script_pro |

## editor

| File | Usa | Usato da | Prove |
|---|---|---|---|
| azioni_script_vpx | – | – | test_editor |
| censimento_vpx | script_vpx | importa_cottura | test_editor |
| comandi_ai | progetto_editor | – | – |
| controlli_editor | – | editor, progetto_editor | test_editor, test_mattoncini |
| copertura_vpx | – | progetto_editor | test_editor |
| editor | ambiente_pro, controlli_editor, curve_editor, esportazione, file_tavolo, forma_tavolo, guida, guida_pezzi, hud, icone_editor, importa_vpx, incroci, layout_base, libreria_pezzi, licenze_progetto, mattoncini, modelli_missioni, musiche_pezzi, pallina, piani, pittore_pezzi, predefiniti_vpx, progetto_editor, regia_dati, regole_base, rilascio, schede, schema_missioni, segreti, sequenze_script_vpx, simulatore, suoni_pezzi, tabellone_stili, tavolo_fisico, tavolo_vpx, timer_script_vpx, tracciatore, traduci_editor, vista_2d, vista_camera, vista_tavolo | – | test_apri_cottura, test_editor, test_editor_play2d, test_elenco_gioco, test_parametri_vpx |
| elenco_gioco | esporta_cartelle_vere, file_tavolo | esportazione | test_elenco_gioco, test_esporta_riprova |
| esporta_cartelle_vere | – | elenco_gioco, plugin | test_elenco_gioco, test_export_cartelle_vere |
| esportazione | dati_android, elenco_gioco, file_tavolo, lettura_cottura, musiche_pezzi, percorsi_vpx, progetto_editor, rilascio, suoni_meccanici, suoni_pezzi, testi | editor, progetto_editor, rilascio | test_dati_android, test_editor, test_elenco_gioco, test_esporta_gd, test_esporta_riprova, test_immagini_esportate, test_pacchetto, test_percorsi_vpx, test_rilascio, test_suoni_meccanici, test_vpx_esportato |
| fisica_vpx | – | importa_cottura | test_cottura_fisica, test_motore, test_ponte_script_fisica |
| guida | – | ambiente_pro, editor | test_editor, test_guida_pro |
| guida_pezzi | – | editor | test_editor |
| icone_editor | – | editor | – |
| importa_cottura | carica_vpx, censimento_vpx, fisica_vpx, importa_tabellone, importa_vpx, luci_script_vpx, meccaniche_script_vpx, percorsi_vpx, play2d_dati, schede, script_vpx, sequenze_script_vpx, timer_script_vpx, vista_tavolo | progetto_editor | test_editor, test_editor_play2d, test_flasher_vivi, test_gruppi_vpx, test_luci_script, test_play2d_velo |
| importa_tabellone | – | importa_cottura, progetto_editor | test_editor |
| importa_vpx | percorsi_vpx, script_vpx | editor, importa_cottura, meccaniche_script_vpx, progetto_editor, sequenze_script_vpx, vista_tavolo | test_editor, test_editor_play2d, test_esporta_vpx, test_flasher_vivi, test_gruppi_vpx, test_mattoncini, test_motore, test_traduci |
| licenze_progetto | progetto_editor | editor, licenze_pro, progetto_editor, rilascio, scheda_licenze_pro | test_editor, test_licenze_pro, test_rilascio |
| luci_script_vpx | regole_script_vpx, suoni_script_vpx, timer_script_vpx | importa_cottura | test_editor, test_mattoncini |
| meccaniche_script_vpx | importa_vpx, percorsi_vpx | importa_cottura | test_editor |
| modelli_missioni | conquista | editor, progetto_editor, schema_missioni | test_editor, test_mattoncini |
| pacchetto_cottura | – | cuoci_pro | test_cuoci_pro, test_pacchetto |
| progetto_editor | controlli_editor, copertura_vpx, curve_editor, esportazione, file_tavolo, forma_tavolo, importa_cottura, importa_tabellone, importa_vpx, incroci, layout_base, layout_spazio, libreria_pezzi, licenze_progetto, mattoncini, modelli_missioni, musiche_pezzi, pallina, percorsi_vpx, piani, pittore_pezzi, rapporto_script_vpx, regia_dati, regole_script_vpx, rilascio, schede, segreti, sequenze_script_vpx, suoni_pezzi, suoni_regole_vpx, suoni_script_vpx, tabellone_stili, tavolo_vpx, tracciatore, traduci_editor, trova_pack | comandi_ai, editor, esportazione, licenze_progetto, ponte_pro, rilascio, simulatore, vista_tavolo | test_apri_cottura, test_collaudo, test_cuoci_tavoli_veri, test_editor, test_editor_play2d, test_elementi_gioco, test_elementi_immagine, test_elenco_gioco, test_gioco_script_vero, test_gruppi_vpx, test_mattoncini, test_pacchetto +5 |
| rapporto_script_vpx | percorsi_vpx, script_vpx_albero, suoni_regole_vpx, suoni_script_vpx | progetto_editor | test_suoni_regole |
| regole_script_vpx | pallina, suoni_script_vpx | luci_script_vpx, progetto_editor, sequenze_script_vpx, timer_script_vpx | test_editor, test_mattoncini |
| rilascio | esportazione, file_tavolo, licenze_progetto, progetto_editor, pubblicita | editor, esportazione, progetto_editor | test_pacchetto, test_rilascio |
| schema_missioni | modelli_missioni | editor | – |
| script_vpx_albero | script_vpx_token | rapporto_script_vpx, suoni_regole_vpx | test_script_vpx_albero |
| script_vpx_token | – | script_vpx_albero | test_script_vpx_albero |
| sequenze_script_vpx | importa_vpx, regole_script_vpx, sequenze_luci, suoni_script_vpx | editor, importa_cottura, progetto_editor | test_editor, test_mattoncini, test_motore |
| simulatore | file_tavolo, progetto_editor, regole_base, tavolo_fisico, tavolo_vpx | editor | test_editor |
| suoni_regole_vpx | script_vpx_albero, suoni_script_vpx | progetto_editor, rapporto_script_vpx | test_suoni_regole |
| suoni_script_vpx | suoni_pezzi | luci_script_vpx, progetto_editor, rapporto_script_vpx, regole_script_vpx, sequenze_script_vpx, suoni_regole_vpx, timer_script_vpx | test_editor, test_mattoncini |
| timer_script_vpx | file_tavolo, percorsi_vpx, regole_script_vpx, suoni_script_vpx | editor, importa_cottura, luci_script_vpx | test_mattoncini |
| tracciatore | file_tavolo | editor, progetto_editor | test_editor |
| vista_tavolo | binario, curve_editor, hud, importa_vpx, libreria_pezzi, percorsi_vpx, pittore_pezzi, play2d_dati, play2d_fonte_editor, play2d_vista, progetto_editor, schede, vista_2d | editor, importa_cottura | test_collaudo, test_editor, test_editor_play2d, test_elementi_gioco |

## editor_pro

| File | Usa | Usato da | Prove |
|---|---|---|---|
| ambiente_pro | documento_pro, elenco_pro, esporta_vpx, finestra_controlla_pro, foglio_pro, gestori_pro, guida, pallina, ponte_pro, proprieta_pro | editor | collaudo_pro_campi, collaudo_pro_menu, collaudo_pro_strumenti, test_ambiente_pro, test_collisioni_pro, test_finestra_controlla, test_gestori_pro, test_guida_pro, test_modalita, test_nuovo_vupiics, test_scheda_gioco |
| anteprima_pro | proprieta_pro | gestori_pro | – |
| controlla_pro | – | finestra_controlla_pro | test_controlla_pro, test_finestra_controlla |
| documento_pro | esporta_vpx, mesh_pro | ambiente_pro, elenco_pro, ponte_pro, scheda_gioco_pro | collaudo_pro_campi, test_ambiente_pro, test_controlla_pro, test_documento_pro, test_esporta_gd, test_foglio_pro, test_gioco_pro, test_licenze_pro, test_mesh_import_pro, test_nuovo_gd, test_nuovo_vupiics, test_ponte_pro +5 |
| elenco_pro | documento_pro | ambiente_pro | test_ambiente_pro |
| finestra_controlla_pro | controlla_pro | ambiente_pro | test_finestra_controlla |
| foglio_pro | mesh_pro | ambiente_pro | test_collisioni_pro, test_foglio_pro, test_mesh_import_pro |
| gestori_pro | anteprima_pro, proprieta_pro, scheda_collezioni_pro, scheda_gioco_pro, scheda_licenze_pro, scheda_script_pro | ambiente_pro | collaudo_pro_menu |
| licenze_pro | licenze_progetto | ponte_pro, scheda_licenze_pro | test_licenze_pro, test_scheda_licenze |
| ponte_pro | camera_pro, cuoci_pro, documento_pro, esporta_vpx, licenze_pro, progetto_editor | ambiente_pro | test_gioco_pro, test_licenze_pro, test_ponte_pro |
| proprieta_pro | nomi_script | ambiente_pro, anteprima_pro, gestori_pro, scheda_collezioni_pro | test_ambiente_pro, test_gestori_pro, test_scelte_pro |
| scheda_collezioni_pro | proprieta_pro | gestori_pro | – |
| scheda_gioco_pro | camera_pro, documento_pro | gestori_pro | – |
| scheda_licenze_pro | licenze_pro, licenze_progetto | gestori_pro | test_scheda_licenze |
| scheda_script_pro | motore_script_gd, pezzo_gd | gestori_pro | test_script_gd_pro, test_script_pro |

## grafica

| File | Usa | Usato da | Prove |
|---|---|---|---|
| conquista_2d | conquista, pittore_pezzi, regole_base, strato_vernice_2d, tavolo_fisico, vista_2d, vista_camera | vista_2d | – |
| cotto | pittore_pezzi | vista_2d | test_editor |
| curve_editor | file_tavolo, incroci, libreria_pezzi, piani, pittore_pezzi, vista_camera | editor, incroci, piani, progetto_editor, traduci_editor, vista_2d, vista_tavolo | test_editor, test_motore, test_pezzi_esclusivi, test_traduci |
| guida_tiro_2d | regole_base, vista_2d | vista_2d | – |
| led_laterali | stati_fondo | vista_2d | test_led_laterali |
| libreria_pezzi | binario, vista_camera | curve_editor, editor, incroci, pittore_pezzi, progetto_editor, vista_2d, vista_tavolo | test_collaudo, test_editor, test_elenco_gioco, test_libreria_pezzi |
| maschere_luci | pittore_pezzi | – | – |
| pittore_pezzi | libreria_pezzi, piani, vista_camera | conquista_2d, cotto, curve_editor, editor, hud, main, maschere_luci, progetto_editor, schede, strato_vernice_2d, vista_2d, vista_tavolo | test_collaudo, test_editor, test_elementi_gioco, test_elementi_immagine, test_mattoncini, test_motore, test_pacchetto, test_vista_camera |
| regia_luci_2d | carica_vpx, regia_dati, regole_base, sequenze_luci, tavolo_fisico, vista_2d | vista_2d | – |
| scene_vive | barra_caricamento | vista_2d | test_scene_vive |
| sequenze_luci | – | effetti_luci, main, regia_luci_2d, sequenze_script_vpx | test_luci_script, test_mattoncini, test_motore |
| stati_fondo | – | led_laterali, vista_2d | test_stati_fondo |
| strato_vernice_2d | pittore_pezzi | conquista_2d | – |
| vista_2d | barra_caricamento, binario, carica_vpx, conquista_2d, cotto, curve_editor, guida_tiro_2d, hud, led_laterali, libreria_pezzi, percorsi_vpx, pittore_pezzi, play2d_dati, play2d_fonte_tps, play2d_vista, regia_dati, regia_luci_2d, regole_base, scene_vive, schermo, stati_fondo, tavolo_fisico, vista_camera | conquista_2d, editor, guida_tiro_2d, main, menu, prova_fionde_gioco, regia_luci_2d, vista_tavolo | test_collaudo, test_editor, test_elementi_gioco, test_fionde, test_flasher_vivi, test_mattoncini, test_menu_uguale, test_pezzi_script, test_play2d_gioco, test_prova_fionde, test_scene_vive |
| vista_camera | percorsi_vpx | conquista_2d, curve_editor, editor, libreria_pezzi, pittore_pezzi, vista_2d | test_editor, test_vista_camera |

## grafica/play2d

| File | Usa | Usato da | Prove |
|---|---|---|---|
| play2d_dati | barra_caricamento | importa_cottura, play2d_luci, play2d_palla, play2d_scelte, play2d_velo, play2d_vista, vista_2d, vista_tavolo | test_camera_pro, test_cuoci_tavoli_veri, test_editor_play2d, test_play2d_dati, test_play2d_fonte_tps, test_play2d_luci, test_play2d_palla, test_play2d_scelte, test_play2d_velo, test_play2d_vista |
| play2d_fonte | – | play2d_fonte_editor, play2d_fonte_tps, play2d_luci, play2d_palla, play2d_scelte, play2d_vista | test_play2d_luci, test_play2d_palla, test_play2d_scelte, test_play2d_velo, test_play2d_vista |
| play2d_fonte_editor | play2d_fonte | vista_tavolo | test_editor_play2d |
| play2d_fonte_tps | lettura_cottura, percorsi_vpx, play2d_fonte, tavolo_vpx | vista_2d | test_play2d_fonte_tps, test_play2d_velo |
| play2d_foto_tavolo | – | main | – |
| play2d_luci | play2d_dati, play2d_fonte | play2d_vista | test_play2d_fonte_tps, test_play2d_luci, test_play2d_vista |
| play2d_palla | play2d_dati, play2d_fonte | play2d_vista | test_camera_pro, test_play2d_palla, test_play2d_vista |
| play2d_scelte | play2d_dati, play2d_fonte | play2d_vista | test_play2d_fonte_tps, test_play2d_palla, test_play2d_scelte, test_play2d_vista |
| play2d_velo | play2d_dati | play2d_vista | test_play2d_velo |
| play2d_vista | barra_caricamento, play2d_dati, play2d_fonte, play2d_luci, play2d_palla, play2d_scelte, play2d_velo | vista_2d, vista_tavolo | test_editor_play2d, test_play2d_gioco, test_play2d_velo, test_play2d_vista |

## grafica/tabellone

| File | Usa | Usato da | Prove |
|---|---|---|---|
| caratteri | – | scena | test_tabellone_caratteri |
| scena | caratteri | tabellone_comandi | test_tabellone_scena |
| schermo | – | schermi, vista_2d | test_collaudo, test_tabellone_schermo |
| segmenti | – | tabellone_comandi | test_tabellone_caratteri, test_tabellone_comandi |

## interfaccia

| File | Usa | Usato da | Prove |
|---|---|---|---|
| guida_comandi | – | menu | test_menu_uguale |
| hud | menu_comune, pittore_pezzi, regia_dati, regole_base, schermi, tabellone_impagina, tabellone_stili, testi | editor, main, menu, schermi, vista_2d, vista_tavolo | test_collaudo, test_editor, test_gettoni_semplice, test_play2d_gioco |
| menu | guida_comandi, hud, menu_comune, pallina, regole_base, testi, vista_2d | main | test_comandi_cabinato, test_editor, test_menu_uguale, test_play2d_gioco, test_scheda_gioco |
| menu_comune | – | hud, menu, tabellone_stili | test_comandi_cabinato, test_menu_uguale, test_play2d_gioco |
| schermi | hud, schermo | hud | test_play2d_gioco |
| tabellone_impagina | – | hud, tabellone_stili | – |
| tabellone_stili | menu_comune, pallina, tabellone_impagina | editor, hud, progetto_editor | test_collaudo, test_editor |

## motore

| File | Usa | Usato da | Prove |
|---|---|---|---|
| audio | – | – | – |
| barra_caricamento | – | carica_vpx, main, play2d_dati, play2d_vista, scene_vive, script_tavolo_vpx, tavolo_vpx, vista_2d | – |
| binario | – | incroci, layout_spazio, libreria_pezzi, pallina, piani, tavolo_fisico, traduci_editor, vista_2d, vista_tavolo | test_fisica, test_mattoncini, test_pacchetto, test_traduci |
| classifica | regole_base | regole_base | test_mattoncini |
| comandi | – | – | test_menu_uguale, test_tabellone_comandi |
| conquista | mattoncini, regole_base | conquista_2d, modelli_missioni, regole_tavolo, schede | test_mattoncini |
| dati_android | – | esportazione, main | test_dati_android |
| effetti_luci | sequenze_luci | main | test_mattoncini |
| file_tavolo | luci_tavolo, musiche_pezzi, regole_tavolo, schede, suoni_pezzi | curve_editor, editor, elenco_gioco, esportazione, forma_tavolo, main, partita_guidata, piani, progetto_editor, regole_tavolo, rilascio, simulatore, timer_script_vpx, tracciatore | test_collaudo, test_editor, test_editor_play2d, test_elementi_gioco, test_elementi_immagine, test_elenco_gioco, test_esporta_vpx, test_fisica, test_gioco_script_vero, test_mattoncini, test_pacchetto, test_play2d_fonte_tps +3 |
| fionde_prova | – | prova_fionde_gioco | test_prova_fionde |
| fps_fissi | – | main | test_fps_fissi |
| incroci | binario, curve_editor, libreria_pezzi, piani | curve_editor, editor, progetto_editor, traduci_editor | test_editor, test_incroci_vpx |
| main | barra_caricamento, dati_android, effetti_luci, file_tavolo, fps_fissi, hud, menu, misura_velocita, musiche_pezzi, partita_guidata, percorsi_vpx, pittore_pezzi, play2d_foto_tavolo, prova_fionde_gioco, pubblicita, regia_dati, regole_base, sequenze_luci, suoni_pezzi, suoni_regole, tavolo_fisico, tavolo_vpx, testi, vista_2d | – | test_comandi_cabinato, test_editor, test_gioco_script_vero, test_play2d_gioco, test_traduci |
| mattoncini | regole_base, suoni_regole, testi | conquista, editor, partita_guidata, progetto_editor, regia_dati, regole_tavolo | test_editor, test_mattoncini |
| misura_velocita | regole_base | main | test_fisica |
| modalita_battaglie | testi | regole_tavolo | test_mattoncini |
| musiche_pezzi | suoni_pezzi | editor, esportazione, file_tavolo, main, progetto_editor | test_editor, test_mattoncini, test_rilascio |
| pallina | binario | ambiente_pro, editor, menu, partita_guidata, progetto_editor, regia_dati, regole_base, regole_script_vpx, schede, tabellone_stili, tavolo_fisico, tavolo_vpx | test_ambiente_pro, test_campi_nativi, test_editor, test_fabbrica_script, test_fisica, test_gettoni_nuovo, test_gioco_script_vero, test_incroci_vpx, test_mattoncini, test_motore, test_nuovo_gd, test_nuovo_vupiics +8 |
| parametri | – | – | test_prova_fionde |
| partita_guidata | file_tavolo, mattoncini, pallina, regole_base, suoni_regole, tavolo_fisico, tavolo_vpx, testi | main | – |
| percorsi_vpx | – | esportazione, importa_cottura, importa_vpx, main, meccaniche_script_vpx, play2d_fonte_tps, progetto_editor, rapporto_script_vpx, suoni_pezzi, tavolo_fisico, tavolo_vpx, timer_script_vpx, vista_2d, vista_camera, vista_tavolo | test_flasher_vivi, test_percorsi_disco, test_percorsi_vpx |
| piani | binario, curve_editor, file_tavolo | curve_editor, editor, incroci, pittore_pezzi, progetto_editor | test_editor, test_incroci_vpx, test_traduci |
| prova_fionde_gioco | fionde_prova, regole_base, tavolo_fisico, vista_2d | main | test_prova_fionde |
| pubblicita | – | main, rilascio | – |
| regia_dati | mattoncini, pallina | editor, hud, main, progetto_editor, regia_luci_2d, regole_tavolo, vista_2d | test_mattoncini |
| regole_base | classifica, pallina, tavolo_fisico, testi | classifica, conquista, conquista_2d, editor, guida_tiro_2d, hud, luci_spazio, main, mattoncini, menu, misura_velocita, partita_guidata, prova_fionde_gioco, regia_luci_2d, regole_spazio, regole_tavolo, simulatore, vista_2d | test_collaudo, test_editor, test_elementi_gioco, test_gettoni_semplice, test_mattoncini, test_menu_uguale, test_motore, test_play2d_gioco, test_traduci |
| schede | conquista, pallina, pittore_pezzi | editor, file_tavolo, forma_tavolo, importa_cottura, progetto_editor, vista_tavolo | test_collaudo, test_editor, test_elementi_gioco, test_modalita, test_parametri_vpx |
| segreti | – | editor, progetto_editor, regole_tavolo | test_editor, test_mattoncini |
| suoni_meccanici | – | esportazione, script_tavolo_vpx | test_suoni_meccanici |
| suoni_pezzi | percorsi_vpx, suoni_regole | editor, esportazione, file_tavolo, main, musiche_pezzi, progetto_editor, suoni_script_vpx | test_editor, test_rilascio |
| suoni_regole | – | main, mattoncini, partita_guidata, regole_tavolo, suoni_pezzi | test_suoni_regole |
| tavolo_fisico | binario, pallina, percorsi_vpx, script_vpx | conquista_2d, editor, main, partita_guidata, prova_fionde_gioco, regia_luci_2d, regole_base, regole_tavolo, simulatore, tavolo_vpx, vista_2d | test_collaudo, test_editor, test_elementi_gioco, test_elementi_immagine, test_fisica, test_flasher_vivi, test_gettoni_semplice, test_incroci_vpx, test_mattoncini, test_menu_uguale, test_motore, test_play2d_gioco +1 |
| tavolo_vpx | barra_caricamento, buca_vpx, carica_vpx, fisica_vpx, lettura_cottura, pallina, percorsi_vpx, pezzi_vpx, ponte_script_fisica, script_campi, script_tavolo_vpx, script_vpx, tavolo_fisico, traduci_editor, trova_pack, urti_vpx | editor, main, partita_guidata, play2d_fonte_tps, progetto_editor, simulatore | banco_timer, test_campi_nativi, test_classi_gd, test_comandi_cabinato, test_cuoci_tavoli_veri, test_editor, test_fabbrica_script, test_flasher_vivi, test_fondo_vpx, test_gettoni_nuovo, test_gioco_script_vero, test_incroci_vpx +16 |
| testi | – | esportazione, hud, main, mattoncini, menu, modalita_battaglie, partita_guidata, regole_base, regole_tavolo | test_editor, test_gettoni_semplice, test_mattoncini |

## motore_vpx

| File | Usa | Usato da | Prove |
|---|---|---|---|
| bersagli_mesh_vpx | – | traduci_editor | – |
| bersagli_vpx | – | carica_vpx | test_motore, test_traduci |
| buca_vpx | mesh_buca_vpx, urti_vpx | carica_vpx, fisica_vpx, tavolo_vpx | – |
| carica_vpx | barra_caricamento, bersagli_vpx, buca_vpx, fisica_vpx, paletta_vpx, pezzi_vpx, predefiniti_vpx, urti_vpx | importa_cottura, regia_luci_2d, script_pro, tavolo_vpx, vista_2d | test_animazioni_vpx, test_campi_nativi, test_cancello_senso_unico, test_caso_rimbalzi, test_classi_gd, test_cottura_fisica, test_editor, test_elementi_gioco, test_gruppi_vpx, test_incroci_vpx, test_motore, test_parametri_vpx +3 |
| classi_vpx_gd | pezzo_gd | motore_script_gd | – |
| esporta_vpx | script_campi, traduci_editor | ambiente_pro, cuoci_pro, documento_pro, ponte_pro | test_cuoci_pro, test_documento_pro, test_esporta_vpx, test_risorse_pro |
| fisica_vpx | buca_vpx, paletta_vpx, palla_vpx, pezzi_vpx, urti_vpx | carica_vpx, tavolo_vpx | test_animazioni_vpx, test_campi_nativi, test_caso_rimbalzi, test_cottura_fisica, test_elementi_gioco, test_gruppi_vpx, test_incroci_vpx, test_motore, test_parametri_vpx, test_pezzi_esclusivi, test_ponte_script_fisica, test_traduci |
| lettura_cottura | script_tavolo_vpx | esportazione, play2d_fonte_tps, script_tavolo_vpx, tavolo_vpx, trova_pack | – |
| mesh_buca_vpx | – | buca_vpx | – |
| motore_script_gd | classi_vpx_gd, nomi_script, pezzo_gd, tavolo_gd | scheda_script_pro, script_tavolo_vpx | test_classi_gd, test_costanti_gd, test_script_gd_pro |
| nomi_script | – | motore_script_gd, proprieta_pro, script_tavolo_vpx | test_ponte_script_fisica |
| paletta_vpx | urti_vpx | carica_vpx, fisica_vpx | test_angoli_vpx, test_traduci |
| palla_vpx | urti_vpx | fisica_vpx | test_campi_nativi, test_caso_rimbalzi, test_elementi_gioco, test_incroci_vpx, test_parametri_vpx, test_pezzi_esclusivi, test_traduci |
| pezzi_vpx | urti_vpx | carica_vpx, fisica_vpx, tavolo_vpx | test_angoli_vpx |
| pezzo_gd | – | classi_vpx_gd, motore_script_gd, scheda_script_pro | test_metodi_gd |
| ponte_script_fisica | – | script_pro, tavolo_vpx | test_campi_nativi, test_pezzi_esclusivi, test_ponte_script_fisica |
| predefiniti_vpx | – | carica_vpx, dati_motore_pro, editor, traduci_editor | test_parametri_vpx |
| script_campi | traduci_editor | esporta_vpx, tavolo_vpx | test_campi_nativi, test_esporta_vpx, test_pezzi_esclusivi, test_traduci |
| script_tavolo_vpx | barra_caricamento, lettura_cottura, motore_script_gd, nomi_script, suoni_meccanici, tabellone_comandi | lettura_cottura, script_pro, tavolo_vpx | banco_timer, test_campi_nativi, test_classi_gd, test_comandi_cabinato, test_fabbrica_script, test_flasher_vivi, test_gettoni_nuovo, test_luci_script, test_nuovo_gd, test_nuovo_vupiics, test_percorsi_vpx, test_pezzi_esclusivi +7 |
| script_vpx | – | censimento_vpx, importa_cottura, importa_vpx, tavolo_fisico, tavolo_vpx | test_editor, test_mattoncini, test_motore, test_suoni_regole |
| tabellone_comandi | scena, segmenti | script_tavolo_vpx | test_tabellone_comandi |
| tavolo_gd | – | motore_script_gd | – |
| traduci_editor | bersagli_mesh_vpx, binario, curve_editor, incroci, predefiniti_vpx, urti_vpx | dati_motore_pro, editor, esporta_vpx, progetto_editor, script_campi, tavolo_vpx | test_angoli_vpx, test_campi_nativi, test_classi_gd, test_editor, test_elementi_gioco, test_elementi_immagine, test_esporta_vpx, test_gruppi_vpx, test_incroci_vpx, test_parametri_vpx, test_pezzi_esclusivi, test_traduci |
| trova_pack | lettura_cottura | progetto_editor, tavolo_vpx | test_trova_pack |
| urti_vpx | – | buca_vpx, carica_vpx, fisica_vpx, paletta_vpx, palla_vpx, pezzi_vpx, tavolo_vpx, traduci_editor | test_angoli_vpx, test_animazioni_vpx, test_caso_rimbalzi, test_cottura_fisica |

## tavoli/base

| File | Usa | Usato da | Prove |
|---|---|---|---|
| forma_tavolo | file_tavolo, schede | editor, layout_base, progetto_editor | – |
| layout_base | forma_tavolo, luci_tavolo, regole_tavolo | editor, progetto_editor | test_editor, test_gettoni_semplice |
| luci_tavolo | – | file_tavolo, layout_base | – |
| regole_tavolo | conquista, file_tavolo, mattoncini, modalita_battaglie, regia_dati, regole_base, segreti, suoni_regole, tavolo_fisico, testi | file_tavolo, layout_base | test_mattoncini, test_motore |

## tavoli/spazio

| File | Usa | Usato da | Prove |
|---|---|---|---|
| layout_spazio | binario, luci_spazio | luci_spazio, progetto_editor, regole_spazio | – |
| luci_spazio | layout_spazio, regole_base, regole_spazio | layout_spazio | – |
| regole_spazio | layout_spazio, regole_base | luci_spazio | – |
| testi_menu | – | – | – |

