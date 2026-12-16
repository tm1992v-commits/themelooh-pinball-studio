# SPDX-License-Identifier: GPL-3.0-or-later
## CARICA LO SCRIPT VERO DI UN TAVOLO VPX (pack) E AVVIA GLI EVENTI Init/Animate COME VUPIICS (S2b2 + S2b3 + S2b4 + S2b5, 16/12/2026).
## Come VUPIICS (src/core/ScriptInterpreter.cpp, ScriptInterpreter::Start): registra il tavolo (parte 1, col nome di
## table.json), l'oggetto globale con GLOBALMEMBERS («GlobalTable», parte 0), le raccolte e tutti i pezzi
## nell'ordine di table.json (parts / collections), POI esegue script.vbs e, anche se ha dato errore, chiama
## <nome tavolo>_Init e per ogni pezzo <Nome>_Init (+ <Nome>_Animate per TIPI_ANIMATE), come player.cpp 1001-1013.
## I pezzi NON sono ancora collegati alla fisica (S2c): le proprietà scritte si
## ricordano, quelle mai scritte si leggono dal JSON del pezzo, e tutto il resto risponde in modo PERMISSIVO contando
## l'uso in «uso» (per sapere quali membri servono davvero a S2c). Con severo = true il resto risponde [false] e lo
## script si ferma con l'errore che nomina la riga.
class_name ScriptTavoloVPX
extends RefCounted

## S2b6: costanti dell'API di script di VPX (nome in minuscolo -> valore), vedi costanti_vpx.gd.
const COSTANTI_VPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/costanti_vpx.gd")

## Membri di ITableGlobal (VUPIICS src/core/vpinball.idl), in minuscolo.
const GLOBALI := [
	"activeball", "activetable", "addcreditkey", "addobject", "beginmodal", "candrop", "centertiltkey", "closeserial",
	"creatpluginobject", "createpluginobject", "disablestaticprerendering", "displaytexture", "dmdcoloredpixels",
	"dmdheight", "dmdpixels", "dmdwidth", "endmodal", "endmusic", "exitgame", "fireknocker", "flushserial", "frameindex",
	"gametime", "getballs", "getcustomparam", "getelementbyname", "getelements", "getmaterial", "getmaterialphysics",
	"getplayerhwnd", "getserialdevices", "gettextfile", "joycustomkey", "leftflipperkey", "leftmagnasave", "lefttiltkey",
	"loadtexture", "loadvalue", "lockbarkey", "materialcolor", "mechanicaltilt", "musicdirectory", "musicvolume",
	"nightday", "nudge", "nudgegetcalibration", "nudgesensorstatus", "nudgesetcalibration", "nudgetiltstatus",
	"openserial", "platformbits", "platformcpu", "platformos", "playmusic", "playsound", "playsoundat", "plungerkey",
	"precisegametime", "pushnotification", "quitplayer", "readserial", "renderingmode", "rightflipperkey",
	"rightmagnasave", "righttiltkey", "savevalue", "scriptsdirectory", "setting", "setupserial", "showcursor", "showdt",
	"showfss", "startgamekey", "stopsound", "systemtime", "tablesdirectory", "updatematerial", "updatematerialphysics",
	"userdirectory", "version", "versionmajor", "versionminor", "versionrevision", "vpbuildversion", "vpxactionkey",
	"windowheight", "windowwidth", "writeserial", "stagedleftflipperkey", "stagedrightflipperkey",
]

## Tipi di pezzo che, in VUPIICS (player.cpp 1007-1013), ricevono anche <Nome>_Animate subito dopo <Nome>_Init.
## I nomi sono i $type di table.json (importa_vpx.gd usa «dispreel»; «reel» accettato come alias).
const TIPI_ANIMATE := ["bumper", "dispreel", "reel", "flipper", "gate", "hittarget", "light", "spinner", "trigger"]

## Classi COM registrate dai plugin di VUPIICS (minuscolo): le stesse che ApplyScriptCOMObjectOverrides riscrive
## (VPXPluginAPIImpl.cpp 480-505 + SetCOMObjectOverride dei plugin: PUP, FlexDMD, B2S, WMP). NON c'è
## «vpinmame.controller» (niente ROM per ora).
const CLASSI_PLUGIN := [
	"pinupplayer.pindisplay", "flexdmd.flexdmd", "ultradmd.dmdobject", "b2s.server", "wmplayer.ocx",
]

## Limite di oggetti muti dei plugin per caricamento (S2b5): oltre, CreatePluginObject e i membri a catena
## rispondono vuoto e si annota una volta sola l'errore «troppi oggetti muti dei plugin».
const MAX_OGGETTI_MUTI_PLUGIN := 10000

var severo := false
## S2b5: come i plugin di VUPIICS (player.cpp 210-224, «Enable» predefinito false), se false NON si riscrive
## CreateObject("classe di plugin") → CreatePluginObject("classe") (comportamento S2b3). Default true per TPS.
var plugin_attivi := true

var _motore = null
var _pack := ""
var _cartelle_script: Array = []
var _nome_tavolo := ""
var _testo_script := ""
var _caricato := false
var _avvio_ok := false

var _globali_set := {}
var _pezzi := {}            # parte (int) -> {"nome", "tipo", "dati", "norm"}
var _raccolte := {}         # parte (int) -> {"nome", "tipo", "parti": [parte...]}
var _plugin := {}           # parte (int) -> {"classe"} (oggetti muti dei plugin, S2b4)
var _oggetti_plugin: Array = []   # classi dei plugin create dallo script, in ordine di prima creazione
var _per_nome := {}         # nome minuscolo -> parte
var _memoria := {}          # "parte:membro" -> valore scritto dallo script
var _prossima_parte := 2
var _n_pezzi := 0
var _n_raccolte := 0

var _uso := {}
var _errori: Array = []
var _uscita: Array = []
var _file_letti: Array = []
var _file_mancanti := {}

var _ordine_pezzi: Array = []   # parti (int) dei pezzi, nell'ordine di table.json["parts"]
var _init_chiamate := 0
var _errori_script := 0


func _init() -> void:
	for n in GLOBALI:
		_globali_set[str(n)] = true


## Carica il pack: table.json, raccolte, tutti i pezzi (ordinati per nome), script.vbs. Aggiunge TUTTI gli oggetti al
## motore PRIMA che lo script venga eseguito. Restituisce true se il pack è pronto.
func carica(motore, pack: String, cartelle_script: Array) -> bool:
	_motore = motore
	_pack = str(pack)
	_cartelle_script = cartelle_script.duplicate()
	_caricato = false
	_avvio_ok = false
	_errori.clear()
	_uscita.clear()
	_uso.clear()
	_file_letti.clear()
	_file_mancanti.clear()
	_pezzi.clear()
	_raccolte.clear()
	_plugin.clear()
	_oggetti_plugin.clear()
	_per_nome.clear()
	_memoria.clear()
	_ordine_pezzi.clear()
	_init_chiamate = 0
	_errori_script = 0
	_globali_set.clear()
	for n in GLOBALI:
		_globali_set[str(n)] = true
	_prossima_parte = 2
	_n_pezzi = 0
	_n_raccolte = 0
	if _motore == null:
		_errore("motore mancante")
		return false
	if not _motore.script_carica(""):
		_errore("libreria VBScript non disponibile")
		return false
	_motore.script_imposta_chiamata(Callable(self, "_chiamata"))
	if _pack == "" or not DirAccess.dir_exists_absolute(_pack):
		_errore("cartella del pack non trovata: %s" % _pack)
		return false
	# ---- tavolo (parte 1)
	var f_tav := _pack.path_join("table.json")
	if not FileAccess.file_exists(f_tav):
		_errore("manca table.json in %s" % _pack)
		return false
	var dt = JSON.parse_string(_leggi_testo(f_tav))
	if not (dt is Dictionary):
		_errore("table.json non valido")
		return false
	var dati_tavolo: Dictionary = dt
	_nome_tavolo = str(dati_tavolo.get("name", ""))
	if _nome_tavolo == "":
		_nome_tavolo = "Table1"
	if not _motore.script_aggiungi_pezzo(_nome_tavolo, 1):
		_errore("script_aggiungi_pezzo del tavolo fallita")
		return false
	_registra_parte(1, _nome_tavolo, dati_tavolo)
	# ---- oggetto globale (parte 0), con GLOBALMEMBERS
	if not _motore.script_aggiungi_globale("GlobalTable", 0):
		_errore("script_aggiungi_globale fallita")
		return false
	# ---- raccolte (prima dei pezzi, come ScriptInterpreter::Start), nell'ordine di table.json["collections"]
	var nomi_raccolte: Array = []
	var dir_racc := _pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dir_racc):
		for f in _file_per_lista(dir_racc, dati_tavolo.get("collections", []), "raccolta"):
			var d = JSON.parse_string(_leggi_testo(dir_racc.path_join(f)))
			if not (d is Dictionary):
				_errore("raccolta non valida: %s" % f)
				continue
			var nome_r: String = str(f).get_basename()
			var tipo_r := str((d as Dictionary).get("$type", "collection"))
			var parte_r := _prossima_parte
			_prossima_parte += 1
			if not _motore.script_aggiungi_pezzo(nome_r, parte_r):
				_errore("script_aggiungi_pezzo della raccolta %s fallita" % nome_r)
				continue
			var nomi_parti: Array = []
			for x in (d as Dictionary).get("parts", []):
				nomi_parti.append(str(x))
			_raccolte[parte_r] = {"nome": nome_r, "tipo": tipo_r, "parti_nomi": nomi_parti, "parti": []}
			nomi_raccolte.append(parte_r)
			_n_raccolte += 1
	# ---- pezzi, nell'ordine di table.json["parts"] (poi i file non elencati, in ordine di nome)
	var dir_parts := _pack.path_join("parts")
	if not DirAccess.dir_exists_absolute(dir_parts):
		_errore("manca la cartella parts/ in %s" % _pack)
		return false
	for f in _file_per_lista(dir_parts, dati_tavolo.get("parts", []), "pezzo"):
		var d = JSON.parse_string(_leggi_testo(dir_parts.path_join(f)))
		if not (d is Dictionary):
			_errore("pezzo non valido: %s" % f)
			continue
		var nome_p: String = str(f).get_basename()
		var parte_p := _prossima_parte
		_prossima_parte += 1
		if not _motore.script_aggiungi_pezzo(nome_p, parte_p):
			_errore("script_aggiungi_pezzo di %s fallita" % nome_p)
			continue
		_registra_parte(parte_p, nome_p, d as Dictionary)
		_per_nome[nome_p.to_lower()] = parte_p
		_ordine_pezzi.append(parte_p)
		_n_pezzi += 1
	# ---- liste delle raccolte: nomi -> parte
	for parte_r in nomi_raccolte:
		var r: Dictionary = _raccolte[parte_r]
		for nome_m in (r["parti_nomi"] as Array):
			var lm := str(nome_m).to_lower()
			if _per_nome.has(lm):
				(r["parti"] as Array).append(int(_per_nome[lm]))
			else:
				_errore("raccolta %s: pezzo non trovato: %s" % [r["nome"], nome_m])
	# ---- script.vbs
	var f_script := _pack.path_join("script.vbs")
	if not FileAccess.file_exists(f_script):
		_errore("manca script.vbs in %s" % _pack)
		return false
	# Come VUPIICS con i plugin attivi: CreateObject("classe registrata") → CreatePluginObject("classe")
	# (VPXPluginAPIImpl::ApplyScriptCOMObjectOverrides) prima di dare lo script al motore VBScript.
	# Con plugin_attivi = false nessuna riscrittura (come VUPIICS con i plugin spenti, S2b5).
	var testo_script := _leggi_testo(f_script)
	if plugin_attivi:
		testo_script = _riscrivi_createobject(testo_script)
	_testo_script = testo_script
	_caricato = true
	return true


## Stessa riscrittura di VPXPluginAPIImpl::ApplyScriptCOMObjectOverrides (VPXPluginAPIImpl.cpp 480-505): regex
## CreateObject\(\s*"(.*)"\s*\) senza distinzione di maiuscole; se la classe (in minuscolo) è in CLASSI_PLUGIN
## diventa CreatePluginObject("classe"), altrimenti il testo resta com'era.
static func _riscrivi_createobject(testo: String) -> String:
	var re := RegEx.new()
	if re.compile("(?i)CreateObject\\(\\s*\"(.*)\"\\s*\\)") != OK:
		return testo
	var out := ""
	var da := 0
	while true:
		var m := re.search(testo, da)
		if m == null:
			break
		out += testo.substr(da, m.get_start() - da)
		var classe := m.get_string(1).to_lower()
		if CLASSI_PLUGIN.has(classe):
			out += "CreatePluginObject(\"%s\")" % classe
		else:
			out += m.get_string(0)
		da = m.get_end()
	out += testo.substr(da)
	return out


func _registra_parte(parte: int, nome: String, dati: Dictionary) -> void:
	var tipo := str(dati.get("$type", "parte"))
	var norm := {}
	for k in dati:
		var nk := _norm(str(k))
		if not norm.has(nk):
			norm[nk] = dati[k]
	_pezzi[parte] = {"nome": nome, "tipo": tipo, "dati": dati, "norm": norm}


func _json_ordinati(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.get_extension().to_lower() == "json":
			out.append(f)
	out.sort()
	return out


## File .json di una cartella nell'ordine dell'elenco di table.json («parts» o «collections»): i nomi elencati ma
## senza file si saltano e si annotano; i file non elencati vanno in coda, in ordine di nome. Elenco assente → tutti
## i file in ordine di nome (come prima di S2b3).
func _file_per_lista(dir: String, elenco, etichetta: String) -> Array:
	var disponibili: Array = _json_ordinati(dir)
	var per_nome_basso := {}
	for f in disponibili:
		var l := str(f).get_basename().to_lower()
		if not per_nome_basso.has(l):
			per_nome_basso[l] = f
	var out: Array = []
	var usati := {}
	if elenco is Array:
		for x in (elenco as Array):
			var nome := str(x)
			var l2 := nome.to_lower()
			if usati.has(l2):
				continue
			if per_nome_basso.has(l2):
				out.append(per_nome_basso[l2])
				usati[l2] = true
			else:
				_errore("%s elencato in table.json ma senza file: %s" % [etichetta, nome])
	for f in disponibili:
		var l3 := str(f).get_basename().to_lower()
		if not usati.has(l3):
			out.append(f)
			usati[l3] = true
	return out


## Esegue script.vbs e accende gli eventi Init come VUPIICS (player.cpp 1001-1013): anche se lo script ha dato
## errore si continua; poi <nome tavolo>_Init, poi per ogni pezzo nell'ordine di table.json["parts"] <Nome>_Init
## e, per i tipi di TIPI_ANIMATE, <Nome>_Animate subito dopo. Ogni errore si annota e si continua; una Sub che non
## esiste non è un errore. Restituisce true se non ci sono errori (come rapporto()["ok"]).
func avvia() -> bool:
	_avvio_ok = false
	if not _caricato or _motore == null:
		_errore("script non caricato")
		return false
	var ok_esegui: bool = _motore.script_esegui(_testo_script)
	_raccogli_uscita()
	if not ok_esegui:
		var e: String = _motore.script_errore()
		_n_errore_script()
		_errore("script.vbs: " + (e if e != "" else "esecuzione fallita"))
	# FireVoidEvent(Init) del tavolo, poi dei pezzi (con Animate per i tipi previsti), senza fermarsi agli errori.
	_chiama_se_esiste(_nome_tavolo + "_Init")
	for parte in _ordine_pezzi:
		if not _pezzi.has(parte):
			continue
		var p: Dictionary = _pezzi[parte]
		var nome_p: String = str(p["nome"])
		_chiama_se_esiste(nome_p + "_Init")
		if TIPI_ANIMATE.has(str(p["tipo"]).to_lower()):
			_chiama_se_esiste(nome_p + "_Animate")
	_avvio_ok = _errori.is_empty()
	return _avvio_ok


func _chiama_se_esiste(nome_sub: String) -> void:
	var ok: bool = _motore.script_chiama_args(nome_sub, [])
	_raccogli_uscita()
	if ok:
		_init_chiamate += 1
		return
	var e: String = _motore.script_errore()
	if e != "":
		_n_errore_script()
		_errore("%s: %s" % [nome_sub, e])


func _n_errore_script() -> void:
	_errori_script += 1


func _raccogli_uscita() -> void:
	for r in _motore.script_uscita():
		_uscita.append(str(r))


## Risposta al motore VBScript per ogni membro richiesto dallo script.
## modo: 0 lettura, 1 scrittura (valore in args[0]), 2 metodo, 3 «esiste questo nome?» (solo globale).
func _chiamata(parte: int, membro: String, modo: int, args: Array) -> Array:
	var m := membro.to_lower()
	# ---- oggetto globale (parte 0)
	if parte == 0:
		# S2b6: le costanti dell'API di script di VPX (SeqRandom, LightStateOn, ...) sono nomi dell'oggetto globale
		# (in VUPIICS GetIDsOfNames di ScriptGlobalTable). Esistenza e lettura rispondono col valore, in permissiva e
		# in severa, e NON si contano in uso. Una variabile dello script con lo stesso nome ha la precedenza (VBScript
		# la trova prima e non chiede nulla all'oggetto globale).
		if (modo == 3 or modo == 0) and COSTANTI_VPX.VALORI.has(m):
			if modo == 3:
				return [true]
			return [true, int(COSTANTI_VPX.VALORI[m])]
		if modo == 3:
			# Controllo di esistenza: NON è una chiamata, non si conta.
			return [_globali_set.has(m)]
		_conta("globale", m, modo)
		if m == "gettextfile":
			return [true, _get_text_file(args)]
		if m == "createpluginobject":
			return _crea_oggetto_plugin(args)
		if severo:
			return [false]
		return [true, null]
	# ---- raccolte
	if _raccolte.has(parte):
		var r: Dictionary = _raccolte[parte]
		_conta(str(r["tipo"]), m, modo)
		var parti: Array = r["parti"]
		if m == "count" and modo != 1:
			return [true, parti.size()]
		if (m == "item" or m == "_valore") and args.size() >= 1:
			var i := int(args[0])
			if i < 0 or i >= parti.size():
				return [false]
			return [true, {"parte": int(parti[i])}]
		if severo:
			return [false]
		return [true, null]
	# ---- pezzi (tavolo compreso)
	if _pezzi.has(parte):
		var p: Dictionary = _pezzi[parte]
		_conta(str(p["tipo"]), m, modo)
		if modo == 1:
			if m == "name":
				return [true]
			_memoria["%d:%s" % [parte, m]] = args[0] if args.size() > 0 else null
			return [true]
		if m == "name":
			return [true, p["nome"]]
		if modo == 0:
			var chiave := "%d:%s" % [parte, m]
			if _memoria.has(chiave):
				return [true, _memoria[chiave]]
			var norm: Dictionary = p["norm"]
			var nk := _norm(m)
			if norm.has(nk):
				return [true, norm[nk]]
		# metodi, proprietà sconosciute: permissivo o severo
		if severo:
			return [false]
		return [true, null]
	# ---- oggetti muti dei plugin (S2b4 + S2b5): parte nuova, tipo «plugin:<classe>», uso
	# «plugin.<classe>.<membro>» sempre con la classe d'origine (anche per gli oggetti figli).
	if _plugin.has(parte):
		var pl: Dictionary = _plugin[parte]
		var classe_pl := str(pl["classe"])
		_conta("plugin." + classe_pl, m, modo)
		var chiave_pl := "%d:%s" % [parte, m]
		if modo == 1:
			_memoria[chiave_pl] = args[0] if args.size() > 0 else null
			return [true]
		# Proprietà già scritta: si rilegge uguale (anche se richiamata come metodo).
		if _memoria.has(chiave_pl) and (modo == 0 or modo == 2):
			return [true, _memoria[chiave_pl]]
		if severo:
			return [false]
		# Valore predefinito (DISPID_VALUE → membro «_valore») di un oggetto muto: vuoto (tipo 0), così
		# `If x Then` e `x = ""` non danno errore.
		if m == "_valore":
			return [true, null]
		if modo == 3:
			return [true]
		# S2b5: in permissiva un membro letto o un metodo chiamato sconosciuto restituisce un NUOVO oggetto muto
		# figlio della stessa classe d'origine (catena: F.NewGroup(...).AddActor ...).
		var figlia := _nuovo_oggetto_muto(classe_pl)
		if figlia < 0:
			return [true, null]
		return [true, {"parte": figlia}]
	# parte sconosciuta
	if severo:
		return [false]
	return [true, null]


## Crea una parte nuova muta per un oggetto dei plugin (radice o figlio a catena), con la sua classe d'origine.
## Oltre MAX_OGGETTI_MUTI_PLUGIN per caricamento risponde -1 e annota UNA volta l'errore.
func _nuovo_oggetto_muto(classe: String) -> int:
	if _plugin.size() >= MAX_OGGETTI_MUTI_PLUGIN:
		_errore("troppi oggetti muti dei plugin")
		return -1
	var parte := _prossima_parte
	_prossima_parte += 1
	_plugin[parte] = {"classe": classe}
	return parte


## CreatePluginObject("classe"): come VPXPluginAPIImpl::CreateCOMPluginObject, crea (una volta per chiamata) una parte
## nuova muta per una classe registrata; classe non registrata → [false] (nessun oggetto). Restituisce l'oggetto
## come {"parte": n}, come fanno le raccolte. Oltre il limite degli oggetti muti → vuoto.
func _crea_oggetto_plugin(args: Array) -> Array:
	var classe := ""
	if args.size() >= 1 and args[0] != null:
		classe = str(args[0]).to_lower()
	if not CLASSI_PLUGIN.has(classe):
		return [false]
	var parte := _nuovo_oggetto_muto(classe)
	if parte < 0:
		return [true, null]
	if not _oggetti_plugin.has(classe):
		_oggetti_plugin.append(classe)
	return [true, {"parte": parte}]


## GetTextFile(nome): cerca senza maiuscole/minuscole prima nel pack, poi in ognuna di cartelle_script.
## Restituisce il testo (UTF-8 se valido, altrimenti latin-1 byte per byte); non trovato → "" e nota negli errori.
func _get_text_file(args: Array) -> String:
	var nome := ""
	if args.size() >= 1 and args[0] != null:
		nome = str(args[0])
	if nome == "":
		return ""
	for c in [_pack] + _cartelle_script:
		var base := str(c)
		if base == "":
			continue
		var trovato := _risolvi_file(base, nome)
		if trovato != "":
			_file_letti.append(nome)
			return _leggi_testo(trovato)
	if not _file_mancanti.has(nome.to_lower()):
		_file_mancanti[nome.to_lower()] = true
		_errore("GetTextFile: file non trovato: %s" % nome)
	return ""


## Risolve un percorso relativo dentro base cercando i nomi senza maiuscole/minuscole.
static func _risolvi_file(base: String, rel: String) -> String:
	var cur := base
	for pezzo in rel.replace("\\", "/").split("/", false):
		if pezzo == ".":
			continue
		if pezzo == "..":
			cur = cur.path_join(pezzo).simplify_path()
			continue
		if not DirAccess.dir_exists_absolute(cur):
			return ""
		var esatto := cur.path_join(pezzo)
		if FileAccess.file_exists(esatto) or DirAccess.dir_exists_absolute(esatto):
			cur = esatto
			continue
		var d := DirAccess.open(cur)
		if d == null:
			return ""
		var l := pezzo.to_lower()
		var trov := ""
		for f in d.get_files():
			if f.to_lower() == l:
				trov = cur.path_join(f)
				break
		if trov == "":
			for s in d.get_directories():
				if s.to_lower() == l:
					trov = cur.path_join(s)
					break
		if trov == "":
			return ""
		cur = trov
	return cur if FileAccess.file_exists(cur) else ""


## Testo di un file: UTF-8 se i byte sono UTF-8 validi (BOM tolto), altrimenti latin-1 byte per byte.
static func _leggi_testo(percorso: String) -> String:
	var b := FileAccess.get_file_as_bytes(percorso)
	if _utf8_valido(b):
		var s := b.get_string_from_utf8()
		if s.begins_with(String.chr(0xFEFF)):
			s = s.substr(1)
		return s
	var out := ""
	for x in b:
		out += String.chr(x)
	return out


## Vero se tutti i byte sono una sequenza UTF-8 valida (niente surrogati, niente overlong, niente > U+10FFFF).
static func _utf8_valido(b: PackedByteArray) -> bool:
	var i := 0
	var n := b.size()
	while i < n:
		var c := b[i]
		if c < 0x80:
			i += 1
			continue
		var k := 0
		var minv := 0
		if c >= 0xC2 and c <= 0xDF:
			k = 1
			minv = 0x80
		elif c >= 0xE0 and c <= 0xEF:
			k = 2
			minv = 0x800
		elif c >= 0xF0 and c <= 0xF4:
			k = 3
			minv = 0x10000
		else:
			return false
		if i + k >= n:
			return false
		var cp := c & (0x7F >> k)
		for j in range(1, k + 1):
			var cc := b[i + j]
			if cc < 0x80 or cc > 0xBF:
				return false
			cp = (cp << 6) | (cc & 0x3F)
		if cp < minv or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF):
			return false
		i += k + 1
	return true


static func _norm(s: String) -> String:
	return s.to_lower().replace("_", "")


func _conta(tipo: String, membro: String, modo: int) -> void:
	var k := "%s.%s:%d" % [tipo, membro, modo]
	_uso[k] = int(_uso.get(k, 0)) + 1


func _errore(testo: String) -> void:
	if not testo in _errori:
		_errori.append(testo)


## Rapporto completo: {"ok", "errori", "errori_script", "init_chiamate", "uscita", "uso", "pezzi", "raccolte",
## "file_letti", "oggetti_plugin"}.
func rapporto() -> Dictionary:
	return {
		"ok": _avvio_ok and _errori.is_empty(),
		"errori": _errori.duplicate(),
		"errori_script": _errori_script,
		"init_chiamate": _init_chiamate,
		"uscita": _uscita.duplicate(),
		"uso": _uso.duplicate(),
		"pezzi": _n_pezzi,
		"raccolte": _n_raccolte,
		"file_letti": _file_letti.duplicate(),
		"oggetti_plugin": _oggetti_plugin.duplicate(),
	}
