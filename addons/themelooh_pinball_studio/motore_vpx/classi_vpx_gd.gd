# SPDX-License-Identifier: GPL-3.0-or-later
## Le classi vpx (magnete, piatto, impulso, prigioniera) per gli script dei tavoli in GDScript:
## il «compagno» non è un secondo motore di gioco: è un secondo INTERPRETE VBScript che esegue
## i nostri core.vbs/tps_*.vbs; la fisica è una sola, quella del tavolo.
## Il motore GDScript ci passa gli eventi e le chiamate; le proprietà e i metodi degli oggetti
## tornano al compagno come testo VBScript.
extends RefCounted

const PezzoGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/pezzo_gd.gd")
const CORE := "ExecuteGlobal GetTextFile(\"core.vbs\")"


## L'oggetto vpx restituito dalle quattro funzioni (magnete, piatto, impulso, prigioniera).
class Oggetto extends RefCounted:
	var _mod = null
	var _id := ""

	func _init(mod, id: String) -> void:
		_mod = mod
		_id = id

	func _get(proprieta):
		var p := str(proprieta)
		if p == "script" or p.begins_with("_"):
			return null
		return _mod._leggi(_id, p)

	func _set(proprieta, valore) -> bool:
		var p := str(proprieta)
		if p == "script" or p.begins_with("_"):
			return true
		return _mod._scrivi(_id, p, valore)

	func chiama(metodo: String, args := []):
		return _mod._chiama(_id, metodo, args)

	func AutoFire():
		return chiama("AutoFire")

	func Fire():
		return chiama("Fire")

	func Pullback():
		return chiama("Pullback")

	func PullbackandRetract():
		return chiama("PullbackandRetract")

	func Random(n):
		return chiama("Random", [n])

	func InitExitSnd(a, b):
		return chiama("InitExitSnd", [a, b])

	func InitEntrySnd(a):
		return chiama("InitEntrySnd", [a])

	func SolMotorState(orario, acceso):
		return chiama("SolMotorState", [orario, acceso])

	func Start():
		return chiama("Start")

	func Reset():
		return chiama("Reset")


var _motore: WeakRef = null
var _comp = null
var _eventi: Dictionary = {}     # nomi minuscoli degli eventi che vanno al compagno
var _errori: Array = []
var _contatore := 0
var _avviso_spento := false


func _init(motore) -> void:
	_motore = weakref(motore) if motore != null else null


func _m():
	return _motore.get_ref() if _motore != null else null


## Crea e accende il compagno alla prima richiesta.
func _accendi() -> bool:
	if _comp != null:
		return true
	if float(Parametri.f("classi_vpx_gd", 1.0)) == 0.0:
		if not _avviso_spento:
			_avviso_spento = true
			push_warning("vpx è spento: classi_vpx_gd=0 in gioco.cfg")
		return false
	var m = _m()
	if m == null:
		push_error("vpx: manca il motore GDScript")
		return false
	var c = ClassDB.instantiate("MotoreVPX")
	if c == null:
		push_error("vpx: il motore VPX non è disponibile")
		return false
	if not c.script_carica(""):
		push_error("vpx: la libreria VBScript non è disponibile")
		return false
	c.script_imposta_chiamata(m._chiamata_tps)
	c.script_orologio_gioco(m._tempo_ms)
	for n in m._nomi:
		var parte := int(m._nomi[n])
		var classe := str(m._classi.get(parte, ""))
		if str(n) == "GlobalTable":
			c.script_aggiungi_globale(str(n), parte, classe)
		else:
			c.script_aggiungi_pezzo(str(n), parte, classe)
	if not c.script_esegui(CORE):
		var e := str(c.script_errore())
		push_error("vpx: core.vbs non caricato%s" % (": " + e if e != "" else ""))
		return false
	_comp = c
	return true


## Ritocchi che il motore GDScript inoltra al compagno, se è già acceso.
func aggiungi_pezzo(nome: String, parte: int, classe: String) -> void:
	if _comp != null:
		_comp.script_aggiungi_pezzo(nome, int(parte), classe)
		_raccogli()


func imposta_chiamata(c: Callable) -> void:
	if _comp != null:
		_comp.script_imposta_chiamata(c)


func aggiungi_globale(nome: String, parte: int, classe: String) -> void:
	if _comp != null:
		_comp.script_aggiungi_globale(nome, int(parte), classe)
		_raccogli()


func imposta_classe(parte: int, classe: String) -> void:
	if _comp != null:
		_comp.script_imposta_classe(int(parte), classe)
		_raccogli()


func orologio(ms) -> void:
	if _comp != null:
		_comp.script_orologio_gioco(ms)
		_raccogli()


func uscita() -> Array:
	if _comp == null:
		return []
	var r: Array = _comp.script_uscita()
	_raccogli()
	return r


func errore() -> String:
	var out: Array = _errori.duplicate()
	_errori.clear()
	if _comp != null:
		var e := str(_comp.script_errore())
		if e != "":
			out.append(e)
	return " | ".join(out)


func _raccogli() -> void:
	if _comp == null:
		return
	var e := str(_comp.script_errore())
	if e != "":
		_errori.append(e)


func _esegui(testo: String) -> bool:
	if _comp == null:
		return false
	var ok: bool = _comp.script_esegui(testo)
	_raccogli()
	return ok


## Nome del pezzo (o "" con errore) controllando che sia davvero un pezzo del tavolo.
func _nome(sensore, chi: String) -> String:
	if typeof(sensore) != TYPE_OBJECT or sensore == null or sensore.get_script() != PezzoGD:
		push_error("vpx: %s non è un pezzo del tavolo" % chi)
		return ""
	var m = _m()
	if m == null:
		push_error("vpx: manca il motore GDScript")
		return ""
	var parte := int(sensore.get("_parte"))
	var n = m._nomi.find_key(parte)
	if n == null:
		push_error("vpx: %s (parte %d) non ha nome nel tavolo" % [chi, parte])
		return ""
	return str(n)


## Controlli comuni prima di creare: pezzo, già affidato, timer già nello script.
func _controlla(sensore, chi: String) -> String:
	var nome := _nome(sensore, "il sensore")
	if nome == "":
		return ""
	var nl := nome.to_lower()
	if _eventi.has(nl + "_hit"):
		push_error("vpx: il sensore %s è già affidato a un altro oggetto vpx" % nome)
		return ""
	var m = _m()
	if m != null and m._metodi.has(nl + "_timer"):
		push_error("vpx: il timer di %s lo usa già il %s: togli %s_Timer dallo script" % [nome, chi, nome])
		return ""
	return nome


func _nuovo_id() -> String:
	_contatore += 1
	return "tps_gd_%d" % _contatore


func _num(v) -> String:
	return String.num(float(v), 6)


func _segna(nomi_eventi: Array) -> void:
	for e in nomi_eventi:
		_eventi[str(e).to_lower()] = true


func _togli(nomi_eventi: Array) -> void:
	for e in nomi_eventi:
		_eventi.erase(str(e).to_lower())


func _fallito(che: String, nome: String):
	var e := errore()
	push_error("vpx: %s su %s non creato%s" % [che, nome, (": " + e) if e != "" else ""])
	return null


## Magnete (cvpmMagnet): InitMagnet sensore, forza.
func magnete(sensore, forza):
	if not _accendi():
		return null
	var nome := _controlla(sensore, "magnete")
	if nome == "":
		return null
	var id := _nuovo_id()
	var testo := "Dim %s : Set %s = New cvpmMagnet : %s.InitMagnet %s, %s : %s.CreateEvents \"%s\"" % [
		id, id, id, nome, _num(forza), id, id]
	var ev := [nome + "_hit", nome + "_unhit", nome + "_timer"]
	_segna(ev)
	if not _esegui(testo):
		_togli(ev)
		return _fallito("magnete", nome)
	return Oggetto.new(self, id)


## Piatto girevole (cvpmTurntable): InitTurntable sensore, velocita.
func piatto(sensore, velocita):
	if not _accendi():
		return null
	var nome := _controlla(sensore, "piatto")
	if nome == "":
		return null
	var id := _nuovo_id()
	var testo := "Dim %s : Set %s = New cvpmTurntable : %s.InitTurntable %s, %s : %s.CreateEvents \"%s\"" % [
		id, id, id, nome, _num(velocita), id, id]
	var ev := [nome + "_hit", nome + "_unhit", nome + "_timer"]
	_segna(ev)
	if not _esegui(testo):
		_togli(ev)
		return _fallito("piatto", nome)
	return Oggetto.new(self, id)


## Impulso a molla (cvpmImpulseP): InitImpulseP sensore, forza, secondi.
func impulso(sensore, forza, secondi):
	if not _accendi():
		return null
	var nome := _controlla(sensore, "impulso")
	if nome == "":
		return null
	var id := _nuovo_id()
	var testo := "Dim %s : Set %s = New cvpmImpulseP : %s.InitImpulseP %s, %s, %s : %s.CreateEvents \"%s\"" % [
		id, id, id, nome, _num(forza), _num(secondi), id, id]
	var ev := [nome + "_hit", nome + "_unhit", nome + "_timer"]
	_segna(ev)
	if not _esegui(testo):
		_togli(ev)
		return _fallito("impulso", nome)
	return Oggetto.new(self, id)


## Prigioniera (cvpmCaptiveBall): InitCaptive sensore, muro, Array(cesta), angolo; CreateEvents; Start.
func prigioniera(sensore, muro, cesta, angolo):
	if not _accendi():
		return null
	var nome := _controlla(sensore, "prigioniera")
	if nome == "":
		return null
	var nm := _nome(muro, "il muro")
	if nm == "":
		return null
	var nc := _nome(cesta, "la cesta")
	if nc == "":
		return null
	var nl := nome.to_lower()
	var nml := nm.to_lower()
	var ncl := nc.to_lower()
	if _eventi.has(nml + "_hit") or nml == nl:
		push_error("vpx: l'evento Hit di %s è già in uso" % nm)
		return null
	if _eventi.has(ncl + "_hit") or ncl == nl or ncl == nml:
		push_error("vpx: l'evento Hit di %s è già in uso" % nc)
		return null
	var id := _nuovo_id()
	var testo := "Dim %s : Set %s = New cvpmCaptiveBall : %s.InitCaptive %s, %s, Array(%s), %s : %s.CreateEvents \"%s\" : %s.Start" % [
		id, id, id, nome, nm, nc, _num(angolo), id, id, id]
	var ev := [nome + "_hit", nome + "_unhit", nome + "_timer", nm + "_hit", nc + "_hit"]
	_segna(ev)
	if not _esegui(testo):
		_togli(ev)
		return _fallito("prigioniera", nome)
	return Oggetto.new(self, id)


## Un evento del compagno (nome del pezzo + _Hit/_UnHit/_Timer): lo chiama con gli argomenti originali.
func evento(nome: String, args: Array) -> bool:
	if _comp == null:
		return false
	if not _eventi.has(nome.to_lower()):
		return false
	var ok: bool = _comp.script_chiama_args(nome, args)
	_raccogli()
	return ok


## Spegne gli eventi (l'interprete resta acceso).
func spegni() -> void:
	_eventi.clear()


# ---- servizi per Oggetto: proprietà e metodi sul compagno
func _leggi(id: String, prop: String):
	if _comp == null:
		return null
	var tipo := str(_comp.script_valuta("TypeName(%s.%s)" % [id, prop]))
	_raccogli()
	if tipo == "" or tipo == "Empty" or tipo == "Null":
		return null
	var s := str(_comp.script_valuta("%s.%s" % [id, prop]))
	_raccogli()
	match tipo:
		"Boolean":
			return s == "-1" or s.to_lower() == "true"
		"Integer", "Long", "Byte", "Short":
			return int(s)
		"Single", "Double", "Currency", "Decimal":
			return float(s)
		"String":
			return s
	return s


func _testo_valore(id: String, prop: String, valore) -> String:
	match typeof(valore):
		TYPE_BOOL:
			return "True" if valore else "False"
		TYPE_INT, TYPE_FLOAT:
			return String.num(float(valore), 6)
		TYPE_STRING, TYPE_STRING_NAME:
			return "\"" + str(valore).replace("\"", "\"\"") + "\""
	push_error("vpx: valore non gestito per %s.%s: %s" % [id, prop, str(valore)])
	return ""


func _scrivi(id: String, prop: String, valore) -> bool:
	if _comp == null:
		return false
	var t := _testo_valore(id, prop, valore)
	if t == "":
		return false
	return _esegui("%s.%s = %s" % [id, prop, t])


func _testo_arg(v) -> String:
	if v == null:
		return "Empty"
	if typeof(v) == TYPE_OBJECT and v != null and v.get_script() == PezzoGD:
		return _nome(v, "l'argomento")
	match typeof(v):
		TYPE_BOOL:
			return "True" if v else "False"
		TYPE_INT, TYPE_FLOAT:
			return String.num(float(v), 6)
		TYPE_STRING, TYPE_STRING_NAME:
			return "\"" + str(v).replace("\"", "\"\"") + "\""
	push_error("vpx: argomento non gestito: %s" % str(v))
	return ""


func _chiama(id: String, metodo: String, args: Array):
	if _comp == null:
		return null
	var pezzi: Array = []
	for a in args:
		if typeof(a) == TYPE_OBJECT and a != null and a.get_script() == PezzoGD:
			var n := _nome(a, "l'argomento")
			if n == "":
				return null
			pezzi.append(n)
			continue
		if typeof(a) == TYPE_OBJECT:
			push_error("vpx: argomento non gestito per %s.%s" % [id, metodo])
			return null
		var t := _testo_arg(a)
		if t == "" and typeof(a) != TYPE_STRING:
			return null
		pezzi.append(t)
	_esegui("Call %s.%s(%s)" % [id, metodo, ", ".join(pezzi)])
	return null
