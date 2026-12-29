# Mappa tecnica di TPS
**Non va letta tutta, e non va letta a ogni sessione.** Serve quando c'è un problema, una modifica o un dubbio: trova la riga, apri **una** scheda, vai ai file.
English entry point: [INDEX_EN](INDEX_EN.md).
*Creata il 28/12/2026. TPS = plugin per Godot 4.7, solo Linux. Motore: codice originale VPX in C++.*

## Ho questo problema
| Problema | Scheda |
|---|---|
| La pallina passa attraverso, si ferma o rimbalza male | [MOTORE_VPX](MOTORE_VPX.md), poi la scheda del pezzo |
| Un pezzo colpito non dà punti | [SCRIPT_DEI_TAVOLI](SCRIPT_DEI_TAVOLI.md) |
| Magnete, piatto, prigioniera o impulso non funzionano | [MAGNETI_E_PIATTI](MAGNETI_E_PIATTI.md) |
| La partita non parte, gettone o tasti | [PALETTE_E_COMANDI](PALETTE_E_COMANDI.md) |
| Nell'editor PRO qualcosa non si vede, non si salva | [EDITOR_PRO](EDITOR_PRO.md) |
| «Gioca» non prepara il tavolo, immagini sbagliate | [COTTURA_PRO](COTTURA_PRO.md) |
| In gioco un pezzo si vede male o davanti alla pallina | [GRAFICA_IN_GIOCO](GRAFICA_IN_GIOCO.md) |
| Va nell'editor ma non nel gioco esportato | [ESPORTAZIONE](ESPORTAZIONE.md) |
| Suono muto o doppio | [AUDIO](AUDIO.md) |
| Gioco lento | [PRESTAZIONI](PRESTAZIONI.md) |
| Posso usare questo file o questo codice? | [LICENZE](LICENZE.md) |

## Aree del progetto
| Area | Scheda | In breve |
|---|---|---|
| Editor | [EDITOR_SEMPLICE](EDITOR_SEMPLICE.md) | pezzi in mm, missioni senza script |
| Editor | [EDITOR_PRO](EDITOR_PRO.md) | tavoli nel formato VPX |
| Motore | [MOTORE_VPX](MOTORE_VPX.md) | fisica approvata, da non toccare |
| Motore | [FISICA_SEMPLICE](FISICA_SEMPLICE.md) | motore vecchio, solo riserva |
| Motore | [SCRIPT_DEI_TAVOLI](SCRIPT_DEI_TAVOLI.md) | VBScript e GDScript |
| Pezzi | [PALETTE_E_COMANDI](PALETTE_E_COMANDI.md) | palette, tasti, gettone |
| Pezzi | [MURI_FIONDE_GOMME](MURI_FIONDE_GOMME.md) | muri, guide, fionde, gomme |
| Pezzi | [RAMPE_E_BINARI](RAMPE_E_BINARI.md) | rampe, fili, incroci |
| Pezzi | [BUMPER_BERSAGLI_SPINNER](BUMPER_BERSAGLI_SPINNER.md) | bumper, bersagli, spinner, cancelli, sensori |
| Pezzi | [BUCHE_E_LANCIATORE](BUCHE_E_LANCIATORE.md) | buche, passaggi, lancio |
| Pezzi | [MAGNETI_E_PIATTI](MAGNETI_E_PIATTI.md) | magneti, piatti, prigioniera, impulso |
| Aspetto | [COTTURA_PRO](COTTURA_PRO.md) | dal 3D alle immagini |
| Aspetto | [GRAFICA_IN_GIOCO](GRAFICA_IN_GIOCO.md) | disegno durante la partita |
| Aspetto | [LUCI](LUCI.md) | luci, flasher, sequenze |
| Aspetto | [MENU_E_TABELLONE](MENU_E_TABELLONE.md) | menu, tabellone, fondale |
| Suono | [AUDIO](AUDIO.md) | suoni, musica, voci |
| Gioco | [REGOLE_E_MISSIONI](REGOLE_E_MISSIONI.md) | partita, punti, missioni |
| Entrata | [IMPORTAZIONE](IMPORTAZIONE.md) | tavoli e cotture VPX |
| Uscita | [ESPORTAZIONE](ESPORTAZIONE.md) | gioco finito |
| Regole | [LICENZE](LICENZE.md) | licenze e provenienza |
| Controllo | [PROVE_E_STRUMENTI](PROVE_E_STRUMENTI.md) | quale prova lanciare |
| Controllo | [PRESTAZIONI](PRESTAZIONI.md) | FPS e memoria |
| Tutte | [DIPENDENZE](DIPENDENZE.md) | chi usa chi, file per file (scritta dal programma: si cerca, non si legge) |

## Come passano i dati
```
PRO (pack VPX) ──► cottura PRO ─┬─ editor2d.json ─► motore VPX ─┐
Cottura VUPIICS ► importazione ─┤                                ├─► gioco ─► esportazione
                                └─ play2d.json ───► grafica 2D ─┤
Semplice (mm) ──► traduci_editor ─────────────────► motore VPX ─┘
Script del tavolo ◄──► motore VPX (eventi e comandi)
```

## Aggiornare la mappa
1. Chi modifica una parte aggiorna **la sua scheda** nello stesso salvataggio: file, rischi, guasti, data.
2. `python3 tools/mappa.py controlla`: zero errori.
3. Una scheda sta sotto le 80 righe. Se cresce, si divide e si aggiunge una riga qui.
4. Si rimanda ai documenti esistenti, non si ricopiano. Niente percorsi del PC, dati personali o nomi di tavoli altrui.
