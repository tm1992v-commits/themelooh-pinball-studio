# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA con la finestra: un tavolo vero finisce la partita, si scrive "TPS" con palette e START, si controlla tutto.
## godot --path . res://tests/prova_classifica_vera.tscn -- --tavolo_file=… --finestra "--fine=VBScript che finisce la partita" --foto_in=CARTELLA
extends Node
var _esito := []

func _ready() -> void:
	ClassificaTavolo.cartella_di_prova = "user://prova_classifica_vera/" + Parametri.arg("foto_in").get_file()
	for f in DirAccess.get_files_at(ClassificaTavolo.cartella_di_prova):
		DirAccess.remove_absolute(ClassificaTavolo.cartella_di_prova.path_join(f))
	var m: Node = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	await _aspetta(4.0)
	var st = m.tavolo.script_tavolo() if m.tavolo.has_method("script_tavolo") else null
	var dir: String = Parametri.arg("foto_in")
	print("PREDEFINITE ", m.regole.classifica.primi(4))
	var visto := {"p": 0}
	if st != null:
		st.partita_finita.connect(func(p): visto["p"] = p)
		var fatto := false
		if st._motore is Object and "_istanza" in st._motore:        # tavolo in GDScript: --fine=nome della funzione
			st._motore._istanza.set("Punti", 987654321)
			fatto = st._motore.script_chiama_args(Parametri.arg("fine"), [])
		else:
			fatto = st._motore.script_esegui(Parametri.arg("fine"))
		if not fatto: print("ERRORE SCRIPT ", st._motore.script_errore())
	else:
		m.regole.punti = 987654321
		m.regole._fine_partita()
	await _aspetta(1.2)
	_dico("finestra aperta", m.scrivi_nome.aperta and get_tree().paused)
	if not m.scrivi_nome.aperta:
		get_tree().quit(1); return
	for c in ["T", "P", "S", ">"]:
		for k in 60:
			if m.regole.scrittura.scelto() == c: break
			await _tasto("paletta_dx" if c != ">" else "paletta_sx")
		if c == ">":
			await _foto(dir.path_join("nome.png"))
		await _tasto("start")
	await _aspetta(0.3)
	await _foto(dir.path_join("elenco.png"))
	_dico("primo posto TPS", m.regole.classifica.voci[0][0] == "TPS")
	var j = JSON.parse_string(FileAccess.get_file_as_string(m.regole.classifica.file))
	_dico("file su disco", j is Dictionary and j["voci"][0]["nome"] == "TPS")
	var cod: String = str(m.tavolo.d.get("codice_tavolo", ""))
	if cod != "":
		_dico("il file ha il codice del tavolo", ClassificaTavolo.codice_valido(cod) and j["id"] == cod and m.regole.classifica.file.get_file() == cod + ".json")
	_dico("il punteggio ha il suo codice, le predefinite no", ClassificaTavolo.codice_valido(str(j["voci"][0]["codice"])) and (int(j["voci"][1]["punti"]) == 0 or str(j["voci"][1]["codice"]) == ""))
	if st != null and st._convenzione_record:
		_dico("lo script conosce il nome", str(st._motore.script_valuta("HighScoreName(0)")) == "TPS")
	await _aspetta(0.8)
	await _tasto("start")
	await _aspetta(1.0)
	_dico("finestra chiusa, gioco ripartito", not m.scrivi_nome.aperta and not get_tree().paused)
	if st != null: _dico("nessun errore dello script", (st.rapporto()["errori"] as Array).is_empty())
	if st != null and not (st.rapporto()["errori"] as Array).is_empty(): print(st.rapporto()["errori"].slice(0, 4))
	print("==== CLASSIFICA VERA: %d OK, %d FALLITI ==== punti %d" % [_esito.count(true), _esito.count(false), visto["p"]])
	get_tree().quit(0 if not _esito.has(false) else 1)

func _dico(t: String, ok: bool) -> void:
	_esito.append(ok); print("OK       " if ok else "FALLITO  ", t)

func _aspetta(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func _foto(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)

func _tasto(a: String) -> void:
	for giu in [true, false]:
		var e := InputEventAction.new(); e.action = a; e.pressed = giu
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
