# Buche, passaggi nascosti, scarico, lanciatore, prigioni
## Dove si interviene
| Passo | File | Funzioni da cui partire |
|---|---|---|
| Semplice → VPX | [traduci_editor.gd](../addons/themelooh_pinball_studio/motore_vpx/traduci_editor.gd) | `buche()` `kickback()` `lanciatore()` |
| Passaggi della Semplice in gioco | [tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore/tavolo_vpx.gd) | `_entra_passaggio_vpx()` `_esci_passaggio_vpx()` |
| Buca da script | [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | `_azione_kicker()` `_buca_crea()` `_buca_calcia()` |
| Molla da script | [script_tavolo_vpx.gd](../addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd) | `_azione_molla()` |
| Fisica della buca | `motore_cpp/vpx_originale/vpx/parts/kicker_fisica.cpp` | |
| Fisica della molla | `motore_cpp/vpx_originale/vpx/physics/hitplunger.cpp` | |
Una buca VPX è un `kicker`. Un **passaggio nascosto** si fa con due: nel primo `_Hit` → `DestroyBall`, dal secondo `CreateBall` e `Kick(angolo, forza)`.
## Dipendenze e rischi
- `Kick`: 0° è verso l'alto del tavolo, 180° verso il giocatore.
- Dopo `CreateBall` e `Kick` mettere `Enabled = false`, altrimenti la buca riprende la pallina.
- Una buca senza script tiene la pallina per sempre: non è un difetto della fisica.
- Due palline nello stesso passaggio: tenere una coda, una uscita per scatto del timer.
- Le palline create dallo script vanno contate dallo script, comprese quelle prigioniere (non in gioco).
## Prove
[test_motore](../tests/test_motore.gd) (passaggi) · [test_ponte_script_fisica](../tests/test_ponte_script_fisica.gd) · prova_scarico.gd · [caccia_corsia.gd](../tools/caccia_corsia.gd)
## Limiti noti
Forza alzata della molla con gamepad analogico non provata.
