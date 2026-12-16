# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## AVVISO DI COPYRIGHT (GPL-3.0-or-later). La gravità delle rampe (5/7 della gravità di VPX, sfera piena) segue il codice di
## Visual Pinball X, Copyright (C) 2000-2026 Visual Pinball development team and contributors, GPL-3.0-or-later
## (https://github.com/vpinball/vpinball, versione 10.9.0):
## src/physics/hitball.cpp. Dettagli: docs/licensing/SOURCE_PROVENANCE.md. Non togliere questo avviso.
## FISICA COME VPX, MISURANDO (Pinball Editor 2D v0.35, 28/11/2026).
## La cottura scrive i parametri fisici del tavolo (editor2d.json, «fisica») e, se si è fatta la misura, i risultati di
## tiri di prova giocati nel tavolo vero (misura2d.json: solo numeri, posizioni/velocità/angoli nel tempo). Qui quei
## NUMERI diventano valori del NOSTRO motore: gravità del tavolo, angoli e movimento di ogni paletta, velocità di
## uscita di bumper e fionde. Dal 28/11 (D-028) le regole fisiche possono essere riscritte dal codice GPL di VPX (avviso sopra).
## Le stesse misure (metriche) servono al banco di prova affiancato (tools/misura_affiancata.gd).
class_name MisuraFisicaVPX
extends RefCounted

const MM := 0.53975          # 1 unità di VPX in mm
const VPT := 0.01            # unità di tempo delle velocità di VPX (s)

## Campioni di una prova di VPX → formato comune [t (s), x, y (mm), vx, vy (mm/s), frazione paletta o -1].
static func campioni_vpx(prova: Dictionary) -> Array:
	var out: Array = []
	var a0 := float(prova.get("angolo_inizio", 0.0))
	var a1 := float(prova.get("angolo_fine", 0.0))
	var corsa := absf(a1 - a0)
	for c in prova.get("campioni", []):
		var t := float(c[0]) / 1000.0
		var r := [t, 0.0, 0.0, 0.0, 0.0, -1.0]
		var k := 1
		if c.size() >= 6:
			r[1] = float(c[1]) * MM
			r[2] = float(c[2]) * MM
			r[3] = float(c[4]) * MM / VPT
			r[4] = float(c[5]) * MM / VPT
			k = 6
		if c.size() > k and corsa > 0.01:
			r[5] = absf(float(c[k]) - a0) / corsa
		out.append(r)
	return out

## Misure di una prova (stesse regole per VPX e per il nostro motore). tiro = la prova preparata (nome, centro…).
static func metriche(tiro: Dictionary, cc: Array, premi := 0.05, lascia := 0.55) -> Dictionary:
	var nome := str(tiro.get("nome", ""))
	var m := {}
	if cc.is_empty():
		return m
	if nome.begins_with("paletta:"):
		for c in cc:
			if not m.has("salita") and c[0] >= premi and c[5] >= 0.99:
				m["salita"] = c[0] - premi
			if not m.has("ritorno") and c[0] >= lascia and c[5] <= 0.01:
				m["ritorno"] = c[0] - lascia
		return m
	var v := func(c) -> float: return Vector2(c[3], c[4]).length()
	if nome.begins_with("rampa:"):
		# rampa: quando la pallina arriva in cima (entro 25 mm dal punto più alto, sul piano) e a che velocità (dalle
		# posizioni: vale anche sui binari, dove la velocità del corpo non conta)
		var cima := Vector2(tiro["arrivo"][0], tiro["arrivo"][1]) * MM
		m["arrivata"] = false
		for i in cc.size():
			if Vector2(cc[i][1], cc[i][2]).distance_to(cima) < 25.0:
				m["arrivata"] = true
				m["tempo"] = cc[i][0]
				m["velocita"] = vel_pos(cc, i)
				break
		if not m["arrivata"]:
			var lontano := 0.0
			for c in cc:
				lontano = maxf(lontano, Vector2(c[1], c[2]).distance_to(Vector2(cc[0][1], cc[0][2])))
			m["salita_mm"] = lontano
		return m
	if nome.begins_with("magnete:") or nome == "libero":
		# v0.35: magnete (e tiro libero per la gravità): posizione rispetto al centro (mm) a 150, 300, 500, 800, 1200 ms
		var c0: Vector2 = Vector2(tiro["centro"][0], tiro["centro"][1]) * MM if tiro.has("centro") else Vector2(cc[0][1], cc[0][2])
		m["punti"] = []
		for ms in [150, 300, 500, 800, 1200]:
			var migliore = cc[0]
			for c in cc:
				if absf(float(c[0]) * 1000.0 - ms) < absf(float(migliore[0]) * 1000.0 - ms):
					migliore = c
			m["punti"].append([snappedf(float(migliore[1]) - c0.x, 0.1), snappedf(float(migliore[2]) - c0.y, 0.1)])
		var dmin := INF
		for c in cc:
			dmin = minf(dmin, Vector2(float(c[1]), float(c[2])).distance_to(c0))
		m["dmin"] = snappedf(dmin, 0.1)
		return m
	if nome.begins_with("kicker:"):
		# kicker: la pallina ferma riparte (oltre 150 mm/s): velocità e direzione 40 ms dopo
		for i in cc.size():
			if cc[i][0] > 0.1 and vel_pos(cc, i) > 150.0:
				for k in range(i, cc.size()):
					if cc[k][0] >= cc[i][0] + 0.04:
						m["velocita"] = vel_pos(cc, k)
						var dd := Vector2(cc[mini(k + 2, cc.size() - 1)][1], cc[mini(k + 2, cc.size() - 1)][2]) - Vector2(cc[maxi(k - 2, 0)][1], cc[maxi(k - 2, 0)][2])
						m["angolo"] = rad_to_deg(dd.angle())
						break
				break
		return m
	if nome == "rotola":
		var ult: Array = cc[-1]
		m["accelerazione"] = v.call(ult) / maxf(0.001, ult[0])
		m["discesa"] = ult[2] - cc[0][2]
		return m
	var bersaglio := Vector2.ZERO
	if tiro.has("centro"):
		bersaglio = Vector2(tiro["centro"][0], tiro["centro"][1]) * MM
	elif tiro.has("normale"):
		bersaglio = Vector2(tiro["x"], tiro["y"]) * MM - Vector2(tiro["normale"][0], tiro["normale"][1]) * 1000.0
	if nome.begins_with("tiro:"):
		var mx := 0.0
		var dir := Vector2.ZERO
		for c in cc:
			if c[0] >= premi and c[0] <= premi + 0.15 and v.call(c) > mx:
				mx = v.call(c)
				dir = Vector2(c[3], c[4])
		m["velocita"] = mx
		# velocità e direzione «in volo», 30 ms dopo il picco (la pallina ha lasciato la paletta)
		var t_picco := 0.0
		for c in cc:
			if v.call(c) == mx:
				t_picco = c[0]
				break
		for c in cc:
			if c[0] >= t_picco + 0.03:
				m["volo"] = v.call(c)
				m["angolo"] = rad_to_deg(Vector2(c[3], c[4]).angle())
				break
		return m
	# bumper e fionde: urto = cambio di direzione più forte (prima la pallina va verso il bersaglio, dopo si allontana)
	var i_urto := -1
	for i in range(1, cc.size()):
		var d0 := Vector2(cc[i - 1][3], cc[i - 1][4])
		var d1 := Vector2(cc[i][3], cc[i][4])
		if d0.length() > 50 and d1.length() > 50 and d0.dot(d1) < d0.length() * d1.length() * 0.7:
			i_urto = i
			break
	if i_urto < 0:
		m["colpito"] = false
		return m
	m["colpito"] = true
	m["prima"] = v.call(cc[maxi(0, i_urto - 2)])
	var dopo := 0.0
	for i in range(i_urto, cc.size()):
		if cc[i][0] - cc[i_urto][0] > 0.03:
			break
		dopo = maxf(dopo, v.call(cc[i]))
	m["dopo"] = dopo
	return m

## Velocità (mm/s) dalle posizioni attorno al campione i (±2 campioni).
static func vel_pos(cc: Array, i: int) -> float:
	var a := maxi(0, i - 2)
	var b := mini(cc.size() - 1, i + 2)
	if b == a or float(cc[b][0]) <= float(cc[a][0]):
		return 0.0
	return Vector2(cc[b][1] - cc[a][1], cc[b][2] - cc[a][2]).length() / (float(cc[b][0]) - float(cc[a][0]))

## Serve a DIRE dove sta la misura, non a caricarla di nascosto.
static func misura_vicina(cartella: String) -> String:
	var fuori := cartella.trim_suffix("/").get_base_dir()
	var d := DirAccess.open(fuori)
	if d == null:
		return ""
	for nome in d.get_directories():
		if not str(nome).contains("misura"):
			continue
		var p := fuori.path_join(str(nome)).path_join("misura2d.json")
		if FileAccess.file_exists(p):
			return p
	return ""

## Legge misura2d.json (se c'è) e mette nel tavolo i valori misurati. Restituisce un riassunto per il messaggio.
## info = editor2d.json già letto (parametri della cottura: angoli delle palette, nomi).
static func applica(desc: Dictionary, cartella: String, info: Dictionary) -> Dictionary:
	var fis: Dictionary = info.get("fisica", {}) if info.get("fisica") is Dictionary else {}
	var r := {"palette": 0, "bumper": 0, "fionde": 0, "gravita": 0.0, "misura": false}
	# 1) angoli propri di ogni paletta (dati della cottura): VPX 0° = in su, senso orario → nostra rotazione
	var per_nome := {}
	for e in desc.get("palette", []):
		if e is Dictionary and str(e.get("vpx", "")) != "":
			per_nome[str(e["vpx"])] = e
	for p in fis.get("palette", []):
		var e = per_nome.get(str(p.get("parte", "")))
		if e == null:
			continue
		var verso := float(e.get("verso", 1.0))
		e["rot_riposo"] = rot_da_vpx(float(p["angolo_inizio"]), verso)
		e["rot_alto"] = rot_da_vpx(float(p["angolo_fine"]), verso)
		r["palette"] = int(r["palette"]) + 1
	# 0) v0.35 (28/11): gravità del tavolo sulle RAMPE come in VPX, per ogni tavolo (prima 6500 mm/s² uguale per tutti).
	# La cottura scrive il vettore gravità di VPX (unità VPX/VPT²); la parte perpendicolare al piano, per una sfera che
	# rotola (5/7, come la fisica di VPX: src/physics/hitball.cpp, sfera piena I = 2/5 m r²), frena la salita in altezza.
	var gv = fis.get("gravita")
	if gv is Array and gv.size() == 3:
		if not desc.get("fisica") is Dictionary:
			desc["fisica"] = {}
		desc["fisica"]["rampa_gravita"] = snappedf(5.0 / 7.0 * absf(float(gv[2])) * MM / (VPT * VPT), 1.0)
		r["rampa_gravita"] = desc["fisica"]["rampa_gravita"]
	# C8 (17/12/2026): fisica dei pezzi dalla lista vecchia «urti» della cottura (Export2D.cpp 6120-6145: elasticita,
	# attrito, dispersione_gradi, caduta_elasticita di ogni oggetto d'urto modificabile). Sono i valori VERI con cui
	# VPX gioca (materiale già applicato al pezzo), non quelli ricavati dal pack. Per nome del pezzo: di un pezzo con
	# più oggetti d'urto si prende il primo valore presente di ogni campo.
	var fis_urti := {}
	for u in info.get("urti", []):
		if not u is Dictionary:
			continue
		var nome_u := str(u.get("parte", ""))
		if nome_u == "":
			continue
		var du: Dictionary = fis_urti.get(nome_u, {})
		for k in ["attrito", "elasticita", "dispersione_gradi", "caduta_elasticita"]:
			if u.has(k) and not du.has(k):
				du[k] = float(u[k])
		fis_urti[nome_u] = du
	# Mette i valori di «urti» sul pezzo dell'editor (campo `fisica_vpx`, lo stesso che legge già il motore vecchio
	# per l'attrito delle rampe e che TraduciEditor usa): aggiorna i campi presenti, senza toccare gli altri (soglia,
	# calo del pack, …). Vero se il pezzo è stato trovato in «urti».
	var applica_urti := func(e) -> bool:
		if not e is Dictionary:
			return false
		var nome_p := str(e.get("vpx", ""))
		if nome_p == "" or not fis_urti.has(nome_p):
			return false
		var fu: Dictionary = fis_urti[nome_p]
		var fv: Dictionary = (e["fisica_vpx"] as Dictionary).duplicate() if e.get("fisica_vpx") is Dictionary else {}
		if fu.has("elasticita"):
			fv["elasticita"] = float(fu["elasticita"])
		if fu.has("caduta_elasticita"):
			fv["calo"] = float(fu["caduta_elasticita"])
		if fu.has("attrito"):
			fv["attrito"] = float(fu["attrito"])
		if fu.has("dispersione_gradi"):
			fv["dispersione_gradi"] = float(fu["dispersione_gradi"])
		fv["da"] = "urti"
		e["fisica_vpx"] = fv
		return true
	var aggiornati := 0
	for chiave in ["muri", "rampe", "elastici", "fionde", "bersagli"]:
		for e in desc.get(chiave, []):
			if applica_urti.call(e):
				aggiornati += 1
	# 1a) bumper: raggio dell'urto vero (cerchio di VPX all'altezza della pallina), non quello del cappello disegnato;
	# e rimbalzo dal materiale vero della cottura (urti), al posto del predefinito fisso 0.85 del motore vecchio.
	var cerchi := {}
	for u in info.get("urti", []):
		if u is Dictionary and str(u.get("tipo", "")) == "cerchio" and float(u["z"][0]) < 50.0:
			cerchi[str(u["parte"])] = u["p"]
	for e in desc.get("bumper", []):
		if e is Dictionary and cerchi.has(str(e.get("vpx", ""))):
			var c: Array = cerchi[str(e["vpx"])]
			e["raggio"] = snappedf(float(c[2]) * MM, 0.01)
			e["pos"] = Vector2(float(c[0]), float(c[1])) * MM
			r["bumper_raggio"] = int(r.get("bumper_raggio", 0)) + 1
		if applica_urti.call(e):
			aggiornati += 1
			var fb: Dictionary = fis_urti[str(e.get("vpx", ""))]
			if fb.has("elasticita"):
				e["rimbalzo"] = float(fb["elasticita"])
	r["fisica_urti"] = aggiornati
	# 1a') muri che in VPX la pallina sul piano non tocca: tutte le loro forme d'urto sono più basse del centro della
	# pallina (es. una striscia alta 1 unità: ci si passa sopra) o tutte sopra la pallina (pezzo sospeso)
	var rp := float(info.get("pallina", {}).get("raggio", 25.0))
	var quote := {}
	for u in info.get("urti", []):
		if u is Dictionary and str(u.get("tipo", "")) in ["linea", "punto", "cerchio", "fionda", "parete"]:
			var q: Array = quote.get(str(u["parte"]), [1e9, -1e9])
			quote[str(u["parte"])] = [minf(q[0], float(u["z"][0])), maxf(q[1], float(u["z"][1]))]
	for e in desc.get("muri", []):
		if not e is Dictionary or str(e.get("vpx", "")) == "" or int(e.get("livello", 0)) != 0:
			continue
		var q = quote.get(str(e["vpx"]))
		if q == null:
			continue
		if float(q[1]) < rp - 0.5 or float(q[0]) > 2.0 * rp:
			e["passa_pallina"] = true
			r["passa"] = int(r.get("passa", 0)) + 1
		elif e.has("passa_pallina"):
			e.erase("passa_pallina")
	# 1b) attrito delle palette da gioco (dato della cottura; le palette-meccanismo deboli non contano)
	var attr: Array = []
	for p in fis.get("palette", []):
		if float(p.get("forza", 0.0)) >= 500.0:
			attr.append(float(p.get("attrito", 0.6)))
	if not attr.is_empty():
		if not desc.get("fisica") is Dictionary:
			desc["fisica"] = {}
		desc["fisica"]["paletta_attrito"] = attr.reduce(func(x, y): return x + y) / attr.size()
	# 2) misure dei tiri giocati nel tavolo vero (misura2d.json, scritto da VPC_VPCommunity/misura_2d.py)
	# avviso). Una misura trovata in una cartella vicina NON si carica da sola: si indica dove sta e decide chi importa.
	var f := cartella.path_join("misura2d.json")
	if not FileAccess.file_exists(f):
		r["misura_mancante"] = true
		r["misura_file"] = f
		r["misura_vicina"] = misura_vicina(cartella)
		return r
	var m = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not m is Dictionary:
		return r
	r["misura"] = true
	var tiri := {}
	for t in m.get("tiri", []):
		tiri[str(t.get("nome", ""))] = t
	if not desc.get("fisica") is Dictionary:
		desc["fisica"] = {}
	var bumper := {}
	for e in desc.get("bumper", []):
		if e is Dictionary:
			bumper[str(e.get("vpx", ""))] = e
	var muri := {}
	for e in desc.get("muri", []):
		if e is Dictionary and e.has("fionde_tratti"):
			muri[str(e.get("vpx", ""))] = e
	for e in desc.get("fionde", []):
		if e is Dictionary:
			muri[str(e.get("vpx", ""))] = e
	for prova in m.get("prove", []):
		var nome := str(prova.get("nome", ""))
		var tiro: Dictionary = tiri.get(nome, {"nome": nome})
		var cc := campioni_vpx(prova)
		var mt := metriche(tiro, cc, float(prova.get("premuto_ms", 50)) / 1000.0, float(prova.get("lasciato_ms", 550)) / 1000.0)
		if nome.begins_with("paletta:"):
			var e = per_nome.get(nome.substr(8))
			if e == null:
				continue
			var cu := curve(cc, float(prova.get("premuto_ms", 50)) / 1000.0, float(prova.get("lasciato_ms", 550)) / 1000.0)
			if cu["su"].size() > 1 and cu["giu"].size() > 1:
				e["curva_su"] = cu["su"]
				e["curva_giu"] = cu["giu"]
				e["curva_passo"] = cu["passo"]
		elif nome == "rotola" and float(mt.get("accelerazione", 0.0)) > 100.0:
			# la nostra pallina scivola sul piano (2D): la sua accelerazione è la gravità del tavolo
			desc["fisica"]["gravita"] = snappedf(float(mt["accelerazione"]), 1.0)
			r["gravita"] = desc["fisica"]["gravita"]
		elif nome.begins_with("kicker:") and float(mt.get("velocita", 0.0)) > 50.0:
			# uscita misurata del kicker (calcio scritto nello script del tavolo, giocato in VPX)
			for e in desc.get("buche", []):
				if e is Dictionary and str(e.get("vpx", "")) == nome.substr(7):
					e["uscita_vel"] = snappedf(float(mt["velocita"]), 1.0)
					e["uscita_dir"] = Vector2.from_angle(deg_to_rad(float(mt["angolo"])))
					r["kicker"] = int(r.get("kicker", 0)) + 1
		elif nome.begins_with("bumper:") and bool(mt.get("colpito", false)):
			var e = bumper.get(nome.substr(7))
			if e != null:
				e["forza"] = snappedf(float(mt["dopo"]), 1.0)
				r["bumper"] = int(r["bumper"]) + 1
		elif nome.begins_with("fionda:") and bool(mt.get("colpito", false)):
			var e = muri.get(nome.substr(7))
			if e != null:
				if e.has("fionde_tratti"):
					e["forza_fionda"] = snappedf(float(mt["dopo"]), 1.0)
				else:
					e["forza"] = snappedf(float(mt["dopo"]), 1.0)
				r["fionde"] = int(r["fionde"]) + 1
	# bumper: in VPX la spinta parte al contatto (misurato: la velocità cambia solo quando la pallina tocca il cerchio)
	desc["fisica"]["bumper_margine"] = 1.0
	desc["fisica_da"] = "misura VPX"
	return r

## Rotazione del nostro motore per un angolo di paletta di VPX (gradi, 0 = in su, senso orario). Le palette di destra
## (verso -1) disegnano la loro lunghezza verso sinistra: mezzo giro in meno.
static func rot_da_vpx(gradi: float, verso: float) -> float:
	var a := deg_to_rad(gradi - 90.0)
	if verso < 0:
		a -= PI
	return wrapf(a, -PI, PI)

## Curve frazione/tempo della paletta (a passi di 1 ms): salita dalla pressione al fine corsa, ritorno dal rilascio
## a riposo. Rese monotone (il piccolo rimbalzo a fine corsa si toglie: la paletta resta in cima).
static func curve(cc: Array, premi: float, lascia: float) -> Dictionary:
	var su: Array = []
	var giu: Array = []
	var mx := 0.0
	var mn := 1.0
	for c in cc:
		if c[5] < 0.0:
			continue
		if c[0] >= premi and c[0] < lascia and mx < 0.999:
			mx = maxf(mx, float(c[5]))
			su.append(snappedf(minf(mx, 1.0), 0.0001))
		elif c[0] >= lascia and mn > 0.001:
			mn = minf(mn, float(c[5]))
			giu.append(snappedf(maxf(mn, 0.0), 0.0001))
	if not su.is_empty():
		su[-1] = 1.0
	if not giu.is_empty():
		giu[-1] = 0.0
	return {"su": su, "giu": giu, "passo": 0.001}
