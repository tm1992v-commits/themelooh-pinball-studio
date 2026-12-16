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
