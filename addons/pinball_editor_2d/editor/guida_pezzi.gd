# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## mouse sulle icone della barra di sinistra. Per ogni pezzo: COS'È, COSA FA nel gioco e COME CONVIENE USARLO.
## Italiano semplice, poche righe; i consigli vengono dalle regole dei flipper (VPX/VPE) e dalle prove dei tavoli.
class_name GuidaPezzi

## chiave della libreria -> [cos'è, cosa fa, come conviene usarlo]
const GUIDA := {
	"seleziona": ["Strumento SELEZIONA", "Sceglie i pezzi per spostarli o cambiarli a destra.",
		"Clic = un pezzo. Ctrl+clic (o Maiusc+clic) = aggiungi/togli dalla scelta. Trascina sul vuoto = rettangolo; Ctrl+rettangolo = aggiungi. Con Ctrl l'immagine di fondo non viene mai presa. Esc = torna qui."],
	"traccia": ["Strumento TRACCIA TIRO", "Simula un tiro: mostra dove va la pallina e cosa colpisce.",
		"Clic dove parte la pallina, trascina per direzione e forza, rilascia. Usalo dopo ogni rampa o buca nuova per vedere se il tiro riesce davvero."],
	"righello": ["Strumento RIGHELLO", "Misura distanze (mm) e angoli sul tavolo.",
		"Clic e trascina. Utile per i varchi: la pallina è 27 mm, un passaggio sicuro è almeno 36 mm; sotto i 20 mm non passa (e non si incastra)."],
	"bumper": ["BUMPER (fungo)", "Respinge forte la pallina quando la tocca: tanti colpi veloci, luci e punti.",
		"Mettili in gruppi di 2-3 in alto, lontani dalle palette, con 15-25 mm di spazio tra uno e l'altro. Un bumper da solo al centro rende il gioco casuale."],
	"preset:fionda": ["FIONDA (slingshot)", "Triangolo di gomma con un lato che scalcia la pallina di lato.",
		"Va sopra le palette, una per parte, a specchio. Il lato che spinge è quello verso il centro. Si disegna come una forma: poi sposta i punti."],
	"palette": ["PALETTA (flipper)", "La paletta che il giocatore muove per colpire la pallina.",
		"Le due principali ci sono già. Una paletta in più (in alto o su un piano rialzato) serve per un tiro speciale: mettila dove la pallina arriva lenta."],
	"spinner": ["SPINNER", "Sbarra che gira quando la pallina passa: più è veloce il tiro, più giri e punti.",
		"Mettilo dentro una corsia o un'orbita, dove la pallina passa dritta e veloce. Largo come la corsia."],
	"cancelli": ["CANCELLETTO a senso unico", "Lascia passare la pallina in un verso solo.",
		"All'uscita della corsia di lancio o in fondo a un'orbita, perché la pallina non torni indietro. La freccia indica il verso in cui passa."],
	"sensori": ["SENSORE (corsia)", "Conta la pallina che passa sopra, senza toccarla: punti, luci, missioni.",
		"Dentro le corsie (in alto o di ritorno). Dai lo stesso «gruppo» a più sensori per il cambio corsia con le palette."],
	"composto:corsia": ["CORSIA pronta", "Due guide + sensore + luce, con un clic.",
		"Il modo più veloce per fare una corsia giusta (larga per la pallina). Poi spostala tutta insieme."],
	"composto:corsie_3": ["3 CORSIE in alto", "Tre corsie con guide, sensori e luci, con un clic.",
		"In cima al tavolo, dove arriva il lancio. Tutte accese = premio; con le palette si spostano le luci (cambio corsia)."],
	"elastici": ["PALETTO di gomma", "Piccolo perno di gomma: la pallina ci rimbalza.",
		"Tra due guide per fare un ingresso, o alla punta delle corsie di ritorno. Lascia sempre almeno 36 mm di passaggio."],
	"bersagli": ["BERSAGLIO", "Si colpisce per punti e missioni; può essere ABBATTIBILE (scende e si rialza) o a molla.",
		"In fila davanti a un tiro chiaro, girati verso le palette. Più bersagli con lo stesso «gruppo» = fila: tutti giù = premio."],
	"composto:abbattibili_3": ["FILA di 3 abbattibili", "Tre bersagli che scendono quando li colpisci; tutti giù = premio, poi si rialzano.",
		"Davanti alle palette, ben visibili: è un obiettivo classico per le missioni («Abbatti la fila»)."],
	"composto:abbattibili_5": ["FILA di 5 abbattibili", "Cinque bersagli abbattibili con le luci.",
		"Come la fila da 3 ma più lunga: va su un lato largo del tavolo."],
	"buche": ["BUCA", "Prende la pallina: la tiene e la risputa, la manda in un altro punto (anche su un piano rialzato), oppure è un CANNONE che spara col tasto di lancio.",
		"In fondo a un tiro difficile (premio grande). «Manda altrove» = portale o ascensore verso un piano. Controlla con TRACCIA che la pallina ci entri."],
	"composto:bersagli_buca": ["BUCA con 3 bersagli", "Una buca con tre bersagli ad arco dietro.",
		"Tiro completo in un clic: prima i bersagli, poi la buca (perfetto per una missione in due fasi)."],
	"composto:scoop": ["SCOOP", "Buca con il bordo a ferro di cavallo: prende la pallina dall'apertura e la risputa fuori.",
		"Con l'apertura verso le palette. È il classico «prendi la buca» delle missioni."],
	"composto:bumper_3": ["3 BUMPER pronti", "Triangolo di tre bumper già alla giusta distanza.",
		"Il modo più sicuro di mettere i bumper: in alto, magari dentro un piano rialzato."],
	"composto:spinner_corsia": ["SPINNER in corsia", "Spinner già dentro una corsia con due guide.",
		"Su un lato, dove la pallina corre dritta (orbita)."],
	"kickback": ["KICKBACK", "Nella corsia esterna rispara la pallina in gioco invece di perderla.",
		"In fondo alla corsia esterna sinistra o destra. Di solito si accende con una missione (salva-pallina)."],
	"campi": ["POZZO / MAGNETE", "Zona che attira o spinge la pallina senza toccarla.",
		"Piccolo e vicino a un tiro: per far deviare la pallina verso una buca. Troppo forte rende il gioco innaturale."],
	"inserti": ["LUCE sul piano", "Lucina disegnata sul piano: si accende con i colpi, le missioni o gli spettacoli di luce.",
		"Davanti a ogni tiro importante, a forma di freccia: dice al giocatore DOVE tirare. La luce nuova copia colore e misura dell'ultima."],
	"muri": ["MURO / GUIDA", "Parete che la pallina non attraversa (legno, metallo, gomma).",
		"Disegna punto per punto (Maiusc+clic = curvo, Invio per finire). Corsie larghe almeno 36 mm. Con ✂ Varco apri un passaggio senza ridisegnarlo."],
	"preset:gomma": ["GOMMA curva", "Anello di gomma intorno a paletti: la pallina rimbalza morbida.",
		"Ai lati delle fionde o intorno alle isole."],
	"preset:isola": ["ISOLA", "Blocco chiuso con i bordi curvi, in mezzo al tavolo.",
		"Per dividere due tiri (es. tra due rampe). Lascia spazio intorno perché la pallina non si fermi."],
	"rampe": ["RAMPA o BINARIO a fili", "Percorso SOPRA il tavolo con la sua altezza: la pallina sale e scende; sotto si continua a giocare.",
		"Primo clic = IMBOCCO a terra, rivolto alle palette; poi il percorso; Invio. Può finire su un piano rialzato, sospesa sopra una corsia, o in una buca. Su un piano arrivaci ALTA e scendi solo all'ultimo punto."],
	"nastri": ["NASTRO (corsia larga)", "Corsia con due pareti, a terra o sollevata (diventa una rampa larga).",
		"Per corsie lunghe e curve con larghezza punto per punto. Alzato serve per salire su un piano con un percorso largo."],
	"piani": ["PIANO RIALZATO", "Mini-tavolo più in alto: i pezzi messi dentro salgono da soli sul suo livello.",
		"Ci si sale con una rampa che finisce dentro, o con una buca. Per scendere: una rampa che parte dal punto PIÙ BASSO del piano (fondo a imbuto) o una buca. Usa la scheda Livelli per lavorarci comodo."],
	"lame": ["DEVIATORE", "Lama che manda la pallina da una parte o dall'altra (comandata dalle missioni o che alterna).",
		"All'incrocio di due strade: es. una rampa che porta alla buca solo quando la missione lo chiede."],
	"porte": ["PORTA o BARRA MOBILE", "Chiude un passaggio e si apre quando decidi TU: con le missioni, al lancio, per la pallina che arriva da un lato (passaggio a senso unico), o colpendo un pezzo. Come barra ruota sulla cerniera.",
		"Disegnala sul passaggio (pallino verde = inizio, rosso = fine). Uscita della corsia di lancio: barra, «quando la pallina arriva dal lato» della corsia: la pallina esce e non rientra. La freccia verde mostra da dove passa."],
	"captive": ["PALLINA PRIGIONIERA", "Una pallina chiusa in un canale: la colpisci con la tua e lei colpisce il bersaglio in fondo.",
		"In un punto ben visibile, rivolta verso le palette. Effetto bellissimo e premio facile da capire."],
	"decorazioni": ["IMMAGINE SUL PIANO", "Disegno sul piano (fondo, scritte, giocattoli animati): la pallina ci passa sopra.",
		"Per il fondo del tavolo: mettila e poi BLOCCALA (🔒), così non la prendi per sbaglio. Con Ctrl+clic e Ctrl+rettangolo non viene mai presa."],
	"territori": ["TERRITORIO da conquistare", "Zona del piano che si colora con la vernice quando la pallina ci passa o colpisci i suoi tiri (Color Domination).",
		"Piccolo, in un punto libero (non sopra i bumper). Nel campo «Tiri» scrivi i pezzi che lo dipingono."],
	"torrette": ["TORRETTA spara-vernice", "Ruota e spara vernice sui territori; colpita, spara il TUO colore. Può essere la NAVETTA protagonista con la raffica.",
		"Ai lati del tavolo, sopra le fionde, o su un piano rialzato. La pallina tocca solo il piede tondo."],
}

## Testo del suggerimento (a capo ogni ~60 lettere, così il riquadro resta stretto e leggibile).
static func testo(chiave: String, nome_breve := "") -> String:
	var g = GUIDA.get(chiave)
	if g == null:
		return nome_breve
	return "%s\n\nCOSA FA:\n%s\n\nCOME CONVIENE USARLO:\n%s" % [g[0], _a_capo(g[1]), _a_capo(g[2])]

static func _a_capo(s: String, larghezza := 60) -> String:
	var righe: Array = []
	var riga := ""
	for parola in s.split(" "):
		if riga.length() + parola.length() + 1 > larghezza and riga != "":
			righe.append(riga)
			riga = parola
		else:
			riga = parola if riga == "" else riga + " " + parola
	if riga != "":
		righe.append(riga)
	return "\n".join(righe)
