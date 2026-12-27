# Audit delle licenze dell'editor dei tavoli
*27/12/2026. Documento tecnico, non parere legale. [English](EDITOR_LICENSE_AUDIT.md). Una riga per file: [EDITOR_LICENSE_AUDIT.csv](EDITOR_LICENSE_AUDIT.csv). Vedi anche l'[audit di VPX](LICENSE_AUDIT.md) e l'[audit di TPS](TPS_LICENSE_AUDIT.it.md).*

Vogliamo che TPS abbia tutti gli strumenti per costruire un tavolo completo, fatti solo di codice e risorse che si possono distribuire liberamente, anche a fini commerciali. Questo audit dice che cosa si può tenere, che cosa va riscritto e che cosa va sostituito. Durante l'audit nessun codice è stato cambiato.

## Risultato
| | A si tiene | B si tiene con condizioni | C da riscrivere | D da sostituire | E da verificare | Totale |
|---|---|---|---|---|---|---|
| Codice dell'editor VPX da importare | 273 | 20 | 14 | 61 | 56 | 424 |
| File di TPS in questo progetto | 238 | 8 | 8 | 241 | 10 | 505 |

Il codice che definisce tutti i 21 tipi di elemento del tavolo è libero (GPLv3+), e così la fisica, la geometria e i modelli 3D in forma di codice. I problemi stanno intorno: collezioni, motore degli script, icone, texture e pannelli delle proprietà.

## Classi
- **A**: GPLv3+, la stessa licenza di TPS, oppure CC0. Si conservano le note e si dà il sorgente.
- **B**: si può usare; va aggiunta una nota, un testo di licenza o l'origine.
- **C**: non abbiamo il diritto di usarlo (vecchia licenza VPX, che vieta l'uso commerciale) e la funzione ci serve: si riscrive.
- **D**: si sostituisce con un'alternativa libera, o si toglie.
- **E**: origine o licenza non certa. **Non si usa finché non è chiaro.**

**Uso commerciale:** la GPLv3 permette di vendere, ma chi riceve il programma deve ricevere anche il sorgente con la stessa licenza.

## Editor VPX, parte per parte
### Elementi del tavolo
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Primitiva 3D | 2 | – | – | – | 2 | 4 |
| Pallina | 3 | – | – | 2 | 2 | 7 |
| Bumper | 6 | – | – | 3 | 2 | 11 |
| Decalcomania | 2 | – | – | – | 2 | 4 |
| Rullo punteggio | 2 | – | – | – | 2 | 4 |
| Flasher | 2 | – | – | – | 2 | 4 |
| Paletta | 3 | – | – | – | 2 | 5 |
| Cancelletto | 7 | – | – | 5 | 2 | 14 |
| Buca / kicker | 9 | – | – | 7 | 2 | 18 |
| Luce | 4 | – | – | – | 2 | 6 |
| Sequenza di luci | 2 | – | – | – | 2 | 4 |
| Gruppo di pezzi | 2 | – | – | – | 2 | 4 |
| Lanciatore | 2 | – | – | – | 2 | 4 |
| Rampa e binari | 2 | – | – | – | 2 | 4 |
| Gomma | 2 | – | – | – | 2 | 4 |
| Spinner | 4 | – | – | – | 2 | 6 |
| Bersaglio | 11 | – | – | 9 | 2 | 22 |
| Testo | 2 | – | – | – | 2 | 4 |
| Timer | 2 | – | – | – | 2 | 4 |
| Sensore / trigger | 7 | – | – | 3 | 2 | 12 |
| Muro / fionda | 2 | – | – | – | 2 | 4 |

### Strumenti dell'editor
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Collezioni | – | – | 2 | – | – | 2 |
| Modifica delle forme (curve, archi, smussi, origine) | 22 | – | – | – | – | 22 |
| Icone Lucide | – | 2 | – | – | – | 2 |
| Finestre, viste, selezione, copia e incolla | 43 | – | – | – | 2 | 45 |
| Dati di immagini e suoni | 2 | – | – | – | – | 2 |
| Materiali | 1 | – | – | – | – | 1 |
| Libreria dei pezzi | 2 | – | – | – | – | 2 |
| Pannelli delle proprietà (parte comune) | 2 | – | – | – | 6 | 8 |
| Editor degli script | 6 | – | – | – | – | 6 |
| Suoni | 2 | – | – | – | – | 2 |
| Tavolo | 2 | – | – | – | – | 2 |

### Motore e codice comune
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Servizi di base | 42 | – | – | – | – | 42 |
| Geometria e matematica | 16 | – | – | – | – | 16 |
| Fisica e collisioni | 22 | – | – | – | – | 22 |
| Proprietà e valori predefiniti | 4 | 1 | – | – | – | 5 |
| Motore degli script | 4 | – | 9 | – | – | 13 |
| Utilità | 25 | – | 1 | – | 2 | 28 |

### Meccanismi degli script
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Servizi del cabinato | – | – | 1 | – | – | 1 |
| Magneti, piatto rotante, timer, pallina prigioniera | – | – | 1 | – | – | 1 |

### Risorse grafiche
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Texture predefinite | – | – | – | 11 | – | 11 |
| Icone dei pezzi | – | – | – | 21 | – | 21 |

### Librerie esterne
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Dear ImGui | – | 1 | – | – | – | 1 |
| Droid Sans | – | 1 | – | – | – | 1 |
| Forsyth (M. Storsjo) | – | 1 | – | – | – | 1 |
| FreeImage | – | 1 | – | – | – | 1 |
| ImGuiColorTextEdit (J. A. Goossens) | – | 1 | – | – | – | 1 |
| ImGuizmo | – | 1 | – | – | – | 1 |
| ImPlot | – | 1 | – | – | – | 1 |
| JetBrains Mono | – | 1 | – | – | – | 1 |
| POLE | – | 1 | – | – | – | 1 |
| Progressive mesh | – | – | – | – | 1 | 1 |
| Editor degli script | – | – | – | – | 3 | 3 |
| ThreadPool | – | 1 | – | – | – | 1 |
| imgui_markdown | – | 1 | – | – | – | 1 |
| miniz | – | 1 | – | – | – | 1 |
| nlohmann json | – | 1 | – | – | – | 1 |
| tinygltf | – | 1 | – | – | – | 1 |
| tinyxml2 | – | 1 | – | – | – | 1 |
| unordered_dense | – | 1 | – | – | – | 1 |
| xxHash | – | 1 | – | – | – | 1 |

## Che cosa richiede lavoro
| Che cosa | File | Classe | Perché | Che cosa fare |
|---|---|---|---|---|
| Collezioni (gruppi di pezzi) | `src/parts/Collection.*` | C | separate a febbraio 2026 da `ui/codeview`, senza riga GPL: il 90-98% delle righe viene da lì | riscrivere: un nome e un elenco di pezzi |
| Motore degli script | `src/core/Scriptable.*`, `ScriptInterpreter.*` | C | stessa origine, 45-100% delle righe | riscrivere; TPS ha già un suo codice per gli script, da controllare (classe E più sotto) |
| Elenco delle funzioni per gli script | `src/core/vpinball.idl`, `src/core/generated/*` | C | nessuna riga GPL; i file generati vengono da lì | scrivere un elenco nostro dal codice GPL degli elementi |
| Piccoli aiuti | `src/utils/eventproxy.h` | C | file vecchio senza riga GPL | riscrivere (113 righe) |
| Piccoli aiuti | `src/utils/hash.h` | A | VPX ha aggiunto la riga GPLv3+ il 30/11/2026 ([modifica](https://github.com/vpinball/vpinball/commit/0c707860adc7f2cd4efed0244fa0711ad443addb)); prima era in classe C | si tiene, usando la versione con la riga |
| Magneti, piatto rotante, timer, pallina prigioniera | `src/scripts/core.vbs`, `controller.vbs` | C | nessuna riga GPL | riscrittura in corso: vedi il [diario](../project/REWRITE_LOG.it.md) |
| Pannelli delle proprietà | `src/ui/live/editor/parts/*`, `PropertyPane.*`, `EditorTheme.h`, `ImGuiHelpers.h` | E | vedi la sezione seguente | chiedere al gruppo VPX la riga mancante, o riscrivere |
| Colori dello script | `textedit/VbsLex.h`, `TextEditorVbs.h`, `TextEditorLanguages.h` | E | aggiunti da VPX dentro una libreria MIT, senza indicazione | chiedere, o riscrivere |
| Riduzione dei modelli 3D | `progmesh*` | E | solo uno dei suoi file ha una frase di permesso | lo può sostituire meshoptimizer (MIT) |
| Vecchio lettore di immagini | `src/utils/lzwreader.*` | E | permesso del 1987, modifiche VPX successive senza indicazione | usare un lettore di immagini comune |
| Icone dei pezzi | `src/assets/editor/*.png` | D | disegnate a novembre 2026, nessuna licenza scritta | TPS disegna le sue icone col codice; oppure Lucide (ISC) |
| Texture predefinite | `Bumper*.webp`, `Kicker*.webp`, `BallEnv.exr`, `EnvMap.webp` | D | nessuna licenza scritta | farle noi |
| Modelli 3D `.obj` | `src/meshes/*.obj` | D | nessuna licenza scritta | non servono: i modelli `.h` nella stessa cartella sono GPLv3+ |

## Il caso aperto: i pannelli delle proprietà
Questi file non hanno la riga di licenza. Che cosa sappiamo:
- Sono nati tra il 16 dicembre 2025 e novembre 2026, scritti da Vincent Bousquet, del gruppo VPX.
- Li abbiamo confrontati, alla nascita, con il codice più vecchio dell'interfaccia di VPX. Il testo è quasi tutto nuovo: coincide con file GPLv3+ lo 0-15% delle righe, il 28% per la base comune e il 74% per il pannello delle luci. La base comune riprende anche righe dei primi pannelli. Con il vecchio file senza riga GPL coincide al massimo una riga generica per file.
- La nota di licenza di VPX dice che tutti i contributi nuovi sono considerati automaticamente GPLv3+. La stessa nota dice però che i file senza riga restano, per ora, sotto la vecchia licenza.

Le due frasi non vanno d'accordo, quindi non chiamiamo liberi questi file. Una riga aggiunta dal gruppo VPX risolverebbe tutto.

## Una correzione alla nostra regola precedente
`src/core/Settings_properties.inl` (valori predefiniti di ogni elemento) era tra i file esclusi perché gli manca la riga. Alla nascita, tutte le sue 1394 righe venivano da `src/core/Settings.h`, che è GPLv3+. Ora è in classe B: si può usare, scrivendone l'origine.

## TPS oggi
| Componente | A | B | C | D | E | File |
|---|---|---|---|---|---|---|
| Caratteri | – | 2 | – | – | – | 2 |
| Codice nativo | 62 | 1 | 1 | – | – | 64 |
| Immagini della libreria dei pezzi | – | – | – | 169 | – | 169 |
| Script comuni usati | – | – | 2 | – | – | 2 |
| Script per macchine vere | – | – | – | 72 | – | 72 |
| Suoni | 8 | – | – | – | – | 8 |
| Collegamento con la fisica VPX | 12 | – | 5 | – | 4 | 21 |
| Editor TPS | 34 | 1 | – | – | 4 | 39 |
| Motore di gioco TPS | 28 | – | – | – | 2 | 30 |
| Grafica TPS | 35 | 3 | – | – | – | 38 |
| Icone TPS | 6 | – | – | – | – | 6 |
| Interfaccia TPS | 4 | 1 | – | – | – | 5 |
| Tavoli di TPS | 4 | – | – | – | – | 4 |
| Fisica VPX compilata in TPS | 45 | – | – | – | – | 45 |

Le parti per macchine vere, tabellone e fondale non servono per costruire tavoli: sono nell'[audit di TPS](TPS_LICENSE_AUDIT.it.md).

## Per tipo di codice
| Tipo | Situazione |
|---|---|
| Sorgente dell'editor | quasi tutto A; pannelli delle proprietà E; collezioni C |
| Comportamento degli oggetti | A |
| Geometrie, collisioni, fisica | A |
| Importazione ed esportazione | codice dei file dei tavoli A, libreria POLE B. Il documento VPX che descrive il formato non ha licenza: usiamo solo i fatti |
| Librerie esterne | B, tranne quelle della tabella sopra |
| Risorse grafiche | D, tranne icone Lucide e caratteri (B) |

## Come abbiamo controllato
1. Licenza e copyright letti dentro ogni file, non solo nella licenza generale.
2. Prima e ultima modifica, e autore, dalla storia del progetto ufficiale di VPX.
3. Per i file senza riga di licenza: confronto riga per riga con i file da cui sono nati.
4. Modelli 3D: vertici di ogni `.obj` confrontati con la versione GPL `.h`.

## Che cosa non è verificato
- Ci fidiamo della riga di licenza scritta dal gruppo VPX nei suoi file; non abbiamo contattato i singoli autori.
- La prima modifica trovata è quella nella posizione attuale: i file spostati in passato possono essere più vecchi.
- Le licenze delle librerie vengono dai loro file e dall'elenco di VPX; non abbiamo controllato le librerie usate da quelle librerie.
- Non abbiamo compilato l'editor senza i file C, D ed E.
- Le note di copyright le elenca un programma che legge l'inizio dei file: una nota a metà file può sfuggire.
