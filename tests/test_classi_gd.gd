# SPDX-License-Identifier: GPL-3.0-or-later
## GD3g — le classi vpx per gli script in GDScript (magnete, piatto, impulso): stessi numeri del VBScript,
## lettura/scrittura proprietà, spento con classi_vpx_gd=0, doppio oggetto sullo stesso sensore, timer e hit
## già nello script dell'utente.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_classi_gd.tscn
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const T := preload("res://tests/test_campi_nativi.gd")
const MotoreGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/motore_script_gd.gd")
const K := 50.0 / 26.9875

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _nome(campo: Dictionary) -> String:
	return str(TraduciEditor.campi(T._tavolo(campo))[0]["name"])


func giro(campo, testo: String, gd: bool, pos: Vector3, vel: Vector3, chiama := "", prima := Callable()) -> Dictionary:
	var tav = campo if (campo is Dictionary and campo.has("captive")) else T._tavolo(campo)
	var st = ScriptTavoloVPX.new()
	st.orologio_di_gioco = true
	var m = MotoreGD.new() if gd else ClassDB.instantiate("MotoreVPX")
	var car = st.carica_scena(m, TraduciEditor.scena_script(tav), testo, [ProjectSettings.globalize_path("res://scripts")])
	var f = CaricaVPX.da_info(TraduciEditor.dati_motore(tav), 1)["fisica"]
	var p = T.Ponte.new()
	p.collega(st, f)
	if prima.is_valid():
		prima.call()
	var avv = st.avvia()
	var b = f.nuova_pallina(pos, vel)
	var passi := []
	var prima_pallina := []
	var mid := []
	for i in 500:
		if i == 100 and chiama != "":
			mid.append(m.script_chiama_args(chiama, []))
		st.scatta_timer(f.tempo_ms)
		f.avanza_ms(1)
		passi.append([b.pos, b.vel])
		prima_pallina.append(f.palline[0].pos)
	return {"ok": car and avv, "passi": passi, "prima_pallina": prima_pallina, "st": st, "m": m, "f": f, "ponte": p, "mid": mid}


func _tavolo_prigioniera(attira) -> Dictionary:
	var tav: Dictionary = T._tavolo(attira)
	tav["campi"] = []
	tav["captive"] = [{"id": "pr1", "casa": Vector2(300, 400), "angolo": 0.0, "corsa": 90.0, "nome": "", "bersaglio": Vector2(300, 310)}]
	return tav


func scarto(a: Array, b: Array) -> float:
	var s := 0.0
	for i in a.size():
		s = maxf(s, maxf(a[i][0].distance_to(b[i][0]), a[i][1].distance_to(b[i][1])))
	return s


const VBS_PRIG := "ExecuteGlobal GetTextFile(\"core.vbs\")\nDim m1 : Set m1 = New cvpmCaptiveBall : m1.InitCaptive tps_prig_1_trig, tps_prig_1_muro, Array(tps_prig_1_casa), 0 : m1.CreateEvents \"m1\" : m1.Start"
const GD_PRIG := "var m1\nfunc inizio():\n\tm1 = vpx.prigioniera(pezzo(\"tps_prig_1_trig\"), pezzo(\"tps_prig_1_muro\"), pezzo(\"tps_prig_1_casa\"), 0)\n"


func _vbs_magnete(n: String, acceso: bool) -> String:
	return "ExecuteGlobal GetTextFile(\"core.vbs\")\nDim m1 : Set m1 = New cvpmMagnet : m1.InitMagnet %s, 5 : m1.CreateEvents \"m1\" : m1.MagnetOn = %s" % [n, "True" if acceso else "False"]


func _gd_magnete(n: String, acceso: bool) -> String:
	return "var m1\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tm1.MagnetOn = %s\n" % [n, "true" if acceso else "false"]


func _vbs_piatto(n: String, acceso: bool) -> String:
	return "ExecuteGlobal GetTextFile(\"core.vbs\")\nDim m1 : Set m1 = New cvpmTurntable : m1.InitTurntable %s, 10 : m1.CreateEvents \"m1\" : m1.SpinCW = True : m1.MotorOn = %s" % [n, "True" if acceso else "False"]


func _gd_piatto(n: String, acceso: bool) -> String:
	return "var m1\nfunc inizio():\n\tm1 = vpx.piatto(pezzo(\"%s\"), 10)\n\tm1.SpinCW = true\n\tm1.MotorOn = %s\n" % [n, "true" if acceso else "false"]


func _vbs_impulso(n: String) -> String:
	return "ExecuteGlobal GetTextFile(\"core.vbs\")\nDim m1 : Set m1 = New cvpmImpulseP : m1.InitImpulseP %s, 30, 0 : m1.CreateEvents \"m1\" : m1.Random 0\nSub spara()\n\tm1.AutoFire\nEnd Sub\n" % n


func _gd_impulso(n: String) -> String:
	return "var m1\nfunc inizio():\n\tm1 = vpx.impulso(pezzo(\"%s\"), 30, 0)\n\tm1.Random(0)\nfunc spara():\n\tm1.AutoFire()\n" % n


func _esito(r: Dictionary, chiave: String):
	if r.m == null or r.m._istanza == null:
		return null
	return r.m._istanza.get(chiave)


func _ready() -> void:
	await get_tree().process_frame
	get_tree().create_timer(60.0).timeout.connect(_scaduto)
	var t0 := Time.get_ticks_msec()
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		_fine()
		return
	var attira: Dictionary = T._campo_attira()
	var gira: Dictionary = T._campo_gira()
	var na := _nome(attira)
	var ng := _nome(gira)

	# 1. magnete
	var pos_m := Vector3(140 * K, 305 * K, 25)
	var vel_m := Vector3(11, 0, 0)
	var mv = giro(attira, _vbs_magnete(na, true), false, pos_m, vel_m)
	var mg = giro(attira, _gd_magnete(na, true), true, pos_m, vel_m)
	_prova("1 magnete: script avviati", mv.ok and mg.ok)
	var sm := scarto(mg.passi, mv.passi)
	_prova("1 magnete: GD = VBS (scarto %.9f)" % sm, sm <= 0.000001, "scarto %f" % sm)
	var msp = giro(attira, _gd_magnete(na, false), true, pos_m, vel_m)
	var ssp := scarto(mg.passi, msp.passi)
	_prova("1 magnete: acceso contro spento (scarto %.3f)" % ssp, ssp > 1.0, "scarto %f" % ssp)

	# 2. piatto
	var pos_p := Vector3(345 * K, 510 * K, 25)
	var vel_p := Vector3(6, 0, 0)
	var pv = giro(gira, _vbs_piatto(ng, true), false, pos_p, vel_p)
	var pg = giro(gira, _gd_piatto(ng, true), true, pos_p, vel_p)
	_prova("2 piatto: script avviati", pv.ok and pg.ok)
	var sp := scarto(pg.passi, pv.passi)
	_prova("2 piatto: GD = VBS (scarto %.9f)" % sp, sp <= 0.000001, "scarto %f" % sp)
	var psp = giro(gira, _gd_piatto(ng, false), true, pos_p, vel_p)
	var ssp2 := scarto(pg.passi, psp.passi)
	_prova("2 piatto: acceso contro spento (scarto %.3f)" % ssp2, ssp2 > 0.5, "scarto %f" % ssp2)

	# 3. impulso (spara a metà corsa: la pallina entra nel sensore verso il passo 45 ed è ancora dentro al passo 100)
	var iv = giro(attira, _vbs_impulso(na), false, pos_m, vel_m, "spara")
	var ig = giro(attira, _gd_impulso(na), true, pos_m, vel_m, "spara")
	_prova("3 impulso: script avviati", iv.ok and ig.ok)
	var si := scarto(ig.passi, iv.passi)
	_prova("3 impulso: GD = VBS (scarto %.9f)" % si, si <= 0.000001, "scarto %f" % si)
	var dy_v: float = absf((iv.passi[100][1] as Vector3).y - (iv.passi[99][1] as Vector3).y)
	var dy_g: float = absf((ig.passi[100][1] as Vector3).y - (ig.passi[99][1] as Vector3).y)
	var ball_on = null
	var og = _esito(ig, "m1")
	if og != null:
		ball_on = og.BallOn
	_prova("3 impulso: velocità y cambiata allo sparo (VBS %.4f, GD %.4f)" % [dy_v, dy_g], dy_v > 1.0 and dy_g > 1.0, "dy VBS %f GD %f mid=%s/%s ballon=%s" % [dy_v, dy_g, str(iv.mid), str(ig.mid), str(ball_on)])

	# 4. script GDScript che non usa vpx
	var r4 = giro(attira, "var esito = 1\nfunc inizio():\n\tesito = 2\n", true, pos_m, vel_m)
	_prova("4 senza vpx: avviato e _classi_vpx nullo", r4.ok and r4.m._classi_vpx == null, "classi=%s" % str(r4.m._classi_vpx))

	# 5. classi_vpx_gd = 0
	var t5 := "var m1\nvar nullo = false\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tnullo = m1 == null\n" % na
	var r5 = giro(attira, t5, true, pos_m, vel_m, "", func(): Parametri.fisica_tavolo["classi_vpx_gd"] = 0.0)
	Parametri.fisica_tavolo.erase("classi_vpx_gd")
	_prova("5 classi_vpx_gd=0: magnete nullo e partita avanti", r5.ok and _esito(r5, "nullo") == true and r5.passi.size() == 500, "nullo=%s" % str(_esito(r5, "nullo")))

	# 6. lettura delle proprietà
	var t6 := "var m1\nvar letto = false\nvar forza = 0.0\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tm1.MagnetOn = true\n\tletto = m1.MagnetOn\n\tforza = m1.Strength\n" % na
	var r6 = giro(attira, t6, true, pos_m, vel_m)
	var l6 = _esito(r6, "letto")
	var f6 = _esito(r6, "forza")
	_prova("6 lettura: MagnetOn true e Strength 5", r6.ok and l6 == true and f6 != null and absf(float(f6) - 5.0) <= 0.000001, "letto=%s forza=%s" % [str(l6), str(f6)])

	# 7. due oggetti sullo stesso sensore
	var t7 := "var m1\nvar primo = false\nvar secondo_nullo = false\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tprimo = m1 != null\n\tvar m2 = vpx.magnete(pezzo(\"%s\"), 5)\n\tsecondo_nullo = m2 == null\n" % [na, na]
	var r7 = giro(attira, t7, true, pos_m, vel_m)
	_prova("7 due oggetti: il secondo è nullo", _esito(r7, "primo") == true and _esito(r7, "secondo_nullo") == true, "primo=%s secondo=%s" % [str(_esito(r7, "primo")), str(_esito(r7, "secondo_nullo"))])

	# 8. timer già nello script
	var t8 := "var m1\nvar nullo = false\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tnullo = m1 == null\nfunc %s_Timer():\n\tpass\n" % [na, na]
	var r8 = giro(attira, t8, true, pos_m, vel_m)
	_prova("8 timer nello script: magnete nullo", _esito(r8, "nullo") == true, "nullo=%s" % str(_esito(r8, "nullo")))

	# 9. hit già nello script: conta 1 e il magnete attira come prima
	var t9 := "var m1\nvar conto = 0\nfunc inizio():\n\tm1 = vpx.magnete(pezzo(\"%s\"), 5)\n\tm1.MagnetOn = true\nfunc %s_Hit():\n\tconto += 1\n" % [na, na]
	var r9 = giro(attira, t9, true, pos_m, vel_m)
	var c9 = _esito(r9, "conto")
	_prova("9 hit nello script: conta 1", r9.ok and c9 != null and int(c9) == 1, "conto=%s" % str(c9))
	var s9 := scarto(r9.passi, mg.passi)
	_prova("9 hit nello script: magnete attira come al punto 1 (scarto %.9f)" % s9, s9 <= 0.000001, "scarto %f" % s9)

	# 10. memoria: sciogliendo la chiamata il tavolo e il motore si liberano
	var w10 = _memoria(attira, na)
	await get_tree().process_frame
	_prova("10 memoria: tavolo liberato", w10[0].get_ref() == null)
	_prova("10 memoria: motore liberato", w10[1].get_ref() == null)

	# 11. prigioniera: stessi numeri del VBScript
	var tp = _tavolo_prigioniera(attira)
	var pos_g := Vector3(300.0 * K, 480.0 * K, 25.0)
	var vel_g := Vector3(0, -800.0 * K / 100.0, 0)
	var rv = giro(tp, VBS_PRIG, false, pos_g, vel_g)
	var rg = giro(tp, GD_PRIG, true, pos_g, vel_g)
	var s11 := scarto(rg.passi, rv.passi)
	_prova("11 prigioniera: pallina di gioco GD = VBS (scarto %.9f)" % s11, rv.ok and rg.ok and s11 <= 0.000001, "ok %s/%s scarto %f" % [str(rv.ok), str(rg.ok), s11])
	var d11 := 0.0
	var n11: int = mini(rg.prima_pallina.size(), rv.prima_pallina.size())
	for i in n11:
		d11 = maxf(d11, rg.prima_pallina[i].distance_to(rv.prima_pallina[i]))
	var mossa := 0.0
	for i in rg.prima_pallina.size():
		mossa = maxf(mossa, rg.prima_pallina[i].distance_to(rg.prima_pallina[0]))
	_prova("11 prigioniera: strada GD = VBS (max %.9f)" % d11, n11 == 500 and rg.prima_pallina.size() == rv.prima_pallina.size() and d11 <= 0.000001, "n %d/%d max %f" % [rg.prima_pallina.size(), rv.prima_pallina.size(), d11])
	_prova("11 prigioniera: si muove (max %.3f)" % mossa, mossa > 50.0, "mossa %f" % mossa)

	_prova("tempo entro 60 s (%d ms)" % (Time.get_ticks_msec() - t0), Time.get_ticks_msec() - t0 < 60000)
	_fine()


func _scaduto() -> void:
	print("TEMPO SCADUTO (60 s)")
	falliti += 1
	_fine()


func _fine() -> void:
	print("==== CLASSI GD: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(falliti)


func _memoria(attira, n: String) -> Array:
	var tav = T._tavolo(attira)
	var st = ScriptTavoloVPX.new()
	var m = MotoreGD.new()
	st.carica_scena(m, TraduciEditor.scena_script(tav), "var a\nfunc inizio():\n\ta = vpx.magnete(pezzo(\"%s\"), 5)\n" % n, [ProjectSettings.globalize_path("res://scripts")])
	m.script_imposta_chiamata(func(a, b, c, d): return st._chiamata_ponte(a, b, c, d))
	st.avvia()
	m.script_imposta_chiamata(Callable())
	return [weakref(st), weakref(m)]
