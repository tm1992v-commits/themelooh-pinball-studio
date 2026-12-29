# SPDX-License-Identifier: GPL-3.0-or-later
## E12a (20/12/2026) – I PARAMETRI DI VUPIICS NEL TAVOLO, NELLE SURFACE/RUBBER, NELLE RAMP E NEI GATE.
##
## Per ogni campo (Passi 1, 2, 3 di E12_analisi): scritto nel tavolo → arriva al pezzo di VUPIICS → arriva al mondo
## C++ (getter: MotoreVPX.stato_tavolo / leggi_collider / leggi_mobile_proprieta) → cambia la fisica (prove negative:
## due valori diversi danno risultati diversi). Nessun nome di tavolo di terzi: solo tavoli sintetici nostri.
## Avvio: godot --headless --path . res://tests/test_parametri_vpx.tscn
extends Node

const P := preload("res://addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd")
const S := 50.0 / 26.9875          # VPU per mm (TraduciEditor.VPU_PER_MM)
const MM := 26.9875 / 50.0         # mm per VPU
const VPU_VPT_MM_S := 53.975       # 1 VPU/VPT in mm/s

var ok := 0
var falliti := 0
var numeri := {}


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _vicino(a: float, b: float, eps := 1.0e-4) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== PARAMETRI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_passo1_tavolo()
	_passo1_pannello()
	_passo1_vetro()
	_passo1_pallina()
	_passo2_superficie()
	_passo2_gomma()
	_passo3_rampa()
	_passo3_cancello()
	_passo4_flipper()
	_passo5_bumper()
	_passo5_buca()
	_passo5_spinner()
	_passo5_sensore()
	_passo5_bersaglio()
	_passo6_materiali()
	_passo6_pannello()
	_passo7_molla()
	_passo7_pannello()
	_stampa_fine()


func _stampa_fine() -> void:
	print("RISULTATI_PARAMETRI_VPX %s" % JSON.stringify(numeri))
	print("==== PARAMETRI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


# ================================================================================================================
# Tavolo sintetico minimo (nostro): 600 x 900 mm, corsia a destra, niente ostacoli.
func _tavolo() -> Dictionary:
	return {
		"raggio_pallina": 13.5, "dimensioni": Vector2(600, 900), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 850), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancelli": [], "bumper": [], "fionde": [], "bersagli": [], "elastici": [],
		"buche": [], "rampe": [], "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0,
		"spinner": [], "porte": [], "lame": [], "innesti": [], "territori": [], "torrette": [], "captive": [], "campi": [],
	}


func _mondo(tav: Dictionary) -> Dictionary:
	var js := TraduciEditor.dati_motore(tav)
	return CaricaVPX.da_info(js, 0, true)


func _fisica(tav: Dictionary) -> FisicaVPX:
	return _mondo(tav).get("fisica")


## Collider statici del mondo C++ che passano il filtro {"elasticita": x, "attrito": y, ...} (vedi leggi_collider).
func _cerca_collider(f: FisicaVPX, filtro: Dictionary) -> Array:
	var out: Array = []
	if f == null or f.mondo == null:
		return out
	for i in f.mondo.quanti():
		var r: PackedFloat32Array = f.mondo.leggi_collider(i)
		if r.size() < 14:
			continue
		var va := true
		for k in filtro:
			match str(k):
				"tipo": if int(roundf(r[7])) != int(filtro[k]): va = false
				"elasticita": if not _vicino(r[0], float(filtro[k]), 1.0e-5): va = false
				"calo": if not _vicino(r[1], float(filtro[k]), 1.0e-5): va = false
				"attrito": if not _vicino(r[2], float(filtro[k]), 1.0e-5): va = false
				"scatter": if not _vicino(r[3], float(filtro[k]), 1.0e-4): va = false
				"soglia": if not _vicino(r[4], float(filtro[k]), 1.0e-4): va = false
				"eventi": if (r[5] > 0.5) != bool(filtro[k]): va = false
				"attivo": if (r[6] > 0.5) != bool(filtro[k]): va = false
				"zlow": if not _vicino(r[10], float(filtro[k]), 0.05): va = false
				"zhigh": if not _vicino(r[13], float(filtro[k]), 0.05): va = false
		if va:
			out.append([i, r])
	return out


## Mobili del mondo C++ con la lunghezza attesa di leggi_mobile_proprieta (gate 13, spinner 10, molla 16).
func _mobili(f: FisicaVPX, quanti: int) -> Array:
	var out: Array = []
	if f == null or f.mondo == null:
		return out
	for i in 32:
		var r: PackedFloat32Array = f.mondo.leggi_mobile_proprieta(i)
		if r.size() == quanti:
			out.append([i, r])
	return out


func _forms_di(forms: Array, parte: String) -> Array:
	var out: Array = []
	for u in forms:
		if u is Dictionary and str(u.get("parte", "")) == parte:
			out.append(u)
	return out


# ================================================================================================================
# PASSO 1 – TAVOLO
func _passo1_tavolo() -> void:
	numeri["passo1"] = {}
	var tav := _tavolo()
	var tp := TraduciEditor.tavola_fisica_vpx(tav)
	_prova("Passo 1: predefiniti del tavolo nuovo di VUPIICS (blankTable.vpz: pendenza 5/10, difficoltà 0,2, gravità 1,762985, attrito 0,075, elasticità 0,25, profilo 10.8, nudge 5, max loops -1)",
		_vicino(float(tp["angle_tilt_min"]), 5.0) and _vicino(float(tp["angle_tilt_max"]), 10.0)
		and _vicino(float(tp["difficulty"]), 0.2) and _vicino(float(tp["gravity"]), 1.7629847526550293, 1.0e-9)
		and _vicino(float(tp["friction"]), 0.07500000298023224, 1.0e-9) and _vicino(float(tp["elasticity"]), 0.25)
		and _vicino(float(tp["elasticity_falloff"]), 0.0) and _vicino(float(tp["scatter"]), 0.0)
		and _vicino(float(tp["default_scatter"]), 0.0) and int(tp["physic_profile"]) == 0
		and int(tp["override_physics"]) == 0 and not bool(tp["override_physics_flipper"])
		and _vicino(float(tp["nudge_time"]), 5.0) and int(tp["physics_max_loops"]) == -1
		and _vicino(float(tp["glass_top_height"]), P.TAVOLO_GLASS_TOP_HEIGHT, 1.0e-9)
		and _vicino(float(tp["glass_bottom_height"]), P.TAVOLO_GLASS_BOTTOM_HEIGHT, 1.0e-9), str(tp))
	var js := TraduciEditor.dati_motore(tav)
	var fis: Dictionary = js["fisica"]
	var piano_def: Dictionary = fis["piano"]
	_prova("Passo 1: dati_motore scrive difficoltà 0,2, profilo 10.8, dispersione predefinita 0, piano di VUPIICS, pendenza 6,0° (lerp 5/10), gravità 0,97·GRAVITYCONST",
		_vicino(float(fis["difficolta"]), 0.2) and str(fis["profilo_fisico"]) == "10.8"
		and _vicino(float(fis["dispersione_dura_gradi"]), 0.0) and bool(fis["piano_implicito"])
		and _vicino(float(fis["pendenza_gradi"]), 6.0, 1.0e-4)
		and _vicino(float(fis["gravita_forza"]), 1.7629847526550293, 1.0e-6)
		and _vicino(float(piano_def["attrito"]), 0.07500000298023224, 1.0e-9)
		and _vicino(float(piano_def["elasticita"]), 0.25)
		and _vicino(float(piano_def["caduta_elasticita"]), 0.0)
		and _vicino(float(piano_def["dispersione_gradi"]), 0.0), str(fis))
	# il vetro predefinito è quello del tavolo nuovo di VUPIICS (blankTable.vpz), non 210/210
	_prova("Passo 1 VETRO: predefinito = blankTable.vpz di VUPIICS (294,1176 / 117,647 VPU = 6,25\"/2,5\")",
		(fis["vetro"] as Array).size() == 2 and _vicino(float(fis["vetro"][0]), 294.1176452636719, 1.0e-4)
		and _vicino(float(fis["vetro"][1]), 117.64705657958984, 1.0e-4), str(fis["vetro"]))
	var r := _mondo(tav)
	var f: FisicaVPX = r.get("fisica")
	_prova("Passo 1: mondo C++ costruito", f != null and f.mondo != null, str(r.get("errore", f.perche_gdscript if f != null else "")))
	if f == null or f.mondo == null:
		return
	var st: PackedFloat32Array = f.mondo.stato_tavolo()
	var vt0 := _vetro_a(st, 0.0)
	var vt1 := _vetro_a(st, st[14])   # E14: vetro in basso al fondo vero del tavolo (dimensioni.y + scarico)
	_prova("Passo 1: mondo C++ (stato_tavolo) ha profilo 0, difficoltà 0,2, dispersione dura 0, piano di VUPIICS, pendenza 6,0, gravità 1,762985, nudge 5, max loops -1, vetro del predefinito (%.3f in alto, %.3f in basso VPU)" % [vt0, vt1],
		st.size() == 16 and _vicino(st[0], 0.0) and _vicino(st[1], 0.2, 1.0e-6) and _vicino(st[2], 0.0)
		and _vicino(vt0, 294.1176452636719, 0.01) and _vicino(vt1, 117.64705657958984, 0.01)
		and _vicino(st[5], 0.07500000298023224, 1.0e-7) and _vicino(st[6], 0.25) and _vicino(st[7], 0.0) and _vicino(st[8], 0.0)
		and _vicino(st[9], 6.0, 1.0e-4) and _vicino(st[10], 1.7629847526550293, 1.0e-6)
		and _vicino(st[11], 5.0) and _vicino(st[12], -1.0) and st[15] < 0.5, str(st))
	# gravità del mondo C++ uguale bit per bit a MotoreVPX.fisica_tavolo (codice originale)
	var att: Dictionary = MotoreVPX.fisica_tavolo(TraduciEditor.dati_fisica_tavolo(tav))
	var gm: PackedFloat32Array = f.mondo.gravita_mondo()
	var ga: Array = att["gravita"]
	_prova("Passo 1: gravita_mondo() uguale bit per bit a MotoreVPX.fisica_tavolo (%.10f, %.10f, %.10f)" % [ga[0], ga[1], ga[2]],
		gm.size() == 3 and float(gm[0]) == float(ga[0]) and float(gm[1]) == float(ga[1]) and float(gm[2]) == float(ga[2]),
		str(gm))
	numeri["passo1"]["pendenza_gradi"] = float(fis["pendenza_gradi"])
	numeri["passo1"]["gravita"] = [float(ga[0]), float(ga[1]), float(ga[2])]
	numeri["passo1"]["vetro"] = fis["vetro"]

	# --- tutti i campi del tavolo cambiati: arrivano al mondo C++ ---
	var tav2 := _tavolo()
	tav2["tavola_fisica_vpx"] = {
		"gravity": 2.0, "friction": 0.3, "elasticity": 0.5, "elasticity_falloff": 0.2, "scatter": 7.5,
		"default_scatter": 3.0, "angle_tilt_min": 3.0, "angle_tilt_max": 9.0, "difficulty": 0.6,
		"physic_profile": 1, "override_physics": 0, "override_physics_flipper": true,
		"nudge_time": 7.5, "physics_max_loops": 42, "glass_top_height": 500.0, "glass_bottom_height": 260.0,
	}
	var js2 := TraduciEditor.dati_motore(tav2)
	var fis2: Dictionary = js2["fisica"]
	var f2 := _fisica(tav2)
	var st2: PackedFloat32Array = f2.mondo.stato_tavolo() if f2 != null and f2.mondo != null else PackedFloat32Array()
	var v2a := _vetro_a(st2, 0.0)
	var v2b := _vetro_a(st2, st2[14]) if st2.size() >= 15 else -1.0   # E14: fondo vero del tavolo
	_prova("Passo 1: i 16 campi del tavolo scritti nel tavolo arrivano al mondo C++ (profilo 10.9, difficoltà 0,6, scatter dura 3, vetro 500/260 VPU, piano 0,3/0,5/0,2/7,5°, pendenza 6,6°, gravità 2, nudge 7,5, loops 42)",
		st2.size() == 16 and _vicino(st2[0], 1.0) and _vicino(st2[1], 0.6, 1.0e-6) and _vicino(st2[2], 3.0, 1.0e-4)
		and _vicino(v2a, 500.0, 0.01) and _vicino(v2b, 260.0, 0.01) and _vicino(st2[5], 0.3, 1.0e-6)
		and _vicino(st2[6], 0.5) and _vicino(st2[7], 0.2) and _vicino(st2[8], 7.5, 1.0e-4)
		and _vicino(st2[9], 6.6, 1.0e-4) and _vicino(st2[10], 2.0) and _vicino(st2[11], 7.5) and _vicino(st2[12], 42.0)
		and st2[15] > 0.5,
		str(st2))
	_prova("Passo 1: dati_motore ha profilo fisico 10.9, difficoltà 0,6, dispersione dura 3°, piano 7,5°",
		str(fis2.get("profilo_fisico", "")) == "10.9" and _vicino(float(fis2["difficolta"]), 0.6, 1.0e-6)
		and _vicino(float(fis2["dispersione_dura_gradi"]), 3.0, 1.0e-4)
		and _vicino(float(fis2["piano"]["dispersione_gradi"]), 7.5, 1.0e-4))
	var gm2: PackedFloat32Array = f2.mondo.gravita_mondo()
	var att2: Dictionary = MotoreVPX.fisica_tavolo(TraduciEditor.dati_fisica_tavolo(tav2))
	var ga2: Array = att2["gravita"]
	_prova("Passo 1: con gravità 2 e pendenza 6,6° gravita_mondo() uguale bit per bit a fisica_tavolo",
		gm2.size() == 3 and float(gm2[0]) == float(ga2[0]) and float(gm2[1]) == float(ga2[1]) and float(gm2[2]) == float(ga2[2]),
		str(gm2))

	# --- prova negativa: pendenza diversa → la pallina rotola in modo diverso ---
	var t_p1 := _tavolo()
	t_p1["tavola_fisica_vpx"] = {"angle_tilt_min": 3.0, "angle_tilt_max": 3.0, "difficulty": 0.0}
	var t_p2 := _tavolo()
	t_p2["tavola_fisica_vpx"] = {"angle_tilt_min": 9.0, "angle_tilt_max": 9.0, "difficulty": 0.0}
	var y1 := _caduta_piano(t_p1, 400)
	var y2 := _caduta_piano(t_p2, 400)
	_prova("Passo 1 (prova negativa): pendenza 3° contro 9° → la pallina rotola diversa (y %.2f mm contro %.2f mm in 400 ms)" % [y1, y2],
		y2 > y1 + 20.0)
	# --- prova negativa: elasticità del piano (rimbalzo diverso) ---
	var t_e1 := _tavolo()
	t_e1["tavola_fisica_vpx"] = {"elasticity": 0.2, "angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	var t_e2 := _tavolo()
	t_e2["tavola_fisica_vpx"] = {"elasticity": 0.9, "angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	var vz1 := _rimbalzo_piano(t_e1)
	var vz2 := _rimbalzo_piano(t_e2)
	_prova("Passo 1 (prova negativa): elasticità del piano 0,2 contro 0,9 → rimbalzo diverso (vz dopo %.1f contro %.1f VPU/VPT)" % [vz1, vz2],
		vz2 > vz1 + 0.5)
	# --- prova negativa: attrito del piano (distanza di rotolamento diversa) ---
	var t_f1 := _tavolo()
	t_f1["tavola_fisica_vpx"] = {"friction": 0.0, "angle_tilt_min": 5.0, "angle_tilt_max": 5.0, "difficulty": 0.0}
	var t_f2 := _tavolo()
	t_f2["tavola_fisica_vpx"] = {"friction": 0.8, "angle_tilt_min": 5.0, "angle_tilt_max": 5.0, "difficulty": 0.0}
	var yf1 := _caduta_piano(t_f1, 400)
	var yf2 := _caduta_piano(t_f2, 400)
	_prova("Passo 1 (prova negativa): attrito del piano 0 contro 0,8 → discesa diversa (%.2f contro %.2f mm)" % [yf1, yf2],
		absf(yf1 - yf2) > 5.0)
	# --- prova negativa: dispersione del piano (deviazione laterale su rimbalzo) ---
	var t_s1 := _tavolo()
	t_s1["tavola_fisica_vpx"] = {"scatter": 0.0, "difficulty": 1.0, "angle_tilt_min": 0.0, "angle_tilt_max": 0.0}
	var t_s2 := _tavolo()
	t_s2["tavola_fisica_vpx"] = {"scatter": 45.0, "difficulty": 1.0, "angle_tilt_min": 0.0, "angle_tilt_max": 0.0}
	var sx1 := _scatter_piano(t_s1)
	var sx2 := _scatter_piano(t_s2)
	_prova("Passo 1 (prova negativa): dispersione del piano 0° contro 45° → dopo il rimbalzo vx %.4f contro %.4f VPU/VPT" % [sx1, sx2],
		absf(sx1) < 1.0e-5 and absf(sx2) > 0.05)

	# --- insieme fisica globale (OverridePhysics): con Set 1 i valori predefiniti di VUPIICS ---
	var t_o := _tavolo()
	t_o["tavola_fisica_vpx"] = {"override_physics": 1, "difficulty": 0.5, "angle_tilt_min": 3.0, "angle_tilt_max": 4.0}
	var f_o := _fisica(t_o)
	var st_o: PackedFloat32Array = f_o.mondo.stato_tavolo() if f_o != null and f_o.mondo != null else PackedFloat32Array()
	_prova("Passo 1: override_physics = 1 → pendenza 6° (Set 1: 6/6), dispersione dura 0,5° (DEFAULT_TABLE_SCATTERANGLE), elasticità piano 0,25",
		st_o.size() == 16 and _vicino(st_o[9], 6.0, 1.0e-4) and _vicino(st_o[2], 0.5, 1.0e-4)
		and _vicino(st_o[6], 0.25) and _vicino(st_o[5], 0.07500000298023224, 1.0e-7), str(st_o))
	var fdef: Dictionary = MotoreVPX.fisica_tavolo({})
	_prova("Passo 1: MotoreVPX.fisica_tavolo({}) ha difficoltà 0,2 e dispersione dura 0 (campi nuovi del risultato)",
		_vicino(float(fdef.get("difficolta", -1.0)), 0.2) and _vicino(float(fdef.get("dispersione_dura_gradi", -1.0)), 0.0), str(fdef))
	# difetto 5: il predefinito del campo rimbalzo del bersaglio è quello di VUPIICS (0,35)
	var scheda_b: Dictionary = {}
	for fld in SchedeEditor.scheda("bersagli").get("campi", []):
		if str(fld.get("k", "")) == "rimbalzo":
			scheda_b = fld
	_prova("Passo 2 (difetto 5): il campo rimbalzo del bersaglio mostra il predefinito di VUPIICS 0,35 (non 0,5)",
		_vicino(float(scheda_b.get("pred", -1.0)), 0.35))


## Discesa (mm) lungo y in `ms` con pendenza del tavolo (pallina ferma sul piano a y=100 mm).
func _caduta_piano(tav: Dictionary, ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 100.0 * S, 25.0), Vector3.ZERO, f.raggio_pallina, f.massa_pallina)
	var y0 := b.pos.y / S
	for i in ms:
		f.avanza_ms(1)
	return b.pos.y / S - y0


## Velocità verticale dopo un rimbalzo sul piano: pallina lasciata cadere da z=80 VPU con velocità −1 VPU/VPT,
## si guarda la vz massima quando risale (dopo 250 ms).
func _rimbalzo_piano(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 200.0 * S, 80.0), Vector3(0.0, 0.0, -1.0), f.raggio_pallina, f.massa_pallina)
	var vmax := 0.0
	for i in 250:
		f.avanza_ms(1)
		if b.vel.z > vmax:
			vmax = b.vel.z
	return vmax


## Velocità laterale (y) dopo un rimbalzo sul piano con dispersione: la dispersione ruota la velocità nel piano (x,y);
## pallina lanciata in giù con vx = 0,5 VPU/VPT, si guarda la vy dopo il rimbalzo.
func _scatter_piano(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 300.0 * S, 120.0), Vector3(0.5, 0.0, -2.0), f.raggio_pallina, f.massa_pallina)
	for i in 200:
		f.avanza_ms(1)
		if b.vel.z > 0.0:
			return b.vel.y
	return 0.0


## Quota del piano del vetro a y (VPU): z(y) = top + (bottom-top)*(y - m_top)/(m_bottom - m_top), come VPX.
func _vetro_a(st: PackedFloat32Array, y: float) -> float:
	if st.size() < 15:
		return -1.0
	var mt := st[13]
	var mb := st[14]
	if absf(mb - mt) < 1.0e-9:
		return st[3]
	return st[3] + (st[4] - st[3]) * (y - mt) / (mb - mt)


# ================================================================================================================
# PASSO 1 – PANNELLO TAVOLO: sezione avanzata «Fisica del tavolo (VUPIICS)» e comando fisica_tavolo
func _passo1_pannello() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova parametri"})
	var ed = load("res://addons/themelooh_pinball_studio/editor/editor.gd").new()
	ed.progetto = p
	ed._pannello = VBoxContainer.new()
	ed._vpx_fisica_aperta = false
	ed._sezione_fisica_tavolo_vpx()
	var chiusa: int = ed._pannello.get_child_count()
	ed._vpx_fisica_aperta = true
	ed._sezione_fisica_tavolo_vpx()
	var aperta: int = ed._pannello.get_child_count()
	var testi: Array = []
	var numeri := 0
	for n in ed._pannello.get_children():
		if n is Label:
			testi.append(str(n.text))
		if n is SpinBox:
			numeri += 1
	var tutto := " | ".join(testi)
	_prova("Passo 1 pannello TAVOLO: la sezione «Fisica del tavolo (VUPIICS)» è chiusa all'inizio e aperta mostra i campi (%d controlli, %d numeri)" % [aperta, numeri],
		chiusa == 3 and aperta > chiusa + 20 and numeri >= 14)
	_prova("Passo 1 pannello TAVOLO: mostra pendenza in gioco (6,000°), gravità, pendenze, difficoltà, profilo, insieme globale, vetro e limiti",
		tutto.contains("Pendenza in gioco: 6.000") and tutto.contains("Gravità (forza)")
		and tutto.contains("Pendenza minima") and tutto.contains("Pendenza massima") and tutto.contains("Difficoltà del tavolo")
		and tutto.contains("Profilo fisico") and tutto.contains("Usa insieme fisica globale")
		and tutto.contains("Altezza vetro in alto") and tutto.contains("Physics max loops"))
	# il comando fisica_tavolo scrive solo il campo cambiato, e con null lo toglie (annullabile)
	var r1 := p.esegui({"comando": "fisica_tavolo", "chiave": "difficulty", "valore": 0.7})
	var r2 := p.esegui({"comando": "fisica_tavolo", "chiave": "physics_max_loops", "valore": 10})
	var ok1 := bool(r1.get("ok", false)) and _vicino(float(p.desc["tavola_fisica_vpx"]["difficulty"]), 0.7) \
		and int(p.desc["tavola_fisica_vpx"]["physics_max_loops"]) == 10
	var r3 := p.esegui({"comando": "fisica_tavolo", "chiave": "difficulty", "valore": null})
	var ok2 := bool(r3.get("ok", false)) and not (p.desc["tavola_fisica_vpx"] as Dictionary).has("difficulty")
	var r4 := p.esegui({"comando": "fisica_tavolo", "chiave": "colore", "valore": 1})
	_prova("Passo 1 pannello: il comando fisica_tavolo scrive un campo, lo toglie con null, rifiuta i nomi sconosciuti; annulla lo riporta",
		ok1 and ok2 and not bool(r4.get("ok", true)))
	p.esegui({"comando": "annulla"})
	p.esegui({"comando": "annulla"})
	ed.queue_free()


# ================================================================================================================
# PASSO 1 – VETRO: correzione generale (non schiaccia la pallina sulle rampe alte)
func _passo1_vetro() -> void:
	# rampa alta 120 mm che attraversa il tavolo a metà (y 150..850 mm)
	var tav := _tavolo()
	tav["rampe"] = [{"id": "alta", "punti": [Vector3(300, 850, 120.0), Vector3(300, 150, 120.0)]}]
	var js := TraduciEditor.dati_motore(tav)
	var vt: Array = js["fisica"]["vetro"]
	var alto := float(vt[0])
	var basso := float(vt[1])
	# controllo: con questo vetro la pallina (2 raggi) sta sopra ogni forma del tavolo
	var bordi := [0.0, 0.0, 600.0 * S, 900.0 * S]
	var ok_clear := true
	var peggio := 1.0e9
	var pend := (alto - basso) / maxf(float(bordi[3]) - float(bordi[1]), 1.0)
	for u in js["urti_tutti"]:
		if not u is Dictionary or str(u.get("tipo", "")) in ["sensore", "kicker"]:
			continue
		var box: Array = u.get("box", [])
		if box.size() < 6:
			continue
		var y := float(box[4]) if alto > basso else float(box[1])
		var zg := alto - pend * (y - float(bordi[1]))
		var serve := float(box[2]) + 50.0
		peggio = minf(peggio, zg - serve)
		if zg < serve - 1.0e-3:
			ok_clear = false
	_prova("Passo 1 VETRO: con una rampa a 120 mm il vetro si alza da solo quanto basta (alto %.2f, basso %.2f VPU; margine minimo %.2f VPU)" % [
		alto, basso, peggio],
		alto > P.TAVOLO_GLASS_TOP_HEIGHT + 100.0 and basso > P.TAVOLO_GLASS_BOTTOM_HEIGHT + 100.0 and ok_clear)
	numeri["vetro_rampa120"] = [alto, basso]
	# negativo: vetro scritto a mano e troppo basso → la pallina spinta in su sbatte contro il vetro
	var tav_basso := tav.duplicate(true)
	tav_basso["tavola_fisica_vpx"] = {"glass_top_height": 230.0, "glass_bottom_height": 230.0}
	var js_b := TraduciEditor.dati_motore(tav_basso)
	_prova("Passo 1 VETRO: il vetro scritto dall'autore si usa così com'è (230/230)",
		_vicino(float(js_b["fisica"]["vetro"][0]), 230.0) and _vicino(float(js_b["fisica"]["vetro"][1]), 230.0))
	var z_alto := _salita_su_rampa(tav, 5)
	var z_basso := _salita_su_rampa(tav_basso, 5)
	_prova("Passo 1 VETRO (prova negativa): pallina spinta in su sulla rampa a 120 mm → col vetro automatico sale (z %.2f), col vetro basso 230 il vetro la ferma (z %.2f)" % [z_alto, z_basso],
		z_alto > 120.0 * S + 25.0 and z_basso < z_alto - 1.0)


## Pallina ferma sulla rampa a 120 mm (y=500 mm) con una piccola velocità in su: ritorna z dopo 5 ms.
func _salita_su_rampa(tav: Dictionary, ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var z0 := 120.0 * S + 25.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 500.0 * S, z0), Vector3(0.0, 0.0, 1.5), f.raggio_pallina, f.massa_pallina)
	for i in ms:
		f.avanza_ms(1)
	return b.pos.z


# ================================================================================================================
# PASSO 1 – PALLINA: raggio da pallina.raggio (25 VPU di VUPIICS), non da raggio_pallina del modello (25,0125)
func _passo1_pallina() -> void:
	var tav := _tavolo()
	var js := TraduciEditor.dati_motore(tav)
	_prova("Passo 1 (difetto 7): dati_motore scrive pallina.raggio = 25,0 VPU (DEFAULT_BALL_SIZE)",
		_vicino(float((js["pallina"] as Dictionary).get("raggio", 0.0)), 25.0) and _vicino(float((js["pallina"] as Dictionary).get("massa", 0.0)), 1.0))
	var f: FisicaVPX = CaricaVPX.da_info(js, 0, true)["fisica"]
	_prova("Passo 1 (difetto 7): CaricaVPX legge pallina.raggio = 25,0 VPU (prima lo ignorava: il mondo riceveva 13,5/0,53975 mm = 25,0125)",
		f != null and _vicino(f.raggio_pallina, 25.0, 1.0e-9), str(f.raggio_pallina) if f != null else "fisica nulla")
	# un raggio diverso nel dato arriva al mondo C++ e cambia la quota a riposo (z = raggio)
	var js18: Dictionary = js.duplicate(true)
	js18["pallina"] = {"raggio": 18.0, "massa": 1.0}
	var f18: FisicaVPX = CaricaVPX.da_info(js18, 0, true)["fisica"]
	var z25 := _quota_a_riposo(f, 25.0)
	var z18 := _quota_a_riposo(f18, 18.0)
	_prova("Passo 1 (prova negativa): pallina.raggio 25 contro 18 → nel mondo C++ la pallina a riposo sta a z %.2f contro %.2f VPU" % [z25, z18],
		_vicino(f18.raggio_pallina, 18.0, 1.0e-9) and _vicino(z25, 25.0, 0.5) and _vicino(z18, 18.0, 0.5))


func _quota_a_riposo(f: FisicaVPX, raggio: float) -> float:
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 300.0 * S, 150.0), Vector3.ZERO, raggio, 1.0)
	for i in 600:
		f.avanza_ms(1)
	return b.pos.z


# ================================================================================================================
# PASSO 2 – SURFACE (campi del muro) e FIONDA
func _passo2_superficie() -> void:
	var tav := _tavolo()
	tav["muri"] = [{"id": "m_surf", "tipo": "metallo", "chiuso": true, "solido_iniziale": true,
		"punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 400), Vector2(520, 400)],
		"elasticity": 0.77, "elasticity_falloff": 0.12, "friction": 0.23, "scatter": 9.5, "threshold": 4.5,
		"slingshot_threshold": 1.5, "droppable": true, "is_bottom_solid": true, "hitEvent": true,
		"physics_material": "gomma_x", "overwrite_physics": true}]
	var pez: Dictionary = TraduciEditor.muri(tav)[0]
	_prova("Passo 2 Surface: i campi scritti nel muro arrivano al pezzo Surface (elasticità 0,77, calo 0,12, attrito 0,23, dispersione 9,5°, soglia 4,5, soglia fionda 1,5, droppable, is_bottom_solid, hitEvent, materiale, overwrite)",
		str(pez.get("$type", "")) == "surface" and _vicino(float(pez.get("elasticity", 0.0)), 0.77)
		and _vicino(float(pez.get("elasticity_falloff", 0.0)), 0.12) and _vicino(float(pez.get("friction", 0.0)), 0.23)
		and _vicino(float(pez.get("scatter", 0.0)), 9.5) and _vicino(float(pez.get("threshold", 0.0)), 4.5)
		and _vicino(float(pez.get("slingshot_threshold", 0.0)), 1.5) and bool(pez.get("droppable", false))
		and bool(pez.get("is_bottom_solid", false)) and bool(pez.get("hitEvent", false))
		and str(pez.get("physics_material", "")) == "gomma_x" and bool(pez.get("overwrite_physics", false)), str(pez))
	var el_s: Dictionary = TraduciEditor._elemento_superficie(pez)
	_prova("Passo 2 Surface: la proprietà per lo script (IWall) ha CanDrop e HasHitEvent veri, Elasticity 0,77, Threshold 4,5",
		bool((el_s["proprieta"] as Dictionary).get("CanDrop", false))
		and bool((el_s["proprieta"] as Dictionary).get("HasHitEvent", false))
		and _vicino(float((el_s["proprieta"] as Dictionary).get("Elasticity", 0.0)), 0.77)
		and _vicino(float((el_s["proprieta"] as Dictionary).get("Threshold", 0.0)), 4.5))
	# forme e mondo C++
	var js := TraduciEditor.dati_motore(tav)
	var forme := _forms_di(js["urti_tutti"], "m_surf")
	var forma_ok := not forme.is_empty()
	for u in forme:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.77, 1.0e-5) and _vicino(float(u.get("caduta_elasticita", -1.0)), 0.12, 1.0e-5)
				and _vicino(float(u.get("attrito", -1.0)), 0.23, 1.0e-5) and _vicino(float(u.get("dispersione_gradi", -1.0)), 9.5, 1.0e-4)
				and _vicino(float(u.get("soglia", -1.0)), 4.5, 1.0e-4) and bool(u.get("eventi", false))):
			forma_ok = false
	_prova("Passo 2 Surface: le forme del muro (codice originale di VUPIICS) hanno elasticità 0,77, calo 0,12, attrito 0,23, dispersione 9,5°, soglia 4,5, eventi veri (%d forme)" % forme.size(),
		forma_ok and forme.size() >= 2)
	var f := _fisica(tav)
	var cc := _cerca_collider(f, {"elasticita": 0.77, "calo": 0.12, "attrito": 0.23, "scatter": 9.5, "soglia": 4.5, "eventi": true})
	_prova("Passo 2 Surface: nel mondo C++ c'è il collider con elasticità 0,77, calo 0,12, attrito 0,23, dispersione 9,5°, soglia 4,5, eventi",
		cc.size() >= 1, str(f.mondo.quanti()) if f != null and f.mondo != null else "nessun mondo")
	# is_bottom_solid: forme in più (poligono di fondo)
	var tav_nb := tav.duplicate(true)
	tav_nb["muri"][0]["is_bottom_solid"] = false
	var forme_nb := _forms_di(TraduciEditor.dati_motore(tav_nb)["urti_tutti"], "m_surf")
	_prova("Passo 2 Surface (prova negativa): is_bottom_solid aggiunge le forme del fondo (%d contro %d)" % [forme.size(), forme_nb.size()],
		forme.size() > forme_nb.size())
	# hitEvent false: soglia non copiata e nessun evento
	var tav_ne := tav.duplicate(true)
	tav_ne["muri"][0]["hitEvent"] = false
	var forme_ne := _forms_di(TraduciEditor.dati_motore(tav_ne)["urti_tutti"], "m_surf")
	var ne_ok := not forme_ne.is_empty()
	for u in forme_ne:
		if bool(u.get("eventi", true)) or not _vicino(float(u.get("soglia", -1.0)), 0.0, 1.0e-6):
			ne_ok = false
	_prova("Passo 2 Surface (prova negativa): hitEvent falso → nessun evento e soglia 0 come VUPIICS (Surface::SetupHitObject)", ne_ok)
	# overwrite_physics false con materiale inesistente → materiale dummy di VUPIICS (tutti 0)
	var tav_ow := tav.duplicate(true)
	tav_ow["muri"][0]["overwrite_physics"] = false
	var forme_ow := _forms_di(TraduciEditor.dati_motore(tav_ow)["urti_tutti"], "m_surf")
	var ow_ok := not forme_ow.is_empty()
	for u in forme_ow:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.0, 1.0e-6) and _vicino(float(u.get("attrito", -1.0)), 0.0, 1.0e-6)
				and _vicino(float(u.get("dispersione_gradi", -1.0)), 0.0, 1.0e-6)):
			ow_ok = false
	_prova("Passo 2 Surface (prova negativa): overwrite_physics falso con materiale vuoto → valori 0 (materiale dummy di VUPIICS)", ow_ok)
	# collidable falso → collider spento nel mondo
	var tav_off := tav.duplicate(true)
	tav_off["muri"][0]["solido_iniziale"] = false
	var f_off := _fisica(tav_off)
	var cc_off := _cerca_collider(f_off, {"elasticita": 0.77, "attivo": false})
	_prova("Passo 2 Surface (prova negativa): collidable falso → il collider nel mondo C++ è spento", cc_off.size() >= 1)
	# prova fisica: due elasticità danno rimbalzi diversi contro il muro
	var t_a := _tavolo()
	t_a["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t_a["muri"] = [{"id": "muro", "tipo": "metallo", "chiuso": true, "punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 500), Vector2(520, 500)],
		"elasticity": 0.9, "friction": 0.0, "scatter": 0.0}]
	var t_b := _tavolo()
	t_b["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t_b["muri"] = [{"id": "muro", "tipo": "metallo", "chiuso": true, "punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 500), Vector2(520, 500)],
		"elasticity": 0.3, "friction": 0.0, "scatter": 0.0}]
	var v_a := _urto_muro(t_a)
	var v_b := _urto_muro(t_b)
	_prova("Passo 2 Surface (prova fisica): elasticità 0,9 contro 0,3 del muro → velocità dopo l'urto %.1f contro %.1f VPU/VPT" % [v_a, v_b],
		v_a < -0.4 and v_b < -0.1 and absf(v_a) > absf(v_b) + 0.2)
	# prova fisica: dispersione del muro 0 contro 40° → angolo d'uscita diverso
	var t_s0 := _tavolo()
	t_s0["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t_s0["muri"] = [{"id": "muro", "tipo": "metallo", "chiuso": true, "punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 500), Vector2(520, 500)],
		"elasticity": 0.8, "friction": 0.0, "scatter": 0.0}]
	var t_s1 := _tavolo()
	t_s1["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t_s1["muri"] = [{"id": "muro", "tipo": "metallo", "chiuso": true, "punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 500), Vector2(520, 500)],
		"elasticity": 0.8, "friction": 0.0, "scatter": 40.0}]
	var a0 := _angolo_urto_muro(t_s0)
	var a1 := _angolo_urto_muro(t_s1)
	_prova("Passo 2 Surface (prova fisica): dispersione del muro 0° contro 40° → angolo d'uscita %.5f contro %.5f gradi (deviazione %.3f°)" % [a0, a1, absf(a1 - a0)],
		absf(a0) < 1.0e-4 and absf(a1 - a0) > 0.05)
	# fionde: slingshot_force e slingshot_threshold arrivano e cambiano la spinta
	var tf := _tavolo()
	tf["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	tf["fionde"] = [{"id": "fionda", "punti": [Vector2(500, 300), Vector2(560, 300), Vector2(530, 360)], "forza_fionda": 600.0,
		"slingshot_threshold": 1.0}]
	var jsf := TraduciEditor.dati_motore(tf)
	var ff: Array = jsf["fisica"]["fionde"]
	_prova("Passo 2 Fionda: forza_fionda 600 mm/s → slingshot_force %.4f VPU/VPT (convenzione TPS /15) e soglia_fionda 1" % (
		float((ff[0] as Dictionary).get("forza", 0.0)) if ff.size() > 0 else -1.0),
		ff.size() == 1 and _vicino(float(ff[0]["forza"]), 600.0 * S / 15.0, 1.0e-3) and _vicino(float(ff[0]["soglia_fionda"]), 1.0))
	var vf_bassa := _colpo_fionda(tf)
	var tf_alta := tf.duplicate(true)
	tf_alta["fionde"][0]["forza_fionda"] = 1200.0
	var vf_alta := _colpo_fionda(tf_alta)
	_prova_fionda(vf_bassa, vf_alta)
	# soglia: con soglia_fionda altissima (1000 VPU/VPT) la fionda non spinge più
	var tf_soglia := tf.duplicate(true)
	tf_soglia["fionde"][0]["slingshot_threshold"] = 1000.0
	var vf_soglia := _colpo_fionda(tf_soglia)
	_prova("Passo 2 Fionda (prova negativa): soglia_fionda 1 contro 1000 → con 1000 la fionda non spinge più (velocità %.2f contro %.2f VPU/VPT)" % [vf_soglia, vf_bassa],
		vf_soglia < vf_bassa - 1.0)


func _prova_fionda(v1: float, v2: float) -> void:
	_prova("Passo 2 Fionda (prova fisica): forza 600 contro 1200 mm/s → spinta diversa (velocità %.1f contro %.1f VPU/VPT)" % [v1, v2],
		absf(v2) > absf(v1) + 0.5)


## Velocità lungo x dopo un urto contro il lato sinistro del muro «muro» (pallina da sinistra verso +x).
func _urto_muro(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(400.0 * S, 350.0 * S, 25.0), Vector3(800.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 300:
		f.avanza_ms(1)
		if b.vel.x < 0.0:
			return b.vel.x
	return 0.0


func _angolo_urto_muro(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(400.0 * S, 350.0 * S, 25.0), Vector3(800.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 300:
		f.avanza_ms(1)
		if b.vel.x < 0.0:
			return rad_to_deg(atan2(b.vel.y, -b.vel.x))
	return 0.0


## Velocità massima della pallina dopo un colpo sulla fionda: si parte dalla forma «fionda» vera (urti_tutti),
## lungo la normale della LineSeg di VUPIICS (normal = (-dy, dx) di v1→v2), dal lato che urta.
func _colpo_fionda(tav: Dictionary) -> float:
	var js := TraduciEditor.dati_motore(tav)
	var forma: Dictionary = {}
	for u in js["urti_tutti"]:
		if u is Dictionary and str(u.get("tipo", "")) == "fionda":
			forma = u
			break
	if forma.is_empty():
		return 0.0
	var pp: Array = forma.get("p", [])
	if pp.size() < 4:
		return 0.0
	var v1 := Vector2(float(pp[0]), float(pp[1]))
	var v2 := Vector2(float(pp[2]), float(pp[3]))
	var norm := Vector2(-(v2.y - v1.y), v2.x - v1.x).normalized()
	var meta := (v1 + v2) * 0.5
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var partenza := meta + norm * (f.raggio_pallina + 25.0)
	var p := Vector3(partenza.x, partenza.y, 25.0)
	var v := Vector3(-norm.x, -norm.y, 0.0) * (600.0 / VPU_VPT_MM_S)
	var b: PallaVPX = f.nuova_pallina(p, v, f.raggio_pallina, f.massa_pallina)
	var vmax := 0.0
	for i in 150:
		f.avanza_ms(1)
		vmax = maxf(vmax, b.vel.length())
	return vmax


# ================================================================================================================
# PASSO 2 – RUBBER (gomma: muro gomma e paletto)
func _passo2_gomma() -> void:
	# muro di gomma (anello chiuso) con tutti i campi
	var tav := _tavolo()
	tav["muri"] = [{"id": "g_muro", "tipo": "gomma", "chiuso": true, "solido_iniziale": true,
		"punti": [Vector2(520, 200), Vector2(550, 200), Vector2(550, 230), Vector2(520, 230)],
		"elasticity": 0.55, "elasticity_falloff": 0.22, "friction": 0.33, "scatter": 7.0, "hit_height": 40.0,
		"thickness": 12, "rot_x": 3.5, "rot_y": 4.5, "rot_z": 5.5, "hitEvent": true,
		"physics_material": "mat_x", "overwrite_physics": true}]
	var pez: Dictionary = TraduciEditor.muri(tav)[0]
	_prova("Passo 2 Rubber: i campi scritti nel muro di gomma arrivano al pezzo Rubber (elasticità 0,55, calo 0,22, attrito 0,33, dispersione 7°, hit_height 40, thickness 12, rot 3,5/4,5/5,5, hitEvent, materiale, overwrite)",
		str(pez.get("$type", "")) == "rubber" and _vicino(float(pez.get("elasticity", 0.0)), 0.55)
		and _vicino(float(pez.get("elasticity_falloff", 0.0)), 0.22) and _vicino(float(pez.get("friction", 0.0)), 0.33)
		and _vicino(float(pez.get("scatter", 0.0)), 7.0) and _vicino(float(pez.get("hit_height", 0.0)), 40.0)
		and int(pez.get("thickness", 0)) == 12 and _vicino(float(pez.get("rot_x", 0.0)), 3.5)
		and _vicino(float(pez.get("rot_y", 0.0)), 4.5) and _vicino(float(pez.get("rot_z", 0.0)), 5.5)
		and bool(pez.get("hitEvent", false)) and str(pez.get("physics_material", "")) == "mat_x"
		and bool(pez.get("overwrite_physics", false)), str(pez))
	var js := TraduciEditor.dati_motore(tav)
	var forme := _forms_di(js["urti_tutti"], "g_muro")
	var f_ok := not forme.is_empty()
	for u in forme:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.55, 1.0e-5) and _vicino(float(u.get("caduta_elasticita", -1.0)), 0.22, 1.0e-5)
				and _vicino(float(u.get("attrito", -1.0)), 0.33, 1.0e-5) and _vicino(float(u.get("dispersione_gradi", -1.0)), 7.0, 1.0e-4)
				and bool(u.get("eventi", false))):
			f_ok = false
	_prova("Passo 2 Rubber: le forme della gomma (codice originale di VUPIICS) hanno elasticità 0,55, calo 0,22, attrito 0,33, dispersione 7°, eventi (%d forme)" % forme.size(),
		f_ok)
	var f := _fisica(tav)
	var cc := _cerca_collider(f, {"elasticita": 0.55, "calo": 0.22, "attrito": 0.33, "scatter": 7.0, "eventi": true})
	_prova("Passo 2 Rubber: nel mondo C++ c'è il collider con elasticità 0,55, calo 0,22, attrito 0,33, dispersione 7°, eventi", cc.size() >= 1)
	# hit_height cambia la quota delle forme (z): 25 contro 40 VPU
	var tav_h := tav.duplicate(true)
	tav_h["muri"][0]["hit_height"] = 25.0
	var f_h := _forms_di(TraduciEditor.dati_motore(tav_h)["urti_tutti"], "g_muro")
	var z40 := _zmin_forme(forme)
	var z25 := _zmin_forme(f_h)
	_prova("Passo 2 Rubber (prova negativa): hit_height 40 contro 25 VPU → quota minima delle forme %.2f contro %.2f VPU" % [z40, z25],
		z40 > z25 + 10.0)
	# thickness cambia la geometria del tubo
	var tav_t := tav.duplicate(true)
	tav_t["muri"][0]["thickness"] = 20
	var f_t := _forms_di(TraduciEditor.dati_motore(tav_t)["urti_tutti"], "g_muro")
	_prova("Passo 2 Rubber (prova negativa): spessore 12 contro 20 VPU → forma diversa (larghezza %.2f contro %.2f VPU)" % [_larg_forme(forme), _larg_forme(f_t)],
		_larg_forme(f_t) > _larg_forme(forme) + 2.0)
	# rot_x cambia lo spessore in quota della gomma; collidable falso spegne le forme
	var tav_rx := tav.duplicate(true)
	tav_rx["muri"][0]["rot_x"] = 35.0
	var f_rx := _forms_di(TraduciEditor.dati_motore(tav_rx)["urti_tutti"], "g_muro")
	var zr0 := _zmax_forme(forme) - _zmin_forme(forme)
	var zr1 := _zmax_forme(f_rx) - _zmin_forme(f_rx)
	_prova("Passo 2 Rubber (prova negativa): rot_x 0 contro 35° → spessore in quota diverso (%.2f contro %.2f VPU)" % [zr0, zr1],
		zr1 > zr0 + 1.0)
	var tav_off := tav.duplicate(true)
	tav_off["muri"][0]["solido_iniziale"] = false
	var f_off := _forms_di(TraduciEditor.dati_motore(tav_off)["urti_tutti"], "g_muro")
	var off_ok := not f_off.is_empty()
	for u in f_off:
		if bool(u.get("attivo", true)):
			off_ok = false
	_prova("Passo 2 Rubber (prova negativa): collidable falso → tutte le forme spente", off_ok)
	# overwrite_physics falso → dummy (0)
	var tav_ow := tav.duplicate(true)
	tav_ow["muri"][0]["overwrite_physics"] = false
	var f_ow := _forms_di(TraduciEditor.dati_motore(tav_ow)["urti_tutti"], "g_muro")
	var ow_ok := not f_ow.is_empty()
	for u in f_ow:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.0, 1.0e-6) and _vicino(float(u.get("attrito", -1.0)), 0.0, 1.0e-6)):
			ow_ok = false
	_prova("Passo 2 Rubber (prova negativa): overwrite_physics falso con materiale vuoto → valori 0 (dummy di VUPIICS)", ow_ok)
	# paletto elastico: stessa cosa (anello tondo)
	var te := _tavolo()
	te["elastici"] = [{"id": "paletto", "pos": Vector2(540, 300), "raggio": 12.0, "elasticity": 0.66, "friction": 0.44,
		"scatter": 3.0, "hit_height": 30.0, "thickness": 10, "rot_z": 15.0}]
	var pze: Dictionary = TraduciEditor.elastici(te)[0]
	_prova("Passo 2 Rubber (paletto): i campi del paletto arrivano al pezzo Rubber e la sua circonferenza usa il raggio − thickness/2",
		str(pze.get("$type", "")) == "rubber" and _vicino(float(pze.get("elasticity", 0.0)), 0.66)
		and _vicino(float(pze.get("friction", 0.0)), 0.44) and _vicino(float(pze.get("hit_height", 0.0)), 30.0)
		and int(pze.get("thickness", 0)) == 10 and _vicino(float(pze.get("rot_z", 0.0)), 15.0)
		and bool(pze.get("hitEvent", false)), str(pze))
	var fce := _fisica(te)
	_prova("Passo 2 Rubber (paletto): nel mondo C++ ci sono i collider del paletto con elasticità 0,66, attrito 0,44, dispersione 3°",
		_cerca_collider(fce, {"elasticita": 0.66, "attrito": 0.44, "scatter": 3.0}).size() >= 1)
	# prova fisica: due elasticità del paletto danno rimbalzi diversi
	var te1 := te.duplicate(true)
	te1["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	te1["elastici"][0]["elasticity"] = 0.3
	var te2 := te.duplicate(true)
	te2["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	te2["elastici"][0]["elasticity"] = 0.95
	var vp1 := _urto_paletto(te1)
	var vp2 := _urto_paletto(te2)
	_prova("Passo 2 Rubber (prova fisica): elasticità del paletto 0,3 contro 0,95 → velocità di rimbalzo %.1f contro %.1f VPU/VPT" % [vp1, vp2],
		absf(vp2) > absf(vp1) + 0.1)


func _zmin_forme(forme: Array) -> float:
	var z := 1.0e9
	for u in forme:
		z = minf(z, float((u.get("box", [0, 0, 0, 0, 0, 0]) as Array)[2]))
	return z


func _zmax_forme(forme: Array) -> float:
	var z := -1.0e9
	for u in forme:
		z = maxf(z, float((u.get("box", [0, 0, 0, 0, 0, 0]) as Array)[5]))
	return z


func _larg_forme(forme: Array) -> float:
	var lo := 1.0e9
	var hi := -1.0e9
	for u in forme:
		var b: Array = u.get("box", [0, 0, 0, 0, 0, 0])
		lo = minf(lo, float(b[0]))
		hi = maxf(hi, float(b[3]))
	return hi - lo


## Pallina contro il paletto (cerchio di gomma): velocità dopo l'urto.
func _urto_paletto(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(480.0 * S, 300.0 * S, 25.0), Vector3(700.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 200:
		f.avanza_ms(1)
		if b.vel.x < 0.0:
			return b.vel.x
	return 0.0


# ================================================================================================================
# PASSO 3 – RAMP
func _passo3_rampa() -> void:
	var tav := _tavolo()
	tav["rampe"] = [{"id": "r_prova", "punti": [Vector3(300, 800, 0.0), Vector3(300, 200, 50.0)],
		"stile": "", "type": 2, "larghezza": 40.0,
		"elasticity": 0.55, "friction": 0.11, "scatter": 12.0, "threshold": 5.0,
		"radius": 10.0, "wire_distance_x": 40.0, "wire_distance_y": 90.0,
		"left_wall_height": 70.0, "right_wall_height": 80.0,
		"collidable": true, "hitEvent": true, "physics_material": "ramp_mat", "overwrite_physics": true}]
	var pez: Dictionary = TraduciEditor.rampe(tav)[0]
	_prova("Passo 3 Ramp: i campi scritti nella rampa arrivano al pezzo ramp (type 2, elasticità 0,55, attrito 0,11, dispersione 12°, soglia 5, radius 10, fili 40/90, pareti 70/80, collidable, hitEvent, materiale, overwrite)",
		str(pez.get("$type", "")) == "ramp" and int(pez.get("type", -1)) == 2
		and _vicino(float(pez.get("elasticity", 0.0)), 0.55) and _vicino(float(pez.get("friction", 0.0)), 0.11)
		and _vicino(float(pez.get("scatter", 0.0)), 12.0) and _vicino(float(pez.get("threshold", 0.0)), 5.0)
		and _vicino(float(pez.get("radius", 0.0)), 10.0) and _vicino(float(pez.get("wire_distance_x", 0.0)), 40.0)
		and _vicino(float(pez.get("wire_distance_y", 0.0)), 90.0) and _vicino(float(pez.get("left_wall_height", 0.0)), 70.0)
		and _vicino(float(pez.get("right_wall_height", 0.0)), 80.0) and bool(pez.get("collidable", false))
		and bool(pez.get("hitEvent", false)) and str(pez.get("physics_material", "")) == "ramp_mat"
		and bool(pez.get("overwrite_physics", false)), str(pez))
	var js := TraduciEditor.dati_motore(tav)
	var forme := _forms_di(js["urti_tutti"], "r_prova")
	var fm_ok := not forme.is_empty()
	var tipi := {}
	for u in forme:
		tipi[str(u.get("tipo", ""))] = int(tipi.get(str(u.get("tipo", "")), 0)) + 1
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.55, 1.0e-5) and _vicino(float(u.get("attrito", -1.0)), 0.11, 1.0e-5)
				and _vicino(float(u.get("dispersione_gradi", -1.0)), 12.0, 1.0e-4)):
			fm_ok = false
	_prova("Passo 3 Ramp: le forme della rampa a fili (tipo 2, codice originale di VUPIICS) hanno elasticità 0,55, attrito 0,11, dispersione 12° (%d forme: %s)" % [
		forme.size(), str(tipi)],
		fm_ok and int(tipi.get("filo", 0)) >= 2)
	var f := _fisica(tav)
	var cc := _cerca_collider(f, {"elasticita": 0.55, "attrito": 0.11, "scatter": 12.0})
	_prova("Passo 3 Ramp: nel mondo C++ ci sono i collider della rampa con elasticità 0,55, attrito 0,11, dispersione 12°", cc.size() >= 1)
	# prova negativa: tipo 0 (piatta) contro tipo 2 (due fili) → forme diverse
	var tav0 := tav.duplicate(true)
	tav0["rampe"][0]["type"] = 0
	var forme0 := _forms_di(TraduciEditor.dati_motore(tav0)["urti_tutti"], "r_prova")
	var tipi0 := {}
	for u in forme0:
		tipi0[str(u.get("tipo", ""))] = int(tipi0.get(str(u.get("tipo", "")), 0)) + 1
	_prova("Passo 3 Ramp (prova negativa): type 0 (piatta, pareti 70/80) contro 2 (fili, pareti 31) → forme diverse (%s contro %s)" % [str(tipi0), str(tipi)],
		_forme_diverse(forme0, forme) and int(tipi0.get("triangolo", 0)) > 0 and int(tipi.get("triangolo", 0)) > 0)
	# pareti: left_wall_height 70 contro 120 cambia le forme della rampa piatta
	var tav_w := tav0.duplicate(true)
	tav_w["rampe"][0]["left_wall_height"] = 120.0
	var forme_w := _forms_di(TraduciEditor.dati_motore(tav_w)["urti_tutti"], "r_prova")
	_prova("Passo 3 Ramp (prova negativa): parete sinistra 70 contro 120 VPU → forme diverse", _forme_diverse(forme_w, forme0))
	# profilo fisico 10.9: le forme della rampa cambiano (pareti a quadi inclinati) e DatiRampa porta profilo_109
	var tav109 := tav.duplicate(true)
	tav109["rampe"][0]["type"] = 0
	tav109["tavola_fisica_vpx"] = {"physic_profile": 1}
	var js109 := TraduciEditor.dati_motore(tav109)
	var forme109 := _forms_di(js109["urti_tutti"], "r_prova")
	var p109: Dictionary = TraduciEditor._dati_rampa(TraduciEditor.rampe(tav109)[0], true)
	var p108: Dictionary = TraduciEditor._dati_rampa(TraduciEditor.rampe(tav)[0], false)
	_prova("Passo 3 Ramp (difetto 13): profilo 10.9 passa a DatiRampa (profilo_109 vero) e cambia le forme della rampa piatta (%d contro %d forme)" % [
		forme109.size(), forme0.size()],
		bool(p109.get("profilo_109", false)) and not bool(p108.get("profilo_109", true))
		and (str(js109["fisica"]["profilo_fisico"]) == "10.9") and _forme_diverse(forme109, forme0))
	# prova fisica: due elasticità della rampa → velocità diverse dopo l'impatto col pavimento della rampa
	var tr1 := _tavolo()
	tr1["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	tr1["rampe"] = [{"id": "r", "punti": [Vector3(300, 800, 0.0), Vector3(300, 200, 50.0)], "larghezza": 40.0, "elasticity": 0.2, "friction": 0.0, "scatter": 0.0}]
	var tr2 := _tavolo()
	tr2["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	tr2["rampe"] = [{"id": "r", "punti": [Vector3(300, 800, 0.0), Vector3(300, 200, 50.0)], "larghezza": 40.0, "elasticity": 0.9, "friction": 0.0, "scatter": 0.0}]
	var vr1 := _rimbalzo_rampa(tr1)
	var vr2 := _rimbalzo_rampa(tr2)
	_prova("Passo 3 Ramp (prova fisica): elasticità della rampa 0,2 contro 0,9 → velocità verticale dopo l'urto %.2f contro %.2f VPU/VPT" % [vr1, vr2],
		vr2 > vr1 + 0.2)


func _forme_diverse(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return true
	for i in a.size():
		if str(a[i].get("tipo", "")) != str(b[i].get("tipo", "")) or str(a[i].get("p", [])) != str(b[i].get("p", [])) \
				or str(a[i].get("box", [])) != str(b[i].get("box", [])):
			return true
	return false


## Pallina lasciata cadere sul pavimento della rampa (a metà, z≈25 mm): velocità verticale dopo il rimbalzo.
func _rimbalzo_rampa(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var z_pav := 25.0 * S    # a metà rampa (y = 500 mm su 800→200) la quota è 25 mm
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 500.0 * S, z_pav + f.raggio_pallina + 40.0), Vector3(0.0, 0.0, -1.0), f.raggio_pallina, f.massa_pallina)
	var vmax := 0.0
	for i in 100:
		f.avanza_ms(1)
		if b.vel.z > vmax:
			vmax = b.vel.z
	return vmax


# ================================================================================================================
# PASSO 3 – GATE
func _passo3_cancello() -> void:
	var tav := _tavolo()
	tav["cancelli"] = [{"id": "c_prova", "pos": Vector2(300, 450), "angolo": 0.0, "larghezza": 40.0,
		"height": 73.0, "type": 2, "angle_min": 0.2, "angle_max": 1.2, "two_way": false,
		"damping": 0.9, "gravity_factor": 0.4, "elasticity": 0.6, "friction": 0.15, "scatter": 8.0,
		"show_bracket": false, "collidable": true}]
	var pez: Dictionary = TraduciEditor.cancelli(tav)[0]
	_prova("Passo 3 Gate: i campi scritti nel cancello arrivano al pezzo gate (height 73, type 2, angoli 0,2/1,2 RADIANTI, two_way falso, damping 0,9, gravità 0,4, elasticità 0,6, attrito 0,15, dispersione 8°, staffe spente)",
		str(pez.get("$type", "")) == "gate" and _vicino(float(pez.get("height", 0.0)), 73.0)
		and int(pez.get("type", 0)) == 2 and _vicino(float(pez.get("angle_min", -1.0)), 0.2)
		and _vicino(float(pez.get("angle_max", -1.0)), 1.2) and not bool(pez.get("two_way", true))
		and _vicino(float(pez.get("damping", 0.0)), 0.9) and _vicino(float(pez.get("gravity_factor", 0.0)), 0.4)
		and _vicino(float(pez.get("elasticity", 0.0)), 0.6) and _vicino(float(pez.get("friction", 0.0)), 0.15)
		and _vicino(float(pez.get("scatter", 0.0)), 8.0) and not bool(pez.get("show_bracket", true)), str(pez))
	var el_d: Array = TraduciEditor.elementi(tav)
	var el_c: Dictionary = {}
	for e in el_d:
		if str(e.get("nome", "")) == "c_prova":
			el_c = e
	_prova("Passo 3 Gate (difetto 1): in `elementi` per lo script CloseAngle/OpenAngle in GRADI (%.3f° / %.3f°), nel pezzo in radianti" % [
		rad_to_deg(0.2), rad_to_deg(1.2)],
		not el_c.is_empty() and _vicino(float((el_c["proprieta"] as Dictionary).get("CloseAngle", -1.0)), rad_to_deg(0.2), 1.0e-4)
		and _vicino(float((el_c["proprieta"] as Dictionary).get("OpenAngle", -1.0)), rad_to_deg(1.2), 1.0e-4))
	# mondo C++: il cancello mobile con i suoi valori
	var f := _fisica(tav)
	var mob := _mobili(f, 13)
	var g: Array = []
	for m in mob:
		var r: PackedFloat32Array = m[1]
		if _vicino(r[0], 300.0 * S, 0.05) and _vicino(r[1], 450.0 * S, 0.05):
			g = r
	_prova("Passo 3 Gate: nel mondo C++ il cancello ha height 73, rotazione 0, angoli 0,2/1,2 rad, damping 0,9, gravità 0,4, two_way falso, solid 1, tipo 2",
		g.size() == 13 and _vicino(g[2], 40.0 * S, 0.01) and _vicino(g[3], 73.0) and _vicino(g[4], 0.0)
		and _vicino(g[5], 0.2, 1.0e-5) and _vicino(g[6], 1.2, 1.0e-5) and _vicino(g[7], 0.9)
		and _vicino(g[8], 0.4) and g[9] < 0.5 and g[10] > 0.5 and int(roundf(g[11])) == 2, str(g))
	# difetto 12: staffe solo nel profilo 10.8
	var tav_br := tav.duplicate(true)
	tav_br["cancelli"][0]["show_bracket"] = true
	var forme_108 := _forms_di(TraduciEditor.dati_motore(tav_br)["urti_tutti"], "c_prova")
	tav_br["tavola_fisica_vpx"] = {"physic_profile": 1}
	var forme_109 := _forms_di(TraduciEditor.dati_motore(tav_br)["urti_tutti"], "c_prova")
	_prova("Passo 3 Gate (difetto 12): con show_bracket vero le staffe (2 cerchi di raggio 0,01) ci sono in 10.8 e NON in 10.9 (forme %d contro %d)" % [
		forme_108.size(), forme_109.size()],
		_conta_tipo(forme_108, "cerchio") == 2 and _conta_tipo(forme_109, "cerchio") == 0)
	# difetto 12 (seconda parte): nel 10.9 il segmento rigido del senso unico usa la lamina del cancello
	var linee108 := _forme_tipo(forme_108, "linea")
	var linee109 := _forme_tipo(forme_109, "linea")
	var atteso := MotoreVPX.cancello_muro_10_9(40.0 * S, 0.0, 0.2, 2)
	# estremi relativi al centro: si somma il centro del cancello di prova (x = 300·S, y = 450·S)
	atteso[0] = float(atteso[0]) + 300.0 * S
	atteso[1] = float(atteso[1]) + 450.0 * S
	atteso[2] = float(atteso[2]) + 300.0 * S
	atteso[3] = float(atteso[3]) + 450.0 * S
	var ok_109: bool = atteso.size() == 4 and linee109.size() == 1 and (linee109[0] as Array).size() == 4
	if ok_109:
		for k in 4:
			if not _vicino(float(linee109[0][k]), float(atteso[k]), 1.0e-3):
				ok_109 = false
	_prova("Passo 3 Gate (difetto 12): nel 10.9 il segmento del senso unico è quello della lamina di HitGate (atteso %s, trovato %s); in 10.8 è quello largo" % [
		str(atteso), str(linee109[0]) if linee109.size() > 0 else "nessuno"],
		ok_109 and str(linee108[0]) != str(linee109[0]))
	# prova fisica: a senso unico blocca da un lato e lascia passare dall'altro; a due sensi lascia passare
	tav["cancelli"][0]["angolo"] = 0.0
	var t_uni := tav.duplicate(true)
	t_uni["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t_uni["cancelli"][0]["two_way"] = false
	t_uni["cancelli"][0]["show_bracket"] = true
	var t_due := t_uni.duplicate(true)
	t_due["cancelli"][0]["two_way"] = true
	# pallina che scende lungo +y attraverso il cancello (asse lungo x a y=450 mm): il senso unico la ferma
	var y_uni := _attraversa_cancello(t_uni)
	var y_due := _attraversa_cancello(t_due)
	_prova("Passo 3 Gate (prova fisica): cancello a senso unico ferma la pallina che scende (y %.2f mm), a due sensi la lascia passare (y %.2f mm)" % [y_uni, y_due],
		y_uni < 440.0 and y_due > 480.0 and y_due > y_uni + 40.0)
	# gravità del cancello: la stessa pallina che passa spinge il cancello; con gravity_factor 0 e 1 l'angolo dopo 150 ms è diverso
	var t_g0 := t_due.duplicate(true)
	t_g0["cancelli"][0]["gravity_factor"] = 0.0
	var t_g1 := t_due.duplicate(true)
	t_g1["cancelli"][0]["gravity_factor"] = 1.0
	var ang0 := _angolo_dopo_passaggio(t_g0)
	var ang1 := _angolo_dopo_passaggio(t_g1)
	_prova("Passo 3 Gate (prova fisica): gravity_factor 0 contro 1 → angolo del cancello dopo il passaggio %.4f contro %.4f rad" % [ang0, ang1],
		absf(ang0 - ang1) > 1.0e-4)


func _conta_tipo(forme: Array, tipo: String) -> int:
	var n := 0
	for u in forme:
		if str(u.get("tipo", "")) == tipo:
			n += 1
	return n


func _forme_tipo(forme: Array, tipo: String) -> Array:
	var out: Array = []
	for u in forme:
		if str(u.get("tipo", "")) == tipo:
			out.append(u.get("p", []))
	return out


## Pallina che scende lungo +y da (300, 380 mm) a velocità 300 mm/s attraverso il cancello a y=450 mm.
func _attraversa_cancello(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 380.0 * S, 25.0), Vector3(0.0, 300.0 / VPU_VPT_MM_S, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 600:
		f.avanza_ms(1)
	return b.pos.y / S


## Angolo del cancello dopo che la pallina lo ha attraversato (a due sensi).
func _angolo_dopo_passaggio(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 380.0 * S, 25.0), Vector3(0.0, 300.0 / VPU_VPT_MM_S, 0.0), f.raggio_pallina, f.massa_pallina)
	var id := -1
	for i in 20:
		var r: PackedFloat32Array = f.mondo.leggi_mobile_proprieta(i)
		if r.size() == 13 and _vicino(r[0], 300.0 * S, 0.05) and _vicino(r[1], 450.0 * S, 0.05):
			id = i
	for i in 400:
		f.avanza_ms(1)
	if id < 0:
		return 0.0
	var st: PackedFloat32Array = f.mondo.stato_mobile(id)
	return float(st[0]) if st.size() >= 2 else 0.0


# ================================================================================================================
# E12b (20/12/2026) – PASSO 4: FLIPPER
func _paletta_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	var e := {"id": "sx", "perno": Vector2(200, 600), "verso": 1.0, "flipper_radius_max": 130.0}
	e.merge(campi, true)
	t["palette"] = [e]
	return t


func _pal_indice(f: FisicaVPX) -> int:
	for i in 8:
		if not is_nan(f.mondo.leggi_paletta_proprieta(i, "strength")):
			return i
	return -1


func _pal(f: FisicaVPX, k: String) -> float:
	var i := _pal_indice(f)
	return 0.0 if i < 0 else f.mondo.leggi_paletta_proprieta(i, k)


func _passo4_flipper() -> void:
	var tav := _paletta_tav()
	var pz: Dictionary = TraduciEditor.palette(tav)[0]
	_prova("Passo 4 Flipper (difetto 4): predefiniti di VUPIICS (angoli 121°/70°, base 21,5, punta 13, massa 1, forza 2200, ritorno 0,058, salita 3, fine corsa 0,75/6°, 0,8/0,43/0,6/0°, altezza 50, accesa, override 0)",
		_vicino(float(pz.get("start_angle", 0.0)), 121.0) and _vicino(float(pz.get("end_angle", 0.0)), 70.0)
		and _vicino(float(pz.get("base_radius", 0.0)), 21.5) and _vicino(float(pz.get("end_radius", 0.0)), 13.0)
		and _vicino(float(pz.get("mass", 0.0)), 1.0) and _vicino(float(pz.get("strength", 0.0)), 2200.0)
		and _vicino(float(pz.get("return", 0.0)), 0.058) and _vicino(float(pz.get("ramp_up", 0.0)), 3.0)
		and _vicino(float(pz.get("torque_damping", 0.0)), 0.75) and _vicino(float(pz.get("torque_damping_angle", 0.0)), 6.0)
		and _vicino(float(pz.get("elasticity", 0.0)), 0.8) and _vicino(float(pz.get("elasticity_falloff", 0.0)), 0.43)
		and _vicino(float(pz.get("friction", 0.0)), 0.6) and _vicino(float(pz.get("scatter", -1.0)), 0.0)
		and _vicino(float(pz.get("height", 0.0)), 50.0) and bool(pz.get("enabled", false))
		and int(pz.get("override_physics", -1)) == 0 and _vicino(float(pz.get("flipper_radius_min", -1.0)), 0.0), str(pz))
	var f := _fisica(tav)
	_prova("Passo 4 Flipper: i predefiniti arrivano al mondo C++ (getter leggi_paletta_proprieta)",
		f != null and f.mondo != null and _pal_indice(f) == 0
		and _vicino(_pal(f, "startangle"), 121.0, 1e-4) and _vicino(_pal(f, "endangle"), 70.0, 1e-4)
		and _vicino(_pal(f, "baseradius"), 21.5, 1e-4) and _vicino(_pal(f, "endradius"), 13.0, 1e-4)
		and _vicino(_pal(f, "mass"), 1.0, 1e-3) and _vicino(_pal(f, "strength"), 2200.0, 1e-2)
		and _vicino(_pal(f, "return"), 0.058, 1e-5) and _vicino(_pal(f, "rampup"), 3.0, 1e-4)
		and _vicino(_pal(f, "eostorque"), 0.75, 1e-4) and _vicino(_pal(f, "eostorqueangle"), 6.0, 1e-4)
		and _vicino(_pal(f, "elasticity"), 0.8, 1e-5) and _vicino(_pal(f, "elasticityfalloff"), 0.43, 1e-5)
		and _vicino(_pal(f, "friction"), 0.6, 1e-5) and _vicino(_pal(f, "scatter"), 0.0, 1e-3)
		and _vicino(_pal(f, "height"), 50.0, 1e-3) and _pal(f, "enabled") > 0.5
		and int(roundf(_pal(f, "overridephysics"))) == 0 and _vicino(_pal(f, "flipperradiusmin"), 0.0, 1e-4)
		and _vicino(_pal(f, "flipperradius"), 130.0, 1e-3) and _vicino(_pal(f, "length"), 130.0, 1e-3),
		"start %.3f end %.3f mass %.4f strength %.2f length %.3f radius %.3f" % [_pal(f, "startangle"), _pal(f, "endangle"),
			_pal(f, "mass"), _pal(f, "strength"), _pal(f, "length"), _pal(f, "flipperradius")])
	# tutti i campi cambiati: dal .tavolo al mondo C++
	var tav2 := _paletta_tav({"start_angle": 110.0, "end_angle": 65.0, "base_radius": 18.0, "end_radius": 11.0,
		"flipper_radius_max": 120.0, "flipper_radius_min": 50.0, "mass": 1.7, "strength": 3300.0, "return": 0.12,
		"ramp_up": 4.5, "torque_damping": 0.4, "torque_damping_angle": 9.0, "elasticity": 0.55,
		"elasticity_falloff": 0.2, "friction": 0.3, "scatter": 8.0, "height": 40.0, "enabled": false})
	tav2["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.5}
	var f2 := _fisica(tav2)
	_prova("Passo 4 Flipper: tutti i campi scritti nel pezzo arrivano al mondo C++ (angoli 110/65, raggi 18/11, lunghezza 120 con minima 50 → raggio 85 a difficoltà 0,5, massa 1,7, forza 3300, ritorno 0,12, salita 4,5, fine corsa 0,4/9°, 0,55/0,2/0,3/8°, altezza 40, spenta)",
		f2 != null and f2.mondo != null and _vicino(_pal(f2, "startangle"), 110.0, 1e-4) and _vicino(_pal(f2, "endangle"), 65.0, 1e-4)
		and _vicino(_pal(f2, "baseradius"), 18.0, 1e-4) and _vicino(_pal(f2, "endradius"), 11.0, 1e-4)
		and _vicino(_pal(f2, "flipperradiusmin"), 50.0, 1e-4) and _vicino(_pal(f2, "flipperradius"), 85.0, 1e-2)
		and _vicino(_pal(f2, "mass"), 1.7, 2e-3) and _vicino(_pal(f2, "strength"), 3300.0, 1e-2)
		and _vicino(_pal(f2, "return"), 0.12, 1e-5) and _vicino(_pal(f2, "rampup"), 4.5, 1e-4)
		and _vicino(_pal(f2, "eostorque"), 0.4, 1e-4) and _vicino(_pal(f2, "eostorqueangle"), 9.0, 1e-4)
		and _vicino(_pal(f2, "elasticity"), 0.55, 1e-5) and _vicino(_pal(f2, "elasticityfalloff"), 0.2, 1e-5)
		and _vicino(_pal(f2, "friction"), 0.3, 1e-5) and _vicino(_pal(f2, "scatter"), 8.0, 1e-3)
		and _vicino(_pal(f2, "height"), 40.0, 1e-3) and _pal(f2, "enabled") < 0.5,
		"start %.2f mass %.3f radius %.2f scat %.2f enabled %.0f" % [_pal(f2, "startangle"), _pal(f2, "mass"),
			_pal(f2, "flipperradius"), _pal(f2, "scatter"), _pal(f2, "enabled")])
	# flipper_radius_min: a difficoltà 0 il raggio è il massimo, a 0,5 la media; un negativo: minima 0 contro 50
	var tmin0 := _paletta_tav({"flipper_radius_max": 120.0, "flipper_radius_min": 0.0})
	tmin0["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.5}
	_prova("Passo 4 Flipper (prova negativa): flipper_radius_min 0 contro 50 (difficoltà 0,5) → raggio 120 contro 85 nel mondo C++",
		_vicino(_pal(_fisica(tmin0), "flipperradius"), 120.0, 1e-3) and _vicino(_pal(f2, "flipperradius"), 85.0, 1e-2))
	# override_physics: il pezzo chiede l'insieme globale → tornano i valori di VUPIICS (forza 2200 ecc.)
	var tov := _paletta_tav({"strength": 4000.0, "mass": 2.5, "override_physics": 1})
	var fov := _fisica(tov)
	_prova("Passo 4 Flipper: override_physics = 1 sul pezzo → l'insieme globale di VUPIICS vale i predefiniti (forza 2200, massa 1) e il getter lo dice",
		_vicino(_pal(fov, "overridephysics"), 1.0, 1e-3) and _vicino(_pal(fov, "strength"), 2200.0, 1e-2)
		and _vicino(_pal(fov, "mass"), 1.0, 1e-3), "strength %.1f mass %.3f" % [_pal(fov, "strength"), _pal(fov, "mass")])
	# anche col tavolo: override_physics 1 + «anche palette» → predefiniti
	var tovt := _paletta_tav({"strength": 4000.0})
	tovt["tavola_fisica_vpx"] = {"override_physics": 1, "override_physics_flipper": true, "angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	_prova("Passo 4 Flipper: insieme globale del tavolo con «anche palette» → la paletta usa i predefiniti (forza 2200)",
		_vicino(_pal(_fisica(tovt), "strength"), 2200.0, 1e-2), str(_pal(_fisica(tovt), "strength")))
	# prova fisica: angoli diversi → la paletta a riposo sta a un angolo diverso
	var st_a: PackedFloat32Array = f.mondo.stato_paletta(0)
	var st_b: PackedFloat32Array = f2.mondo.stato_paletta(0)
	_prova("Passo 4 Flipper (prova fisica): angolo di riposo 121° contro 110° → stato paletta %.4f contro %.4f rad" % [st_a[0], st_b[0]],
		_vicino(st_a[0], deg_to_rad(121.0), 1e-3) and _vicino(st_b[0], deg_to_rad(110.0), 1e-3))
	# prova fisica: forza della bobina diversa → velocità angolare diversa
	var va := _vel_max_paletta(_paletta_tav({"strength": 900.0}), 80)
	var vb := _vel_max_paletta(_paletta_tav({"strength": 3500.0}), 80)
	_prova("Passo 4 Flipper (prova fisica): strength 900 contro 3500 → velocità angolare massima %.4f contro %.4f rad/VPT" % [va, vb],
		vb > va + 0.2)
	# massa diversa → accelerazione diversa
	var vm1 := _vel_max_paletta(_paletta_tav({"mass": 0.4}), 80)
	var vm2 := _vel_max_paletta(_paletta_tav({"mass": 4.0}), 80)
	_prova("Passo 4 Flipper (prova fisica): massa 0,4 contro 4 → velocità angolare massima %.4f contro %.4f" % [vm1, vm2],
		vm1 > vm2 + 0.5)
	# ramp_up (salita della bobina) → all'inizio la coppia sale piano
	var vr1 := _vel_paletta(_paletta_tav({"ramp_up": 0.5}), 4)
	var vr2 := _vel_paletta(_paletta_tav({"ramp_up": 50.0}), 4)
	_prova("Passo 4 Flipper (prova fisica): ramp_up 0,5 contro 50 → velocità angolare dopo 4 ms %.4f contro %.4f" % [vr1, vr2],
		absf(vr1 - vr2) > 0.05)
	# return (ritorno a riposo) → dopo il rilascio la paletta rientra più o meno in fretta
	var tr1 := _paletta_tav({"return": 0.01})
	var vr_a := _angolo_rilascio(tr1, 40, 60)
	var tr2 := _paletta_tav({"return": 0.5})
	var vr_b := _angolo_rilascio(tr2, 40, 60)
	_prova("Passo 4 Flipper (prova fisica): return 0,01 contro 0,5 → angolo dopo 60 ms dal rilascio %.3f contro %.3f rad" % [vr_a, vr_b],
		absf(vr_b - vr_a) > 0.05)
	# fine corsa: smorzamento e angolo diversi → velocità verso la fine corsa diversa
	var ve1 := _vel_paletta(_paletta_tav({"torque_damping": 0.05, "torque_damping_angle": 60.0}), 30)
	var ve2 := _vel_paletta(_paletta_tav({"torque_damping": 0.95, "torque_damping_angle": 60.0}), 30)
	_prova("Passo 4 Flipper (prova fisica): EOSTorque 0,05 contro 0,95 (angolo 60°) → velocità dopo 30 ms %.4f contro %.4f" % [ve1, ve2],
		absf(ve1 - ve2) > 0.1)
	# impatto pallina-paletta ferma: elasticità, attrito, dispersione
	var q0 := _urto_paletta_ferma(_paletta_tav({"elasticity": 0.2, "friction": 0.0, "scatter": 0.0}), 400.0, 0.0)
	var q1 := _urto_paletta_ferma(_paletta_tav({"elasticity": 0.9, "friction": 0.0, "scatter": 0.0}), 400.0, 0.0)
	_prova("Passo 4 Flipper (prova fisica): elasticità 0,2 contro 0,9 → velocità di rimbalzo %.3f contro %.3f VPU/VPT" % [q0.length(), q1.length()],
		q1.length() > q0.length() + 0.5)
	var qt0 := _urto_paletta_ferma(_paletta_tav({"elasticity": 0.5, "friction": 0.0, "scatter": 0.0}), 400.0, 0.5)
	var qt1 := _urto_paletta_ferma(_paletta_tav({"elasticity": 0.5, "friction": 1.0, "scatter": 0.0}), 400.0, 0.5)
	_prova("Passo 4 Flipper (prova fisica): attrito 0 contro 1 con velocità tangenziale → uscita %.4f contro %.4f" % [qt0.length(), qt1.length()],
		absf(qt0.length() - qt1.length()) > 0.05)
	# dispersione: in VUPIICS HitFlipper::Collide non legge m_scatter (hitflipper.cpp: assegnato in
	# UpdatePhysicsFromFlipper e mai usato): il campo arriva al mondo C++ ma non cambia l'urto, come in VUPIICS
	var ts := _paletta_tav({"scatter": 40.0})
	var fts := _fisica(ts)
	_prova("Passo 4 Flipper: Scatter 40° arriva al mondo C++ (getter scatter), come VUPIICS; HitFlipper::Collide non lo applica",
		_vicino(_pal(fts, "scatter"), 40.0, 1e-3))
	_prova("Passo 4 Flipper (prova fisica, come VUPIICS): dispersione 0° contro 40° sulla paletta ferma → stesso rimbalzo (HitFlipper non usa lo scatter)",
		_urto_paletta_ferma(_paletta_tav({"elasticity": 0.5, "friction": 0.0, "scatter": 0.0}), 400.0, 0.0).distance_to(
		_urto_paletta_ferma(_paletta_tav({"elasticity": 0.5, "friction": 0.0, "scatter": 40.0}), 400.0, 0.0)) < 1.0e-4)
	# enabled falso → attiva 0 nello stato paletta (resta nel mondo ma spenta)
	_prova("Passo 4 Flipper: Enabled falso → la paletta nel mondo C++ è spenta (stato_paletta[4] = 0)",
		st_b.size() >= 5 and st_b[4] < 0.5 and st_a[4] > 0.5, "attiva %.0f / %.0f" % [st_a[4], st_b[4]])
	numeri["passo4"] = {"start_angle": float(pz["start_angle"]), "end_angle": float(pz["end_angle"])}


func _vel_max_paletta(tav: Dictionary, ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null or f.palette.is_empty():
		return 0.0
	f.premi_paletta(f.palette[0], true)
	var mx := 0.0
	for i in ms:
		f.avanza_ms(1)
		mx = maxf(mx, absf(f.mondo.stato_paletta(0)[1]))
	return mx


func _angolo_rilascio(tav: Dictionary, premi_ms: int, dopo_ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null or f.palette.is_empty():
		return 0.0
	f.premi_paletta(f.palette[0], true)
	for i in premi_ms:
		f.avanza_ms(1)
	f.premi_paletta(f.palette[0], false)
	for i in dopo_ms:
		f.avanza_ms(1)
	return f.mondo.stato_paletta(0)[0]


func _vel_paletta(tav: Dictionary, ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null or f.palette.is_empty():
		return 0.0
	f.premi_paletta(f.palette[0], true)
	for i in ms:
		f.avanza_ms(1)
	return f.mondo.stato_paletta(0)[1]


func _tr_paletta(tav: Dictionary, ms: int) -> void:
	var f := _fisica(tav)
	if f == null or f.mondo == null or f.palette.is_empty():
		return
	f.premi_paletta(f.palette[0], true)
	for i in ms:
		f.avanza_ms(1)
	tav["_f_premuto"] = f


func _vel_paletta_rilascio(tav: Dictionary, ms: int) -> float:
	var f = tav.get("_f_premuto", null)
	if f == null:
		return 0.0
	f.premi_paletta(f.palette[0], false)
	for i in ms:
		f.avanza_ms(1)
	return f.mondo.stato_paletta(0)[1]


## Pallina lanciata contro la faccia alta della paletta ferma (angolo di riposo): velocità dopo l'urto.
func _urto_paletta_ferma(tav: Dictionary, velocita_mm_s: float, tangenziale: float) -> Vector3:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return Vector3.ZERO
	var pz: Dictionary = TraduciEditor.palette(tav)[0]
	var c: Dictionary = pz["center"]
	var base := Vector2(float(c["x"]), float(c["y"]))
	var a := deg_to_rad(float(pz["start_angle"]))
	var dir := Vector2(sin(a), -cos(a))
	var rb := float(pz["base_radius"])
	var re := float(pz["end_radius"])
	var lung := float(pz["flipper_radius_max"])
	var fa := asin((rb - re) / lung)
	var off := PI / 2.0 - fa
	var n := Vector2(sin(a - off), -cos(a - off))
	var mid := base + dir * (lung * 0.6)
	var rr: float = f.raggio_pallina
	var pos := mid + n * (rr + 6.0)
	var tg := Vector2(n.y, -n.x)
	var v := (-n + tg * tangenziale) * (velocita_mm_s / VPU_VPT_MM_S)
	var b: PallaVPX = f.nuova_pallina(Vector3(pos.x, pos.y, 25.0), Vector3(v.x, v.y, 0.0), rr, f.massa_pallina)
	for i in 60:
		f.avanza_ms(1)
	return b.vel


# ================================================================================================================
# E12b – PASSO 5: BUMPER
func _bumper_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	var e := {"id": "bumper_1", "pos": Vector2(300, 400), "raggio": 26.0}
	e.merge(campi, true)
	t["bumper"] = [e]
	return t


func _colpo_bumper(tav: Dictionary, ms := 80) -> Dictionary:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return {"vel": Vector3.ZERO, "eventi": 0}
	var pz: Dictionary = TraduciEditor.bumper(tav)[0]
	var c: Dictionary = pz["center"]
	var r := float(pz["radius"])
	var rr: float = f.raggio_pallina
	var part := Vector3(float(c["x"]) + r + rr + 2.0, float(c["y"]), 25.0)
	var b: PallaVPX = f.nuova_pallina(part, Vector3(-300.0 / VPU_VPT_MM_S, 0.0, 0.0), rr, f.massa_pallina)
	for i in ms:
		f.avanza_ms(1)
	var n := 0
	for ev in f.eventi:
		if ev is Array and str(ev[0]) == "colpito" and str(ev[1]) == "bumper_1":
			n += 1
	return {"vel": b.vel, "eventi": n, "vel_max": b.vel.length()}


func _passo5_bumper() -> void:
	var tav := _bumper_tav()
	var pz: Dictionary = TraduciEditor.bumper(tav)[0]
	_prova("Passo 5 Bumper: predefiniti di VUPIICS (threshold 1, scatter 0, height_scale 90, collidable, hit_event, Force 15 VPU/VPT)",
		_vicino(float(pz.get("threshold", 0.0)), 1.0) and _vicino(float(pz.get("scatter", -1.0)), 0.0)
		and _vicino(float(pz.get("height_scale", 0.0)), 90.0) and bool(pz.get("collidable", false))
		and bool(pz.get("hit_event", false)) and _vicino(float(pz.get("force", 0.0)), 15.0), str(pz))
	var tav2 := _bumper_tav({"threshold": 2.5, "scatter": 12.0, "height_scale": 70.0, "collidable": true,
		"hit_event": false, "forza": 1000.0})
	var pz2: Dictionary = TraduciEditor.bumper(tav2)[0]
	_prova("Passo 5 Bumper: i campi scritti nel pezzo (threshold 2,5, scatter 12°, height_scale 70, hit_event falso, forza 1000 mm/s → 18,53 VPU/VPT) arrivano al pezzo",
		_vicino(float(pz2.get("threshold", 0.0)), 2.5) and _vicino(float(pz2.get("scatter", 0.0)), 12.0)
		and _vicino(float(pz2.get("height_scale", 0.0)), 70.0) and not bool(pz2.get("hit_event", true))
		and _vicino(float(pz2.get("force", 0.0)), 1000.0 / VPU_VPT_MM_S, 1e-3), str(pz2))
	var f2 := _fisica(tav2)
	var cc := _cerca_collider(f2, {"tipo": 5, "scatter": 12.0, "zhigh": 70.0})
	_prova("Passo 5 Bumper: nel mondo C++ il collider del bumper ha dispersione 12° e altezza 70 (tipo cerchio, zhigh 70)",
		cc.size() >= 1, str(f2.mondo.quanti()) if f2 != null and f2.mondo != null else "nessun mondo")
	# prova fisica: forza diversa → colpo diverso
	var a := _colpo_bumper(_bumper_tav({"forza": 500.0}))
	var b := _colpo_bumper(_bumper_tav({"forza": 1200.0}))
	_prova("Passo 5 Bumper (prova fisica): forza 500 contro 1200 mm/s → velocità massima dopo il colpo %.2f contro %.2f VPU/VPT" % [a["vel"].length(), b["vel"].length()],
		b["vel"].length() > a["vel"].length() + 2.0)
	# prova fisica: soglia 0,1 contro 50 → con 50 non spinge (rimbalzo del piano elastico 0,3)
	var ts1 := _bumper_tav({"threshold": 0.1})
	var ts2 := _bumper_tav({"threshold": 50.0})
	var s1 := _colpo_bumper(ts1)
	var s2 := _colpo_bumper(ts2)
	_prova("Passo 5 Bumper (prova fisica): soglia 0,1 contro 50 → con 50 il bumper non spinge (velocità %.2f contro %.2f)" % [s1["vel"].length(), s2["vel"].length()],
		s1["vel"].length() > s2["vel"].length() + 2.0 and s1["eventi"] >= 1 and s2["eventi"] == 0)
	# hit_event falso: nessun evento e nessuna spinta (BumperHitCircle::Collide, collideex.cpp 36)
	var h1 := _colpo_bumper(_bumper_tav({"forza": 1000.0, "hit_event": false}))
	var h0 := _colpo_bumper(_bumper_tav({"forza": 1000.0, "hit_event": true}))
	_prova("Passo 5 Bumper (prova fisica): hit_event falso → nessun evento «colpito» e nessuna spinta (velocità %.2f contro %.2f)" % [h1["vel"].length(), h0["vel"].length()],
		h1["eventi"] == 0 and h0["eventi"] >= 1 and h0["vel"].length() > h1["vel"].length() + 2.0)
	# collidable falso: collider spento e pallina che passa
	var tcol := _bumper_tav({"collidable": false})
	var fcol := _fisica(tcol)
	var ccol := _cerca_collider(fcol, {"tipo": 5, "attivo": false})
	var pcol := _colpo_bumper(tcol)
	_prova("Passo 5 Bumper (prova negativa): collidable falso → collider spento nel mondo C++ e pallina che passa (velocità %.2f, x %.2f)" % [pcol["vel"].length(), pcol["vel"].x],
		ccol.size() >= 1 and pcol["vel"].x < -1.0)
	# height_scale bassa: la pallina sul piano (z 25) passa sopra il cilindro d'urto
	var tp := _colpo_bumper(_bumper_tav({"forza": 1000.0, "height_scale": 8.0}))
	_prova("Passo 5 Bumper (prova fisica): height_scale 8 contro 90 → con 8 il cilindro è basso e la pallina passa senza urto (velocità %.2f contro %.2f)" % [tp["vel"].length(), h0["vel"].length()],
		tp["vel"].x < -1.0 and h0["vel"].x > 1.0)
	# dispersione: 0 contro 45 → uscita laterale diversa
	var d0 := _colpo_bumper(_bumper_tav({"scatter": 0.0}))
	var d1 := _colpo_bumper(_bumper_tav({"scatter": 45.0}))
	_prova("Passo 5 Bumper (prova fisica): dispersione 0° contro 45° → uscita laterale %.4f contro %.4f VPU/VPT" % [d0["vel"].y, d1["vel"].y],
		absf(d0["vel"].y) < 1e-4 and absf(d1["vel"].y) > 0.01)
	# difetto 6: `rimbalzo` dell'editor non tocca il percorso VPX
	var tr := _bumper_tav({"rimbalzo": 0.95})
	var tr2 := _bumper_tav({"rimbalzo": 0.05})
	_prova("Passo 5 Bumper (difetto 6): rimbalzo dell'editor 0,95 contro 0,05 → stesse forme d'urto (elasticità 0,3 di HitObject, il campo è solo per il motore dell'editor)",
		str(_forms_di(TraduciEditor.dati_motore(tr)["urti_tutti"], "bumper_1")) == str(_forms_di(TraduciEditor.dati_motore(tr2)["urti_tutti"], "bumper_1"))
		and _vicino(float(_forms_di(TraduciEditor.dati_motore(tr)["urti_tutti"], "bumper_1")[0].get("elasticita", -1.0)), 0.3))
	numeri["passo5_bumper"] = {"forza_500": a["vel"].length(), "forza_1200": b["vel"].length()}


# ================================================================================================================
# E12b – PASSO 5: KICKER (buca)
func _buca_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	var e := {"id": "b", "pos": Vector2(300, 400), "raggio": 14.0, "tipo": "tiene", "tempo": 1.0, "uscita_vel": 650.0}
	e.merge(campi, true)
	t["buche"] = [e]
	return t


func _cattura_buca(tav: Dictionary, ms := 10) -> bool:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return false
	var pz: Dictionary = TraduciEditor.buche(tav)[0]
	var c: Dictionary = pz["center"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]) + 2.0, float(c["y"]), 25.0), Vector3.ZERO, f.raggio_pallina, f.massa_pallina)
	for i in ms:
		f.avanza_ms(1)
	var st: PackedInt32Array = f.mondo.buca_stato(0)
	return st.size() >= 2 and st[0] >= 0


func _calcio_buca(tav: Dictionary) -> Vector3:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return Vector3.ZERO
	var pz: Dictionary = TraduciEditor.buche(tav)[0]
	var c: Dictionary = pz["center"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]) + 2.0, float(c["y"]), 25.0), Vector3.ZERO, f.raggio_pallina, f.massa_pallina)
	for i in 6:
		f.avanza_ms(1)
	var k = f.buca("b")
	f.buca_mondo(k, "calcia", [0.0, 12.0, 0.0, Vector3.ZERO])
	for i in 3:
		f.avanza_ms(1)
	return b.vel


func _passo5_buca() -> void:
	var tav := _buca_tav()
	var pz: Dictionary = TraduciEditor.buche(tav)[0]
	_prova("Passo 5 Buca: predefiniti di VUPIICS (HitHeight 35, HitAccuracy 0,5, Legacy, Enabled, Scatter 0, KickerType KickerHole 1, raggio d'urto 0,6×)",
		_vicino(float(pz.get("hit_height", 0.0)), 35.0) and _vicino(float(pz.get("hit_accuracy", 0.0)), 0.5)
		and bool(pz.get("legacy_mode", false)) and bool(pz.get("enabled", false)) and _vicino(float(pz.get("scatter", -1.0)), 0.0)
		and int(pz.get("type", -1)) == 1 and _vicino(float(pz.get("radius_urto", 0.0)), float(pz["radius"]) * 0.6, 1e-3), str(pz))
	var tav2 := _buca_tav({"hit_height": 55.0, "hit_accuracy": 0.3, "legacy": false, "enabled": true,
		"scatter": 12.0, "kicker_type": 3, "raggio": 20.0})
	var pz2: Dictionary = TraduciEditor.buche(tav2)[0]
	_prova("Passo 5 Buca: i campi scritti nel pezzo (HitHeight 55, HitAccuracy 0,3, Legacy falso → raggio d'urto pieno, Scatter 12°, KickerType 3) arrivano al pezzo",
		_vicino(float(pz2.get("hit_height", 0.0)), 55.0) and _vicino(float(pz2.get("hit_accuracy", 0.0)), 0.3)
		and not bool(pz2.get("legacy_mode", true)) and _vicino(float(pz2.get("radius_urto", 0.0)), float(pz2["radius"]), 1e-3)
		and _vicino(float(pz2.get("scatter", 0.0)), 12.0) and int(pz2.get("type", -1)) == 3, str(pz2))
	var f2 := _fisica(tav2)
	var pr2: PackedFloat32Array = f2.mondo.leggi_buca_proprieta(0) if f2 != null and f2.mondo != null else PackedFloat32Array()
	_prova("Passo 5 Buca: i campi arrivano al mondo C++ (leggi_buca_proprieta: hitAccuracy 0,3, scatter 12°, fallThrough 0, legacy 0, enabled 1, raggio 20 mm, zlow 0, zhigh 55)",
		pr2.size() == 8 and _vicino(pr2[0], 0.3, 1e-5) and _vicino(pr2[1], 12.0, 1e-4) and pr2[2] < 0.5
		and pr2[3] < 0.5 and pr2[4] > 0.5 and _vicino(pr2[5], 20.0 * S, 1e-3) and _vicino(pr2[6], 0.0, 0.01)
		and _vicino(pr2[7], 55.0, 0.01), str(pr2))
	# profondità d'urto: hit_height 55 contro 5 → con 5 la pallina sul piano (z 25) passa sopra
	_prova("Passo 5 Buca (prova fisica): hit_height 5 contro 35 → con 5 la pallina non entra nella buca e non viene presa",
		not _cattura_buca(_buca_tav({"hit_height": 5.0})) and _cattura_buca(_buca_tav({"hit_height": 35.0})))
	# legacy falso (profilo 10.8): la buca non cattura la pallina sul piano (hitAccuracy 0,5 → altezza di presa 12,5)
	_prova("Passo 5 Buca (prova fisica): Legacy falso contro vero → col modo legacy la pallina viene presa, senza no (VUPIICS 10.8: altezza di presa (z+raggio)·HitAccuracy)",
		not _cattura_buca(_buca_tav({"legacy": false})) and _cattura_buca(_buca_tav({"legacy": true})))
	# enabled falso: collider spento nel mondo C++ e nessuna cattura
	var ten := _buca_tav({"enabled": false})
	var fen := _fisica(ten)
	var c_en := _cerca_collider(fen, {"tipo": 21, "attivo": false})
	_prova("Passo 5 Buca (prova negativa): Enabled falso → collider della buca spento nel mondo C++ e pallina non presa",
		c_en.size() >= 1 and not _cattura_buca(ten))
	# fall_through (tipo scarico): la pallina non resta presa
	_prova("Passo 5 Buca (prova fisica): FallThrough (buca «scarico») → la pallina non viene trattenuta",
		not _cattura_buca(_buca_tav({"fall_through": true})) and _cattura_buca(tav))
	# dispersione del calcio: 0 contro 45 gradi → uscita laterale diversa
	var k0 := _calcio_buca(_buca_tav({"scatter": 0.0}))
	var k1 := _calcio_buca(_buca_tav({"scatter": 45.0}))
	_prova("Passo 5 Buca (prova fisica): dispersione del calcio 0° contro 45° → uscita laterale vx %.5f contro %.5f VPU/VPT" % [k0.x, k1.x],
		absf(k0.x) < 1e-5 and absf(k1.x) > 0.01)
	# orientamento: uscita_dir in giù → orientation 180
	var tdir := _buca_tav({"uscita_dir": Vector2(0, 1)})
	_prova("Passo 5 Buca: uscita_dir verso il basso → orientation 180°", _vicino(float(TraduciEditor.buche(tdir)[0].get("orientation", 0.0)), 180.0, 1e-3))
	numeri["passo5_buca"] = {"vx_scatter0": k0.x, "vx_scatter45": k1.x}


# ================================================================================================================
# E12b – PASSO 5: SPINNER
func _spinner_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	var e := {"id": "sp", "pos": Vector2(300, 400), "angolo": 0.0, "larghezza": 40.0}
	e.merge(campi, true)
	t["spinner"] = [e]
	return t


func _indice_spinner(f: FisicaVPX) -> int:
	for i in 16:
		if f.mondo.leggi_mobile_proprieta(i).size() == 10:
			return i
	return -1


func _giro_spinner(tav: Dictionary, ms := 120) -> Array:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return [0.0, 0.0]
	var i := _indice_spinner(f)
	var pz: Dictionary = TraduciEditor.spinner(tav)[0]
	var c: Dictionary = pz["center"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]), float(c["y"]) - 70.0, 25.0),
		Vector3(0.0, 300.0 / VPU_VPT_MM_S, 0.0), f.raggio_pallina, f.massa_pallina)
	for k in ms:
		f.avanza_ms(1)
	var st: PackedFloat32Array = f.mondo.stato_mobile(i) if i >= 0 else PackedFloat32Array()
	return [st[0] if st.size() > 0 else 0.0, st[1] if st.size() > 1 else 0.0]


func _passo5_spinner() -> void:
	var tav := _spinner_tav()
	var pz: Dictionary = TraduciEditor.spinner(tav)[0]
	_prova("Passo 5 Spinner: predefiniti di VUPIICS (Height 60, AngleMin/Max 0, AntiFriction 0,9879, Elasticity 0,3, staffe vere, Visible)",
		_vicino(float(pz.get("height", 0.0)), 60.0) and _vicino(float(pz.get("angle_min", -1.0)), 0.0)
		and _vicino(float(pz.get("angle_max", -1.0)), 0.0) and _vicino(float(pz.get("damping", 0.0)), 0.9879)
		and _vicino(float(pz.get("elasticity", 0.0)), 0.3) and bool(pz.get("show_bracket", false))
		and bool(pz.get("visible", false)), str(pz))
	var tav2 := _spinner_tav({"height": 80.0, "angle_min": -30.0, "angle_max": 45.0, "damping": 0.9,
		"elasticity": 0.6, "show_bracket": false, "visible": false})
	var f2 := _fisica(tav2)
	var i2 := _indice_spinner(f2)
	var pr2: PackedFloat32Array = f2.mondo.leggi_mobile_proprieta(i2) if i2 >= 0 else PackedFloat32Array()
	_prova("Passo 5 Spinner: i campi scritti nel pezzo (Height 80, angoli −30/45, AntiFriction 0,9, Elasticity 0,6) arrivano al mondo C++ (leggi_mobile_proprieta: altezza 80, angoli −30/45, smorzamento 0,9, elasticità 0,6)",
		pr2.size() == 10 and _vicino(pr2[3], 80.0, 1e-3) and _vicino(pr2[5], -30.0, 1e-3) and _vicino(pr2[6], 45.0, 1e-3)
		and _vicino(pr2[7], 0.9, 1e-4) and _vicino(pr2[8], 0.6, 1e-4), str(pr2))
	# show_bracket: due cerchi (staffe) in meno nel mondo C++ quando spento
	var f_nb := _fisica(_spinner_tav({"show_bracket": false}))
	var f_b := _fisica(tav)
	_prova("Passo 5 Spinner (prova negativa): ShowBracket falso → 2 collider in meno (le due staffe; %d contro %d)",
		f_nb.mondo.quanti() == f_b.mondo.quanti() - 2, "%d / %d" % [f_nb.mondo.quanti(), f_b.mondo.quanti()])
	# altezza delle staffe: con Height 80 i cerchi stanno a z 80..110; con 60 a 60..90
	var cc_b := _cerca_collider(f_b, {"tipo": 5, "zlow": 60.0})
	var tc_h := _spinner_tav({"height": 80.0})
	var cc_h := _cerca_collider(_fisica(tc_h), {"tipo": 5, "zlow": 80.0})
	_prova("Passo 5 Spinner: Height 60 contro 80 → le staffe (cerchi, tipo 5) stanno a zlow 60 contro 80",
		cc_b.size() >= 2 and cc_h.size() >= 2, "%d / %d" % [cc_b.size(), cc_h.size()])
	# prova fisica: rotazione diversa → lo spinner gira in modo diverso
	var g0 := _giro_spinner(_spinner_tav({"angolo": 0.0}))
	var g1 := _giro_spinner(_spinner_tav({"angolo": deg_to_rad(30.0)}))
	_prova("Passo 5 Spinner (prova fisica): rotazione 0° contro 30° → velocità angolare dopo il passaggio %.4f contro %.4f rad/VPT" % [g0[1], g1[1]],
		absf(g0[1]) > 0.01 and absf(g0[1] - g1[1]) > 0.005)
	# prova fisica: smorzamento diverso → dopo un po' la velocità angolare resta diversa
	var d_a := _giro_spinner(_spinner_tav({"damping": 0.5}), 120)
	var d_b := _giro_spinner(_spinner_tav({"damping": 0.9999}), 120)
	_prova("Passo 5 Spinner (prova fisica): AntiFriction 0,5 contro 0,9999 → velocità angolare dopo 120 ms %.5f contro %.5f" % [d_a[1], d_b[1]],
		absf(d_a[1] - d_b[1]) > 0.002)
	# prova fisica: limiti di corsa (0/45) → lo spinner si ferma al limite, con elasticità diversa rimbalza diversa
	var l_a := _giro_spinner(_spinner_tav({"angle_min": 0.0, "angle_max": 10.0, "elasticity": 0.1}), 300)
	var l_b := _giro_spinner(_spinner_tav({"angle_min": 0.0, "angle_max": 10.0, "elasticity": 0.9}), 300)
	var l_lim := deg_to_rad(10.0)
	_prova("Passo 5 Spinner (prova fisica): corsa 0…10° con elasticità 0,1 contro 0,9 → angolo dopo 300 ms %.5f contro %.5f rad (limite %.5f)" % [l_a[0], l_b[0], l_lim],
		absf(l_a[0]) <= l_lim + 1e-3 and absf(l_b[0]) <= l_lim + 1e-3 and absf(l_a[0] - l_b[0]) > 0.001)
	# prova fisica: le staffe a quota bassa fermano la pallina, a quota alta no
	var tb0 := _spinner_tav({"height": 0.0})
	var tb60 := _spinner_tav({"height": 60.0})
	var vb0 := _vel_staffe(tb0)
	var vb60 := _vel_staffe(tb60)
	_prova("Passo 5 Spinner (prova fisica): staffe a Height 0 contro 60 → la pallina che passa alla quota del cerchio esce a %.3f contro %.3f VPU/VPT" % [vb0, vb60],
		absf(vb0 - vb60) > 0.05)
	numeri["passo5_spinner"] = {"angolo_rot0": g0[1], "angolo_rot30": g1[1]}


## Velocità della pallina dopo essere passata dove sta una staffa dello spinner (angolo 0, asse orizzontale).
func _vel_staffe(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var pz: Dictionary = TraduciEditor.spinner(tav)[0]
	var c: Dictionary = pz["center"]
	var lung := float(pz["length"])
	var x := float(c["x"]) + lung * 0.6875
	var y := float(c["y"]) - 20.0
	var b: PallaVPX = f.nuova_pallina(Vector3(x, y, 25.0), Vector3(0.0, 300.0 / VPU_VPT_MM_S, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 30:
		f.avanza_ms(1)
	return b.vel.length()


# ================================================================================================================
# E12b – PASSO 5: TRIGGER (sensore)
func _sensore_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	var e := {"id": "s", "pos": Vector2(300, 400), "dim": Vector2(40, 10)}
	e.merge(campi, true)
	t["sensori"] = [e]
	return t


func _passa_sensore(tav: Dictionary, ms := 400) -> int:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return -1
	var pz: Dictionary = TraduciEditor.sensori(tav)[0]
	var c: Dictionary = pz["center"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]) - 120.0, float(c["y"]), 25.0),
		Vector3(300.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in ms:
		f.avanza_ms(1)
	var n := 0
	for ev in f.eventi:
		if ev is Array and str(ev[1]) == "s" and (str(ev[0]) == "entra" or str(ev[0]) == "esce"):
			n += 1
	return n


func _passo5_sensore() -> void:
	var tav := _sensore_tav()
	var pz: Dictionary = TraduciEditor.sensori(tav)[0]
	_prova("Passo 5 Trigger: predefiniti di VUPIICS (TriggerWireA 1, Radius 25, HitHeight 50, abilitato, rotation 0)",
		int(pz.get("shape", -1)) == 1 and _vicino(float(pz.get("hit_height", 0.0)), 50.0) and bool(pz.get("enabled", false))
		and _vicino(float(pz.get("rotation", -1.0)), 0.0), str(pz))
	var tav2 := _sensore_tav({"enabled": true, "hit_height": 80.0, "shape": 4, "radius": 35.0})
	var pz2: Dictionary = TraduciEditor.sensori(tav2)[0]
	_prova("Passo 5 Trigger: forma cerchio (TriggerButton 4) col raggio 35 e HitHeight 80 arrivano al pezzo",
		int(pz2.get("shape", -1)) == 4 and _vicino(float(pz2.get("radius", 0.0)), 35.0)
		and _vicino(float(pz2.get("hit_height", 0.0)), 80.0), str(pz2))
	var f1 := _fisica(tav)
	var f4 := _fisica(tav2)
	var tr1: Array = []
	var tr4: Array = []
	if f1 != null and f1.mondo != null:
		for i in f1.mondo.quanti():
			var r: PackedFloat32Array = f1.mondo.leggi_collider(i)
			if r.size() >= 14 and int(roundf(r[7])) == 20:
				tr1.append(r)
	if f4 != null and f4.mondo != null:
		for i in f4.mondo.quanti():
			var r: PackedFloat32Array = f4.mondo.leggi_collider(i)
			if r.size() >= 14 and int(roundf(r[7])) == 20:
				tr4.append(r)
	_prova("Passo 5 Trigger: filo (TriggerWireA) → 5 collider nel mondo C++ (4 lati + poligono); cerchio (TriggerButton) → 1 collider (HitHeight 80, raggio 35)",
		tr1.size() == 5 and tr4.size() == 1 and _vicino(tr4[0][10], 0.0, 0.01) and _vicino(tr4[0][13], 80.0, 0.01)
		and _vicino((tr4[0][11] - tr4[0][8]) * 0.5, 35.0, 0.01), "%d / %d" % [tr1.size(), tr4.size()])
	# prova fisica: pallina che passa nel sensore → entra ed esce (2 eventi); spento → 0
	var ev_on := _passa_sensore(tav)
	var ev_off := _passa_sensore(_sensore_tav({"enabled": false}))
	_prova("Passo 5 Trigger (prova fisica): sensore acceso → %d eventi (entra + esce), spento → %d" % [ev_on, ev_off],
		ev_on == 2 and ev_off == 0)
	# prova fisica: cerchio 35 contro 8 → la pallina che passa a 20 VPU dal centro sente solo il grande
	var tc := _sensore_tav({"shape": 4, "radius": 35.0})
	var tc2 := _sensore_tav({"shape": 4, "radius": 8.0})
	_prova("Passo 5 Trigger (prova fisica): raggio 35 contro 8 → la pallina che passa a 20 VPU dal centro entra solo nel cerchio grande",
		_passa_sensore_cerchio(tc, 20.0) == 2 and _passa_sensore_cerchio(tc2, 20.0) == 0)
	# prova fisica: HitHeight 30 contro 8 → con 8 la pallina sul piano (z 25) passa sopra il volume
	_prova("Passo 5 Trigger (prova fisica): HitHeight 30 contro 8 → con 8 la pallina sul piano passa sopra il sensore",
		_passa_sensore(_sensore_tav({"hit_height": 30.0})) == 2 and _passa_sensore(_sensore_tav({"hit_height": 8.0})) == 0)


func _passa_sensore_cerchio(tav: Dictionary, offset: float) -> int:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return -1
	var pz: Dictionary = TraduciEditor.sensori(tav)[0]
	var c: Dictionary = pz["center"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]) - 100.0, float(c["y"]) + offset, 25.0),
		Vector3(300.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 400:
		f.avanza_ms(1)
	var n := 0
	for ev in f.eventi:
		if ev is Array and str(ev[1]) == "s" and (str(ev[0]) == "entra" or str(ev[0]) == "esce"):
			n += 1
	return n


# ================================================================================================================
# E12b – PASSO 5: HITTARGET (bersaglio)
func _bersaglio_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	var e := {"id": "t", "pos": Vector2(300, 400), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": false}
	e.merge(campi, true)
	t["bersagli"] = [e]
	return t


# E12c: le animazioni dei pezzi in VUPIICS sono per FOTOGRAMMA (Player::PrepareFrame, 60,02 fps), non per ms: anche i
# bersagli scendono a fotogrammi (HitTarget::UpdateAnimation(diff_time_msec)). Qui si avanza come il gioco e il banco.
const MS_FOTOGRAMMA := 1000.0 / 60.02
var _foto_avanzate := {}     # FisicaVPX → [prossimo fotogramma in ms, ms dell'ultimo anima_fotogramma]
func _avanza_fotogrammi(f: FisicaVPX, ms: int) -> void:
	var st: Array = _foto_avanzate.get(f, [0.0, 0])
	var prossimo: float = float(st[0])
	var anima_ms: int = int(st[1])
	var fatto := 0
	while fatto < ms:
		var al := int(ceil(prossimo)) - int(f.tempo_ms)
		if al < 1:
			al = 1
		var quanti := mini(ms - fatto, al)
		f.avanza_ms(quanti)
		fatto += quanti
		if float(f.tempo_ms) >= prossimo:
			while prossimo <= float(f.tempo_ms):
				prossimo += MS_FOTOGRAMMA
			var dt := int(f.tempo_ms) - anima_ms
			anima_ms = int(f.tempo_ms)
			if dt > 0 and f.mondo != null:
				f.mondo.anima_fotogramma(float(dt))
	_foto_avanzate[f] = [prossimo, anima_ms]


func _colpo_bersaglio(tav: Dictionary, ms := 120, y_off := 45.0, velocita_mm_s := 400.0) -> Dictionary:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return {"vel": Vector3.ZERO, "eventi": 0, "f": null, "b": null}
	var pz: Dictionary = TraduciEditor.bersagli(tav)[0]
	var c: Dictionary = pz["position"]
	var b: PallaVPX = f.nuova_pallina(Vector3(float(c["x"]), float(c["y"]) + y_off, 25.0),
		Vector3(0.0, -velocita_mm_s / VPU_VPT_MM_S, 0.0), f.raggio_pallina, f.massa_pallina)
	_avanza_fotogrammi(f, ms)
	var n := 0
	for ev in f.eventi:
		if ev is Array and str(ev[0]) == "colpito" and str(ev[1]) == "t":
			n += 1
	return {"vel": b.vel, "eventi": n, "f": f, "b": b}


func _passo5_bersaglio() -> void:
	var tav := _bersaglio_tav()
	var pz: Dictionary = TraduciEditor.bersagli(tav)[0]
	_prova("Passo 5 Bersaglio: predefiniti di VUPIICS (0,35/0,5/0,2/5°, soglia 2, DropSpeed 0,2, RaiseDelay 100, LegacyMode falso, HitEvent vero, Collidable, IsDropped falso, Visible vero, ScaleY/Z 32, Orientation 0)",
		_vicino(float(pz.get("elasticity", 0.0)), 0.35) and _vicino(float(pz.get("elasticity_falloff", 0.0)), 0.5)
		and _vicino(float(pz.get("friction", 0.0)), 0.2) and _vicino(float(pz.get("scatter", 0.0)), 5.0)
		and _vicino(float(pz.get("threshold", 0.0)), 2.0) and _vicino(float(pz.get("drop_speed", 0.0)), 0.2)
		and int(pz.get("raise_delay", 0)) == 100 and not bool(pz.get("legacy_mode", true))
		and bool(pz.get("hitEvent", false)) and bool(pz.get("collidable", false))
		and not bool(pz.get("is_dropped", true)) and bool(pz.get("visible", false))
		and _vicino(float(pz["size"]["y"]), 32.0) and _vicino(float(pz["size"]["z"]), 32.0)
		and _vicino(float(pz.get("rot_z", -1.0)), 0.0), str(pz))
	var campi := {"elasticity": 0.6, "elasticity_falloff": 0.25, "friction": 0.12, "scatter": 8.0, "threshold": 4.0,
		"drop_speed": 0.8, "raise_delay": 40, "legacy_mode": false, "hitEvent": false, "collidable": true,
		"is_dropped": false, "visible": true, "size_y": 50.0, "size_z": 40.0, "position_z": 12.0, "target_type": 2}
	var tav2 := _bersaglio_tav(campi)
	var pz2: Dictionary = TraduciEditor.bersagli(tav2)[0]
	var f2 := _fisica(tav2)
	var pb: PackedFloat32Array = f2.mondo.leggi_bersaglio_proprieta(0) if f2 != null and f2.mondo != null else PackedFloat32Array()
	_prova("Passo 5 Bersaglio: tutti i campi scritti nel pezzo arrivano al mondo C++ (leggi_bersaglio_proprieta: tipo 2, visibile, non abbattuto, DropSpeed 0,8, RaiseDelay 40, HitEvent falso)",
		pb.size() == 6 and int(roundf(pb[0])) == 2 and pb[1] > 0.5 and pb[2] < 0.5 and _vicino(pb[3], 0.8, 1e-4)
		and _vicino(pb[4], 40.0, 1e-3) and pb[5] < 0.5, str(pb))
	var cc2 := _cerca_collider(f2, {"tipo": 19, "elasticita": 0.6, "calo": 0.25, "attrito": 0.12, "scatter": 8.0, "soglia": 4.0})
	_prova("Passo 5 Bersaglio: nel mondo C++ i triangoli del bersaglio hanno 0,6/0,25/0,12/8° e soglia 4 (tipo HitTarget 19)",
		cc2.size() >= 1, str(f2.mondo.quanti()) if f2 != null and f2.mondo != null else "nessun mondo")
	# misura in gioco: DropSpeed 0,2 contro 0,8 → dopo 40 ms l'offset di caduta è diverso
	var b_a: Dictionary = _colpo_bersaglio(_bersaglio_tav({"abbattibile": true, "drop_speed": 0.2, "hitEvent": true, "threshold": 0.1}), 40)
	var b_b: Dictionary = _colpo_bersaglio(_bersaglio_tav({"abbattibile": true, "drop_speed": 0.8, "hitEvent": true, "threshold": 0.1}), 40)
	var o_a := float(b_a["f"].mondo.stato_bersaglio(0)[1]) if b_a["f"] != null and b_a["f"].mondo != null else 0.0
	var o_b := float(b_b["f"].mondo.stato_bersaglio(0)[1]) if b_b["f"] != null and b_b["f"].mondo != null else 0.0
	_prova("Passo 5 Bersaglio (prova fisica): DropSpeed 0,2 contro 0,8 → dopo 40 ms la caduta è a %.2f contro %.2f VPU" % [o_a, o_b],
		o_a < -0.5 and o_b < o_a - 2.0)
	# RaiseDelay: bersaglio abbattuto, lo script lo rialza → con 500 aspetta, con 0 sale subito
	var tr_d := _bersaglio_tav({"abbattibile": true, "is_dropped": true, "raise_delay": 0})
	var tr_l := _bersaglio_tav({"abbattibile": true, "is_dropped": true, "raise_delay": 500})
	_prova("Passo 5 Bersaglio (prova fisica): RaiseDelay 0 contro 500 → dopo 30 ms dal rialzo l'offset è %.2f contro %.2f VPU" % [
		_rialza_bersaglio(tr_d, 30), _rialza_bersaglio(tr_l, 30)],
		_rialza_bersaglio(tr_d, 30) > -51.0 and _ricalza_fermo(tr_l, 30))
	# E12c: la caduta del bersaglio avanza a FOTOGRAMMA (VUPIICS Player::PrepareFrame: HitTarget::UpdateAnimation), non
	# a ogni ms: senza anima_fotogramma il bersaglio colpito non scende; un fotogramma di 30 ms lo fa scendere di 0,5×30
	var tb_fr := _bersaglio_tav({"abbattibile": true, "drop_speed": 0.5, "hitEvent": true, "threshold": 0.1})
	var f_fr := _fisica(tb_fr)
	var c_fr: Dictionary = TraduciEditor.bersagli(tb_fr)[0]["position"]
	if f_fr != null and f_fr.mondo != null:
		f_fr.nuova_pallina(Vector3(float(c_fr["x"]), float(c_fr["y"]) + 45.0, 25.0),
			Vector3(0.0, -400.0 / VPU_VPT_MM_S, 0.0), f_fr.raggio_pallina, f_fr.massa_pallina)
		for i in 30:
			f_fr.avanza_ms(1)
		var off_senza := float(f_fr.mondo.stato_bersaglio(0)[1])
		f_fr.mondo.anima_fotogramma(30.0)
		var off_foto := float(f_fr.mondo.stato_bersaglio(0)[1])
		_prova("Passo 5 Bersaglio (E12c): la caduta avanza a fotogramma (senza anima_fotogramma l'offset resta %.2f; un fotogramma di 30 ms lo porta a %.2f VPU)" % [off_senza, off_foto],
			absf(off_senza) < 1.0e-4 and _vicino(off_foto, -15.0, 0.5))
	# HitEvent falso: nessun evento e nessun abbattimento; Threshold 100: la pallina a 400 mm/s (7,4 VPU/VPT) non lo abbatte
	var he := _colpo_bersaglio(_bersaglio_tav({"abbattibile": true, "hitEvent": false, "threshold": 0.1}), 60)
	var th := _colpo_bersaglio(_bersaglio_tav({"abbattibile": true, "hitEvent": true, "threshold": 100.0}), 60)
	var th_ok := _colpo_bersaglio(_bersaglio_tav({"abbattibile": true, "hitEvent": true, "threshold": 0.1}), 60)
	_prova("Passo 5 Bersaglio (prova fisica): HitEvent falso → nessun evento (%d); Threshold 100 → nessun evento (%d); Threshold 0,1 → colpito (%d)" % [
		he["eventi"], th["eventi"], th_ok["eventi"]],
		he["eventi"] == 0 and th["eventi"] == 0 and th_ok["eventi"] >= 1)
	# Collidable falso: collider spenti e pallina che passa
	var tcol := _bersaglio_tav({"collidable": false})
	var fcol := _fisica(tcol)
	var ccol := _cerca_collider(fcol, {"tipo": 19, "attivo": false})
	var pcol := _colpo_bersaglio(tcol)
	_prova("Passo 5 Bersaglio (prova negativa): Collidable falso → collider spenti (%d) e pallina che passa (vy %.2f)" % [ccol.size(), pcol["vel"].y],
		ccol.size() >= 1 and pcol["vel"].y < -1.0)
	# IsDropped: bersaglio giù → la pallina passa oltre (il motore salta i bersagli abbattuti)
	var tgiu := _bersaglio_tav({"is_dropped": true})
	_prova("Passo 5 Bersaglio (prova negativa): IsDropped vero → la pallina passa (vy %.2f) e il getter dice abbattuto" % _colpo_bersaglio(tgiu)["vel"].y,
		_colpo_bersaglio(tgiu)["vel"].y < -1.0)
	# Visible falso: il bersaglio non si anima e non cade (UpdateAnimation esce se non visibile)
	var tvis := _bersaglio_tav({"abbattibile": true, "visible": false, "threshold": 0.1})
	var fvis := _fisica(tvis)
	var off_vis := 0.0
	var f_colpo := _colpo_bersaglio(tvis, 80)
	if f_colpo["f"] != null and f_colpo["f"].mondo != null:
		off_vis = float(f_colpo["f"].mondo.stato_bersaglio(0)[1])
	_prova("Passo 5 Bersaglio (prova negativa): Visible falso → colpito ma non si abbassa (offset %.2f VPU, predefinito 0)" % off_vis,
		absf(off_vis) < 1e-3)
	# LegacyMode: cambia le forme con eventi (corpo contro piano davanti)
	var tleg := _bersaglio_tav({"abbattibile": true, "legacy_mode": true})
	var fleg := _fisica(tleg)
	var ev_leg := 0
	var ev_new := 0
	if fleg != null and fleg.mondo != null:
		for i in fleg.mondo.quanti():
			var r: PackedFloat32Array = fleg.mondo.leggi_collider(i)
			if r.size() >= 14 and int(roundf(r[7])) == 19 and r[5] > 0.5:
				ev_leg += 1
	if b_b["f"] != null and b_b["f"].mondo != null:
		for i in b_b["f"].mondo.quanti():
			var r: PackedFloat32Array = b_b["f"].mondo.leggi_collider(i)
			if r.size() >= 14 and int(roundf(r[7])) == 19 and r[5] > 0.5:
				ev_new += 1
	_prova("Passo 5 Bersaglio (prova negativa): LegacyMode vero contro falso → forme con eventi %d contro %d (corpo contro piano davanti)" % [ev_leg, ev_new],
		ev_leg > 0 and ev_new > 0 and ev_leg != ev_new)
	# Size Y/Z e Position_Z: il riquadro dei collider cambia
	var tb := _limiti_bersaglio(_bersaglio_tav({"size_y": 32.0, "size_z": 32.0, "position_z": 0.0}))
	var tb2 := _limiti_bersaglio(_bersaglio_tav({"size_y": 64.0, "size_z": 64.0, "position_z": 0.0}))
	var tpz := _limiti_bersaglio(_bersaglio_tav({"size_y": 32.0, "size_z": 32.0, "position_z": 12.0}))
	_prova("Passo 5 Bersaglio (prova negativa): ScaleY/Z 32→64 → riquadro Y %.1f→%.1f e Z %.1f→%.1f; Position_Z 0→12 → quota %.1f→%.1f" % [
		float(tb[1]) - float(tb[0]), float(tb2[1]) - float(tb2[0]), float(tb[5]) - float(tb[2]), float(tb2[5]) - float(tb2[2]),
		float(tb[2]), float(tpz[2])],
		(float(tb2[1]) - float(tb2[0])) > (float(tb[1]) - float(tb[0])) + 5.0
		and (float(tb2[5]) - float(tb2[2])) > (float(tb[5]) - float(tb[2])) + 5.0
		and float(tpz[2]) > float(tb[2]) + 11.0)
	# Orientation 0 contro 90°: il riquadro si scambia
	var to := _limiti_bersaglio(_bersaglio_tav({"dim": Vector2(24, 8), "angolo": 0.0}))
	var to90 := _limiti_bersaglio(_bersaglio_tav({"dim": Vector2(24, 8), "angolo": deg_to_rad(90.0)}))
	_prova("Passo 5 Bersaglio (prova negativa): Orientation 0 contro 90° → il riquadro cambia (X %.1f contro %.1f)",
		absf((float(to[3]) - float(to[2])) - (float(to90[3]) - float(to90[2]))) > 1.0, str(to) + " / " + str(to90))
	# TargetType: tutti i 9 tipi si costruiscono e danno forme diverse (il tipo decide la mesh)
	var conteggio := {}
	var tutti_ok := true
	for tt in range(1, 10):
		var ttav := _bersaglio_tav({"target_type": tt, "abbattibile": tt in [1, 2, 7]})
		var ft := _fisica(ttav)
		if ft == null or ft.mondo == null:
			tutti_ok = false
			continue
		conteggio[tt] = ft.mondo.quanti()
	var vals := {}
	for tt in conteggio:
		vals[int(conteggio[tt])] = true
	_prova("Passo 5 Bersaglio: tutti i 9 TargetType si costruiscono nel mondo C++ e danno mesh diverse (%s)" % str(conteggio),
		tutti_ok and conteggio.size() == 9 and vals.size() >= 5)
	# TargetType 1 (beveled) contro 2 (simple): il piano d'urto davanti è più avanti di 0,07×ScaleY (0,25 contro 0,18)
	var b1 := _y_piano_eventi(_bersaglio_tav({"target_type": 1, "abbattibile": true}))
	var b2l := _y_piano_eventi(_bersaglio_tav({"target_type": 2, "abbattibile": true}))
	_prova("Passo 5 Bersaglio (prova negativa): TargetType 1 (DropTargetBeveled) contro 2 (DropTargetSimple) → il piano d'urto davanti è a Y %.2f contro %.2f VPU" % [b1, b2l],
		absf(b1 - b2l) > 0.5)
	numeri["passo5_bersaglio"] = {"offset_drop_02": o_a, "offset_drop_08": o_b}


func _rialza_bersaglio(tav: Dictionary, ms: int) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var bz = f.bersaglio("t")
	_avanza_fotogrammi(f, 5)
	bz.imposta_giu(false)
	_avanza_fotogrammi(f, ms)
	return float(f.mondo.stato_bersaglio(0)[1])


func _ricalza_fermo(tav: Dictionary, ms: int) -> bool:
	return absf(_rialza_bersaglio(tav, ms) + 52.0) < 0.01


## [top, bottom, zlow, left, right, zhigh] di tutti i collider del bersaglio (tipo eHitTarget 19).
func _limiti_bersaglio(tav: Dictionary) -> Array:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var lo := [1.0e9, 1.0e9, 1.0e9]
	var hi := [-1.0e9, -1.0e9, -1.0e9]
	for i in f.mondo.quanti():
		var r: PackedFloat32Array = f.mondo.leggi_collider(i)
		if r.size() < 14 or int(roundf(r[7])) != 19:
			continue
		lo[0] = minf(lo[0], r[9]); hi[0] = maxf(hi[0], r[12])    # top / bottom = Y
		lo[1] = minf(lo[1], r[8]); hi[1] = maxf(hi[1], r[11])    # left / right = X
		lo[2] = minf(lo[2], r[10]); hi[2] = maxf(hi[2], r[13])   # zlow / zhigh
	return [lo[0], hi[0], lo[2], lo[1], hi[1], hi[2]]


## Y massima (fondo in gioco) dei collider del bersaglio che mandano l'evento: per un drop target è il piano d'urto davanti.
func _y_piano_eventi(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var mx := -1.0e9
	for i in f.mondo.quanti():
		var r: PackedFloat32Array = f.mondo.leggi_collider(i)
		if r.size() >= 14 and int(roundf(r[7])) == 19 and r[5] > 0.5:
			mx = maxf(mx, r[12])
	return mx


# ================================================================================================================
# E12b – PASSO 6: MATERIALI FISICI
func _materiali_tav() -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	t["materiali_vpx"] = [{"nome": "gomma", "elasticity": 0.9, "elasticity_falloff": 0.1, "friction": 0.4, "scatter_angle": 12.0}]
	t["muri"] = [{"id": "m_surf", "tipo": "metallo", "chiuso": true, "solido_iniziale": true,
		"punti": [Vector2(520, 200), Vector2(560, 200), Vector2(560, 500), Vector2(520, 500)],
		"elasticity": 0.2, "elasticity_falloff": 0.05, "friction": 0.1, "scatter": 2.0,
		"physics_material": "gomma", "overwrite_physics": false}]
	return t


func _passo6_materiali() -> void:
	var tav := _materiali_tav()
	var js := TraduciEditor.dati_motore(tav)
	var mat: Array = js.get("materiali", [])
	var m0: Dictionary = mat[0] if mat.size() > 0 else {}
	_prova("Passo 6 Materiali: desc[\"materiali_vpx\"] arriva a dati_motore[\"materiali\"] nella forma di VUPIICS (nome gomma, elasticità 0,9, calo 0,1, attrito 0,4, dispersione 12°)",
		mat.size() == 1 and str(m0.get("nome", "")) == "gomma" and _vicino(float(m0.get("elasticita", 0.0)), 0.9)
		and _vicino(float(m0.get("caduta_elasticita", 0.0)), 0.1) and _vicino(float(m0.get("attrito", 0.0)), 0.4)
		and _vicino(float(m0.get("dispersione_gradi", 0.0)), 12.0) and m0.has("colore") and m0.has("opacity"), str(mat))
	# Surface: overwrite falso + materiale «gomma» → le forme del muro hanno i valori del materiale
	var forme := _forms_di(js["urti_tutti"], "m_surf")
	var ok_m := not forme.is_empty()
	for u in forme:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.9, 1e-5) and _vicino(float(u.get("caduta_elasticita", -1.0)), 0.1, 1e-5)
				and _vicino(float(u.get("attrito", -1.0)), 0.4, 1e-5) and _vicino(float(u.get("dispersione_gradi", -1.0)), 12.0, 1e-4)):
			ok_m = false
	_prova("Passo 6 Materiali (Surface): overwrite_physics falso + materiale «gomma» → le forme d'urto prendono elasticità 0,9, calo 0,1, attrito 0,4, dispersione 12° (%d forme)" % forme.size(),
		ok_m and forme.size() >= 2)
	var f := _fisica(tav)
	var cc := _cerca_collider(f, {"elasticita": 0.9, "calo": 0.1, "attrito": 0.4, "scatter": 12.0})
	_prova("Passo 6 Materiali (Surface): nel mondo C++ c'è il collider del muro con i valori del materiale", cc.size() >= 1)
	# il pezzo conserva i propri valori (VUPIICS li tiene in m_d): il pezzo JSON ha ancora 0,2
	var pz: Dictionary = TraduciEditor.muri(tav)[0]
	_prova("Passo 6 Materiali: il pezzo JSON conserva i valori propri (elasticità 0,2) e il nome del materiale",
		_vicino(float(pz.get("elasticity", 0.0)), 0.2) and str(pz.get("physics_material", "")) == "gomma"
		and not bool(pz.get("overwrite_physics", true)), str(pz.get("elasticity", "")))
	# overwrite vero → valori del pezzo (0,2/0,05/0,1/2°)
	var tav_ow := _materiali_tav()
	tav_ow["muri"][0]["overwrite_physics"] = true
	var forme_ow := _forms_di(TraduciEditor.dati_motore(tav_ow)["urti_tutti"], "m_surf")
	var ok_ow := not forme_ow.is_empty()
	for u in forme_ow:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.2, 1e-5) and _vicino(float(u.get("attrito", -1.0)), 0.1, 1e-5)):
			ok_ow = false
	_prova("Passo 6 Materiali (prova negativa): overwrite_physics vero → valgono i valori del pezzo (0,2 / 0,05 / 0,1 / 2°)", ok_ow)
	# materiale inesistente o vuoto → dummy di VUPIICS (tutti 0)
	var tav_d := _materiali_tav()
	tav_d["muri"][0]["physics_material"] = ""
	var forme_d := _forms_di(TraduciEditor.dati_motore(tav_d)["urti_tutti"], "m_surf")
	var ok_d := not forme_d.is_empty()
	for u in forme_d:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.0, 1e-6) and _vicino(float(u.get("attrito", -1.0)), 0.0, 1e-6)
				and _vicino(float(u.get("dispersione_gradi", -1.0)), 0.0, 1e-6)):
			ok_d = false
	_prova("Passo 6 Materiali (prova negativa): overwrite falso con materiale vuoto o inesistente → tutti 0 (materiale dummy)", ok_d)
	# Rubber: la gomma col materiale
	var tav_g := _tavolo()
	tav_g["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	tav_g["materiali_vpx"] = tav["materiali_vpx"].duplicate(true)
	tav_g["muri"] = [{"id": "g_muro", "tipo": "gomma", "chiuso": true, "punti": [Vector2(520, 200), Vector2(550, 200), Vector2(550, 230), Vector2(520, 230)],
		"elasticity": 0.2, "friction": 0.1, "scatter": 1.0, "physics_material": "gomma", "overwrite_physics": false}]
	var forme_g := _forms_di(TraduciEditor.dati_motore(tav_g)["urti_tutti"], "g_muro")
	var ok_g := not forme_g.is_empty()
	for u in forme_g:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.9, 1e-5) and _vicino(float(u.get("attrito", -1.0)), 0.4, 1e-5)):
			ok_g = false
	_prova("Passo 6 Materiali (Rubber): overwrite falso + materiale «gomma» → le forme della gomma prendono 0,9 / 0,1 / 0,4 / 12° (%d forme)" % forme_g.size(), ok_g)
	# Ramp: materiale sulla rampa
	var tav_r := _tavolo()
	tav_r["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 1.0}
	tav_r["materiali_vpx"] = tav["materiali_vpx"].duplicate(true)
	tav_r["rampe"] = [{"id": "r_mat", "punti": [Vector3(300, 800, 0.0), Vector3(300, 200, 50.0)], "stile": "", "larghezza": 40.0,
		"elasticity": 0.2, "friction": 0.1, "scatter": 1.0, "physics_material": "gomma", "overwrite_physics": false}]
	var forme_r := _forms_di(TraduciEditor.dati_motore(tav_r)["urti_tutti"], "r_mat")
	var ok_r := not forme_r.is_empty()
	for u in forme_r:
		if not (_vicino(float(u.get("elasticita", -1.0)), 0.9, 1e-5) and _vicino(float(u.get("attrito", -1.0)), 0.4, 1e-5)):
			ok_r = false
	_prova("Passo 6 Materiali (Ramp): overwrite falso + materiale «gomma» → le forme della rampa prendono 0,9 / 0,1 / 0,4 / 12° (%d forme)" % forme_r.size(), ok_r)
	# Bersaglio: il materiale si applica alle forme generate in GDScript
	var tav_b := _bersaglio_tav({"physics_material": "gomma", "overwrite_physics": false})
	tav_b["materiali_vpx"] = tav["materiali_vpx"].duplicate(true)
	var fb := _fisica(tav_b)
	var ccb := _cerca_collider(fb, {"tipo": 19, "elasticita": 0.9, "calo": 0.1, "attrito": 0.4, "scatter": 12.0})
	_prova("Passo 6 Materiali (Bersaglio): overwrite falso + materiale «gomma» → i collider del bersaglio hanno 0,9 / 0,1 / 0,4 / 12°", ccb.size() >= 1)
	# lettura nel motore: CaricaVPX carica la tabella e i materiali sono cercabili per nome
	_prova("Passo 6 Materiali: CaricaVPX legge la tabella in f.materiali (gomma: elasticità 0,9, attrito 0,4, dispersione 12°)",
		f != null and f.materiali.has("gomma") and _vicino(float(f.materiali["gomma"].get("elasticita", 0.0)), 0.9)
		and _vicino(float(f.materiali["gomma"].get("attrito", 0.0)), 0.4)
		and _vicino(float(f.materiali["gomma"].get("dispersione_gradi", 0.0)), 12.0), str(f.materiali) if f != null else "")
	# prova fisica: muro con materiale «gomma» (0,9) contro un pezzo proprio 0,2 → rimbalzi diversi
	var tr_a := _materiali_tav()
	var tr_b := tr_a.duplicate(true)
	tr_b["muri"][0]["overwrite_physics"] = true
	var v_mat := _urto_muro_a(tr_a)
	var v_pez := _urto_muro_a(tr_b)
	_prova("Passo 6 Materiali (prova fisica): muro col materiale 0,9 contro i valori propri 0,2 → velocità dopo l'urto %.2f contro %.2f VPU/VPT" % [v_mat, v_pez],
		absf(v_mat) > absf(v_pez) + 0.3)
	numeri["passo6"] = {"rimbalzo_materiale": v_mat, "rimbalzo_pezzo": v_pez}


## Velocità lungo x dopo l'urto contro il lato sinistro del muro «m_surf» del tavolo dei materiali.
func _urto_muro_a(tav: Dictionary) -> float:
	var f := _fisica(tav)
	if f == null or f.mondo == null:
		return 0.0
	var b: PallaVPX = f.nuova_pallina(Vector3(400.0 * S, 350.0 * S, 25.0), Vector3(800.0 / VPU_VPT_MM_S, 0.0, 0.0), f.raggio_pallina, f.massa_pallina)
	for i in 300:
		f.avanza_ms(1)
		if b.vel.x < 0.0:
			return b.vel.x
	return 0.0


# ================================================================================================================
# E12b – PASSO 6: PANNELLO MATERIALI E COMANDO
func _passo6_pannello() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova materiali"})
	var r1 := p.esegui({"comando": "materiale_vpx", "azione": "nuovo", "nome": "gomma"})
	_prova("Passo 6 pannello: il comando materiale_vpx aggiunge un materiale (valori 0 come Material.h)",
		bool(r1.get("ok", false)) and (p.desc["materiali_vpx"] as Array).size() == 1
		and _vicino(float(p.desc["materiali_vpx"][0]["elasticity"]), 0.0) and _vicino(float(p.desc["materiali_vpx"][0]["friction"]), 0.0))
	var r2 := p.esegui({"comando": "materiale_vpx", "nome": "gomma", "campo": "elasticity", "valore": 0.9})
	var r3 := p.esegui({"comando": "materiale_vpx", "nome": "gomma", "campo": "scatter_angle", "valore": 12.0})
	var r4 := p.esegui({"comando": "materiale_vpx", "azione": "nuovo", "nome": "gomma"})
	var r5 := p.esegui({"comando": "materiale_vpx", "nome": "gomma", "campo": "colore", "valore": 1})
	_prova("Passo 6 pannello: materiale_vpx imposta i campi, rifiuta un nome doppio e un campo sconosciuto",
		bool(r2.get("ok", false)) and bool(r3.get("ok", false)) and not bool(r4.get("ok", true))
		and not bool(r5.get("ok", true)) and _vicino(float(p.desc["materiali_vpx"][0]["elasticity"]), 0.9)
		and _vicino(float(p.desc["materiali_vpx"][0]["scatter_angle"]), 12.0))
	var r6 := p.esegui({"comando": "materiale_vpx", "azione": "togli", "nome": "gomma"})
	var r7 := p.esegui({"comando": "materiale_vpx", "nome": "gomma", "campo": "elasticity", "valore": 0.5})
	_prova("Passo 6 pannello: materiale_vpx toglie il materiale (e con lui la tabella vuota), poi non lo trova più",
		bool(r6.get("ok", false)) and not p.desc.has("materiali_vpx") and not bool(r7.get("ok", true)))
	p.esegui({"comando": "annulla"})
	_prova("Passo 6 pannello: annulla riporta il materiale tolto", p.desc.has("materiali_vpx") and (p.desc["materiali_vpx"] as Array).size() == 1)
	# la sezione del pannello TAVOLO: chiusa all'inizio, aperta mostra i controlli
	p.esegui({"comando": "materiale_vpx", "azione": "nuovo", "nome": "gomma"})
	var ed = load("res://addons/themelooh_pinball_studio/editor/editor.gd").new()
	ed.progetto = p
	ed._pannello = VBoxContainer.new()
	ed._vpx_materiali_aperta = false
	ed._sezione_materiali_vpx()
	var chiusa: int = ed._pannello.get_child_count()
	ed._vpx_materiali_aperta = true
	ed._sezione_materiali_vpx()
	var aperta: int = ed._pannello.get_child_count()
	var numeri_mat := 0
	var testi: Array = []
	for n in ed._pannello.get_children():
		if n is Label:
			testi.append(str(n.text))
		if n is HBoxContainer:
			for c in n.get_children():
				if c is SpinBox:
					numeri_mat += 1
				if c is Label:
					testi.append(str(c.text))
	_prova("Passo 6 pannello TAVOLO: la sezione «Materiali fisici (VUPIICS)» è chiusa all'inizio e aperta mostra il materiale coi 4 numeri (%d controlli, %d numeri)" % [aperta, numeri_mat],
		chiusa == 3 and aperta > chiusa + 2 and numeri_mat == 4 and " | ".join(testi).contains("gomma"))
	ed.queue_free()


# ================================================================================================================
# E12c – PASSO 7: PLUNGER (molla di lancio)
func _molla_tav(campi: Dictionary = {}) -> Dictionary:
	var t := _tavolo()
	t["tavola_fisica_vpx"] = {"angle_tilt_min": 0.0, "angle_tilt_max": 0.0, "difficulty": 0.0}
	var l := {"pos": Vector2(550, 850), "corsia_x": 520.0}
	l.merge(campi, true)
	t["lancio"] = l
	return t


## Molla tirata (tasto premuto) per tira_ms e poi lasciata, con la pallina appoggiata sulla punta a riposo. Rende la
## velocità della pallina dopo dopo_ms e lo stato della molla nel mondo C++ (leggi_mobile_proprieta: 16 numeri).
func _prova_lancio(tav: Dictionary, tira_ms := 200, dopo_ms := 100) -> Dictionary:
	var f := _fisica(tav)
	if f == null or f.mondo == null or f.molle.is_empty():
		return {"f": f, "v": Vector3.ZERO, "m": PackedFloat32Array()}
	var ml = f.molle[0]
	var pz: Dictionary = TraduciEditor.lanciatore(tav)[0]
	var cx := float(pz["center"]["x"])
	var punta: float = ml.frame_end + ml.rest_pos * ml.frame_len
	var b: PallaVPX = f.nuova_pallina(Vector3(cx, punta - f.raggio_pallina, 25.0), Vector3.ZERO, f.raggio_pallina, f.massa_pallina)
	for i in 20:
		f.avanza_ms(1)
	ml.pull_back()
	for i in tira_ms:
		f.avanza_ms(1)
	var tirata: float = ml.pos
	ml.fire_script()
	for i in dopo_ms:
		f.avanza_ms(1)
	var mm := _mobili(f, 16)
	return {"f": f, "v": b.vel, "m": mm[0][1] if not mm.is_empty() else PackedFloat32Array(), "tirata": tirata, "b": b}


func _passo7_molla() -> void:
	numeri["passo7"] = {}
	_prova("Passo 7 Molla: predefiniti di VUPIICS (dati/predefiniti_vpx.json: Width 25, Height 20, Stroke 80, PullSpeed 5, ReleaseSpeed 80, MechStrength 85, ParkPosition 0,5/3, ScatterVelocity 0, MomentumXfer 1, MechPlunger e AutoPlunger falsi, Type moderno 1)",
		_vicino(P.MOLLA_WIDTH, 25.0) and _vicino(P.MOLLA_HEIGHT, 20.0) and _vicino(P.MOLLA_STROKE, 80.0)
		and _vicino(P.MOLLA_PULL_SPEED, 5.0) and _vicino(P.MOLLA_RELEASE_SPEED, 80.0)
		and _vicino(P.MOLLA_MECH_STRENGTH, 85.0) and _vicino(P.MOLLA_PARK_POSITION, 0.5 / 3.0)
		and _vicino(P.MOLLA_SCATTER_VELOCITY, 0.0) and _vicino(P.MOLLA_MOMENTUM_XFER, 1.0)
		and not P.MOLLA_MECH_PLUNGER and not P.MOLLA_AUTO_PLUNGER
		and int(P.MOLLA_TIPO) == 1 and int(P.MOLLA_TIPO_MODERN) == 1 and int(P.MOLLA_TIPO_FLAT) == 2
		and int(P.MOLLA_TIPO_CUSTOM) == 3 and _vicino(P.MOLLA_Z_ADJUST, 0.0) and P.MOLLA_VISIBLE)
	_prova("Passo 7 Molla: costanti del pistone di VUPIICS (hitplunger.cpp: altezza d'urto 50, massa 30, impulso 1,45)",
		_vicino(P.MOLLA_ALTEZZA_URTO, 50.0) and _vicino(P.MOLLA_MASSA, 30.0) and _vicino(P.MOLLA_IMPULSO, 1.45))
	# tavolo senza campi della molla: predefiniti di VUPIICS (larghezza ricavata dalla corsia, speed_fire da lancio_max)
	var tav := _molla_tav()
	var l0 := TraduciEditor.lancio_vpx(tav)
	var vel_editor := Parametri.f("lancio_max", 2300.0)
	_prova("Passo 7 Molla: senza campi nel tavolo valgono i predefiniti di VUPIICS (width dalla corsia %.2f VPU, height 20, stroke 80, park 1/6, speed_pull 5, mech 85, xfer 1, scatter 0, type 1) e speed_fire per lancio_max" % float(l0["width"]),
		_vicino(float(l0["width"]), 24.0 * S, 1e-3) and _vicino(float(l0["height"]), 20.0)
		and _vicino(float(l0["stroke"]), 80.0) and _vicino(float(l0["park_position"]), 0.5 / 3.0)
		and _vicino(float(l0["speed_pull"]), 5.0) and _vicino(float(l0["mech_strength"]), 85.0)
		and _vicino(float(l0["momentum_transfer"]), 1.0) and _vicino(float(l0["scatter_velocity"]), 0.0)
		and not bool(l0["auto_plunger"]) and not bool(l0["mech_plunger"]) and int(l0["type"]) == 1
		and _vicino(float(l0["z_adjust"]), 0.0) and bool(l0["visible"]) and str(l0["surface"]) == ""
		and float(l0["speed_fire"]) > 80.0
		and absf(TraduciEditor._velocita_molla_mm_s(float(l0["speed_fire"]), 80.0, 0.5 / 3.0) - vel_editor) < 1.0, str(l0))
	var pez0: Dictionary = TraduciEditor.lanciatore(tav)[0]
	_prova("Passo 7 Molla: il pezzo plunger ha tutti i campi di VUPIICS (center, width, height, stroke, park_position, speed_fire, speed_pull, mech_strength, momentum_transfer, scatter_velocity, auto_plunger, mech_plunger, type, z_adjust, visible, surface)",
		str(pez0.get("$type", "")) == "plunger" and pez0.has("center") and pez0.has("width") and pez0.has("height")
		and pez0.has("stroke") and pez0.has("park_position") and pez0.has("speed_fire") and pez0.has("speed_pull")
		and pez0.has("mech_strength") and pez0.has("momentum_transfer") and pez0.has("scatter_velocity")
		and pez0.has("auto_plunger") and pez0.has("mech_plunger") and pez0.has("type") and pez0.has("z_adjust")
		and pez0.has("visible") and pez0.has("surface"), str(pez0.keys()))
	# tutti i campi scritti nel tavolo: pezzo, elementi, mondo C++
	var campi := {"width": 30.0, "height": 24.0, "stroke": 120.0, "park_position": 0.25, "speed_fire": 150.0,
		"speed_pull": 8.0, "mech_strength": 120.0, "momentum_transfer": 0.5, "scatter_velocity": 12.0,
		"auto_plunger": true, "mech_plunger": true, "type": 3, "z_adjust": 5.0, "visible": false, "surface": "sup"}
	var tav2 := _molla_tav(campi)
	var l2 := TraduciEditor.lancio_vpx(tav2)
	var pez2: Dictionary = TraduciEditor.lanciatore(tav2)[0]
	var punta2 := (850.0 + 14.5) * S
	var y2 := punta2 + 120.0 * (1.0 - 0.25)
	_prova("Passo 7 Molla: tutti i campi scritti in tavolo[\"lancio\"] arrivano al pezzo plunger (e speed_fire scritta vince su lancio_max; Y dal riposo 0,25)",
		_vicino(float(l2["width"]), 30.0) and _vicino(float(pez2["width"]), 30.0) and _vicino(float(pez2["height"]), 24.0)
		and _vicino(float(pez2["stroke"]), 120.0) and _vicino(float(pez2["park_position"]), 0.25)
		and _vicino(float(pez2["speed_fire"]), 150.0) and _vicino(float(pez2["speed_pull"]), 8.0)
		and _vicino(float(pez2["mech_strength"]), 120.0) and _vicino(float(pez2["momentum_transfer"]), 0.5)
		and _vicino(float(pez2["scatter_velocity"]), 12.0) and bool(pez2["auto_plunger"]) and bool(pez2["mech_plunger"])
		and int(pez2["type"]) == 3 and _vicino(float(pez2["z_adjust"]), 5.0) and not bool(pez2["visible"])
		and str(pez2["surface"]) == "sup" and _vicino(float(pez2["center"]["y"]), y2, 1e-3), str(pez2))
	var js2 := TraduciEditor.dati_motore(tav2)
	var el_m: Dictionary = {}
	for e in js2["elementi"]:
		if str(e.get("nome", "")) == "molla":
			el_m = e.get("proprieta", {})
	_prova("Passo 7 Molla: elementi[].proprieta ha i campi del Plunger di VUPIICS (Width, Height, Stroke, ParkPosition, FireSpeed, PullSpeed, MechStrength, MomentumXfer, ScatterVelocity, AutoPlunger, MechPlunger, Type, ZAdjust, Visible, Surface)",
		_vicino(float(el_m.get("Width", 0.0)), 30.0) and _vicino(float(el_m.get("Height", 0.0)), 24.0)
		and _vicino(float(el_m.get("Stroke", 0.0)), 120.0) and _vicino(float(el_m.get("ParkPosition", 0.0)), 0.25)
		and _vicino(float(el_m.get("FireSpeed", 0.0)), 150.0) and _vicino(float(el_m.get("PullSpeed", 0.0)), 8.0)
		and _vicino(float(el_m.get("MechStrength", 0.0)), 120.0) and _vicino(float(el_m.get("MomentumXfer", 0.0)), 0.5)
		and _vicino(float(el_m.get("ScatterVelocity", 0.0)), 12.0) and bool(el_m.get("AutoPlunger", false))
		and bool(el_m.get("MechPlunger", false)) and int(el_m.get("Type", 0)) == 3
		and _vicino(float(el_m.get("ZAdjust", 0.0)), 5.0) and not bool(el_m.get("Visible", true))
		and str(el_m.get("Surface", "x")) == "sup", str(el_m))
	var fm2: Dictionary = (js2["fisica"]["molle"] as Array)[0] if (js2["fisica"]["molle"] as Array).size() > 0 else {}
	_prova("Passo 7 Molla: fisica.molle ha velocita_lancio 150, forza_meccanica 120, corsa 120, riposo 0,25, trasferimento 0,5, dispersione 12, automatica vera",
		_vicino(float(fm2.get("velocita_lancio", 0.0)), 150.0) and _vicino(float(fm2.get("forza_meccanica", 0.0)), 120.0)
		and _vicino(float(fm2.get("corsa", 0.0)), 120.0) and _vicino(float(fm2.get("riposo", 0.0)), 0.25)
		and _vicino(float(fm2.get("trasferimento", 0.0)), 0.5) and _vicino(float(fm2.get("dispersione_velocita", 0.0)), 12.0)
		and bool(fm2.get("automatica", false)), str(fm2))
	# il mondo C++: leggi_mobile_proprieta (16 numeri)
	var f2 := _fisica(tav2)
	var mm2 := _mobili(f2, 16)
	var p2: PackedFloat32Array = mm2[0][1] if not mm2.is_empty() else PackedFloat32Array()
	_prova("Passo 7 Molla: nel mondo C++ la molla ha i valori del tavolo (scatter 12, riposo 0,25, lancio 150, meccanica 120, xfer 0,5, automatica, meccanica, tiro 8, width 30, height 24, corsa 120, tipo 3, z_adjust 5, centro X/Y, quota 0)",
		p2.size() == 16 and _vicino(p2[0], 12.0) and _vicino(p2[1], 0.25) and _vicino(p2[2], 150.0)
		and _vicino(p2[3], 120.0) and _vicino(p2[4], 0.5) and p2[5] > 0.5 and p2[6] > 0.5 and _vicino(p2[7], 8.0)
		and _vicino(p2[8], 30.0) and _vicino(p2[9], 24.0) and _vicino(p2[10], 120.0) and int(roundf(p2[11])) == 3
		and _vicino(p2[12], 5.0) and _vicino(p2[13], 550.0 * S, 1e-3) and _vicino(p2[14], y2, 1e-3) and _vicino(p2[15], 0.0), str(p2))
	# prove fisiche negative: lancio a carica piena (la pallina appoggiata sulla punta, molla tirata e lasciata)
	var lb := _prova_lancio(_molla_tav({"speed_fire": 150.0}))
	var la := _prova_lancio(_molla_tav({"speed_fire": 300.0}))
	_prova("Passo 7 Molla (prova fisica): ReleaseSpeed 150 contro 300 → la pallina esce a vy %.2f contro %.2f VPU/VPT" % [float(lb["v"].y), float(la["v"].y)],
		float(lb["v"].y) < -1.0 and float(la["v"].y) < float(lb["v"].y) - 1.0)
	var lc := _prova_lancio(_molla_tav({"speed_fire": 150.0, "stroke": 120.0}))
	_prova("Passo 7 Molla (prova fisica): Stroke 80 contro 120 → corsa e velocità di lancio diverse (vy %.2f contro %.2f VPU/VPT)" % [float(lb["v"].y), float(lc["v"].y)],
		float(lc["v"].y) < float(lb["v"].y) - 1.0)
	var ld := _prova_lancio(_molla_tav({"speed_fire": 150.0, "park_position": 0.4}))
	_prova("Passo 7 Molla (prova fisica): ParkPosition 1/6 contro 0,4 → velocità di lancio diversa (vy %.2f contro %.2f VPU/VPT)" % [float(lb["v"].y), float(ld["v"].y)],
		absf(float(ld["v"].y) - float(lb["v"].y)) > 1.0)
	var le := _prova_lancio(_molla_tav({"speed_fire": 150.0, "momentum_transfer": 0.5}))
	_prova("Passo 7 Molla (prova fisica): MomentumXfer 1 contro 0,5 → la pallina esce a vy %.2f contro %.2f VPU/VPT" % [float(lb["v"].y), float(le["v"].y)],
		absf(float(le["v"].y)) < absf(float(lb["v"].y)) - 1.0 and float(le["v"].y) < -0.5)
	# AutoPlunger: tiro parziale (40 ms) poi rilascio: automatico = carica piena, manuale = dalla posizione tirata
	var lm := _prova_lancio(_molla_tav({"speed_fire": 150.0, "auto_plunger": false}), 40)
	var lu := _prova_lancio(_molla_tav({"speed_fire": 150.0, "auto_plunger": true}), 40)
	_prova("Passo 7 Molla (prova fisica): AutoPlunger acceso contro spento con tiro parziale → vy %.2f contro %.2f VPU/VPT" % [float(lu["v"].y), float(lm["v"].y)],
		float(lu["v"].y) < float(lm["v"].y) - 1.0)
	# ScatterVelocity: in VUPIICS (hitplunger.cpp 845-851) la dispersione si somma alla velocità di uscita (vel.y) ed è
	# pesata dalla difficoltà del tavolo; con difficoltà 0 non si applica
	var ts := _molla_tav({"speed_fire": 150.0, "scatter_velocity": 50.0})
	ts["tavola_fisica_vpx"]["difficulty"] = 0.5
	var ls := _prova_lancio(ts)
	var lz := _prova_lancio(_molla_tav({"speed_fire": 150.0, "scatter_velocity": 50.0}))
	_prova("Passo 7 Molla (prova fisica): ScatterVelocity 50 con difficoltà 0,5 → velocità di uscita vy %.3f (con difficoltà 0: %.3f, differenza %.3f)" % [
		float(ls["v"].y), float(lz["v"].y), float(ls["v"].y) - float(lz["v"].y)],
		absf(float(ls["v"].y) - float(lz["v"].y)) > 0.1)
	# PullSpeed: il tirare più veloce porta la molla a fondo corsa prima (dopo 25 ms la posizione è più indietro)
	var tl1 := _molla_tav({"speed_fire": 150.0, "speed_pull": 2.0})
	var tl2 := _molla_tav({"speed_fire": 150.0, "speed_pull": 10.0})
	var rl1 := _prova_lancio(tl1, 25, 0)
	var rl2 := _prova_lancio(tl2, 25, 0)
	_prova("Passo 7 Molla (prova fisica): PullSpeed 2 contro 10 → dopo 25 ms la punta è a %.2f contro %.2f VPU" % [float(rl1["tirata"]), float(rl2["tirata"])],
		float(rl1["tirata"]) < float(rl2["tirata"]) - 0.5)
	var lt := _prova_lancio(_molla_tav({"speed_fire": 150.0, "mech_strength": 200.0}))
	_prova("Passo 7 Molla: MechStrength arriva al mondo C++ (200 contro il predefinito 85)",
		lt["m"].size() == 16 and _vicino(lt["m"][3], 200.0) and _vicino(lb["m"][3], 85.0))
	numeri["passo7"] = {"vy_lancio_150": float(lb["v"].y), "vy_lancio_300": float(la["v"].y),
		"vy_corsa_120": float(lc["v"].y), "vy_xfer_05": float(le["v"].y),
		"vy_auto": float(lu["v"].y), "vy_manuale": float(lm["v"].y)}


func _passo7_pannello() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova molla"})
	var r1 := p.esegui({"comando": "lancio_vpx", "chiave": "stroke", "valore": 120.0})
	var r2 := p.esegui({"comando": "lancio_vpx", "chiave": "type", "valore": 2})
	var r3 := p.esegui({"comando": "lancio_vpx", "chiave": "auto_plunger", "valore": true})
	_prova("Passo 7 pannello: il comando lancio_vpx scrive solo il campo cambiato in tavolo[\"lancio\"] (e non tocca pos e corsia_x)",
		bool(r1.get("ok", false)) and bool(r2.get("ok", false)) and bool(r3.get("ok", false))
		and _vicino(float(p.desc["lancio"]["stroke"]), 120.0) and int(p.desc["lancio"]["type"]) == 2
		and bool(p.desc["lancio"]["auto_plunger"]) and p.desc["lancio"].has("pos") and p.desc["lancio"].has("corsia_x"),
		str(p.desc.get("lancio", {})))
	var r4 := p.esegui({"comando": "lancio_vpx", "chiave": "type", "valore": 9})
	var r5 := p.esegui({"comando": "lancio_vpx", "chiave": "colore", "valore": 1})
	var r6 := p.esegui({"comando": "lancio_vpx", "chiave": "stroke", "valore": -5.0})
	_prova("Passo 7 pannello: lancio_vpx rifiuta tipo fuori 1..3, campo sconosciuto e corsa non positiva",
		not bool(r4.get("ok", true)) and not bool(r5.get("ok", true)) and not bool(r6.get("ok", true)))
	var r7 := p.esegui({"comando": "lancio_vpx", "chiave": "stroke", "valore": null})
	_prova("Passo 7 pannello: lancio_vpx con null toglie il campo (torna il predefinito di VUPIICS)",
		bool(r7.get("ok", false)) and not (p.desc["lancio"] as Dictionary).has("stroke")
		and _vicino(float(TraduciEditor.lancio_vpx(p.desc)["stroke"]), 80.0))
	p.esegui({"comando": "annulla"})
	_prova("Passo 7 pannello: annulla riporta la corsa tolta", _vicino(float(p.desc["lancio"]["stroke"]), 120.0))
	# la sezione del pannello TAVOLO: chiusa all'inizio, aperta mostra i controlli
	var ed = load("res://addons/themelooh_pinball_studio/editor/editor.gd").new()
	ed.progetto = p
	ed._pannello = VBoxContainer.new()
	ed._vpx_molla_aperta = false
	ed._sezione_molla_vpx()
	var chiusa: int = ed._pannello.get_child_count()
	ed._vpx_molla_aperta = true
	ed._sezione_molla_vpx()
	var aperta: int = ed._pannello.get_child_count()
	var numeri_m := 0
	var testi: Array = []
	for n in ed._pannello.get_children():
		if n is Label:
			testi.append(str(n.text))
		if n is SpinBox:
			numeri_m += 1
	_prova("Passo 7 pannello TAVOLO: la sezione «Molla di lancio (VUPIICS)» è chiusa all'inizio e aperta mostra i campi (%d controlli, %d numeri)" % [aperta, numeri_m],
		chiusa == 3 and aperta > chiusa + 20 and numeri_m >= 9)
	var tutto := " | ".join(testi)
	_prova("Passo 7 pannello TAVOLO: mostra misure, spinta e ritorno, tipo, meccanica/automatica e la velocità di uscita",
		tutto.contains("Larghezza") and tutto.contains("Corsa") and tutto.contains("Velocità di rilascio")
		and tutto.contains("Velocità di ritorno") and tutto.contains("Forza della molla meccanica")
		and tutto.contains("Trasferimento d'impulso") and tutto.contains("Dispersione della velocità")
		and tutto.contains("Tipo di pistone") and tutto.contains("A carica piena la pallina esce a"))
	ed.queue_free()
