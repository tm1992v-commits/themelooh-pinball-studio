# SPDX-License-Identifier: GPL-3.0-or-later
## Prove di GD1: lo script del tavolo nel pack può essere script.gd (motore in GDScript) invece di script.vbs.
## Copia il pack modello in user://prova_script_gd/, ci scrive script.gd e prova carica()/avvia() senza fisica.
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const RADICE := "user://prova_script_gd"
const CARTELLE := ["res://scripts"]

## Riga 31 = errore di esecuzione dentro Bumper2_Hit (punto 6).
const SCRIPT_GD := """var Punti = 0
var contatore = 0
var forza_letta = 0.0
var ricevuto = -1
var timer_trovato = false
var avviato = false

func inizio():
	avviato = true
	Punti = 1

func Bumper1_Hit():
	contatore = contatore + 100

func Bumper3_Hit():
	contatore = contatore + 1

func prova_force():
	Bumper1.Force = 12.5
	forza_letta = Bumper1.Force

func tasto_premuto(codice):
	ricevuto = codice

func prova_timer():
	var t = pezzo("Timer")
	timer_trovato = t != null

func Bumper2_Hit():
	var n = null
	n.qualcosa()

var raccolta_giri = 0
var raccolta_quanti = 0
var raccolta_uno = null
var caso_fuori = 0
var caso_uno = 0
var caso_due = 0
var caso_tre = 0
var interna_fatta = false

func prova_avviso():
	var mai_usata = 5

func interna():
	interna_fatta = true

func prova_annidata():
	globale("Annidata", [])
	var q = null
	q.boom()

func prova_for():
	for l in Luci:
		raccolta_giri = raccolta_giri + 1

func prova_quanti():
	raccolta_quanti = Luci.quanti()

func prova_elemento():
	raccolta_uno = Luci.elemento(1)

func prova_scrivi():
	scrivi("ciao")

func prova_caso():
	for i in 100:
		var c = caso(1, 3)
		if c < 1 or c > 3:
			caso_fuori = caso_fuori + 1
		elif c == 1:
			caso_uno = caso_uno + 1
		elif c == 2:
			caso_due = caso_due + 1
		else:
			caso_tre = caso_tre + 1
"""

const LUCI_JSON := """{
  "$type": "collection",
  "fire_events": false,
  "parts": ["Bumper1", "Bumper2", "Bumper3"]
}
"""

## Riga 7 = errore di compilazione (punto 5).
const SCRIPT_ROTTO := """# script rotto
var x = 0

func inizio():
	x = 1

	var y = non_esiste_questo_var
"""

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _copia(da: String, a: String) -> void:
	DirAccess.make_dir_recursive_absolute(a)
	var d := DirAccess.open(da)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.copy_absolute(da.path_join(f), a.path_join(f))
	for s in d.get_directories():
		_copia(da.path_join(s), a.path_join(s))


func _scrivi(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(testo)
		f.close()


func _ready() -> void:
	await get_tree().process_frame
	_copia(MODELLO, RADICE)
	_scrivi(RADICE.path_join("parts").path_join("Timer.json"), "{\n  \"$type\": \"timer\"\n}\n")
	DirAccess.make_dir_recursive_absolute(RADICE.path_join("collections"))
	_scrivi(RADICE.path_join("collections").path_join("Luci.json"), LUCI_JSON)
	_scrivi(RADICE.path_join("script.gd"), SCRIPT_GD)
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(null, RADICE, CARTELLE)
	_prova("carica() vero con script.gd", caricato, str(st.rapporto()["errori"]))
	_prova("_in_gdscript vero", st._in_gdscript)
	var avviato: bool = st.avvia()
	var r: Dictionary = st.rapporto()
	# 1
	_prova("1 avvio con 0 errori", avviato and (r["errori"] as Array).is_empty(), str(r["errori"]))
	var ist = st._motore._istanza
	_prova("1 inizio chiamata", int(r["init_chiamate"]) >= 1 and bool(ist.get("avviato")), "init=%s" % r["init_chiamate"])
	# 2
	st.chiama_evento("Bumper1", "Hit")
	_prova("2 Bumper1_Hit cambia contatore", int(ist.get("contatore")) == 100, str(ist.get("contatore")))
	# 3
	_prova("3 prova_force eseguita", st._motore.script_chiama_args("prova_force", []), st._motore.script_errore())
	_prova("3 Force scritto e riletto dallo script", is_equal_approx(float(ist.get("forza_letta")), 12.5), str(ist.get("forza_letta")))
	_prova("3 Force in memoria di TPS", is_equal_approx(float(st.valore_pezzo("Bumper1", "Force", 0.0)), 12.5), str(st.valore_pezzo("Bumper1", "Force", 0.0)))
	# 4
	var codice: int = ScriptTavoloVPX.codice_tasto("LeftFlipper")
	st.tasto(codice, true)
	_prova("4 tasto arriva a tasto_premuto", int(ist.get("ricevuto")) == codice, "ricevuto=%s codice=%d" % [ist.get("ricevuto"), codice])
	_prova("4 chiave uguale a LeftFlipperKey", int(ist.get("ricevuto")) == int(ist.get("LeftFlipperKey")) and int(ist.get("LeftFlipperKey")) == codice, str(ist.get("LeftFlipperKey")))
	# 7
	var pt: bool = st._motore.script_chiama_args("prova_timer", [])
	_prova("7 pezzo Timer raggiungibile con pezzo()", pt and bool(ist.get("timer_trovato")), st._motore.script_errore())
	_prova("7 Timer in nomi_saltati", st._motore.nomi_saltati.has("Timer"), str(st._motore.nomi_saltati))
	# 8
	var errori_prima: int = (st.rapporto()["errori"] as Array).size()
	st.chiama_evento("Bumper2", "Unhit")
	_prova("8 evento senza funzione non dà errore", (st.rapporto()["errori"] as Array).size() == errori_prima and int(st.rapporto()["errori_script"]) == 0, str(st.rapporto()["errori"]))
	# 6
	st.chiama_evento("Bumper2", "Hit")
	var err6: Array = st.rapporto()["errori"]
	_prova("6 errore in funzione con riga giusta", str(err6).contains("riga 31"), str(err6))
	st.chiama_evento("Bumper3", "Hit")
	_prova("6 il gioco continua dopo l'errore", int(ist.get("contatore")) == 101, str(ist.get("contatore")))
	# 11
	var st11 := ScriptTavoloVPX.new()
	st11.carica(null, RADICE, CARTELLE)
	var ok11: bool = st11.avvia()
	_prova("11 variabile locale mai usata: 0 errori", ok11 and (st11.rapporto()["errori"] as Array).is_empty(), str(st11.rapporto()["errori"]))
	# 10
	var st10 := ScriptTavoloVPX.new()
	st10.carica(null, RADICE, CARTELLE)
	st10.avvia()
	var w10: WeakRef = weakref(st10._motore)
	st10 = null
	await get_tree().process_frame
	_prova("10 motore liberato dopo st = null", w10.get_ref() == null, str(w10.get_ref()))
	# 12
	var chiamata_vera: Callable = st._motore._chiamata_tps
	st._motore.script_imposta_chiamata(func(_parte, membro, _modo, _args):
		if str(membro) == "Annidata":
			st._motore.script_chiama_args("interna", [])
		return [true, null])
	var ok12: bool = st._motore.script_chiama_args("prova_annidata", [])
	st._motore.script_imposta_chiamata(chiamata_vera)
	var err12: String = st._motore.script_errore()
	var riga12 := 0
	for i in SCRIPT_GD.split("\n").size():
		if str(SCRIPT_GD.split("\n")[i]).strip_edges() == "q.boom()":
			riga12 = i + 1
	_prova("12 errore esterno visibile dopo evento annidato", (not ok12) and bool(ist.get("interna_fatta")) and err12.contains("riga %d" % riga12), "ok=%s interna=%s err=%s" % [ok12, ist.get("interna_fatta"), err12])
	# 13
	var ok13a: bool = st._motore.script_chiama_args("prova_for", [])
	var err13a: String = st._motore.script_errore()
	_prova("13 Luci: for l in Luci", ok13a and int(ist.get("raccolta_giri")) == 3, "ok=%s giri=%s err=%s" % [ok13a, ist.get("raccolta_giri"), err13a])
	var ok13b: bool = st._motore.script_chiama_args("prova_quanti", [])
	var err13b: String = st._motore.script_errore()
	_prova("13 Luci.quanti()", ok13b and int(ist.get("raccolta_quanti")) == 3, "ok=%s quanti=%s err=%s" % [ok13b, ist.get("raccolta_quanti"), err13b])
	var ok13c: bool = st._motore.script_chiama_args("prova_elemento", [])
	var un13 = ist.get("raccolta_uno")
	var err13c: String = st._motore.script_errore()
	_prova("13 Luci.elemento(1)", ok13c and un13 != null and int(un13.get("_parte")) == int(st._motore._nomi["Bumper2"]), "ok=%s uno=%s err=%s" % [ok13c, un13, err13c])
	# 14
	st._chiama_evento_sub("prova_scrivi", [])
	_prova("14 scrivi in rapporto uscita", (st.rapporto()["uscita"] as Array).has("ciao"), str(st.rapporto()["uscita"]))
	# 15
	var ok15: bool = st._motore.script_chiama_args("prova_caso", [])
	var n15: int = int(ist.get("caso_uno")) + int(ist.get("caso_due")) + int(ist.get("caso_tre"))
	_prova("15 caso(1,3) x100 fra 1 e 3 e tocca tutti", ok15 and int(ist.get("caso_fuori")) == 0 and n15 == 100 and int(ist.get("caso_uno")) > 0 and int(ist.get("caso_due")) > 0 and int(ist.get("caso_tre")) > 0, "ok=%s fuori=%s uno=%s due=%s tre=%s" % [ok15, ist.get("caso_fuori"), ist.get("caso_uno"), ist.get("caso_due"), ist.get("caso_tre")])
	# 5
	_scrivi(RADICE.path_join("script.gd"), SCRIPT_ROTTO)
	var st5 := ScriptTavoloVPX.new()
	st5.carica(null, RADICE, CARTELLE)
	var avv5: bool = st5.avvia()
	_prova("5 avvia() false con errore di scrittura", not avv5)
	_prova("5 errori contengono riga 7", str(st5.rapporto()["errori"]).contains("riga 7"), str(st5.rapporto()["errori"]))
	# 9
	DirAccess.remove_absolute(RADICE.path_join("script.gd"))
	var st9 := ScriptTavoloVPX.new()
	st9.carica(null, RADICE, CARTELLE)
	_prova("9 pack senza script.gd: _in_gdscript false", st9._in_gdscript == false)
	print("==== SCRIPT GD: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
