# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI F4a (17/12/2026): i muri disegnati in TPS diventano pezzi di VUPIICS e forme d'urto col codice originale.
## 1. muro chiuso quadrato 100×100 mm → 1 surface, 4 punti in VPU, forme e predefiniti fisici di VUPIICS;
## 2. muro aperto metallo a 2 punti → surface chiusa sottile (lamina ±1,5 mm) e la pallina a 3000 mm/s non lo passa;
## 3. scatola di 4 muri aperti legno 300×600 mm + gravità del tavolo (MotoreVPX.fisica_tavolo coi predefiniti):
##    pallina a 3 velocità (fino a 3000 mm/s) per 5 s in un mondo C++ (MotoreVPX), resta sempre dentro;
## 4. tratto fionda → forma d'urto fionda («slingshot»); gomma chiusa e gomma aperta → pezzo rubber;
## 5. i 5 tavoli benchmark: traduzione senza errori, conteggi di muri, pezzi e forme.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_traduci.tscn
extends Node

const S := 50.0 / 26.9875            # mm → VPU
const VS_PALLINA := 25.0             # raggio della pallina in VPU (13,5 mm)
const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		print("FALLITO  la classe nativa MotoreVPX non e' caricata")
		falliti += 1
	else:
		_prova_quadrato()
		_prova_lamina_metallo()
		_prova_scatola()
		_prova_fionda()
		_prova_gomma()
		_prova_pieno_passa_livello()
		_prova_benchmark()
		_prova_pezzi_campi()
		_prova_mondo_pezzi()
		_prova_pezzi_campi2()
		_prova_senso_unico()
		_prova_porte_vpx()
		_prova_elastici()
		_prova_mondo_pezzi2()
		_prova_benchmark_motore()
		_prova_rampa_campi()
		_prova_rampa_mondo()
		_prova_rampa_solida_bassa()
		await _prova_eventi_rampa()
		_prova_campi_nativi()
		_prova_script_campi()
		_prova_nastri()
		_prova_lancio_corsia()
		await _prova_partita_vpx()
		await _prova_giochi_vpx()
		await _prova_gravita()
	print("==== TRADUCI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _conta(forme: Array) -> Dictionary:
	var c := {}
	for f in forme:
		var t := str(f.get("tipo", ""))
		c[t] = int(c.get(t, 0)) + 1
	return c


func _testo_conta(c: Dictionary) -> String:
	var k: Array = c.keys()
	k.sort()
	var parti: Array = []
	for x in k:
		parti.append("%s %d" % [x, int(c[x])])
	return ", ".join(parti)


# ---------------------------------------------------------------- 1) quadrato chiuso
func _prova_quadrato() -> void:
	var tav := {"muri": [{"id": "quadrato", "tipo": "metallo", "chiuso": true,
		"punti": PackedVector2Array([Vector2(0, 0), Vector2(0, 100), Vector2(100, 100), Vector2(100, 0), Vector2(0, 0)])}]}
	var pezzi := TraduciEditor.muri(tav)
	_prova("quadrato: 1 pezzo VUPIICS surface", pezzi.size() == 1 and str(pezzi[0].get("$type", "")) == "surface",
		"pezzi %d" % pezzi.size())
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	var dp: Array = p.get("dragpoints", [])
	_prova("quadrato: 4 punti (chiusura ripetuta tolta)", dp.size() == 4, "punti %d" % dp.size())
	var attesi := [Vector2(0, 0), Vector2(0, 100), Vector2(100, 100), Vector2(100, 0)]
	var scarto := 0.0
	for i in mini(dp.size(), attesi.size()):
		var c: Dictionary = dp[i].get("center", {})
		scarto = maxf(scarto, absf(float(c.get("x", 0.0)) - attesi[i].x * S))
		scarto = maxf(scarto, absf(float(c.get("y", 0.0)) - attesi[i].y * S))
	_prova("quadrato: coordinate in VPU (mm × 50/26.9875, scarto %.6f)" % scarto, scarto < 1e-3)
	_prova("quadrato: punti non lisci, non fionda", dp.all(func(q): return not bool(q.get("smooth", true)) and not bool(q.get("slingshot", false))))
	var forme := TraduciEditor.forme(tav)
	var c := _conta(forme)
	print("  quadrato: %d forme: %s" % [forme.size(), _testo_conta(c)])
	_prova("quadrato: 4 linee d'urto", int(c.get("linea", 0)) == 4, _testo_conta(c))
	_prova("quadrato: almeno 1 poligono (faccia in alto)", int(c.get("poligono", 0)) >= 1, _testo_conta(c))
	var rif: Dictionary = {}
	for f in forme:
		if str(f.get("tipo", "")) == "linea":
			rif = f
			break
	_prova("quadrato: campi fisici = predefiniti VUPIICS (0.3 / 0.0 / 0.3 / 0°)",
		is_equal_approx(float(rif.get("elasticita", -1)), 0.3) and is_equal_approx(float(rif.get("caduta_elasticita", -1)), 0.0)
		and is_equal_approx(float(rif.get("attrito", -1)), 0.3) and is_equal_approx(float(rif.get("dispersione_gradi", -1)), 0.0),
		str(rif))
	# la soglia di VUPIICS (2) sta sul pezzo; senza eventi (hitEvent falso) VUPIICS non la copia nelle forme
	_prova("quadrato: pezzo con threshold 2 (predefinito), forme con soglia 0 e eventi spenti (hitEvent falso)",
		is_equal_approx(float(p.get("threshold", -1)), 2.0) and is_equal_approx(float(rif.get("soglia", -1)), 0.0) and not bool(rif.get("eventi", true)),
		"threshold pezzo %s, soglia forma %s, eventi %s" % [str(p.get("threshold", "")), str(rif.get("soglia", "")), str(rif.get("eventi", ""))])
	var box: Array = rif.get("box", [])
	_prova("quadrato: alto 50 VPU di predefinito (z 0..50)", box.size() == 6 and is_equal_approx(float(box[2]), 0.0) and is_equal_approx(float(box[5]), 50.0), str(box))


# ---------------------------------------------------------------- 2) lamina metallo aperta
func _prova_lamina_metallo() -> void:
	var tav := {"muri": [{"id": "lamina", "tipo": "metallo", "chiuso": false, "altezza": 25.0,
		"punti": PackedVector2Array([Vector2(100, 300), Vector2(300, 300)])}]}
	var pezzi := TraduciEditor.muri(tav)
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	var dp: Array = p.get("dragpoints", [])
	_prova("lamina: 1 surface chiusa con piu' di 4 punti (banda + punte arrotondate)", pezzi.size() == 1 and str(p.get("$type", "")) == "surface" and dp.size() > 4,
		"punti %d" % dp.size())
	# ogni punto sta entro ±1,5 mm dalla linea del muro (segmento y = 300 mm, x 100..300 mm)
	var lamina := 1.5
	var scarto := 0.0
	var minimo := 1e9
	var massimo := -1e9
	for q in dp:
		var c: Dictionary = q.get("center", {})
		var x := float(c.get("x", 0.0)) / S
		var y := float(c.get("y", 0.0)) / S
		var dx := clampf(x, 100.0, 300.0) - x
		var dy := 300.0 - y
		var d := sqrt(dx * dx + dy * dy)
		scarto = maxf(scarto, d - lamina)
		minimo = minf(minimo, y)
		massimo = maxf(massimo, y)
	print("  lamina: %d punti, y da %.3f a %.3f mm, scarto max dalla lamina %.4f mm" % [dp.size(), minimo, massimo, scarto])
	_prova("lamina: tutti i punti entro 1,5 mm dalla linea (scarto %.4f mm)" % scarto, scarto <= 0.01)
	_prova("lamina: spessore totale 3 mm (da 298,5 a 301,5 mm)", absf(minimo - 298.5) < 0.01 and absf(massimo - 301.5) < 0.01)
	var forme := TraduciEditor.forme(tav)
	var cf := _conta(forme)
	print("  lamina: %d forme: %s" % [forme.size(), _testo_conta(cf)])
	_prova("lamina: forme generate (linee in faccia)", int(cf.get("linea", 0)) >= 2, _testo_conta(cf))

	# la pallina a 3000 mm/s non attraversa la lamina: mondo C++ con gravita' del tavolo
	var mondo := _mondo(forme)
	_prova("lamina: mondo C++ costruito (%s)" % mondo.perche_gdscript, mondo.mondo != null)
	var line_y := 300.0 * S
	var vel := Vector3(0.0, 3000.0 * S / 100.0, 0.0)   # 3000 mm/s verso +y
	var b: PallaVPX = mondo.nuova_pallina(Vector3(200.0 * S, 100.0 * S, VS_PALLINA), vel)
	var max_y: float = b.pos.y
	var rimbalzato := false
	for t in 2000:
		mondo.avanza_ms(1)
		max_y = maxf(max_y, b.pos.y)
		if b.vel.y < 0.0:
			rimbalzato = true
	var oltre: bool = max_y > line_y - VS_PALLINA
	print("  lamina: pallina a 3000 mm/s per 2 s: y massima %.2f VPU (linea %.2f VPU, limite centro pallina %.2f), rimbalzata %s, fine y %.2f VPU" % [
		max_y, line_y, line_y - VS_PALLINA, str(rimbalzato), b.pos.y])
	_prova("lamina: la pallina a 3000 mm/s non attraversa la lamina (y massima %.2f < %.2f VPU)" % [max_y, line_y - VS_PALLINA], not oltre and rimbalzato)


# ---------------------------------------------------------------- 3) scatola di 4 muri aperti legno
static func _scatola() -> Dictionary:
	return {"centro_x": 250.0, "dimensioni": Vector2(600, 900), "muri": [
		{"id": "alto", "tipo": "legno", "chiuso": false, "altezza": 55.0, "punti": PackedVector2Array([Vector2(100, 100), Vector2(400, 100)])},
		{"id": "destra", "tipo": "legno", "chiuso": false, "altezza": 55.0, "punti": PackedVector2Array([Vector2(400, 100), Vector2(400, 700)])},
		{"id": "basso", "tipo": "legno", "chiuso": false, "altezza": 55.0, "punti": PackedVector2Array([Vector2(400, 700), Vector2(100, 700)])},
		{"id": "sinistra", "tipo": "legno", "chiuso": false, "altezza": 55.0, "punti": PackedVector2Array([Vector2(100, 700), Vector2(100, 100)])},
	]}


func _prova_scatola() -> void:
	var tav := _scatola()
	var pezzi := TraduciEditor.muri(tav)
	_prova("scatola: 4 muri → 4 surface", pezzi.size() == 4 and pezzi.all(func(p): return str(p.get("$type", "")) == "surface"),
		"pezzi %d" % pezzi.size())
	var forme := TraduciEditor.forme(tav)
	var cf := _conta(forme)
	print("  scatola: %d forme: %s" % [forme.size(), _testo_conta(cf)])
	# la faccia toccata e' la linea: il blocco di legno va verso l'esterno (80 mm), dentro il rettangolo resta vuoto
	var minx := 100.0 * S
	var maxx := 400.0 * S
	var miny := 100.0 * S
	var maxy := 700.0 * S
	# muri = linee interne del rettangolo: ogni forma di "linea" del muro alto sta a y = 100 mm (o 20 mm, lato esterno)
	var alto := TraduciEditor.forme({"centro_x": 250.0, "muri": [tav["muri"][0]]})
	var ys := {}
	for f in alto:
		if str(f.get("tipo", "")) == "linea":
			var pp: Array = f.get("p", [])
			if pp.size() == 4:
				ys[snappedf(float(pp[1]) / S, 0.01)] = true
	print("  scatola: muro alto, y delle linee (mm): %s" % str(ys.keys()))
	_prova("scatola: il muro alto ha la faccia interna sulla linea (y = 100 mm) e il blocco fuori (y = 20 mm)",
		ys.has(100.0) and ys.has(20.0), str(ys.keys()))
	var fis: Dictionary = MotoreVPX.fisica_tavolo({})
	print("  scatola: fisica del tavolo (predefiniti VUPIICS): pendenza %.3f°, gravita_forza %.4f, gravita %s" % [
		float(fis.get("pendenza_gradi", 0.0)), float(fis.get("gravita_forza", 0.0)), str(fis.get("gravita", []))])
	var velocita := [600.0, 1500.0, 3000.0]
	var direzioni := [Vector2(-1.0, 0.4), Vector2(0.8, -1.0), Vector2(0.3, 1.0)]
	for i in velocita.size():
		var mondo := _mondo(forme)
		if mondo.mondo == null:
			_prova("scatola %.0f mm/s: mondo C++ costruito (%s)" % [velocita[i], mondo.perche_gdscript], false)
			continue
		var v_mm: float = velocita[i]
		var dir: Vector2 = direzioni[i].normalized()
		var v := Vector3(dir.x * v_mm * S / 100.0, dir.y * v_mm * S / 100.0, 0.0)
		var b: PallaVPX = mondo.nuova_pallina(Vector3(250.0 * S, 400.0 * S, VS_PALLINA), v)
		var margine := 1e9
		var fuori := 0
		for t in 5000:
			mondo.avanza_ms(1)
			var m := minf(minf(b.pos.x - minx, maxx - b.pos.x), minf(b.pos.y - miny, maxy - b.pos.y))
			margine = minf(margine, m)
			if m <= 0.0 or is_nan(m):
				fuori += 1
		print("  scatola %.0f mm/s: margine minimo dalla parete %.3f VPU (%.2f mm), passi fuori %d, fine (%.1f, %.1f) VPU" % [
			v_mm, margine, margine / S, fuori, b.pos.x, b.pos.y])
		_prova("scatola %.0f mm/s: la pallina resta sempre dentro per 5 s (margine minimo %.2f VPU, passi fuori %d)" % [v_mm, margine, fuori],
			fuori == 0 and margine > VS_PALLINA - 1.0)


func _mondo(forme: Array) -> FisicaVPX:
	var fis: Dictionary = MotoreVPX.fisica_tavolo({})
	var info := {"fisica": fis, "urti_tutti": forme.duplicate(true),
		"tavolo": {"bordi": [-100000.0, -100000.0, 100000.0, 100000.0]}, "elementi": []}
	return CaricaVPX.da_info(info)["fisica"]


# ---------------------------------------------------------------- 4) tratto fionda e gomme
func _prova_fionda() -> void:
	# triangolo-fionda dell'editor: gomma chiusa con il lato lungo (3° punto → 1°) come tratto-fionda
	var tav := {"muri": [{"id": "fionda", "tipo": "gomma", "altezza": 25.0, "chiuso": true,
		"punti": PackedVector2Array([Vector2(100, 300), Vector2(150, 220), Vector2(200, 300), Vector2(100, 300)]),
		"fionde_tratti": [[Vector2(200, 300), Vector2(100, 300)]]}]}
	var pezzi := TraduciEditor.muri(tav)
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	_prova("fionda: la gomma con tratto-fionda diventa surface (solo la surface di VUPIICS e' fionda)",
		pezzi.size() == 1 and str(p.get("$type", "")) == "surface", str(p.get("$type", "")))
	var dp: Array = p.get("dragpoints", [])
	var quanti_f := 0
	for q in dp:
		if bool(q.get("slingshot", false)):
			quanti_f += 1
	_prova("fionda: 1 punto con slingshot = vero (il tratto che parte da lui)", quanti_f == 1, "punti fionda %d" % quanti_f)
	var forme := TraduciEditor.forme(tav)
	var cf := _conta(forme)
	print("  fionda: %d forme: %s" % [forme.size(), _testo_conta(cf)])
	var forma_f: Dictionary = {}
	for f in forme:
		if str(f.get("tipo", "")) == "fionda":
			forma_f = f
			break
	_prova("fionda: forma d'urto di tipo fionda (slingshot)", not forma_f.is_empty(), _testo_conta(cf))
	if not forma_f.is_empty():
		var pp: Array = forma_f.get("p", [])
		var ok_p := pp.size() == 4 and absf(float(pp[1]) / S - 300.0) < 0.01 and absf(float(pp[3]) / S - 300.0) < 0.01 \
			and ((absf(float(pp[0]) / S - 200.0) < 0.01 and absf(float(pp[2]) / S - 100.0) < 0.01) \
			or (absf(float(pp[0]) / S - 100.0) < 0.01 and absf(float(pp[2]) / S - 200.0) < 0.01))
		print("  fionda: tratto in VPU %s, ruolo %s, eventi %s, soglia %s" % [str(pp), str(forma_f.get("ruolo", "")),
			str(forma_f.get("eventi", "")), str(forma_f.get("soglia", ""))])
		_prova("fionda: il tratto e' quello disegnato fra (200,300) e (100,300) mm", ok_p, str(pp))
		_prova("fionda: la forma manda eventi (eventi = vero) e ha la soglia del pezzo (2)",
			bool(forma_f.get("eventi", false)) and is_equal_approx(float(forma_f.get("soglia", -1)), 2.0), str(forma_f))
	# F12 (19/12/2026): la conversione della forza fionda, MISURATA nel mondo C++: la pallina che colpisce il tratto
	# dal lato attivo a 500 mm/s esce a ≈ 0.3×500 (rimbalzo della surface, elasticità 0.3) + la forza del pezzo
	# convertita con importa_vpx al contrario (80 VPU/VPT → 647,7 mm/s; qui `forza_fionda` 680 mm/s → 83,98 VPU/VPT).
	var tav_m := {"muri": [{"id": "fionda", "tipo": "gomma", "altezza": 25.0, "chiuso": true,
		"punti": PackedVector2Array([Vector2(100, 300), Vector2(150, 220), Vector2(200, 300), Vector2(100, 300)]),
		"fionde_tratti": [[Vector2(200, 300), Vector2(100, 300)]], "forza_fionda": 680.0}]}
	var fm: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(tav_m))["fisica"]
	var bf: PallaVPX = fm.nuova_pallina(Vector3(150.0 * S, 340.0 * S, VS_PALLINA), Vector3(0.0, -500.0 * S / 100.0, 0.0))
	var uscita := 0.0
	for t in 400:
		fm.avanza_ms(1)
		if bf.vel.y > 0.0:
			uscita = bf.vel.y * VS_MM
			break
	print("  fionda (forza_fionda 680 mm/s): pallina a 500 mm/s → esce a %.1f mm/s (atteso ≈ 0.3×500 + 680 = 830)" % uscita)
	_prova("fionda: la conversione della forza è misurata nel mondo (uscita %.0f mm/s ≈ 0,3×500 + 680)" % uscita,
		uscita > 740.0 and uscita < 920.0)


func _prova_gomma() -> void:
	# gomma chiusa (anello ovale): pezzo rubber coi predefiniti di VUPIICS
	var anello := PackedVector2Array()
	for k in 8:
		var a := TAU * k / 8.0
		anello.append(Vector2(200, 400) + Vector2(cos(a) * 34.0, sin(a) * 12.0))
	anello.append(anello[0])
	var tav := {"muri": [{"id": "anello", "tipo": "gomma", "altezza": 25.0, "chiuso": true, "punti": anello}]}
	var pezzi := TraduciEditor.muri(tav)
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	var dp: Array = p.get("dragpoints", [])
	_prova("gomma chiusa: 1 pezzo rubber con 8 punti", pezzi.size() == 1 and str(p.get("$type", "")) == "rubber" and dp.size() == 8,
		"%s punti %d" % [str(p.get("$type", "")), dp.size()])
	_prova("gomma chiusa: predefiniti VUPIICS (0.8 / 0.3 / 0.6 / 5°, spessore 8, colpita a 25 VPU)",
		is_equal_approx(float(p.get("elasticity", -1)), 0.8) and is_equal_approx(float(p.get("elasticity_falloff", -1)), 0.3)
		and is_equal_approx(float(p.get("friction", -1)), 0.6) and is_equal_approx(float(p.get("scatter", -1)), 5.0)
		and int(p.get("thickness", 0)) == 8 and is_equal_approx(float(p.get("hit_height", -1)), 25.0), str(p))
	var forme := TraduciEditor.forme(tav)
	var cf := _conta(forme)
	print("  gomma chiusa: %d forme: %s" % [forme.size(), _testo_conta(cf)])
	_prova("gomma chiusa: forme del rubber (triangoli e spigoli)", int(cf.get("triangolo", 0)) > 0 and int(cf.get("filo", 0)) > 0, _testo_conta(cf))
	var triang: Dictionary = {}
	for f in forme:
		if str(f.get("tipo", "")) == "triangolo":
			triang = f
			break
	_prova("gomma chiusa: campi fisici della gomma nelle forme (0.8 / 0.3 / 0.6 / 5°)",
		is_equal_approx(float(triang.get("elasticita", -1)), 0.8) and is_equal_approx(float(triang.get("caduta_elasticita", -1)), 0.3)
		and is_equal_approx(float(triang.get("attrito", -1)), 0.6) and is_equal_approx(float(triang.get("dispersione_gradi", -1)), 5.0),
		str(triang))

	# gomma aperta: linea di 2 punti → anello sottile chiuso attorno alla linea
	var tav2 := {"muri": [{"id": "gomma_aperta", "tipo": "gomma", "altezza": 25.0, "chiuso": false,
		"punti": PackedVector2Array([Vector2(100, 500), Vector2(200, 500)])}]}
	var pezzi2 := TraduciEditor.muri(tav2)
	var p2: Dictionary = pezzi2[0] if pezzi2.size() > 0 else {}
	var dp2: Array = p2.get("dragpoints", [])
	_prova("gomma aperta: 1 pezzo rubber con anello chiuso di 4 punti attorno alla linea", pezzi2.size() == 1 and str(p2.get("$type", "")) == "rubber" and dp2.size() == 4,
		"%s punti %d" % [str(p2.get("$type", "")), dp2.size()])
	var forme2 := TraduciEditor.forme(tav2)
	var cf2 := _conta(forme2)
	print("  gomma aperta: %d forme: %s" % [forme2.size(), _testo_conta(cf2)])
	_prova("gomma aperta: forme generate dal rubber (triangoli)", int(cf2.get("triangolo", 0)) > 0, _testo_conta(cf2))
	# la pallina a 3000 mm/s rimbalza sulla gomma aperta (non la attraversa)
	var mondo := _mondo(forme2)
	var riga_y := 500.0 * S
	var b: PallaVPX = mondo.nuova_pallina(Vector3(150.0 * S, 300.0 * S, VS_PALLINA), Vector3(0.0, 3000.0 * S / 100.0, 0.0))
	var max_y := b.pos.y
	var rimbalzata := false
	for t in 2000:
		mondo.avanza_ms(1)
		max_y = maxf(max_y, b.pos.y)
		if b.vel.y < 0.0:
			rimbalzata = true
	print("  gomma aperta: pallina a 3000 mm/s per 2 s: y massima %.2f VPU (linea %.2f VPU), rimbalzata %s" % [max_y, riga_y, str(rimbalzata)])
	_prova("gomma aperta: la pallina a 3000 mm/s rimbalza e non attraversa la gomma (y massima %.2f < %.2f VPU)" % [max_y, riga_y - VS_PALLINA],
		rimbalzata and max_y < riga_y - VS_PALLINA)


# ---------------------------------------------------------------- regole accessorie
func _prova_pieno_passa_livello() -> void:
	# muro pieno (poligono di soli punti, senza ripetizione) → surface; passa_pallina → nessun pezzo ne' forma
	var tav := {"muri": [
		{"id": "pieno", "tipo": "metallo", "pieno": true,
			"punti": PackedVector2Array([Vector2(10, 10), Vector2(60, 10), Vector2(60, 60), Vector2(10, 60)])},
		{"id": "fantasma", "tipo": "metallo", "chiuso": false, "passa_pallina": true,
			"punti": PackedVector2Array([Vector2(0, 0), Vector2(100, 0)])},
	]}
	var pezzi := TraduciEditor.muri(tav)
	_prova("pieno: 1 surface (il muro passa_pallina non c'e')",
		pezzi.size() == 1 and str(pezzi[0].get("name", "")) == "pieno" and str(pezzi[0].get("$type", "")) == "surface",
		"pezzi %d" % pezzi.size())
	_prova("pieno: 4 punti", (pezzi[0].get("dragpoints", []) as Array).size() == 4 if pezzi.size() > 0 else false)
	_prova("passa_pallina: nessuna forma", TraduciEditor.forme({"muri": [tav["muri"][1]]}).is_empty())
	# fionda ricavata da controllo + fionda (tavolo senza fionde_tratti)
	var tav3 := {"muri": [{"id": "f2", "tipo": "metallo", "chiuso": true, "altezza": 25.0,
		"controllo": PackedVector2Array([Vector2(100, 300), Vector2(150, 220), Vector2(200, 300)]),
		"fionda": [false, false, true],
		"punti": PackedVector2Array([Vector2(100, 300), Vector2(150, 220), Vector2(200, 300), Vector2(100, 300)])}]}
	var f3 := TraduciEditor.forme(tav3)
	_prova("fionda da controllo+fionda (senza fionde_tratti): 1 forma fionda", int(_conta(f3).get("fionda", 0)) == 1, _testo_conta(_conta(f3)))
	# muro su un piano rialzato (livello 1, altezza 40 mm): quote in VPU dal piano
	var t2 := {"centro_x": 150.0, "livelli": {1: {"altezza": 40.0}}, "muri": [
		{"id": "bordo", "tipo": "metallo", "livello": 1, "altezza": 16.0,
			"punti": PackedVector2Array([Vector2(0, 0), Vector2(100, 0)])}]}
	var p2 := TraduciEditor.muri(t2)
	var q: Dictionary = p2[0] if p2.size() > 0 else {}
	var hb := float(q.get("height_bottom", -1.0))
	var ht := float(q.get("height_top", -1.0))
	print("  livello 1 (piano a 40 mm): height_bottom %.3f VPU, height_top %.3f VPU" % [hb, ht])
	_prova("livello 1 (piano a 40 mm): quote dal piano (bottom 40 mm, top 40+16 mm in VPU)",
		is_equal_approx(hb, 40.0 * S) and is_equal_approx(ht, 56.0 * S), "%.3f / %.3f" % [hb, ht])


# ---------------------------------------------------------------- 5) i 5 tavoli benchmark
func _prova_benchmark() -> void:
	var nomi := ["t1_semplice", "t2_medio", "t3_complesso", "t4_grafica", "t5_stress"]
	for nome in nomi:
		var percorso := "res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome
		var tav := FileTavolo.leggi(percorso)
		if tav.is_empty():
			_prova("benchmark %s: tavolo letto" % nome, false)
			continue
		var quanti_muri: int = (tav.get("muri", []) as Array).size()
		var pezzi := TraduciEditor.muri(tav)
		var buoni := true
		for p in pezzi:
			var t := str(p.get("$type", ""))
			if (t != "surface" and t != "rubber") or (p.get("dragpoints", []) as Array).size() < 2:
				buoni = false
		var forme := TraduciEditor.forme(tav)
		var cf := _conta(forme)
		print("  benchmark %s: muri %d, pezzi VUPIICS %d, forme %d (%s)" % [nome, quanti_muri, pezzi.size(), forme.size(), _testo_conta(cf)])
		_prova("benchmark %s: muri %d → pezzi VUPIICS %d, forme %d" % [nome, quanti_muri, pezzi.size(), forme.size()],
			pezzi.size() > 0 and buoni and forme.size() > 0)


# ================================================================================================================
# F4b-1 (18/12/2026): PALETTE, BUMPER, FIONDE (gruppo `fionde`) e MOLLA (da `lancio`) diventano pezzi di VUPIICS, e
# `TraduciEditor.dati_motore(tavolo)` costruisce i dati di una cottura per il motore VPX di TPS.
const MM := 26.9875 / 50.0            # 1 unità di VPX in mm (1 / S)
const VS_MM := 100.0 / S              # VPU/VPT → mm/s (1 VPU per 10 ms)


func _prova_pezzi_campi() -> void:
	var tav := {"paletta_angoli": Vector2(0.5, -0.5), "dimensioni": Vector2(600, 900),
		"palette": [
			{"id": "sx", "perno": Vector2(209, 1130), "verso": 1.0, "lunghezza": 84.0, "comando": "paletta_sx"},
			{"id": "dx", "perno": Vector2(425, 1130), "verso": -1.0, "lunghezza": 84.0, "comando": "paletta_dx"}],
		"bumper": [{"id": "bumper_1", "pos": Vector2(293, 260), "raggio": 25.0, "zona": "bumper"}],
		"fionde": [{"id": "fionda_sx", "punti": [Vector2(151, 905), Vector2(146, 1006), Vector2(203, 1038)]}],
		"lancio": {"pos": Vector2(608.5, 1200.0), "corsia_x": 586.0}}

	# --- paletta → flipper: campi del pezzo + predefiniti VUPIICS
	var pal := TraduciEditor.palette(tav)
	var p: Dictionary = pal[0] if pal.size() > 0 else {}
	_prova("paletta: 2 pezzi flipper", pal.size() == 2 and str(p.get("$type", "")) == "flipper", str(p.get("$type", "")))
	var c: Dictionary = p.get("center", {})
	_prova("paletta sx: perno in VPU (209, 1130 mm → %.2f, %.2f)" % [float(c.get("x", 0.0)), float(c.get("y", 0.0))],
		absf(float(c.get("x", 0.0)) - 209.0 * S) < 1e-3 and absf(float(c.get("y", 0.0)) - 1130.0 * S) < 1e-3)
	_prova("paletta sx: lunghezza = flipper_radius_max (84 mm → %.2f VPU), base_radius predefinito 21,5" % float(p.get("flipper_radius_max", 0.0)),
		absf(float(p.get("flipper_radius_max", 0.0)) - 84.0 * S) < 1e-3 and is_equal_approx(float(p.get("base_radius", 0.0)), 21.5)
		and is_equal_approx(float(p.get("end_radius", 0.0)), 13.0), str(p.get("base_radius", "")))
	# angoli: 0,5 rad di riposo e −0,5 di alzata (paletta sx, verso 1) → gradi VUPIICS = deg(rot) + 90
	var a_start := float(p.get("start_angle", 0.0))
	var a_end := float(p.get("end_angle", 0.0))
	_prova("paletta sx: angoli di VUPIICS (riposo %.3f°, alzata %.3f° = StartAngle 121 e EndAngle 70 del Flipper di VUPIICS)" % [a_start, a_end],
		absf(a_start - 121.0) < 1e-3 and absf(a_end - 70.0) < 1e-3)
	var q: Dictionary = pal[1] if pal.size() > 1 else {}
	var qs := float(q.get("start_angle", 0.0))
	var qe := float(q.get("end_angle", 0.0))
	# paletta dx (verso −1): un mezzo giro in più; la direzione della punta è la stessa di (0,1)·? → verso sinistra
	var dir_dx := Vector2(sin(deg_to_rad(qs)), -cos(deg_to_rad(qs)))
	var dir_attesa := Vector2(-sin(deg_to_rad(121.0)), -cos(deg_to_rad(121.0)))   # verso −1: punta a sinistra in giù
	print("  paletta dx: angoli %.3f° / %.3f°, direzione della punta a riposo %s (attesa %s)" % [qs, qe, str(dir_dx), str(dir_attesa)])
	_prova("paletta dx: angoli negativi come in VUPIICS (-121 / -70) e la punta a riposo va a sinistra in giù",
		absf(qs + 121.0) < 1e-3 and absf(qe + 70.0) < 1e-3 and dir_dx.dot(dir_attesa) > 0.999 and qe > qs)
	_prova("paletta: predefiniti VUPIICS (strength 2200, return 0,058, mass 1, ramp_up 3, torque_damping 0,75, angolo 6, 0,8/0,43/0,6, alto 50)",
		is_equal_approx(float(p.get("strength", 0.0)), 2200.0) and is_equal_approx(float(p.get("return", 0.0)), 0.058)
		and is_equal_approx(float(p.get("mass", 0.0)), 1.0) and is_equal_approx(float(p.get("ramp_up", -1.0)), 3.0)
		and is_equal_approx(float(p.get("torque_damping", 0.0)), 0.75) and is_equal_approx(float(p.get("torque_damping_angle", 0.0)), 6.0)
		and is_equal_approx(float(p.get("elasticity", 0.0)), 0.8) and is_equal_approx(float(p.get("elasticity_falloff", 0.0)), 0.43)
		and is_equal_approx(float(p.get("friction", 0.0)), 0.6) and is_equal_approx(float(p.get("height", 0.0)), 50.0))
	# se il pezzo porta già gli angoli di VUPIICS (importa_vpx.gd 642) si usano quelli
	var tav_imp := {"palette": [{"id": "dx", "perno": Vector2(0, 0), "verso": -1.0, "lunghezza": 60.0,
		"vpx_angoli": Vector2(200.0, 265.0)}]}
	var pi: Dictionary = TraduciEditor.palette(tav_imp)[0]
	_prova("paletta con vpx_angoli: gli angoli di VPX restano quelli (200 / 265)",
		is_equal_approx(float(pi.get("start_angle", 0.0)), 200.0) and is_equal_approx(float(pi.get("end_angle", 0.0)), 265.0))

	# --- bumper
	var bum := TraduciEditor.bumper(tav)
	var b: Dictionary = bum[0] if bum.size() > 0 else {}
	_prova("bumper: 1 pezzo bumper, centro e raggio in VPU",
		bum.size() == 1 and str(b.get("$type", "")) == "bumper"
		and absf(float(b["center"]["x"]) - 293.0 * S) < 1e-3 and absf(float(b.get("radius", 0.0)) - 25.0 * S) < 1e-3, str(b))
	print("  bumper: force %.3f VPU/VPT (= Force 15 di VUPIICS senza campo forza), threshold %.1f, height_scale %.1f" % [
		float(b.get("force", 0.0)), float(b.get("threshold", 0.0)), float(b.get("height_scale", 0.0))])
	_prova("bumper: predefiniti di VUPIICS (threshold 1, height_scale 90, scatter 0, Force 15 VPU/VPT) — forza %.2f" % float(b.get("force", 0.0)),
		is_equal_approx(float(b.get("threshold", 0.0)), 1.0) and is_equal_approx(float(b.get("height_scale", 0.0)), 90.0)
		and is_equal_approx(float(b.get("scatter", -1.0)), 0.0)
		and absf(float(b.get("force", 0.0)) - 15.0) < 1e-3)
	var b2: Dictionary = TraduciEditor.bumper({"bumper": [{"id": "b", "pos": Vector2(0, 0), "raggio": 26.0, "forza": 1000.0}]})[0]
	_prova("bumper con forza sua (1000 mm/s → %.3f VPU/VPT)" % float(b2.get("force", 0.0)),
		absf(float(b2.get("force", 0.0)) - 1000.0 * 0.01 / MM) < 1e-3)
	# F13: bumper ovale → VPX solo cerchio (resta il `raggio`), rimbalzo → VPX ha elasticità 0.3 fissa di HitObject;
	# soglia in fisica.bumper = Bumper::Threshold (1.0 di VUPIICS, Export2D.cpp 6158)
	var tav_ov := {"bumper": [{"id": "ov", "pos": Vector2(0, 0), "raggio": 30.0, "raggio_y": 18.0,
		"angolo_coll": 0.4, "rimbalzo": 0.6}]}
	var b_ov: Dictionary = TraduciEditor.bumper(tav_ov)[0]
	var f_ov: Array = TraduciEditor.forme(tav_ov)
	var r_ov: float = float((f_ov[0] as Dictionary).get("p", [0.0, 0.0, -1.0])[2]) if f_ov.size() > 0 else -1.0
	_prova("bumper ovale: VPX ha solo il cerchio → raggio = `raggio` (30 mm), raggio_y/angolo_coll non tradotti",
		absf(float(b_ov.get("radius", 0.0)) - 30.0 * S) < 1e-3 and f_ov.size() == 1
		and absf(r_ov - 30.0 * S) < 1e-3, str(b_ov))
	_prova("bumper: rimbalzo dell'editor NON tradotto (VPX Bumper = Force + elasticità 0.3 di HitObject)",
		is_equal_approx(float(f_ov[0].get("elasticita", -1.0)), 0.3), str(f_ov[0].get("elasticita", "")))
	var js_ov := TraduciEditor.dati_motore(tav_ov)
	var fb_ov: Dictionary = (js_ov["fisica"]["bumper"] as Array)[0]
	_prova("bumper: fisica/bumper.soglia = 1.0 (Bumper::Threshold di VUPIICS; prima era 0)",
		is_equal_approx(float(fb_ov.get("soglia", -1.0)), 1.0), str(fb_ov))

	# --- fionda (gruppo fionde): surface con slingshot sul lato che chiude (3° → 1° punto)
	var fio := TraduciEditor.fionde(tav)
	var fi: Dictionary = fio[0] if fio.size() > 0 else {}
	_prova("fionda: 1 pezzo surface coi 3 punti", fio.size() == 1 and str(fi.get("$type", "")) == "surface"
		and (fi.get("dragpoints", []) as Array).size() == 3, str(fi.get("$type", "")))
	var quanti_f := 0
	for d in fi.get("dragpoints", []):
		if bool(d.get("slingshot", false)):
			quanti_f += 1
	_prova("fionda: 1 solo dragpoint con slingshot (il lato attivo 1°→3°)", quanti_f == 1, "punti fionda %d" % quanti_f)
	_prova("fionda: slingshot_force predefinito di VUPIICS (80)", is_equal_approx(float(fi.get("slingshot_force", 0.0)), 80.0),
		str(fi.get("slingshot_force", "")))
	var fio2: Dictionary = TraduciEditor.fionde({"fionde": [{"id": "f", "forza": 680.0,
		"punti": [Vector2(0, 0), Vector2(0, 50), Vector2(50, 50)]}]})[0]
	_prova("fionda con forza misurata (680 mm/s → %.3f VPU/VPT, come importa_vpx 607 al contrario)" % float(fio2.get("slingshot_force", 0.0)),
		absf(float(fio2.get("slingshot_force", 0.0)) - 680.0 * S / 15.0) < 1e-3)

	# --- molla (da `lancio`): inverso di importa_vpx.gd 891-898
	var mol := TraduciEditor.lanciatore(tav)
	var m: Dictionary = mol[0] if mol.size() > 0 else {}
	var punta_attesa := (1200.0 + 14.5) * S
	var y_atteso := punta_attesa + 80.0 * (1.0 - 0.5 / 3.0)
	var w_attesa := (608.5 - 586.0 - 6.0) * S
	print("  molla: X %.2f, Y %.2f (punta a riposo %.2f VPU = %.1f mm), Width %.2f (%.1f mm), corsa %.0f" % [
		float(m["center"]["x"]) if m.has("center") else -1.0, float(m["center"]["y"]) if m.has("center") else -1.0,
		punta_attesa, punta_attesa / S, float(m.get("width", 0.0)), float(m.get("width", 0.0)) / S, float(m.get("stroke", 0.0))])
	_prova("molla: 1 pezzo plunger con X, Y, larghezza e corsa giusti",
		mol.size() == 1 and str(m.get("$type", "")) == "plunger"
		and absf(float(m["center"]["x"]) - 608.5 * S) < 1e-3 and absf(float(m["center"]["y"]) - y_atteso) < 1e-3
		and absf(float(m.get("width", 0.0)) - w_attesa) < 1e-3 and is_equal_approx(float(m.get("stroke", 0.0)), 80.0))
	# F4c: la speed_fire non è più il predefinito 80 (che lancia a 1036 mm/s, TOPPE F13): è quella che a carica piena dà
	# alla pallina la velocità di lancio dell'editor a carica piena (Parametri lancio_max; tavolo_fisico.gd 1848-1849)
	var vel_editor := Parametri.f("lancio_max", 2300.0)
	print("  molla: speed_fire %.3f = velocità di lancio dell'editor %.1f mm/s (con speed_fire 80 sarebbe %.1f mm/s)" % [
		float(m.get("speed_fire", 0.0)), vel_editor, TraduciEditor._velocita_molla_mm_s(80.0, 80.0, 0.5 / 3.0)])
	_prova("molla: predefiniti VUPIICS (park_position 1/6, mech_strength 85, momentum_xfer 1, scatter_velocity 0, height 20) e speed_fire per lancio_max (%.2f mm/s)" % vel_editor,
		is_equal_approx(float(m.get("park_position", 0.0)), 0.5 / 3.0) and float(m.get("speed_fire", 0.0)) > 80.0
		and absf(TraduciEditor._velocita_molla_mm_s(float(m.get("speed_fire", 0.0)), float(m.get("stroke", 0.0)),
			float(m.get("park_position", 0.0))) - vel_editor) < 1.0
		and is_equal_approx(float(m.get("mech_strength", 0.0)), 85.0) and is_equal_approx(float(m.get("momentum_transfer", 0.0)), 1.0)
		and is_equal_approx(float(m.get("scatter_velocity", -1.0)), 0.0) and is_equal_approx(float(m.get("height", 0.0)), 20.0))

	# --- dati motore: le sezioni che CaricaVPX legge da editor2d.json
	var js := TraduciEditor.dati_motore(tav)
	var fis: Dictionary = js.get("fisica", {})
	_prova("dati_motore: sezioni fisica (palette 2, bumper 1, molle 1, fionde 1) + gravità del tavolo",
		(fis.get("palette", []) as Array).size() == 2 and (fis.get("bumper", []) as Array).size() == 1
		and (fis.get("molle", []) as Array).size() == 1 and (fis.get("fionde", []) as Array).size() == 1
		and fis.has("gravita") and fis.has("pendenza_gradi"), str(fis.keys()))
	var fp: Dictionary = (fis.get("palette", []) as Array)[0] if (fis.get("palette", []) as Array).size() > 0 else {}
	_prova("dati_motore: fisica.palette con i campi della cottura (parte, centro, raggio_base, angolo_inizio, forza…)",
		str(fp.get("parte", "")) == "sx" and (fp.get("centro", []) as Array).size() == 2
		and is_equal_approx(float(fp.get("forza", 0.0)), 2200.0) and is_equal_approx(float(fp.get("raggio_punta", 0.0)), 13.0)
		and is_equal_approx(float(fp.get("salita_bobina", -1.0)), 3.0), str(fp))
	var fb: Dictionary = (fis.get("bumper", []) as Array)[0] if (fis.get("bumper", []) as Array).size() > 0 else {}
	var fm: Dictionary = (fis.get("molle", []) as Array)[0] if (fis.get("molle", []) as Array).size() > 0 else {}
	var ff: Dictionary = (fis.get("fionde", []) as Array)[0] if (fis.get("fionde", []) as Array).size() > 0 else {}
	_prova("dati_motore: fisica.bumper / fionde / molle con parte, forza, soglia, corsa, riposo",
		str(fb.get("parte", "")) == "bumper_1" and absf(float(fb.get("forza", 0.0)) - 15.0) < 1e-3
		and is_equal_approx(float(fb.get("soglia", 0.0)), 1.0)
		and str(ff.get("parte", "")) == "fionda_sx" and is_equal_approx(float(ff.get("forza", 0.0)), 80.0)
		and str(fm.get("parte", "")) == "molla" and is_equal_approx(float(fm.get("corsa", 0.0)), 80.0)
		and is_equal_approx(float(fm.get("riposo", 0.0)), 0.5 / 3.0), str(fm))
	# elementi: la molla con le proprietà di script (nomi di VPX: X, Y, Width, Stroke, ParkPosition, FireSpeed…)
	var els: Array = js.get("elementi", [])
	var em: Dictionary = {}
	for e_el in els:
		if e_el is Dictionary and str(e_el.get("tipo", "")) == "molla":
			em = e_el
	var pr: Dictionary = em.get("proprieta", {})
	# E12 (Passo 5): in elementi c'e' anche il bumper (proprieta' di VUPIICS: X, Y, Radius, Force, Threshold,
	# HeightScale, HasHitEvent…)
	var ebum: Dictionary = {}
	for e_el in els:
		if e_el is Dictionary and str(e_el.get("tipo", "")) == "bumper":
			ebum = e_el.get("proprieta", {})
	_prova("dati_motore: elementi con la molla (X, Y, Width, Stroke, ParkPosition, FireSpeed, MechStrength, MomentumXfer) e il bumper (Force 15, Threshold 1, HasHitEvent)",
		els.size() == 2 and str(em.get("tipo", "")) == "molla" and absf(float(pr.get("X", 0.0)) - 608.5 * S) < 1e-3
		and is_equal_approx(float(pr.get("Stroke", 0.0)), 80.0) and is_equal_approx(float(pr.get("ParkPosition", 0.0)), 0.5 / 3.0)
		and is_equal_approx(float(pr.get("FireSpeed", 0.0)), float(m.get("speed_fire", -1.0))) and is_equal_approx(float(pr.get("MechStrength", 0.0)), 85.0)
		and is_equal_approx(float(pr.get("MomentumXfer", 0.0)), 1.0) and absf(float(pr.get("Width", 0.0)) - w_attesa) < 1e-3
		and str(ebum.get("Name", "")) == "bumper_1" and is_equal_approx(float(ebum.get("Force", 0.0)), 15.0)
		and is_equal_approx(float(ebum.get("Threshold", 0.0)), 1.0) and bool(ebum.get("HasHitEvent", false)), str(pr) + " " + str(ebum))
	# urti_tutti: paletta 2, cerchio 1 (bumper), fionda 1, molla 1
	var cu := _conta(js.get("urti_tutti", []))
	print("  dati_motore: urti_tutti %d forme (%s)" % [(js.get("urti_tutti", []) as Array).size(), _testo_conta(cu)])
	_prova("dati_motore: urti_tutti con paletta 2, cerchio 1, fionda 1, molla 1",
		int(cu.get("paletta", 0)) == 2 and int(cu.get("cerchio", 0)) == 1 and int(cu.get("fionda", 0)) == 1
		and int(cu.get("molla", 0)) == 1, _testo_conta(cu))
	var bordi: Array = (js.get("tavolo", {}) as Dictionary).get("bordi", [])
	# E14 (20/12/2026): il fondo del tavolo è 100 mm sotto `dimensioni.y` (l'area dello scarico, vedi bordi_tavolo_vpx)
	_prova("dati_motore: bordi del tavolo in VPU (600 × 900 mm + 100 mm di scarico)",
		bordi.size() == 4 and absf(float(bordi[2]) - 600.0 * S) < 1e-3
		and absf(float(bordi[3]) - (900.0 + TraduciEditor.FONDO_SCARICO_MM) * S) < 1e-3, str(bordi))


# ---------------------------------------------------------------- mondo C++ dai dati di un tavolo minimo
## Scatola F4a (4 muri aperti di legno, 300×600 mm) + 2 palette + 1 bumper + la molla.
static func _tavolo_minimo() -> Dictionary:
	var t := _scatola()
	t["paletta_angoli"] = Vector2(0.5, -0.5)
	t["palette"] = [
		{"id": "sx", "perno": Vector2(220, 600), "verso": 1.0, "lunghezza": 84.0, "comando": "paletta_sx"},
		{"id": "dx", "perno": Vector2(280, 600), "verso": -1.0, "lunghezza": 84.0, "comando": "paletta_dx"}]
	t["bumper"] = [{"id": "bumper_1", "pos": Vector2(250, 250), "raggio": 25.0, "zona": "bumper"}]
	t["lancio"] = {"pos": Vector2(150, 550), "corsia_x": 120.0}
	return t


func _mondo_dati(tav: Dictionary) -> Dictionary:
	var js := TraduciEditor.dati_motore(tav)
	return CaricaVPX.da_info(js)


func _prova_mondo_pezzi() -> void:
	var tav := _tavolo_minimo()
	var r := _mondo_dati(tav)
	var f: FisicaVPX = r["fisica"]
	print("  tavolo minimo: mondo C++ %s, oggetti %d, palette %d, molle %d, saltati %s" % [
		str(f.mondo != null), int(r.get("oggetti", 0)), f.palette.size(), f.molle.size(), str(r.get("saltati", {}))])
	_prova("tavolo minimo: mondo C++ costruito (%s), 2 palette e 1 molla" % f.perche_gdscript,
		f.mondo != null and f.palette.size() == 2 and f.molle.size() == 1 and (r.get("saltati", {}) as Dictionary).is_empty())

	# ---- 1) paletta premuta: sale all'angolo di fine corsa (in quanti ms?)
	for i in f.palette.size():
		var pv: PalettaVPX = f.palette[i]
		var a_inizio := pv.angle_cur
		var a_fine := pv.angle_end
		pv.premi(true)
		var ms := -1
		for t in 800:
			f.avanza_ms(1)
			if absf(pv.angle_cur - a_fine) < 1e-3:
				ms = t + 1
				break
		print("  paletta %s: da %.3f° a %.3f° in %d ms (fine corsa %.3f°) — inerzia %.1f, forza %.1f" % [
			pv.parte, rad_to_deg(a_inizio), rad_to_deg(pv.angle_cur), ms, rad_to_deg(a_fine), pv.inertia, pv.strength])
		_prova("paletta %s: premuta sale all'angolo di fine corsa in un tempo da paletta (%d ms, 20…800)" % [pv.parte, ms],
			ms >= 20 and ms <= 800 and absf(pv.angle_cur - a_fine) < 1e-3)
		pv.premi(false)
		for t in 800:
			f.avanza_ms(1)
			if absf(pv.angle_cur - a_inizio) < 1e-2:
				break
		_prova("paletta %s: lasciata torna a riposo (%.3f° contro %.3f°)" % [pv.parte, rad_to_deg(pv.angle_cur), rad_to_deg(a_inizio)],
			absf(pv.angle_cur - a_inizio) < 0.05)

	# ---- 2) pallina ferma sulla paletta sinistra, premuta → parte verso l'alto
	var f2: FisicaVPX = _mondo_dati(tav)["fisica"]
	var pv2: PalettaVPX = f2.palette[0]
	var th := pv2.angle_start
	var dir := Vector2(sin(th), -cos(th))                 # asse della paletta (punta)
	var su := Vector2(dir.y, -dir.x)                      # la faccia che guarda in su (-y)
	var perno := Vector2(pv2.base.center.x, pv2.base.center.y)
	var lungo := pv2.flipper_radius
	var mezzo_spessore := lerpf(pv2.base.radius, pv2.end_radius, 0.6)
	var punto := perno + dir * (lungo * 0.6)
	var posto := punto + su * (mezzo_spessore + VS_PALLINA + 1.0)
	var b: PallaVPX = f2.nuova_pallina(Vector3(posto.x, posto.y, VS_PALLINA))
	for t in 400:
		f2.avanza_ms(1)
	var vel_ferma: float = b.vel.length() * VS_MM
	var y_prima := b.pos.y
	pv2.premi(true)
	var vel_su := 0.0
	for t in 300:
		f2.avanza_ms(1)
		if b.vel.y < 0.0:
			vel_su = maxf(vel_su, -b.vel.y * VS_MM)
	print("  pallina sulla paletta sx: ferma a %.2f mm/s (y %.2f VPU), dopo la pressione parte in su a %.1f mm/s, sale di %.2f mm" % [
		vel_ferma, y_prima, vel_su, (y_prima - b.pos.y) / S])
	_prova("pallina sulla paletta sx, premuta: parte verso l'alto (%.1f mm/s)" % vel_su, vel_su > 50.0 and b.pos.y < y_prima)

	# ---- 3) pallina fatta cadere sul bumper → evento «colpito» e velocità dopo > prima
	var f3: FisicaVPX = _mondo_dati(tav)["fisica"]
	var bc := Vector2(250.0 * S, 250.0 * S)
	var rb := 25.0 * S
	var b3: PallaVPX = f3.nuova_pallina(Vector3(bc.x, bc.y - rb - VS_PALLINA - 30.0, VS_PALLINA), Vector3(0.0, 250.0 * S / 100.0, 0.0))
	var colpito := false
	var vel_prima := 0.0
	var vel_dopo := 0.0
	var vel_corrente := b3.vel.length()
	for t in 600:
		f3.avanza_ms(1)
		var trovato := false
		for e in f3.eventi:
			if str(e[0]) == "colpito" and str(e[1]) == "bumper_1":
				trovato = true
		f3.eventi.clear()
		if trovato:
			colpito = true
		if colpito:
			vel_dopo = maxf(vel_dopo, b3.vel.length())
		else:
			vel_prima = maxf(vel_prima, b3.vel.length())
		vel_corrente = b3.vel.length()
	print("  bumper: colpito %s, velocità prima %.1f mm/s, dopo l'urto %.1f mm/s (forza del pezzo %.2f VPU/VPT = %.1f mm/s)" % [
		str(colpito), vel_prima * VS_MM, vel_dopo * VS_MM, 760.0 * 0.01 / MM, 760.0])
	_prova("bumper: la pallina che cade lo colpisce (evento) e la velocità dopo l'urto è maggiore (%.1f > %.1f mm/s)" % [
		vel_dopo * VS_MM, vel_prima * VS_MM], colpito and vel_dopo > vel_prima * 1.2 and vel_dopo > 100.0 * S / 100.0)

	# ---- 4) molla tirata e rilasciata → la pallina esce verso l'alto
	var f4: FisicaVPX = _mondo_dati(tav)["fisica"]
	var mo = f4.molle[0] if f4.molle.size() > 0 else null
	if mo == null:
		_prova("molla: la molla c'è nel mondo", false)
	else:
		var punta: float = mo.frame_end + mo.rest_pos * mo.frame_len
		var b4: PallaVPX = f4.nuova_pallina(Vector3((mo.x + mo.x2) * 0.5, punta - VS_PALLINA, VS_PALLINA))
		for t in 500:
			f4.avanza_ms(1)
		var y4 := b4.pos.y
		var vel_posa := b4.vel.length() * VS_MM
		mo.pull_back()
		for t in 500:
			f4.avanza_ms(1)
		var pos_tirata: float = mo.pos
		mo.fire_script()
		var vel_up := 0.0
		for t in 200:
			f4.avanza_ms(1)
			if b4.vel.y < 0.0:
				vel_up = maxf(vel_up, -b4.vel.y * VS_MM)
		print("  molla: pallina posata sulla punta a %.2f VPU (velocità %.2f mm/s), tirata da %.2f a %.2f VPU (corsa %.2f), rilasciata → pallina a %.1f mm/s verso l'alto, da y %.2f a %.2f VPU" % [
			y4, vel_posa, punta, pos_tirata, mo.frame_len, vel_up, y4, b4.pos.y])
		_prova("molla: tirata e rilasciata, la pallina esce verso l'alto (%.1f mm/s)" % vel_up, vel_up > 100.0 and b4.pos.y < y4 - 5.0)


# ---------------------------------------------------------------- i 5 tavoli benchmark col motore VPX
func _prova_benchmark_motore() -> void:
	var nomi := ["t1_semplice", "t2_medio", "t3_complesso", "t4_grafica", "t5_stress"]
	for nome in nomi:
		var tav := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome)
		if tav.is_empty():
			_prova("benchmark %s: tavolo letto" % nome, false)
			continue
		var js := TraduciEditor.dati_motore(tav)
		var cu := _conta(js.get("urti_tutti", []))
		var fis: Dictionary = js.get("fisica", {})
		var el: Array = js.get("elementi", [])
		print("  benchmark %s: dati_motore — palette %d, bumper %d, fionde %d, molle %d, elementi %d, urti %d (%s)" % [
			nome, (fis.get("palette", []) as Array).size(), (fis.get("bumper", []) as Array).size(),
			(fis.get("fionde", []) as Array).size(), (fis.get("molle", []) as Array).size(), el.size(),
			(js.get("urti_tutti", []) as Array).size(), _testo_conta(cu)])
		_prova("benchmark %s: dati_motore (palette 2, bumper %d, fionde 2, molle 1, urti %d)" % [
			nome, (tav.get("bumper", []) as Array).size(), (js.get("urti_tutti", []) as Array).size()],
			(fis.get("palette", []) as Array).size() == 2
			and (fis.get("bumper", []) as Array).size() == (tav.get("bumper", []) as Array).size()
			and (fis.get("fionde", []) as Array).size() == 2 and (fis.get("molle", []) as Array).size() == 1
			and int(cu.get("paletta", 0)) == 2 and int(cu.get("molla", 0)) == 1 and int(cu.get("fionda", 0)) == 2)
		var r := CaricaVPX.da_info(js)
		var f: FisicaVPX = r["fisica"]
		var lancio: Dictionary = tav.get("lancio", {})
		var lp: Vector2 = lancio.get("pos", Vector2.ZERO)
		var b: PallaVPX = f.nuova_pallina(Vector3(lp.x * S, lp.y * S, VS_PALLINA))
		var errore := ""
		for t in 3000:
			f.avanza_ms(1)
			if is_nan(b.pos.y) or is_nan(b.vel.y):
				errore = "valori non numerici al ms %d" % t
				break
		print("  benchmark %s: mondo C++ %s, oggetti %d, saltati %s; 3 s di simulazione: pallina in corsia (%.2f, %.2f) → (%.2f, %.2f) VPU, velocità %.1f mm/s" % [
			nome, str(f.mondo != null), int(r.get("oggetti", 0)), str(r.get("saltati", {})), lp.x * S, lp.y * S,
			b.pos.x, b.pos.y, b.vel.length() * VS_MM])
		_prova("benchmark %s: mondo C++ e 3 s di simulazione senza errori (%s, oggetti %d)" % [nome, f.perche_gdscript, int(r.get("oggetti", 0))],
			f.mondo != null and errore == "" and (r.get("saltati", {}) as Dictionary).is_empty())


# ================================================================================================================
# F4b-2 (19/12/2026): BUCHE e KICKBACK (kicker), SPINNER, CANCELLI / PORTE / MURI A SENSO UNICO (gate), BERSAGLI
# (hittarget) e SENSORI (trigger) diventano pezzi di VUPIICS.
func _tavolo_pezzi2() -> Dictionary:
	var t := _scatola()
	t["buche"] = [{"id": "buca_1", "pos": Vector2(250, 300), "raggio": 14.0, "tipo": "tiene", "tempo": 1.0,
		"uscita_dir": Vector2(0, -1), "uscita_vel": 650.0, "uscita": Vector2(250, 300)}]
	t["kickback"] = [{"id": "kick_1", "pos": Vector2(120, 600), "dim": Vector2(40, 12)}]
	t["spinner"] = [{"id": "spinner_1", "pos": Vector2(250, 400), "angolo": 0.5, "larghezza": 40.0}]
	t["cancelli"] = [{"id": "canc_1", "pos": Vector2(250, 500), "angolo": 0.0, "larghezza": 46.0}]
	t["muri"] = (t["muri"] as Array) + [{"id": "muro_su", "tipo": "metallo", "senso_unico": true, "altezza": 25.0,
		"punti": PackedVector2Array([Vector2(100, 300), Vector2(400, 300)])}]
	t["porte"] = [
		{"id": "porta_1", "punti": PackedVector2Array([Vector2(150, 650), Vector2(350, 650)]), "aperta": true},
		{"id": "barra_1", "stile": "barra", "punti": PackedVector2Array([Vector2(200, 200), Vector2(300, 200)]), "aperta": false}]
	t["bersagli"] = [
		{"id": "bers_1", "pos": Vector2(200, 550), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": false},
		{"id": "bers_2", "pos": Vector2(300, 550), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true}]
	t["sensori"] = [{"id": "sens_1", "pos": Vector2(250, 200), "dim": Vector2(42, 8), "dir": Vector2(0, 1)}]
	return t


func _prova_pezzi_campi2() -> void:
	var tav := _tavolo_pezzi2()

	# --- buche e kickback → kicker
	var bk := TraduciEditor.buche(tav)
	var k: Dictionary = bk[0] if bk.size() > 0 else {}
	_prova("buca: 1 pezzo kicker col centro in VPU, raggio 14 mm e cerchio d'urto 0,6× (kicker.cpp 100)",
		bk.size() == 1 and str(k.get("$type", "")) == "kicker"
		and absf(float(k["center"]["x"]) - 250.0 * S) < 1e-3
		and absf(float(k.get("radius", 0.0)) - 14.0 * S) < 1e-3
		and absf(float(k.get("radius_urto", 0.0)) - 14.0 * S * 0.6) < 1e-3, str(k))
	_prova("buca: predefiniti VUPIICS (hit_height 35, hit_accuracy 0,5, legacy, non fall_through, enabled) e orientamento dal verso d'uscita",
		is_equal_approx(float(k.get("hit_height", 0.0)), 35.0) and is_equal_approx(float(k.get("hit_accuracy", 0.0)), 0.5)
		and bool(k.get("legacy_mode", false)) and not bool(k.get("fall_through", true)) and bool(k.get("enabled", false))
		and absf(float(k.get("orientation", 99.0))) < 1e-3, str(k.get("orientation", "")))
	var bsc: Dictionary = TraduciEditor.buche({"buche": [{"id": "drain", "pos": Vector2(0, 0), "raggio": 16.0,
		"tipo": "scarico"}]})[0]
	_prova("buca «scarico» (drain): fall_through vero e cerchio d'urto 0,75× (kicker.cpp 100)",
		bool(bsc.get("fall_through", false)) and absf(float(bsc.get("radius_urto", 0.0)) - 16.0 * S * 0.75) < 1e-3)
	var kb := TraduciEditor.kickback(tav)
	var kk: Dictionary = kb[0] if kb.size() > 0 else {}
	_prova("kickback: 1 kicker col raggio dal rettangolo (40×12 mm → 20 mm) e la bocca in su (orientation 0)",
		kb.size() == 1 and str(kk.get("$type", "")) == "kicker" and absf(float(kk.get("radius", 0.0)) - 20.0 * S) < 1e-3
		and absf(float(kk.get("orientation", 99.0))) < 1e-3, str(kk.get("radius", "")))

	# --- spinner
	var sp := TraduciEditor.spinner(tav)
	var s1: Dictionary = sp[0] if sp.size() > 0 else {}
	_prova("spinner: 1 pezzo spinner (larghezza 40 mm → 74,11 VPU, rotazione deg(0,5) = 28,648°)",
		sp.size() == 1 and str(s1.get("$type", "")) == "spinner"
		and absf(float(s1.get("length", 0.0)) - 40.0 * S) < 1e-3
		and absf(float(s1.get("rotation", 0.0)) - rad_to_deg(0.5)) < 1e-3, str(s1.get("rotation", "")))
	_prova("spinner: predefiniti VUPIICS (height 60, damping 0,9879, elasticity 0,3, angle_min/max 0, staffe)",
		is_equal_approx(float(s1.get("height", 0.0)), 60.0) and is_equal_approx(float(s1.get("damping", 0.0)), 0.9879)
		and is_equal_approx(float(s1.get("elasticity", 0.0)), 0.3)
		and is_equal_approx(float(s1.get("angle_min", -1.0)), 0.0) and is_equal_approx(float(s1.get("angle_max", -1.0)), 0.0)
		and bool(s1.get("show_bracket", false)))

	# --- cancelli / muri a senso unico / porte → gate; porta → surface spegnibile
	var ga := TraduciEditor.cancelli(tav)
	var gc: Dictionary = ga[0] if ga.size() > 0 else {}
	# E12 (difetto 1): angle_min/angle_max nel pezzo JSON sono RADIANTI (0 e π/2 = 1,5707963705062866), come in VUPIICS
	_prova("cancello: gate a senso unico lungo 46 mm, angolo 0, predefiniti VUPIICS (h 50, 0…π/2 rad, damping 0,985, gravità 0,25, 0,3 / 0,02, tipo 1)",
		str(gc.get("$type", "")) == "gate" and not bool(gc.get("two_way", true))
		and absf(float(gc.get("length", 0.0)) - 46.0 * S) < 1e-3
		and is_equal_approx(float(gc.get("height", 0.0)), 50.0) and is_equal_approx(float(gc.get("angle_min", -1.0)), 0.0)
		and absf(float(gc.get("angle_max", 0.0)) - 1.5707963705062866) < 1e-6
		and is_equal_approx(float(gc.get("damping", 0.0)), 0.985) and is_equal_approx(float(gc.get("gravity_factor", 0.0)), 0.25)
		and is_equal_approx(float(gc.get("elasticity", 0.0)), 0.3) and is_equal_approx(float(gc.get("friction", 0.0)), 0.02)
		and int(gc.get("type", 0)) == 1, str(gc))
	var gs: Dictionary = {}
	var gb: Dictionary = {}
	for p in ga:
		if str(p.get("name", "")) == "muro_su#0":
			gs = p
		if str(p.get("name", "")) == "barra_1":
			gb = p
	_prova("muro `senso_unico`: 1 gate lungo 300 mm (nome muro_su#0), a senso unico",
		not gs.is_empty() and not bool(gs.get("two_way", true)) and absf(float(gs.get("length", 0.0)) - 300.0 * S) < 1e-3, str(gs))
	_prova("porta a barra: NON è un Gate (in VPX il Gate non è un muro che ferma la pallina)", gb.is_empty(), str(gb))
	var ps := TraduciEditor.porte_surface(tav)
	var p1: Dictionary = {}
	var p2: Dictionary = {}
	for p in ps:
		if str(p.get("name", "")) == "porta_1":
			p1 = p
		if str(p.get("name", "")) == "barra_1":
			p2 = p
	_prova("porta «porta»: surface col `collidable` = not `aperta` (aperta → spenta)",
		not p1.is_empty() and str(p1.get("$type", "")) == "surface" and not bool(p1.get("collidable", true)), str(p1.get("collidable", "")))
	_prova("porta a barra: surface (muro) con `collidable` = not `aperta` (chiusa → accesa), larga 100 mm",
		not p2.is_empty() and str(p2.get("$type", "")) == "surface" and bool(p2.get("collidable", false))
		and (p2.get("dragpoints", []) as Array).size() > 4, str(p2.get("collidable", "")))

	# --- bersagli → hittarget
	var bz := TraduciEditor.bersagli(tav)
	var b1: Dictionary = bz[0] if bz.size() > 0 else {}
	var b2: Dictionary = bz[1] if bz.size() > 1 else {}
	_prova("bersaglio fisso: HitTargetRectangle (4), larghezza 24 mm → 44,47 VPU, ScaleY/Z 32 di predefinito",
		str(b1.get("$type", "")) == "hittarget" and int(b1.get("target_type", 1)) == 4
		and absf(float(b1["size"]["x"]) - 24.0 * S) < 1e-3 and is_equal_approx(float(b1["size"]["y"]), 32.0)
		and is_equal_approx(float(b1["size"]["z"]), 32.0), str(b1.get("size", "")))
	_prova("bersaglio: orientation = angolo (0°), l'inverso esatto di importa_vpx.gd 681; la faccia di VPX (piano d'urto a +y) guarda dove la disegna l'editor",
		absf(float(b1.get("rot_z", 99.0))) < 1e-3 and absf(float(b1["position"]["x"]) - 200.0 * S) < 1e-3
		and absf(float(b1["position"]["y"]) - 550.0 * S) < 1e-3, str(b1.get("rot_z", "")))
	_prova("bersaglio abbattibile: DropTargetSimple (2)", int(b2.get("target_type", 0)) == 2, str(b2.get("target_type", "")))
	_prova("bersaglio: predefiniti VUPIICS (0,35 / 0,5 / 0,2 / 5°, soglia 2, drop_speed 0,2, raise_delay 100, hit_event)",
		is_equal_approx(float(b1.get("elasticity", 0.0)), 0.35) and is_equal_approx(float(b1.get("elasticity_falloff", 0.0)), 0.5)
		and is_equal_approx(float(b1.get("friction", 0.0)), 0.2) and is_equal_approx(float(b1.get("scatter", 0.0)), 5.0)
		and is_equal_approx(float(b1.get("threshold", 0.0)), 2.0) and is_equal_approx(float(b1.get("drop_speed", 0.0)), 0.2)
		and int(b1.get("raise_delay", 0)) == 100 and bool(b1.get("hitEvent", false)), str(b1.get("elasticity", "")))
	var bz_rim: Dictionary = TraduciEditor.bersagli({"bersagli": [{"id": "b", "pos": Vector2(0, 0), "angolo": 0.0, "dim": Vector2(20, 8),
		"abbattibile": false, "rimbalzo": 0.6}]})[0]
	_prova("bersaglio con `rimbalzo` dell'editor: diventa l'elasticità del pezzo (0,6)",
		is_equal_approx(float(bz_rim.get("elasticity", 0.0)), 0.6), str(bz_rim.get("elasticity", "")))

	# --- sensori → trigger
	var sn := TraduciEditor.sensori(tav)
	var sn1: Dictionary = sn[0] if sn.size() > 0 else {}
	_prova("sensore: 1 trigger a filo (TriggerWireA = 1) col rettangolo di 4 punti in VPU, hit_height 50",
		sn.size() == 1 and str(sn1.get("$type", "")) == "trigger" and int(sn1.get("shape", 0)) == 1
		and (sn1.get("dragpoints", []) as Array).size() == 4 and is_equal_approx(float(sn1.get("hit_height", 0.0)), 50.0)
		and absf(float(sn1["center"]["x"]) - 250.0 * S) < 1e-3, str(sn1.get("shape", "")))

	# --- dati motore: forme ed elementi di ogni tipo
	var js := TraduciEditor.dati_motore(tav)
	var cu := _conta(js.get("urti_tutti", []))
	print("  pezzi 2: urti_tutti %d forme (%s)" % [(js.get("urti_tutti", []) as Array).size(), _testo_conta(cu)])
	_prova("dati_motore: forme di ogni tipo (spinner 1 + 2 staffe, cancello 2 + 2 linee — barra = surface, sensore 4 + 2 kicker 2, poligono, triangoli e fili dei 2 bersagli, cerchio del kicker)",
		int(cu.get("spinner", 0)) == 1 and int(cu.get("cancello", 0)) == 2 and int(cu.get("sensore", 0)) == 4 + 2
		and int(cu.get("poligono", 0)) >= 1 + 1 and int(cu.get("triangolo", 0)) > 100 and int(cu.get("filo", 0)) > 100
		and int(cu.get("punto3d", 0)) >= 161, _testo_conta(cu))
	var tipi := {}
	for e in js.get("elementi", []):
		tipi[str(e.get("tipo", ""))] = int(tipi.get(str(e.get("tipo", "")), 0)) + 1
	_prova("dati_motore: elementi per ogni tipo (spinner 1, cancello 2, kicker 2, bersaglio 2, sensore 1)",
		int(tipi.get("spinner", 0)) == 1 and int(tipi.get("cancello", 0)) == 2 and int(tipi.get("kicker", 0)) == 2
		and int(tipi.get("bersaglio", 0)) == 2 and int(tipi.get("sensore", 0)) == 1, str(tipi))
	var eb: Dictionary = {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) == "bersaglio" and str(e.get("nome", "")) == "bers_1":
			eb = e.get("proprieta", {})
	_prova("dati_motore: elementi del bersaglio con i campi che legge BersagliVPX (DrawStyle 4, Visible, IsDropped, DropSpeed, RaiseDelay, HasHitEvent) + X,Y,Scale",
		int(eb.get("DrawStyle", 0)) == 4 and bool(eb.get("Visible", false)) and not bool(eb.get("IsDropped", true))
		and is_equal_approx(float(eb.get("DropSpeed", 0.0)), 0.2) and int(eb.get("RaiseDelay", 0)) == 100
		and bool(eb.get("HasHitEvent", false)) and absf(float(eb.get("X", 0.0)) - 200.0 * S) < 1e-3
		and absf(float(eb.get("ScaleX", 0.0)) - 24.0 * S) < 1e-3, str(eb))


## F12 (19/12/2026): muro `senso_unico` → SOLO Gate a senso unico (niente surface solida), col verso che ferma la
## pallina che scende anche se il muro è disegnato da destra a sinistra (l'ordine dei punti non conta nell'editor).
func _prova_senso_unico() -> void:
	var tav := {"centro_x": 300.0, "dimensioni": Vector2(600, 900), "muri": [
		{"id": "su", "tipo": "metallo", "senso_unico": true, "altezza": 25.0,
			"punti": PackedVector2Array([Vector2(400, 400), Vector2(100, 400)])}]}
	var muri_pezzi := TraduciEditor.muri(tav)
	_prova("muro senso_unico: NON diventa una surface solida (in VPX il senso unico è solo il Gate)",
		muri_pezzi.is_empty(), "pezzi muri %d" % muri_pezzi.size())
	var ga := TraduciEditor.cancelli(tav)
	var g: Dictionary = ga[0] if ga.size() > 0 else {}
	_prova("muro senso_unico disegnato da destra a sinistra: 1 Gate a senso unico orientato per fermare chi scende (rotazione 0°)",
		ga.size() == 1 and str(g.get("$type", "")) == "gate" and not bool(g.get("two_way", true))
		and absf(float(g.get("rotation", 99.0))) < 1e-3 and absf(float(g.get("length", 0.0)) - 300.0 * S) < 1e-3, str(g))
	# in gioco col mondo C++: la pallina che scende è fermata, quella che sale passa
	var js := TraduciEditor.dati_motore(tav)
	var r := CaricaVPX.da_info(js)
	var f: FisicaVPX = r["fisica"]
	if f == null or f.mondo == null:
		_prova("muro senso_unico: mondo C++ costruito", false, str(r))
		return
	var y_gate := 400.0 * S
	var b1: PallaVPX = f.nuova_pallina(Vector3(250.0 * S, 330.0 * S, VS_PALLINA), Vector3(0.0, 400.0 * S / 100.0, 0.0))
	var max_y := b1.pos.y
	for t in 600:
		f.avanza_ms(1)
		max_y = maxf(max_y, b1.pos.y)
	var fermata := max_y < y_gate - 20.0
	var f2: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(tav))["fisica"]
	var b2: PallaVPX = f2.nuova_pallina(Vector3(250.0 * S, 440.0 * S, VS_PALLINA), Vector3(0.0, -800.0 * S / 100.0, 0.0))
	var min_y := b2.pos.y
	for t in 600:
		f2.avanza_ms(1)
		min_y = minf(min_y, b2.pos.y)
	print("  muro senso_unico (punti da destra a sinistra): pallina che scende → y massima %.2f VPU (gate a %.2f, fermata %s); pallina che sale → y minima %.2f VPU (passata %s)" % [
		max_y, y_gate, str(fermata), min_y, str(min_y < y_gate - 25.0)])
	_prova("muro senso_unico: la pallina che scende è fermata, quella che sale passa", fermata and min_y < y_gate - 25.0)


## E10 (19/12/2026): elastici (paletti di gomma) → Rubber di VUPIICS; in gioco il colpo manda l'evento e rimbalza.
func _prova_elastici() -> void:
	var tav := _scatola()
	tav["elastici"] = [{"id": "elastico_1", "pos": Vector2(250, 400), "raggio": 8.0}]
	var pezzi := TraduciEditor.elastici(tav)
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	_prova("elastico: 1 pezzo rubber di VUPIICS con 16 punti (cerchio) e hitEvent vero",
		pezzi.size() == 1 and str(p.get("$type", "")) == "rubber" and (p.get("dragpoints", []) as Array).size() == 16
		and bool(p.get("hitEvent", false)), str(p.get("$type", "")))
	var forme := TraduciEditor.forme(tav)
	var cf := _conta(forme)
	var con_eventi := false
	var ruolo_prim := false
	for f in forme:
		if str(f.get("parte", "")) == "elastico_1" and str(f.get("tipo", "")) == "triangolo":
			if bool(f.get("eventi", false)):
				con_eventi = true
			if str(f.get("ruolo", "")) == "primitiva":
				ruolo_prim = true
	print("  elastico: %d forme (%s), triangoli con eventi %s, ruolo primitiva %s" % [forme.size(), _testo_conta(cf), str(con_eventi), str(ruolo_prim)])
	_prova("elastico: forme rubber con eventi e ruolo «primitiva» (Rubber::SetupHitObject: ePrimitive + m_fe)", con_eventi and ruolo_prim)
	var f: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(tav))["fisica"]
	var b: PallaVPX = f.nuova_pallina(Vector3(250.0 * S, 365.0 * S, VS_PALLINA), Vector3(0.0, 300.0 * S / 100.0, 0.0))
	var colpito := false
	var rimbalzata := false
	var vel_prima := 0.0
	for t in 500:
		vel_prima = maxf(vel_prima, b.vel.y * VS_MM)
		f.avanza_ms(1)
		if b.vel.y < 0.0:
			rimbalzata = true
		for e in f.eventi:
			if str(e[0]) == "colpito" and str(e[1]) == "elastico_1":
				colpito = true
		f.eventi.clear()
	print("  elastico: pallina a 300 mm/s → rimbalzata %s (velocità massima %.1f mm/s), evento colpito %s" % [
		str(rimbalzata), vel_prima, str(colpito)])
	_prova("elastico: la pallina rimbalza e arriva l'evento «colpito» dell'elastico", rimbalzata and colpito)


## F14 (19/12/2026): porta a BARRA nel mondo C++: chiusa ferma la pallina, aperta la lascia passare (come nell'editor).
func _prova_porte_vpx() -> void:
	var y_porta := 400.0 * S
	for stile in ["barra", "porta"]:
		var chiusa := {"centro_x": 300.0, "dimensioni": Vector2(600, 900), "porte": [
			{"id": "p1", "stile": stile, "aperta": false, "punti": PackedVector2Array([Vector2(100, 400), Vector2(500, 400)])}]}
		var aperta := chiusa.duplicate(true)
		(aperta["porte"] as Array)[0]["aperta"] = true
		var f1: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(chiusa))["fisica"]
		var b1: PallaVPX = f1.nuova_pallina(Vector3(300.0 * S, 330.0 * S, VS_PALLINA), Vector3(0.0, 400.0 * S / 100.0, 0.0))
		var max_y := b1.pos.y
		for t in 600:
			f1.avanza_ms(1)
			max_y = maxf(max_y, b1.pos.y)
		var f2: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(aperta))["fisica"]
		var b2: PallaVPX = f2.nuova_pallina(Vector3(300.0 * S, 330.0 * S, VS_PALLINA), Vector3(0.0, 400.0 * S / 100.0, 0.0))
		for t in 600:
			f2.avanza_ms(1)
		print("  porta «%s»: chiusa → pallina fermata a y %.2f VPU (porta a %.2f); aperta → pallina a y %.2f VPU" % [stile, max_y, y_porta, b2.pos.y])
		_prova("porta «%s»: chiusa ferma la pallina, aperta la lascia passare" % stile, max_y < y_porta - 20.0 and b2.pos.y > y_porta + 50.0)


func _prova_mondo_pezzi2() -> void:
	# ---- 1) buca: la pallina ci cade dentro, arriva l'evento e resta presa
	var t1 := _scatola()
	t1["buche"] = [{"id": "buca_1", "pos": Vector2(250, 300), "raggio": 14.0, "tipo": "tiene", "tempo": 1.0,
		"uscita_dir": Vector2(0, -1), "uscita_vel": 650.0, "uscita": Vector2(250, 300)}]
	var f1: FisicaVPX = _mondo_dati(t1)["fisica"]
	var b1: PallaVPX = f1.nuova_pallina(Vector3(250.0 * S, 260.0 * S, VS_PALLINA))
	var entra := false
	for t in 1500:
		f1.avanza_ms(1)
		for e in f1.eventi:
			if str(e[0]) == "entra" and str(e[1]) == "buca_1":
				entra = true
		f1.eventi.clear()
		if entra:
			break
	print("  buca: evento entra %s, pallina presa %s, ferma a (%.2f, %.2f) VPU (buca a %.2f, %.2f), velocità %.2f mm/s" % [
		str(entra), str(b1.locked_in_kicker), b1.pos.x, b1.pos.y, 250.0 * S, 300.0 * S, b1.vel.length() * VS_MM])
	for t in 500:
		f1.avanza_ms(1)
	f1.eventi.clear()
	print("  buca: dopo altri 500 ms la pallina è ancora a (%.2f, %.2f) VPU, presa %s, velocità %.2f mm/s" % [
		b1.pos.x, b1.pos.y, str(b1.locked_in_kicker), b1.vel.length() * VS_MM])
	_prova("buca: la pallina ci entra (evento entra), resta presa e ferma nel centro",
		entra and b1.locked_in_kicker and b1.vel.length() * VS_MM < 50.0
		and absf(b1.pos.x - 250.0 * S) < 1.0 and absf(b1.pos.y - 300.0 * S) < 1.0)

	# ---- 2) spinner colpito → gira
	var t2 := _scatola()
	t2["spinner"] = [{"id": "spinner_1", "pos": Vector2(250, 400), "angolo": 0.0, "larghezza": 40.0}]
	var f2: FisicaVPX = _mondo_dati(t2)["fisica"]
	var b2: PallaVPX = f2.nuova_pallina(Vector3(250.0 * S, 370.0 * S, VS_PALLINA), Vector3(0.0, 300.0 * S / 100.0, 0.0))
	var giri_max := 0.0
	var vel_dopo_sp := 0.0
	for t in 600:
		f2.avanza_ms(1)
		if f2.spinner.size() > 0:
			giri_max = maxf(giri_max, absf(float(f2.spinner[0].anglespeed)))
		vel_dopo_sp = maxf(vel_dopo_sp, b2.vel.length() * VS_MM)
	print("  spinner: velocità angolare massima %.4f rad/VPT (%.1f rad/s), pallina a %.1f mm/s" % [
		giri_max, giri_max / 0.01, vel_dopo_sp])
	_prova("spinner colpito: gira (velocità angolare %.4f > 0)" % giri_max, giri_max > 0.001)

	# ---- 3) gate a senso unico: ferma la pallina che scende, fa passare quella che sale
	var t3 := _scatola()
	t3["cancelli"] = [{"id": "canc_1", "pos": Vector2(250, 400), "angolo": 0.0, "larghezza": 46.0}]
	var y_gate := 400.0 * S
	var f3: FisicaVPX = _mondo_dati(t3)["fisica"]
	var b3: PallaVPX = f3.nuova_pallina(Vector3(250.0 * S, 360.0 * S, VS_PALLINA), Vector3(0.0, 400.0 * S / 100.0, 0.0))
	var max_y := b3.pos.y
	for t in 600:
		f3.avanza_ms(1)
		max_y = maxf(max_y, b3.pos.y)
	var fermata := max_y < y_gate - 10.0
	var f4: FisicaVPX = _mondo_dati(t3)["fisica"]
	var b4: PallaVPX = f4.nuova_pallina(Vector3(250.0 * S, 440.0 * S, VS_PALLINA), Vector3(0.0, -600.0 * S / 100.0, 0.0))
	var min_y := b4.pos.y
	for t in 400:
		f4.avanza_ms(1)
		min_y = minf(min_y, b4.pos.y)
	print("  gate a senso unico: pallina che scende → y massima %.2f VPU (gate a %.2f, fermata %s); pallina che sale → y minima %.2f VPU (passata %s)" % [
		max_y, y_gate, str(fermata), min_y, str(min_y < y_gate - 25.0)])
	_prova("gate a senso unico: la pallina che scende è fermata, quella che sale passa",
		fermata and min_y < y_gate - 25.0)

	# ---- 4) bersaglio abbattibile colpito → abbattuto
	var t5 := _scatola()
	t5["bersagli"] = [{"id": "bers_2", "pos": Vector2(250, 400), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true}]
	var f5: FisicaVPX = _mondo_dati(t5)["fisica"]
	var b5: PallaVPX = f5.nuova_pallina(Vector3(250.0 * S, 440.0 * S, VS_PALLINA), Vector3(0.0, -400.0 * S / 100.0, 0.0))
	var colpito := false
	# E12c: i bersagli di VUPIICS si animano a FOTOGRAMMA (Player::PrepareFrame, 60,02 fps): anche qui un
	# anima_fotogramma per fotogramma, come il gioco
	var prossimo_f := 0.0
	var anima_ms := 0
	for t in 1200:
		f5.avanza_ms(1)
		if float(f5.tempo_ms) >= prossimo_f:
			while prossimo_f <= float(f5.tempo_ms):
				prossimo_f += 1000.0 / 60.02
			if f5.mondo != null and int(f5.tempo_ms) > anima_ms:
				f5.mondo.anima_fotogramma(float(int(f5.tempo_ms) - anima_ms))
				anima_ms = int(f5.tempo_ms)
		for e in f5.eventi:
			if str(e[0]) == "colpito" and str(e[1]) == "bers_2":
				colpito = true
		f5.eventi.clear()
	var bz = f5.bersagli.get("bers_2", null)
	print("  bersaglio abbattibile: colpito %s, abbattuto %s, discesa %.1f VPU, pallina a (%.2f, %.2f) VPU" % [
		str(colpito), str(bz.is_dropped if bz != null else false), float(bz.offset) if bz != null else 0.0, b5.pos.x, b5.pos.y])
	_prova("bersaglio abbattibile: colpito (evento) e abbattuto (IsDropped)", colpito and bz != null and bz.is_dropped)

	# ---- 5) sensore attraversato → entra ed esce
	var t6 := _scatola()
	t6["sensori"] = [{"id": "sens_1", "pos": Vector2(250, 400), "dim": Vector2(42, 8), "dir": Vector2(0, 1)}]
	var f6: FisicaVPX = _mondo_dati(t6)["fisica"]
	var b6: PallaVPX = f6.nuova_pallina(Vector3(250.0 * S, 360.0 * S, VS_PALLINA), Vector3(0.0, 300.0 * S / 100.0, 0.0))
	var visto_entra := false
	var visto_esce := false
	for t in 800:
		f6.avanza_ms(1)
		for e in f6.eventi:
			if str(e[1]) == "sens_1":
				if str(e[0]) == "entra":
					visto_entra = true
				elif str(e[0]) == "esce":
					visto_esce = true
		f6.eventi.clear()
	print("  sensore: entra %s, esce %s, pallina a (%.2f, %.2f) VPU" % [str(visto_entra), str(visto_esce), b6.pos.x, b6.pos.y])
	_prova("sensore attraversato: eventi entra ed esce", visto_entra and visto_esce)


# ================================================================================================================
# F4c (19/12/2026): RAMPE, NASTRI e CORSIA DI LANCIO dei tavoli disegnati → pezzi di VUPIICS.
func _prova_rampa_campi() -> void:
	# rampa d'esempio piatta: sale da 0 a 40 mm in 300 mm (da (100,200) a (100,500) mm), larghezza predefinita 38 mm
	var tav := {"rampe": [{"id": "salita", "punti": [Vector3(100, 200, 0), Vector3(100, 500, 40)]}]}
	var pezzi := TraduciEditor.rampe(tav)
	var p: Dictionary = pezzi[0] if pezzi.size() > 0 else {}
	_prova("rampa: 1 pezzo VUPIICS «ramp» (nome salita, 2 dragpoint)",
		pezzi.size() == 1 and str(p.get("$type", "")) == "ramp" and str(p.get("name", "")) == "salita"
		and (p.get("dragpoints", []) as Array).size() == 2, str(p.get("$type", "")))
	var dp: Array = p.get("dragpoints", [])
	var scarto := 0.0
	if dp.size() == 2:
		scarto = maxf(scarto, absf(float(dp[0]["center"]["x"]) - 100.0 * S))
		scarto = maxf(scarto, absf(float(dp[0]["center"]["y"]) - 200.0 * S))
		scarto = maxf(scarto, absf(float(dp[1]["center"]["x"]) - 100.0 * S))
		scarto = maxf(scarto, absf(float(dp[1]["center"]["y"]) - 500.0 * S))
	_prova("rampa: punti in VPU (mm × 50/26.9875, scarto %.6f)" % scarto, dp.size() == 2 and scarto < 1e-3)
	print("  rampa: height_bottom %.3f, height_top %.3f (40 mm = %.3f VPU), width %.3f/%.3f (38 mm = %.3f), position_z %s" % [
		float(p.get("height_bottom", -1.0)), float(p.get("height_top", -1.0)), 40.0 * S,
		float(p.get("width_bottom", -1.0)), float(p.get("width_top", -1.0)), 38.0 * S,
		str(dp.map(func(q): return snappedf(float(q.get("position_z", 0.0)), 0.0001)))])
	_prova("rampa: altezze dal profilo (height_bottom 0, height_top = 40 mm in VPU = 74,108) e position_z 0 sui due punti",
		absf(float(p.get("height_bottom", -1.0))) < 1e-3 and absf(float(p.get("height_top", -1.0)) - 40.0 * S) < 1e-3
		and dp.size() == 2 and dp.all(func(q): return absf(float(q.get("position_z", 1.0))) < 1e-3))
	_prova("rampa: larghezza 38 mm di predefinito (width_bottom = width_top = 70,403 VPU)",
		absf(float(p.get("width_bottom", -1.0)) - 38.0 * S) < 1e-3 and absf(float(p.get("width_top", -1.0)) - 38.0 * S) < 1e-3)
	_prova("rampa: predefiniti VUPIICS (tipo piatta 0, pareti 62/62, filo 8/38/88, 0,3 / 0,3 / 0° / soglia 2, collidable, visibile)",
		int(p.get("type", -1)) == 0 and is_equal_approx(float(p.get("left_wall_height", 0.0)), 62.0)
		and is_equal_approx(float(p.get("right_wall_height", 0.0)), 62.0) and is_equal_approx(float(p.get("radius", 0.0)), 8.0)
		and is_equal_approx(float(p.get("wire_distance_x", 0.0)), 38.0) and is_equal_approx(float(p.get("wire_distance_y", 0.0)), 88.0)
		and is_equal_approx(float(p.get("elasticity", 0.0)), 0.3) and is_equal_approx(float(p.get("friction", 0.0)), 0.3)
		and is_equal_approx(float(p.get("scatter", -1.0)), 0.0) and is_equal_approx(float(p.get("threshold", 0.0)), 2.0)
		and bool(p.get("collidable", false)) and bool(p.get("visible", false)) and bool(p.get("image_walls", false))
		and not bool(p.get("hitEvent", true)) and bool(p.get("overwrite_physics", false))
		and is_equal_approx(float(p.get("left_wall_height_visible", 0.0)), 30.0)
		and str(p.get("named_layer", "")) == "Ramp" and int(p.get("timer_interval", 0)) == 100, str(p.keys()))
	_prova("rampa: dragpoint lisci (smooth vero: Catmull come Binario.levigato), non fionda",
		dp.size() == 2 and dp.all(func(q): return bool(q.get("smooth", false)) and not bool(q.get("slingshot", true))))
	# forme d'urto dal codice originale di VUPIICS (MotoreVPX.forme_rampa)
	var forme := TraduciEditor.forme(tav)
	var c := _conta(forme)
	print("  rampa: %d forme: %s" % [forme.size(), _testo_conta(c)])
	# E9: alle 24 forme della rampa si aggiungono i 2 Trigger degli eventi di rampa (4 segmenti + 1 poligono l'uno)
	_prova("rampa piatta 0..40 mm: 34 forme (triangolo 4 = pavimento, linea 8 = pareti, filo 4 giunti, punto 8, 2 Trigger: sensore 8, poligono 2)",
		forme.size() == 34 and int(c.get("triangolo", 0)) == 4 and int(c.get("linea", 0)) == 8
		and int(c.get("filo", 0)) == 4 and int(c.get("punto", 0)) == 8
		and int(c.get("sensore", 0)) == 8 and int(c.get("poligono", 0)) == 2, _testo_conta(c))
	var tri: Dictionary = {}
	var zmax := -1e9
	var z_pav := -1e9
	for f in forme:
		if not f is Dictionary:
			continue
		var bx: Array = f.get("box", [])
		if bx.size() == 6:
			zmax = maxf(zmax, float(bx[5]))
		if str(f.get("tipo", "")) == "triangolo":
			if tri.is_empty():
				tri = f
			if bx.size() == 6:
				z_pav = maxf(z_pav, float(bx[5]))
	print("  rampa: quota massima delle forme %.3f VPU (pavimento %.3f = 40 mm, pareti +62 = %.3f), fisica %s" % [
		zmax, z_pav, z_pav + 62.0, str(tri.get("elasticita", ""))])
	_prova("rampa: pavimento a 40 mm (%.3f VPU), pareti 62 VPU sopra (fino a %.3f), fisica 0,3 / 0,3 / 0°" % [z_pav, zmax],
		absf(z_pav - 40.0 * S) < 0.5 and absf(zmax - (40.0 * S + 62.0)) < 0.5
		and is_equal_approx(float(tri.get("elasticita", -1.0)), 0.3)
		and is_equal_approx(float(tri.get("attrito", -1.0)), 0.3) and is_equal_approx(float(tri.get("dispersione_gradi", -1.0)), 0.0), str(tri))
	# profilo disegnato (sale e riscende): il punto di mezzo va in position_z, height_bottom/top restano le punte
	var tav2 := {"rampe": [{"id": "collina", "punti": [Vector3(100, 200, 0), Vector3(100, 350, 40), Vector3(100, 500, 0)]}]}
	var p2: Dictionary = TraduciEditor.rampe(tav2)[0]
	var dp2: Array = p2.get("dragpoints", [])
	print("  rampa a collina: height_bottom %.3f, height_top %.3f, position_z %s (atteso 0, 74.108, 0)" % [
		float(p2.get("height_bottom", -1.0)), float(p2.get("height_top", -1.0)),
		str(dp2.map(func(q): return snappedf(float(q.get("position_z", 0.0)), 0.001)))])
	_prova("rampa a collina: height_bottom/top 0 (punte a terra) e position_z del punto di mezzo = 40 mm (74,108 VPU)",
		absf(float(p2.get("height_bottom", -1.0))) < 1e-3 and absf(float(p2.get("height_top", -1.0))) < 1e-3
		and dp2.size() == 3 and absf(float(dp2[1].get("position_z", 0.0)) - 40.0 * S) < 1e-3
		and absf(float(dp2[0].get("position_z", 1.0))) < 1e-3 and absf(float(dp2[2].get("position_z", 1.0))) < 1e-3)
	_prova("rampa a collina: forme generate anche con tre punti (triangolo > 4)",
		int(_conta(TraduciEditor.forme(tav2)).get("triangolo", 0)) > 4, _testo_conta(_conta(TraduciEditor.forme(tav2))))
	# rampa su un livello rialzato (piano a 40 mm, PianiRialzati scrive la quota nei punti): quote assolute in VPU
	var tav3 := {"livelli": {1: {"altezza": 40.0}},
		"rampe": [{"id": "su_piano", "livello": 1, "punti": [Vector3(100, 200, 40), Vector3(100, 500, 80)]}]}
	var p3: Dictionary = TraduciEditor.rampe(tav3)[0]
	print("  rampa su livello 1 (piano a 40 mm): height_bottom %.3f, height_top %.3f VPU" % [
		float(p3.get("height_bottom", -1.0)), float(p3.get("height_top", -1.0))])
	_prova("rampa su livello 1 (piano a 40 mm): height_bottom 40 mm e height_top 80 mm in VPU (quote assolute dei punti)",
		absf(float(p3.get("height_bottom", -1.0)) - 40.0 * S) < 1e-3 and absf(float(p3.get("height_top", -1.0)) - 80.0 * S) < 1e-3)
	# dati_motore: elemento «rampa» con i nomi delle proprietà di VUPIICS e forme nel mucchio «urti_tutti»
	var js := TraduciEditor.dati_motore(tav)
	var er: Dictionary = {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) == "rampa":
			er = e
	var pr: Dictionary = er.get("proprieta", {})
	print("  rampa: dati_motore elementi rampa %d, proprieta %s" % [
		(js.get("elementi", []) as Array).filter(func(e): return str(e.get("tipo", "")) == "rampa").size(), str(pr)])
	_prova("dati_motore: elemento rampa con HeightBottom/HeightTop/WidthBottom/WidthTop/Type/Collidable/WireDiameter",
		str(er.get("nome", "")) == "salita" and absf(float(pr.get("HeightTop", -1.0)) - 40.0 * S) < 1e-3
		and int(pr.get("Type", -1)) == 0 and bool(pr.get("Collidable", false))
		and is_equal_approx(float(pr.get("WidthBottom", 0.0)), 38.0 * S) and is_equal_approx(float(pr.get("WireDiameter", 0.0)), 8.0)
		and is_equal_approx(float(pr.get("Threshold", 0.0)), 2.0), str(pr))
	_prova("dati_motore: urti_tutti con le forme della rampa (triangolo 4, linea 8, filo 4, punto 8)",
		int(_conta(js.get("urti_tutti", [])).get("triangolo", 0)) == 4 and int(_conta(js.get("urti_tutti", [])).get("linea", 0)) == 8)


func _prova_rampa_mondo() -> void:
	# 1) rampa piatta 0→40 mm in 300 mm: pallina spinta a 1500 mm/s lungo la rampa → sale e ne esce in cima
	var tav := {"rampe": [{"id": "salita", "punti": [Vector3(100, 200, 0), Vector3(100, 500, 40)]}]}
	var forme := TraduciEditor.forme(tav)
	var mondo := _mondo(forme)
	_prova("rampa: mondo C++ costruito (%s)" % mondo.perche_gdscript, mondo.mondo != null)
	var b: PallaVPX = mondo.nuova_pallina(Vector3(100.0 * S, 150.0 * S, VS_PALLINA), Vector3(0.0, 1500.0 * S / 100.0, 0.0))
	var ymax := -1e9
	var z_meta := -1.0
	var z_cima := -1.0
	var preso_meta := false
	var presa_cima := false
	for t in 1200:
		mondo.avanza_ms(1)
		ymax = maxf(ymax, b.pos.y)
		if not preso_meta and b.pos.y >= 350.0 * S:
			preso_meta = true
			z_meta = b.pos.z
		if not presa_cima and b.pos.y >= 500.0 * S:
			presa_cima = true
			z_cima = b.pos.z
	print("  rampa 1500 mm/s: a metà (y 350 mm) quota del centro pallina %.2f VPU (pavimento %.2f); in cima (y 500 mm) z %.2f VPU; y massima %.1f mm, fine (%.1f, %.1f) mm" % [
		z_meta, 20.0 * S, z_cima, ymax / S, b.pos.x / S, b.pos.y / S])
	# il pavimento della rampa a metà strada sta a 20 mm = 37,05 VPU; la pallina (raggio 25 VPU) ha il centro 25 VPU più su
	_prova("rampa a 1500 mm/s: a metà strada la pallina è salita (centro z %.2f VPU > 30; pavimento 37,05 VPU)" % z_meta,
		preso_meta and z_meta > 30.0 and absf(z_meta - (20.0 * S + VS_PALLINA)) < 4.0)
	_prova("rampa a 1500 mm/s: esce in cima alla rampa (y massima %.1f mm > 500, z in cima %.2f VPU ≈ 40 mm + raggio)" % [ymax / S, z_cima],
		presa_cima and ymax > 520.0 * S and z_cima > 40.0 * S + VS_PALLINA - 12.0)
	# 2) a 300 mm/s non arriva in cima e torna giù
	var m2 := _mondo(forme)
	var b2: PallaVPX = m2.nuova_pallina(Vector3(100.0 * S, 150.0 * S, VS_PALLINA), Vector3(0.0, 300.0 * S / 100.0, 0.0))
	var ymax2 := -1e9
	for t in 3000:
		m2.avanza_ms(1)
		ymax2 = maxf(ymax2, b2.pos.y)
	print("  rampa 300 mm/s: y massima %.1f mm (cima della rampa a 500 mm), fine (%.1f, %.1f) mm, velocità %.0f mm/s" % [
		ymax2 / S, b2.pos.x / S, b2.pos.y / S, b2.vel.length() * VS_MM])
	_prova("rampa a 300 mm/s: non arriva in cima (y massima %.1f mm < 500) e torna giù (fine y %.1f mm < imbocco 200)" % [ymax2 / S, b2.pos.y / S],
		ymax2 < 500.0 * S and b2.pos.y < 200.0 * S and b2.pos.y < ymax2)

	# 3) rampa a fili (`stile` = "filo"): la pallina la percorre senza cadere tra i fili
	var tav3 := {"rampe": [{"id": "fili", "stile": "filo", "punti": [Vector3(100, 200, 0), Vector3(100, 500, 40)]}]}
	var p3: Dictionary = TraduciEditor.rampe(tav3)[0]
	_prova("rampa a fili: pezzo ramp di tipo 2 (RampType2Wire, due fili laterali), filo 8 VPU, distanza fili X 38",
		int(p3.get("type", -1)) == 2 and is_equal_approx(float(p3.get("radius", 0.0)), 8.0)
		and is_equal_approx(float(p3.get("wire_distance_x", 0.0)), 38.0), str(p3.get("type", "")))
	var f3 := TraduciEditor.forme(tav3)
	var c3 := _conta(f3)
	print("  rampa a fili: %d forme (%s)" % [f3.size(), _testo_conta(c3)])
	_prova("rampa a fili: forme del pavimento e delle pareti come la piatta (34 con i 2 Trigger: triangolo 4, linea 8, filo 4, punto 8, sensore 8, poligono 2)",
		f3.size() == 34 and int(c3.get("triangolo", 0)) == 4 and int(c3.get("linea", 0)) == 8
		and int(c3.get("sensore", 0)) == 8 and int(c3.get("poligono", 0)) == 2, _testo_conta(c3))
	var m3 := _mondo(f3)
	var b3: PallaVPX = m3.nuova_pallina(Vector3(100.0 * S, 150.0 * S, VS_PALLINA), Vector3(0.0, 1500.0 * S / 100.0, 0.0))
	var ymax3 := -1e9
	var z_meta3 := -1.0
	var z_min_sul_filo := 1e9
	var dx_max := 0.0
	for t in 1200:
		m3.avanza_ms(1)
		ymax3 = maxf(ymax3, b3.pos.y)
		dx_max = maxf(dx_max, absf(b3.pos.x - 100.0 * S))
		if b3.pos.y >= 350.0 * S:
			if z_meta3 < 0.0:
				z_meta3 = b3.pos.z
			if b3.pos.y <= 500.0 * S:
				z_min_sul_filo = minf(z_min_sul_filo, b3.pos.z)
	print("  rampa a fili 1500 mm/s: y massima %.1f mm, z a metà %.2f VPU, z minima fra 350 e 500 mm %.2f VPU, scarto laterale max %.2f mm, fine (%.1f, %.1f) mm" % [
		ymax3 / S, z_meta3, z_min_sul_filo, dx_max / S, b3.pos.x / S, b3.pos.y / S])
	_prova("rampa a fili: la pallina la percorre senza cadere (y max %.1f > 500 mm; z a metà %.1f > 30 VPU; z minima sul tratto %.1f > 30; scarto laterale %.2f mm)" % [
		ymax3 / S, z_meta3, z_min_sul_filo, dx_max / S],
		ymax3 > 520.0 * S and z_meta3 > 30.0 and z_min_sul_filo > 30.0 and dx_max < 5.0 * S)


func _prova_rampa_solida_bassa() -> void:
	# E8: la rampa dell'editor è SOLIDA dove è bassa (tavolo_fisico.gd 815-907): in VUPIICS diventa pareti `surface`
	# lungo i lati (con l'invito all'imbocco a terra) e chiusure ai capi del tratto basso. Una rampa a collina con
	# l'imbocco a terra (3 punti, come le rampe di t3_complesso) ha il tratto basso (altezza < 32 mm) solido.
	var tav := {"rampe": [{"id": "collina", "solida": true,
		"punti": [Vector3(150, 450, 0), Vector3(150, 250, 55), Vector3(150, 100, 32)]}]}
	var solidi := TraduciEditor.muri_rampe_solide(tav)
	var nomi: Array = solidi.map(func(x): return str(x.get("name", "")))
	print("  rampa solida bassa: %d pezzi surface (%s)" % [solidi.size(), ", ".join(nomi)])
	_prova("rampa solida bassa: 4 pezzi surface (2 pareti laterali + 2 chiusure al capo alto; imbocco a terra aperto)",
		solidi.size() == 4 and nomi.any(func(n): return str(n).ends_with("_sx"))
		and nomi.any(func(n): return str(n).ends_with("_dx"))
		and nomi.filter(func(n): return str(n).contains("chiusa")).size() == 2, ", ".join(nomi))
	var parete: Dictionary = {}
	for x in solidi:
		if str(x.get("name", "")).ends_with("_dx"):
			parete = x
	var pareti_ok := not parete.is_empty() and absf(float(parete.get("height_bottom", -1.0))) < 1e-3 \
		and absf(float(parete.get("height_top", -1.0)) - 32.0 * S) < 1e-3
	_prova("rampa solida bassa: parete dal piano (height_bottom 0) a 32 mm (libero_sotto_rampa = %.3f VPU)" % (32.0 * S), pareti_ok,
		str(parete.get("height_top", "")))
	# con solida spenta (o senza_solido, o rampe_solide spento e nessuna solida sul pezzo) niente pareti
	var spente := 0
	for t2 in [{"rampe": [{"id": "c", "solida": false, "punti": [Vector3(150, 450, 0), Vector3(150, 250, 55), Vector3(150, 100, 32)]}]},
			{"rampe": [{"id": "c", "senza_solido": true, "punti": [Vector3(150, 450, 0), Vector3(150, 250, 55), Vector3(150, 100, 32)]}]},
			{"rampe_solide": false, "rampe": [{"id": "c", "punti": [Vector3(150, 450, 0), Vector3(150, 250, 55), Vector3(150, 100, 32)]}]}]:
		spente += TraduciEditor.muri_rampe_solide(t2).size()
	_prova("rampa solida bassa: con solida spenta / senza_solido / rampe_solide falso nessuna parete", spente == 0, "pezzi %d" % spente)
	# 1) pallina sul PIANO che arriva di lato dove la rampa è bassa (< 32 mm ma > 27 mm di diametro): senza le pareti
	#    entra sotto la rampa (e in t3 restava incastrata); con le pareti resta fuori (si ferma a 19.5 mm + raggio dal bordo).
	var forme := TraduciEditor.forme(tav)
	var mondo := _mondo(forme)
	var b: PallaVPX = mondo.nuova_pallina(Vector3(190.0 * S, 340.0 * S, VS_PALLINA), Vector3(-600.0 * S / 100.0, 0.0, 0.0))
	var xmin := 1e9
	for t in 400:
		mondo.avanza_ms(1)
		xmin = minf(xmin, b.pos.x / S)
	print("  rampa solida bassa: pallina sul piano a 600 mm/s verso il lato (x=190 mm) → x minima %.2f mm, fine (%.2f, %.2f) mm" % [xmin, b.pos.x / S, b.pos.y / S])
	_prova("rampa solida bassa: la pallina sul piano NON entra sotto la rampa (x minima %.1f mm > 178; bordo rampa a 169, parete a 169.5)" % xmin,
		xmin > 178.0 and b.pos.x / S > 175.0)
	# 2) la pallina che corre SULLA rampa dall'imbocco a terra non è toccata dalle pareti (arriva in alto, z > 30 VPU)
	var m2 := _mondo(forme)
	var b2: PallaVPX = m2.nuova_pallina(Vector3(150.0 * S, 470.0 * S, VS_PALLINA), Vector3(0.0, -1500.0 * S / 100.0, 0.0))
	var ymin := 1e9
	var z_meta := -1.0
	for t in 1200:
		m2.avanza_ms(1)
		ymin = minf(ymin, b2.pos.y / S)
		if z_meta < 0.0 and b2.pos.y / S <= 340.0:
			z_meta = b2.pos.z
	print("  rampa solida bassa: pallina sulla rampa a 1500 mm/s → y minima %.1f mm, z a y=340 mm %.2f VPU, fine (%.1f, %.1f) mm" % [ymin, z_meta, b2.pos.x / S, b2.pos.y / S])
	_prova("rampa solida bassa: la pallina SULLA rampa sale oltre il tratto basso (y minima %.1f < 300 mm, z a y=340 %.2f > 30 VPU)" % [ymin, z_meta],
		ymin < 300.0 and z_meta > 30.0)


## E9 (19/12/2026): EVENTI DI RAMPA dei tavoli DISEGNATI col motore VPX. Ogni rampa dell'editor produce due Trigger di
## VUPIICS (imbocco e fine, alla quota della rampa); nel gioco la pallina mandata sulla rampa dà `rampa_entrata` e
## `rampa` una volta sola, quella che non arriva in cima non dà `rampa` (dà `rampa_fallita`).
static func _tavolo_eventi_rampa() -> Dictionary:
	var t := _tavolo_inclinato(null)
	t["dimensioni"] = Vector2(600, 1200)
	t["rampe"] = [{"id": "salita", "punti": [Vector3(300, 800, 0), Vector3(300, 450, 50)],
		"larghezza": 60.0, "imbocco_min": 50.0}]
	var fis: Dictionary = MotoreVPX.fisica_tavolo({})
	t["fisica"] = {"pendenza_gradi": float(fis.get("pendenza_gradi", 0.0)),
		"gravita_forza": float(fis.get("gravita_forza", 0.0))}
	return t


func _prova_eventi_rampa() -> void:
	var tav := _tavolo_eventi_rampa()
	# 1) traduzione: 2 Trigger per la rampa, alla quota della rampa in quel punto; solo l'inizio è un imbocco (a terra)
	var trig := TraduciEditor.trigger_rampe(tav)
	var per_nome := {}
	for e in trig:
		per_nome[str(e["pezzo"]["name"])] = e
	var ti: Dictionary = per_nome.get("salita@rampa_imbocco", {})
	var tf: Dictionary = per_nome.get("salita@rampa_fine", {})
	print("  eventi rampa: %d Trigger (%s); imbocco quota %s, fine quota %s, entrata %s/%s" % [
		trig.size(), str(per_nome.keys()), str(ti.get("pezzo", {}).get("quota", "")),
		str(tf.get("pezzo", {}).get("quota", "")), str(ti.get("entrata", "")), str(tf.get("entrata", ""))])
	_prova("eventi rampa: 2 Trigger (salita@rampa_imbocco e salita@rampa_fine) alla quota della rampa (0 e 50 mm); entra solo dall'imbocco",
		trig.size() == 2 and not ti.is_empty() and not tf.is_empty()
		and absf(float(ti["pezzo"]["quota"])) < 1e-6 and absf(float(tf["pezzo"]["quota"]) - 50.0) < 1e-6
		and bool(ti["entrata"]) and not bool(tf["entrata"]) and str(ti["rampa"]) == "salita" and str(tf["rampa"]) == "salita")
	var js := TraduciEditor.dati_motore(tav)
	var el_trig: Array = (js.get("elementi", []) as Array).filter(func(e): return str(e.get("nome", "")).begins_with("salita@rampa_"))
	var c := _conta(js.get("urti_tutti", []))
	var z_fine := -1.0
	for f in js.get("urti_tutti", []):
		if str(f.get("parte", "")) == "salita@rampa_fine" and str(f.get("tipo", "")) == "sensore":
			z_fine = float((f.get("box", [0, 0, 0, 0, 0, 0]) as Array)[2])
	_prova("eventi rampa: dati_motore ha i 2 Trigger fra gli elementi (sensore) e fra le forme (sensore 8, poligono 2), quello di fine a 50 mm (%.3f VPU)" % z_fine,
		el_trig.size() == 2 and int(c.get("sensore", 0)) == 8 and int(c.get("poligono", 0)) == 2
		and absf(z_fine - 50.0 * S) < 1e-3, _testo_conta(c))
	# 2) nel gioco VERO (TavoloVPX, motore VPX in C++): pallina lanciata sulla rampa a 1500 mm/s
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	for i in 6:
		await get_tree().physics_frame
	var motore := t.descrizione_motore()
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2): ev.append([tipo, id]))
	t.genera_pallina(Vector2(300.0, 830.0), Vector2(0.0, -1500.0))
	for i in 180:
		await get_tree().physics_frame
	var conta := {}
	for e in ev:
		var k := str(e[0]) + ":" + str(e[1])
		conta[k] = int(conta.get(k, 0)) + 1
	print("  eventi rampa VPX 1500 mm/s: %s | motore %s" % [str(conta), motore])
	_prova("eventi rampa VPX: pallina sulla rampa → rampa_entrata:salita 1 e rampa:salita 1, una volta sola (%s)" % str(conta),
		str(motore).begins_with("VPX") and int(conta.get("rampa_entrata:salita", 0)) == 1
		and int(conta.get("rampa:salita", 0)) == 1)
	# 3) pallina che non arriva in cima (300 mm/s): entra (rampa_entrata), torna giù (rampa_fallita), NIENTE rampa
	t.togli_tutte()
	for i in 4:
		await get_tree().physics_frame
	ev.clear()
	var b2: Pallina = t.genera_pallina(Vector2(300.0, 830.0), Vector2(0.0, -300.0))
	var ymin := 1e9
	for i in 240:
		await get_tree().physics_frame
		if is_instance_valid(b2):
			ymin = minf(ymin, b2.global_position.y)
	print("  eventi rampa VPX 300 mm/s: y minima %.1f mm (imbocco 800, cima 450)" % ymin)
	var conta2 := {}
	for e in ev:
		var k2 := str(e[0]) + ":" + str(e[1])
		conta2[k2] = int(conta2.get(k2, 0)) + 1
	print("  eventi rampa VPX 300 mm/s (non arriva in cima): %s" % str(conta2))
	_prova("eventi rampa VPX: pallina che non arriva in cima → nessun rampa:salita, rampa_entrata e rampa_fallita una volta (%s)" % str(conta2),
		int(conta2.get("rampa:salita", 0)) == 0 and int(conta2.get("rampa_entrata:salita", 0)) == 1
		and int(conta2.get("rampa_fallita:salita", 0)) == 1)
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## E11a (19/12/2026): CAMPI NATIVI del tavolo disegnato. «attira» e «gira» diventano pezzi Trigger CERCHIO di VUPIICS
## (TriggerShape 4 = TriggerButton, radius in VPU, timer spento) con l'urto «sensore» a 3 valori [x, y, raggio],
## non hanno equivalente nativo e NON producono pezzi (E11b).
static func _tavolo_campi() -> Dictionary:
	return {
		"dimensioni": Vector2(600, 900),
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
		"livelli": {1: {"altezza": 40.0}},
		"campi": [
			{"id": "campo_1", "tipo": "attira", "pos": Vector2(200, 300), "raggio": 35.08, "forza_vpx": 5.0, "acceso": true},
			{"id": "campo_2", "tipo": "gira", "pos": Vector2(400, 500), "raggio": 45.0, "velocita": 10.0,
				"accel": 10.0, "accel_giu": 4.0, "senso": 1.0, "acceso": true},
			{"id": "campo_3", "tipo": "pozzo", "pos": Vector2(300, 700), "raggio": 60.0, "forza": 2400.0},
			{"id": "campo_4", "tipo": "magnete", "pos": Vector2(150, 150), "raggio": 40.0},
			{"id": "campo_5", "tipo": "attira", "pos": Vector2(250, 450), "raggio": 25.0, "forza_vpx": 3.0, "livello": 1},
		],
	}


func _prova_campi_nativi() -> void:
	var tav := _tavolo_campi()
	var pezzi := TraduciEditor.campi(tav)
	var nomi: Array = pezzi.map(func(p): return str(p.get("name", "")))
	print("  campi nativi: %d pezzi (%s)" % [pezzi.size(), str(nomi)])
	_prova("campi nativi: tutti e 4 i tipi → 5 Trigger (tps_campo_1..5), pozzo e magnete compresi",
		pezzi.size() == 5 and nomi == ["tps_campo_1", "tps_campo_2", "tps_campo_3", "tps_campo_4", "tps_campo_5"]
		and pezzi.all(func(p): return str(p.get("$type", "")) == "trigger"))
	var p1: Dictionary = pezzi[0]
	var r_att := 35.08 * S
	_prova("campi nativi: TriggerButton (shape 4), raggio e centro in VPU (%.4f VPU), timer spento (100 ms), invisibile, enabled, hit_height 50" % r_att,
		int(p1.get("shape", -1)) == 4 and absf(float(p1.get("radius", 0.0)) - r_att) < 1e-3
		and absf(float(p1["center"]["x"]) - 200.0 * S) < 1e-3 and absf(float(p1["center"]["y"]) - 300.0 * S) < 1e-3
		and not bool(p1.get("timer_enabled", true)) and int(p1.get("timer_interval", 0)) == 100
		and not bool(p1.get("visible", true)) and bool(p1.get("enabled", false))
		and is_equal_approx(float(p1.get("hit_height", 0.0)), 50.0) and str(p1.get("campo", "")) == "campo_1",
		str(p1))
	_prova("campi nativi: il Trigger del campo sul piano rialzato porta livello 1 (campo_5)",
		int(pezzi[4].get("livello", 0)) == 1 and str(pezzi[4].get("campo", "")) == "campo_5")
	# dati_motore: urti «sensore» a 3 valori (TriggerHitCircle) e elementi tipo sensore col timer
	var js := TraduciEditor.dati_motore(tav)
	var cerchi: Array = (js.get("urti_tutti", []) as Array).filter(func(u): return str(u.get("tipo", "")) == "sensore")
	print("  campi nativi: %d urti sensore, %d elementi" % [cerchi.size(), (js.get("elementi", []) as Array).size()])
	var c0: Dictionary = cerchi[0] if cerchi.size() > 0 else {}
	var pp: Array = c0.get("p", [])
	var bb: Array = c0.get("box", [])
	_prova("campi nativi: urto sensore a 3 valori [cx, cy, raggio] = (200, 300) mm e 35,08 mm in VPU, z 0..50",
		cerchi.size() == 5 and pp.size() == 3 and absf(float(pp[0]) - 200.0 * S) < 1e-3
		and absf(float(pp[1]) - 300.0 * S) < 1e-3 and absf(float(pp[2]) - r_att) < 1e-3
		and absf(float(bb[2])) < 1e-6 and absf(float(bb[5]) - 50.0) < 1e-6 and str(c0.get("parte", "")) == "tps_campo_1",
		str(c0))
	var z_liv := -1.0
	for u in cerchi:
		if str(u.get("parte", "")) == "tps_campo_5":
			z_liv = float((u.get("box", [0, 0, 0, 0, 0, 0]) as Array)[2])
	_prova("campi nativi: il Trigger sul piano rialzato (40 mm) sta a z = 40 mm e arriva a 40 mm + 50 VPU (%.3f VPU)" % z_liv,
		absf(z_liv - 40.0 * S) < 1e-3)
	var el: Array = (js.get("elementi", []) as Array).filter(func(e): return str(e.get("nome", "")).begins_with("tps_campo_"))
	var pr: Dictionary = el[0].get("proprieta", {}) if el.size() > 0 else {}
	_prova("campi nativi: elemento tipo sensore con Radius, TriggerShape 4, TimerEnabled falso e TimerInterval 100",
		el.size() == 5 and str(el[0].get("tipo", "")) == "sensore" and int(pr.get("TriggerShape", -1)) == 4
		and absf(float(pr.get("Radius", 0.0)) - r_att) < 1e-3 and not bool(pr.get("TimerEnabled", true))
		and int(pr.get("TimerInterval", 0)) == 100 and str(pr.get("Name", "")) == "tps_campo_1", str(pr))
	# nel mondo C++ (gravità 0): una pallina che attraversa il cerchio dell'attira manda entra e poi esce
	var r := CaricaVPX.da_info(js)
	var f: FisicaVPX = r["fisica"]
	if f == null or f.mondo == null:
		_prova("campi nativi: mondo C++ costruito (%s)" % str(r.get("errore", "")), false)
		return
	f.eventi.clear()
	var b: PallaVPX = f.nuova_pallina(Vector3(140.0 * S, 300.0 * S, 25.0), Vector3(400.0 * S / 100.0, 0.0, 0.0))
	for i in 400:
		f.avanza_ms(1)
		if b.pos.x > 260.0 * S:
			break
	var ev: Array = f.eventi.map(func(e): return str(e[0]) + ":" + str(e[1]))
	print("  campi nativi: pallina da 140 mm a %.1f mm in 400 ms → eventi %s" % [b.pos.x / S, str(ev)])
	_prova("campi nativi: pallina che attraversa il Trigger cerchio → entra:tps_campo_1 e esce:tps_campo_1",
		ev.has("entra:tps_campo_1") and ev.has("esce:tps_campo_1"), str(ev))


## E11a: il testo VBScript generato per il tavolo disegnato (motore_vpx/script_campi.gd): stesse righe di un autore VPX
func _prova_script_campi() -> void:
	var tav := _tavolo_campi()
	print("  script campi: nativi %s, non nativi %s" % [str(ScriptCampi.ha_campi_nativi(tav)), str(ScriptCampi.non_nativi(tav))])
	_prova("script campi: ha_campi_nativi vero; tavolo senza campi né prigioniere: falso (lo script non si accende)",
		ScriptCampi.ha_campi_nativi(tav) and not ScriptCampi.ha_campi_nativi({"campi": []})
		and ScriptCampi.testo({"campi": []}) == ""
		and not ScriptCampi.ha_campi_nativi({"campi": [{"id": "c", "tipo": "sconosciuto"}]}))
	_prova("script campi: tutti e 4 i tipi nativi (nessun non nativo): 4 cvpmMagnet (2 attira + pozzo + magnete), 1 cvpmTurntable, 5 Sub Hit",
		ScriptCampi.non_nativi(tav).is_empty()
		and ScriptCampi.testo(tav).count("New cvpmMagnet") == 4
		and ScriptCampi.testo(tav).count("New cvpmTurntable") == 1
		and ScriptCampi.testo(tav).count("_Hit() :") == 5)
	var s := ScriptCampi.testo(tav)
	print("---- script generato ----\n%s----" % s)
	var righe := s.split("\n")
	for attesa in [
		"Option Explicit",
		"ExecuteGlobal GetTextFile(\"core.vbs\")",
		"Set mtps_campo_1 = New cvpmMagnet",
		"\t.InitMagnet tps_campo_1, 5",
		"\t.MagnetOn = True",
		"Sub tps_campo_1_Hit() : mtps_campo_1.AddBall ActiveBall : End Sub",
		"Sub tps_campo_1_UnHit() : mtps_campo_1.RemoveBall ActiveBall : End Sub",
		"Set mtps_campo_2 = New cvpmTurntable",
		"\t.InitTurntable tps_campo_2, 10",
		"\t.SpinUp = 10",
		"\t.SpinDown = 4",
		"\t.SpinCW = True",
		"\t.MotorOn = True",
		"\t.InitMagnet tps_campo_3, " + str(ScriptCampi.forza_vpx_pozzo(2400.0)),
		"\t.GrabCenter = False",
		"\t.InitMagnet tps_campo_4, 15",
		"\t.GrabCenter = True",
		"\t\tmtps_campo_1.MagnetOn = False",
		"\t\tmtps_campo_2.MotorOn = False",
		"\t\tmtps_campo_3.MagnetOn = False",
		"\t\tmtps_campo_4.MagnetOn = False",
		"Sub tps_campo_3_TpsAccendi() : mtps_campo_3.MagnetOn = True : End Sub",
	]:
		if not righe.has(attesa):
			_prova("script campi: riga attesa «%s»" % attesa, false)
			return
	_prova("script campi: magneti e piatti con Init, eventi Hit/UnHit e tilt (Table1_KeyDown/MechanicalTilt) come un autore",
		s.contains("Sub Table1_KeyDown(ByVal keycode)") and s.contains("\tIf keycode = MechanicalTilt Then")
		and not s.contains(".CreateEvents"))
	# GrabCenter si scrive solo se il campo lo dichiara (core.vbs lo mette da sé a forza > 14)
	var tav2 := {"campi": [{"id": "c1", "tipo": "attira", "pos": Vector2(100, 100), "raggio": 30.0,
		"forza_vpx": 15.0, "presa_centro": true, "acceso": false}]}
	var s2 := ScriptCampi.testo(tav2)
	_prova("script campi: presa_centro scritta dopo InitMagnet (GrabCenter = True), forza 15, acceso falso",
		s2.contains("\t.InitMagnet tps_campo_1, 15\n\t.GrabCenter = True\n\t.MagnetOn = False\n"))
	# E11a passo 5: campo acceso da un sensore, con durata (vpmTimer.AddTimer) e senza (resta acceso)
	var tav3 := {"campi": [
		{"id": "c1", "tipo": "attira", "pos": Vector2(100, 100), "raggio": 30.0, "forza_vpx": 5.0, "acceso": false,
			"accendi_con": ["sensore_1"], "acceso_per": 1.5},
		{"id": "c2", "tipo": "gira", "pos": Vector2(300, 300), "raggio": 40.0, "acceso": false,
			"accendi_con": ["sensore_2", "sensore_3"]},
	]}
	var s3 := ScriptCampi.testo(tav3)
	print("---- script campi con sensori ----\n%s----" % s3)
	_prova("script campi sensori: Sub sensore_1_Hit accende il magnete e vpmTimer.AddTimer 1500 lo spegne; sensore_2/3 accendono il piatto senza durata",
		s3.contains("Sub sensore_1_Hit()\n\tmtps_campo_1.MagnetOn = True\n\tvpmTimer.AddTimer 1500, \"mtps_campo_1.MagnetOn = False'\"\nEnd Sub")
		and s3.contains("Sub sensore_2_Hit()\n\tmtps_campo_2.MotorOn = True\nEnd Sub")
		and s3.contains("Sub sensore_3_Hit()\n\tmtps_campo_2.MotorOn = True\nEnd Sub")
		and s3.count("AddTimer") == 1)
	# il PulseTimer (timer lento di core.vbs) nasce solo se serve: campo con acceso_per > 0 e un sensore
	_prova("campi: PulseTimer solo con un campo acceso da sensore e con durata; primo dei dati_motore fra gli elementi",
		TraduciEditor.timer_pulse(tav3).size() == 1 and TraduciEditor.timer_pulse(tav2).is_empty()
		and TraduciEditor.timer_pulse(_tavolo_campi()).is_empty()
		and (TraduciEditor.scena_script(tav3)["pezzi"] as Array).any(func(p): return str(p["nome"]) == "PulseTimer")
		and (TraduciEditor.dati_motore(tav3)["elementi"] as Array).any(func(e): return str(e["nome"]) == "PulseTimer" and str(e["tipo"]) == "timer"))


func _prova_nastri() -> void:
	# nastro PIATTO (altezze 0): CurveEditor.genera_nastri ne ricava 2 muri (parete sx e dx) → 2 surface di VUPIICS
	var tav := {"nastri": [{"id": "corsia", "controllo": PackedVector2Array([Vector2(100, 500), Vector2(100, 300)]),
		"curvi": [false, false], "larghezze": [46.0, 46.0], "altezze": [0.0, 0.0], "pareti_sx": true, "pareti_dx": true,
		"altezza_pareti": 25.0, "materiale": "metallo"}]}
	var pezzi := TraduciEditor.nastri(tav)
	_prova("nastro piatto: 2 pezzi surface (le due pareti corsia@sx e corsia@dx)",
		pezzi.size() == 2 and pezzi.all(func(p): return str(p.get("$type", "")) == "surface")
		and str(pezzi[0].get("name", "")) == "corsia@sx" and str(pezzi[1].get("name", "")) == "corsia@dx",
		str(pezzi.map(func(p): return str(p.get("name", "")))))
	var m := TraduciEditor.muri(tav)
	_prova("nastro piatto: muri(tavolo) senza muri scritti genera lo stesso i 2 muri (25 mm di altezza in VPU = 46,32)",
		m.size() == 2 and absf(float(m[0].get("height_top", 0.0)) - 25.0 * S) < 1e-3, "muri %d" % m.size())
	var f := TraduciEditor.forme(tav)
	print("  nastro piatto: %d forme: %s" % [f.size(), _testo_conta(_conta(f))])
	_prova("nastro piatto: forme d'urto generate (surface → linea/poligono)", f.size() > 0 and int(_conta(f).get("linea", 0)) > 0, _testo_conta(_conta(f)))
	# nastro SOLLEVATO (altezze > 0): diventa 1 rampa «<id>@rampa» coi punti alla quota del nastro
	var tav2 := {"nastri": [{"id": "salita", "nome": "Salita", "controllo": PackedVector2Array([Vector2(100, 500), Vector2(100, 300)]),
		"curvi": [false, false], "larghezze": [60.0, 40.0], "altezze": [0.0, 40.0], "pareti_sx": true, "pareti_dx": false,
		"altezza_pareti": 25.0, "materiale": "metallo", "stile": ""}]}
	var p2 := TraduciEditor.nastri(tav2)
	var r: Dictionary = p2[0] if p2.size() > 0 else {}
	print("  nastro sollevato: %d pezzo, %s altezza %.3f→%.3f, larghezza %.3f→%.3f, pareti %.3f/%.3f VPU" % [
		p2.size(), str(r.get("$type", "")), float(r.get("height_bottom", -1.0)), float(r.get("height_top", -1.0)),
		float(r.get("width_bottom", -1.0)), float(r.get("width_top", -1.0)),
		float(r.get("left_wall_height", -1.0)), float(r.get("right_wall_height", -1.0))])
	_prova("nastro sollevato: 1 pezzo ramp «salita@rampa», quota 0→40 mm, larghezza 60→40 mm, parete sx 25 mm e dx 0",
		p2.size() == 1 and str(r.get("$type", "")) == "ramp" and str(r.get("name", "")) == "salita@rampa"
		and absf(float(r.get("height_bottom", -1.0))) < 1e-3 and absf(float(r.get("height_top", -1.0)) - 40.0 * S) < 1e-3
		and absf(float(r.get("width_bottom", -1.0)) - 60.0 * S) < 1e-3 and absf(float(r.get("width_top", -1.0)) - 40.0 * S) < 1e-3
		and absf(float(r.get("left_wall_height", -1.0)) - 25.0 * S) < 1e-3 and absf(float(r.get("right_wall_height", -1.0))) < 1e-3, str(r))
	_prova("nastro sollevato: rampe(tavolo) lo comprende una volta sola",
		TraduciEditor.rampe(tav2).size() == 1, "rampe %d" % TraduciEditor.rampe(tav2).size())
	var f2 := TraduciEditor.forme(tav2)
	print("  nastro sollevato: %d forme: %s" % [f2.size(), _testo_conta(_conta(f2))])
	_prova("nastro sollevato: forme d'urto della rampa (pavimento a triangoli, pareti a linee, giunti)",
		int(_conta(f2).get("triangolo", 0)) > 0 and int(_conta(f2).get("linea", 0)) > 0
		and int(_conta(f2).get("filo", 0)) > 0, _testo_conta(_conta(f2)))
	# nastro già generato nel tavolo (rampa con da_nastro): non si duplica
	var tav3: Dictionary = tav2.duplicate(true)
	var rgen: Dictionary = r.duplicate(true)
	rgen.erase("$type")
	tav3["rampe"] = [{"id": "salita@rampa", "nome": "Salita", "da_nastro": "salita",
		"punti": [Vector3(100, 500, 0), Vector3(100, 300, 40)], "stile": "", "mezze": [[0.0, 30.0], [1.0, 20.0]], "solida": true}]
	_prova("nastro sollevato con la rampa già scritta nel tavolo (da_nastro): rampe() ne dà 1, non 2",
		TraduciEditor.rampe(tav3).size() == 1, "rampe %d" % TraduciEditor.rampe(tav3).size())


func _prova_lancio_corsia() -> void:
	var percorso := "res://addons/themelooh_pinball_studio/tavoli/benchmark/t1_semplice.tavolo"
	var tav := FileTavolo.leggi(percorso)
	# 1) il cancelletto del canale curvo (`tavolo["cancello"]`) è un gate a senso unico
	var ca := Vector2(tav["cancello"][0])
	var cb := Vector2(tav["cancello"][1])
	var lung_attesa := ca.distance_to(cb) * S
	var gc: Dictionary = {}
	for g in TraduciEditor.cancelli(tav):
		if str(g.get("name", "")) == "cancello_corsia":
			gc = g
	print("  corsia di lancio: gate «cancello_corsia» lungo %.2f VPU (%.1f mm), rotazione %.2f°, two_way %s" % [
		float(gc.get("length", -1.0)), float(gc.get("length", -1.0)) / S, float(gc.get("rotation", 0.0)), str(gc.get("two_way", "?"))])
	_prova("corsia di lancio: il cancelletto del canale diventa un gate a senso unico (lunghezza 44 mm = %.2f VPU, rotazione %.2f°)" % [lung_attesa, rad_to_deg((cb - ca).angle())],
		not gc.is_empty() and str(gc.get("$type", "")) == "gate" and not bool(gc.get("two_way", true))
		and absf(float(gc.get("length", 0.0)) - lung_attesa) < 1e-3
		and absf(float(gc.get("rotation", 0.0)) - rad_to_deg((cb - ca).angle())) < 1e-3, str(gc))
	# 2) mondo C++ del benchmark t1: il gate ferma chi arriva dal campo e lascia uscire chi arriva dal canale
	var r := _mondo_dati(tav)
	var f: FisicaVPX = r["fisica"]
	_prova("corsia di lancio t1: mondo C++ costruito (%s), niente saltati %s" % [f.perche_gdscript, str(r.get("saltati", {}))],
		f.mondo != null and (r.get("saltati", {}) as Dictionary).is_empty())
	var centro := (ca + cb) * 0.5 * S
	var tdir := ((cb - ca) * S).normalized()
	var passa := Vector2(tdir.y, -tdir.x)          # verso di passaggio del gate (dal canale al campo)
	var meta_gate := (ca.distance_to(cb) * 0.5) * S
	# pallina dal CAMPO verso il canale (senso -passa): deve essere fermata dal gate (non attraversa il varco)
	var b1: PallaVPX = f.nuova_pallina(Vector3(centro.x + passa.x * 60.0, centro.y + passa.y * 60.0, VS_PALLINA),
		Vector3(-passa.x * 800.0 * S / 100.0, -passa.y * 800.0 * S / 100.0, 0.0))
	var perp_min := 1e9
	for t in 1000:
		f.avanza_ms(1)
		var rel := (Vector2(b1.pos.x, b1.pos.y) - centro) / S
		if absf(rel.dot(tdir)) <= meta_gate:
			perp_min = minf(perp_min, rel.dot(passa))
	var f2: FisicaVPX = _mondo_dati(tav)["fisica"]
	# pallina dal CANALE verso il campo (senso +passa): deve uscire (superare il gate di oltre 100 mm)
	var b2: PallaVPX = f2.nuova_pallina(Vector3(centro.x - passa.x * 60.0, centro.y - passa.y * 60.0, VS_PALLINA),
		Vector3(passa.x * 800.0 * S / 100.0, passa.y * 800.0 * S / 100.0, 0.0))
	for t in 1000:
		f2.avanza_ms(1)
	var perp_fine := ((Vector2(b2.pos.x, b2.pos.y) - centro) / S).dot(passa)
	print("  cancelletto (varco largo %.1f mm): pallina dal campo verso il canale → distanza minima dal gate %.1f mm (raggio pallina 13,5: fermata); pallina dal canale verso il campo → %.1f mm oltre il gate (uscita)" % [
		meta_gate * 2.0, perp_min, perp_fine])
	_prova("cancelletto a senso unico: ferma la pallina che entra dal campo (distanza minima %.1f mm ≈ raggio 13,5) e lascia uscire quella del canale (%.1f mm oltre)" % [perp_min, perp_fine],
		perp_min >= 11.0 and perp_fine > 100.0)

	# 3) i 5 benchmark: molla tirata e rilasciata → la pallina esce dalla corsia ed entra nel campo di gioco; poi 10 s
	# senza palette finisce in basso e non resta incastrata
	var nomi := ["t1_semplice", "t2_medio", "t3_complesso", "t4_grafica", "t5_stress"]
	for nome in nomi:
		var tv := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome)
		var rv := _mondo_dati(tv)
		var fv: FisicaVPX = rv["fisica"]
		if fv.mondo == null or fv.molle.is_empty():
			_prova("benchmark %s: lancio (mondo C++ e molla)" % nome, false, str(rv.get("saltati", {})))
			continue
		var mo = fv.molle[0]
		var punta: float = mo.frame_end + mo.rest_pos * mo.frame_len
		var bb: PallaVPX = fv.nuova_pallina(Vector3((mo.x + mo.x2) * 0.5, punta - VS_PALLINA, VS_PALLINA))
		for t in 500:
			fv.avanza_ms(1)
		mo.pull_back()
		for t in 500:
			fv.avanza_ms(1)
		mo.fire_script()
		var vel_uscita := 0.0
		for t in 300:
			fv.avanza_ms(1)
			vel_uscita = maxf(vel_uscita, -bb.vel.y * VS_MM)
		for t in 1700:
			fv.avanza_ms(1)
		var p2 := Vector2(bb.pos.x / S, bb.pos.y / S)
		var v2 := bb.vel.length() * VS_MM
		var errore := ""
		for t in 10000:
			fv.avanza_ms(1)
			if is_nan(bb.pos.x) or is_nan(bb.pos.y):
				errore = "NaN a %d ms" % t
				break
		var pf := Vector2(bb.pos.x / S, bb.pos.y / S)
		var vf := bb.vel.length() * VS_MM
		var corsia_x := float(tv["lancio"]["corsia_x"])
		var dim: Vector2 = tv["dimensioni"]
		print("  benchmark %s: molla → pallina a %.1f mm/s, dopo 2 s in campo a (%.1f, %.1f) mm (corsia x>%.0f) vel %.1f mm/s; dopo 10 s senza palette a (%.1f, %.1f) mm, z %.2f, vel %.1f mm/s" % [
			nome, vel_uscita, p2.x, p2.y, corsia_x, v2, pf.x, pf.y, bb.pos.z, vf])
		_prova("benchmark %s: molla tirata e rilasciata → pallina a %.1f mm/s (lancio_max %.0f), dopo 2 s nel campo di gioco (%.1f, %.1f) mm" % [
			nome, vel_uscita, Parametri.f("lancio_max", 2300.0), p2.x, p2.y],
			errore == "" and vel_uscita > 0.85 * Parametri.f("lancio_max", 2300.0) and vel_uscita < 1.15 * Parametri.f("lancio_max", 2300.0)
			and p2.x < corsia_x - 20.0 and p2.y < 1000.0)
		_prova("benchmark %s: 10 s senza palette → pallina in basso (y %.1f mm ≥ %.1f = fondo %.0f − 25 mm), ferma (%.1f mm/s), non incastrata" % [
			nome, pf.y, dim.y - 25.0, dim.y, vf],
			errore == "" and pf.y >= dim.y - 25.0 and vf < 40.0 and pf.x < corsia_x)


# ================================================================================================================
# F16 (21/12/2026): LA GRAVITÀ/PENDENZA PROPRIA DEL TAVOLO DISEGNATO ARRIVA AL MOTORE VPX.
# Tavolo minimo inclinato senza ostacoli: pallina ferma in alto, lasciata andare; si misura nei DUE motori (vecchio
# TavoloFisico e mondo C++ da TraduciEditor.dati_motore) la distanza percorsa dopo 0,5 s e 1,0 s con fisica.gravita
# 950 (predefinito) e 1400 (valore proprio del tavolo). In VUPIICS la pallina rotola sul piano (5/7 della gravità
# lungo il piano, sfera piena): la pendenza passata a fisica_tavolo è l'inverso di quella formula, tenendo la forza
# di gravità predefinita di VUPIICS. Il residuo ~3% del motore dell'editor è il suo smorzamento lineare di Godot.
static func _tavolo_inclinato(gravita) -> Dictionary:
	var t := {"raggio_pallina": 13.5, "dimensioni": Vector2(600, 1200), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 1150), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancello": [Vector2(590.0, 0.0), Vector2(590.0, 1.0)], "bumper": [], "fionde": [], "bersagli": [],
		"buche": [], "rampe": [], "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0}
	if gravita != null:
		t["fisica"] = {"gravita": float(gravita)}
	return t


## Distanze (mm) dopo 0,5 s e 1,0 s nel VECCHIO motore (TavoloFisico): pallina creata ferma con _nuova_pallina (senza
## il teletrasporto di genera_pallina, che si applica un passo dopo e sposterebbe di un passo il tempo di partenza).
func _distanze_editor(tav: Dictionary) -> Array:
	var t := TavoloFisico.new(tav)
	add_child(t)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: Pallina = t._nuova_pallina(Vector2(300, 100))
	var y0 := b.global_position.y
	var passi := int(round(0.5 * Engine.physics_ticks_per_second))
	for i in passi:
		await get_tree().physics_frame
	var y05 := b.global_position.y
	for i in passi:
		await get_tree().physics_frame
	var y10 := b.global_position.y
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return [y05 - y0, y10 - y0]


## Distanze (mm) dopo 0,5 s e 1,0 s nel MONDO C++ costruito da TraduciEditor.dati_motore (pallina ferma sul piano).
static func _distanze_vpx(tav: Dictionary) -> Array:
	var r := CaricaVPX.da_info(TraduciEditor.dati_motore(tav))
	var f: FisicaVPX = r["fisica"]
	if f == null or f.mondo == null:
		return []
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 100.0 * S, VS_PALLINA))
	var y0 := b.pos.y / S
	for i in 500:
		f.avanza_ms(1)
	var y05 := b.pos.y / S
	for i in 500:
		f.avanza_ms(1)
	var y10 := b.pos.y / S
	return [y05 - y0, y10 - y0]


func _prova_gravita() -> void:
	var fis_prima: Dictionary = Parametri.fisica_tavolo
	# 0) E12a: un tavolo senza «tavola_fisica_vpx» e senza «fisica» prende i predefiniti del tavolo NUOVO di VUPIICS
	# (blankTable.vpz: pendenze 5/10, difficoltà 0,2 → 6,0°; gravità 1,762985), non la gravità di config/gioco.cfg.
	# Un tavolo con `fisica.gravita` (misurata in VPX) tiene il valore vecchio (pendenza dalla formula di F16).
	var g_cfg := Parametri.f("gravita", 950.0)
	var d_cfg := TraduciEditor.dati_fisica_tavolo({})
	var d_esplicito := TraduciEditor.dati_fisica_tavolo({"fisica": {"gravita": g_cfg}})
	var f_def: Dictionary = MotoreVPX.fisica_tavolo({})
	_prova("gravità tavolo: senza campi il tavolo disegnato usa i predefiniti del tavolo nuovo di VUPIICS (blankTable.vpz: 5/10, difficoltà 0,2 → %.4f°, gravità %.7f); MotoreVPX.fisica_tavolo({}) (PinTable di codice) resta 4,5/6 → %.4f°" % [
		lerpf(5.0, 10.0, 0.2), float(d_cfg.get("gravity", 0.0)), float(f_def.get("pendenza_gradi", 0.0))],
		is_equal_approx(float(d_cfg.get("angle_tilt_min", 0.0)), 5.0)
		and is_equal_approx(float(d_cfg.get("angle_tilt_max", 0.0)), 10.0)
		and is_equal_approx(float(d_cfg.get("difficulty", 0.0)), 0.2)
		and is_equal_approx(float(d_cfg.get("gravity", 0.0)), 1.7629847526550293)
		and is_equal_approx(float(f_def.get("pendenza_gradi", 0.0)), 4.8)
		and absf(lerpf(float(d_cfg.get("angle_tilt_min", 0.0)), float(d_cfg.get("angle_tilt_max", 0.0)), 0.2) - 6.0) < 1e-6)
	_prova("gravità tavolo: un tavolo con fisica.gravita = %.1f mm/s² tiene la pendenza vecchia (%.4f°), diversa dal predefinito" % [
		g_cfg, float(d_esplicito.get("angle_tilt_min", 0.0))],
		absf(float(d_esplicito.get("angle_tilt_min", 0.0)) - float(d_cfg.get("angle_tilt_min", 0.0))) > 0.5
		and is_equal_approx(float(d_esplicito.get("angle_tilt_max", 0.0)), float(d_esplicito.get("angle_tilt_min", 0.0))))
	# 1) due gravità: 950 (predefinito) e 1400 (valore proprio del tavolo)
	for g in [950.0, 1400.0]:
		var tav := _tavolo_inclinato(g)
		var fis_vpx := MotoreVPX.fisica_tavolo(TraduciEditor.dati_fisica_tavolo(tav))
		var ds_v := _distanze_vpx(tav)
		var ds_e: Array = await _distanze_editor(tav)
		print("  gravità %.0f mm/s²: VPX pendenza %.4f° forza %.5f gravita %s | distanze 0,5 s e 1,0 s: EDITOR %.2f / %.2f mm, VPX %.2f / %.2f mm" % [
			g, float(fis_vpx.get("pendenza_gradi", 0.0)), float(fis_vpx.get("gravita_forza", 0.0)), str(fis_vpx.get("gravita", [])),
			float(ds_e[0]) if ds_e.size() > 0 else -1.0, float(ds_e[1]) if ds_e.size() > 1 else -1.0,
			float(ds_v[0]) if ds_v.size() > 0 else -1.0, float(ds_v[1]) if ds_v.size() > 1 else -1.0])
		var scarto := maxf(absf(float(ds_v[0]) - float(ds_e[0])) / maxf(0.001, float(ds_v[0])),
			absf(float(ds_v[1]) - float(ds_e[1])) / maxf(0.001, float(ds_v[1]))) if ds_v.size() == 2 and ds_e.size() == 2 else 99.0
		_prova("gravità %.0f mm/s²: mondo C++ costruito, pendenza propria (%.3f°) e distanze dei due motori entro il 3%% (scarto massimo %.2f%%)" % [
			g, float(fis_vpx.get("pendenza_gradi", 0.0)), scarto * 100.0],
			ds_v.size() == 2 and ds_e.size() == 2 and absf(float(fis_vpx.get("pendenza_gradi", 0.0))) > 0.01
			and scarto <= 0.03 and float(ds_e[0]) > 50.0)
	# 2) il valore proprio del tavolo cambia davvero la pendenza passata al motore
	var p950 := float(TraduciEditor.dati_fisica_tavolo(_tavolo_inclinato(950.0)).get("angle_tilt_min", 0.0))
	var p1400 := float(TraduciEditor.dati_fisica_tavolo(_tavolo_inclinato(1400.0)).get("angle_tilt_min", 0.0))
	_prova("gravità del tavolo: 1400 mm/s² dà una pendenza maggiore di 950 (%.3f° > %.3f°)" % [p1400, p950], p1400 > p950 + 1.0)
	Parametri.fisica_tavolo = fis_prima


# ================================================================================================================
# F4d (16/12/2026): UN TAVOLO DISEGNATO NELL'EDITOR GIOCA COL MOTORE VPX.
# Carica il tavolo benchmark con motore_fisico = "vpx" nel gioco VERO (scenes/main.tscn, la stessa scena di GIOCA),
# lancia la pallina col comando del giocatore (azione «lancio», lo stesso gestore dell'input di main.gd), tiene premute
# a tempo le palette (Comandi.premuto in TavoloVPX legge Input.is_action_pressed) e conta punteggio, eventi per tipo
# (coi nomi dei pezzi dell'editor) e palline perse.
#
# F17b (16/12/2026): la partita casuale di 20 s dipende dalla traiettoria caotica (con le opzioni di VUPIICS la pallina
# non tocca più per caso un bumper): la copertura di OGNI tipo di pezzo si prova con un TIRO DIRETTO (_tiri_diretti_vpx),
# la partita casuale resta come prova di gioco vero (nessun id estraneo, punti, palette, palline perse, eventi di
# almeno 2 tipi).
func _apri_partita_vpx(nome: String) -> Dictionary:
	var tav := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome)
	return await _apri_partita_vpx_tavolo(tav)


func _apri_partita_vpx_tavolo(tav: Dictionary) -> Dictionary:
	tav["motore_fisico"] = "vpx"
	# F16: questo collaudo F4d prova le MECCANICHE di gioco (punteggio, eventi, palette, scarico) su tavoli disegnati
	# per la gravità predefinita di VUPIICS (pendenza 4,8°, forza 0,97·1,81751 → pallina che rotola 568,8 mm/s²).
	# Da F16 un tavolo senza «fisica» prende la gravità dell'editor (config/gioco.cfg: 795 mm/s²): il tiro pieno fa il
	# giro e va nello scarico senza toccare i pezzi. Si dà qui ai benchmark la gravità con cui sono stati disegnati; la
	# gravità propria del tavolo e quella di config si provano in _prova_gravita.
	if not tav.get("fisica") is Dictionary:
		tav["fisica"] = {}
	if not (tav["fisica"] as Dictionary).has("gravita") and not (tav["fisica"] as Dictionary).has("pendenza_gradi"):
		var def: Dictionary = MotoreVPX.fisica_tavolo({})
		# i due campi esatti della tavola nuova di VUPIICS (pendenza 4,8°, forza 0,97·1,81751): stessa gravità di prima
		(tav["fisica"] as Dictionary)["pendenza_gradi"] = float(def.get("pendenza_gradi", 0.0))
		(tav["fisica"] as Dictionary)["gravita_forza"] = float(def.get("gravita_forza", 0.0))
	var f := ProjectSettings.globalize_path("user://traduci_partita_vpx.tavolo")
	FileTavolo.salva(tav, f, false)
	Parametri.argomenti["tavolo_file"] = f
	Parametri.argomenti["partita"] = "1"
	var m = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	for i in 10:
		await get_tree().process_frame
	await get_tree().physics_frame
	var t = m.tavolo
	return {"m": m, "t": t}

## E12a (20/12/2026): PARTITA AUTOMATICA COL MOTORE VPX E I PREDEFINITI DEL TAVOLO DISEGNATO (nessuna fisica iniettata:
## vale TraduciEditor.tavola_fisica_vpx coi predefiniti di VUPIICS). Si guarda che la pallina esca dalla corsia ed entri
## nel campo, che tocchi i pezzi (eventi oltre lancio/ricaduta) e che il punteggio salga.
func _partita_auto_vpx(nome: String, secondi: float, seme: int) -> Dictionary:
	var tav := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome)
	tav["motore_fisico"] = "vpx"
	var f := ProjectSettings.globalize_path("user://traduci_partita_auto_vpx_%s.tavolo" % nome)
	FileTavolo.salva(tav, f, false)
	Parametri.argomenti["tavolo_file"] = f
	Parametri.argomenti["gioca"] = "1"
	Parametri.argomenti.erase("partita")
	# E12a: partita ripetibile — seme dei numeri casuali di Godot e stato del generatore della fisica (mwc64x) come
	# all'avvio di VUPIICS. Senza questo, lo stato del C++ dipende dalle prove già girate nello stesso processo.
	seed(seme)
	var appoggio = ClassDB.instantiate("MotoreVPX")
	appoggio.imposta_seme(4077358422479273989)
	var m = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	for i in 10:
		await get_tree().process_frame
	await get_tree().physics_frame
	var t = m.tavolo
	var conta := {}
	m.tavolo.evento.connect(func(tipo: String, _id: String, _p: Vector2):
		conta[tipo] = int(conta.get(tipo, 0)) + 1)
	var corsia_x := float(tav["lancio"]["corsia_x"])
	var dim: Vector2 = tav["dimensioni"]
	var entra := false
	var t0: float = m.tavolo.t_gioco
	while m.tavolo.t_gioco - t0 < secondi:
		await get_tree().physics_frame
		if t.fisica != null:
			for vb in t.fisica.palline:
				var px: float = vb.pos.x / TraduciEditor.VPU_PER_MM
				var py: float = vb.pos.y / TraduciEditor.VPU_PER_MM
				if px < corsia_x - 30.0 and py < dim.y - 100.0:
					entra = true
	var punti: int = m.regole.punti
	var errore := str(t.errore)
	var eventi_gioco := 0
	for k in conta:
		if not str(k) in ["lancio", "ricaduta"]:
			eventi_gioco += int(conta[k])
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Parametri.argomenti.erase("tavolo_file")
	Parametri.argomenti.erase("gioca")
	return {"punti": punti, "entra": entra, "eventi_gioco": eventi_gioco, "eventi": conta, "errore": errore}

## Chiude la scena di gioco aperta da _apri_partita_vpx (libera il nodo e toglie gli argomenti della prova).
func _chiudi_partita_vpx(m) -> void:
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Parametri.argomenti.erase("tavolo_file")
	Parametri.argomenti.erase("partita")

func _partita_vpx(nome: String, secondi: float) -> Dictionary:
	var d := await _apri_partita_vpx(nome)
	var m = d["m"]
	var t = d["t"]
	var motore := str(t.descrizione_motore()) if t != null else ""
	var conta := {}
	var conta_id := {}
	var perse := [0]
	var palette_mosse := [false]
	m.tavolo.evento.connect(func(tipo: String, id: String, _p: Vector2):
		conta[tipo] = int(conta.get(tipo, 0)) + 1
		conta_id[tipo + ":" + id] = int(conta_id.get(tipo + ":" + id, 0)) + 1)
	m.tavolo.pallina_persa.connect(func(_b, _r): perse[0] += 1)
	# comandi del giocatore: tasto LANCIO (evento azione, come la tastiera) tenuto ~0,75 s e poi lasciato; palette a tempo
	var tenuto := 0
	var passo := 0
	var t0: float = m.tavolo.t_gioco
	while m.tavolo.t_gioco - t0 < secondi:
		await get_tree().physics_frame
		passo += 1
		if m.tavolo.pallina_in_corsia != null and tenuto == 0:
			var ev := InputEventAction.new()
			ev.action = "lancio"
			ev.pressed = true
			m._unhandled_input(ev)
			tenuto = 1
		elif tenuto > 0:
			tenuto += 1
			if tenuto >= 45:
				var ev2 := InputEventAction.new()
				ev2.action = "lancio"
				ev2.pressed = false
				m._unhandled_input(ev2)
				tenuto = 0
		var fase := passo % 45
		if fase < 8:
			Input.action_press("paletta_sx")
			Input.action_release("paletta_dx")
		elif fase < 16:
			Input.action_press("paletta_dx")
			Input.action_release("paletta_sx")
		else:
			Input.action_release("paletta_sx")
			Input.action_release("paletta_dx")
		for id in t._palette_vpx:
			var pv = t._palette_vpx[id]
			if absf(pv.angle_cur - pv.angle_start) > 0.1:
				palette_mosse[0] = true
	Input.action_release("paletta_sx")
	Input.action_release("paletta_dx")
	var punti: int = m.regole.punti
	var incastri: int = m.tavolo.incastri
	var errore := str(t.errore)
	await _chiudi_partita_vpx(m)
	return {"motore": motore, "errore": errore, "punti": punti, "eventi": conta, "eventi_id": conta_id,
		"perse": perse[0], "palette_mosse": palette_mosse[0], "incastri": incastri}


## F17b (16/12/2026): geometria di un TIRO DIRETTO contro un pezzo di un tavolo DISEGNATO (vale per qualunque tavolo:
## nessun id o nome scritto qui, la direzione si ricava dalla geometria del pezzo, la stessa che TraduciEditor traduce
## nei pezzi di VUPIICS):
##  - bumper: cerchio al centro `pos`, la pallina arriva dal lato del centro del tavolo (raggio `raggio`);
##  - bersaglio: rettangolo ruotato di `angolo`; la faccia che manda l'evento è il +y locale (normale_bersaglio);
##  - spinner: asse lungo `angolo`; la lamina di VUPIICS ha normale (−sin, cos), la pallina arriva da lì;
##  - sensore: rettangolo `pos` + `dim`, la pallina lo attraversa nel verso di `dir` (conta solo in quel verso);
##  - fionda: triangolo; lato attivo quello che chiude da `punti[2]` a `punti[0]`, normale esterna (normale_fionda).
## Restituisce posizione del centro della pallina, direzione e velocità (mm/s) verso il pezzo e distanza del centro dal
## punto d'urto: la superficie della pallina parte a TIRO_DAVANTI mm dal pezzo.
const TIRO_DAVANTI := 30.0         # mm fra la superficie della pallina e il pezzo
const TIRO_VELOCITA := 1000.0      # mm/s della pallina verso il pezzo

static func _tiro_diretto(tav: Dictionary, e: Dictionary, gruppo: String) -> Dictionary:
	var r := float(tav.get("raggio_pallina", 13.5))
	var dim: Vector2 = tav.get("dimensioni", Vector2(600.0, 1000.0))
	var centro := Vector2(float(tav.get("centro_x", dim.x * 0.5)), dim.y * 0.5)
	var punto := Vector2(e.get("pos", Vector2.ZERO))
	var verso := Vector2.ZERO        # direzione del viaggio: dalla pallina VERSO il pezzo
	var sporgenza := 0.0             # quanto il pezzo sporge dal suo punto di riferimento lungo il viaggio
	match gruppo:
		"bumper":
			verso = (punto - centro).normalized()
			if verso == Vector2.ZERO:
				verso = Vector2(0.0, -1.0)
			sporgenza = float(e.get("raggio", 25.0))
		"bersagli":
			var faccia := Vector2(0.0, 1.0).rotated(float(e.get("angolo", 0.0)))
			verso = -faccia
			sporgenza = absf(Vector2(e.get("dim", Vector2(24.0, 8.0))).y) * 0.5
		"spinner":
			var ang := float(e.get("angolo", 0.0))
			var asse := Vector2(cos(ang), sin(ang))
			verso = Vector2(asse.y, -asse.x)          # −normale della lamina: (sin, −cos)
		"sensori":
			var dir := Vector2(e.get("dir", Vector2.ZERO))
			verso = dir.normalized() if dir != Vector2.ZERO else Vector2(0.0, 1.0)
			var d := Vector2(e.get("dim", Vector2(36.0, 8.0)))
			sporgenza = absf(d.x * verso.x) * 0.5 + absf(d.y * verso.y) * 0.5
		"fionde":
			var fi: Array = e.get("punti", [])
			if fi.size() < 3:
				return {}
			var a: Vector2 = fi[0]
			var b: Vector2 = fi[2]
			punto = (a + b) * 0.5
			var dd := b - a
			var n := Vector2(dd.y, -dd.x).normalized()
			var cen := Vector2.ZERO
			for q in fi:
				cen += q
			cen /= float(fi.size())
			if n.dot(punto - cen) < 0.0:
				n = -n
			verso = -n            # dalla parte esterna del lato attivo verso il triangolo
		_:
			return {}
	var distanza := sporgenza + r + TIRO_DAVANTI
	return {"pos": punto - verso * distanza, "dir": verso, "vel": verso * TIRO_VELOCITA, "distanza": distanza}


## E10 (19/12/2026): tavolo minimo per le prove di gioco dei pezzi (scatola di 4 muri + tutti i gruppi vuoti che il
## gioco si aspetta). Nessun numero o nome scritto apposta per un tavolo: è solo un campo di prova.
static func _tavolo_di_prova() -> Dictionary:
	var t := _scatola()
	t["raggio_pallina"] = 13.5
	t["dimensioni"] = Vector2(600, 900)
	t["lancio"] = {"pos": Vector2(550, 800), "corsia_x": 520.0}
	t["paletta_angoli"] = Vector2(0.5, -0.5)
	t["palette"] = []
	t["bumper"] = []
	t["fionde"] = []
	t["bersagli"] = []
	t["passaggi"] = []
	t["buche"] = []
	t["rampe"] = []
	t["sensori"] = []
	t["cancello"] = [Vector2(590, 0), Vector2(590, 1)]
	t["porte"] = []
	t["kickback"] = []
	t["spinner"] = []
	t["cancelli"] = []
	t["elastici"] = []
	return t


## E10 (19/12/2026): i pezzi dell'editor col motore VPX nel gioco VERO (scenes/main.tscn): ogni prova usa il tavolo di
## prova col solo pezzo che serve, una pallina creata con `genera_pallina` (l'API del motore) e guarda gli eventi del
## gioco e la velocità/posizione della pallina.
func _prova_giochi_vpx() -> void:
	# ---- 1) BUCA «tiene»: prende la pallina, il gioco la calcia dopo il tempo con uscita_dir/uscita_vel
	var t1 := _tavolo_di_prova()
	t1["buche"] = [{"id": "buca_1", "pos": Vector2(250, 350), "raggio": 14.0, "tipo": "tiene", "tempo": 0.3,
		"uscita_dir": Vector2(0, -1), "uscita_vel": 650.0, "uscita": Vector2(250, 350)}]
	var d1 := await _apri_partita_vpx_tavolo(t1)
	var m1 = d1["m"]
	var g1: TavoloVPX = d1["t"]
	var ev1: Array = []
	g1.evento.connect(func(tipo: String, id: String, _p): ev1.append([g1.t_gioco, tipo, id]))
	g1.togli_tutte()
	var b1: Pallina = g1.genera_pallina(Vector2(250, 315), Vector2(0, 300))
	var t0 := g1.t_gioco
	var vel_su := 0.0
	var venuta := -1.0
	var uscita_t := -1.0
	while g1.t_gioco - t0 < 2.0:
		await get_tree().physics_frame
		for e in ev1:
			if str(e[1]) == "buca" and str(e[2]) == "buca_1" and venuta < 0.0:
				venuta = float(e[0]) - t0
		if venuta >= 0.0 and is_instance_valid(b1):
			var vv: Vector2 = g1.velocita_pallina(b1)
			if vv.y < -50.0:
				vel_su = maxf(vel_su, -vv.y)
				if uscita_t < 0.0:
					uscita_t = g1.t_gioco - t0
		if vel_su > 0.0 and uscita_t >= 0.0 and g1.t_gioco - t0 > uscita_t + 0.25:
			break
	print("  gioco VPX buca tiene: evento a %.3f s, calcio a %.3f s, velocità in su %.1f mm/s, pallina a (%.1f, %.1f)" % [
		venuta, uscita_t, vel_su, b1.global_position.x if is_instance_valid(b1) else -1.0, b1.global_position.y if is_instance_valid(b1) else -1.0])
	_prova("gioco VPX buca «tiene»: la pallina entra (evento buca), il gioco la calcia verso l'alto a ~650 mm/s",
		venuta >= 0.0 and vel_su > 585.0 and vel_su < 760.0 and uscita_t >= 0.2)
	await _chiudi_partita_vpx(m1)

	# ---- 2) BUCA «passaggio»: sotto il piano fino a uscita, eventi passaggio_entrata / passaggio_uscita
	var t2 := _tavolo_di_prova()
	t2["buche"] = [{"id": "buca_p", "pos": Vector2(250, 300), "raggio": 14.0, "tipo": "passaggio", "tempo": 1.0,
		"uscita_dir": Vector2(0, -1), "uscita_vel": 500.0, "uscita": Vector2(250, 600), "passaggio": "p1"}]
	t2["passaggi"] = [{"id": "p1", "percorso": PackedVector2Array([Vector2(250, 300), Vector2(250, 600)]),
		"uscita": Vector2(250, 600), "uscita_dir": Vector2(0, -1), "uscita_vel": 500.0, "variazione": 0.0,
		"vel_interna": 1000.0, "uscita_livello": 0}]
	var d2 := await _apri_partita_vpx_tavolo(t2)
	var m2 = d2["m"]
	var g2: TavoloVPX = d2["t"]
	var ev2: Array = []
	g2.evento.connect(func(tipo: String, id: String, _p): ev2.append([g2.t_gioco, tipo, id]))
	g2.togli_tutte()
	var b2: Pallina = g2.genera_pallina(Vector2(250, 265), Vector2(0, 300))
	var t0b := g2.t_gioco
	var v_entr := -1.0
	var v_usc := -1.0
	var usc_pos := Vector2.ZERO
	var usc_vel := 0.0
	var visibile_uscita := false
	var nascosta_in_viaggio := false
	while g2.t_gioco - t0b < 2.0:
		await get_tree().physics_frame
		if is_instance_valid(b2) and b2.nascosta:
			nascosta_in_viaggio = true
		for e in ev2:
			if str(e[1]) == "passaggio_entrata" and str(e[2]) == "buca_p" and v_entr < 0.0:
				v_entr = float(e[0]) - t0b
			if str(e[1]) == "passaggio_uscita" and str(e[2]) == "p1" and v_usc < 0.0:
				v_usc = float(e[0]) - t0b
				visibile_uscita = not b2.nascosta
				usc_pos = b2.global_position
				usc_vel = g2.velocita_pallina(b2).length()
		if v_usc >= 0.0:
			break
	print("  gioco VPX buca passaggio: entrata %.3f s (nascosta in viaggio %s), uscita %.3f s a (%.1f, %.1f) velocità %.1f mm/s, visibile %s" % [
		v_entr, str(nascosta_in_viaggio), v_usc, usc_pos.x, usc_pos.y, usc_vel, str(visibile_uscita)])
	_prova("gioco VPX buca «passaggio»: sparisce, eventi passaggio_entrata e passaggio_uscita (~0,3 s), riappare a uscita visibile a ~500 mm/s",
		v_entr >= 0.0 and v_usc >= 0.0 and absf((v_usc - v_entr) - 0.3) < 0.1 and nascosta_in_viaggio
		and visibile_uscita and usc_pos.distance_to(Vector2(250, 600)) < 25.0 and usc_vel > 400.0 and usc_vel < 580.0)
	await _chiudi_partita_vpx(m2)

	# ---- 3) BUCA «cannone»: tiene la pallina, la canna punta a destra, il tasto di lancio (spara_cannoni) la spara
	var t3 := _tavolo_di_prova()
	t3["buche"] = [{"id": "can", "pos": Vector2(250, 350), "raggio": 14.0, "tipo": "cannone", "tempo": 5.0,
		"angolo_a": 0.0, "angolo_b": 0.0, "periodo": 4.0, "uscita_dir": Vector2(0, 1), "uscita_vel": 600.0,
		"uscita": Vector2(250, 350)}]
	var d3 := await _apri_partita_vpx_tavolo(t3)
	var m3 = d3["m"]
	var g3: TavoloVPX = d3["t"]
	var ev3: Array = []
	g3.evento.connect(func(tipo: String, id: String, _p): ev3.append([g3.t_gioco, tipo, id]))
	g3.togli_tutte()
	var b3: Pallina = g3.genera_pallina(Vector2(250, 310), Vector2(0, 300))
	var t0c := g3.t_gioco
	var caricato := false
	var sparato := false
	var chiamato_sparo := false
	var vel_can := Vector2.ZERO
	while g3.t_gioco - t0c < 1.0:
		await get_tree().physics_frame
		for e in ev3:
			if str(e[1]) == "buca" and str(e[2]) == "can" and not chiamato_sparo:
				chiamato_sparo = true
				caricato = g3.cannone_carico()
				g3.spara_cannoni()
		if caricato and not sparato:
			for e in ev3:
				if str(e[1]) == "cannone" and str(e[2]) == "can":
					sparato = true
					vel_can = g3.velocita_pallina(b3)
		if sparato:
			break
	print("  gioco VPX buca cannone: carica %s, cannone_carico() %s, sparo %s, velocità (%.1f, %.1f) mm/s" % [
		str(caricato), str(g3.cannone_carico()), str(sparato), vel_can.x, vel_can.y])
	_prova("gioco VPX buca «cannone»: la pallina è carica (cannone_carico vero), il lancio la spara a destra a ~600 mm/s con evento cannone",
		caricato and sparato and absf(vel_can.x - 600.0) < 80.0 and absf(vel_can.y) < 80.0)
	await _chiudi_partita_vpx(m3)

	# ---- 4) KICKBACK: armato calcia in su a ~kickback (1500 mm/s), poi spento lascia passare, riacceso ricaccia
	var t4 := _tavolo_di_prova()
	t4["kickback"] = [{"id": "kb", "pos": Vector2(250, 350), "dim": Vector2(40, 12)}]
	var d4 := await _apri_partita_vpx_tavolo(t4)
	var m4 = d4["m"]
	var g4: TavoloVPX = d4["t"]
	var ev4: Array = []
	g4.evento.connect(func(tipo: String, id: String, _p): ev4.append([g4.t_gioco, tipo, id]))
	g4.togli_tutte()
	var b4: Pallina = g4.genera_pallina(Vector2(250, 300), Vector2(0, 400))
	var t0d := g4.t_gioco
	var kick_ev := 0
	var vel_kick := 0.0
	while g4.t_gioco - t0d < 1.0:
		await get_tree().physics_frame
		var vv: Vector2 = g4.velocita_pallina(b4)
		if vv.y < -100.0:
			vel_kick = maxf(vel_kick, -vv.y)
		kick_ev = 0
		for e in ev4:
			if str(e[1]) == "kickback" and str(e[2]) == "kb":
				kick_ev += 1
		if kick_ev >= 1 and vel_kick > 0.0 and g4.t_gioco - t0d > 0.3:
			break
	# seconda pallina, kickback spento: deve passare oltre senza evento né calcio
	var ev_prima := kick_ev
	var t_dopo_prima := g4.t_gioco
	g4.togli_tutte()
	var b4b: Pallina = g4.genera_pallina(Vector2(250, 300), Vector2(0, 400))
	var t0e := g4.t_gioco
	var y_passata := 0.0
	while g4.t_gioco - t0e < 0.8:
		await get_tree().physics_frame
		if is_instance_valid(b4b):
			y_passata = b4b.global_position.y
	var ev_durante := 0
	for e in ev4:
		if str(e[1]) == "kickback" and str(e[2]) == "kb" and float(e[0]) > t_dopo_prima:
			ev_durante += 1
	# terza pallina, riacceso da accendi_kickback (come fa il gioco a inizio partita): calcia di nuovo
	var t_dopo_seconda := g4.t_gioco
	g4.togli_tutte()
	g4.accendi_kickback("kb")
	await get_tree().physics_frame
	var b4c: Pallina = g4.genera_pallina(Vector2(250, 300), Vector2(0, 400))
	var t0f := g4.t_gioco
	var vel_kick2 := 0.0
	while g4.t_gioco - t0f < 1.0:
		await get_tree().physics_frame
		var vv2: Vector2 = g4.velocita_pallina(b4c)
		if vv2.y < -100.0:
			vel_kick2 = maxf(vel_kick2, -vv2.y)
		if vel_kick2 > 0.0 and g4.t_gioco - t0f > 0.3:
			break
	var kick_dopo := 0
	for e in ev4:
		if str(e[1]) == "kickback" and str(e[2]) == "kb" and float(e[0]) > t_dopo_seconda:
			kick_dopo += 1
	print("  gioco VPX kickback: 1ª pallina evento %d, velocità %.1f mm/s; 2ª (spento) y %.1f mm (oltre il kickback a 350), eventi dopo %d; 3ª (riacceso) evento %d, velocità %.1f mm/s" % [
		ev_prima, vel_kick, y_passata, ev_durante, kick_dopo, vel_kick2])
	_prova("gioco VPX kickback: armato calcia in su a ~1500 mm/s con evento kickback; spento lascia passare la pallina; riacceso ricaccia",
		ev_prima == 1 and absf(vel_kick - 1500.0) < 150.0 and y_passata > 430.0 and ev_durante == 0
		and kick_dopo == 1 and absf(vel_kick2 - 1500.0) < 150.0)
	await _chiudi_partita_vpx(m4)

	# ---- 5) BERSAGLIO A MOLLA: colpito sulla faccia, il gioco respinge la pallina a ~spinta_molla (760 mm/s)
	var t5 := _tavolo_di_prova()
	t5["bersagli"] = [{"id": "bm", "pos": Vector2(250, 350), "angolo": 0.0, "dim": Vector2(24, 8),
		"abbattibile": false, "molla": true}]
	var d5 := await _apri_partita_vpx_tavolo(t5)
	var m5 = d5["m"]
	var g5: TavoloVPX = d5["t"]
	var ev5: Array = []
	g5.evento.connect(func(tipo: String, id: String, _p): ev5.append([g5.t_gioco, tipo, id]))
	g5.togli_tutte()
	var b5: Pallina = g5.genera_pallina(Vector2(250, 395), Vector2(0, -400))
	var t0g := g5.t_gioco
	var colpito_m := false
	var vel_molla := 0.0
	while g5.t_gioco - t0g < 1.0:
		await get_tree().physics_frame
		for e in ev5:
			if str(e[1]) == "bersaglio" and str(e[2]) == "bm":
				colpito_m = true
		if colpito_m:
			var vv: Vector2 = g5.velocita_pallina(b5)
			vel_molla = maxf(vel_molla, vv.y)
			if vel_molla > 700.0:
				break
	print("  gioco VPX bersaglio a molla: colpito %s, velocità verso il basso %.1f mm/s (spinta_molla %.1f)" % [
		str(colpito_m), vel_molla, Parametri.f("spinta_molla", 760.0)])
	_prova("gioco VPX bersaglio a molla: colpito, la pallina respinta lungo la faccia a ~760 mm/s",
		colpito_m and absf(vel_molla - Parametri.f("spinta_molla", 760.0)) < 120.0)
	await _chiudi_partita_vpx(m5)

	# ---- 6) SENSORI col verso: contano solo nel verso di dir; con dir zero da tutte e due le parti
	var t6 := _tavolo_di_prova()
	t6["sensori"] = [{"id": "se", "pos": Vector2(250, 350), "dim": Vector2(60, 8), "dir": Vector2(0, 1)}]
	var d6 := await _apri_partita_vpx_tavolo(t6)
	var m6 = d6["m"]
	var g6: TavoloVPX = d6["t"]
	var n6 := [0]
	g6.evento.connect(func(tipo: String, id: String, _p):
		if tipo == "sensore" and id == "se":
			n6[0] += 1)
	g6.togli_tutte()
	g6.genera_pallina(Vector2(250, 300), Vector2(0, 300))      # scende: conta
	var t0h := g6.t_gioco
	while g6.t_gioco - t0h < 0.5:
		await get_tree().physics_frame
	var n_giu: int = int(n6[0])
	g6.togli_tutte()
	n6[0] = 0
	g6.genera_pallina(Vector2(250, 400), Vector2(0, -300))     # sale: NON conta (dir verso il basso)
	var t0i := g6.t_gioco
	while g6.t_gioco - t0i < 0.5:
		await get_tree().physics_frame
	var n_su: int = int(n6[0])
	print("  gioco VPX sensore dir (0,1): pallina che scende → eventi %d; pallina che sale → eventi %d" % [n_giu, n_su])
	_prova("gioco VPX sensore con «dir»: conta solo nel verso scelto (scendendo sì, salendo no)", n_giu >= 1 and n_su == 0)
	await _chiudi_partita_vpx(m6)

	# ---- 7) PORTA A BARRA nel gioco: chiusa ferma, aperta (imposta_solido) passa
	var t7 := _tavolo_di_prova()
	t7["porte"] = [{"id": "barra", "stile": "barra", "aperta": false, "apre_con": "missioni",
		"punti": PackedVector2Array([Vector2(150, 400), Vector2(350, 400)])}]
	var d7 := await _apri_partita_vpx_tavolo(t7)
	var m7 = d7["m"]
	var g7: TavoloVPX = d7["t"]
	g7.togli_tutte()
	var b7: Pallina = g7.genera_pallina(Vector2(250, 330), Vector2(0, 400))
	var t0j := g7.t_gioco
	var max_y7 := 0.0
	while g7.t_gioco - t0j < 0.5:
		await get_tree().physics_frame
		max_y7 = maxf(max_y7, b7.global_position.y)
	var chiusa_ferma := max_y7 <= 386.0   # centro pallina fermo a 400 − 1,5 (lamina) − 13,5 (raggio) = 385 mm
	g7.togli_tutte()
	g7.imposta_solido("barra", false)
	await get_tree().physics_frame
	var b7b: Pallina = g7.genera_pallina(Vector2(250, 330), Vector2(0, 400))
	var t0k := g7.t_gioco
	var y7b := 0.0
	while g7.t_gioco - t0k < 0.5:
		await get_tree().physics_frame
		if is_instance_valid(b7b):
			y7b = b7b.global_position.y
	print("  gioco VPX porta a barra: chiusa → y massima %.1f mm (ferma %s); aperta (collisione spenta %s) → y %.1f mm" % [
		max_y7, str(chiusa_ferma), str(not g7.solido_acceso("barra")), y7b])
	_prova("gioco VPX porta a barra: chiusa ferma la pallina, aperta la lascia passare",
		chiusa_ferma and not g7.solido_acceso("barra") and y7b > 500.0)
	await _chiudi_partita_vpx(m7)

	# ---- 8) GRUPPO DI BERSAGLI (banco): rialza(gruppo) rialza tutti gli abbattibili del gruppo nel motore VPX
	var t8 := _tavolo_di_prova()
	t8["bersagli"] = [
		{"id": "bg1", "pos": Vector2(220, 350), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true, "gruppo": "banco"},
		{"id": "bg2", "pos": Vector2(280, 350), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true, "gruppo": "banco"}]
	var d8 := await _apri_partita_vpx_tavolo(t8)
	var m8 = d8["m"]
	var g8: TavoloVPX = d8["t"]
	g8.togli_tutte()
	var f8: FisicaVPX = g8.fisica
	f8.bersaglio("bg1").imposta_giu(true)
	f8.bersaglio("bg2").imposta_giu(true)
	var giu_prima: bool = f8.bersaglio("bg1").is_dropped and f8.bersaglio("bg2").is_dropped
	g8.rialza("banco")
	var su_dopo: bool = not f8.bersaglio("bg1").is_dropped and not f8.bersaglio("bg2").is_dropped
	print("  gioco VPX banco di bersagli: giù prima %s, rialza(«banco») → su dopo %s" % [str(giu_prima), str(su_dopo)])
	_prova("gioco VPX bersagli in gruppo: rialza(gruppo) li rialza tutti nel motore", giu_prima and su_dopo)
	await _chiudi_partita_vpx(m8)

	# ---- 9) ELASTICO nel gioco: il contatto col Rubber manda l'evento «elastico» dell'editor
	var t9 := _tavolo_di_prova()
	t9["elastici"] = [{"id": "el", "pos": Vector2(250, 350), "raggio": 8.0}]
	var d9 := await _apri_partita_vpx_tavolo(t9)
	var m9 = d9["m"]
	var g9: TavoloVPX = d9["t"]
	var ev9: Array = []
	g9.evento.connect(func(tipo: String, id: String, _p): ev9.append([tipo, id]))
	g9.togli_tutte()
	g9.genera_pallina(Vector2(250, 315), Vector2(0, 300))
	var t0m := g9.t_gioco
	var visto_e := false
	while g9.t_gioco - t0m < 1.0:
		await get_tree().physics_frame
		for e in ev9:
			if str(e[0]) == "elastico" and str(e[1]) == "el":
				visto_e = true
		if visto_e:
			break
	_prova("gioco VPX elastico: il colpo manda l'evento «elastico» con l'id del pezzo", visto_e)
	await _chiudi_partita_vpx(m9)

	# ---- 10) BUCA «scarico»: la pallina è persa e NON arriva l'evento «buca» (come l'editor, `_prova_buca` 694-696)
	var t10 := _tavolo_di_prova()
	t10["buche"] = [{"id": "drain", "pos": Vector2(250, 350), "raggio": 14.0, "tipo": "scarico", "tempo": 1.0,
		"uscita_dir": Vector2(0, 1), "uscita_vel": 650.0, "uscita": Vector2(250, 350)}]
	var d10 := await _apri_partita_vpx_tavolo(t10)
	var m10 = d10["m"]
	var g10: TavoloVPX = d10["t"]
	var ev10: Array = []
	var persa := [false]
	g10.evento.connect(func(tipo: String, id: String, _p): ev10.append([tipo, id]))
	g10.pallina_persa.connect(func(_b, _r): persa[0] = true)
	g10.togli_tutte()
	g10.genera_pallina(Vector2(250, 315), Vector2(0, 300))
	var t0n := g10.t_gioco
	while g10.t_gioco - t0n < 1.0 and not persa[0]:
		await get_tree().physics_frame
	await get_tree().physics_frame
	var ev_buca_scarico := false
	for e in ev10:
		if str(e[0]) == "buca" and str(e[1]) == "drain":
			ev_buca_scarico = true
	print("  gioco VPX buca scarico: pallina persa %s, evento buca %s" % [str(persa[0]), str(ev_buca_scarico)])
	_prova("gioco VPX buca «scarico»: la pallina è persa e non manda l'evento «buca»", persa[0] and not ev_buca_scarico)
	await _chiudi_partita_vpx(m10)


## F17b (16/12/2026): PER OGNI TIPO (bumper, bersaglio, spinner, sensore, fionda) un tiro diretto su t2_medio: la pallina
## del motore VPX parte a distanza nota davanti a un pezzo con la velocità dritta verso di esso (genera_pallina, l'API
## del motore); entro 1 s il gioco deve ricevere l'evento di quel tipo con l'ID ESATTO del pezzo dell'editor e le regole
## devono dargli punti. La scena è quella di gioco vera (scenes/main.tscn) col motore VPX.
func _tiri_diretti_vpx() -> void:
	var d := await _apri_partita_vpx("t2_medio")
	var m = d["m"]
	var t = d["t"]
	var tav := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/t2_medio.tavolo")
	var motore := str(t.descrizione_motore()) if t != null else ""
	var eventi: Array = []
	t.evento.connect(func(tipo: String, id: String, _p): eventi.append([t.t_gioco, tipo, id]))
	var prove := [["bumper", "bumper"], ["bersagli", "bersaglio"], ["spinner", "spinner"],
		["sensori", "sensore"], ["fionde", "fionda"]]
	for pr in prove:
		var gruppo := str(pr[0])
		var atteso := str(pr[1])
		var elenco: Array = tav.get(gruppo, []) if tav.get(gruppo) is Array else []
		var e: Dictionary = elenco[0] if elenco.size() > 0 and elenco[0] is Dictionary else {}
		if e.is_empty():
			_prova("F4d tiro diretto VPX %s: un pezzo nel tavolo" % gruppo, false)
			continue
		var id := str(e.get("id", ""))
		var tiro := _tiro_diretto(tav, e, gruppo)
		t.togli_tutte()
		eventi.clear()
		var punti_prima := int(m.regole.punti)
		var b: Pallina = t.genera_pallina(tiro.get("pos", Vector2.ZERO), tiro.get("vel", Vector2.ZERO))
		# la pallina è stata davvero messa là, alla distanza voluta e con la velocità dritta verso il pezzo
		var dove: float = b.global_position.distance_to(Vector2(tiro.get("pos", Vector2.ZERO))) if b != null else 99.0
		var vel: float = t.velocita_pallina(b).distance_to(Vector2(tiro.get("vel", Vector2.ZERO))) if b != null else 99.0
		var t0: float = t.t_gioco
		var quando := -1.0
		while t.t_gioco - t0 < 1.0:
			await get_tree().physics_frame
			for ev in eventi:
				if str(ev[1]) == atteso and str(ev[2]) == id:
					quando = float(ev[0]) - t0
					break
			if quando >= 0.0:
				break
		var punti_dopo := int(m.regole.punti)
		var dove_pezzo := Vector2(tiro.get("pos", Vector2.ZERO))
		_prova("F4d tiro diretto VPX %s %s: pallina a %.1f mm davanti al pezzo (%.1f, %.1f), %.0f mm/s verso di esso, evento «%s» con l'id esatto in %.3f s e punti %d → %d" % [
			gruppo, id, float(tiro.get("distanza", 0.0)), dove_pezzo.x, dove_pezzo.y, TIRO_VELOCITA,
			atteso, quando, punti_prima, punti_dopo],
			str(motore).begins_with("VPX") and str(t.errore) == "" and b != null and dove <= 0.5 and vel <= 1.0
			and not tiro.is_empty() and quando >= 0.0 and quando <= 1.0 and punti_dopo > punti_prima)
	# S3e (17/12/2026): la pallina che va nello SCARICO è persa e ne riparte un'altra, con un TIRO DIRETTO (deterministico).
	# Pallina al centro del varco fra le palette, appena sopra l'area di scarico di tavolo_vpx.gd (`_nello_scarico`: rettangolo
	# centrato a (corsia_x/2, dim.y + 45)), che parte verso il basso (+y). Tutto viene dal tavolo letto: nessun numero
	# scritto apposta per t2_medio.
	var dim: Vector2 = tav.get("dimensioni", Vector2(600.0, 1000.0))
	var partenza := Vector2(float(t._corsia_x) * 0.5, dim.y)
	var vel_scarico := Vector2(0.0, 600.0)
	t.togli_tutte()
	var scarico := {"b": null, "quella": false, "quando": -1.0, "dove": Vector2.ZERO}
	var t0s: float = t.t_gioco
	t.pallina_persa.connect(func(p: Pallina, _r):
		if p == scarico["b"]:
			scarico["quella"] = true
			scarico["quando"] = t.t_gioco - t0s
			scarico["dove"] = p.global_position)
	var bs: Pallina = t.genera_pallina(partenza, vel_scarico)
	scarico["b"] = bs
	while t.t_gioco - t0s < 2.0 and float(scarico["quando"]) < 0.0:
		await get_tree().physics_frame
	var dove_persa: Vector2 = scarico["dove"]
	_prova("F4d tiro diretto VPX scarico: pallina da (%.1f, %.1f) verso il basso a %.0f mm/s, il segnale «pallina_persa» arriva con QUELLA pallina in %.3f s, a (%.1f, %.1f) nell'area di scarico del tavolo" % [
		partenza.x, partenza.y, vel_scarico.y, float(scarico["quando"]), dove_persa.x, dove_persa.y],
		str(motore).begins_with("VPX") and str(t.errore) == "" and bool(scarico["quella"])
		and float(scarico["quando"]) >= 0.0 and float(scarico["quando"]) <= 2.0,
		"motore «%s» errore «%s» quella=%s quando=%.3f" % [motore, str(t.errore), str(scarico["quella"]), float(scarico["quando"])])
	# Il gioco ne fa ripartire un'altra (una pallina nuova in t.palline / in corsia di lancio, come nella partita vera).
	# Non si arma il salva-pallina (lo arma solo il lancio dalla molla): la pallina nuova arriva dopo la pausa di fine
	# pallina del gioco (`regole_base.gd:372`, 2,2 s), per questo qui si aspetta fino a 3,5 s.
	var nuova: Pallina = null
	while t.t_gioco - t0s < 3.5:
		await get_tree().physics_frame
		nuova = t.palline[0] if not t.palline.is_empty() else t.pallina_in_corsia
		if nuova != null and nuova != bs:
			break
		nuova = null
	var quando_nuova: float = t.t_gioco - t0s
	_prova("F4d tiro diretto VPX scarico: dopo la pallina persa il gioco ne fa ripartire un'altra in %.2f s (la pausa di 2,2 s a fine pallina è del gioco, regole_base.gd:372): pallina nuova a (%.1f, %.1f), in corsia di lancio %s" % [
		quando_nuova, nuova.global_position.x if nuova != null else 0.0, nuova.global_position.y if nuova != null else 0.0,
		str(t.pallina_in_corsia != null)],
		nuova != null and quando_nuova <= 3.5)
	await _chiudi_partita_vpx(m)


func _prova_partita_vpx() -> void:
	var percorsi := ["t1_semplice", "t2_medio", "t3_complesso", "t4_grafica", "t5_stress"]
	# 1) F17b: copertura di OGNI tipo di pezzo con tiri diretti (deterministici) su t2_medio, scena di gioco vera.
	await _tiri_diretti_vpx()
	# 2) t2_medio: partita vera di 20 s con palette a tempo. Nessun id estraneo, punteggio che sale, palette che si muovono
	#    nel motore VPX, palline perse, eventi di almeno 2 tipi (la copertura di ogni tipo è nei tiri diretti).
	var r := await _partita_vpx("t2_medio", 20.0)
	var t2 := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/t2_medio.tavolo")
	var id_editor := {}
	for k in ["bumper", "bersagli", "spinner", "sensori", "fionde", "muri", "buche", "cancelli", "kickback", "palette"]:
		for e in t2.get(k, []):
			if e is Dictionary and str(e.get("id", "")) != "":
				id_editor[str(e["id"])] = true
	var id_brutti: Array = []
	var righe: Array = []
	var tipi_pezzo := {}
	for k in r["eventi_id"]:
		var coppia := str(k).split(":", true, 1)
		var tipo := str(coppia[0])
		var id := str(coppia[1]) if coppia.size() > 1 else ""
		if tipo in ["bumper", "bersaglio", "spinner", "sensore", "fionda", "buca", "cancello", "kickback"]:
			righe.append("%s=%d" % [k, int(r["eventi_id"][k])])
			tipi_pezzo[tipo] = true
			if not id_editor.has(id):
				id_brutti.append(k)
	righe.sort()
	var tipi: Array = (r["eventi"] as Dictionary).keys()
	tipi.sort()
	var tipi_pezzo_elenco: Array = tipi_pezzo.keys()
	tipi_pezzo_elenco.sort()
	print("  partita VPX t2_medio (20 s): motore «%s», punti %d, palline perse %d, palette mosse %s, incastri %d, eventi %s | %s" % [
		r["motore"], r["punti"], r["perse"], str(r["palette_mosse"]), r["incastri"],
		", ".join(tipi.map(func(x): return "%s=%d" % [x, int(r["eventi"][x])])), ", ".join(righe)])
	_prova("F4d partita VPX t2_medio: il tavolo disegnato gira col motore VPX in C++ (%s), nessun errore" % r["motore"],
		str(r["motore"]).begins_with("VPX") and str(r["errore"]) == "")
	_prova("F4d partita VPX t2_medio: il punteggio sale (%d)" % r["punti"], int(r["punti"]) > 0)
	_prova("F4d partita VPX t2_medio: nessun id estraneo negli eventi dei pezzi e almeno 2 tipi di evento (%s; id estranei %s)" % [
		", ".join(tipi_pezzo_elenco), str(id_brutti)],
		id_brutti.is_empty() and tipi_pezzo_elenco.size() >= 2)
	_prova("F4d partita VPX t2_medio: il comando del giocatore muove le palette nel motore VPX", bool(r["palette_mosse"]))
	# S3e (17/12/2026): la pallina persa NON si prova qui (partita casuale: il conteggio dipende dalla traiettoria).
	# È provata in modo deterministico dal TIRO DIRETTO nello scarico in `_tiri_diretti_vpx` («pallina_persa» + pallina nuova).
	# E12a (20/12/2026, REGRESSIONE PARTITA): partita breve col motore VPX e i predefiniti del tavolo disegnato (senza
	# iniettare fisica), giocatore automatico, su t2_medio e t3_complesso: la pallina deve entrare nel campo, toccare i
	# pezzi e fare punti. Con la pendenza sbagliata 4,8° (4,5/6) la pallina usciva dalla corsia troppo veloce, girava
	# lungo la sponda esterna e finiva in scarico senza toccare niente: t3 restava a 0 punti e senza eventi di gioco.
	for nome_auto in ["t2_medio", "t3_complesso"]:
		var ra := await _partita_auto_vpx(nome_auto, 30.0, 1)
		print("  partita VPX automatica %s (30 s, seme 1, predefiniti del tavolo): punti %d, entra nel campo %s, eventi di gioco %d (%s)" % [
			nome_auto, int(ra["punti"]), str(ra["entra"]), int(ra["eventi_gioco"]), str(ra["eventi"])])
		_prova("E12a partita VPX automatica %s: la pallina entra nel campo, tocca i pezzi e fa punti (%d)" % [nome_auto, int(ra["punti"])],
			bool(ra["entra"]) and int(ra["punti"]) > 0 and int(ra["eventi_gioco"]) > 0 and str(ra["errore"]) == "")
	# 2) gli altri quattro benchmark: avvio, lancio col comando del giocatore, 10 s di gioco senza errori né incastri
	for nome in percorsi:
		if nome == "t2_medio":
			continue
		var rr := await _partita_vpx(nome, 10.0)
		var tk: Array = (rr["eventi"] as Dictionary).keys()
		tk.sort()
		print("  partita VPX %s (10 s): motore «%s», punti %d, palline perse %d, palette mosse %s, incastri %d, lancio %s, eventi %s" % [
			nome, rr["motore"], rr["punti"], rr["perse"], str(rr["palette_mosse"]), rr["incastri"],
			str(int(rr["eventi"].get("lancio", 0)) > 0), ", ".join(tk.map(func(x): return "%s=%d" % [x, int(rr["eventi"][x])]))])
		_prova("F4d partita VPX %s: avvio col motore VPX, lancio del giocatore, 10 s senza errori né incastri (punti %d, perse %d)" % [
			nome, rr["punti"], rr["perse"]],
			str(rr["motore"]).begins_with("VPX") and str(rr["errore"]) == "" and int(rr["eventi"].get("lancio", 0)) >= 1
			and int(rr["incastri"]) == 0)
