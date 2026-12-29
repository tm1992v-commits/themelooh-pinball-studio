# SPDX-License-Identifier: GPL-3.0-or-later
## Scene animate sul tavolo (25/12/2026): grafica/scene_vive.gd legge scene.json della cottura.
## Avvio: godot --headless --path . res://tests/test_scene_vive.tscn
extends Node
const FILE := "res://addons/themelooh_pinball_studio/grafica/scene_vive.gd"
var ok := 0
var falliti := 0
var palle: Array = []

func _palle() -> Array:
	return palle

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://prova_scene/scene")
	Image.create_empty(80, 60, false, Image.FORMAT_RGBA8).save_png("user://prova_scene/scene/a.png")      # 4 colonne x 2 righe da 20x30
	var f := FileAccess.open("user://prova_scene/scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"scene": [
		{"nome": "ali", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [100, 200], "scala": 0.5, "livello": "sotto", "riposo": "fermo",
			"serie": {"fermo": {"primo": 0, "quanti": 1, "al_secondo": 1}, "colpo": {"primo": 2, "quanti": 4, "al_secondo": 10}},
			"eventi": [{"tipo": "bumper", "id": "Bumper1", "serie": "colpo", "pausa": 0.3}]},
		{"nome": "gatto", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [10, 10], "riposo": "gira", "serie": {"gira": {"primo": 0, "quanti": 8, "al_secondo": 10}}},
		{"nome": "pupilla", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [300, 300], "riposo": "ferma", "serie": {"ferma": {"primo": 0, "quanti": 1, "al_secondo": 1}},
			"segue": {"raggio": [10, 4], "distanza": 100, "velocita": 1000}},
		{"nome": "lampo", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [50, 50], "serie": {"via": {"primo": 0, "quanti": 2, "al_secondo": 10}},
			"eventi": [{"tipo": "ricaduta", "serie": "via"}]},
		{"nome": "coperchio", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [60, 60], "riposo": "chiuso",
			"serie": {"chiuso": {"primo": 0, "quanti": 1, "al_secondo": 1}, "scorre": {"primo": 0, "quanti": 5, "al_secondo": 10}, "esce": {"primo": 5, "quanti": 3, "al_secondo": 10}},
			"eventi": [{"tipo": "captive", "serie": "scorre", "passo": 2, "alla_fine": "esce"}]},
		{"nome": "porta", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [70, 70], "riposo": "chiusa", "serie": {"chiusa": {"primo": 0, "quanti": 1, "al_secondo": 1}, "apre": {"primo": 2, "quanti": 4, "al_secondo": 10}},
			"eventi": [{"tipo": "script", "id": "GateRampL_Hit", "serie": "apre"}]},
		{"nome": "stanze", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [80, 80], "riposo": "chiusa", "serie": {"chiusa": {"primo": 0, "quanti": 1, "al_secondo": 1}, "x": {"primo": 0, "quanti": 1, "al_secondo": 1}, "uno": {"primo": 3, "quanti": 1, "al_secondo": 1}, "due": {"primo": 6, "quanti": 1, "al_secondo": 1}},
			"eventi": [{"tipo": "stanza", "id": "a", "serie": "x", "passo": 1, "alla_fine": ["uno", "due"]}, {"tipo": "stanza", "id": "b", "serie": "x", "passo": 1, "alla_fine": ["uno", "due"]}]},
		{"nome": "testa", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [500, 500], "riposo": "f", "serie": {"f": {"primo": 0, "quanti": 1, "al_secondo": 1}}, "guarda": {"primo": 1, "quanti": 5}},
		{"nome": "anello", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [90, 90], "riposo": "f", "serie": {"f": {"primo": 0, "quanti": 1, "al_secondo": 1}}, "valore": {"id": "nPagine", "primo": 0, "quanti": 4}},
		{"nome": "rotta", "foglio": "scene/manca.png", "riquadro": [20, 30], "centro": [0, 0], "serie": {}}]}))
	f.close()
	var classe = load(FILE) if ResourceLoader.exists(FILE) else null
	_prova("scene_vive.gd esiste", classe != null)
	if classe != null:
		var s = classe.new()
		add_child(s)
		s.set_process(false)
		_prova("prepara: 9 scene, quella senza foglio saltata", s.prepara("user://prova_scene/scene.json", _palle) == 9)
		var ali: Sprite2D = s.nodo("ali")
		var gatto: Sprite2D = s.nodo("gatto")
		var pup: Sprite2D = s.nodo("pupilla")
		var lampo: Sprite2D = s.nodo("lampo")
		var cop: Sprite2D = s.nodo("coperchio")
		var testa: Sprite2D = s.nodo("testa")
		var girata := []
		for dove in [Vector3(300, 500, 9), Vector3(500, 200, 9), Vector3(800, 500, 9), Vector3(300, 800, 9)]:
			palle = [dove]
			for i in 30:
				s.avanza(0.1)
			girata.append(testa.frame)
		palle = []
		_prova("guarda la pallina: sinistra, su, destra, dietro a sinistra", girata == [1, 3, 5, 1], str(girata))
		var vista = load("res://addons/themelooh_pinball_studio/grafica/vista_2d.gd")
		var risposte := [vista.risposta_script([true, "3"]), vista.risposta_script([true, "0"]), vista.risposta_script("7"), vista.risposta_script("true"), vista.risposta_script([false, "errore"])]
		_prova("i numeri dello script restano numeri", str(risposte) == '["3", "0", "7", "true", <null>]', str(risposte))
		var anello: Sprite2D = s.nodo("anello")
		var conto := {"v": 2}
		s.valuta_script(func(e): return conto["v"] if e == "nPagine" else null)
		for i in 20:
			s.avanza(0.1)
		var due := anello.frame
		conto["v"] = 99
		for i in 20:
			s.avanza(0.1)
		_prova("valore dello script, col massimo", due == 2 and anello.frame == 3, "%d %d" % [due, anello.frame])
		var stz: Sprite2D = s.nodo("stanze")
		var viste := []
		for chi in ["a", "b", "a"]:
			s.evento("stanza", chi, Vector2.ZERO)
			s.avanza(0.1)
			viste.append(stz.frame)
			s.avanza(2.0)
			s.avanza(0.1)
		_prova("finali a turno, anche da eventi diversi", viste == [3, 6, 3], str(viste))
		s.evento("captive", "x", Vector2.ZERO)
		s.avanza(0.15)
		_prova("a tacche: si muove verso la tacca", cop.frame == 1, str(cop.frame))
		s.avanza(5.0)
		_prova("a tacche: resta alla tacca 2", cop.frame == 2 and cop.visible, str(cop.frame))
		s.evento("captive", "x", Vector2.ZERO)
		s.avanza(0.0)
		_prova("a tacche: riparte da dov'era", cop.frame == 2, str(cop.frame))
		s.avanza(5.0)
		_prova("a tacche: resta alla tacca 4", cop.frame == 4, str(cop.frame))
		s.evento("captive", "x", Vector2.ZERO)
		s.avanza(0.0)
		_prova("a tacche: finite, parte il finale", cop.frame == 5, str(cop.frame))
		s.evento("captive", "x", Vector2.ZERO)
		s.avanza(0.1)
		_prova("a tacche: il finale non si interrompe", cop.frame == 6, str(cop.frame))
		s.avanza(5.0)
		_prova("a tacche: poi si richiude", cop.frame == 0 and cop.visible, str(cop.frame))
		_prova("posizione e scala", ali.position == Vector2(100, 200) and ali.scale == Vector2(0.5, 0.5))
		_prova("4 colonne e 2 righe dal foglio", ali.hframes == 4 and ali.vframes == 2)
		_prova("senza riposo e' nascosta", not lampo.visible)
		s.evento("bumper", "bumper2", Vector2.ZERO)
		s.avanza(0.01)
		_prova("evento di un altro pezzo: niente", ali.frame == 0)
		s.evento("bumper", "bumper1", Vector2.ZERO)                    # il tavolo manda i nomi in minuscolo
		s.avanza(0.0)
		_prova("colpo: primo fotogramma subito", ali.frame == 2, str(ali.frame))
		s.avanza(0.15)
		_prova("colpo: a 0,15 s il secondo", ali.frame == 3, str(ali.frame))
		s.evento("bumper", "bumper1", Vector2.ZERO)
		s.avanza(0.0)
		_prova("dentro la pausa non riparte", ali.frame == 3, str(ali.frame))
		s.avanza(0.2)
		s.evento("bumper", "bumper1", Vector2.ZERO)
		s.avanza(0.0)
		_prova("dopo la pausa riparte", ali.frame == 2, str(ali.frame))
		s.avanza(0.41)
		_prova("finito il colpo torna a riposo", ali.frame == 0, str(ali.frame))
		s.evento("ricaduta", "lancio", Vector2.ZERO)
		s.avanza(0.05)
		_prova("evento senza id: vale per tutti, si vede", lampo.visible)
		s.avanza(0.3)
		_prova("finita la serie si nasconde di nuovo", not lampo.visible)
		var g0 := gatto.frame
		s.avanza(0.1)
		_prova("il riposo gira in ciclo", gatto.frame == (g0 + 1) % 8, "%d -> %d" % [g0, gatto.frame])
		palle = [Vector3(400, 300, 11), Vector3(900, 900, 11)]
		s.avanza(1.0)
		_prova("la pupilla va verso la pallina piu' vicina", pup.position.is_equal_approx(Vector2(310, 300)), str(pup.position))
		palle = [Vector3(300, 250, 11)]
		s.avanza(1.0)
		_prova("a meta' distanza, meta' spostamento", pup.position.is_equal_approx(Vector2(300, 298)), str(pup.position))
		palle = []
		s.avanza(1.0)
		_prova("senza palline torna al centro", pup.position.is_equal_approx(Vector2(300, 300)), str(pup.position))
		var m: ShaderMaterial = ali.material
		_prova("livello sotto ha lo shader, sopra no", m != null and gatto.material == null)
		if m != null:
			palle = [Vector3(105, 200, 11), Vector3(800, 800, 11)]
			s.avanza(0.0)
			var v: Array = Array(m.get_shader_parameter("palline"))
			_prova("buco per la sola pallina vicina, in misure dello sprite", int(m.get_shader_parameter("quante")) == 1 and Vector3(v[0]).is_equal_approx(Vector3(10, 0, 22)), str(v))
			palle = []
			s.avanza(0.0)
			_prova("pallina lontana: nessun buco", int(m.get_shader_parameter("quante")) == 0)
		# 26/12: pezzi che conosce solo lo script (cancelletti delle rampe dell'Egizio): la scena ascolta la Sub chiamata dal motore
		var conta := {"GateRampL_Hit": 4}
		var porta: Sprite2D = s.nodo("porta")
		s.conta_script(func(): return conta)
		s.avanza(0.0)
		_prova("script: le chiamate di prima non contano", porta != null and porta.frame == 0)
		conta["Altro_Hit"] = 1
		s.avanza(0.0)
		_prova("script: un'altra Sub non fa niente", porta != null and porta.frame == 0)
		conta["GateRampL_Hit"] = 5
		s.avanza(0.0)
		_prova("script: Sub chiamata = parte la serie", porta != null and porta.frame == 2, str(porta.frame) if porta else "")
		s.avanza(1.0)
		conta.clear()
		s.avanza(0.0)
		_prova("script ripartito da zero: niente", porta != null and porta.frame == 0)
		conta["GateRampL_Hit"] = 1
		s.avanza(0.0)
		_prova("script ripartito: la prima chiamata conta", porta != null and porta.frame == 2)
		# 26/12: fatti interni dello script (missione, tilt, combinazione): evento "quando" = condizione diventata vera o conteggio salito
		var valori := {"Conta": "3", "Vera": "0"}
		var q: Node2D = classe.new()
		var fq := FileAccess.open("user://prova_scene/quando.json", FileAccess.WRITE)
		fq.store_string(JSON.stringify({"scene": [{"nome": "q", "foglio": "scene/a.png", "riquadro": [20, 30], "centro": [10, 10], "riposo": "fermo", "serie": {"fermo": {"primo": 0, "quanti": 1, "al_secondo": 1}, "uno": {"primo": 2, "quanti": 2, "al_secondo": 10}, "due": {"primo": 5, "quanti": 2, "al_secondo": 10}},
			"eventi": [{"tipo": "quando", "id": "Conta", "serie": "uno"}, {"tipo": "quando", "id": "Vera", "serie": "due"}]}]}))
		fq.close()
		q.prepara("user://prova_scene/quando.json", _palle)
		var nq: Sprite2D = q.nodo("q")
		if not q.has_method("valuta_script"):
			_prova("quando: la funzione esiste", false)
		else:
			q.valuta_script(func(e): return valori.get(e))
			var gira := func(): for i in 12: q.avanza(0.05)
			gira.call()
			_prova("quando: il valore di partenza non conta", nq.frame == 0, str(nq.frame))
			valori["Conta"] = "4"
			var visti := []
			for i in 12:
				q.avanza(0.05)
				visti.append(nq.frame)
			_prova("quando: il conteggio sale = parte la serie, una volta", 2 in visti and visti[-1] == 0 and not 5 in visti, str(visti))
			valori["Conta"] = "1"
			gira.call()
			_prova("quando: il conteggio scende = niente", nq.frame == 0)
			valori["Vera"] = "-1"
			visti = []
			for i in 24:
				q.avanza(0.05)
				visti.append(nq.frame)
			_prova("quando: condizione diventata vera = parte e non si ripete", 5 in visti and visti[-1] == 0, str(visti))
			valori["Vera"] = null
			gira.call()
			_prova("quando: nessuna risposta = niente", nq.frame == 0)
		# palette alzate: lo sprite "sotto" si buca dove passa la paletta (alfa della sua immagine)
		var palco := {"lis": []}
		var senza_browser = classe.new()      # fuori dal browser (Linux) le palette non si toccano: comportamento gia' provato
		add_child(senza_browser)
		senza_browser.set_process(false)
		senza_browser.prepara("user://prova_scene/scene.json", _palle, func(): return palco["lis"])
		senza_browser.avanza(0.0)
		_prova("fuori dal browser lo shader e' quello di prima", not "palette" in senza_browser.nodo("ali").material.shader.code)
		Parametri.argomenti["come_browser"] = "1"
		var pv = classe.new()
		add_child(pv)
		pv.set_process(false)
		var tex_p := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
		var vicina := {"tex": tex_p, "rett": Rect2(0, 0, 20, 30), "uv": Rect2(0, 0, 0.25, 0.5), "perno": Vector2(120, 210), "seno": 0.6, "coseno": 0.8}
		var lontana := {"tex": tex_p, "rett": Rect2(0, 0, 20, 30), "uv": Rect2(0, 0, 0.25, 0.5), "perno": Vector2(600, 600), "seno": 0.6, "coseno": 0.8}
		palco["lis"] = [vicina]
		pv.prepara("user://prova_scene/scene.json", _palle, func(): return palco["lis"])
		pv.avanza(0.0)
		var mp: ShaderMaterial = pv.nodo("ali").material
		var gp: PackedVector4Array = mp.get_shader_parameter("giro_p") if mp.get_shader_parameter("giro_p") != null else PackedVector4Array()
		_prova("paletta vicina: quante_palette 1 e giro_p giusto", int(mp.get_shader_parameter("quante_palette")) == 1 and gp.size() >= 1 and gp[0].is_equal_approx(Vector4(120, 210, 0.6, 0.8)), str(gp))
		palco["lis"] = [lontana]
		pv.avanza(0.0)
		_prova("paletta lontana: quante_palette 0", int(mp.get_shader_parameter("quante_palette")) == 0, str(mp.get_shader_parameter("quante_palette")))
		Parametri.argomenti.erase("come_browser")
		var qp = m.get_shader_parameter("quante_palette") if m != null else null
		_prova("senza terzo argomento: nessuna palette", m != null and (qp == null or int(qp) == 0), str(qp))
		_prova("file che manca = 0 scene", classe.new().prepara("user://non_esiste.json", _palle) == 0)
	print("==== SCENE VIVE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
