# Audit delle licenze di TPS
*27/12/2026. Documento tecnico, non parere legale. [English](TPS_LICENSE_AUDIT.md). Vedi anche l'[audit di VPX](LICENSE_AUDIT.md), l'[audit dell'editor](EDITOR_LICENSE_AUDIT.it.md) e il [diario della riscrittura](../project/REWRITE_LOG.it.md).*

Abbiamo controllato TPS file per file, confrontandolo con VPX. La regola: un file preso da VPX senza la riga `license:GPLv3+`, e senza una sua licenza libera, non va usato.

**Un errore nostro.** Dal 18 dicembre alcune parti che il nostro audit di VPX aveva escluso sono state copiate in TPS, e anche in questo progetto pubblico. Questa pagina le elenca. Sono ancora qui, mentre le riscriviamo o le togliamo una per una.

## Da riscrivere, sostituire o togliere
| Parte | Dove | File sorgente | Perché | Che cosa facciamo |
|---|---|---|---|---|
| Script comuni | `scripts/core.vbs`, `controller.vbs` | 2 | copiati da VPX, senza riga GPL | **fatto il 27/12/2026, ora sono tutti e due nostri**: riscritte le parti usate dai nostri tavoli: timer, magneti, piatto rotante, pallina prigioniera, lancio a impulso, collegamento delle luci, servizi del cabinato |
| Script per macchine vere | `scripts/*` (gli altri) | 72 | copiati da VPX, senza riga GPL | togliere |
| Costanti ed elenchi dei tipi | `motore_vpx/costanti_vpx.gd`, `tipi_vpx.gd` | 2 | valori copiati da `vpinball.idl`, senza riga GPL | riscrivere partendo dal codice GPL degli elementi |
| Generatore di magneti e campi | `motore_vpx/script_campi.gd`, parte di `traduci_editor.gd` | 2 | codice nostro, ma chiama `core.vbs` e usa una formula presa da lì | riscrivere quella parte partendo dalle misure |
| Numeri dei tipi | `motore_vpx/predefiniti_vpx.gd` | 1 | alcuni valori vengono da un file generato di VPX senza riga GPL | riscrivere quei valori |
| Gestione della spinta | `motore_cpp/vpx_originale/collegamenti/…/NudgeHandler.h` | 1 | 11 righe su 21 uguali a un file VPX senza riga GPL | riscrivere |
| FlexDMD (tabellone) | `plugins/flexdmd` | 73 | 70 file sorgente senza la riga GPL di VPX | sostituire con un tabellone disegnato da Godot |
| B2S (fondale) | `plugins/b2s` | 31 | 18 file sorgente senza riga GPL | sostituire con immagini e luci di Godot |
| PUP, WMP (video, suoni) | `plugins/pup`, `plugins/wmp` | 42 | un file sorgente ciascuno senza riga GPL | togliere, lo fa Godot |
| PinMAME | `plugins/pinmame`, `libpinmame` | 20 | il plugin è GPL, ma VPX dichiara la libreria «3-Clause BSD and old-MAME»; noi avevamo scritto solo BSD | togliere: serve solo alle ROM delle macchine vere |
| Immagini della libreria dei pezzi | `grafica/libreria_pezzi` | 169 | immagini nostre, ma fatte con pezzi di un tavolo di esempio senza licenza scritta | rifarle con modelli nostri |

## Da tenere
| Parte | Perché |
|---|---|
| Fisica di VPX (`motore_cpp/vpx_originale/vpx`, 42 file) | ogni file ha la riga `license:GPLv3+` |
| Editor, grafica e motore di gioco | nostri, GPL-3.0-or-later. Dieci file, i cui commenti citano file VPX senza riga GPL, sono ancora da controllare a mano |
| Valori predefiniti degli elementi | da un file VPX che viene tutto da codice GPLv3+: vedi l'[audit dell'editor](EDITOR_LICENSE_AUDIT.it.md) |
| Suoni, musica, caratteri, icone | CC0, OFL o nostri |
| Motore VBScript (`libwinevbs`) | LGPL, caricato come libreria separata |

## Conseguenza
Senza PinMAME e senza gli script per macchine vere, i tavoli originali che hanno bisogno di una ROM non funzioneranno più in TPS. I tavoli fatti con TPS sì.

## Che cosa non è verificato
- Che i tavoli funzionino senza `core.vbs`: provato solo per il timer nuovo su un banco di prova, non giocando.
- Le librerie esterne dei plugin: ne abbiamo letto solo la licenza dichiarata.
- Quanto del nostro codice sia stato scritto leggendo file senza riga GPL: si vede solo dove lo dicono i commenti.
