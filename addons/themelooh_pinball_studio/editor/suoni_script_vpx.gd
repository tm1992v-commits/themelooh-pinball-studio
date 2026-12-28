# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SUONI DEI PEZZI RICONOSCIUTI DALLO SCRIPT DI UN TAVOLO VPX (R8C, 05/12/2026; R3 terza parte).
## In VPX i suoni degli effetti partono dallo script: `Sub target15_Hit(): PlaySound "fouet"`, `Sub aRubbers_Hit(idx):
## PlaySoundAtBall "fx_rubber_band"`, `Sub RandomSoundFlipper()` (che sceglie a caso). Qui si LEGGE il testo dello script
## (niente si esegue, niente si copia: lo script ha i suoi autori) e si riconosce, per ogni PEZZO del tavolo dell'editor,
## quali suoni partono al suo evento. Il risultato è `desc["suoni_pezzi"]` (vedi motore/suoni_pezzi.gd).
## Regole (D-029: valgono per tutti i tavoli, niente nomi di tavoli o di pezzi scritti qui):
## - si aggancia solo un evento che il NOSTRO motore manda davvero (main.gd riceve `tavolo.evento`): bumper, fionda
##   (anche i tratti-fionda dei muri), bersaglio, captive, elastico, spinner, sensore, buca, cancello;
## - gli altri eventi che lo script può avere (unhit, bersaglio abbattuto/rialzato, fine corsa del cancelletto, timer,
##   Init) NON si agganciano: finiscono in `desc["suoni_non_agganciabili"]` con la Sub e il motivo (mai persi in silenzio);
## - una Sub d'aiuto (`PlaySoundAt`, `PlaySoundAtBall`, `RandomSoundFlipper`…) si legge SOLO se è definita nello script del
##   tavolo; se è in un file esterno (core.vbs e simili: non si copiano) il suono resta quello nostro predefinito e la
##   cosa si dichiara;
## - più suoni nella stessa Sub (anche dentro un If/Select: la condizione non si traduce) → la voce ha l'ELENCO e
##   `caso = true`; il gioco ne sceglie uno a caso, come faceva lo script;
## - volume: come VPX (audio/AudioPlayer.cpp), cioè `volume_offset` del suono (i/100, vedi math/math.h) ×
##   `table_sound_volume` del tavolo. Il volume scritto a mano nella chiamata NON si traduce (dichiarato nel rapporto).
class_name SuoniScriptVPX

## Lista dell'editor → {evento VPX: evento dell'editor}. "" = l'editor non manda quell'evento per quel pezzo.
## Gli eventi VPX vengono da motore_vpx/nomi_script.gd: Wall(surface) Hit/Slingshot, Rubber Hit, Bumper Hit, HitTarget
## Hit/Dropped/Raised, Trigger Hit/Unhit, Kicker Hit/Unhit, Gate Hit/LimitEOS/LimitBOS, Spinner Spin, Ramp (solo Init).
const EVENTI_LISTA := {
	"muri": {"slingshot": "fionda", "hit": ""},
	"fionde": {"hit": "fionda", "slingshot": "fionda"},
	"elastici": {"hit": "elastico"},
	"bumper": {"hit": "bumper"},
	"bersagli": {"hit": "bersaglio"},
	"captive": {"hit": "captive"},
	"sensori": {"hit": "sensore"},
	"buche": {"hit": "buca"},
	"cancelli": {"hit": "cancello"},
	"spinner": {"spin": "spinner"},
}
## Eventi che lo script può avere e che il nostro motore non manda (motivo scritto nel tavolo).
const EVENTI_FUORI := {"unhit": "il motore dell'editor non manda l'evento «esce dal pezzo» (unhit)",
	"dropped": "il motore dell'editor non manda l'evento «bersaglio abbattuto»", "raised": "il motore dell'editor non manda l'evento «bersaglio rialzato»",
	"limiteos": "il motore dell'editor non manda la fine corsa", "limitbos": "il motore dell'editor non manda l'inizio corsa",
	"init": "l'avvio del tavolo non è un evento di un pezzo", "animate": "l'animazione del pezzo non è un evento del gioco"}
## Tutti gli eventi che un pezzo di VPX può avere (motore_vpx/nomi_script.gd): servono a distinguere «NOME_Hit» (evento di un
## pezzo) da «nome_qualsiasi» (routine di regole).
const EVENTI_VPX := ["hit", "unhit", "slingshot", "spin", "timer", "init", "dropped", "raised", "limiteos", "limitbos",
	"animate", "collide", "keydown", "keyup", "paused", "unpaused", "sounddone", "playdone", "musicdone"]
const PROFONDITA := 3
## Comandi di suono della tabella di VPX: NON sono routine d'aiuto da cercare nello script.
const COMANDI_SUONO := ["playsound", "playsoundat", "playsoundatball", "playmusic"]
## Volume del tavolo (table_sound_volume, 0…1) usato per il guadagno di tutti i suoni di questa analisi. In VPX il
## guadagno lineare è `(volume del suono + volume della chiamata) × table_sound_volume`, e il volume di default della
## chiamata è 1 (motore_vpx/nomi_script.gd: `[defaultvalue(1)] float Volume`): qui `1 + volume_offset/100` × volume del tavolo.
static var _volume := 1.0

## pack = cartella del tavolo VPX (con script.vbs, parts/, sounds/); pezzi = [{"id","vpx","lista"}]; volume_tavolo =
## `table_sound_volume` del tavolo (0…1 in VPX).
## Restituisce {"suoni": {id: {evento: voce}}, "non_agganciabili": [ {...} ], "motivi": [{…}], "sub_agganciate": [nomi],
## "chiamate": n (chiamate ai suoni viste nello script)}.
static func analizza(pack: String, pezzi: Array, volume_tavolo := 1.0) -> Dictionary:
	var out := {"suoni": {}, "non_agganciabili": [], "motivi": [], "sub_agganciate": [], "chiamate": 0}
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		for p in pezzi:
			out["motivi"].append({"vpx": str(p.get("vpx", "")), "perche": "script del tavolo non trovato"})
		return out
	var testo := FileAccess.get_file_as_string(fs)
	var lett := _script(testo)
	var subs: Dictionary = lett["subs"]
	var firme: Dictionary = lett["firme"]
	var suoni := _suoni_del_pack(pack)
	var raccolte := _raccolte(pack)
	out["chiamate"] = int(lett["chiamate"])
	# raccolte che contengono ogni nome (minuscolo)
	var in_raccolta := {}
	for r in raccolte:
		for n in raccolte[r]:
			if not in_raccolta.has(n):
				in_raccolta[n] = []
			in_raccolta[n].append(r)
	var usate := {}
	var vol := clampf(float(volume_tavolo), 0.0, 1.0)
	_volume = vol
	for p in pezzi:
		var id := str(p.get("id", ""))
		var vpx := str(p.get("vpx", "")).to_lower()
		var lista := str(p.get("lista", ""))
		if id == "" or vpx == "" or not EVENTI_LISTA.has(lista):
			continue
		var mappa: Dictionary = EVENTI_LISTA[lista]
		var eventi := {}
		# 1) la Sub del pezzo stesso: <nome>_<evento VPX>
		for evvpx in mappa:
			var nome_sub: String = vpx + "_" + str(evvpx)
			if not subs.has(nome_sub):
				continue
			var evento := str(mappa[evvpx])
			if evento == "":
				_nomina(out, subs, nome_sub, suoni, vpx, "il pezzo è importato come %s: il motore dell'editor non manda l'evento «%s» per lui" % [lista, evvpx])
				continue
			_aggiungi(eventi, evento, _raccogli(nome_sub, subs, firme, suoni, usate), vpx, nome_sub)
		# 2) le Sub delle RACCOLTE che contengono il pezzo (in VPX: <raccolta>_Hit(idx))
		for r in in_raccolta.get(vpx, []):
			var nome_sub2: String = str(r) + "_hit"
			if not subs.has(nome_sub2):
				continue
			var evento2 := str(mappa.get("hit", ""))
			if evento2 == "":
				_nomina(out, subs, nome_sub2, suoni, vpx, "il pezzo è importato come %s: il motore dell'editor non manda l'evento «hit» per lui" % lista)
				continue
			_aggiungi(eventi, evento2, _raccogli(nome_sub2, subs, firme, suoni, usate), vpx, nome_sub2)
		if not eventi.is_empty():
			out["suoni"][id] = eventi
	# 3) tutto il resto che fa partire un suono: dichiarato (D-029)
	for s in subs:
		if usate.has(s) or not _ha_suoni(subs[s]):
			continue
		_nomina(out, subs, s, suoni, "", _motivo_fuori(s, subs, pezzi, raccolte))
	out["sub_agganciate"] = usate.keys()
	return out

## Aggiunge alla voce `eventi[evento]` i suoni trovati in una Sub (unione: più suoni = scelta a caso dello script).
static func _aggiungi(eventi: Dictionary, evento: String, trovato: Dictionary, vpx: String, nome_sub: String) -> void:
	var nuovi: Array = trovato.get("suoni", [])
	if nuovi.is_empty():
		return
	if not eventi.has(evento):
		eventi[evento] = {"vpx": vpx, "da": nome_sub, "caso": false, "suoni": []}
	var voce: Dictionary = eventi[evento]
	for e in nuovi:
		var gia := false
		for x in voce["suoni"]:
			if str(x.get("file", "")) == str(e.get("file", "")):
				gia = true
				break
		if not gia:
			voce["suoni"].append(e)
	voce["caso"] = (voce["suoni"] as Array).size() > 1

## Una Sub che fa partire suoni ma non è agganciata: la si registra con il motivo (mai in silenzio).
static func _nomina(out: Dictionary, subs: Dictionary, nome_sub: String, suoni: Dictionary, vpx: String, perche: String) -> void:
	var trovato := _raccogli(nome_sub, subs, {}, suoni, {})
	var elenco: Array = []
	for e in trovato.get("suoni", []):
		elenco.append(str(e.get("file", "")).get_file())
	for m in trovato.get("motivi", []):
		elenco.append(str(m))
	if elenco.is_empty() and str(trovato.get("perche", "")) == "":
		return
	var voce := {"da": nome_sub, "vpx": vpx, "suoni": elenco, "perche": perche}
	if str(trovato.get("perche", "")) != "":
		voce["perche"] = str(trovato["perche"])
	out["non_agganciabili"].append(voce)

static func _motivo_fuori(s: String, subs: Dictionary, pezzi: Array, raccolte: Dictionary) -> String:
	var m := RegEx.create_from_string("^(\\w+?)_(\\w+)$").search(s)
	if m:
		var base := m.get_string(1)
		var ev := m.get_string(2).to_lower()
		if EVENTI_FUORI.has(ev):
			return str(EVENTI_FUORI[ev])
		if ev == "timer":
			return "il timer «%s» non è un pezzo del tavolo dell'editor" % base
		if ev == "hit" and raccolte.has(base):
			return "routine di regole (raccolta «%s», non è un evento di un pezzo del motore)" % base
		if not ev in EVENTI_VPX:
			return "routine di regole: non si sa quando parte (non è un evento di un pezzo)"
		var c_e := false
		for p in pezzi:
			if str(p.get("vpx", "")).to_lower() == base:
				c_e = true
				break
		if not c_e:
			return "il pezzo «%s» non è nel tavolo dell'editor (pezzo non convertito)" % base
		return "routine di regole richiamata da altre Sub"
	return "routine di regole: non si sa quando parte"

## Suoni (e problemi) che una Sub fa partire, seguendo le Sub d'aiuto definite nello script.
## `usate` raccoglie i nomi delle Sub lette (per non contarle due volte).
static func _raccogli(nome_sub: String, subs: Dictionary, firme: Dictionary, suoni: Dictionary, usate: Dictionary, ambiente := {}, prof := PROFONDITA) -> Dictionary:
	var out := {"suoni": [], "motivi": [], "perche": ""}
	if prof < 0 or not subs.has(nome_sub):
		return out
	usate[nome_sub] = true
	var corpo: Array = subs[nome_sub]
	# sostituzione dei parametri della Sub con gli argomenti della chiamata (PlaySoundAt(soundname, obj) → "fx_x")
	for r in corpo:
		for ist in str(r).split(":"):
			var s: String = ist.strip_edges()
			if s == "":
				continue
			for c in _chiamate_suono(s):
				var cmd: String = c[0]
				var grezzo: String = c[1]
				# nome del suono: letterale, oppure un parametro sostituito con l'argomento della chiamata
				var nome := grezzo
				if nome.begins_with("<") and nome.ends_with(">"):
					var var_nome := nome.substr(1, nome.length() - 2).to_lower()
					if ambiente.has(var_nome):
						nome = str(ambiente[var_nome])
					else:
						out["motivi"].append("«%s» con il nome del suono in una variabile (%s): non si legge" % [cmd, nome.substr(1, nome.length() - 2)])
						continue
				if nome.contains("&"):
					out["motivi"].append("«%s» con il nome del suono montato dallo script (%s): non si legge" % [cmd, nome])
					continue
				var k := nome.to_lower()
				if not suoni.has(k):
					out["motivi"].append("il suono «%s» non è fra i suoni del pack" % nome)
					continue
				var e := {"file": str(suoni[k]["file"]), "gain": clampf((1.0 + float(suoni[k]["offset"])) * _volume, 0.0, 4.0)}
				var gia := false
				for x in out["suoni"]:
					if str(x["file"]) == str(e["file"]):
						gia = true
						break
				if not gia:
					out["suoni"].append(e)
			# chiamata a un'altra Sub (anche una routine d'aiuto con lo stesso nome di un comando: se è DEFINITA nello
			# script si legge il suo corpo, come chiede il direttore)
			var ch := _chiamata_sub(s)
			if ch["nome"] == "" or ch["nome"] == nome_sub:
				continue
			if not subs.has(ch["nome"]):
				if str(ch["nome"]).begins_with("randomsound"):
					out["perche"] = "la routine d'aiuto «%s» non è nello script del tavolo (file esterno: non si copia), resta il suono nostro" % ch["nome"]
				continue
			var amb := {}
			var par: Array = firme.get(ch["nome"], [])
			for i in mini(par.size(), ch["args"].size()):
				var a := str(ch["args"][i]).strip_edges()
				if a.begins_with("\"") and a.ends_with("\"") and a.length() >= 2:
					amb[str(par[i]).to_lower()] = a.substr(1, a.length() - 2)
			var sotto := _raccogli(ch["nome"], subs, firme, suoni, usate, amb, prof - 1)
			for e in sotto["suoni"]:
				var gia2 := false
				for x in out["suoni"]:
					if str(x["file"]) == str(e["file"]):
						gia2 = true
						break
				if not gia2:
					out["suoni"].append(e)
			for mt in sotto["motivi"]:
				out["motivi"].append(mt)
			if str(sotto.get("perche", "")) != "":
				out["perche"] = str(sotto["perche"])
	return out

## Le chiamate ai suoni di una riga: [[comando, nome del suono o <variabile>], …].
static func _chiamate_suono(riga: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?i)\\b(PlaySoundAtBall|PlaySoundAt|PlaySound|PlayMusic)\\b")
	for m in re.search_all(riga):
		var resto := riga.substr(m.get_end()).strip_edges()
		var rl := resto.to_lower()
		if rl.begins_with("soundfxdof"):
			var mx := RegEx.create_from_string("\\w+\\s*\\(\\s*\"([^\"]*)\"").search(resto)
			out.append([m.get_string(1), mx.get_string(1) if mx else "<SoundFXDOF>"])
			continue
		if resto.begins_with("\""):
			var q := resto.find("\"", 1)
			if q > 0:
				var nome := resto.substr(1, q - 1)
				if resto.substr(q + 1).strip_edges().begins_with("&"):
					nome += "&<dinamico>"
				out.append([m.get_string(1), nome])
				continue
		var mv := RegEx.create_from_string("^([\\w.]+)").search(resto)
		if mv:
			out.append([m.get_string(1), "<" + mv.get_string(1) + ">"])
	return out

## La Sub chiamata da una riga: {"nome": minuscolo, "args": [testi]}. nome "" se non è una chiamata.
## In VBScript si chiama anche senza parentesi (`PlaySoundAtBall "fx_x"`, `RandomSoundFlipper`): gli argomenti sono
## quello che viene dopo il nome.
static func _chiamata_sub(riga: String) -> Dictionary:
	var re := RegEx.create_from_string("^\\s*(?:call\\s+)?([a-zA-Z_]\\w*)\\s*(\\(([^()]*)\\)|.*)$")
	var m := re.search(riga)
	if m == null:
		return {"nome": "", "args": []}
	var n := m.get_string(1).to_lower()
	if n in ["end", "if", "then", "else", "elseif", "dim", "set", "for", "next", "select", "case", "while", "wend", "sub",
			"function", "exit", "call", "with", "on", "redim", "const", "do", "loop", "each", "not", "and", "or", "let", "private", "public"]:
		return {"nome": "", "args": []}
	var coda := m.get_string(2).strip_edges()
	var dentro := m.get_string(3)
	var testo_arg := dentro if dentro != null and dentro != "" else ("" if coda.begins_with("(") else coda)
	var args: Array = []
	for a in testo_arg.split(","):
		if a.strip_edges() != "":
			args.append(a.strip_edges())
	return {"nome": n, "args": args}

## Sub dello script (nome minuscolo → righe senza commenti) e loro parametri. `chiamate` = quante chiamate ai suoni.
static func _script(testo: String) -> Dictionary:
	var subs := {}
	var firme := {}
	var chiamate := 0
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:private\\s+|public\\s+)?(?:sub|function)\\s+(\\w+)\\s*(?:\\(([^)]*)\\))?")
	var re_fine := RegEx.create_from_string("(?i)^\\s*end\\s+(?:sub|function)\\b")
	var cur := ""
	for riga0 in testo.split("\n"):
		var r := riga0
		var q := r.find("'")
		if q >= 0:
			r = r.substr(0, q)
		if cur == "":
			var m := re_sub.search(r)
			if m:
				cur = m.get_string(1).to_lower()
				subs[cur] = []
				var par: Array = []
				for a in m.get_string(2).split(","):
					var n := a.strip_edges().split("(")[0].strip_edges()
					if n != "":
						par.append(n)
				firme[cur] = par
				# VBScript permette «Sub Nome(): istruzione : istruzione : End Sub» su una riga sola: il resto della riga
				# è il corpo (nei tavoli veri molte Sub dei suoni sono scritte così).
				var resto := r.substr(m.get_end())
				var chiusa := false
				for ist in resto.split(":"):
					var s2 := str(ist).strip_edges()
					var s2l := s2.to_lower()
					if s2l.begins_with("end sub") or s2l.begins_with("end function"):
						chiusa = true
						continue
					if s2 == "":
						continue
					subs[cur].append(s2)
					for c in _chiamate_suono(s2):
						chiamate += 1
				if chiusa:
					cur = ""
			continue
		if re_fine.search(r):
			cur = ""
			continue
		subs[cur].append(r)
		for c in _chiamate_suono(r):
			chiamate += 1
	return {"subs": subs, "firme": firme, "chiamate": chiamate}

## La Sub può far partire un suono: comando di suono nel corpo, oppure una routine d'aiuto dal nome che sa di suono
## («RandomSoundFlipper»…). Serve solo a non leggere tutto lo script: le Sub che non c'entrano non si toccano.
static func _ha_suoni(righe: Array) -> bool:
	for r in righe:
		var t := str(r).to_lower()
		if not _chiamate_suono(str(r)).is_empty():
			return true
		if t.contains("randomsound") or t.contains("playsound"):
			return true
	return false

## Suoni del pack: nome (minuscolo, senza estensione) → {"file": nome del file, "offset": volume_offset/100}.
## Misurati nei tavoli veri: `<nome>.json` accanto a `<nome>.wav` / `.mp3` / `.ogg`.
static func _suoni_del_pack(pack: String) -> Dictionary:
	var out := {}
	var d := pack.path_join("sounds")
	if not DirAccess.dir_exists_absolute(d):
		return out
	var audio: Array = []
	for f in DirAccess.get_files_at(d):
		if f.get_extension().to_lower() in SuoniPezzi.EST:
			audio.append(f)
	for f in audio:
		var base: String = str(f).get_basename()
		var off := 0.0
		var jf := d.path_join(base + ".json")
		if FileAccess.file_exists(jf):
			var j = JSON.parse_string(FileAccess.get_file_as_string(jf))
			if j is Dictionary:
				off = float(j.get("volume_offset", 0)) / 100.0
		out[base.to_lower()] = {"file": f, "offset": off}
	return out

## Raccolte del pack: nome (minuscolo) → [nomi dei pezzi (minuscoli)].
static func _raccolte(pack: String) -> Dictionary:
	var out := {}
	var d := pack.path_join("collections")
	if not DirAccess.dir_exists_absolute(d):
		return out
	for f in DirAccess.get_files_at(d):
		if f.get_extension().to_lower() != "json":
			continue
		var j = JSON.parse_string(FileAccess.get_file_as_string(d.path_join(f)))
		if j is Dictionary and j.get("parts") is Array:
			out[f.get_basename().to_lower()] = (j["parts"] as Array).map(func(x): return str(x).to_lower())
	return out

## Elenco dei pezzi del tavolo per il riconoscitore: [{"id", "vpx", "lista"}] (solo quelli con un nome VPX).
static func pezzi_del_tavolo(desc: Dictionary) -> Array:
	var out: Array = []
	for k in EVENTI_LISTA:
		for e in desc.get(k, []):
			if not e is Dictionary or str(e.get("vpx", "")) == "":
				continue
			out.append({"id": str(e.get("id", "")), "vpx": str(e["vpx"]), "lista": k})
	return out

# ================================================================ MUSICHE DEL TAVOLO (R8E, 05/12/2026, R3 quarta parte)
## Un suono è MUSICA quando lo script lo fa suonare IN CICLO (`PlaySound <nome>, -1`, anche passando da una routine
## d'aiuto DEFINITA nello script, es. `Sub PlaySong(name)` → `PlaySound Song, -1, SongVolume`) oppure con `PlayMusic`.
## Il brano si legge dal testo senza eseguire niente (lo script ha i suoi autori). Per ogni brano si dice:
##   {"file", "gain", "da" (Sub che lo chiede), "momento", "caso" (scelto a caso)} — vedi motore/musiche_pezzi.gd.
## MOMENTO (regola generale, niente nomi di tavoli: D-029):
##   - `fine`   la scelta sta sotto una condizione «nessuna pallina in gioco / partita finita / attesa»;
##   - `partita` la scelta sta sotto «palline in gioco» oppure è il caso di base (Case 0 / Else) di un indice di
##               modalità: è la musica di base della partita/palla;
##   - `modalita` la scelta dipende da una modalità (battle, multiball, mode…) o da un caso diverso da 0: le musiche
##               delle regole si salvano col nome della Sub ma non si agganciano in questo compito;
##   - `sconosciuto` quando non è sicuro (dichiarato nel rapporto, mai perso in silenzio).
## Il volume scritto a mano nella chiamata (es. `SongVolume`) NON si traduce, come per gli effetti di R8C.
## R10I (07/12/2026): LA MUSICA DELLE MODALITÀ (le «battaglie»). `attiva_modalita` è l'espressione in cui il tavolo tiene
## la modalità in corso (da `desc["modalita_tavolo"].stato.attiva`, es. «Battle(CurrentPlayer, 0)»). Con quella si legano i
## brani ai numeri: un `Select Case` su QUELLA espressione dice quale brano (o quale insieme scelto a caso) suona per la
## battaglia n. Il risultato finisce in `out["modalita"]`:
##   {"selettore", "scelte": [{"numeri", "brani", "caso", "da", "selettore"}], "non_agganciate": [righe «MODALITA musica non
##   agganciata …»]}. Quello che non si aggancia si DICHIARA (mai in silenzio), e il gioco tiene la musica «partita».
static func analizza_musiche(pack: String, volume_musica := 1.0, volume_suoni := 1.0, attiva_modalita := "") -> Dictionary:
	var out := {"brani": [], "volume": clampf(float(volume_musica), 0.0, 1.0), "motivi": [], "sub": [], "chiamate": 0}
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		out["motivi"].append("script del tavolo non trovato")
		return out
	var lett := _script(FileAccess.get_file_as_string(fs))
	var subs: Dictionary = lett["subs"]
	var firme: Dictionary = lett["firme"]
	var suoni := _suoni_del_pack(pack)
	out["chiamate"] = int(lett["chiamate"])
	# le Sub chiamate da un'altra Sub si leggono dal punto in cui sono chiamate (portano le condizioni del chiamante)
	var chiamate := {}
	for s in subs:
		for r in subs[s]:
			for ist in str(r).split(":"):
				var ch := _chiamata_sub(str(ist))
				if ch["nome"] != "" and ch["nome"] != s and subs.has(ch["nome"]):
					chiamate[ch["nome"]] = true
	var sci := {"subs": subs, "firme": firme, "suoni": suoni,
		"stato": {"brani": [], "visti": {}, "motivi": [], "sub": []},
		"vol_mus": clampf(float(volume_musica), 0.0, 4.0), "vol_su": clampf(float(volume_suoni), 0.0, 4.0)}
	for s in subs:
		if chiamate.has(s):
			continue
		_cammina_musica(s, sci, {}, [], [s], s, PROFONDITA, 0)
	out["brani"] = sci["stato"]["brani"]
	out["motivi"] = sci["stato"]["motivi"]
	out["sub"] = sci["stato"]["sub"]
	out["modalita"] = _musiche_modalita(out["brani"], attiva_modalita)
	return out

## R10I: LE MUSICHE DELLE MODALITÀ, legate ai numeri delle battaglie. I brani che il lettore ha classificato `modalita`
## portano i valori del `Case` che li sceglie e l'espressione del `Select Case`: quelli con la stessa coppia (espressione,
## valori) e la stessa Sub che li chiede sono UN INSIEME (lo script ne sceglie uno a caso). L'insieme si aggancia alle
## battaglie solo se l'espressione è QUELLA in cui il tavolo tiene la modalità in corso: altrimenti si dichiara.
## Restituisce {"selettore", "scelte": [...], "non_agganciate": [righe «MODALITA musica non agganciata …»]}.
static func _musiche_modalita(brani: Array, attiva_modalita: String) -> Dictionary:
	var out := {"selettore": "", "scelte": [], "non_agganciate": []}
	var gruppi := {}
	var senza_caso: Array = []
	for b in brani:
		if not b is Dictionary or str(b.get("momento", "")) != "modalita":
			continue
		var numeri: Array = b.get("numeri", []) if b.get("numeri") is Array else []
		var sel := str(b.get("selettore", "")).strip_edges()
		if numeri.is_empty() or sel == "":
			senza_caso.append(str(b.get("file", "")))
			continue
		var k := (_norm_espressione(sel) + "|" + str(b.get("da", "")) + "|" + str(numeri)).to_lower()
		if not gruppi.has(k):
			gruppi[k] = {"selettore": sel, "numeri": numeri.duplicate(), "da": str(b.get("da", "")),
				"caso": bool(b.get("caso", false)), "brani": []}
			out["selettore"] = sel
		var g: Dictionary = gruppi[k]
		g["caso"] = bool(g["caso"]) or bool(b.get("caso", false))
		if not str(b.get("file", "")) in (g["brani"] as Array):
			(g["brani"] as Array).append(str(b.get("file", "")))
	for k in gruppi:
		(out["scelte"] as Array).append(gruppi[k])
	(out["scelte"] as Array).sort_custom(func(a, c): return (a["numeri"] as Array)[0] < (c["numeri"] as Array)[0])
	# ---- l'aggancio: la musica deve scegliersi su QUELLA espressione (niente nomi di tavoli: vale per tutti, D-029)
	if not senza_caso.is_empty():
		(out["non_agganciate"] as Array).append("MODALITA musica non agganciata: %d brani di modalità senza il caso che li sceglie (%s): restano nella musica della partita" % [
			senza_caso.size(), ", ".join(senza_caso.slice(0, 6))])
	if (out["scelte"] as Array).is_empty():
		return out
	if attiva_modalita.strip_edges() == "":
		(out["non_agganciate"] as Array).append("MODALITA musica non agganciata: il tavolo non tiene una battaglia in corso nel suo stato, quindi non si sa quando far partire i %d insiemi di brani delle modalità" % (out["scelte"] as Array).size())
		return out
	if _norm_espressione(attiva_modalita) != _norm_espressione(str(out["selettore"])):
		(out["non_agganciate"] as Array).append("MODALITA musica non agganciata: la musica delle modalità si sceglie su «%s» mentre la battaglia in corso sta in «%s» (resta la musica della partita)" % [
			str(out["selettore"]), attiva_modalita])
		return out
	return out

## L'espressione senza spazi e in minuscolo, per confrontare due modi di scrivere la stessa cosa.
static func _norm_espressione(s: String) -> String:
	return s.replace(" ", "").replace("\t", "").to_lower()

## Percorre una Sub riga per riga (VBScript permette più istruzioni sulla stessa riga separate da «:»), tenendo il
## conto delle condizioni che racchiudono ogni istruzione e delle variabili locali assegnate (es. `Song = name`).
static func _cammina_musica(nome_sub: String, sci: Dictionary, vars: Dictionary, pila: Array, catena: Array, origine: String, prof: int, base: int) -> void:
	var subs: Dictionary = sci["subs"]
	if prof < 0 or not subs.has(nome_sub):
		return
	var ha_rnd := false
	for r in subs[nome_sub]:
		if str(r).to_lower().contains("rnd"):
			ha_rnd = true
			break
	var st := pila.duplicate(true)
	var rnd_vars := {}
	for r in subs[nome_sub]:
		for ist in str(r).split(":"):
			_istr_musica(str(ist).strip_edges(), sci, vars, st, rnd_vars, ha_rnd, origine, prof, catena, base)

static func _istr_musica(t: String, sci: Dictionary, vars: Dictionary, pila: Array, rnd_vars: Dictionary, ha_rnd: bool, origine: String, prof: int, catena: Array, base: int) -> void:
	var tl := t.to_lower()
	if tl == "":
		return
	# ---------------- blocchi
	if tl.begins_with("end if") or tl.begins_with("endif"):
		_pila_togli_if(pila)
		return
	if tl.begins_with("end select"):
		_pila_togli_select(pila)
		return
	if tl.begins_with("select case "):
		var expr := t.substr(12).strip_edges()
		var el := expr.to_lower()
		var rnd := tl.contains("rnd") or bool(rnd_vars.get(el, false)) or bool(rnd_vars.get(el.get_slice("(", 0).strip_edges(), false))
		pila.append({"tipo": "select", "testo": expr, "rnd": rnd})
		return
	if tl.begins_with("case "):
		var cv := t.substr(5).strip_edges()
		if not pila.is_empty() and str(pila[-1].get("tipo", "")) == "case":
			pila.pop_back()
		var rnd2 := false
		var selexpr := ""
		for c in pila:
			if str(c.get("tipo", "")) == "select":
				rnd2 = bool(c.get("rnd", false))
				selexpr = str(c.get("testo", ""))
		pila.append({"tipo": "case", "testo": cv, "sel": selexpr, "valori": _numeri(cv), "default": tl.contains("else"), "caso": rnd2})
		return
	if tl == "else" or tl.begins_with("else "):
		_pila_else(pila)
		var resto := t.substr(4).strip_edges()
		if resto != "":
			_istr_musica(resto, sci, vars, pila, rnd_vars, ha_rnd, origine, prof, catena, base)
		return
	if tl.begins_with("elseif ") and tl.contains("then"):
		var pos := _pos_then(t)
		if pos > 0:
			var cond := t.substr(7, pos - 7).strip_edges()
			var resto2 := t.substr(pos + 4).strip_edges()
			_pila_togli_if(pila)
			if resto2 == "":
				pila.append({"tipo": "if", "testo": cond})
			else:
				var p2 := pila.duplicate(true)
				p2.append({"tipo": "if", "testo": cond})
				_istr_musica(resto2, sci, vars, p2, rnd_vars, ha_rnd, origine, prof, catena, base)
			return
	if tl.begins_with("if ") or tl.begins_with("if("):
		var pos2 := _pos_then(t)
		if pos2 > 0:
			var cond2 := t.substr(2, pos2 - 2).strip_edges()
			var resto3 := t.substr(pos2 + 4).strip_edges()
			if resto3 == "":
				pila.append({"tipo": "if", "testo": cond2})
			else:
				var p3 := pila.duplicate(true)
				p3.append({"tipo": "if", "testo": cond2})
				_istr_musica(resto3, sci, vars, p3, rnd_vars, ha_rnd, origine, prof, catena, base)
			return
	# ---------------- assegnazione di una variabile locale (`Song = name`, `tmp = INT(RND * 6)`)
	var ma := RegEx.create_from_string("^\\s*([a-zA-Z_]\\w*)\\s*=\\s*(.+)$").search(t)
	if ma != null:
		var vn := ma.get_string(1).to_lower()
		var ve := ma.get_string(2).strip_edges()
		var val := _valore_musica(ve, vars)
		if val != "":
			vars[vn] = val
		else:
			vars.erase(vn)
		if ve.to_lower().contains("rnd"):
			rnd_vars[vn] = true
		else:
			rnd_vars.erase(vn)
		return
	# ---------------- comandi di musica (PlayMusic, PlaySound con ciclo -1)
	for c in _comandi_musica(t):
		var cmd := str(c["cmd"])
		var e_musica := cmd.to_lower() == "playmusic"
		if not e_musica:
			var lc := _valore_musica(str(c.get("loop", "")), vars)
			if lc.strip_edges() != "-1":
				continue
		var nome_espr := str(c["nome"])
		var n := _valore_musica(nome_espr, vars)
		if n == "":
			sci["stato"]["motivi"].append("«%s» con il nome del brano in una variabile (%s): non si legge" % [cmd, nome_espr])
			continue
		var k := n.to_lower()
		if not (sci["suoni"] as Dictionary).has(k):
			sci["stato"]["motivi"].append("il brano «%s» non è fra i suoni del pack" % n)
			continue
		var s: Dictionary = sci["suoni"][k]
		var vol := float(sci["vol_mus"]) if e_musica else float(sci["vol_su"])
		var mom := _momento_musica(pila.slice(mini(base, pila.size())), origine)
		if str(mom[0]) == "sconosciuto" and pila.size() > base:
			mom = _momento_musica(pila, origine)     # la routine d'aiuto non decide da sé: valgono le condizioni del chiamante
		var voce := {"file": str(s["file"]), "gain": clampf((1.0 + float(s["offset"])) * vol, 0.0, 4.0),
			"da": origine, "momento": mom[0], "caso": bool(mom[1])}
		# R10I (07/12/2026): PER QUALE modalità vale questo brano — i valori del `Case` che lo sceglie e l'espressione su
		# cui è fatto il `Select Case` (es. «1,2,…,12,17» su «Battle(CurrentPlayer, 0)»). È quello che permette di sapere
		# quale brano (o quale insieme scelto a caso) suona per la battaglia n (vedi motore/musiche_pezzi.gd).
		if not (mom[2] as Array).is_empty():
			voce["numeri"] = (mom[2] as Array).duplicate()
			voce["selettore"] = str(mom[3])
		var chiave := (str(voce["file"]) + "|" + origine + "|" + str(voce["momento"]) + "|" + str(voce.get("numeri", []))).to_lower()
		if not sci["stato"]["visti"].has(chiave):
			sci["stato"]["visti"][chiave] = true
			sci["stato"]["brani"].append(voce)
			if not (origine in sci["stato"]["sub"]):
				sci["stato"]["sub"].append(origine)
	# ---------------- chiamata a un'altra Sub (routine d'aiuto): si porta dietro le condizioni e gli argomenti
	var ch := _chiamata_sub(t)
	if ch["nome"] == "" or not (sci["subs"] as Dictionary).has(ch["nome"]):
		return
	if prof <= 0 or ch["nome"] in catena:
		return
	var firma: Array = (sci["firme"] as Dictionary).get(ch["nome"], [])
	var amb := {}
	var args: Array = ch.get("args", [])
	for i in mini(firma.size(), args.size()):
		var a := str(args[i]).strip_edges()
		var v := _valore_musica(a, vars)
		if v != "":
			amb[str(firma[i]).to_lower()] = v
		elif a != "":
			amb[str(firma[i]).to_lower()] = a
	var c2 := catena.duplicate()
	c2.append(ch["nome"])
	# La Sub in cui il brano viene CHIESTO è quella che passa il nome (col suo literal): se questa chiamata non porta
	# argomenti è la routine d'aiuto stessa a scegliere (es. PlayBattleSong), quindi il «da» diventa lei.
	var nuova_origine := origine if not amb.is_empty() else str(ch["nome"])
	_cammina_musica(str(ch["nome"]), sci, amb, pila, c2, nuova_origine, prof - 1, pila.size())

## I comandi di musica di una riga: [{"cmd", "nome", "loop"}]. `PlaySoundAt`/`PlaySoundAtBall` NON sono musica.
static func _comandi_musica(riga: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?i)\\b(PlayMusic|PlaySound)\\b")
	for m in re.search_all(riga):
		var resto := riga.substr(m.get_end()).strip_edges()
		var args := _argomenti_musica(resto)
		if args.is_empty():
			continue
		if m.get_string(1).to_lower() == "playmusic":
			out.append({"cmd": m.get_string(1), "nome": args[0], "loop": "-1"})
		else:
			out.append({"cmd": m.get_string(1), "nome": args[0], "loop": args[1] if args.size() > 1 else "0"})
	return out

## Argomenti di una chiamata, divisi sulle virgole di primo livello e fermandosi alla parentesi che chiude.
static func _argomenti_musica(resto: String) -> Array:
	var out: Array = []
	var cur := ""
	var dentro := false
	var par := 0
	for i in resto.length():
		var ch := resto[i]
		if ch == "\"":
			dentro = not dentro
			cur += ch
		elif dentro:
			cur += ch
		elif ch == "(":
			par += 1
			cur += ch
		elif ch == ")":
			if par == 0:
				break
			par -= 1
			cur += ch
		elif ch == "," and par == 0:
			out.append(cur.strip_edges())
			cur = ""
		else:
			cur += ch
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	return out

## Il valore (testo) di un'espressione: stringa fra virgolette, variabile nota, numero. "" = non si sa.
static func _valore_musica(expr: String, vars: Dictionary) -> String:
	var e := expr.strip_edges()
	if e == "":
		return ""
	if e.length() >= 2 and e.begins_with("\"") and e.ends_with("\""):
		return e.substr(1, e.length() - 2)
	if e.contains("&"):
		return ""
	if RegEx.create_from_string("^[a-zA-Z_]\\w*$").search(e):
		return str(vars.get(e.to_lower(), ""))
	if RegEx.create_from_string("^-?\\d+$").search(e):
		return e
	return ""

static func _pos_then(t: String) -> int:
	var m := RegEx.create_from_string("(?i)\\bthen\\b").search(t)
	return m.get_start() if m != null else -1

static func _pila_togli_if(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		if str(pila[i].get("tipo", "")) in ["if", "else"]:
			pila.remove_at(i)
			return

static func _pila_togli_select(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		var tipo := str(pila[i].get("tipo", ""))
		if tipo == "case":
			pila.remove_at(i)
		elif tipo == "select":
			pila.remove_at(i)
			return

static func _pila_else(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		var tipo := str(pila[i].get("tipo", ""))
		if tipo == "if":
			pila[i] = {"tipo": "else", "testo": str(pila[i].get("testo", ""))}
			return
		if tipo == "else":
			return

static func _numeri(testo: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("-?\\d+").search_all(testo):
		out.append(int(m.get_string()))
	return out

## Classifica il momento di un brano dalle condizioni che racchiudono la chiamata: [momento, caso, numeri, selettore].
## `caso` = lo sceglie il generatore di numeri casuali; `numeri` = i valori del `Case` che porta a questo brano (vuoto se
## non c'è un caso numerico); `selettore` = l'espressione del `Select Case` (es. il nome dell'array della modalità).
static func _momento_musica(pila: Array, origine: String) -> Array:
	# Si guarda dalla condizione PIÙ VICINA alla chiamata (fondo della pila) verso l'esterno: la condizione interna è
	# quella che decide davvero il momento (es. «Case 0» di un indice di modalità vale più di un controllo esterno).
	var caso := false
	for i in range(pila.size() - 1, -1, -1):
		var c: Dictionary = pila[i]
		var tipo := str(c.get("tipo", ""))
		var t := str(c.get("testo", "")).to_lower()
		if tipo == "select":
			continue
		if tipo == "case":
			if bool(c.get("caso", false)):
				caso = true
			var vals: Array = c.get("valori", [])
			if _parola_modalita(t + " " + str(c.get("sel", "")).to_lower()) and not bool(c.get("default", false)) and not vals.is_empty():
				var sel := str(c.get("sel", "")).strip_edges()
				if vals.has(0):
					return ["partita", caso, vals.duplicate(), sel]
				return ["modalita", caso, vals.duplicate(), sel]
			continue
		var negato := tipo == "else"
		var zero := _cond_palline_zero(t)
		var non_zero := _cond_palline_nonzero(t)
		var modo := _parola_modalita(t)
		if negato:
			if zero:
				return ["partita", caso, [], ""]      # «non zero palline» = si gioca
			if non_zero:
				return ["fine", caso, [], ""]         # «non ci sono palline in gioco» = fine partita
		else:
			if zero or _cond_fine(t):
				return ["fine", caso, [], ""]
			if non_zero:
				return ["partita", caso, [], ""]
			if modo:
				return ["modalita", caso, [], ""]
	var nome := origine.to_lower()
	if nome.contains("attract") or nome.contains("endofgame") or nome.contains("gameover") or nome.contains("fine_partita"):
		return ["fine", caso, [], ""]
	return ["sconosciuto", caso, [], ""]

## Condizione che vuol dire «nessuna pallina in gioco / partita finita».
static func _cond_palline_zero(t: String) -> bool:
	if RegEx.create_from_string("\\b(ball\\w*|nball\\w*)\\s*(?:=|==)\\s*0\\b").search(t):
		return true
	if RegEx.create_from_string("\\bball\\w*\\s*<\\s*1\\b").search(t):
		return true
	if RegEx.create_from_string("\\b(bgameinplay|bgameinplay)\\s*(?:=|==)\\s*(?:false|0)\\b").search(t):
		return true
	return false

## Condizione che vuol dire «palline in gioco / partita in corso».
static func _cond_palline_nonzero(t: String) -> bool:
	if RegEx.create_from_string("\\b(ball\\w*|nball\\w*)\\s*(?:<>|>|>=)\\s*0\\b").search(t):
		return true
	if RegEx.create_from_string("\\b(ball\\w*|nball\\w*)\\s*(?:=|==)\\s*[1-9]\\d*\\b").search(t):
		return true
	if RegEx.create_from_string("\\b(bgameinplay)\\s*(?:=|==)\\s*(?:true|1)\\b").search(t):
		return true
	return false

## Condizione che parla di una modalità di gioco (battle, multiball, mode…): le sue musiche sono «modalita».
static func _parola_modalita(t: String) -> bool:
	return RegEx.create_from_string("\\b(\\w*mode\\w*|\\w*multiball\\w*|battle\\w*|\\w*wizard\\w*|\\w*mbstarted\\w*|mb)\\b").search(t) != null

## Condizione che parla di fine partita / attesa.
static func _cond_fine(t: String) -> bool:
	return RegEx.create_from_string("\\b(gameover|game_over|endofgame|end_of_game|attract|endofball|fine_partita)\\b").search(t) != null
