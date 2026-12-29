# SPDX-License-Identifier: GPL-3.0-or-later
## Motore degli script dei tavoli scritti in GDScript (script.gd nel pack): stessi metodi script_* del motore VBScript.
## Compila il sorgente dell'utente sopra tavolo_gd.gd, dichiara in fondo le variabili dei pezzi e chiama le funzioni.
extends RefCounted

const PezzoGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/pezzo_gd.gd")
const Base := preload("res://addons/themelooh_pinball_studio/motore_vpx/tavolo_gd.gd")
const ClassiVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/classi_vpx_gd.gd")
const NomiScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/nomi_script.gd")
const PERCORSO_BASE := "res://addons/themelooh_pinball_studio/motore_vpx/tavolo_gd.gd"

## I tasti letti dalla parte 0 col modo 0 e messi nelle variabili della base.
const TASTI := ["PlungerKey", "LeftFlipperKey", "RightFlipperKey", "StartGameKey", "AddCreditKey",
	"LeftTiltKey", "RightTiltKey", "CenterTiltKey", "LeftMagnaSave", "RightMagnaSave"]

## Parole di GDScript: un pezzo che si chiama così non si dichiara.
const PAROLE := ["and", "as", "assert", "await", "break", "breakpoint", "class", "class_name", "const",
	"continue", "elif", "else", "enum", "extends", "false", "for", "func", "if", "in", "is", "match",
	"namespace", "not", "null", "or", "pass", "preload", "return", "self", "signal", "static", "super",
	"trait", "true", "var", "void", "when", "while", "yield", "PI", "TAU", "INF", "NAN", "Variant"]


## Raccoglie gli errori del motore mentre compila o chiama (attivo = true). Attenta ai thread.
class _Logger extends Logger:
	var attivo := false
	var _profondita := 0
	var raccolti: Array = []
	var mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, script_backtraces: Array) -> void:
		if not attivo:
			return
		if _error_type == Logger.ERROR_TYPE_WARNING:
			return
		var riga := line
		var trovata := false
		if script_backtraces != null:
			for bt in script_backtraces:
				if bt == null:
					continue
				for i in bt.get_frame_count():
					var bf: String = str(bt.get_frame_file(i))
					if bf == "" or not FileAccess.file_exists(bf):
						riga = int(bt.get_frame_line(i))
						trovata = true
						break
				if trovata:
					break
		if not trovata and file != "" and FileAccess.file_exists(file):
			pass
		var testo := rationale if rationale != "" else code
		mutex.lock()
		# la riga 1 del sorgente è l'extends: la riga dell'utente è quella - 1
		raccolti.append({"riga": maxi(1, riga - 1), "testo": testo})
		mutex.unlock()

	func quanti() -> int:
		mutex.lock()
		var n := raccolti.size()
		mutex.unlock()
		return n

	func svuota() -> void:
		mutex.lock()
		raccolti.clear()
		mutex.unlock()


var nomi_saltati: Array = []
var _chiamata_tps: Callable
var _viste: Dictionary = {}
var _nomi: Dictionary = {}        # nome -> parte (nell'ordine di arrivo)
var _classi: Dictionary = {}      # parte -> classe
var _nome_tavolo := ""
var _script: GDScript = null
var _istanza = null
var _metodi: Dictionary = {}
var _variabili: Array = []
var _membri_base: Dictionary = {}
var _uscita: Array = []
var _rng := RandomNumberGenerator.new()
var _seme_fatto := false
var _tempo_ms := 0
var _logger: _Logger = null
var _classi_vpx = null


## Il modulo vpx (magnete, piatto, impulso, prigioniera), creato alla prima richiesta.
func _dammi_classi():
	if _classi_vpx == null:
		_classi_vpx = ClassiVPX.new(self)
	return _classi_vpx


func _init() -> void:
	_rng.randomize()
	_logger = _Logger.new()
	OS.add_logger(_logger)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _logger != null:
			OS.remove_logger(_logger)
			_logger = null


# ---- conversione fra i valori di TPS e quelli dello script
static func da_tps(v, motore = null):
	if v is Dictionary:
		var d: Dictionary = v
		if d.size() == 1:
			if d.has("parte"):
				return motore._vista(int(d["parte"])) if motore != null else v
			if d.has("r4"):
				return float(d["r4"])
		return v
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(da_tps(x, motore))
		return out
	return v


static func da_script(v):
	if typeof(v) == TYPE_OBJECT and v != null and is_instance_valid(v) and v.get_script() == PezzoGD:
		return {"parte": int(v.get("_parte"))}
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(da_script(x))
		return out
	return v


# ---- interfaccia del motore di script (la stessa che ScriptTavoloVPX chiama sul motore VBScript)
func script_carica(_p := "") -> bool:
	return true


func script_disponibile() -> bool:
	return true


func script_imposta_chiamata(c: Callable) -> void:
	_chiamata_tps = c
	if _classi_vpx != null:
		_classi_vpx.imposta_chiamata(c)


func script_aggiungi_pezzo(nome: String, parte: int, classe: String) -> bool:
	_nomi[nome] = int(parte)
	_classi[int(parte)] = classe
	if int(parte) == 1:
		_nome_tavolo = nome
	if _classi_vpx != null:
		_classi_vpx.aggiungi_pezzo(nome, int(parte), classe)
	return true


func script_aggiungi_globale(nome: String, parte: int, classe: String) -> bool:
	_nomi[nome] = int(parte)
	_classi[int(parte)] = classe
	if _classi_vpx != null:
		_classi_vpx.aggiungi_globale(nome, int(parte), classe)
	return true


func script_imposta_classe(parte: int, classe: String) -> void:
	_classi[int(parte)] = classe
	if _classi_vpx != null:
		_classi_vpx.imposta_classe(int(parte), classe)


func script_orologio_gioco(ms) -> void:
	_tempo_ms = int(ms)
	if not _seme_fatto:
		_seme_fatto = true
		_rng.seed = 1
	if _classi_vpx != null:
		_classi_vpx.orologio(int(ms))


func script_valuta(_e):
	return null


func script_uscita() -> Array:
	var r := _uscita.duplicate()
	_uscita.clear()
	if _classi_vpx != null:
		r.append_array(_classi_vpx.uscita())
	return r


func script_errore() -> String:
	_logger.mutex.lock()
	var lista: Array = _logger.raccolti.duplicate()
	_logger.raccolti.clear()
	_logger.mutex.unlock()
	var testi: Array = []
	for e in lista:
		testi.append("riga %d: %s" % [int(e["riga"]), str(e["testo"])])
	var mio := " | ".join(testi)
	var altro: String = _classi_vpx.errore() if _classi_vpx != null else ""
	if mio == "":
		return altro
	if altro == "":
		return mio
	return mio + " | " + altro


# ---- servizi per tavolo_gd.gd
func _vista(parte: int):
	if not _viste.has(parte):
		_viste[parte] = PezzoGD.new(Callable(self, "_chiamata_script"), int(parte), self)
	return _viste[parte]


func _pezzo_per_nome(nome: String):
	var nl := nome.to_lower()
	for n in _nomi:
		if str(n).to_lower() == nl:
			return _vista(int(_nomi[n]))
	push_error("pezzo «%s» non trovato" % nome)
	return null


func _chiamata_script(parte: int, membro: String, modo: int, args: Array) -> Array:
	if not _chiamata_tps.is_valid():
		return [false]
	var a: Array = []
	for x in args:
		a.append(da_script(x))
	var r = _chiamata_tps.call(int(parte), membro, modo, a)
	if not (r is Array) or r.is_empty():
		return [false]
	if r.size() >= 2:
		return [bool(r[0]), da_tps(r[1], self)]
	return [bool(r[0])]


func _globale(membro: String, args: Array = []):
	var r: Array = _chiamata_script(0, membro, 2, args)
	return r[1] if r.size() >= 2 else null


func _leggi_globale(membro: String):
	var r: Array = _chiamata_script(0, membro, 0, [])
	return r[1] if r.size() >= 2 else null


func _caso(a: int, b: int) -> int:
	return int(_rng.randi_range(int(a), int(b)))


func _scrivi(testo: String) -> void:
	_uscita.append(testo)


# ---- compilazione e chiamata
func _e_tipo(nome: String) -> bool:
	for i in range(TYPE_NIL, TYPE_MAX):
		if type_string(i) == nome:
			return true
	return false


## Prova di compilazione: un nome che GDScript non accetta come var (tipo, funzione globale, parola...) si salta.
func _probe_nomi(candidati: Array) -> Dictionary:
	var esclusi := {}
	if candidati.is_empty():
		return esclusi
	var gd := GDScript.new()
	var righe: Array = ["extends \"%s\"" % PERCORSO_BASE]
	for n in candidati:
		righe.append("var %s" % n)
	gd.source_code = "\n".join(righe) + "\n"
	if gd.reload() == OK:
		return esclusi
	for n in candidati:
		var g2 := GDScript.new()
		g2.source_code = "extends \"%s\"\nvar %s\n" % [PERCORSO_BASE, n]
		if g2.reload() != OK:
			esclusi[n] = true
	return esclusi


func _membri_della_base() -> Dictionary:
	if _membri_base.is_empty():
		var b = Base.new()
		for p in b.get_property_list():
			_membri_base[str(p.get("name", ""))] = true
		for m in b.get_method_list():
			_membri_base[str(m.get("name", ""))] = true
	return _membri_base


func _nomi_dichiarati(testo: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("(?m)^(?:@[A-Za-z_]+(?:\\([^)\\n]*\\))?[ \\t]+)*(?:static[ \\t]+)?(?:var|func|const|signal|enum|class|class_name)[ \\t]+([A-Za-z_][A-Za-z0-9_]*)")
	for m in re.search_all(testo):
		out[m.get_string(1)] = true
	# D39: le voci di un enum senza nome sono costanti dello script
	var re_enum := RegEx.create_from_string("(?m)^enum[ \\t]*\\{([^}]*)\\}")
	var re_voce := RegEx.create_from_string("(?m)(?:^|,)[ \\t\\n]*([A-Za-z_][A-Za-z0-9_]*)")
	for m in re_enum.search_all(testo):
		var pulito := ""
		for riga in m.get_string(1).split("\n"):
			pulito += str(riga).get_slice("#", 0) + "\n"
		for v in re_voce.search_all(pulito):
			out[v.get_string(1)] = true
	return out


func _nome_buono(nome: String, nomi_utente: Dictionary) -> bool:
	if not nome.is_valid_ascii_identifier():
		return false
	if nome in PAROLE:
		return false
	if ClassDB.class_exists(nome):
		return false
	if _e_tipo(nome):
		return false
	if nomi_utente.has(nome):
		return false
	if _membri_della_base().has(nome):
		return false
	return true


## Le costanti di VPX (SeqUpOn, LightStateBlinking, KickerCup...) usate nel testo, con le maiuscole
## scritte dall'utente: righe "const Nome := valore" da mettere in fondo al sorgente.
func _costanti_usate(testo: String, nomi_utente: Dictionary) -> Array:
	var fuori: Array = []
	var costanti := NomiScript.costanti()
	var re := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	var viste := {}
	for m in re.search_all(testo):
		var parola := m.get_string()
		var bassa := parola.to_lower()
		if viste.has(bassa):
			continue
		if bassa == "default" or bassa == "off" or bassa == "on":
			continue
		if not costanti.has(bassa):
			continue
		if parola in PAROLE or bassa in PAROLE:
			continue
		if nomi_utente.has(parola):
			continue
		var pezzo := false
		for k in _nomi:
			if str(k).to_lower() == bassa:
				pezzo = true
				break
		if pezzo:
			continue
		viste[bassa] = true
		fuori.append("const %s := %d" % [parola, int(costanti[bassa])])
	return fuori


func script_esegui(testo: String) -> bool:
	_logger.svuota()
	_script = null
	_istanza = null
	_metodi = {}
	var pulito := testo.replace("\r\n", "\n").replace("\r", "\n")
	var righe: Array = Array(pulito.split("\n"))
	# se la prima riga vera è un extends, si svuota (la base è già la nostra)
	for i in righe.size():
		var s := str(righe[i]).strip_edges()
		if s == "" or s.begins_with("#"):
			continue
		if s.begins_with("extends"):
			righe[i] = ""
		break
	var nomi_utente := _nomi_dichiarati(pulito)
	var sorgente: Array = ["extends \"%s\"" % PERCORSO_BASE]
	sorgente.append_array(righe)
	nomi_saltati.clear()
	_variabili.clear()
	var candidati: Array = []
	for nome in _nomi:
		var n := str(nome)
		if _nome_buono(n, nomi_utente):
			candidati.append(n)
		else:
			nomi_saltati.append(n)
	var esclusi := _probe_nomi(candidati)
	for n in candidati:
		if esclusi.has(n):
			nomi_saltati.append(n)
		else:
			sorgente.append("var %s" % n)
			_variabili.append([n, int(_nomi[n])])
	sorgente.append_array(_costanti_usate(pulito, nomi_utente))
	var gd := GDScript.new()
	gd.source_code = "\n".join(sorgente) + "\n"
	_logger.svuota()
	_logger.attivo = true
	var err := gd.reload()
	_logger.attivo = false
	if err != OK or _logger.quanti() > 0:
		return false
	var ist = gd.new()
	if ist == null:
		return false
	_script = gd
	_istanza = ist
	_metodi = _mappa_metodi(gd)
	ist.set("_motore_gd", weakref(self))
	for k in TASTI:
		var v = _leggi_globale(str(k))
		ist.set(str(k), int(v) if v != null else 0)
	for v in _variabili:
		ist.set(str(v[0]), _vista(int(v[1])))
	return true


## Prova di compilazione per la finestra Script: registra i nomi come pezzi con parti finte, compila come
## script_esegui ma senza creare l'istanza, e rende gli errori (script_errore()).
func controlla(testo: String, nomi: Array) -> String:
	_nomi.clear()
	_classi.clear()
	_nome_tavolo = ""
	for i in nomi.size():
		var np := str(nomi[i])
		if np != "":
			script_aggiungi_pezzo(np, i + 1, "")
	_logger.svuota()
	_script = null
	_istanza = null
	_metodi = {}
	var pulito := testo.replace("\r\n", "\n").replace("\r", "\n")
	var righe: Array = Array(pulito.split("\n"))
	for i in righe.size():
		var s := str(righe[i]).strip_edges()
		if s == "" or s.begins_with("#"):
			continue
		if s.begins_with("extends"):
			righe[i] = ""
		break
	var nomi_utente := _nomi_dichiarati(pulito)
	var sorgente: Array = ["extends \"%s\"" % PERCORSO_BASE]
	sorgente.append_array(righe)
	nomi_saltati.clear()
	_variabili.clear()
	var candidati: Array = []
	for nome in _nomi:
		var n := str(nome)
		if _nome_buono(n, nomi_utente):
			candidati.append(n)
		else:
			nomi_saltati.append(n)
	var esclusi := _probe_nomi(candidati)
	for n in candidati:
		if esclusi.has(n):
			nomi_saltati.append(n)
		else:
			sorgente.append("var %s" % n)
			_variabili.append([n, int(_nomi[n])])
	sorgente.append_array(_costanti_usate(pulito, nomi_utente))
	var gd := GDScript.new()
	gd.source_code = "\n".join(sorgente) + "\n"
	_logger.svuota()
	_logger.attivo = true
	var _err := gd.reload()
	_logger.attivo = false
	return script_errore()


func _mappa_metodi(gd: GDScript) -> Dictionary:
	var mappa := {}
	for m in gd.get_script_method_list():
		var nome := str(m.get("name", ""))
		if nome == "":
			continue
		var na: int = (m.get("args", []) as Array).size()
		var def: Array = m.get("default_args", [])
		mappa[nome.to_lower()] = {"nome": nome, "max": na, "min": maxi(0, na - def.size())}
	return mappa


func _alias(nl: String) -> String:
	var t := _nome_tavolo.to_lower()
	if nl == t + "_init":
		return "inizio"
	if nl == t + "_keydown":
		return "tasto_premuto"
	if nl == t + "_keyup":
		return "tasto_lasciato"
	if nl == t + "_exit":
		return "fine"
	return ""


func script_chiama_args(nome: String, args: Array) -> bool:
	var fatto: bool = _classi_vpx != null and _classi_vpx.evento(nome, args)
	if _logger._profondita == 0:
		_logger.svuota()
	if _istanza == null:
		return fatto
	var nl := nome.to_lower()
	var m = _metodi.get(nl)
	if m == null:
		var al := _alias(nl)
		if al != "":
			m = _metodi.get(al)
	if m == null:
		return fatto
	var a: Array = []
	for x in args:
		a.append(da_tps(x, self))
	var maxn: int = int(m["max"])
	var minn: int = int(m["min"])
	var passare: Array = []
	for i in mini(a.size(), maxn):
		passare.append(a[i])
	while passare.size() < minn:
		passare.append(null)
	# Eventi annidati: la chiamata interna non azzera gli errori né spegne il Logger della esterna.
	_logger._profondita += 1
	var prima := _logger.quanti()
	if _logger._profondita == 1:
		_logger.svuota()
		_logger.attivo = true
		prima = 0
	_istanza.callv(str(m["nome"]), passare)
	_logger._profondita -= 1
	if _logger._profondita == 0:
		_logger.attivo = false
	return _logger.quanti() <= prima
