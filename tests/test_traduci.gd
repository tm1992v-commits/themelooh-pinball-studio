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
		_prova_benchmark_motore()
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
	_prova("paletta sx: angoli VUPIICS (riposo %.3f°, alzata %.3f° = deg(0,5)+90 e deg(−0,5)+90)" % [a_start, a_end],
		absf(a_start - (rad_to_deg(0.5) + 90.0)) < 1e-3 and absf(a_end - (rad_to_deg(-0.5) + 90.0)) < 1e-3)
	var q: Dictionary = pal[1] if pal.size() > 1 else {}
	var qs := float(q.get("start_angle", 0.0))
	var qe := float(q.get("end_angle", 0.0))
	# paletta dx (verso −1): un mezzo giro in più; la direzione della punta è la stessa di (0,1)·? → verso sinistra
	var dir_dx := Vector2(sin(deg_to_rad(qs)), -cos(deg_to_rad(qs)))
	var dir_attesa := Vector2(-cos(-0.5), -sin(-0.5))   # verso −1: punta a sinistra in giù (rotazione −0,5 rad)
	print("  paletta dx: angoli %.3f° / %.3f°, direzione della punta a riposo %s (attesa %s)" % [qs, qe, str(dir_dx), str(dir_attesa)])
	_prova("paletta dx: la punta a riposo va a sinistra in giù, come la disegna l'editor",
		dir_dx.dot(dir_attesa) > 0.999 and qe > qs)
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
	print("  bumper: force %.3f VPU/VPT (= 760 mm/s × 0,01 / 0,53975), threshold %.1f, height_scale %.1f" % [
		float(b.get("force", 0.0)), float(b.get("threshold", 0.0)), float(b.get("height_scale", 0.0))])
	_prova("bumper: predefiniti (threshold 1, height_scale 90, scatter 0) e forza da mm/s a VPU/VPT (%0.2f)" % float(b.get("force", 0.0)),
		is_equal_approx(float(b.get("threshold", 0.0)), 1.0) and is_equal_approx(float(b.get("height_scale", 0.0)), 90.0)
		and is_equal_approx(float(b.get("scatter", -1.0)), 0.0)
		and absf(float(b.get("force", 0.0)) - 760.0 * 0.01 / MM) < 1e-3)
	var b2: Dictionary = TraduciEditor.bumper({"bumper": [{"id": "b", "pos": Vector2(0, 0), "raggio": 26.0, "forza": 1000.0}]})[0]
	_prova("bumper con forza sua (1000 mm/s → %.3f VPU/VPT)" % float(b2.get("force", 0.0)),
		absf(float(b2.get("force", 0.0)) - 1000.0 * 0.01 / MM) < 1e-3)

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
	_prova("molla: predefiniti VUPIICS (park_position 1/6, speed_fire 80, mech_strength 85, momentum_xfer 1, scatter_velocity 0, height 20)",
		is_equal_approx(float(m.get("park_position", 0.0)), 0.5 / 3.0) and is_equal_approx(float(m.get("speed_fire", 0.0)), 80.0)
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
	_prova("dati_motore: fisica.bumper / fionde / molle con parte, forza, corsa, riposo",
		str(fb.get("parte", "")) == "bumper_1" and absf(float(fb.get("forza", 0.0)) - 760.0 * 0.01 / MM) < 1e-3
		and str(ff.get("parte", "")) == "fionda_sx" and is_equal_approx(float(ff.get("forza", 0.0)), 80.0)
		and str(fm.get("parte", "")) == "molla" and is_equal_approx(float(fm.get("corsa", 0.0)), 80.0)
		and is_equal_approx(float(fm.get("riposo", 0.0)), 0.5 / 3.0), str(fm))
	# elementi: la molla con le proprietà di script (nomi di VPX: X, Y, Width, Stroke, ParkPosition, FireSpeed…)
	var els: Array = js.get("elementi", [])
	var em: Dictionary = els[0] if els.size() > 0 else {}
	var pr: Dictionary = em.get("proprieta", {})
	_prova("dati_motore: elementi[0] = molla con X, Y, Width, Stroke, ParkPosition, FireSpeed, MechStrength, MomentumXfer",
		els.size() == 1 and str(em.get("tipo", "")) == "molla" and absf(float(pr.get("X", 0.0)) - 608.5 * S) < 1e-3
		and is_equal_approx(float(pr.get("Stroke", 0.0)), 80.0) and is_equal_approx(float(pr.get("ParkPosition", 0.0)), 0.5 / 3.0)
		and is_equal_approx(float(pr.get("FireSpeed", 0.0)), 80.0) and is_equal_approx(float(pr.get("MechStrength", 0.0)), 85.0)
		and is_equal_approx(float(pr.get("MomentumXfer", 0.0)), 1.0) and absf(float(pr.get("Width", 0.0)) - w_attesa) < 1e-3, str(pr))
	# urti_tutti: paletta 2, cerchio 1 (bumper), fionda 1, molla 1
	var cu := _conta(js.get("urti_tutti", []))
	print("  dati_motore: urti_tutti %d forme (%s)" % [(js.get("urti_tutti", []) as Array).size(), _testo_conta(cu)])
	_prova("dati_motore: urti_tutti con paletta 2, cerchio 1, fionda 1, molla 1",
		int(cu.get("paletta", 0)) == 2 and int(cu.get("cerchio", 0)) == 1 and int(cu.get("fionda", 0)) == 1
		and int(cu.get("molla", 0)) == 1, _testo_conta(cu))
	var bordi: Array = (js.get("tavolo", {}) as Dictionary).get("bordi", [])
	_prova("dati_motore: bordi del tavolo in VPU (600 × 900 mm)",
		bordi.size() == 4 and absf(float(bordi[2]) - 600.0 * S) < 1e-3 and absf(float(bordi[3]) - 900.0 * S) < 1e-3, str(bordi))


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
