# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp FotoTavolo (3680-3815; R18E 07/12/2026): la modalita' di PROVA
## --foto_tavolo=<json>. Foto della finestra del tavolo del gioco 2D, SENZA pallina, in stati di luce fissi:
##   {"attesa": N, "uscita": "<cartella>", "stati": [ ... ]}
## una foto <uscita>/<nome>.png e una scheda <uscita>/<nome>_schermo.json per stato:
##   {"nome": "spente", "luci": 0}     ogni luce a 0 (frazione: luci * Intensity * IntensityScale);
##   {"nome": "accese", "luci": 1}     ogni luce al proprio livello pieno (Intensity * IntensityScale);
##   {"nome": "x", "una": "<luce>"}    una sola luce a livello pieno, le altre a 0;
##   {"nome": "x", "stato": "<file>"}  stato registrato («foto luce <nome> <intensita> <pieno>»), come Play2D.cpp 3722-3742;
##   {"nome": "x", "libere": 1}        le luci come le ha il gioco (niente forzato).
## Regole di FotoTavolo tradotte:
##  - i primi 90 fotogrammi sono di assestamento (Play2D.cpp:3749);
##  - le luci si forzano a OGNI fotogramma (3748-3761), la pallina e' nascosta (3776-3778);
##  - attesa N fotogrammi per ogni stato, poi la foto; si passa allo stato dopo che la foto e' stata scritta (3756-3766);
##  - finiti gli stati il gioco si chiude (3770-3773).
## Spenta di default: il gioco normale non crea questo nodo. Solo con l'argomento (main.gd).
extends Node

var _vista = null
var _play2d = null
var _fonte = null
var _out := ""
var _stati: Array = []
var _registrate := {}            # nome minuscolo -> intensita' corrente registrata (registrate di FotoTavolo)
var _attesa := 60
var _i := 0
var _conta := 0
var _frame := 0
var _occupato := false
var _fatta := false
var _fine := false


static func _vero(v) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	return false


## Legge il file della prova (come FotoTavolo 3692-3743) e prepara gli stati.
func _leggi(spec: String) -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(spec))
	if not (j is Dictionary):
		push_error("Play2D foto tavolo: list of states unreadable (" + spec + ")")
		_fine = true
		return
	var jd: Dictionary = j
	_attesa = maxi(1, int(jd.get("attesa", 60)))
	_out = str(jd.get("uscita", ""))
	var lista = jd.get("stati", [])
	if lista is Array:
		for js in lista:
			if not (js is Dictionary):
				continue
			var jst: Dictionary = js
			var nome := str(jst.get("nome", ""))
			if nome == "":
				continue
			var stato_file := str(jst.get("stato", ""))
			var registrato := stato_file != ""
			if registrato:
				# FotoTavolo 3722-3742: una luce che non e' nel file e' spenta
				var righe := FileAccess.get_file_as_string(stato_file).replace("\t", " ").split("\n")
				var lette := 0
				for riga in righe:
					var p := riga.strip_edges().split(" ", false)
					if p.size() < 5 or p[0] != "foto" or p[1] != "luce" or p[2] == "":
						continue
					if not (p[3].is_valid_float() and p[4].is_valid_float()):
						continue
					_registrate[p[2].to_lower()] = p[3].to_float()
					lette += 1
				print("Play2D foto tavolo: recorded light state %s, %d lights" % [stato_file, lette])
			var v_luci = jst.get("luci", -1.0)
			_stati.append({
				"nome": nome,
				"libere": _vero(jst.get("libere", 0)),
				"luci": float(v_luci) if (v_luci is int or v_luci is float) else -1.0,
				"una": str(jst.get("una", "")),
				"registrato": registrato,
			})
	print("Play2D foto tavolo: %d states, %d frames each, folder %s" % [_stati.size(), _attesa, _out])


## Avvia la prova: vista e' la Vista2D del gioco, spec il file JSON (gia' globale).
func avvia(vista, spec: String) -> void:
	_vista = vista
	_play2d = vista.play2d_vista() if vista != null and vista.has_method("play2d_vista") else null
	_fonte = vista.play2d_fonte() if vista != null and vista.has_method("play2d_fonte") else null
	if _play2d == null or _fonte == null:
		push_error("Play2D foto tavolo: this game is not drawing with Play2D")
		_fine = true
		get_tree().quit(2)
		return
	_leggi(spec)
	if _fine:
		get_tree().quit(2)
		return
	set_process(true)


## Un fotogramma di FotoTavolo (3680-3815): conteggio, forzatura delle luci e della pallina, attesa e foto.
func _process(_delta: float) -> void:
	if _fine:
		return
	if _fatta:                       # la foto precedente e' su disco (3756-3761)
		_fatta = false
		_occupato = false
		_conta = 0
		_i += 1
	_frame += 1
	if _frame < 90:                  # il gioco si assesta (3749)
		return
	if _i >= _stati.size():
		_fine = true
		print("Play2D foto tavolo: done, %d states" % _stati.size())
		get_tree().quit()
		return
	var st: Dictionary = _stati[_i]
	_fonte.foto_tavolo_luci(bool(st["libere"]), float(st["luci"]), str(st["una"]), _registrate, bool(st["registrato"]))
	_fonte.foto_tavolo_nascondi_palline(true)
	if _occupato:
		return
	_conta += 1
	if _conta < _attesa:
		return
	_conta = 0
	_occupato = true
	# scheda dello stato: la stessa di FotoTavolo 3790-3800 (numeri del renderer, nulla di inventato qui)
	var scheda := {
		"nome": str(st["nome"]),
		"fit_x": float(_play2d.fit_x),
		"fit_y": float(_play2d.fit_y),
		"cotto_larghezza": float(_play2d.dati.baked_w),
		"cotto_altezza": float(_play2d.dati.baked_h),
		"luci": float(st["luci"]),
		"registrato": bool(st["registrato"]),
		"libere": bool(st["libere"]),
	}
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_scatta(_out.path_join(str(st["nome"]) + ".png"), scheda)


## Scatta la foto della finestra come CaptureScreenshot di FotoTavolo (3812-3813): dopo il disegno di questo fotogramma.
## La scheda riporta la misura VERA della foto (larghezza, altezza), come rt->GetWidth/Height del C++.
func _scatta(percorso: String, scheda: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("Play2D foto tavolo: photo not written (" + percorso + ")")
		_fatta = true
		return
	scheda["larghezza"] = img.get_width()
	scheda["altezza"] = img.get_height()
	if _out != "":
		var f := FileAccess.open(_out.path_join(str(scheda["nome"]) + "_schermo.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(scheda) + "\n")
			f.close()
	if img.save_png(percorso) != OK:
		push_error("Play2D foto tavolo: photo not written (" + percorso + ")")
	_fatta = true
