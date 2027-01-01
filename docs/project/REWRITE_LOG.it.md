# Diario della riscrittura: sostituire il codice che non possiamo rendere libero

*Versione inglese: [REWRITE_LOG.md](REWRITE_LOG.md). Aggiornato il 29 dicembre 2026. È un registro tecnico, non un parere legale.*

## Perché esiste
TPS deriva da Visual Pinball X (VPX). La fisica viene da lì, con licenza GPL. Insieme a quel codice sono arrivati anche file di altri autori senza
una licenza chiara, o con una licenza non libera. **Alcuni di quei file sono ancora in questo progetto.** Li stiamo togliendo uno alla volta.
Il merito dei file originali resta ai loro autori.

## Regole
1. Una parte si toglie del tutto, non si spegne soltanto. Se a TPS serve, se ne scrive una nuova da zero.
2. **Camera bianca.** Una parte descrive che cosa fa il vecchio pezzo, facendolo girare e misurandolo; questa parte può anche leggere il vecchio codice. L'altra scrive il codice nuovo e non riceve quello vecchio.
3. Gli script dei tavoli devono funzionare senza modifiche, quindi i nomi che chiamano restano uguali. Tutto il resto è nostro.
4. Una parte è finita solo dopo: stessi risultati della vecchia in prove conosciute e nascoste, confronto dei due codici, controllo indipendente e
   prova su un tavolo vero, uno accanto all'altro.
5. Si scrive tutto qui, compresi errori e versioni scartate.

## Come funziona la camera bianca
- **Ambiente isolato.** Il modello che scrive il codice (DeepSeek) lavora in uno spazio chiuso dove i vecchi file non esistono: né nel progetto, né nei backup, né nei registri dei lavori precedenti. Ha l'ordine di non cercarli
  in rete e di non ripeterli a memoria; è un ordine, l'ambiente non blocca la rete.
- **Solo descrizioni.** Riceve regole d'uso e tempi misurati, mai il vecchio codice. Per la versione 4 del timer ha ricevuto anche l'organizzazione da usare, scelta da noi diversa dalla vecchia, e la regola dei tempi dichiarata più sotto.
- **Prove nascoste.** Chi scrive vede una parte delle prove. Le altre restano da parte e si lanciano solo dopo la consegna.
- **Controlli a ogni consegna.** Prima il comportamento, che deve essere uguale; poi il confronto dei due codici, anche ignorando tutti i nomi, per scoprire una copia mascherata.
- **Controllo indipendente** di un altro verificatore, che cerca somiglianze e differenze di comportamento.
- **Registri.** Si conservano istruzioni, registri completi con le impronte, versioni scartate e risultati delle prove.

## Chi fa che cosa
Il responsabile del progetto decide e prova. Il codice è scritto con strumenti di intelligenza artificiale: un modello (Claude) descrive il
comportamento e controlla il risultato, un altro (DeepSeek) scrive il codice nuovo in un ambiente isolato dove i vecchi file non esistono.

## Avanzamento
| Data | File da togliere | Che cosa è cambiato |
|---|---|---|
| 27/12/2026 | 457 | partenza di questo progetto pubblico, dopo un esame file per file |
| 27/12/2026 | 371 | `core.vbs` sostituito dal nostro codice; tolti gli script di macchine e PinMAME |
| 28/12/2026 | 0 | `controller.vbs`, tabellone e scossa sostituiti dal nostro codice; tolti FlexDMD, B2S, PUP, WMP e tutti gli altri plugin |

Il numero viene da un controllo automatico. Comprende anche file da cui non vogliamo dipendere e plugin interi che toglieremo, non solo file con problemi di licenza. Deve arrivare a 0.

## Parte 1.1: timer comune (in uso)
| Versione | Esito | Motivo |
|---|---|---|
| 1 | scartata | superava la prova conosciuta, non 3 prove nascoste: la nostra descrizione era incompleta |
| 2 | scartata | comportamento uguale in 10 prove su 10 e giudicata «diversa, non una traduzione» dal controllore, ma due nostre istruzioni dicevano come lavorava il vecchio codice, non solo che cosa faceva |
| 3 | scartata | 7 prove su 17; anche l'organizzazione era troppo vicina alla vecchia |
| 4 | **supera il banco** | 18 prove su 18 con gli stessi risultati; organizzazione scelta da noi diversa dalla vecchia (eventi in una lista collegata) |

Confronto dei codici della versione 4, ignorando tutti i nomi: 0,12 su una scala dove 1 è identico; un nostro script qualunque dà 0,06. Le sole righe in comune sono parole di base del linguaggio, e i soli nomi in comune sono quelli
che gli script dei tavoli devono chiamare e parole di base del linguaggio.

**Somiglianza dichiarata:** la regola dei tempi per gli impulsi ripetuti sullo stesso interruttore dà gli stessi ritardi del vecchio timer, e l'abbiamo indicata noi in modo esplicito a chi scriveva. Il controllo indipendente della versione 4 l'ha
giudicata «diversa», con questa sola regola ripresa dalla vecchia. Ha trovato anche quattro differenze in casi limite: una richiesta fatta mentre un interruttore si spegne, o con la fila piena, può superare i limiti di 5 e 50;
«31» scritto come testo e 31 come numero ora sono lo stesso interruttore; un ritardo che non è un numero dà errore più tardi. Non abbiamo trovato questi casi negli script dei tavoli in cui abbiamo cercato.

## Parti da 1.2 a 1.6: il resto di `core.vbs` (in uso dal 27 dicembre 2026)
| Parte | Banco contro il vecchio file | Somiglianza della forma (1 = identico) |
|---|---|---|
| Magneti | 5 banchi; 2 righe su 405 diverse di 0,03 unità | 0,08 |
| Piatto rotante | 4 banchi, 2.800 righe, nessuna differenza | 0,13 |
| Magneti e piatto insieme | 4 banchi, 2.656 righe, nessuna differenza | – |
| Pallina prigioniera | 7 banchi, 878 righe, nessuna differenza | 0,19 |
| Lancio a impulso | 5 banchi, 498 righe, 1 diversa (arrotondamento, con un tempo di carica che nessun nostro tavolo usa) | 0,10 |
| Collegamento luci | 2 banchi, 19 righe, nessuna differenza | 0,16 |

Una versione dei magneti è stata scartata perché la nostra descrizione era sbagliata: nella vecchia libreria tutti i pezzi hanno un ritmo unico. Un controllo
successivo ha trovato il piatto a metà velocità insieme a un lanciatore; è stato corretto e ora c'è un banco apposta.

**Tavoli veri.** I nostri cinque tavoli partono e girano coi soli file nuovi, senza errori di script. L'autore ne ha giocati due (uno col piatto, uno coi
magneti) e li ha trovati uguali. Gli altri tre sono stati confrontati dal computer: 40 tiri su una pallina prigioniera (38 identici, 2 diversi di 0,1 su circa 80),
196 tiri su due magneti, e le stesse 20 luci collegate. **Questi tre non li ha ancora giocati nessuno a mano.**

**Somiglianze dichiarate** (numeri e regole che decidono come si gioca, tenuti apposta):
- magneti: la nostra tabella di punti è un campionamento della vecchia curva; stessa perdita dell'1,5% a battito, stesse soglie (1, 14 e 20);
- piatto: stessa regola di trascinamento (velocità × distanza / 8000) e stessi valori predefiniti;
- lanciatore: stessa regola del tiro automatico e stesso mezzo battito a caso; nove righe che ricordano i nomi dei suoni hanno la stessa forma;
- pallina prigioniera: scritta con gli angoli, ma il risultato è matematicamente lo stesso.

**Differenze note:** i valori scritti prima della chiamata `Init…` di magnete, piatto o lanciatore si perdono; le raccolte di VPX non sono accettate come
sensori (gli array sì); mancano `Solenoid` e `Range`. Nessun nostro tavolo ne ha bisogno. Un controllore indipendente ha letto vecchio e nuovo codice affiancati: nessuna copia.

Il banco si lancia con `tests/prova_meccanismi.sh`.

## Parte 2: avvio, fondale e suoni meccanici (27 dicembre 2026)
Il `scripts/controller.vbs` di altri non c'è più. Il nostro ha solo ciò che i nostri tavoli chiamano. Misurato da fuori con 4 banchi (288 righe): 0 differenze.
La prima versione ne sbagliava uno (fondale che non si può creare), corretta. Somiglianza di forma 0,19: in comune costanti, nomi pubblici e le tre righe che aprono il fondale.
Cinque tavoli a confronto, 3.359 suoni: stessi nomi, volumi, posizioni e tono. In tre tavoli il banco non fa suonare le palette dallo script: quel caso è
coperto solo dalla prova a tabella. **Non ancora ascoltato da una persona né riletto da un revisore indipendente.** Dettagli nella versione inglese.

## Parte 3: tabellone (28 dicembre 2026)
Scena, caratteri, comandi e disegno dei punti sono nostri e sostituiscono il plugin FlexDMD. I nomi chiamati dagli script restano.
**Differenze note:** caratteri nostri; altezza piccola sempre di 7 punti; punte delle barrette; cornice di 1 punto sui tabelloni 1×32;
mancano `Alignment` e `AutoPack`; niente luci del fondale B2S; un limite nel riuso di `NewImage("")`; sfondo più uniforme.
**Somiglianza dichiarata:** 43 dei nostri 94 caratteri di 3×5 punti hanno la stessa forma del vecchio carattere piccolo. Un controllore indipendente ha confrontato vecchio e nuovo codice: nessuna riga copiata trovata.

## Parte 4: valori, nomi e scossa (28 dicembre 2026)
- I valori predefiniti ora vengono dal file che VPX stesso scrive convertendo pezzi vuoti: 211 nomi su 211, 209 valori identici, 2 diversi oltre la settima cifra.
- Nomi, numeri e tipi degli script: scritti con regole, non con un elenco copiato. **Dichiarato:** la nostra prima versione li aveva letti da un file di VPX senza licenza chiara.
- Scossa: riscritta; la pallina arriva negli stessi punti fino all'ultima cifra. **Dichiarato:** le sei funzioni chiamate dal motore hanno gli stessi nomi e lo stesso ordine.

## Parte 5: che cosa contiene un gioco esportato (28 dicembre 2026)
Prima un gioco si portava dietro tutta la cartella dell'editor. Ora nasce in una cartella vuota da un elenco calcolato, e l'esportazione si ferma se un file manca o non è previsto.
| Tavolo | Prima | Ora |
|---|---|---|
| Tavolo 1 | 425 MB | 360 MB |
| Tavolo 2 | 338 MB | 183 MB |
| Tavolo 3 | 313 MB | 234 MB |
| Tavolo 4 | 298 MB | 192 MB |
| Tavolo 5 | 275 MB | 188 MB |

I cinque giochi partono senza errori negli script e nelle foto salvate dal gioco sono uguali a prima. **Non ancora giocati a mano.**

## Parte 6: collaudo della modalità PRO (28-29 dicembre 2026)
Abbiamo costruito con la PRO un tavolo intero, «La Fabbrica dei Temporali» (130 pezzi, script in GDScript), e tre tavoli banco con le varianti dei pezzi. Scopo: trovare i difetti dell'editor, non pubblicare i tavoli. Il **motore fisico C++ di VPX non è stato toccato**: sono cambiati solo file GDScript attorno.

**Novità**
- **Script in GDScript** accanto al VBScript. `vpx.magnete`, `vpx.piatto`, `vpx.impulso` e `vpx.prigioniera` chiamano i meccanismi già riscritti nella parte 1: nessuna fisica nuova (`motore_vpx/classi_vpx_gd.gd`, interruttore `classi_vpx_gd` in `gioco.cfg`). Stessa pallina, 500 passi: scarto 0,0 fra i due linguaggi.
- **Gettone e START** in Semplice e in PRO.
- **Editor PRO:** Controlla con «Sistema tu» (F7), vista Collisioni, scheda Licenze, menu del gioco, decalcomanie, importazione di modelli OBJ e GLB, consegna del progetto Godot. Il gioco esportato contiene crediti, registro delle risorse e testi delle licenze.
- **Mappa tecnica** per chi lavora al codice: `MAPPA/INDICE.md` (in inglese `MAPPA/INDEX_EN.md`), controllata da `tools/mappa.py`.

**Difetti corretti che toccano il gioco**
| Che cosa succedeva | Che cosa fa ora | Dove |
|---|---|---|
| Pavimento infinito sempre acceso: niente sottopassaggi | si spegne se il tavolo ha un suo `playfield_mesh` toccabile e il modello c'è davvero | `ha_piano_proprio`, `dati_motore_pro.gd` |
| La pallina sotto il piano veniva tolta | limite più basso quando il tavolo ha un piano suo | `quota_persa`, `tavolo_vpx.gd` |
| La pallina posata nell'editor non c'era nel gioco | nasce all'inizio, come in `ball.cpp` | `posa_palline`, `script_tavolo_vpx.gd` |
| Il fondo delle buche non si vedeva | si fotografa sopra il piano | `buca_sopra`, `cuoci_pro.gd` |
| Una luce accesa nell'editor nasceva spenta | parte con lo stato dell'editor, poi comanda lo script; per tornare a prima `--luci_nascono_spente` | `regia_luci_2d.gd` |
| Elenchi sbagliati per sensori e bersagli; difficoltà oltre 1 | elenchi e limiti giusti | `proprieta_pro.gd` |
| In GDScript mancavano costanti e cinque metodi | aggiunti | `motore_script_gd.gd`, `pezzo_gd.gd` |

**Dichiarato:** la prima correzione del pavimento guardava solo il nome del pezzo. Con un pack senza il file del modello tutte le palline cadevano. Lo ha fatto scoprire un controllo indipendente, la stessa notte; ora due tavoli già fatti tengono 20 palline su 20. **Lezione:** una correzione che cambia la fisica si prova subito anche sui tavoli vecchi.

**Prove:** 488 controlli su meccanismi, ponte e script, 0 falliti. Gioco esportato: 559 FPS medi sul PC, 154 su un mini PC (i3-6100U), 0 errori, partita automatica di circa 10 secondi.
**Non provato:** suoni ascoltati, partite intere giocate da una persona, gamepad vero, tavolo riaperto in VUPIICS. I tavoli già fatti, se ripreparati, possono cambiare nelle luci iniziali e nel fondo delle buche.
**In questo repository «Nuovo» parte da un nostro tavolo piccolo:** il tavolo d'esempio di VPX, usato nelle prove sul PC, qui non c'è.

## Parte 7: velocità sul mini PC, classifiche, browser (29 dicembre 2026)
**Perché:** i nostri cinque tavoli andavano piano su un mini PC (i3-6100U, HD 520, schermo 600x1024). Abbiamo cercato correzioni generali, non una per tavolo.
**Non toccato:** il codice della fisica di VPX. Sono cambiati il nostro ponte fra lo script del tavolo e il motore (`motore_cpp/src/`) e il nostro disegno.

| Modifica | Come si spegne |
|---|---|
| Alle domande che lo script ripete ogni millisecondo (ora, luci, bersagli abbassati, raccolte, tabellone) risponde il C++ | `script_consenti_veloci(false)` |
| I quadri vicini con la stessa immagine si disegnano insieme | `usa_lotti(false)` |
| I bagliori si disegnano solo dove sono accesi (in un tavolo il 92% della superficie sommata era nero) | `--senza_accesi` |

**FPS medi durante la partita, prima e dopo** (gettone, START, giocatore automatico; circa 30 secondi per tavolo, un giro solo):

| Tavolo | Prima | Dopo |
|---|---|---|
| Tavolo 1 | 58 | 70 |
| Tavolo 2 | 39 | 57 |
| Tavolo 3 | 36 | 56 |
| Tavolo 4 | 52 | 86 |
| Tavolo 5 | 21 | 39 |

Il tavolo 5 resta sotto i 60: il tempo va nelle regole scritte nel suo script.
**Controllo:** partite di 45 secondi, 2700 passi, prima e dopo: palline, suoni, memoria dello script e timer uguali riga per riga su tutti e cinque i tavoli. Uno script sceglie i numeri a caso con l'orologio: per quel tavolo la prova fissa il caso.
**Dichiarato:** le prime misure e i primi confronti erano fatti col tavolo in attesa del gettone, non in partita. Ce ne siamo accorti la notte stessa e li abbiamo rifatti tutti. I numeri qui sopra sono quelli nuovi.

**Altre novità:** classifica senza rete per ogni tavolo (11 posti) e un solo codice per Linux e browser. La versione per il browser serve solo a provare i tavoli: 45-60 FPS sul nostro portatile, meno sul mini PC, non ancora misurata su un telefono.
**Non provato:** partite intere giocate da una persona dopo queste modifiche.

## Parte 8: multiball più veloce, con VUPIICS come modello (1 gennaio 2027)
Con molte palline i tavoli rallentavano sul mini PC (i3-6100U, 2 core). Il motore fisico di VPX pesa poco: il tempo andava negli scambi fra script, fisica e
disegno scritti in GDScript, che VUPIICS non ha. **Il motore C++ di VPX non è stato toccato.** Ogni modifica vale per tutti i tavoli 2D riesportati e si può spegnere.

| Modifica | Per spegnerla |
|---|---|
| I millisecondi di gioco (timer dello script e fisica) girano nel C++ | `--senza_giro_cpp` |
| Un urto non interrompe più quel giro: lo script legge la pallina viva | `--senza_urti_cpp` |
| Volume, lato e tono dei suoni già accesi si aggiornano nel C++ | `--senza_suoni_cpp` |
| GDScript ricopia solo i pezzi cambiati | `--senza_specchi_cpp` |
| La vecchia fisica di Godot è spenta quando c'è quella di VPX | `--con_fisica_godot` la riaccende |
| I gruppi del disegno passano dal C++ | `gruppi_cpp = false` in `play2d_vista.gd` |
| Le coperture delle palline si calcolano su più core, nello stesso fotogramma | `--senza_piu_core` |

**Tempo medio di un fotogramma sul mini PC, stessa partita prima e dopo** (per i 60 FPS servono 16,6 ms; numeri dei tavoli come nella parte 7):

| Tavolo | Palline | Prima | Dopo |
|---|---|---|---|
| Tavolo 1 | 3 | 17,6 ms | 14,1 ms |
| Tavolo 2 | 5 | 27,9 ms | 24,3 ms |
| Tavolo 3 | 7 | 26,5 ms | 19,1 ms |
| Tavolo 4 | 7 | 20,6 ms | 17,6 ms |

**Corretto la sera stessa:** per il calcolo su più core (solo tavolo 3) avevamo scritto «da 20,3 a 19,1 ms», ma erano partite diverse. Sulla stessa partita, due giri per parte: 19,4 ms senza, 18,2 e 19,2 ms con. Il guadagno è piccolo, circa mezzo millisecondo, vicino all'errore della misura. Anche il 26,5 → 19,1 del tavolo 3 viene da partite non identiche: vale come ordine di grandezza. **I 60 FPS fissi nel multiball non ci sono ancora**, e restano fotogrammi più lenti della media.
**Controllo:** partite da 2040 a 2400 passi su questi quattro tavoli, modifiche accese e spente: palline, memoria dello script e timer uguali. 4200 palline in posizioni a caso,
calcolate nei due modi: nessuna diversa. Disegno a gruppi: 7 scene del tavolo 3, nessun pixel diverso.
**Dichiarato:** una nostra misura intermedia confrontava partite diverse e non era affidabile. Ora si confronta il tempo a parità di palline.
**Novità:** crediti e licenze del tavolo nell'editor semplice e nella PRO, e dentro ogni gioco esportato; pulsanti del cabinato nel menu.
**Non provato o difettoso:** tavolo 5; multiball del tavolo 1; partite intere giocate da una persona. Su un tavolo mancano alcuni suoni, per esempio quello del lanciatore: causa non ancora trovata.

## Parte 9: disegno sul secondo core, immagini più leggere, controllo delle regressioni (1 gennaio 2027, notte)
Codice scritto da DeepSeek Flash su incarico di Claude Opus, che ha misurato e controllato; la parte del secondo core l'ha scritta un agente di Claude. Motore di VPX non toccato.

| Modifica | Per tornare indietro |
|---|---|
| L'elenco del disegno si prepara sul secondo core, con un fotogramma di ritardo | `--senza_secondo_core` |
| Il gioco Linux esportato disegna su un filo separato (Godot lo dichiara **sperimentale**) | avviare con `--render-thread safe` |
| Lo script scrive le palline direttamente nel mondo C++ | `--senza_palle_dirette` |
| Timer letti e scritti nel C++ | `--senza_timer_diretti` |
| Intensità e stato delle luci dal C++ | `--senza_luci_dirette` |
| Menu ESPORTA, «Grandezza delle immagini»: 2160, 1620, 1440 o 1080 punti per un tavolo alto 2160 | scegliere «Intera» |

**Misura (tavolo 3, mini PC con schermo 600×1024, stessa partita, 6-7 palline, senza limite di FPS):** filo separato 60,1 FPS contro 55,9 senza. Immagini a 1080 contro 2160, tre confronti:
73,0 contro 60,2; 67,3 contro 60,6; 67,8 contro 64,0. Il guadagno c'è ogni volta ma varia dal 6 al 21%. Restano fotogrammi più lenti della media (uno su venti sopra i 18-20 ms).
**Corretto:** avevamo scritto che il filo separato e le immagini più piccole rendevano poco. Era sbagliato: in quelle misure il gioco era bloccato a 60 FPS. Se n'è accorto TheMelooh.
**Regressioni:** TPS del 29 dicembre, prima di queste ottimizzazioni, contro quello di adesso, su quattro tavoli (1500-1800 passi): palline, timer, memoria dello script e suoni uguali. Il suono del
rotolamento è escluso dal confronto, perché ora lo aggiorna il C++.
**Suono del lanciatore:** nella parte 8 lo davamo per mancante. Il gioco lo suona, ma quasi solo nel canale destro, perché lì sta il lanciatore sul tavolo. Resta da controllare la cassa destra.
**Non provato:** tavolo 5; filo separato per molto tempo sugli altri tavoli (sul tavolo 3: 36000 fotogrammi senza blocchi); partite intere giocate da una persona.

## Che cosa c'è ancora di non nostro
Nessun file dell'elenco degli esclusi (28/12/2026). I nomi e i numeri dell'interfaccia degli script sono gli stessi di VPX, perché gli script dei tavoli li usano:
vedi la sezione sopra. Le vecchie librerie per Windows, ARM e Android contenevano ancora il codice tolto: **tolte il 28 dicembre 2026**, non si ricompilano, perché
il progetto ora è solo per Linux.

## Limiti dichiarati
- Un modello di intelligenza artificiale può ricordare codice pubblico dal suo addestramento. Non possiamo escluderlo; possiamo solo confrontare i risultati, e lo facciamo.
  Nel registro della versione 1 il modello nomina il vecchio timer e prova a ricordarne la struttura, poi scrive che non deve copiarla. Quella versione è stata scartata.
- I vecchi file restano nella cronologia git di questo progetto anche dopo essere stati tolti dalla versione attuale.
