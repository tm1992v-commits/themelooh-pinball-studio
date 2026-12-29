# Cottura PRO: dal tavolo 3D alle immagini 2D
Fotografa il tavolo dall'alto e scrive una cartella: `fondo.png`, `sopra.png`, `atlas.png`, `distanza.bin`, `play2d.json` (grafica), `editor2d.json` (fisica), `pacchetto.json` (impronte).
## Dove si interviene
| File | A cosa serve | Funzioni da cui partire |
|---|---|---|
| [cuoci_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/cuoci_pro.gd) | tutto il giro | `cuoci()` `_fotografa_mobili()` `_mappa_plastiche()` |
| [fotografo_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/fotografo_pro.gd) | scena 3D nascosta e scatti | `prepara()` `scatta()` |
| [materiali_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/materiali_pro.gd) | materiali VPX in Godot | |
| [luci_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/luci_pro.gd) | due immagini per ogni lampada | `fotografa()` `descrivi()` |
| [mobili_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/mobili_pro.gd) | pose dei pezzi che si muovono | `pose()` `impacchetta()` |
| [mesh_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/mesh_pro.gd) | modelli 3D, GLB e OBJ | `leggi()` `da_obj()` |
| [script_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/script_pro.gd) | fa girare l'avvio dello script prima della foto | `avvia()` |
| [decal_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/decal_pro.gd) | decalcomanie: testo o immagine su un piano | `fai()` `scrivi()` |
| [camera_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/camera_pro.gd) | vista dall'alto | |
| [dati_motore_pro.gd](../addons/themelooh_pinball_studio/cottura_pro/dati_motore_pro.gd) | la parte di fisica | `costruisci()` |
| [pacchetto_cottura.gd](../addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd) | manifesto e controllo d'integrità | |
## Dipendenze e rischi
- `play2d.json` lo legge [GRAFICA_IN_GIOCO](GRAFICA_IN_GIOCO.md); `editor2d.json` lo legge [MOTORE_VPX](MOTORE_VPX.md): cambiare il formato vuol dire cambiare tutti e due i lati.
- Niente si scrive nella cartella dopo il manifesto.
- Vuole una finestra e la scheda grafica.
## Decisioni
Il 3D serve solo per cuocere: nel gioco non entra mai.
## Prove
[test_decal_pro](../tests/test_decal_pro.gd) · [test_cuoci_pro](../tests/test_cuoci_pro.gd) · [test_fotografo_pro](../tests/test_fotografo_pro.gd) · [test_luci_pro](../tests/test_luci_pro.gd) · [test_mobili_pro](../tests/test_mobili_pro.gd) · test_mesh_pro · [test_camera_pro](../tests/test_camera_pro.gd) · [test_script_pro](../tests/test_script_pro.gd) · [test_pacchetto](../tests/test_pacchetto.gd) · test_cuoci_tavoli_veri
## Limiti noti
Testo (`textbox`) e rullo (`dispreel`) non si fotografano: in VPX stanno solo nel fondale, e la preparazione lo avvisa. Flasher e sequenze di luci non si fotografano perché sono «vivi» nel gioco. Una classe nuova (`class_name`) si vede solo dopo che l'editor ha riaperto il progetto (o `--import`): se no «not declared in the current scope». La prima preparazione di un tavolo dura decine di secondi. L'opacità animata dallo script sulle primitive e la tabella dei colori del tavolo (`image_color_grade`) non si vedono.
