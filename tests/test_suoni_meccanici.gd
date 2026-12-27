# SPDX-License-Identifier: GPL-3.0-or-later
## Rumori meccanici di TPS (27/12/2026): con «suoni_meccanici: tps» nel tavolo l'editor li suona e l'esportazione li mette nel gioco.
## In ogni caso l'esportazione copia solo i suoni che lo script nomina. Avvio: godot --headless --path . --script res://tests/test_suoni_meccanici.gd
extends SceneTree
const BASE := "res://addons/themelooh_pinball_studio/"
var ok := 0
var falliti := 0
func _prova(n: String, v: bool, d = "") -> void:
	if v: ok += 1; print("OK       ", n)
	else: falliti += 1; print("FALLITO  ", n, "  ", d)
func _scrivi(f: String, t: String) -> void:
	DirAccess.make_dir_recursive_absolute(f.get_base_dir()); var x := FileAccess.open(f, FileAccess.WRITE); x.store_string(t); x.close()
func _initialize() -> void:
	if not ResourceLoader.exists(BASE + "motore/suoni_meccanici.gd"):
		print("FALLITO  manca motore/suoni_meccanici.gd"); print("ESITO OK 0 FALLITI 1"); quit(1); return
	var SM = load(BASE + "motore/suoni_meccanici.gd"); var ES = load(BASE + "editor/esportazione.gd"); var ST = load(BASE + "motore_vpx/script_tavolo_vpx.gd")
	for c in [["Flipper_L01", "paletta_su"], ["Flipper_Left_Down_3", "paletta_giu"], ["BALLROLL_2", "piano"], ["RampLoop4", "piano_rampa"], ["WireLoop4", "aste"], ["Coin_In_2", "gettone"], ["Plunger_Release_No_Ball", "lancio_vuoto"], ["fx_target", "medio"]]:
		_prova(c[0] + " = " + c[1], str(SM.per_nome(c[0])).get_file().begins_with(c[1] + "_") and FileAccess.file_exists(SM.per_nome(c[0])), SM.per_nome(c[0]))
	for n in ["vo_jackpot", "m_main", "sfx_gate_opens", ""]: _prova("«%s» non e' meccanico" % n, SM.per_nome(n) == "", SM.per_nome(n))
	var varianti := {}
	for i in range(1, 9): varianti[SM.per_nome("Rubber_%d" % i)] = true
	_prova("varianti diverse per numero", varianti.size() == 6, varianti.size())
	# script: nomi interi, inizio di nome, variabile, commento, maiuscole
	var vbs := "Sub A\r\n PlaySound \"Flipper_L0\" & Int(Rnd*9)+1\r\n PlaySound \"VO_Uno\" ' \"vo_commento\"\r\n s = \"vo_var\" : PlaySound s & \"_2\"\r\n x = \"it's\" : PlaySound \"vo_dopo\"\r\n y = \"vo\" \r\nEnd Sub\r\n"
	var tutti := ["Flipper_L01", "vo_uno", "vo_commento", "vo_var_2", "vo_dopo", "gate_1", "vo_mai"]
	for modo: String in ["", "tps"]:
		var rad := ProjectSettings.globalize_path("user://prova_suoni_meccanici/" + ("tps" if modo else "propri")); var pk := rad + "/t/tavolo"; var gioco := rad + "/uscita/gioco"
		for s in tutti: DirAccess.remove_absolute(gioco + "/pack/sounds/" + s + ".ogg"); DirAccess.remove_absolute(gioco + "/pack/sounds/" + s + ".wav"); DirAccess.remove_absolute(gioco + "/pack/sounds/" + s + ".json")
		_scrivi(pk + "/script.vbs", vbs)
		for s in tutti: _scrivi(pk + "/sounds/" + s + ".ogg", "SUONO " + s); _scrivi(pk + "/sounds/" + s + ".json", "{\"output_target\":\"backglass\",\"volume_offset\":-20,\"import_path\":\"" + s + ".ogg\"}")
		var d := {"vpx_pack": pk}
		if modo: d["suoni_meccanici"] = modo
		var r: Dictionary = ES.copia_cottura_e_pack(d, rad, gioco); var q := gioco + "/pack/sounds/"; var c: String = modo + ": "
		for s in ["vo_uno", "vo_var_2", "vo_dopo"]: _prova(c + s + " copiato identico", FileAccess.get_file_as_string(q + s + ".ogg") == "SUONO " + s and FileAccess.file_exists(q + s + ".json"))
		for s in ["vo_commento", "gate_1", "vo_mai"]: _prova(c + s + " non chiamato: resta fuori", not FileAccess.file_exists(q + s + ".ogg") and not FileAccess.file_exists(q + s + ".wav") and not FileAccess.file_exists(q + s + ".json"))
		_prova(c + "conta i suoni lasciati fuori", int(r.get("suoni_non_usati", -1)) == 3, r.get("suoni_non_usati"))
		if modo:
			_prova("tps: paletta sostituita", FileAccess.get_file_as_bytes(q + "Flipper_L01.wav") == FileAccess.get_file_as_bytes(SM.per_nome("Flipper_L01")) and not FileAccess.file_exists(q + "Flipper_L01.ogg"))
			var j = JSON.parse_string(FileAccess.get_file_as_string(q + "Flipper_L01.json"))
			_prova("tps: scheda aggiornata", j is Dictionary and int(j["volume_offset"]) == 0 and j["import_path"] == "Flipper_L01.wav" and j["output_target"] == "backglass", j)
			_prova("tps: l'opzione non resta nel gioco", not d.has("suoni_meccanici"))
		else: _prova("propri: paletta del tavolo", FileAccess.get_file_as_string(q + "Flipper_L01.ogg") == "SUONO Flipper_L01")
		_prova(c + "il tavolo di partenza non cambia", FileAccess.get_file_as_string(pk + "/sounds/Flipper_L01.ogg") == "SUONO Flipper_L01" and FileAccess.file_exists(pk + "/sounds/vo_mai.ogg"))
		# in gioco, dall'editor
		var st = ST.new(); st._pack = pk; st.suoni_tps = modo == "tps"; st._leggi_suoni_pack(); var s0: Dictionary = st._suoni_pack["flipper_l01"]
		_prova(c + "in partita la paletta e' quella giusta", (s0["file"] == SM.per_nome("Flipper_L01") and int(s0["volume"]) == 0 and int(s0["freq"]) == 44100 and s0["target"] == "backglass") if modo else s0["file"] == pk + "/sounds/Flipper_L01.ogg", s0)
		_prova(c + "in partita la voce resta del tavolo", st._suoni_pack["vo_uno"]["file"] == pk + "/sounds/vo_uno.ogg" and int(st._suoni_pack["vo_uno"]["volume"]) == -20)
		if st is Node: st.free()
	print("ESITO OK %d FALLITI %d" % [ok, falliti]); quit(1 if falliti else 0)
