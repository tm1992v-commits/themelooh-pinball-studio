Questa è la guida della modalità PRO: si costruisce un tavolo di Visual Pinball visto dall'alto e si gioca in 2D con la fisica di Visual Pinball.
Si cerca una parola qui sopra, oppure si sceglie un capitolo a sinistra.

## Il primo tavolo in cinque passi
- **File → Nuovo:** apre il tavolo di esempio, già giocabile. Le misure sono quelle giuste di partenza.
- **Salva come…** in una cartella vuota, solo per questo tavolo.
- Sposta, aggiungi o togli i pezzi.
- **Tavolo → Controlla (F7):** dice che cosa può non funzionare.
- **Gioca (F5).** Gettone, START, e si prova. La prima volta il tavolo va fotografato: qualche secondo, fino a un minuto se è grande.

## Muoversi sul foglio
- **Rotella:** ingrandisce dove sta il mouse. **F:** tutto il tavolo.
- **Tasto centrale**, oppure **Spazio** e trascina: sposta la vista. Ci sono anche le barre ai lati.
- **Vista → Collisioni:** in arancio ciò che la pallina tocca, in azzurro ciò che si accorge soltanto del suo passaggio, sbiadito il resto.

## Scegliere e modificare i pezzi
- **Clic** sceglie; un altro clic nello stesso punto prende il pezzo sotto; **tasto destro** mostra tutti i pezzi in quel punto.
- **Maiuscole + clic** aggiunge o toglie; trascinando nel vuoto si fa un riquadro; **Esc** lascia tutto.
- **Muri, rampe, gomme:** si trascinano i pallini; doppio clic su un lato aggiunge un punto; tasto destro sul pallino: Liscio, Fionda, Togli punto.
- Un pezzo **bloccato** si sceglie ma non si muove: si sblocca con **Ctrl+L**.
- Ogni cosa si annulla con **Ctrl+Z**.

## Le misure che contano
- 50 unità = una pallina (27 mm). Un'unità è circa mezzo millimetro.
- Fra due pezzi: meno di 37 unità la pallina non entra, più di 67 passa bene. **In mezzo può incastrarsi.**
- Una rampa che passa sopra un'altra deve stare almeno 55 unità più in alto.
- Un lato piatto rivolto verso l'alto può fermare la pallina: basta inclinarlo di qualche grado.

## Lo script in GDScript
- Si apre con **F9**. In alto si sceglie la lingua: GDScript o VBScript. I tavoli già fatti restano in VBScript.
- Ogni pezzo si chiama col suo nome: `LeftFlipper.RotateToEnd()`, `Luce1.State = 1`.
- Quando la pallina tocca un pezzo parte la sua funzione: `func Bumper1_Hit():`. Per i timer `func Timer1_Timer():`.
- `inizio()` parte una volta sola, all'apertura del tavolo. `tasto_premuto(tasto)` e `tasto_lasciato(tasto)` ricevono i comandi.
- Aiuti pronti: `suona("nome")`, `tempo()` in millesimi, `caso(a, b)`, `palline()`, `pezzo("Nome")`, `globale("Comando", [valori])`.

## Magneti, piatti che girano, impulsi e pallina prigioniera
- Si creano nello script: `magnete = vpx.magnete(Sensore, 30)`, poi `magnete.MagnetOn = true`.
- Allo stesso modo `vpx.piatto`, `vpx.impulso` e `vpx.prigioniera`. La forza è quella di Visual Pinball.
- Il sensore deve essere un pezzo di tipo Sensore, grande quanto la zona in cui il magnete tira.

## Luci, lampi e sequenze
- `Luce.State`: 0 spenta, 1 accesa, 2 lampeggia.
- Se una luce accesa sembra **bianca**, è troppo forte: abbassa l'intensità o scurisci il secondo colore.
- Il **Flasher** vuole un'immagine. A somma, il nero dell'immagine diventa trasparente. Opacità oltre 100 = più forte.
- La **Sequenza** accende una collezione di luci: prima si crea la collezione con **F8**.

## Scritte, targhe e punteggio
- La **Decalcomania** mette sul piano un testo o un'immagine. Dalle un materiale chiaro, se no esce rosata.
- **Testo** e **Rullo** stanno solo nel fondale del monitor, come in Visual Pinball: sul tavolo non si vedono. Per i punti c'è il tabellone.
- Il tabellone si crea nello script: `dmd = globale("CreatePluginObject", ["FlexDMD.FlexDMD"])`.

## Immagini, suoni e materiali
- **Immagini F3, Suoni F2, Materiali F4.** Si aggiungono e poi si scelgono nelle proprietà del pezzo.
- L'immagine sopra un muro è grande quanto **tutto il tavolo**: ogni muro ne mostra il pezzo che ha sotto.
- Un metallo chiaro riflette molto: per un aspetto scuro abbassa il colore, oppure la luce dell'ambiente nelle proprietà del tavolo.
- **Modifica → Importa modello 3D…** mette un file OBJ o GLB in una Primitiva già scelta.

## Menu, regole, crediti e licenze
- **F10:** titolo, colori, regole, missioni, crediti e pagine del menu del gioco.
- **Tavolo → Licenze:** per ogni immagine, suono e modello scrivi chi l'ha fatto e con che licenza. Finisce nei crediti del gioco esportato.

## Esportare
- **Esporta per Linux…** dà una cartella pronta da giocare; **Esporta progetto Godot…** il progetto da aprire in Godot.
- La cartella contiene sempre `CREDITI_E_LICENZE.txt` e `LICENZE`: vanno lasciati lì.

## Se qualcosa non va
- **Un pezzo nuovo non si vede:** guarda se la vista è sul Fondale o se il pezzo ha misura zero.
- **Un pezzo non risponde:** controlla che il nome nello script sia uguale a quello del pezzo, e che il sensore sia acceso.
- **La pallina si ferma:** Controlla, poi Vista → Collisioni.
- **Il gioco non parte:** Gioca con debug mostra l'errore e la riga dello script.
