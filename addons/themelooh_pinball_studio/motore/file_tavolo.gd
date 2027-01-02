# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## File del tavolo (Pinball Editor 2D, 23/11/2026): il tavolo descritto a numeri (mm) salvato e riletto SENZA perdite.
## Formato: testo leggibile di Godot (`var_to_str`, lo stesso dei file .tres): simile al JSON, ma vettori, colori, interi e
## liste di punti restano del loro tipo (il JSON puro trasforma tutti i numeri in decimali e i vettori in liste).
## È lo stesso dizionario che oggi restituisce `layout_*.gd → descrizione()`: il motore non cambia.
##
## R14A (MEM-003, 07/12/2026): DUE FORMATI, un solo dizionario.
## - nel PROGETTO (`progetti/NOME.pinproj/tavolo.tavolo`) e nel progetto Godot esportato il tavolo resta TESTO leggibile
##   (`salva`): si apre in Godot o in un editor di testo, e l'editor lo rilegge come sempre;
## - in un GIOCO ESPORTATO il tavolo viaggia in BINARIO (`salva_binario`), perché lì nessuno lo deve leggere a mano e il
##   testo costa caro all'avvio: leggere 13 MB di testo fa un picco di ~200 MB (una String di Godot sono 4 byte per
##   carattere, più tutte le stringhe temporanee del lettore di testo), che su un Raspberry da 1 GB si sente. Il binario
##   si legge a pezzi dal file (`get_var`), senza copie di mezzo.
## `leggi` riconosce da solo il formato: chi legge non deve sapere quale dei due ha davanti (pacchetti vecchi col testo,
## giochi nuovi col binario e l'editor continuano a funzionare).
##
## R14B (MEM-004, 08/12/2026): nel binario i dati che nel testo viaggiano in base64 (immagini dei pezzi e del tabellone,
## font, dati del motore VPX) si scrivono come BYTE (`PackedByteArray`, gli stessi byte del PNG/TTF), non come stringa
## base64: una String di Godot costa 4 byte per carattere, quindi il base64 delle immagini pesava il 33% più del file e
## quattro volte più dei byte che porta. Il dizionario che il gioco riceve è lo stesso di prima, con i byte al posto del
## testo: chi legge le immagini accetta tutte e due le forme (`PittorePezzi.texture`, `TabelloneStili.fonte`,
## `CaricaVPX`), così dopo la lettura non c'è NESSUN passaggio che ricostruisca le stringhe base64.
## Il formato si riconosce dalla firma; la versione 1 (immagini in base64) si legge ancora.
class_name FileTavolo

## Chiavi del tavolo scritte dall'editor e lette dalle regole del gioco.
const CHIAVE_TIMER := "timer_script"
const CHIAVE_BUCHE := "buche_abilitate"
const CHIAVE_MECC := "meccanismi_script"
## Tutte le liste di pezzi di un tavolo (usate dal gioco e dall'editor).
const LISTE := ["muri", "palette", "fionde", "bumper", "bersagli", "buche", "spinner", "sensori", "elastici",
	"kickback", "campi", "inserti", "porte", "rampe", "captive", "passaggi", "nastri", "decorazioni", "cancelli", "piani", "lame", "territori", "torrette"]
const VERSIONE_FORMATO := 1
const REGOLE_BASE := "res://addons/themelooh_pinball_studio/tavoli/base/regole_tavolo.gd"
const LUCI_BASE := "res://addons/themelooh_pinball_studio/tavoli/base/luci_tavolo.gd"

## I due nomi del file del tavolo: nel progetto e nel gioco esportato.
const NOME_TESTO := "tavolo.tavolo"
const NOME_BINARIO := "tavolo.tavolo.bin"

## Formato binario: FIRMA (7 byte ASCII «PE2DTAV») + la CIFRA della versione (1 byte) + la versione (1 byte) + il
## dizionario scritto da `store_var`. Un file di testo non comincia con questi caratteri, quindi il riconoscimento è certo.
## La cifra sta nella firma perché così il file dice da solo che cosa è anche a chi lo guarda con un editor di testo.
const FIRMA := "PE2DTAV"
const VERSIONE_BINARIO := 2                       # R14B: dati binari (immagini, font, motore) come byte
const VERSIONE_MINIMA := 1                        # i file scritti da R14A (base64) si leggono ancora
const TESTA := 9                                  # firma (7) + cifra della versione (1) + versione (1)

## I campi del tavolo che nel testo viaggiano in base64 e nel binario sono byte: dizionari «nome → dati».
const CAMPI_BINARI := ["immagini", "font_file"]
## Nel motore VPX i dati compressi stanno in `vpx_motore` («dati» e un «dati» per ogni blocco di forme d'urto).
const MOTORE := "vpx_motore"

## `salva`: il tavolo in testo (progetto, progetto Godot esportato, tavoli d'esempio).
## `con_file_audio = false`: scrive SOLO il file del tavolo, senza copiare accanto i suoni e le musiche elencati
## (quando ci sono già, es. il binario del gioco che si rifà dal sorgente del rilascio).
static func salva(desc: Dictionary, percorso: String, con_file_audio := true) -> Error:
	# R8C (05/12): i suoni dei pezzi importati da VPX stanno in «suoni/» ACCANTO al tavolo, non dentro il file (che
	# diventerebbe enorme): qui si copiano solo quelli agganciati a un evento (motore/suoni_pezzi.gd). Per i tavoli
	# disegnati nell'editor non c'è niente da copiare e non cambia nulla.
	# R8E (05/12): le MUSICHE del tavolo importato (brani suonati in ciclo dallo script) stanno anche loro in «suoni/»
	# accanto al tavolo: si copiano SOLO i brani agganciati e, se c'è ffmpeg, si ricodificano in OGG mono 22050 Hz
	# (peso minimo per il Raspberry). Il file scritto prende il nome scritto in desc["musiche"] (es. .ogg).
	if con_file_audio:
		SuoniPezzi.copia(desc, percorso.get_base_dir())
		MusichePezzi.copia(desc, percorso.get_base_dir())
	var dati := {"formato": VERSIONE_FORMATO, "tavolo": desc}
	# salvataggio sicuro: prima un file temporaneo, poi si sostituisce l'originale (mai un file a metà)
	var tmp := percorso + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(var_to_str(dati))
	f.close()
	if leggi(tmp).is_empty():
		return ERR_FILE_CORRUPT
	return _sostituisci(tmp, percorso)

## R14A (MEM-003): il tavolo in BINARIO per i giochi esportati: lo STESSO dizionario, scritto dal formato binario di
## Godot (`store_var`), preceduto dalla firma. Nessuna perdita: interi, decimali, vettori, colori e immagini incorporate
## restano del loro tipo, esattamente come nel testo.
## R14B (MEM-004): prima di scrivere, i campi che nel testo sono base64 diventano byte (`in_byte`): il file cala di un
## quarto e, soprattutto, il gioco non deve più costruire quelle stringhe per buttarle via subito.
static func salva_binario(desc: Dictionary, percorso: String, con_file_audio := true) -> Error:
	if con_file_audio:
		SuoniPezzi.copia(desc, percorso.get_base_dir())
		MusichePezzi.copia(desc, percorso.get_base_dir())
	var dati := {"formato": VERSIONE_FORMATO, "tavolo": in_byte(desc)}
	var tmp := percorso + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(_firma(VERSIONE_BINARIO))
	f.store_8(VERSIONE_BINARIO)
	f.store_var(dati)                 # R14A: si scrive a pezzi, senza costruire il file intero in memoria
	f.close()
	if _leggi_binario(tmp).is_empty():  # controllo del file temporaneo prima di sostituire l'originale
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	return _sostituisci(tmp, percorso)

## R14B (MEM-004, 08/12/2026): lo STESSO tavolo con i dati che nel testo sono base64 (immagini dei pezzi e del tabellone,
## font, dati del motore VPX) già in byte: gli stessi byte, decodificati una volta sola. Serve al file binario e alle
## prove (confronto fra testo e binario). Non tocca `desc`: il dizionario nuovo condivide tutto quello che non cambia,
## quindi non si copia il tavolo intero e l'editor può continuare a lavorare col suo (base64, come sempre).
static func in_byte(desc: Dictionary) -> Dictionary:
	var out := desc.duplicate(false)
	for chiave in CAMPI_BINARI:
		if out.get(chiave) is Dictionary:
			var lib: Dictionary = (out[chiave] as Dictionary).duplicate(false)
			for nome in lib:
				lib[nome] = _byte(lib[nome])
			out[chiave] = lib
	if out.get(MOTORE) is Dictionary:
		var mot: Dictionary = (out[MOTORE] as Dictionary).duplicate(false)
		if mot.has("dati"):
			mot["dati"] = _byte(mot["dati"])
		if mot.get("urti") is Array:
			var blocchi: Array = (mot["urti"] as Array).duplicate(false)
			for i in blocchi.size():
				if blocchi[i] is Dictionary and (blocchi[i] as Dictionary).has("dati"):
					var bl: Dictionary = (blocchi[i] as Dictionary).duplicate(false)
					bl["dati"] = _byte(bl["dati"])
					blocchi[i] = bl
			mot["urti"] = blocchi
		out[MOTORE] = mot
	return out

## R14B: un campo base64 → i suoi byte. Quello che è già byte (o non è un testo) resta com'è, così la funzione si può
## chiamare due volte senza far danni.
static func _byte(v):
	if v is String and (v as String) != "":
		return Marshalls.base64_to_raw(v)
	return v

## Il tavolo letto dal file: TESTO o BINARIO, quello che c'è (R14A: il gioco carica il binario se c'è, altrimenti il
## testo come prima). {} se il file non c'è o non è un tavolo.
static func leggi(percorso: String) -> Dictionary:
	if not FileAccess.file_exists(percorso):
		return {}
	var dati := _leggi_binario(percorso) if e_binario(percorso) else _leggi_testo(percorso)
	if not dati.has("tavolo") or not dati["tavolo"] is Dictionary:
		return {}
	return dati["tavolo"]

## R14B: la firma del file per una versione: «PE2DTAV» + la cifra (8 byte).
static func _firma(versione: int) -> PackedByteArray:
	return (FIRMA + str(versione)).to_ascii_buffer()

## R14B: la versione scritta nella firma (0 = non è un file binario nostro).
static func _versione_firma(otto: PackedByteArray) -> int:
	if otto.size() != FIRMA.length() + 1:
		return 0
	var testo := otto.get_string_from_ascii()
	if not testo.begins_with(FIRMA):
		return 0
	var cifra := testo.substr(FIRMA.length(), 1)
	return int(cifra) if cifra.is_valid_int() else 0

## true se il file è nel formato binario (R14A) in una versione che sappiamo leggere. Serve anche a chi vuole sapere che
## cosa ha davanti senza leggerlo.
static func e_binario(percorso: String) -> bool:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return false
	var otto := f.get_buffer(FIRMA.length() + 1) if f.get_length() >= TESTA else PackedByteArray()
	f.close()
	var versione := _versione_firma(otto)
	return versione >= VERSIONE_MINIMA and versione <= VERSIONE_BINARIO

## Il nome del file del tavolo dentro un gioco esportato (binario), cercando anche il testo dei pacchetti vecchi.
## "" se nella cartella non c'è nessun tavolo.
static func file_del_gioco(cartella: String) -> String:
	for n in [NOME_BINARIO, NOME_TESTO]:
		if FileAccess.file_exists(cartella.path_join(n)):
			return cartella.path_join(n)
	return ""

## TPS1 (02/01/2027): lo script (regole o luci) nominato dal tavolo. Se non si trova dove dice il tavolo, si cerca un
## file con lo stesso nome accanto al tavolo: nel browser e su Android i dati si scompattano fuori da res://gioco.
## Se manca anche lì si usa `base`, con un avviso. Spegnere: --senza=regole_accanto
static func script_del_tavolo(percorso: String, cartella: String, base: String) -> String:
	if percorso == "":
		return base
	if ResourceLoader.exists(percorso):
		return percorso
	var accanto := cartella.path_join(percorso.get_file())
	if not Parametri.senza("regole_accanto") and ResourceLoader.exists(accanto):
		return accanto
	push_warning("SCRIPT DEL TAVOLO NON TROVATO: %s (uso %s)" % [percorso, base])
	return base

static func _leggi_testo(percorso: String) -> Dictionary:
	var testo := FileAccess.get_file_as_string(percorso)
	var dati = str_to_var(testo)
	return dati if dati is Dictionary else {}

## R14A: il dizionario si ricostruisce leggendo il file a pezzi (`get_var`), senza tenere in memoria una copia intermedia
## dei byte: è questo che abbassa il picco di memoria all'avvio di un gioco esportato.
## R14B: legge la versione 2 (dati in byte) e ancora la 1 (dati in base64).
static func _leggi_binario(percorso: String) -> Dictionary:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null or f.get_length() < TESTA:
		if f != null:
			f.close()
		return {}
	var versione := _versione_firma(f.get_buffer(FIRMA.length() + 1))
	if versione < VERSIONE_MINIMA or versione > VERSIONE_BINARIO or f.get_8() != versione:
		f.close()
		return {}
	var dati = f.get_var()
	f.close()
	return dati if dati is Dictionary else {}

## Scrittura sicura: prima un file temporaneo, poi si sostituisce l'originale (mai un file a metà) e si tiene una copia
## «.prima» del file precedente.
static func _sostituisci(tmp: String, percorso: String) -> Error:
	if FileAccess.file_exists(percorso):
		var dir := DirAccess.open(percorso.get_base_dir())
		if dir != null:
			dir.copy(percorso, percorso + ".prima")
	return DirAccess.rename_absolute(tmp, percorso)

static func centro(chiave: String, e: Dictionary) -> Vector2:
	var cp := SchedeEditor.campo_pos(chiave)
	if cp != "" and e.has(cp):
		return e[cp]
	var pts := punti_2d(chiave, e)
	if pts.is_empty():
		return Vector2.ZERO
	var s := Vector2.ZERO
	for p in pts:
		s += p
	return s / pts.size()

static func punti_2d(chiave: String, e: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := SchedeEditor.campo_punti(chiave)
	if k == "" or not e.has(k):
		return out
	for p in e[k]:
		out.append(Vector2(p.x, p.y))
	return out

static func punto_a(pts: PackedVector2Array, s: float) -> Vector2:
	for k in pts.size() - 1:
		var l := pts[k].distance_to(pts[k + 1])
		if s <= l:
			return pts[k].lerp(pts[k + 1], s / maxf(l, 0.0001))
		s -= l
	return pts[pts.size() - 1]
