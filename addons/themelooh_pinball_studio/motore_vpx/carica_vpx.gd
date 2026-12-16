# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## COSTRUISCE IL MOTORE VPX DALLA COTTURA (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
## Legge editor2d.json (formato 3: «urti_tutti», «fisica», «tavolo») e crea gli stessi oggetti d'urto che VPX usa in
## gioco, con i loro materiali (elasticità, calo, attrito, dispersione, soglia). Uguale per TUTTI i tavoli: niente
## nomi, niente casi particolari. Codice nostro (legge un formato nostro); il motore è in fisica_vpx.gd.
class_name CaricaVPX

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")

const RUOLI := {"primitiva": U.Tipo.PRIMITIVE, "bersaglio": U.Tipo.HIT_TARGET, "sensore": U.Tipo.TRIGGER,
	"kicker": U.Tipo.KICKER, "spinner": U.Tipo.SPINNER, "cancello": U.Tipo.GATE, "paletta": U.Tipo.FLIPPER,
	"molla": U.Tipo.PLUNGER}

## 01/12: dati del motore VPX DENTRO il tavolo (prima stavano solo nella cartella della cottura sul PC: un tavolo
## esportato su un altro dispositivo tornava al motore dell'editor senza dirlo). Si salvano le parti di editor2d.json
## che il motore usa (forme d'urto, fisica, misure del tavolo, proprietà dei pezzi), in binario compresso.
const PARTI_MOTORE := ["urti_tutti", "fisica", "tavolo", "elementi", "materiali", "pallina", "formato_editor"]

## 02/12 (MEM-002): formato 2 = le forme d'urto («urti_tutti», 60 000 e più voci) stanno in BLOCCHI compressi di BLOCCO_URTI
## voci l'uno, così all'avvio si leggono un blocco alla volta (prima: tutto insieme, +170 MB per un attimo, troppo per il
## Raspberry Pi 4 da 1 GB). Il formato 1 (un solo blocco) si legge ancora, come prima.
const BLOCCO_URTI := 1000

static func impacchetta(js: Dictionary) -> Dictionary:
	var sub := {}
	for k in PARTI_MOTORE:
		if js.has(k) and k != "urti_tutti":
			sub[k] = js[k]
	var raw := var_to_bytes(sub)
	var urti: Array = js.get("urti_tutti", [])
	var blocchi: Array = []
	var i := 0
	while i < urti.size():
		var b := var_to_bytes(urti.slice(i, i + BLOCCO_URTI))
		blocchi.append({"n": mini(BLOCCO_URTI, urti.size() - i), "dimensione": b.size(),
			"dati": Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_ZSTD))})
		i += BLOCCO_URTI
	return {"formato": 2, "dimensione": raw.size(), "dati": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD)),
		"urti": blocchi}

## Colore di VPX (intero 0x00BBGGRR, come Windows COLORREF) -> Color di Godot (luci, aloni).
static func colore_vpx(c: int) -> Color:
	return Color8(c & 0xFF, (c >> 8) & 0xFF, (c >> 16) & 0xFF)

## Dati del motore salvati nel tavolo -> Dictionary come editor2d.json ({} se mancano o non leggibili). Rimette insieme anche
## le forme d'urto (formato 2): per le prove e gli strumenti; il gioco usa `da_motore`, che le legge un blocco alla volta.
static func spacchetta(m) -> Dictionary:
	var v := spacchetta_resto(m)
	if v.is_empty():
		return v
	if int(m.get("formato", 0)) == 2:
		var tutti: Array = []
		for bl in m.get("urti", []):
			tutti.append_array(blocco_urti(bl))
		v["urti_tutti"] = tutti
	return v

## Come `spacchetta`, ma senza le forme d'urto del formato 2 (il grosso: si leggono a blocchi con `blocco_urti`).
static func spacchetta_resto(m) -> Dictionary:
	if not m is Dictionary or not int(m.get("formato", 0)) in [1, 2]:
		return {}
	var raw := _raw(m.get("dati", "")).decompress(int(m.get("dimensione", 0)), FileAccess.COMPRESSION_ZSTD)
	var v = bytes_to_var(raw)
	return v if v is Dictionary else {}

## Un blocco di forme d'urto del formato 2.
static func blocco_urti(bl) -> Array:
	if not bl is Dictionary:
		return []
	var raw := _raw(bl.get("dati", "")).decompress(int(bl.get("dimensione", 0)), FileAccess.COMPRESSION_ZSTD)
	var v = bytes_to_var(raw)
	return v if v is Array else []

## R14B (MEM-004): i dati compressi del motore arrivano in byte dal file binario (R14B) o in testo base64 dal tavolo in
## testo e dai file scritti prima (R14A). Qui si accettano tutte e due le forme: chi chiama non deve saperlo.
static func _raw(v) -> PackedByteArray:
	return v if v is PackedByteArray else Marshalls.base64_to_raw(str(v))

## Costruisce il motore dai dati salvati nel tavolo; col formato 2 le forme d'urto passano un blocco alla volta (il picco di
## memoria all'avvio resta di pochi MB). Stesso risultato di `da_info(spacchetta(m))`. {} se i dati mancano.
static func da_motore(m, seme := 0) -> Dictionary:
	var js := spacchetta_resto(m)
	if js.is_empty():
		return {}
	return _costruisci(js, (m.get("urti", []) as Array) if int(m.get("formato", 0)) == 2 else [], seme)

## Restituisce {"fisica": FisicaVPX, "saltati": {tipo: n}, "oggetti": n}
static func da_file(percorso: String, seme := 0) -> Dictionary:
	var js = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	if not js is Dictionary:
		return {"fisica": null, "errore": "editor2d.json non leggibile"}
	return da_info(js, seme)

static func da_info(js: Dictionary, seme := 0, fondo_aperto := false) -> Dictionary:
	return _costruisci(js, [], seme, fondo_aperto)

## `blocchi` = i blocchi di forme d'urto del formato 2 (vuoto: le forme sono in js["urti_tutti"]).
## `fondo_aperto` (F4d, 20/12): il tavolo è DISEGNATO nell'editor, dove il fondo del tavolo è lo scarico (non c'è un
## muro di fondo: tavolo_fisico.gd, l'area di scarico sotto `dimensioni.y`): non si mette il bordo di fondo del cabinet
## di VPX, altrimenti la pallina si fermerebbe lì invece di cadere nello scarico. Per le cotture di VPX resta chiuso.
static func _costruisci(js: Dictionary, blocchi: Array, seme := 0, fondo_aperto := false) -> Dictionary:
	var f := FisicaVPX.new(seme)
	var fis: Dictionary = js.get("fisica", {})
	f.profilo = U.Profilo.V10_9 if str(fis.get("profilo_fisico", "10.8")) == "10.9" else U.Profilo.V10_8
	var g: Array = fis.get("gravita", [0, 0, -U.GRAVITYCONST])
	f.gravita = Vector3(float(g[0]), float(g[1]), float(g[2]))
	# F3 (16/12/2026): pendenza (gradi) e forza della gravità come le ha usate VUPIICS (editor2d.json → fisica). Ci sono
	# in tutte le cotture da F3 in poi: il mondo C++ le passa a PhysicsEngine::SetGravity come VUPIICS, senza rifarle dal
	# vettore gravità (che le sbaglierebbe di 1 ulp). Mancano solo nei dati vecchi, scritti prima.
	if fis.has("pendenza_gradi") and fis.has("gravita_forza"):
		f.pendenza_gradi = float(fis["pendenza_gradi"])
		f.gravita_forza = float(fis["gravita_forza"])
		f.ha_pendenza_forza = true
	f.difficolta = float(fis.get("difficolta", 0.5))
	f.hard_scatter = deg_to_rad(float(fis.get("dispersione_dura_gradi", 0.0)))
	f.piano_implicito = bool(fis.get("piano_implicito", true))
	# piano di gioco e vetro (PhysicsEngine::AddCabinetBoundingHitShapes)
	var pf: Dictionary = fis.get("piano", {})
	f.piano = U.HitPlane.new(Vector3(0, 0, 1), 0.0)
	f.piano.fisica = f
	f.piano.friction = float(pf.get("attrito", 0.075))
	f.piano.elasticity = float(pf.get("elasticita", 0.25))
	f.piano.elasticity_falloff = float(pf.get("caduta_elasticita", 0.0))
	f.piano.scatter = deg_to_rad(float(pf.get("dispersione_gradi", 0.0)))
	var bordi: Array = (js.get("tavolo", {}) as Dictionary).get("bordi", [0, 0, 952, 2162])
	var L := float(bordi[0])
	var T := float(bordi[1])
	var R := float(bordi[2])
	var B := float(bordi[3])
	var vt: Array = fis.get("vetro", [210.0, 210.0])
	var gtop := float(vt[0])
	var gbot := float(vt[1])
	var gn := Vector3(0, B - T, gbot - gtop).normalized()
	var gN := Vector3(0, gn.z, -gn.y)
	f.vetro = U.HitPlane.new(gN, gN.dot(Vector3(0, T, gtop)))
	f.vetro.fisica = f
	f.vetro.elasticity = 0.2
	var low := minf(gtop, gbot)
	for seg in [[Vector2(R, T), Vector2(R, B), low], [Vector2(L, B), Vector2(L, T), low], [Vector2(R, B), Vector2(L, B), gbot], [Vector2(L, T), Vector2(R, T), gtop]]:
		if fondo_aperto and seg[0] == Vector2(R, B) and seg[1] == Vector2(L, B):
			continue                # F4d: il fondo del tavolo disegnato è lo scarico (vedi TavoloVPX)
		var ls := U.LineSeg.new(seg[0], seg[1], 0.0, float(seg[2]))
		ls.fe = false
		f.aggiungi(ls)
	# forze dei bumper e delle fionde
	var bumper := {}
	for bb in fis.get("bumper", []):
		bumper[str(bb.get("parte", ""))] = bb
	var fionde := {}
	for fi in fis.get("fionde", []):
		fionde[str(fi.get("parte", ""))] = fi
	var pal := {}
	for pd in fis.get("palette", []):
		pal[str(pd.get("parte", ""))] = pd
	var saltati := {}
	# spinner e cancelletti: proprietà del pezzo (elementi), altezza della superficie dal riquadro dell'urto
	var props := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) in ["spinner", "cancello", "molla", "kicker"]:
			props[str(e.get("nome", ""))] = e.get("proprieta", {})
	var cancelli := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) == "bersaglio":
			var bz := BersagliVPX.Bersaglio.new(e.get("proprieta", {}), f)
			if bz.parte == "":
				bz.parte = str(e.get("nome", ""))
			f.bersagli[bz.parte.to_lower()] = bz
	for ib in (1 if blocchi.is_empty() else blocchi.size()):
		var urti_blocco: Array = js.get("urti_tutti", []) if blocchi.is_empty() else blocco_urti(blocchi[ib])
		for u in urti_blocco:
			var tu := str(u.get("tipo", ""))
			if tu == "molla" and props.has(str(u.get("parte", ""))):
				var m := PezziVPX.MollaVPX.new(props[u["parte"]], u.get("box", [0, 0, 0, 0, 0, 50]), f)
				m.parte = str(u["parte"])
				m.enabled = bool(u.get("attivo", true))
				m.friction = float(u.get("attrito", 0.3))
				f.aggiungi_mobile(m)
				f.molle.append(m)
				continue
			if (tu == "spinner" or tu == "cancello") and props.has(str(u.get("parte", ""))):
				var bx: Array = u.get("box", [0, 0, 0, 0, 0, 50])
				var pz = PezziVPX.SpinnerVPX.new(props[u["parte"]], float(bx[2]), f) if tu == "spinner" else PezziVPX.CancelloVPX.new(props[u["parte"]], float(bx[2]), f)
				pz.parte = str(u["parte"])
				pz.elasticity = float(u.get("elasticita", 0.3))
				pz.elasticity_falloff = float(u.get("caduta_elasticita", 0.0))
				pz.friction = float(u.get("attrito", 0.3))
				pz.scatter = deg_to_rad(float(u.get("dispersione_gradi", 0.0)))
				if tu == "cancello":
					pz.enabled = pz.collidable and bool(u.get("attivo", true))
					cancelli[pz.parte] = pz
				else:
					pz.enabled = bool(u.get("attivo", true))
				f.aggiungi_mobile(pz)
				(f.cancelli if tu == "cancello" else f.spinner).append(pz)
				continue
			if str(u.get("tipo", "")) == "paletta" and pal.has(str(u.get("parte", ""))):
				var bx: Array = u.get("box", [0, 0, 0, 0, 0, 50])
				var pv := PalettaVPX.new(pal[str(u["parte"])], float(bx[2]), float(bx[5]), f.profilo)
				pv.enabled = bool(u.get("attivo", true))
				f.aggiungi_mobile(pv)
				f.palette.append(pv)
				continue
			var o: U.Urto = null
			if str(u.get("ruolo", "")) == "kicker" and tu == "sensore" and (u.get("p", []) as Array).size() == 3:
				var pk: Array = u["p"]
				var bxk: Array = u.get("box", [0, 0, 0, 0, 0, 0])
				o = BucaVPX.new(Vector2(pk[0], pk[1]), float(pk[2]), float(bxk[2]), float(bxk[5]), props.get(str(u.get("parte", "")), {}))
				f.buche.append(o)
			else:
				o = _crea(u, f, bumper, fionde)
			if o == null:
				var t := str(u.get("tipo", ""))
				saltati[t] = int(saltati.get(t, 0)) + 1
				continue
			o.parte = str(u.get("parte", ""))
			o.enabled = bool(u.get("attivo", true))
			o.elasticity = float(u.get("elasticita", 0.3))
			o.elasticity_falloff = float(u.get("caduta_elasticita", 0.0))
			o.friction = float(u.get("attrito", 0.3))
			o.scatter = deg_to_rad(float(u.get("dispersione_gradi", 0.0)))
			o.threshold = float(u.get("soglia", 0.0))
			o.fe = bool(u.get("eventi", true))   # m_fe (cotture dal 29/11; prima: sempre sì)
			if str(u.get("ruolo", "")) == "bersaglio":
				o.bersaglio = f.bersagli.get(o.parte.to_lower())
			var r := str(u.get("ruolo", ""))
			if RUOLI.has(r) and (o.tipo_obj == U.Tipo.NORMALE or r == "kicker"):
				o.tipo_obj = RUOLI[r]
			if props.has(o.parte) and not o is BucaVPX:
				o.fe = false        # muro del senso unico e staffe: oggetti senza eventi propri (m_fe spento in VPX)
				if o is U.LineSeg and str(u.get("tipo", "")) == "linea":
					o.ball_radius_end_tolerance = f.profilo == U.Profilo.V10_9
			f.aggiungi(o)
	for o in f.urti:
		if cancelli.has(o.parte) and o is U.LineSeg and not o is U.TriggerLineSeg:
			cancelli[o.parte].blockseg = o
	var n_oggetti := f.urti.size()
	f.prepara()
	return {"fisica": f, "saltati": saltati, "oggetti": n_oggetti}

static func _v3(a: Array, i: int) -> Vector3:
	return Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2]))

static func _crea(u: Dictionary, f: FisicaVPX, bumper: Dictionary, fionde: Dictionary) -> U.Urto:
	var t := str(u.get("tipo", ""))
	var p = u.get("p", [])
	var box: Array = u.get("box", [0, 0, 0, 0, 0, 0])
	var zl := float(box[2])
	var zh := float(box[5])
	match t:
		"linea":
			return U.LineSeg.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
		"fionda":
			var s := U.LineSegSlingshot.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
			var d: Dictionary = fionde.get(str(u.get("parte", "")), {})
			s.forza = float(d.get("forza", 0.0))
			s.soglia_fionda = float(d.get("soglia", 0.0))
			return s
		"punto":
			return U.HitLineZ.new(Vector2(p[0], p[1]), zl, zh)
		"punto3d":
			return U.HitPoint.new(Vector3(box[0], box[1], box[2]))
		"filo":
			return U.HitLine3D.new(_v3(p, 0), _v3(p, 3))
		"triangolo":
			var n = u.get("normale")
			var tr := U.HitTriangle.new(_v3(p, 0), _v3(p, 3), _v3(p, 6), f.profilo, _v3(n, 0) if n is Array else null)
			return null if tr.degenere() else tr
		"poligono":
			var pts := PackedVector3Array()
			for q in p:
				pts.append(Vector3(q[0], q[1], q[2]))
			return U.Hit3DPoly.new(pts) if pts.size() >= 3 else null
		"cerchio":
			var nome := str(u.get("parte", ""))
			if bumper.has(nome):
				var b := U.BumperHitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
				b.forza = float(bumper[nome].get("forza", 0.0))
				b.soglia = float(bumper[nome].get("soglia", 0.0))
				return b
			return U.HitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
		"sensore":
			if not p is Array:
				return null
			if p.size() == 4:
				return U.TriggerLineSeg.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
			if p.size() == 3:
				return U.TriggerHitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
	return null
