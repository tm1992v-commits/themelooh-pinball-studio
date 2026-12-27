# SPDX-License-Identifier: GPL-3.0-or-later
## Banco T1: fa girare tests/dati/banco_timer.vbs con una cartella di script a scelta (--cartella=) e scrive un
## registro di testo (--uscita=). Nessun file .vbs viene letto qui: li legge carica_scena tramite GetTextFile.
## Uso: godot --headless --path editor res://tests/banco_timer.tscn -- --cartella=PERCORSO --uscita=FILE
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
var vbs := "res://tests/dati/banco_timer.vbs"   # --script= ne sceglie un altro
const MAX_MS := 6000

var _righe: Array = []
var _motore = null
var _st = null
var _passo_visti := {}


func _ready() -> void:
	var cartella := ""
	var uscita := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cartella="):
			cartella = a.substr("--cartella=".length())
		elif a.begins_with("--uscita="):
			uscita = a.substr("--uscita=".length())
		elif a.begins_with("--script="):
			vbs = a.substr("--script=".length())
	if cartella == "" or uscita == "":
		printerr("banco_timer: servono --cartella=PERCORSO e --uscita=FILE")
		get_tree().quit(2)
		return
	var testo := FileAccess.get_file_as_string(vbs)
	if testo == "":
		printerr("banco_timer: script di prova non leggibile: ", vbs)
		get_tree().quit(1)
		return
	_motore = ClassDB.instantiate("MotoreVPX")
	_st = ScriptTavoloVPX.new()
	_st.plugin_attivi = not OS.get_cmdline_user_args().has("--senza_plugin")   # il fondale non si puo' creare
	# due sensori tondi per il banco dei magneti; il banco del timer non li usa
	var scena := {"nome": "Table1", "pezzi": [{"nome": "PulseTimer", "tipo": "timer"},
		{"nome": "SensA", "tipo": "trigger"},
		{"nome": "SensB", "tipo": "trigger"}], "elementi": []}
	if not _st.carica_scena(_motore, scena, testo, [cartella]):
		_cava()
		_scrivi(uscita, false)
		return
	_st.avvia()
	_cava()
	for ms in range(1, MAX_MS + 1):
		if not _motore.script_chiama_args("Passo", [ms]):
			var e: String = _motore.script_errore()
			if not _passo_visti.has(e):
				_passo_visti[e] = 1
				_righe.append("PASSO ERRORE %d: %s" % [ms, e])
		_cava()
		_st.scatta_timer(ms)
		_cava()
	_scrivi(uscita, true)


## Righe stampate dallo script: prima quelle già raccolte in st._uscita (avvia e scatta_timer le spostano li'), poi
## quelle ancora nel motore (la chiamata di Passo). Ogni riga si prende una volta sola.
func _cava() -> void:
	if _st != null and _st._uscita.size() > 0:
		for r in _st._uscita:
			_righe.append(str(r))
		_st._uscita.clear()
	if _motore != null:
		for r in _motore.script_uscita():
			_righe.append(str(r))


func _scrivi(uscita: String, caricato: bool) -> void:
	var errori: Array = []
	if caricato and _st != null:
		errori = _st.rapporto().get("errori", [])
	var f := FileAccess.open(uscita, FileAccess.WRITE)
	if f == null:
		printerr("banco_timer: non scrivo ", uscita)
		get_tree().quit(2)
		return
	for r in _righe:
		f.store_line(str(r))
	f.store_line("ERRORI: %d" % errori.size())
	for e in errori:
		f.store_line(str(e))
	f.close()
	print("banco_timer: righe=%d errori=%d caricato=%s" % [_righe.size(), errori.size(), str(caricato)])
	get_tree().quit(0 if caricato else 1)
