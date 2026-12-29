# Magneti, piatti rotanti, pallina prigioniera, impulso
> **Esistono già.** Riscritti da noi il 27/12/2026 («camera bianca») e misurati contro VPX. Prima di scrivere una formula nuova: fermarsi e leggere qui.
## Dove si interviene
| File | Classe | Uso da GDScript |
|---|---|---|
| [tps_magneti.vbs](../scripts/tps_magneti.vbs) | `cvpmMagnet` | `vpx.magnete(Sensore, forza)` |
| [tps_piatto.vbs](../scripts/tps_piatto.vbs) | `cvpmTurntable` | `vpx.piatto(Sensore, velocita)` |
| [tps_prigioniera.vbs](../scripts/tps_prigioniera.vbs) | `cvpmCaptiveBall` | `vpx.prigioniera(Sensore, Muro, Cesta, angolo)` |
| [tps_impulso.vbs](../scripts/tps_impulso.vbs) | `cvpmImpulseP` | `vpx.impulso(Sensore, forza, secondi)` |
| [tps_timer.vbs](../scripts/tps_timer.vbs) | `vpmTimer` | non serve: ci sono i Timer |
| [classi_vpx_gd.gd](../addons/themelooh_pinball_studio/motore_vpx/classi_vpx_gd.gd) | collegamento a GDScript | |
| [script_campi.gd](../addons/themelooh_pinball_studio/motore_vpx/script_campi.gd) | gli stessi pezzi disegnati nella Semplice | |
## Esempio
```gdscript
var bobina
func inizio():
	bobina = vpx.magnete(Bobina, 30)   # Bobina è un Trigger rotondo: il suo raggio è il raggio del magnete
	bobina.MagnetOn = true             # nasce spento
```
Forza sopra 14: tiene la pallina al centro (`GrabCenter` si accende da solo). Fino a 14: la attira soltanto.
## Dipendenze e rischi
- La spinta è una tabella **misurata** dentro `tps_magneti.vbs`: cambiarla cambia tutti i tavoli.
- Il ritmo è di 10 ms, dato dal timer del sensore: per questo il sensore non può avere un altro `_Timer`.
- La fisica vecchia ha un magnete suo (`magnete_k`): non c'entra e non va usato coi tavoli VPX.
## Verifiche
28/12: magnete, piatto e impulso, stessa pallina, 500 passi: **scarto 0,0** fra VBScript e GDScript; acceso contro spento la pallina cambia strada.
## Prove
[test_classi_gd](../tests/test_classi_gd.gd) · [test_campi_nativi](../tests/test_campi_nativi.gd) · [test_pezzi_esclusivi](../tests/test_pezzi_esclusivi.gd)
## Limiti noti
`vpx.prigioniera` da GDScript è scritta ma non ancora provata su un tavolo.
