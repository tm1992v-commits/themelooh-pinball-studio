# SPDX-License-Identifier: GPL-3.0-or-later
## Prove di GE1b: il tavolo «Nuovo» parte con gettone (AddCreditKey) e START (StartGameKey),
## in VBScript (script.vbs del modello) e in GDScript (script_nuovo_gd.txt scritto come script.gd).
## Copia il pack modello in una cartella user://, niente fisica e niente finestra.
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const SCRIPT_GD := "res://addons/themelooh_pinball_studio/editor_pro/script_nuovo_gd.txt"
const CARTELLE := ["res://scripts"]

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


## Legge una variabile numerica dello script del tavolo.
func _num(st: ScriptTavoloVPX, in_gd: bool, nome: String) -> int:
	if in_gd:
		return int(st._motore._istanza.get(nome))
	return int(str(st._motore.script_valuta(nome)))


## Legge una variabile vero/falso dello script del tavolo.
func _vero(st: ScriptTavoloVPX, in_gd: bool, nome: String) -> bool:
	if in_gd:
		return bool(st._motore._istanza.get(nome))
	var t := str(st._motore.script_valuta("CStr(CBool(%s))" % nome)).strip_edges().to_lower()
	return t == "true" or t == "1" or t == "-1"


## Preme e lascia un tasto di VPX (per nome azione: "Credit1", "Start").
func _premi(st: ScriptTavoloVPX, azione: String) -> void:
	var codice: int = ScriptTavoloVPX.codice_tasto(azione)
	st.tasto(codice, true)
	st.tasto(codice, false)


func _ready() -> void:
	await get_tree().process_frame
	await _esegui("VBS", false, "user://prova_gettoni_vbs")
	await _esegui("GD", true, "user://prova_gettoni_gd")
	print("==== GETTONI NUOVO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _esegui(lingua: String, in_gd: bool, radice: String) -> void:
	_copia(MODELLO, radice)
	if in_gd:
		_scrivi(radice.path_join("script.gd"), FileAccess.get_file_as_string(SCRIPT_GD))
	var st := ScriptTavoloVPX.new()
	var motore = null if in_gd else ClassDB.instantiate("MotoreVPX")
	st.carica(motore, radice, CARTELLE)
	var avviato: bool = st.avvia()
	var r: Dictionary = st.rapporto()
	if not avviato or not (r["errori"] as Array).is_empty():
		_prova(lingua + " avvio senza errori", false, str(r["errori"]))
		return
	# 1
	_prova(lingua + " 1 avvio tutto a zero",
		_num(st, in_gd, "Crediti") == 0 and _num(st, in_gd, "Punti") == 0
		and _num(st, in_gd, "Pallina") == 0 and not _vero(st, in_gd, "InPartita"),
		"Crediti=%d Punti=%d Pallina=%d InPartita=%s" % [_num(st, in_gd, "Crediti"), _num(st, in_gd, "Punti"),
			_num(st, in_gd, "Pallina"), _vero(st, in_gd, "InPartita")])
	# 2
	_premi(st, "Start")
	_prova(lingua + " 2 START senza gettone non parte",
		not _vero(st, in_gd, "InPartita") and _num(st, in_gd, "Crediti") == 0,
		"InPartita=%s Crediti=%d" % [_vero(st, in_gd, "InPartita"), _num(st, in_gd, "Crediti")])
	# 3
	_premi(st, "Credit1")
	_premi(st, "Credit1")
	_prova(lingua + " 3 due gettoni = 2", _num(st, in_gd, "Crediti") == 2, str(_num(st, in_gd, "Crediti")))
	# 4
	_premi(st, "Start")
	_prova(lingua + " 4 START: 1 credito, InPartita, Pallina 1",
		_num(st, in_gd, "Crediti") == 1 and _vero(st, in_gd, "InPartita") and _num(st, in_gd, "Pallina") == 1,
		"Crediti=%d InPartita=%s Pallina=%d" % [_num(st, in_gd, "Crediti"), _vero(st, in_gd, "InPartita"),
			_num(st, in_gd, "Pallina")])
	# 5
	_premi(st, "Start")
	_prova(lingua + " 5 START in partita non cambia",
		_num(st, in_gd, "Crediti") == 1 and _num(st, in_gd, "Pallina") == 1 and _vero(st, in_gd, "InPartita"),
		"Crediti=%d InPartita=%s Pallina=%d" % [_num(st, in_gd, "Crediti"), _vero(st, in_gd, "InPartita"),
			_num(st, in_gd, "Pallina")])
	# 6
	_premi(st, "Credit1")
	_prova(lingua + " 6 gettone in partita contato", _num(st, in_gd, "Crediti") == 2, str(_num(st, in_gd, "Crediti")))
	# 7
	st.chiama_evento("Bumper1", "Hit")
	_prova(lingua + " 7 bumper +100", _num(st, in_gd, "Punti") == 100, str(_num(st, in_gd, "Punti")))
	# 8
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	_prova(lingua + " 8 tre Drain: fine partita, Punti restano",
		not _vero(st, in_gd, "InPartita") and _num(st, in_gd, "Punti") == 100,
		"InPartita=%s Punti=%d Pallina=%d" % [_vero(st, in_gd, "InPartita"), _num(st, in_gd, "Punti"),
			_num(st, in_gd, "Pallina")])
	# 9
	st.chiama_evento("Bumper1", "Hit")
	_prova(lingua + " 9 bumper a partita finita non segna", _num(st, in_gd, "Punti") == 100, str(_num(st, in_gd, "Punti")))
	# 10
	_premi(st, "Start")
	_prova(lingua + " 10 seconda partita, Punti 0",
		_vero(st, in_gd, "InPartita") and _num(st, in_gd, "Punti") == 0 and _num(st, in_gd, "Pallina") == 1
		and _num(st, in_gd, "Crediti") == 1,
		"Crediti=%d Punti=%d InPartita=%s Pallina=%d" % [_num(st, in_gd, "Crediti"), _num(st, in_gd, "Punti"),
			_vero(st, in_gd, "InPartita"), _num(st, in_gd, "Pallina")])
	# 11: finisce la partita (resta 1 credito), lo usa, finisce anche quella, poi START non parte
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	_premi(st, "Start")
	var con_ultimo: bool = _vero(st, in_gd, "InPartita") and _num(st, in_gd, "Crediti") == 0
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	st.chiama_evento("Drain", "Hit")
	_premi(st, "Start")
	_prova(lingua + " 11 finiti i crediti non parte",
		con_ultimo and _num(st, in_gd, "Crediti") == 0 and not _vero(st, in_gd, "InPartita"),
		"ultimo=%s Crediti=%d InPartita=%s" % [con_ultimo, _num(st, in_gd, "Crediti"), _vero(st, in_gd, "InPartita")])
	# 12
	for i in 31:
		_premi(st, "Credit1")
	_prova(lingua + " 12 31 gettoni = 30", _num(st, in_gd, "Crediti") == 30, str(_num(st, in_gd, "Crediti")))
