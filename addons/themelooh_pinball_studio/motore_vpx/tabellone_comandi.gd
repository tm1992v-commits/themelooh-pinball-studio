# SPDX-License-Identifier: GPL-3.0-or-later
## Comandi del tabellone per gli script dei tavoli: traduce oggetti numerici (parti) e membri COM
## nella scena del tabellone (grafica/tabellone/scena.gd). La tabella const TABELLA fa da unico
## punto di verita' genere -> membro -> funzione; le figure uguali (stessa risorsa) sono condivise.

extends RefCounted

const Scena = preload("res://addons/themelooh_pinball_studio/grafica/tabellone/scena.gd")
const Segmenti = preload("res://addons/themelooh_pinball_studio/grafica/tabellone/segmenti.gd")

const TABELLA := {
	"tabellone": {
		"width": {"f": "_h_tb_dim", "t": "rw", "c": "width"},
		"height": {"f": "_h_tb_dim", "t": "rw", "c": "height"},
		"run": {"f": "_h_tb_campo", "t": "rw", "c": "run"},
		"show": {"f": "_h_tb_campo", "t": "rw", "c": "show"},
		"clear": {"f": "_h_tb_campo", "t": "rw", "c": "clear"},
		"gamename": {"f": "_h_tb_campo", "t": "rw", "c": "game_name"},
		"tablefile": {"f": "_h_tb_campo", "t": "rw", "c": "table_file"},
		"projectfolder": {"f": "_h_tb_campo", "t": "rw", "c": "project_folder"},
		"color": {"f": "_h_tb_campo", "t": "rw", "c": "color"},
		"rendermode": {"f": "_h_tb_campo", "t": "rw", "c": "render_mode"},
		"version": {"f": "_h_costante", "t": "r", "v": 1009},
		"segments": {"f": "_h_tb_segments", "t": "rw"},
		"stage": {"f": "_h_tb_stage", "t": "r"},
		"lockrenderthread": {"f": "_h_tb_lock", "t": "fn", "d": 1},
		"unlockrenderthread": {"f": "_h_tb_lock", "t": "fn", "d": -1},
		"newgroup": {"f": "_h_new", "t": "fn", "g": "gruppo"},
		"newlabel": {"f": "_h_new", "t": "fn", "g": "testo"},
		"newframe": {"f": "_h_new", "t": "fn", "g": "cornice"},
		"newimage": {"f": "_h_new", "t": "fn", "g": "immagine"},
		"newvideo": {"f": "_h_new", "t": "fn", "g": "video"},
		"newfont": {"f": "_h_newfont", "t": "fn"},
	},
	"pezzo": {
		"name": {"f": "_h_pz_campo", "t": "rw", "c": "nome", "k": "str"},
		"x": {"f": "_h_pz_xy", "t": "rw", "c": 0},
		"y": {"f": "_h_pz_xy", "t": "rw", "c": 1},
		"width": {"f": "_h_pz_wh", "t": "rw", "c": 0},
		"height": {"f": "_h_pz_wh", "t": "rw", "c": 1},
		"visible": {"f": "_h_pz_campo", "t": "rw", "c": "visibile", "k": "bool"},
		"setbounds": {"f": "_h_pz_setbounds", "t": "fn"},
		"setposition": {"f": "_h_pz_setposition", "t": "fn"},
		"setsize": {"f": "_h_pz_setsize", "t": "fn"},
		"setalignedposition": {"f": "_h_pz_allinea", "t": "fn"},
		"actionfactory": {"f": "_h_pz_fabbrica", "t": "r"},
		"addaction": {"f": "_h_pz_addaction", "t": "fn"},
		"clearactions": {"f": "_h_pz_clearactions", "t": "fn"},
	},
	"gruppo": {
		"clip": {"f": "_h_pz_campo", "t": "rw", "c": "taglio", "k": "bool"},
		"childcount": {"f": "_h_gr_figli", "t": "r"},
		"addactor": {"f": "_h_gr_add", "t": "fn", "c": 1},
		"removeactor": {"f": "_h_gr_add", "t": "fn", "c": -1},
		"removeall": {"f": "_h_gr_svuota", "t": "fn"},
		"haschild": {"f": "_h_gr_haschild", "t": "fn"},
		"getgroup": {"f": "_h_gr_get", "t": "fn", "g": "gruppo"},
		"getlabel": {"f": "_h_gr_get", "t": "fn", "g": "testo"},
		"getimage": {"f": "_h_gr_get", "t": "fn", "g": "immagine"},
		"getvideo": {"f": "_h_gr_get", "t": "fn", "g": "video"},
		"getframe": {"f": "_h_gr_get", "t": "fn", "g": "cornice"},
	},
	"testo": {
		"text": {"f": "_h_tx_text", "t": "rw"},
		"font": {"f": "_h_tx_font", "t": "rw"},
	},
	"immagine": {
		"bitmap": {"f": "_h_im_bitmap", "t": "rw"},
	},
	"video": {
		"bitmap": {"f": "_h_im_bitmap", "t": "rw"},
	},
	"cornice": {
		"thickness": {"f": "_h_pz_campo", "t": "rw", "c": "spessore", "k": "int"},
		"bordercolor": {"f": "_h_cn_colore", "t": "rw", "c": "colore"},
		"fill": {"f": "_h_pz_campo", "t": "rw", "c": "piena", "k": "bool"},
		"fillcolor": {"f": "_h_cn_colore", "t": "rw", "c": "colore_dentro"},
	},
	"figura": {},
	"carattere": {},
	"fabbrica": {
		"moveto": {"f": "_h_fb_mossa", "t": "fn", "tipo": "vai"},
		"wait": {"f": "_h_fb_mossa", "t": "fn", "tipo": "attesa"},
		"sequence": {"f": "_h_fb_mossa", "t": "fn", "tipo": "fila"},
		"repeat": {"f": "_h_fb_mossa", "t": "fn", "tipo": "ripeti"},
	},
	"mossa": {
		"add": {"f": "_h_mo_add", "t": "fn"},
	},
}

var _nuova_parte: Callable
var _cartella := ""
var _oggetti: Dictionary = {}
var _tabelloni: Array = []
## F7: questa chiamata si puo' ricordare (stessa risposta finche' la struttura non cambia).
var ricordabile := false
## F7: questa chiamata non cambia nessuna risposta (lock/unlock del disegno).
var neutro := false
## F7: scritta una figura diversa: cambiano solo le risposte di questo oggetto, e riscrivere la stessa non fa niente.
var solo_questo := false
var _figure: Dictionary = {}
var _avvisate: Dictionary = {}
var _elenchi: Dictionary = {}
var _ultimo: Dictionary = {}
var _ultimo_tab = null
var _frame_id := 0
var _rx_grande: RegEx = null

func prepara(nuova_parte: Callable, cartella_immagini: String) -> void:
	_nuova_parte = nuova_parte
	_cartella = cartella_immagini
	_oggetti = {}
	_tabelloni = []
	_figure = {}
	_avvisate = {}
	_elenchi = {}
	_ultimo = {}
	_ultimo_tab = null
	_frame_id = 0

func crea() -> int:
	var scena = Scena.new()
	var tb := {
		"tipo": "tabellone", "parte": 0, "scena": scena, "stage_sid": 1, "stage_parte": 0,
		"parti_pezzo": {}, "fabbriche": {},
		"width": 128, "height": 32, "run": false, "show": true, "clear": false,
		"game_name": "", "table_file": "", "project_folder": "", "color": 0,
		"render_mode": 0, "segments": [], "blocco": 0, "font_default": 0,
		"memoria": {}, "font_memoria": {},
	}
	var sid := scena.nuovo("gruppo", "Stage")
	scena.metti(sid, "dim", Vector2(128, 32))
	scena.pulisci = false
	scena.sporca = true
	tb["stage_sid"] = sid
	var ptab: int = int(_nuova_parte.call())
	tb["parte"] = ptab
	_oggetti[ptab] = tb
	var pp: int = int(_nuova_parte.call())
	_oggetti[pp] = {"tipo": "pezzo", "tab": tb, "sid": sid, "genere": "gruppo",
		"fabbrica": 0, "figura": 0, "font": 0, "bitmap": "", "mem_chiave": "", "mem_parte": 0}
	tb["parti_pezzo"][sid] = pp
	tb["stage_parte"] = pp
	var fcar := {"grande": false, "colore": Color.WHITE, "bordo": 0, "colore_bordo": Color.BLACK}
	var pf: int = int(_nuova_parte.call())
	_oggetti[pf] = {"tipo": "carattere", "tab": tb, "car": fcar}
	tb["font_default"] = pf
	_tabelloni.append(tb)
	return ptab

func ha(parte: int) -> bool:
	return _oggetti.has(parte)

func chiama(parte: int, membro: String, modo: int, args: Array) -> Array:
	ricordabile = false
	neutro = false
	solo_questo = false
	if not _oggetti.has(parte):
		return [false]
	var obj: Dictionary = _oggetti[parte]
	var chiave := membro.to_lower()
	if chiave == "_valore":
		if modo == 3:
			return [true]
		if modo == 0:
			return [true, null]
		return [false]
	if modo == 1 and args.is_empty():
		return [false]
	var voce = _voce(obj, chiave)
	if modo == 3:
		return [true] if voce != null else [false]
	if voce == null:
		return [false]
	var t: String = voce["t"]
	match t:
		"fn":
			if modo != 2 and not (modo == 0 and args.is_empty()):
				return [false]
		"r":
			if modo == 1 or (modo == 2 and not args.is_empty()):
				return [false]
			if modo != 0 and modo != 2:
				return [false]
		"w":
			if modo != 1:
				return [false]
		"rw":
			if modo == 2 and not args.is_empty():
				return [false]
			if modo != 0 and modo != 1 and modo != 2:
				return [false]
		_:
			return [false]
	var aveva_mem := false
	if obj["tipo"] == "pezzo" and (modo == 1 or t == "fn"):
		aveva_mem = str(obj.get("mem_chiave", "")) != ""
		_sgancia(obj)
	var ris: Array = call(voce["f"], obj, modo, args, voce)
	if aveva_mem:
		ricordabile = false
		solo_questo = false
	return ris

func avanza(secondi: float) -> void:
	for tb in _tabelloni:
		tb["scena"].avanza(secondi)

func struttura_totale() -> int:
	var s := 0
	for tb in _tabelloni:
		s += int(tb["scena"].struttura)
	return s

func immagine() -> Dictionary:
	var tb = null
	for i in range(_tabelloni.size() - 1, -1, -1):
		var t: Dictionary = _tabelloni[i]
		if t["run"] and t["show"]:
			tb = t
			break
	if tb == null:
		return {}
	if int(tb["blocco"]) > 0:
		return _ultimo
	if is_same(tb, _ultimo_tab) and not tb["scena"].sporca:
		return _ultimo
	var modo := int(tb["render_mode"])
	var img: Image
	if modo == 3:
		img = Segmenti.disegna(tb["segments"], Color.WHITE)
		tb["scena"].sporca = false
	else:
		img = tb["scena"].componi()
	var formato := 1
	var dati: PackedByteArray
	if modo == 2:
		formato = 2
		dati = img.get_data()
	else:
		dati = _in_rf(img)
	_frame_id += 1
	_ultimo_tab = tb
	_ultimo = {"larghezza": img.get_width(), "altezza": img.get_height(), "formato": formato,
		"frame_id": _frame_id, "dati": dati}
	return _ultimo

func _in_rf(img: Image) -> PackedByteArray:
	var c: Image = img.duplicate()
	c.convert(Image.FORMAT_L8)
	c.convert(Image.FORMAT_RF)
	if c.get_format() == Image.FORMAT_RF:
		return c.get_data()
	var l: Image = img.duplicate()
	l.convert(Image.FORMAT_L8)
	var b := l.get_data()
	var f := PackedFloat32Array()
	f.resize(b.size())
	for i in b.size():
		f[i] = float(b[i]) / 255.0
	return f.to_byte_array()

func _voce(obj: Dictionary, chiave: String):
	var tipo: String = obj["tipo"]
	var base: Dictionary = TABELLA.get(tipo, {})
	if base.has(chiave):
		return base[chiave]
	if tipo == "pezzo":
		var sg: Dictionary = TABELLA.get(obj["genere"], {})
		if sg.has(chiave):
			return sg[chiave]
		var bp: Dictionary = TABELLA["pezzo"]
		if bp.has(chiave):
			return bp[chiave]
	return null

func _arg(args: Array, i: int, def: Variant = null) -> Variant:
	return args[i] if i < args.size() else def

func _crea_pezzo(tb: Dictionary, genere_scena: String, genere: String, nome: String) -> int:
	var sid: int = tb["scena"].nuovo(genere_scena, nome)
	var p: int = int(_nuova_parte.call())
	_oggetti[p] = {"tipo": "pezzo", "tab": tb, "sid": sid, "genere": genere,
		"fabbrica": 0, "figura": 0, "font": 0, "bitmap": "", "mem_chiave": "", "mem_parte": 0}
	tb["parti_pezzo"][sid] = p
	return p

func _sgancia(obj: Dictionary) -> void:
	var k: String = str(obj.get("mem_chiave", ""))
	if k == "":
		return
	var mem: Dictionary = obj["tab"].get("memoria", {})
	if int(mem.get(k, 0)) == int(obj.get("mem_parte", 0)):
		mem.erase(k)
	obj["mem_chiave"] = ""
	obj["mem_parte"] = 0

func _num(v: Variant) -> float:
	if v == null:
		return 0.0
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return float(v)
		TYPE_BOOL:
			return -1.0 if bool(v) else 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			var s := str(v).strip_edges()
			if s.is_valid_float():
				return s.to_float()
			return 0.0
	return 0.0

func _vero(v: Variant) -> bool:
	if v == null:
		return false
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return float(v) != 0.0
		TYPE_BOOL:
			return bool(v)
		TYPE_STRING, TYPE_STRING_NAME:
			var s := str(v).strip_edges()
			if s.is_valid_float():
				return s.to_float() != 0.0
			return false
	return false

func _testo(v: Variant) -> String:
	if v == null:
		return ""
	match typeof(v):
		TYPE_STRING, TYPE_STRING_NAME:
			return str(v)
		TYPE_INT:
			return str(int(v))
		TYPE_FLOAT:
			if is_equal_approx(float(v), round(float(v))):
				return str(int(round(float(v))))
			return str(float(v))
		TYPE_BOOL:
			return str(v)
	return ""

func _colore(n) -> Color:
	var i: int = int(_num(n))
	return Color8(i & 0xff, (i >> 8) & 0xff, (i >> 16) & 0xff)

func _num_colore(c: Color) -> int:
	return c.r8 + c.g8 * 256 + c.b8 * 65536

func _grande(risorsa: String) -> bool:
	if _rx_grande == null:
		_rx_grande = RegEx.new()
		_rx_grande.compile("(\\d+)\\.fnt$")
	var m := _rx_grande.search(risorsa.to_lower())
	if m == null:
		return false
	return int(m.get_string(1)) > 7

# --- tabellone ---

func _h_tb_dim(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var scena = obj["scena"]
	var sid: int = obj["stage_sid"]
	if modo == 1:
		var dim: Vector2 = scena.leggi(sid, "dim")
		var val: int = int(_num(_arg(args, 0, 0)))
		if v["c"] == "width":
			dim.x = val
		else:
			dim.y = val
		scena.metti(sid, "dim", dim)
		obj[v["c"]] = val
		return [true]
	var d2: Vector2 = scena.leggi(sid, "dim")
	return [true, int(d2.x) if v["c"] == "width" else int(d2.y)]

func _h_tb_campo(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var c: String = v["c"]
	if modo == 1:
		var val
		match c:
			"run", "show", "clear":
				val = _vero(_arg(args, 0, null))
			"color", "render_mode":
				val = int(_num(_arg(args, 0, 0)))
			_:
				val = _testo(_arg(args, 0, ""))
		if obj[c] == val:
			return [true]
		obj[c] = val
		if c == "clear":
			obj["scena"].pulisci = val
			obj["scena"].sporca = true
		elif c == "render_mode":
			obj["scena"].sporca = true
		return [true]
	return [true, obj[c]]

func _h_costante(_obj: Dictionary, _modo: int, _args: Array, v: Dictionary) -> Array:
	return [true, v["v"]]

func _h_tb_segments(obj: Dictionary, modo: int, args: Array, _v: Dictionary) -> Array:
	if modo == 1:
		var el = _arg(args, 0, null)
		var out: Array = []
		var t := typeof(el)
		if el is Array or t == TYPE_PACKED_BYTE_ARRAY or t == TYPE_PACKED_INT32_ARRAY \
				or t == TYPE_PACKED_INT64_ARRAY or t == TYPE_PACKED_FLOAT32_ARRAY \
				or t == TYPE_PACKED_FLOAT64_ARRAY:
			for x in el:
				out.append(int(_num(x)))
		if out != obj["segments"]:
			obj["segments"] = out
			obj["scena"].sporca = true
		return [true]
	return [true, obj["segments"].duplicate()]

func _h_tb_stage(obj: Dictionary, _modo: int, _args: Array, _v: Dictionary) -> Array:
	return [true, {"parte": obj["stage_parte"]}]

func _h_tb_lock(obj: Dictionary, _modo: int, _args: Array, v: Dictionary) -> Array:
	obj["blocco"] = max(0, int(obj["blocco"]) + int(v["d"]))
	neutro = true
	return [true]

func _h_new(obj: Dictionary, _modo: int, args: Array, v: Dictionary) -> Array:
	var g: String = v["g"]
	var nome := _testo(_arg(args, 0, ""))
	var scena = obj["scena"]
	match g:
		"gruppo":
			return [true, {"parte": _crea_pezzo(obj, "gruppo", "gruppo", nome)}]
		"cornice":
			return [true, {"parte": _crea_pezzo(obj, "cornice", "cornice", nome)}]
		"testo":
			var p := _crea_pezzo(obj, "testo", "testo", nome)
			var desc: Dictionary = _oggetti[p]
			var car = _arg(args, 1, null)
			if car is Dictionary and car.has("parte"):
				var pc: int = int(_num(car["parte"]))
				if _oggetti.has(pc):
					var dc: Dictionary = _oggetti[pc]
					if dc["tipo"] == "carattere":
						scena.metti_carattere(desc["sid"], dc["car"].duplicate())
						desc["font"] = pc
			if desc["font"] == 0:
				desc["font"] = obj["font_default"]
				scena.metti_carattere(desc["sid"], _oggetti[obj["font_default"]]["car"].duplicate())
			scena.metti_testo(desc["sid"], _testo(_arg(args, 2, "")))
			return [true, {"parte": p}]
		"immagine", "video":
			var ris := _testo(_arg(args, 1, ""))
			var fig := _figura(obj, ris)
			if fig.has("niente"):
				return [true, {"niente": true}]
			var chiave_mem: String = g + "|" + ris
			if nome == "":
				var mem: Dictionary = obj["memoria"]
				if mem.has(chiave_mem):
					var pm: int = int(mem[chiave_mem])
					if _oggetti.has(pm):
						var dm0: Dictionary = _oggetti[pm]
						var sc0 = dm0["tab"]["scena"]
						if dm0["tipo"] == "pezzo" and sc0.pezzi.has(dm0["sid"]) and int(sc0.pezzi[dm0["sid"]]["padre"]) == 0:
							ricordabile = true
							return [true, {"parte": pm}]
					mem.erase(chiave_mem)
			var p2 := _crea_pezzo(obj, "immagine", g, nome)
			var d2: Dictionary = _oggetti[p2]
			var fdesc: Dictionary = _oggetti[int(fig["parte"])]
			d2["figura"] = int(fig["parte"])
			d2["bitmap"] = ris
			scena.metti_figura(d2["sid"], fdesc["img"], true)
			if nome == "":
				obj["memoria"][chiave_mem] = p2
				d2["mem_chiave"] = chiave_mem
				d2["mem_parte"] = p2
			return [true, {"parte": p2}]
	return [false]

func _h_newfont(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var ris := _testo(_arg(args, 0, ""))
	var c1: int = int(_num(_arg(args, 1, 16777215)))
	var c2: int = int(_num(_arg(args, 2, 0)))
	var c3: int = int(_num(_arg(args, 3, 0)))
	var chiave: String = "%s|%d|%d|%d" % [ris, c1, c2, c3]
	var fm: Dictionary = obj.get("font_memoria", {})
	if fm.has(chiave):
		return [true, {"parte": int(fm[chiave])}]
	var car := {
		"grande": _grande(ris),
		"colore": _colore(c1),
		"bordo": c3,
		"colore_bordo": _colore(c2),
	}
	var p: int = int(_nuova_parte.call())
	_oggetti[p] = {"tipo": "carattere", "tab": obj, "car": car}
	fm[chiave] = p
	obj["font_memoria"] = fm
	return [true, {"parte": p}]

# --- pezzi ---

func _h_pz_campo(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	var c: String = v["c"]
	if modo == 1:
		var val
		var k: String = v.get("k", "str")
		if k == "bool":
			val = _vero(_arg(args, 0, null))
		elif k == "int":
			val = int(_num(_arg(args, 0, 0)))
		else:
			val = _testo(_arg(args, 0, ""))
		scena.metti(sid, c, val)
		return [true]
	return [true, scena.leggi(sid, c)]

func _h_pz_xy(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	var pos: Vector2 = scena.leggi(sid, "pos")
	if modo == 1:
		var val := _num(_arg(args, 0, 0))
		if int(v["c"]) == 0:
			pos.x = val
		else:
			pos.y = val
		scena.metti(sid, "pos", pos)
		return [true]
	return [true, pos.x if int(v["c"]) == 0 else pos.y]

func _h_pz_wh(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	var dim: Vector2 = scena.leggi(sid, "dim")
	if modo == 1:
		var val := _num(_arg(args, 0, 0))
		if int(v["c"]) == 0:
			dim.x = val
		else:
			dim.y = val
		scena.metti(sid, "dim", dim)
		return [true]
	return [true, dim.x if int(v["c"]) == 0 else dim.y]

func _h_pz_setbounds(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	scena.metti(sid, "pos", Vector2(_num(_arg(args, 0, 0)), _num(_arg(args, 1, 0))))
	scena.metti(sid, "dim", Vector2(_num(_arg(args, 2, 0)), _num(_arg(args, 3, 0))))
	return [true]

func _h_pz_setposition(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	scena.metti(sid, "pos", Vector2(_num(_arg(args, 0, 0)), _num(_arg(args, 1, 0))))
	return [true]

func _h_pz_setsize(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	scena.metti(sid, "dim", Vector2(_num(_arg(args, 0, 0)), _num(_arg(args, 1, 0))))
	return [true]

func _h_pz_allinea(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	scena.allinea(sid, _num(_arg(args, 0, 0)), _num(_arg(args, 1, 0)), int(_num(_arg(args, 2, 0))))
	return [true]

func _h_pz_fabbrica(obj: Dictionary, _modo: int, _args: Array, _v: Dictionary) -> Array:
	if int(obj.get("fabbrica", 0)) == 0:
		var p: int = int(_nuova_parte.call())
		_oggetti[p] = {"tipo": "fabbrica", "tab": obj["tab"], "pezzo": obj}
		obj["fabbrica"] = p
	return [true, {"parte": obj["fabbrica"]}]

func _h_pz_addaction(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var a = _arg(args, 0, null)
	if a is Dictionary and a.has("parte"):
		var pm: int = int(_num(a["parte"]))
		if _oggetti.has(pm):
			var dm: Dictionary = _oggetti[pm]
			if dm["tipo"] == "mossa":
				obj["tab"]["scena"].muovi(obj["sid"], dm["mossa"])
	return [true]

func _h_pz_clearactions(obj: Dictionary, _modo: int, _args: Array, _v: Dictionary) -> Array:
	obj["tab"]["scena"].ferma(obj["sid"])
	return [true]

# --- gruppo ---

func _h_gr_figli(obj: Dictionary, _modo: int, _args: Array, _v: Dictionary) -> Array:
	var figli: Array = obj["tab"]["scena"].leggi(obj["sid"], "figli")
	return [true, figli.size()]

func _h_gr_add(obj: Dictionary, _modo: int, args: Array, v: Dictionary) -> Array:
	var a = _arg(args, 0, null)
	if a is Dictionary and a.has("parte"):
		var pf: int = int(_num(a["parte"]))
		if _oggetti.has(pf):
			var df: Dictionary = _oggetti[pf]
			if df["tipo"] == "pezzo":
				if int(v["c"]) == 1:
					obj["tab"]["scena"].aggiungi(obj["sid"], df["sid"])
					_sgancia(df)
				else:
					obj["tab"]["scena"].togli(obj["sid"], df["sid"])
	return [true]

func _h_gr_svuota(obj: Dictionary, _modo: int, _args: Array, _v: Dictionary) -> Array:
	obj["tab"]["scena"].svuota(obj["sid"])
	return [true]

func _h_gr_haschild(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var nome := _testo(_arg(args, 0, ""))
	return [true, _cerca(obj["tab"], obj["sid"], nome, "") != 0]

func _h_gr_get(obj: Dictionary, _modo: int, args: Array, v: Dictionary) -> Array:
	var nome := _testo(_arg(args, 0, ""))
	var scena = obj["tab"]["scena"]
	var ric: Dictionary = obj["tab"].get("cerca", {})
	if int(ric.get("struttura", -1)) != int(scena.struttura):
		ric = {"struttura": int(scena.struttura), "trovati": {}}
		obj["tab"]["cerca"] = ric
	var chiave := "%d|%s|%s" % [obj["sid"], v["g"], nome]
	var sid := 0
	if ric["trovati"].has(chiave):
		sid = int(ric["trovati"][chiave])
	else:
		sid = _cerca(obj["tab"], obj["sid"], nome, v["g"])
		if sid != 0:
			ric["trovati"][chiave] = sid
	if sid == 0:
		ricordabile = true
		return [true, {"niente": true}]
	var p: int = obj["tab"]["parti_pezzo"].get(sid, 0)
	if p == 0:
		ricordabile = true
		return [true, {"niente": true}]
	ricordabile = true
	return [true, {"parte": p}]

func _cerca(tb: Dictionary, da: int, nome: String, genere: String) -> int:
	var scena = tb["scena"]
	if not scena.pezzi.has(da):
		return 0
	for f in scena.pezzi[da]["figli"]:
		if not scena.pezzi.has(f):
			continue
		if str(scena.pezzi[f]["nome"]) == nome:
			if genere == "":
				return f
			var p: int = tb["parti_pezzo"].get(f, 0)
			if p != 0 and _oggetti.has(p) and str(_oggetti[p]["genere"]) == genere:
				return f
		var r := _cerca(tb, f, nome, genere)
		if r != 0:
			return r
	return 0

# --- testo ---

func _h_tx_text(obj: Dictionary, modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	if modo == 1:
		scena.metti_testo(sid, _testo(_arg(args, 0, "")))
		return [true]
	return [true, scena.leggi(sid, "testo")]

func _h_tx_font(obj: Dictionary, modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	if modo == 1:
		var a = _arg(args, 0, null)
		var p := 0
		if a is Dictionary and a.has("parte"):
			var pc: int = int(_num(a["parte"]))
			if _oggetti.has(pc) and _oggetti[pc]["tipo"] == "carattere":
				p = pc
		if p == 0:
			p = obj["tab"]["font_default"]
		obj["font"] = p
		scena.metti_carattere(sid, _oggetti[p]["car"].duplicate())
		return [true]
	var pf := int(obj.get("font", 0))
	if pf == 0:
		pf = obj["tab"]["font_default"]
	return [true, {"parte": pf}]

# --- immagine / video ---

func _h_im_bitmap(obj: Dictionary, modo: int, args: Array, _v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	if modo == 1:
		var a = _arg(args, 0, null)
		var pf := 0
		if a is Dictionary and a.has("parte"):
			var pa: int = int(_num(a["parte"]))
			if _oggetti.has(pa) and _oggetti[pa]["tipo"] == "figura":
				pf = pa
		elif a is String:
			var fig := _figura(obj["tab"], a)
			if not fig.has("niente"):
				pf = int(fig["parte"])
				obj["bitmap"] = a
		if pf != 0:
			ricordabile = true
			solo_questo = int(obj.get("figura", 0)) != pf
			obj["figura"] = pf
			scena.metti_figura(sid, _oggetti[pf]["img"], false)
		return [true]
	ricordabile = true
	if int(obj.get("figura", 0)) == 0:
		return [true, {"niente": true}]
	return [true, {"parte": obj["figura"]}]

# --- cornice ---

func _h_cn_colore(obj: Dictionary, modo: int, args: Array, v: Dictionary) -> Array:
	var scena = obj["tab"]["scena"]
	var sid: int = obj["sid"]
	var c: String = v["c"]
	if modo == 1:
		scena.metti(sid, c, _colore(_arg(args, 0, 0)))
		return [true]
	return [true, _num_colore(scena.leggi(sid, c))]

# --- mosse ---

func _h_fb_mossa(obj: Dictionary, _modo: int, args: Array, v: Dictionary) -> Array:
	var tipo: String = v["tipo"]
	var m: Dictionary
	match tipo:
		"vai":
			m = {"tipo": "vai", "x": _num(_arg(args, 0, 0)), "y": _num(_arg(args, 1, 0)), "durata": _num(_arg(args, 2, 0))}
		"attesa":
			m = {"tipo": "attesa", "durata": _num(_arg(args, 0, 0))}
		"fila":
			m = {"tipo": "fila", "mosse": []}
		"ripeti":
			var a = _arg(args, 0, null)
			var base := {}
			if a is Dictionary and a.has("parte"):
				var pi: int = int(_num(a["parte"]))
				if _oggetti.has(pi):
					var dm: Dictionary = _oggetti[pi]
					if dm["tipo"] == "mossa":
						base = dm["mossa"]
			m = {"tipo": "ripeti", "mossa": base, "volte": int(_num(_arg(args, 1, 1)))}
		_:
			return [false]
	var p: int = int(_nuova_parte.call())
	_oggetti[p] = {"tipo": "mossa", "tab": obj["tab"], "mossa": m}
	return [true, {"parte": p}]

func _h_mo_add(obj: Dictionary, _modo: int, args: Array, _v: Dictionary) -> Array:
	var m: Dictionary = obj["mossa"]
	var a = _arg(args, 0, null)
	if m.has("mosse") and a is Dictionary and a.has("parte"):
		var pm: int = int(_num(a["parte"]))
		if _oggetti.has(pm):
			var dm: Dictionary = _oggetti[pm]
			if dm["tipo"] == "mossa":
				m["mosse"].append(dm["mossa"])
	return [true]

# --- figure ---

func _figura(tb: Dictionary, risorsa: String) -> Dictionary:
	if not risorsa.begins_with("VPX."):
		return {"niente": true}
	var parti := risorsa.split("&")
	var nome := str(parti[0]).substr(4)
	var dmd := false
	for i in range(1, parti.size()):
		if str(parti[i]).strip_edges().to_lower() == "dmd=2":
			dmd = true
	var cartella := _cartella
	if cartella == "":
		var tf := str(tb.get("table_file", ""))
		if tf != "":
			if not tf.begins_with("res://") and not tf.begins_with("user://") and not tf.is_absolute_path():
				tf = ProjectSettings.globalize_path("res://").path_join(tf)
			cartella = tf.get_base_dir().path_join("images")
	var chiave := (cartella + "|" + risorsa).to_upper()
	if _figure.has(chiave):
		var fp: int = _figure[chiave]
		if fp < 0:
			return {"niente": true}
		return {"parte": fp}
	var pieno := ""
	if cartella != "":
		pieno = _file_in(cartella, nome)
	if pieno != "":
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(pieno)) == OK:
			if dmd:
				img = _dmd(img)
			var p: int = int(_nuova_parte.call())
			_oggetti[p] = {"tipo": "figura", "tab": tb, "img": img}
			_figure[chiave] = p
			return {"parte": p}
	_figure[chiave] = -1
	var nome_chiave := nome.to_upper()
	if not _avvisate.has(nome_chiave):
		_avvisate[nome_chiave] = true
		push_warning("tabellone: figura non trovata " + nome)
	return {"niente": true}

func _file_in(cartella: String, nome: String) -> String:
	if not _elenchi.has(cartella):
		var elenco := {}
		var da := DirAccess.open(cartella)
		if da != null:
			da.list_dir_begin()
			var f := da.get_next()
			while f != "":
				if not da.current_is_dir():
					elenco[f.to_lower()] = f
				f = da.get_next()
			da.list_dir_end()
		_elenchi[cartella] = elenco
	var el: Dictionary = _elenchi[cartella]
	var base := nome.to_lower()
	for ext in [".png", ".jpg", ".jpeg", ".webp", ".bmp"]:
		if el.has(base + ext):
			return cartella.path_join(str(el[base + ext]))
	return ""

func _dmd(img: Image) -> Image:
	var src_img: Image = img.duplicate()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)
	var w := src_img.get_width()
	var h := src_img.get_height()
	var nw := w / 2
	var nh := h / 2
	var pari := w % 2 == 0 and h % 2 == 0
	var alpha := src_img.detect_alpha()
	if alpha == Image.ALPHA_NONE and pari:
		# figura tutta opaca: media 2x2 e *1.24 con funzioni native di Image
		# (adjust_bcs tronca invece di arrotondare: scarto <= 2 dal giro lento)
		src_img.shrink_x2()
		src_img.adjust_bcs(1.24, 1.0, 1.0)
		return src_img
	var tab := PackedInt32Array()
	tab.resize(1021)
	for s in 1021:
		var val := int(round(float(s) * 0.25 * 1.24))
		tab[s] = 255 if val > 255 else val
	if alpha != Image.ALPHA_NONE and pari:
		# trasparenza: colori con le funzioni native, alfa con lo stesso giro
		# di somme sui byte (la moltiplicazione per 1.24 tocca anche l'alfa)
		var colori: Image = src_img.duplicate()
		colori.shrink_x2()
		colori.adjust_bcs(1.24, 1.0, 1.0)
		var dst_a := colori.get_data()
		var src_a := src_img.get_data()
		for y in nh:
			var r0 := (y * 2) * w * 4
			var r1 := r0 + w * 4
			var d := y * nw * 4 + 3
			for x in nw:
				var i0 := r0 + x * 8 + 3
				var i1 := r1 + x * 8 + 3
				dst_a[d] = tab[src_a[i0] + src_a[i0 + 4] + src_a[i1] + src_a[i1 + 4]]
				d += 4
		colori.set_data(nw, nh, false, Image.FORMAT_RGBA8, dst_a)
		return colori
	var src := src_img.get_data()
	var dst := PackedByteArray()
	dst.resize(nw * nh * 4)
	for y in nh:
		for x in nw:
			var base_i := ((y * 2) * w + x * 2) * 4
			var sotto := ((y * 2 + 1) * w + x * 2) * 4
			for c in 4:
				var somma: int = src[base_i + c] + src[base_i + 4 + c] + src[sotto + c] + src[sotto + 4 + c]
				dst[(y * nw + x) * 4 + c] = tab[somma]
	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	out.set_data(nw, nh, false, Image.FORMAT_RGBA8, dst)
	return out
