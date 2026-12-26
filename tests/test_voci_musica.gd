# SPDX-License-Identifier: GPL-3.0-or-later
## Voci dello script quando sono tutte accese (26/12/2026): la musica non si spegne mai.
## Avvio: godot --headless --audio-driver Dummy --path . res://tests/test_voci_musica.tscn
extends Node
var ok := 0
var falliti := 0
var wav := ""


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


## WAV di prova: 22050 Hz, 16 bit, mono, silenzio (stessa testa di test_suoni_script.gd)
func _wav_prova(campioni: int) -> PackedByteArray:
	var b := PackedByteArray()
	var i16 := func(n: int) -> PackedByteArray:
		var x := PackedByteArray()
		x.append(n & 0xFF)
		x.append((n >> 8) & 0xFF)
		return x
	var i32 := func(n: int) -> PackedByteArray:
		var x := PackedByteArray()
		x.append(n & 0xFF)
		x.append((n >> 8) & 0xFF)
		x.append((n >> 16) & 0xFF)
		x.append((n >> 24) & 0xFF)
		return x
	b.append_array("RIFF".to_ascii_buffer())
	b.append_array(i32.call(36 + campioni * 2))
	b.append_array("WAVEfmt ".to_ascii_buffer())
	b.append_array(i32.call(16))
	b.append_array(i16.call(1))
	b.append_array(i16.call(1))
	b.append_array(i32.call(22050))
	b.append_array(i32.call(44100))
	b.append_array(i16.call(2))
	b.append_array(i16.call(16))
	b.append_array("data".to_ascii_buffer())
	b.append_array(i32.call(campioni * 2))
	for _i in campioni:
		b.append_array(i16.call(0))
	return b


func _dati(nome: String, rip: int, restart: bool) -> Dictionary:
	return {"nome": nome, "file": wav, "guadagno": 1.0, "pan": 0.0, "ripetizioni": rip, "tono": 1.0,
		"restart": restart, "usesame": false}


func _accesa(nome: String) -> bool:
	var voci: Array = Audio.voci_script(nome)
	if voci.size() != 1:
		return false
	var p: AudioStreamPlayer = voci[0].get("player", null)
	return p != null and p.playing


func _ready() -> void:
	await get_tree().process_frame
	var dir := ProjectSettings.globalize_path("user://prova_voci_musica")
	DirAccess.make_dir_recursive_absolute(dir)
	wav = dir.path_join("silenzio2s.wav")
	var f := FileAccess.open(wav, FileAccess.WRITE)
	f.store_buffer(_wav_prova(44100))        # 2 secondi a 22050 Hz
	f.close()

	# (a) musica in ciclo, poi una raffica di 60 suoni brevi non in ciclo
	_prova("(a) la musica parte", Audio.suona_script(_dati("musica", -1, true)))
	for i in 60:
		Audio.suona_script(_dati("s%d" % i, 1, false))
	await get_tree().create_timer(0.1).timeout
	_prova("(a) dopo 60 suoni la musica e' ancora accesa e suona", _accesa("musica"),
		"voci musica=%d" % Audio.voci_script("musica").size())
	var tot: int = Audio.voci_script().size()
	_prova("(a) voci accese non oltre 32", tot <= 32, str(tot))

	# (b) dopo la raffica un suono nuovo parte davvero
	var partito: bool = Audio.suona_script(_dati("dopo", 1, false))
	_prova("(b) suona_script restituisce true ed e' in voci_script", partito and _accesa("dopo"),
		"partito=%s voci=%d" % [str(partito), Audio.voci_script("dopo").size()])

	# (c) 32 suoni tutti in ciclo, poi uno breve: nessuno dei 32 si spegne e quello breve parte
	Audio.ferma_script("musica")
	Audio.ferma_script("dopo")
	for i in 60:
		Audio.ferma_script("s%d" % i)
	for i in 32:
		Audio.suona_script(_dati("c%d" % i, -1, false))
	var corto: bool = Audio.suona_script(_dati("corto", 1, false))
	var in_ciclo := 0
	for i in 32:
		if _accesa("c%d" % i):
			in_ciclo += 1
	_prova("(c) i 32 suoni in ciclo restano tutti accesi e quello breve parte",
		in_ciclo == 32 and corto and _accesa("corto"),
		"ciclo=%d/32 corto=%s voci corto=%d" % [in_ciclo, str(corto), Audio.voci_script("corto").size()])

	# (d) ferma_script("musica") la spegne ancora
	var ripartita: bool = Audio.suona_script(_dati("musica", -1, true))
	var prima: int = Audio.voci_script("musica").size()
	Audio.ferma_script("musica")
	_prova("(d) ferma_script spegne la musica", ripartita and prima == 1 and Audio.voci_script("musica").is_empty(),
		"ripartita=%s prima=%d dopo=%d" % [str(ripartita), prima, Audio.voci_script("musica").size()])

	print("==== VOCI MUSICA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
