# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## PACCHETTO DI COTTURA: controllo e manifesto (Pinball Editor 2D 0.37-dev, 29/11/2026).
## Una cottura (cartella «<tavolo>_2d» scritta dall'esportazione 2D) diventa un PACCHETTO VERSIONATO:
##  - `pacchetto.json` (manifesto): schema, versione dello schema, data, origine, elenco dei file con byte e SHA-256;
##  - `verifica()` controlla il pacchetto PRIMA dell'importazione e dà un esito leggibile:
##    «riuscita» / «con avvisi» / «parziale» / «non riuscita», con ogni controllo spiegato.
## Le cotture fatte prima del manifesto restano valide: senza `pacchetto.json` l'integrità non si può controllare e lo
## si dice con un avviso (mai un valore inventato). Specifica: docs/BAKE_PACKAGE_FORMAT.md.
## Codice nostro: si leggono solo i file del nostro formato di esportazione.

const SCHEMA := "pinball-editor-2d/bake"
const VERSIONE_SCHEMA := 1
const MANIFESTO := "pacchetto.json"
## versioni di play2d.json che questo plugin sa leggere
const VERSIONI_PLAY2D := [1]

const OK := "ok"
const AVVISO := "avviso"        # si importa, ma qualcosa manca o non si può controllare
const PARZIALE := "parziale"    # si importa solo in parte (es. senza fisica VPX o senza alcune immagini)
const ERRORE := "errore"        # non si può importare

const ESITI := {OK: "riuscita", AVVISO: "con avvisi", PARZIALE: "parziale", ERRORE: "non riuscita"}
const PESO := {OK: 0, AVVISO: 1, PARZIALE: 2, ERRORE: 3}

## Controlla una cartella di cottura. Ritorna {"esito": "riuscita"|"con avvisi"|"parziale"|"non riuscita",
## "livello": ok|avviso|parziale|errore, "voci": [{livello, cosa, dettaglio}], "manifesto": bool, "testo": String}
static func verifica(cartella: String) -> Dictionary:
	var voci: Array = []
	var play := cartella.path_join("play2d.json")
	if not DirAccess.dir_exists_absolute(cartella):
		_voce(voci, ERRORE, "cartella", "la cartella della cottura non esiste")
		return _chiudi(voci, false)
	# 1) manifesto e integrità
	var man := {}
	var con_manifesto := FileAccess.file_exists(cartella.path_join(MANIFESTO))
	if con_manifesto:
		var m = JSON.parse_string(FileAccess.get_file_as_string(cartella.path_join(MANIFESTO)))
		if not m is Dictionary or str(m.get("schema", "")) != SCHEMA:
			_voce(voci, ERRORE, "manifesto", "pacchetto.json non è un manifesto di cottura valido")
			return _chiudi(voci, true)
		man = m
		var vs := int(m.get("versione_schema", 0))
		if vs > VERSIONE_SCHEMA:
			_voce(voci, ERRORE, "manifesto", "pacchetto fatto con uno schema più nuovo (%d) di quello che questo plugin conosce (%d): aggiorna il plugin" % [vs, VERSIONE_SCHEMA])
			return _chiudi(voci, true)
		var file: Dictionary = m.get("file", {}) if m.get("file") is Dictionary else {}
		var rotti: Array = []
		var spariti: Array = []
		for nome in file:
			var p := cartella.path_join(str(nome))
			if not FileAccess.file_exists(p):
				spariti.append(nome)
				continue
			var att: Dictionary = file[nome] if file[nome] is Dictionary else {}
			var f := FileAccess.open(p, FileAccess.READ)
			var byte := f.get_length() if f else -1
			if f:
				f.close()
			if byte != int(att.get("byte", -2)) or FileAccess.get_sha256(p) != str(att.get("sha256", "")):
				rotti.append(nome)
		if not spariti.is_empty():
			_voce(voci, PARZIALE if not spariti.has("play2d.json") else ERRORE, "integrità", "mancano file elencati nel manifesto: " + ", ".join(spariti))
		if not rotti.is_empty():
			_voce(voci, PARZIALE if not rotti.has("play2d.json") else ERRORE, "integrità", "file cambiati o danneggiati dopo la cottura: " + ", ".join(rotti))
		if spariti.is_empty() and rotti.is_empty():
			_voce(voci, OK, "integrità", "%d file controllati (byte e SHA-256)" % file.size())
	else:
		_voce(voci, AVVISO, "manifesto", "cottura senza pacchetto.json (fatta prima del formato versionato): integrità non controllabile")
	# 2) descrizione della grafica (obbligatoria)
	if not FileAccess.file_exists(play):
		_voce(voci, ERRORE, "play2d.json", "manca: in questa cartella non c'è una cottura")
		return _chiudi(voci, con_manifesto)
	var js = JSON.parse_string(FileAccess.get_file_as_string(play))
	if not js is Dictionary:
		_voce(voci, ERRORE, "play2d.json", "non è un JSON leggibile")
		return _chiudi(voci, con_manifesto)
	var fv := int(js.get("formato_versione", 0))
	if not VERSIONI_PLAY2D.has(fv):
		_voce(voci, ERRORE if fv > VERSIONI_PLAY2D.max() else AVVISO, "play2d.json", "versione del formato %d (questo plugin conosce %s)" % [fv, str(VERSIONI_PLAY2D)])
	if not js.get("inv_vp") is Array or (js["inv_vp"] as Array).size() != 16:
		_voce(voci, ERRORE, "telecamera", "matrice della telecamera (inv_vp) assente o sbagliata: rifai la cottura")
	var W := int(js.get("larghezza", 0))
	var H := int(js.get("altezza", 0))
	if W <= 0 or H <= 0:
		_voce(voci, ERRORE, "misure", "larghezza/altezza dell'immagine non valide")
	if not js.get("parti") is Array:
		_voce(voci, ERRORE, "pezzi", "elenco dei pezzi mobili (parti) assente")
	else:
		_voce(voci, OK, "pezzi", "%d pezzi mobili descritti" % (js["parti"] as Array).size())
	# 3) immagini
	var fondo := _misura(cartella.path_join("fondo.png"))
	if fondo == Vector2i(-1, -1):
		_voce(voci, PARZIALE, "fondo.png", "manca o non si apre: il tavolo arriva senza piano disegnato")
	elif W > 0 and H > 0 and fondo != Vector2i(W, H):
		_voce(voci, AVVISO, "fondo.png", "misura %dx%d diversa da play2d.json (%dx%d)" % [fondo.x, fondo.y, W, H])
	else:
		_voce(voci, OK, "fondo.png", "%dx%d" % [fondo.x, fondo.y])
	if not FileAccess.file_exists(cartella.path_join("sopra.png")):
		_voce(voci, AVVISO, "sopra.png", "manca: niente strato sopra la pallina (rampe, plastiche)")
	var pagine := int(js.get("pagine_atlante", 1))
	var senza: Array = []
	for i in pagine:
		var n := "atlas.png" if i == 0 else "atlas_%d.png" % i
		if not FileAccess.file_exists(cartella.path_join(n)):
			senza.append(n)
	if not senza.is_empty():
		_voce(voci, PARZIALE, "atlante", "mancano %d pagine su %d: %s (i pezzi mobili lì dentro restano senza immagine)" % [senza.size(), pagine, ", ".join(senza.slice(0, 6))])
	else:
		_voce(voci, OK, "atlante", "%d pagine" % pagine)
	if not FileAccess.file_exists(cartella.path_join("palla.png")):
		_voce(voci, AVVISO, "palla.png", "manca: si usa la pallina dell'editor")
	# 4) fisica del motore VPX (file a parte)
	var ed := cartella.path_join("editor2d.json")
	if not FileAccess.file_exists(ed):
		_voce(voci, PARZIALE, "editor2d.json", "manca: niente fisica VPX esatta, si usa la fisica dell'editor")
	else:
		var e = JSON.parse_string(FileAccess.get_file_as_string(ed))
		if not e is Dictionary or not e.get("urti") is Array:
			_voce(voci, PARZIALE, "editor2d.json", "non leggibile o senza forme d'urto: niente fisica VPX esatta")
		else:
			_voce(voci, OK, "editor2d.json", "%d forme d'urto" % (e["urti"] as Array).size())
	# 4b) R4 (03/12/2026): misura dei tiri in VPX (misura2d.json): gravità del tavolo, movimento vero delle palette,
	# spinte misurate di bumper e fionde. Se manca, i dati misurati non entrano nel tavolo e chi importa lo deve sapere.
	if FileAccess.file_exists(cartella.path_join("misura2d.json")):
		_voce(voci, OK, "misura2d.json", "misura dei tiri in VPX presente")
	else:
		_voce(voci, AVVISO, "misura2d.json", "manca: gravità misurata, movimento vero delle palette e spinte di bumper/fionde NON entrano nel tavolo (copiala nella cartella della cottura; grafica e forme d'urto non c'entrano)")
	var r := _chiudi(voci, con_manifesto)
	if con_manifesto:
		r["origine"] = man.get("origine", {})
		r["creato"] = str(man.get("creato", ""))
	return r

## Scrive (o riscrive) pacchetto.json per una cottura: tutti i file della cartella, senza sottocartelle, con byte e
## SHA-256. `origine` = informazioni libere su chi ha cotto (programma, versione, profilo, file del tavolo).
static func scrivi_manifesto(cartella: String, origine := {}) -> Dictionary:
	var d := DirAccess.open(cartella)
	if d == null:
		return {"ok": false, "messaggio": "cartella non trovata: " + cartella}
	var file := {}
	var nomi := Array(d.get_files())
	nomi.sort()
	for n in nomi:
		if n == MANIFESTO or n.begins_with("."):
			continue
		var p := cartella.path_join(n)
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		file[n] = {"byte": f.get_length(), "sha256": FileAccess.get_sha256(p)}
		f.close()
	var man := {"schema": SCHEMA, "versione_schema": VERSIONE_SCHEMA,
		"creato": Time.get_datetime_string_from_system(true) + "Z", "origine": origine, "file": file}
	var w := FileAccess.open(cartella.path_join(MANIFESTO), FileAccess.WRITE)
	if w == null:
		return {"ok": false, "messaggio": "non posso scrivere " + MANIFESTO}
	w.store_string(JSON.stringify(man, "\t"))
	w.close()
	return {"ok": true, "messaggio": "%s scritto: %d file" % [MANIFESTO, file.size()], "file": file.size()}

## Riassunto in una riga (per il messaggio dell'importazione)
static func breve(r: Dictionary) -> String:
	var n_av := 0
	for v in r.get("voci", []):
		if str(v["livello"]) != OK:
			n_av += 1
	return "Controllo del pacchetto: %s%s." % [r.get("esito", "?"), (" (%d punti da guardare)" % n_av) if n_av > 0 else ""]

static func _voce(voci: Array, livello: String, cosa: String, dettaglio: String) -> void:
	voci.append({"livello": livello, "cosa": cosa, "dettaglio": dettaglio})

static func _chiudi(voci: Array, con_manifesto: bool) -> Dictionary:
	var peggio := OK
	for v in voci:
		if PESO[v["livello"]] > PESO[peggio]:
			peggio = v["livello"]
	var righe := PackedStringArray(["ESITO: " + str(ESITI[peggio]).to_upper()])
	for v in voci:
		righe.append("[%s] %s: %s" % [str(v["livello"]).to_upper(), v["cosa"], v["dettaglio"]])
	return {"esito": ESITI[peggio], "livello": peggio, "voci": voci, "manifesto": con_manifesto, "testo": "\n".join(righe)}

## misura di un PNG senza caricarlo tutto (intestazione IHDR); (-1,-1) se manca o non è un PNG
static func _misura(p: String) -> Vector2i:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return Vector2i(-1, -1)
	var h := f.get_buffer(24)
	f.close()
	if h.size() < 24 or h[1] != 0x50 or h[2] != 0x4E or h[3] != 0x47:
		return Vector2i(-1, -1)
	var w := (h[16] << 24) | (h[17] << 16) | (h[18] << 8) | h[19]
	var a := (h[20] << 24) | (h[21] << 16) | (h[22] << 8) | h[23]
	return Vector2i(w, a)
