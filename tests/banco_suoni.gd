# SPDX-License-Identifier: GPL-3.0-or-later
## Banco dei suoni (27/12/2026): gioca un tavolo senza finestra e scrive ogni suono chiesto dallo script (tempo, nome,
## volume, posizione). Poi chiama, una alla volta, le Sub senza parametri che contengono SoundFX, SoundFXDOF o DOF.
## Due giri con lo stesso --seme e una diversa --script_vpx dicono se due versioni degli script comuni suonano uguale.
## Uso: godot --headless --fixed-fps 60 --path . res://tests/banco_suoni.tscn -- --tavolo_file=F --motore_vpx --gioca
##      --seme=7 --script_vpx=CARTELLA --uscita=FILE [--partita=SECONDI]
extends Node

const PASSO := 0.2       # secondi di gioco fra una Sub e la successiva

var _main: Node = null
var _st = null
var _righe: Array = []
var _sub: Array = []
var _t := 0.0
var _prossima := 0.0
var _partita := 20.0
var _fatte := 0
var _errori_sub := 0


func _ready() -> void:
	if Parametri.arg("partita") != "":
		_partita = float(Parametri.arg("partita"))
	_main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(_main)
	_st = _main.tavolo._script_tavolo
	if _st == null:
		printerr("banco_suoni: lo script del tavolo non gira")
		get_tree().quit(1)
		return
	_st._rng_suoni.seed = 7
	_st.suono_script.connect(func(v): _righe.append("%.3f SUONO %s volume %s pan %s tono %s giri %s" % [_t, v["nome"], str(v["guadagno"]), str(v["pan"]), str(v["tono"]), str(v["ripetizioni"])]))
	_st.suono_fermato.connect(func(n): _righe.append("%.3f FERMA %s" % [_t, n]))
	# un tavolo che semina il caso con l'ora vera non si ripete: --aggiunta=VBSCRIPT ridefinisce solo in memoria
	if Parametri.arg("aggiunta") != "" and not _st._motore.script_esegui(Parametri.arg("aggiunta")):
		printerr("banco_suoni: aggiunta non accettata: ", _st._motore.script_errore())
		get_tree().quit(1)
		return
	_sub = _sub_con_suoni(str(Parametri.arg("testo_script")))


## Nomi delle Sub senza parametri che nel corpo usano i suoni meccanici.
func _sub_con_suoni(percorso: String) -> Array:
	var out: Array = []
	var nome := ""
	var usa := false
	for riga in FileAccess.get_file_as_string(percorso).split("\n"):
		var r := riga.strip_edges()
		var m := r.to_lower()
		if m.begins_with("sub ") or m.begins_with("private sub ") or m.begins_with("public sub "):
			var testa := r.substr(m.find("sub ") + 4).split("'")[0].split(":")[0].strip_edges()
			nome = testa.split("(")[0].strip_edges()
			if testa.contains("(") and testa.get_slice("(", 1).get_slice(")", 0).strip_edges() != "":
				nome = ""
			usa = false
		if not m.begins_with("'") and (m.contains("soundfx") or m.contains("dof ")):
			usa = true
		if m.begins_with("end sub") or m.ends_with(": end sub") or m.ends_with(":end sub"):
			if usa and nome != "" and not out.has(nome):
				out.append(nome)
			nome = ""
	return out


func _physics_process(delta: float) -> void:
	if _st == null:
		return
	_t += delta
	if _t < _partita or _t < _prossima:
		return
	_prossima = _t + PASSO
	if _fatte < _sub.size():
		var n: String = _sub[_fatte]
		_fatte += 1
		_righe.append("%.3f SUB %s" % [_t, n])
		if not _st._motore.script_chiama_args(n, []):
			_errori_sub += 1
			_righe.append("ERRORE %s: %s" % [n, _st._motore.script_errore()])
	elif _t > _partita + PASSO * _sub.size() + 3.0:
		_chiudi()


func _chiudi() -> void:
	var r: Dictionary = _st.rapporto()
	_righe.append("B2SOn %s" % str(_st._motore.script_valuta("CStr(CBool(B2SOn))")))
	_righe.append("ERRORI SCRIPT %s" % str(r.get("errori", [])))
	var f := FileAccess.open(Parametri.arg("uscita"), FileAccess.WRITE)
	f.store_string("\n".join(_righe) + "\n")
	f.close()
	print("banco_suoni: suoni=%d sub=%d errori_sub=%d letti=%s" % [_righe.filter(func(x): return " SUONO " in x).size(), _sub.size(), _errori_sub, str(r.get("file_letti", []))])
	set_physics_process(false)
	_st = null
	get_tree().quit(0)
