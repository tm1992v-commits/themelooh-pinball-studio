# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## COSTRUISCE IL MOTORE VPX DALLA COTTURA (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
## Legge editor2d.json (formato 3: «urti_tutti», «fisica», «tavolo») e crea gli stessi oggetti d'urto che VPX usa in
## gioco, con i loro materiali (elasticità, calo, attrito, dispersione, soglia). Uguale per TUTTI i tavoli: niente
## nomi, niente casi particolari. Codice nostro (legge un formato nostro); il motore è in fisica_vpx.gd.
class_name CaricaVPX

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")
## E12 (20/12/2026): predefiniti di VUPIICS copiati per script (motore_vpx/predefiniti_vpx.gd).
const P = preload("res://addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd")
## C5 (17/12/2026): unità in cui è scritta la fisica della cottura, come le dichiara Export2D.cpp 6066
## (`fisica.unita.vpu_per_mm = 50.0 / 26.9875`). Il motore lavora già in VPU e VPT = 10 ms: qui si controlla che il
## dato esportato coincida con le nostre costanti, senza inventare conversioni.
const VPU_PER_MM := 50.0 / 26.9875
const UNITA_LUNGHEZZA := "VPU"
const UNITA_TEMPO := "VPT=10ms"
## Campi di fisica.molle (Export2D.cpp 6110-6115) → proprietà della molla (Plunger) che MollaVPX legge.
const MOLLE_CAMPI := {"velocita_lancio": "FireSpeed", "forza_meccanica": "MechStrength", "corsa": "Stroke",
	"riposo": "ParkPosition", "trasferimento": "MomentumXfer", "dispersione_velocita": "ScatterVelocity",
	"automatica": "AutoPlunger"}
## C9 (17/12/2026): formati di editor2d.json conosciuti da TPS (Export2D.cpp 6049: `j["formato_editor"] = 3`; il 1 e
## il 2 sono le cotture più vecchie). Uno sconosciuto o assente NON ferma il caricamento: avviso e il resto si carica.
const FORMATI_EDITOR := [1, 2, 3]
## C7 (17/12/2026): campi di materiali[] (Export2D.cpp 6036-6044 `DumpMaterials`), oltre a «nome». Nelle cotture
## elasticità 0, calo 0, dispersione 0, opacity 1, opacity_attiva false) e lo si dice negli avvisi.
const MATERIALE_CAMPI := ["colore", "attrito", "elasticita", "caduta_elasticita", "dispersione_gradi", "opacity",
	"opacity_attiva"]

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
	Barra.passo("dati fisica")
	return _costruisci(js, (m.get("urti", []) as Array) if int(m.get("formato", 0)) == 2 else [], seme)

## Restituisce {"fisica": FisicaVPX, "saltati": {tipo: n}, "oggetti": n, "avvisi": [testo…]}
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
	var avvisi: Array = []
	# C9 (17/12/2026): numero di formato della cottura (Export2D.cpp 6049). Sconosciuto o assente: avviso, non errore.
	_controlla_formato(js, avvisi)
	# C7 (17/12/2026): materiali del tavolo (Export2D.cpp 6036-6044, scritti in `materiali` a 6310): tabella per nome.
	_legge_materiali(js, f, avvisi)
	var fis: Dictionary = js.get("fisica", {})
	f.profilo = U.Profilo.V10_9 if str(fis.get("profilo_fisico", "10.8")) == "10.9" else U.Profilo.V10_8
	# C2 (17/12/2026): pallina.massa (Export2D.cpp 6050-6058, da HitBallData::m_mass). Le cotture vecchie non ce l'hanno:
	# resta la massa 1.0 di prima, con un avviso.
	var pall: Dictionary = js["pallina"] if js.get("pallina") is Dictionary else {}
	if pall.has("massa"):
		f.massa_pallina = float(pall["massa"])
	else:
		_avvisa(avvisi, "cottura senza pallina/massa: la pallina resta di massa 1.0 (comportamento di prima)")
	# E12 (20/12/2026, difetto 7): raggio della pallina dal dato (VPU), predefinito di VUPIICS 25 (DEFAULT_BALL_SIZE).
	if pall.has("raggio"):
		f.raggio_pallina = float(pall["raggio"])
	else:
		_avvisa(avvisi, "cottura senza pallina/raggio: la pallina resta di raggio %.1f VPU (DEFAULT_BALL_SIZE di VUPIICS)" % P.PALLINA_RAGGIO)
	# C5 (17/12/2026): unità dichiarate dalla cottura (Export2D.cpp 6066): si leggono e si controllano contro le costanti
	# VPU / VPT=10ms / 50/26.9875 VPU per mm; il motore non cambia unità da sé.
	if fis.get("unita") is Dictionary:
		var un: Dictionary = fis["unita"]
		f.unita = un.duplicate()
		_controlla_unita(un, avvisi)
	else:
		_avvisa(avvisi, "cottura senza fisica/unita: restano VPU, VPT=10ms e 50/26.9875 VPU/mm (comportamento di prima)")
	# C6 (17/12/2026): gravita_terra (Export2D.cpp 6069, GRAVITYCONST di physconst.h 45 = 1.81751f): si controlla contro la
	# nostra costante (la cottura la scrive come float32, quindi la differenza ammessa è quella float32→double).
	if fis.has("gravita_terra"):
		var gt := float(fis["gravita_terra"])
		if absf(gt - U.GRAVITYCONST) <= 1.0e-5:
			f.gravita_terra = gt
		else:
			_avvisa(avvisi, "fisica/gravita_terra = %.10f non coincide con GRAVITYCONST = %.10f del motore: resta %.10f" % [
				gt, U.GRAVITYCONST, U.GRAVITYCONST])
	else:
		_avvisa(avvisi, "cottura senza fisica/gravita_terra: resta GRAVITYCONST = %.10f (comportamento di prima)" % U.GRAVITYCONST)
	var g: Array = fis.get("gravita", [0, 0, -f.gravita_terra])
	f.gravita = Vector3(float(g[0]), float(g[1]), float(g[2]))
	# F3 (16/12/2026): pendenza (gradi) e forza della gravità come le ha usate VUPIICS (editor2d.json → fisica). Ci sono
	# in tutte le cotture da F3 in poi: il mondo C++ le passa a PhysicsEngine::SetGravity come VUPIICS, senza rifarle dal
	# vettore gravità (che le sbaglierebbe di 1 ulp). Mancano solo nei dati vecchi, scritti prima.
	if fis.has("pendenza_gradi") and fis.has("gravita_forza"):
		f.pendenza_gradi = float(fis["pendenza_gradi"])
		f.gravita_forza = float(fis["gravita_forza"])
		f.ha_pendenza_forza = true
	# E12 (20/12/2026, difetto 3): difficoltà del tavolo, predefinito di VUPIICS 0,2 (pintable.h 728); prima 0,5.
	f.difficolta = float(fis.get("difficolta", 0.2))
	# player.cpp 537: c_hardScatter = ANGTORAD(m_ptable->m_defaultScatter)
	f.hard_scatter = U.angtorad(float(fis.get("dispersione_dura_gradi", 0.0)))
	# E12 (20/12/2026, Passo 1): nudge time e physics max loops del tavolo (predefiniti di VUPIICS 5 e -1 = spento)
	f.nudge_time = float(fis.get("nudge_time", 5.0))
	f.physics_max_loops = int(fis.get("physics_max_loops", -1))
	f.override_physics_flipper = bool(fis.get("override_physics_flipper", false))
	f.piano_implicito = bool(fis.get("piano_implicito", true))
	# piano di gioco e vetro (PhysicsEngine::AddCabinetBoundingHitShapes)
	var pf: Dictionary = fis.get("piano", {})
	f.piano = U.HitPlane.new(Vector3(0, 0, 1), 0.0)
	f.piano.fisica = f
	f.piano.friction = float(pf.get("attrito", 0.075))
	f.piano.elasticity = float(pf.get("elasticita", 0.25))
	f.piano.elasticity_falloff = float(pf.get("caduta_elasticita", 0.0))
	f.piano.scatter = U.angtorad(float(pf.get("dispersione_gradi", 0.0)))    # PhysicsEngine.cpp 317: ANGTORAD(table->m_scatter)
	var bordi: Array = (js.get("tavolo", {}) as Dictionary).get("bordi", [0, 0, 952, 2162])
	var L := float(bordi[0])
	var T := float(bordi[1])
	var R := float(bordi[2])
	var B := float(bordi[3])
	# E12 (20/12/2026, VETRO): predefinito del tavolo nuovo di VUPIICS (blankTable.vpz: 294,1176 VPU in alto, 117,647
	# in basso = 6,25"/2,5"), non 210/210 (che schiacciava la pallina sulle rampe alte)
	var vt: Array = fis.get("vetro", [P.TAVOLO_GLASS_TOP_HEIGHT, P.TAVOLO_GLASS_BOTTOM_HEIGHT])
	var gtop := float(vt[0])
	var gbot := float(vt[1])
	var gn := Vector3(0, B - T, gbot - gtop).normalized()
	var gN := Vector3(0, gn.z, -gn.y)
	f.vetro = U.HitPlane.new(gN, gN.dot(Vector3(0, T, gtop)))
	f.vetro.fisica = f
	f.vetro.elasticity = 0.2
	var low := minf(gtop, gbot)
	# 17/12/2026: cottura con le forme nell'ordine di costruzione di VPX (VUPIICS, «ordine_urti»): il mondo C++ le crea in
	# quell'ordine e riceve i bordi veri del tavolo (i bordi del mobile li fa il motore, come VPX: quelli della cottura,
	# segnati «mobile», si saltano). I 4 muri qui sotto servono solo al motore GDScript.
	f.ordine_costruzione = str(js.get("ordine_urti", "")) == "costruzione"
	if f.ordine_costruzione:
		f.bordi_tavolo = PackedFloat32Array([L, T, R, B, gtop, gbot])
	for seg in [[Vector2(R, T), Vector2(R, B), low], [Vector2(L, B), Vector2(L, T), low], [Vector2(R, B), Vector2(L, B), gbot], [Vector2(L, T), Vector2(R, T), gtop]]:
		if fondo_aperto and seg[0] == Vector2(R, B) and seg[1] == Vector2(L, B):
			continue                # F4d: il fondo del tavolo disegnato è lo scarico (vedi TavoloVPX)
		var ls := U.LineSeg.new(seg[0], seg[1], 0.0, float(seg[2]))
		ls.fe = false
		f.aggiungi(ls)
		f.bordi_mobile.append(ls)
	# forze dei bumper e delle fionde
	var bumper := {}
	if fis.get("bumper") is Array:
		for bb in fis["bumper"]:
			if bb is Dictionary:
				bumper[str(bb.get("parte", ""))] = bb
	else:
		for e in js.get("elementi", []):
			if e is Dictionary and str(e.get("tipo", "")) == "bumper":
				_avvisa(avvisi, "cottura senza fisica/bumper: dispersione e spinta dei bumper non disponibili (comportamento di prima)")
				break
	var fionde := {}
	if fis.get("fionde") is Array:
		for fi in fis["fionde"]:
			if fi is Dictionary:
				# 18/12 (Opus): un muro può avere più tratti di fionda (AFM: 3 per «Leftslingshot»): si tengono tutti
				# (prima vinceva l'ultimo e tutti i tratti prendevano i suoi punti)
				var nf := str(fi.get("parte", ""))
				if not fionde.has(nf):
					fionde[nf] = []
				(fionde[nf] as Array).append(fi)
	# C1 (17/12/2026): molle (Export2D.cpp 6110-6115) per nome del pezzo
	var molle_fis := {}
	var ha_molle_fis: bool = fis.get("molle") is Array
	if ha_molle_fis:
		for mm in fis["molle"]:
			if mm is Dictionary:
				molle_fis[str(mm.get("parte", ""))] = mm
	var pal := {}
	for pd in fis.get("palette", []):
		pal[str(pd.get("parte", ""))] = pd
	var saltati := {}
	# spinner e cancelletti: proprietà del pezzo (elementi), altezza della superficie dal riquadro dell'urto
	var props := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) in ["spinner", "cancello", "molla", "kicker"]:
			props[str(e.get("nome", ""))] = e.get("proprieta", {})
	# G2c (18/12/2026): proprietà dei bumper e dei sensori (RingSpeed, RingDropOffset, HeightScale, EnableSkirtAnimation,
	# X/Y; AnimSpeed, TriggerShape, Radius) per le animazioni di VUPIICS (Bumper::UpdateAnimation/UpdateSkirt,
	# Trigger::UpdateAnimation). È un elenco a parte: questi pezzi hanno eventi propri (m_fe resta acceso).
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) in ["bumper", "sensore"]:
			f.proprieta_anim[str(e.get("nome", "")).to_lower()] = e.get("proprieta", {})
	var cancelli := {}
	for e in js.get("elementi", []):
		if str(e.get("tipo", "")) == "bersaglio":
			var bz := BersagliVPX.Bersaglio.new(e.get("proprieta", {}), f)
			if bz.parte == "":
				bz.parte = str(e.get("nome", ""))
			f.bersagli[bz.parte.to_lower()] = bz
	var indice_urto := -1
	for ib in (1 if blocchi.is_empty() else blocchi.size()):
		var urti_blocco: Array = js.get("urti_tutti", []) if blocchi.is_empty() else blocco_urti(blocchi[ib])
		for u in urti_blocco:
			indice_urto += 1
			if indice_urto % 1000 == 0:
				Barra.passo("urti")
			f.ordine_corrente = indice_urto     # posto nella lista di costruzione di VPX (U.Urto.ordine)
			if bool(u.get("mobile", false)):
				continue                        # bordo del mobile: lo fa il motore (C++) o i 4 muri qui sopra (GDScript)
			var tu := str(u.get("tipo", ""))
			if tu == "molla" and props.has(str(u.get("parte", ""))):
				var parte_molla := str(u.get("parte", ""))
				var d_molla: Dictionary = props[parte_molla]
				if ha_molle_fis:
					var fe: Dictionary = molle_fis.get(parte_molla, {})
					if fe.is_empty():
						_avvisa(avvisi, "fisica/molle senza la molla «%s»: uso elementi[].proprieta (comportamento di prima)" % parte_molla)
					else:
						d_molla = _molla_da_cottura(d_molla, fe, parte_molla, avvisi)
				else:
					_avvisa(avvisi, "cottura senza fisica/molle: la molla «%s» si ricava da elementi[].proprieta (comportamento di prima)" % parte_molla)
				var m := PezziVPX.MollaVPX.new(d_molla, u.get("box", [0, 0, 0, 0, 0, 50]), f)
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
				# gate.cpp 270 (m_plineseg->m_scatter) e spinner: stessa dispersione del pezzo, ANGTORAD
				pz.scatter = U.angtorad(float(u.get("dispersione_gradi", 0.0)))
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
				o = _crea(u, f, bumper, fionde, avvisi)
			if o == null:
				var t := str(u.get("tipo", ""))
				saltati[t] = int(saltati.get(t, 0)) + 1
				continue
			o.parte = str(u.get("parte", ""))
			o.enabled = bool(u.get("attivo", true))
			o.elasticity = float(u.get("elasticita", 0.3))
			o.elasticity_falloff = float(u.get("caduta_elasticita", 0.0))
			o.friction = float(u.get("attrito", 0.3))
			# parti/*.cpp (surface.cpp 240, rubber.cpp 488, bumper.cpp 127, ramp.cpp 750, primitive.cpp 351,
			# hittarget.cpp 379): m_scatter = ANGTORAD(m_d.m_scatter)
			o.scatter = U.angtorad(float(u.get("dispersione_gradi", 0.0)))
			# C3 (17/12/2026): per i bumper la dispersione sta in fisica/bumper[].dispersione_gradi (Export2D.cpp 6101):
			# è quella del pezzo usata da VUPIICS, quindi vince su urti_tutti (dove è la stessa cosa ricopiata).
			if o is U.BumperHitCircle:
				var db: Dictionary = bumper.get(o.parte, {})
				if db.has("dispersione_gradi"):
					o.scatter = U.angtorad(float(db["dispersione_gradi"]))    # bumper.cpp 127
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
	f.ordine_corrente = -1
	for o in f.urti:
		if cancelli.has(o.parte) and o is U.LineSeg and not o is U.TriggerLineSeg:
			cancelli[o.parte].blockseg = o
	var n_oggetti := f.urti.size()
	Barra.passo("urti pronti")
	f.prepara()
	f.avvisi = avvisi
	return {"fisica": f, "saltati": saltati, "oggetti": n_oggetti, "avvisi": avvisi}

static func _avvisa(avvisi: Array, testo: String) -> void:
	if not testo in avvisi:
		avvisi.append(testo)

## C9: il numero di formato di editor2d.json (Export2D.cpp 6049) deve essere fra quelli conosciuti (FORMATI_EDITOR).
## Se manca o è sconosciuto si avvisa soltanto: il resto della cottura si carica come oggi.
static func _controlla_formato(js: Dictionary, avvisi: Array) -> void:
	if not js.has("formato_editor"):
		_avvisa(avvisi, "cottura senza formato_editor: il resto si carica come oggi (formati conosciuti: %s)" % str(FORMATI_EDITOR))
		return
	var v = js["formato_editor"]
	if not (v is int or v is float) or float(v) != floorf(float(v)) or not int(v) in FORMATI_EDITOR:
		_avvisa(avvisi, "formato_editor = %s sconosciuto (formati conosciuti: %s): il resto si carica come oggi" % [str(v), str(FORMATI_EDITOR)])

## C7: materiali del tavolo (Export2D.cpp 6036-6044): elenco di {nome, colore, attrito, elasticita, caduta_elasticita,
## dispersione_gradi, opacity, opacity_attiva} → f.materiali[nome]. Si tengono tutti i campi esportati; le voci senza
## nome si saltano e i campi mancanti (cotture vecchie) si dicono negli avvisi, senza inventare valori.
static func _legge_materiali(js: Dictionary, f: FisicaVPX, avvisi: Array) -> void:
	if not js.has("materiali"):
		_avvisa(avvisi, "cottura senza materiali: la tabella dei materiali resta vuota (comportamento di prima)")
		return
	if not js["materiali"] is Array:
		_avvisa(avvisi, "materiali non è un elenco: la tabella dei materiali resta vuota (comportamento di prima)")
		return
	var mancanti := {}
	var senza_nome := 0
	for m in js["materiali"]:
		if not m is Dictionary:
			senza_nome += 1
			continue
		var nome := str(m.get("nome", ""))
		if nome == "":
			senza_nome += 1
			continue
		var d: Dictionary = m.duplicate()
		for k in MATERIALE_CAMPI:
			if not d.has(k):
				mancanti[k] = int(mancanti.get(k, 0)) + 1
		f.materiali[nome] = d
	if senza_nome > 0:
		_avvisa(avvisi, "materiali[]: %d voci senza nome (saltate)" % senza_nome)
	for k in MATERIALE_CAMPI:
		if mancanti.has(k):
			_avvisa(avvisi, "materiali[]: %d voci senza «%s»: per quel campo restano i predefiniti di VPX (comportamento di prima)" % [
				int(mancanti[k]), k])

## C5: confronta le unità della cottura con le costanti del motore. Non si converte niente: se non coincidono lo si dice.
static func _controlla_unita(un: Dictionary, avvisi: Array) -> void:
	if str(un.get("lunghezza", "")) != UNITA_LUNGHEZZA:
		_avvisa(avvisi, "fisica/unita/lunghezza = «%s» non è «%s»: il motore resta in VPU" % [str(un.get("lunghezza", "")), UNITA_LUNGHEZZA])
	if str(un.get("tempo", "")) != UNITA_TEMPO:
		_avvisa(avvisi, "fisica/unita/tempo = «%s» non è «%s»: il motore resta in VPT = 10 ms" % [str(un.get("tempo", "")), UNITA_TEMPO])
	if un.has("vpu_per_mm"):
		var v := float(un["vpu_per_mm"])
		if absf(v - VPU_PER_MM) > 1.0e-6:
			_avvisa(avvisi, "fisica/unita/vpu_per_mm = %.10f non coincide con 50/26.9875 = %.10f del motore" % [v, VPU_PER_MM])
	else:
		_avvisa(avvisi, "fisica/unita senza vpu_per_mm: resta 50/26.9875 = %.10f (comportamento di prima)" % VPU_PER_MM)

## C1: mette i valori di fisica/molle (Export2D.cpp 6110-6115) sopra le proprietà di elementi[].proprieta, che restano
## per i campi che la cottura non scrive in fisica/molle (X, Y, Width, PullSpeed, MechPlunger).
static func _molla_da_cottura(base: Dictionary, fe: Dictionary, parte: String, avvisi: Array) -> Dictionary:
	var d := base.duplicate()
	for k in MOLLE_CAMPI:
		if fe.has(k):
			d[MOLLE_CAMPI[k]] = bool(fe[k]) if str(k) == "automatica" else float(fe[k])
		else:
			_avvisa(avvisi, "fisica/molle[%s] senza «%s»: uso il valore di elementi[].proprieta (comportamento di prima)" % [parte, str(k)])
	return d

static func _v3(a: Array, i: int) -> Vector3:
	return Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2]))

## 18/12 (Opus): fra i tratti di fionda dello stesso pezzo (fisica/fionde[], una voce per LineSegSlingshot) quello con
## i punti più vicini al tratto di urti_tutti (stesso v1/v2 di VUPIICS: distanza 0 a meno degli arrotondamenti).
static func _fionda_per_tratto(voci: Array, p: Array) -> Dictionary:
	var migliore: Dictionary = {}
	var dmin := INF
	for v in voci:
		if not (v is Dictionary and v.get("p") is Array and (v["p"] as Array).size() == 4 and p.size() >= 4):
			if migliore.is_empty() and v is Dictionary:
				migliore = v
			continue
		var q: Array = v["p"]
		var dd := Vector2(q[0], q[1]).distance_to(Vector2(p[0], p[1])) + Vector2(q[2], q[3]).distance_to(Vector2(p[2], p[3]))
		if dd < dmin:
			dmin = dd
			migliore = v
	return migliore

static func _crea(u: Dictionary, f: FisicaVPX, bumper: Dictionary, fionde: Dictionary, avvisi: Array) -> U.Urto:
	var t := str(u.get("tipo", ""))
	var p = u.get("p", [])
	var box: Array = u.get("box", [0, 0, 0, 0, 0, 0])
	var zl := float(box[2])
	var zh := float(box[5])
	match t:
		"linea":
			return U.LineSeg.new(Vector2(p[0], p[1]), Vector2(p[2], p[3]), zl, zh)
		"fionda":
			# C4 (17/12/2026): i punti della fionda stanno in fisica/fionde[].p (Export2D.cpp 6105-6106, v1/v2 della
			# LineSegSlingshot): è la fonte del pezzo; urti_tutti resta per le cotture vecchie senza questo campo.
			var nome_f := str(u.get("parte", ""))
			var d: Dictionary = _fionda_per_tratto(fionde.get(nome_f, []), p)
			var pp: Array = p
			if d.get("p") is Array and (d["p"] as Array).size() == 4:
				pp = d["p"]
			else:
				_avvisa(avvisi, "fisica/fionde senza «p» per «%s»: uso i punti di urti_tutti (comportamento di prima)" % nome_f)
			var s := U.LineSegSlingshot.new(Vector2(pp[0], pp[1]), Vector2(pp[2], pp[3]), zl, zh)
			s.forza = float(d.get("forza", 0.0))
			# 17/12/2026: la soglia che LineSegSlingshot::Collide confronta è Surface::m_slingshot_threshold
			# (fisica/fionde[].soglia_fionda di VUPIICS dal 17/12); «soglia» è la soglia dell'evento d'urto del segmento.
			if d.has("soglia_fionda"):
				s.soglia_fionda = float(d["soglia_fionda"])
			else:
				s.soglia_fionda = float(d.get("soglia", 0.0))
				_avvisa(avvisi, "fisica/fionde senza «soglia_fionda» per «%s»: uso «soglia» (comportamento di prima)" % nome_f)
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
				var db: Dictionary = bumper[nome]
				if not db.has("dispersione_gradi"):
					_avvisa(avvisi, "fisica/bumper senza «dispersione_gradi» per «%s»: uso urti_tutti (comportamento di prima)" % nome)
				var b := U.BumperHitCircle.new(Vector2(p[0], p[1]), float(p[2]), zl, zh)
				b.forza = float(db.get("forza", 0.0))
				b.soglia = float(db.get("soglia", 0.0))
				# E12 (Passo 5): l'evento del bumper si decide con Bumper::m_d.m_hitEvent (parts/bumper.cpp: HasHitEvent)
				if db.has("hit_event"):
					b.con_evento = bool(db["hit_event"])
				if u.has("hit_event"):
					b.con_evento = bool(u["hit_event"])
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
