# Rampe, binari a fili, nastri, incroci, piani
## Dove si interviene
| Passo | File | Funzioni da cui partire |
|---|---|---|
| Semplice → VPX | [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | `rampe()` `nastri()` `trigger_rampe()` `muri_rampe_solide()` |
| Incroci (Semplice) | [incroci.gd](../addons/themelooh_pinball_studio/motore/incroci.gd) | `trova()` `risolvi()` |
| Fisica originale | `motore_cpp/vpx_originale/vpx/parts/ramp_fisica.cpp` | |
| Forma nell'editor PRO | `motore_cpp/editor_vpx/src/geometria_vpx.cpp` | |
| Gravità sulle rampe (importazione) | [fisica_vpx.gd](../addons/themelooh_pinball_studio/editor/fisica_vpx.gd) | |
Tipi VPX: piatta, 1, 2, 3 o 4 fili. Quota di partenza e d'arrivo si danno all'inizio e alla fine.
## Dipendenze e rischi
- Le pareti visibili e quelle d'urto sono valori **separati**: una parete che si vede può non fermare la pallina.
- In un incrocio servono almeno 50 unità (una pallina) fra sotto e sopra, spessori compresi.
- L'imbocco deve partire dal piano e il punto d'arrivo deve lasciare cadere la pallina su qualcosa.
- Il percorso di una rampa in VPX può invertire inizio e fine: controllare le quote dopo ogni modifica.
## Come si prova una rampa
Tiro a velocità crescente dall'imbocco, tiro con la paletta vera, ritorno a metà salita, 50 palline sull'incrocio. Che la pallina entri con un tiro diritto non basta: può non essere raggiungibile dalle palette.
## Prove
[test_incroci_vpx](../tests/test_incroci_vpx.gd) · [test_geometria_vpx](../tests/test_geometria_vpx.gd) · [test_traduci](../tests/test_traduci.gd) · [prova_rampa.gd](../tools/prova_rampa.gd) · [prova_percorso_rampa.gd](../tools/prova_percorso_rampa.gd) · [controlla_rampe.gd](../tools/controlla_rampe.gd)
## Limiti noti
Gli «innesti» fra rampe della Semplice non sono nativi in VPX. Sensori messi sopra le rampe: non verificati nella PRO.
