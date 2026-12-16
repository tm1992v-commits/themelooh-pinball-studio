# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## TRADUZIONE DEI MURI DISEGNATI NELL'EDITOR IN PEZZI DI VUPIICS (compito F4a, 17/12/2026).
##
## Un tavolo disegnato in TPS descrive i muri in millimetri (`desc["muri"]`: `punti`, `chiuso`, `pieno`, `tipo`
## legno/metallo/gomma, `altezza`, `fionde_tratti`, `passa_pallina`, `lamina`, `livello`). Qui ogni muro diventa il
## pezzo equivalente di VUPIICS (stessi campi del formato JSON di `tavolo/parts/*.json`: `$type` «surface» o
## «rubber», `dragpoints` con center/smooth/slingshot, altezze, valori fisici, `collidable`, `overwrite_physics`…),
## nelle unità di VUPIICS (VPU = 0,53975 mm, cioè mm × 50/26.9875; assi uguali all'editor: y verso il basso).
## Poi `forme(tavolo)` chiede le forme d'urto al codice ORIGINALE di VUPIICS (`MotoreVPX.forme_muro` /
## `MotoreVPX.forme_gomma`, F2) e le restituisce nel formato «urti_tutti» della cottura.
##
## Regole di traduzione (analisi F4, approccio A: tradurre, non inventare):
##  - muro chiuso o `pieno` → pezzo «surface» con il poligono dei suoi punti;
##  - muro aperto `metallo` → pezzo «surface» SOTTILE chiuso attorno alla linea: ±`lamina` (mezzo spessore
##    dell'editor, predefinito 1,5 mm) con le punte arrotondate, come la lamina del motore vecchio;
##  - muro aperto `legno` → pezzo «surface» col blocco verso l'esterno (80 mm come l'editor). Il blocco PARTE DALLA
##    LINEA: la faccia che la pallina tocca è la linea stessa. Il motore vecchio teneva la linea come collisione e il
##    blocco (6→80 mm dietro) come rete di sicurezza contro i tunnelling di Godot; in VUPIICS la collisione è continua
##    (§ LineSeg::HitTest, `bnd / -bnv`), quindi la faccia del blocco DEVE stare sulla linea: se partisse 6 mm dietro,
##    la pallina affonderebbe di 6 mm prima di toccare qualcosa e il muro effettivo sarebbe 6 mm più esterno;
##  - tratti `fionda` (`fionde_tratti`, o `fionda` per punto di controllo) → `slingshot` sui punti del pezzo
##    «surface»: solo la Surface di VUPIICS sa essere fionda (`LineSegSlingshot`, `Surface::AddLine`); una `gomma`
##    con tratti-fionda diventa quindi una Surface (una gomma di VUPIICS non spinge);
##  - `gomma` → pezzo «rubber» di VUPIICS. La gomma di VUPIICS è sempre un anello chiuso (`Rubber::GetSplineVertex`:
##    «prev and next wrap around as rubbers always loop», `GetRgVertex(vv, true, …)`): una gomma chiusa dell'editor
##    diventa un rubber con i suoi punti; una gomma APERTA diventa un anello sottile chiuso attorno alla linea (due
##    tratte parallele a ±0,1 mm): il tubo del rubber (spessore 8 VPU) la ricopre e la pallina trova la stessa gomma;
##  - `passa_pallina` = vero → nessun pezzo (come oggi);
##  - predefiniti fisici = quelli di VUPIICS (`core/Settings_properties.inl`, DefaultPropsWall e DefaultPropsRubber):
##    muro 0.3 / 0.0 / 0.3 / 0°, soglia 2, alto 50 VPU; gomma 0.8 / 0.3 / 0.6 / 5°, spessore 8, alta e colpita a 25 VPU.
## F4b (18/12/2026): anche i PEZZI CHE SI MUOVONO diventano pezzi di VUPIICS (per ora palette → flipper, bumper →
## bumper, fionde → surface con «slingshot», lancio → plunger), con gli stessi campi del JSON dei pezzi di VUPIICS e i
## suoi predefiniti; `dati_motore(tavolo)` mette insieme i dati di una cottura (`urti_tutti`, `fisica` con palette,
## bumper, fionde e molle, `tavolo.bordi`, `elementi`) così che `CaricaVPX` costruisca il mondo come per un tavolo cotto.
## Nessun nome di tavolo o di pezzo qui dentro: vale per qualunque tavolo disegnato in TPS.
class_name TraduciEditor

## mm → unità di VPX (VUPIICS renderer/Export2D.cpp: `vpu_per_mm = 50.0 / 26.9875`; 1 VPU = 0,53975 mm)
const VPU_PER_MM := 50.0 / 26.9875

# --- predefiniti dei pezzi di VUPIICS (core/Settings_properties.inl, DefaultPropsWall / DefaultPropsRubber) ---
const MURO_ELASTICITA := 0.3
const MURO_CALO := 0.0
const MURO_ATTRITO := 0.3
const MURO_DISPERSIONE_GRADI := 0.0
const MURO_SOGLIA := 2.0
const MURO_FORZA_FIONDA := 80.0
const MURO_SOGLIA_FIONDA := 0.0
const MURO_ALTEZZA := 50.0
const GOMMA_ELASTICITA := 0.8
const GOMMA_CALO := 0.3
const GOMMA_ATTRITO := 0.6
const GOMMA_DISPERSIONE_GRADI := 5.0
const GOMMA_SPESSORE := 8
const GOMMA_ALTEZZA := 25.0
const GOMMA_ALTEZZA_COLPITA := 25.0

# --- F4b (18/12/2026): predefiniti dei PEZZI CHE SI MUOVONO (core/Settings_properties.inl + physics/collide.h) ---
# paletta (Flipper): Settings_properties.inl righe 1022-1049 (DefaultPropsFlipper)
const PALETTA_ANGOLO_RIPOSO := 121.0
const PALETTA_ANGOLO_ALZATA := 70.0
const PALETTA_RAGGIO_BASE := 21.5
const PALETTA_RAGGIO_PUNTA := 13.0
const PALETTA_LUNGHEZZA := 130.0
const PALETTA_FORZA := 2200.0
const PALETTA_SMORZAMENTO_FINE := 0.75
const PALETTA_ANGOLO_SMORZAMENTO := 6.0
const PALETTA_RITORNO := 0.058
const PALETTA_MASSA := 1.0
const PALETTA_ELASTICITA := 0.8
const PALETTA_CALO := 0.43
const PALETTA_ATTRITO := 0.6
const PALETTA_DISPERSIONE_GRADI := 0.0
const PALETTA_SALITA := 3.0
const PALETTA_ALTEZZA := 50.0
# bumper: Settings_properties.inl righe 946-962; elasticità e attrito sono i predefiniti di HitObject
# (physics/collide.h righe 141-144: 0.3 / 0.0 / 0.3 / 0) perché Bumper::PhysicSetup non li cambia
const BUMPER_RAGGIO := 45.0
const BUMPER_FORZA := 15.0
const BUMPER_SOGLIA := 1.0
const BUMPER_DISPERSIONE_GRADI := 0.0
const BUMPER_ALTEZZA := 90.0
const BUMPER_ELASTICITA := 0.3
const BUMPER_ATTRITO := 0.3
const BUMPER_FORZA_EDITOR := 760.0     # mm/s: tavolo_fisico.gd `fis("spinta_bumper", 760.0)`
# molla (Plunger): Settings_properties.inl righe 1163-1191; PLUNGERHEIGHT = 50 (physics/hitplunger.cpp 43)
const MOLLA_ALTEZZA := 20.0
const MOLLA_LARGHEZZA := 25.0
const MOLLA_CORSA := 80.0
const MOLLA_POSIZIONE_RIPOSO := 0.5 / 3.0
const MOLLA_VELOCITA_LANCIO := 80.0
const MOLLA_FORZA_MECCANICA := 85.0
const MOLLA_TRASFERIMENTO := 1.0
const MOLLA_DISPERSIONE_VELOCITA := 0.0
const MOLLA_VELOCITA_TIRO := 5.0
const MOLLA_ALTEZZA_URTO := 50.0
# fionda (slingshot): DefaultPropsWall.SlingshotForce, riga 1313; soglia riga 1304
const FIONDA_FORZA := 80.0
# unità e pallina
const MM := 26.9875 / 50.0              # 1 unità di VPX in mm (physconst.h; = 1 / VPU_PER_MM)
const VPT := 0.01                       # 1 VPT = 10 ms (forze: VPU per VPT → mm/s = × MM / VPT)
const PALLINA_RAGGIO := 25.0
const PALLINA_MASSA := 1.0

# --- quote del disegno dell'editor (mm) ---
const LAMINA_PREDEFINITA := 1.5       # mezzo spessore della lamina metallo (tavolo_fisico.gd: clamp 0,1..3 mm)
const LAMINA_MIN := 0.1
const LAMINA_MAX := 3.0
const LEGNO_SPESSORE := 80.0          # blocco di legno dietro la linea (come l'editor: 80 mm)
const GOMMA_APERTA_SEPARAZIONE := 0.1 # metà distanza fra le due tratte del giro sottile di una gomma aperta (mm)
const PASSI_RACCORDO := 8             # suddivisioni del semicerchio alle punte della lamina metallica
const EPS_PUNTI := 0.01               # mm: punti consecutivi più vicini di così sono lo stesso punto


## I muri del tavolo tradotti in pezzi di VUPIICS (Dizionari col formato JSON dei pezzi di VUPIICS, in VPU).
## Un muro può dare un solo pezzo (surface o rubber); i muri `passa_pallina` e quelli senza punti non danno niente.
static func muri(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("muri", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var m = elenco[i]
		if not m is Dictionary:
			continue
		if bool(m.get("passa_pallina", false)):
			continue
		var pezzo := _pezzo(tavolo, m, i)
		if not pezzo.is_empty():
			out.append(pezzo)
	return out


## Le forme d'urto dei SOLI MURI del tavolo, generate col codice ORIGINALE di VUPIICS (F2) a partire dai pezzi di
## `muri(tavolo)`, nel formato «urti_tutti» della cottura (stessi campi: parte, tipo, ruolo, p, box, elasticita…).
static func forme_muri(tavolo: Dictionary) -> Array:
	var out: Array = []
	if not ClassDB.class_exists("MotoreVPX"):
		return out
	for pezzo in muri(tavolo):
		if not pezzo is Dictionary:
			continue
		match str(pezzo.get("$type", "")):
			"surface":
				out.append_array(MotoreVPX.forme_muro(_dati_muro(pezzo)))
			"rubber":
				out.append_array(MotoreVPX.forme_gomma(_dati_gomma(pezzo)))
	return out


## TUTTE le forme d'urto del tavolo nel formato «urti_tutti» della cottura: i muri (F4a, col codice originale di
## VUPIICS), poi le fionde (surface con slingshot, sempre col codice originale), i bumper, le palette e la molla
## (F4b), con le formule e i riquadri che la cottura di VUPIICS scrive (`Export2D.cpp` 6140-6250).
static func forme(tavolo: Dictionary) -> Array:
	var out := forme_muri(tavolo)
	if ClassDB.class_exists("MotoreVPX"):
		for p in fionde(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p)))
	for p in bumper(tavolo):
		out.append(_urto_bumper(tavolo, p))
	for p in palette(tavolo):
		out.append(_urto_paletta(tavolo, p))
	for p in lanciatore(tavolo):
		out.append(_urto_molla(tavolo, p))
	return out


# ================================================================================================================
# F4b (18/12/2026): I PEZZI CHE SI MUOVONO dell'editor diventano pezzi di VUPIICS.
# Stessi campi del JSON dei pezzi di VUPIICS (tavolo/parts/*.json) e stessi predefiniti di core/Settings_properties.inl.
# Le unità sono sempre le VPU (mm × VPU_PER_MM, assi uguali all'editor: y verso il basso); gli angoli sono in GRADI
# come in VUPIICS (0° = in su, senso orario: `vp = (0, -R)` ruotato di m_angleCur, physics/hitflipper.cpp).

## Le palette del tavolo → pezzi «flipper» di VUPIICS (un pezzo per voce di `tavolo["palette"]`).
static func palette(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("palette", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		out.append(_pezzo_paletta(tavolo, e, i))
	return out


## I bumper del tavolo → pezzi «bumper» di VUPIICS.
static func bumper(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("bumper", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		out.append(_pezzo_bumper(tavolo, e, i))
	return out


## Le fionde del tavolo (gruppo `fionde`: terne di punti, lato attivo dal 1° al 3° punto come in
## `tavolo_fisico._crea_fionda`) → pezzi «surface» di VUPIICS con il tratto 3°→1° marcato `slingshot` (solo la Surface
## di VUPIICS sa essere fionda: `LineSurface::AddLine` → `LineSegSlingshot`).
static func fionde(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("fionde", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var punti: Array = []
		for q in e.get("punti", []):
			punti.append(_v2(q))
		if punti.size() < 3:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "fionda%d" % i
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var ht := hb + MURO_ALTEZZA
		# la fionda dell'editor è un poligono chiuso di 3 punti: il lato attivo è quello che CHIUDE (da punti[2] a
		# punti[0]), che è il tratto che parte dal punto d'indice 2 (`slingshot` dei dragpoint di VUPIICS)
		var fio: Array = []
		fio.resize(punti.size())
		fio.fill(false)
		fio[punti.size() - 1] = true
		var pez := _pezzo_surface(nome, {"punti": punti, "fionda": fio}, hb, ht, _forza_fionda(e), true)
		pez["livello"] = int(e.get("livello", 0))
		out.append(pez)
	return out


## Il lanciatore del tavolo (`tavolo["lancio"]`: `pos` = dove sta la pallina ferma sulla punta, `corsia_x` = dove
## comincia la corsia) → pezzo «plunger» di VUPIICS. È l'inverso esatto di `importa_vpx.gd` righe 891-898:
##   VPX → editor: punta = center.y − stroke × MM × (1 − park); pos = (center.x, punta − 14,5); corsia_x = center.x − width × MM − 6
static func lanciatore(tavolo: Dictionary) -> Array:
	var out: Array = []
	var l = tavolo.get("lancio", {})
	if not l is Dictionary or not l.has("pos"):
		return out
	var pos := _v2(l.get("pos", Vector2.ZERO))
	var x := pos.x * VPU_PER_MM
	# larghezza (mezza: in VUPIICS il plunger occupa da X − Width a X + Width) dall'inverso di corsia_x = pc.x − w − 6
	var w_mm := MOLLA_LARGHEZZA * MM
	if l.has("corsia_x"):
		w_mm = maxf(pos.x - float(l["corsia_x"]) - 6.0, 1.0)
	var w := w_mm * VPU_PER_MM
	var punta := (pos.y + 14.5) * VPU_PER_MM
	var y := punta + MOLLA_CORSA * (1.0 - MOLLA_POSIZIONE_RIPOSO)
	out.append({
		"$type": "plunger",
		"name": "molla",
		"center": {"x": x, "y": y},
		"width": w,
		"stroke": MOLLA_CORSA,
		"height": MOLLA_ALTEZZA,
		"park_position": MOLLA_POSIZIONE_RIPOSO,
		"speed_fire": MOLLA_VELOCITA_LANCIO,
		"speed_pull": MOLLA_VELOCITA_TIRO,
		"mech_strength": MOLLA_FORZA_MECCANICA,
		"momentum_transfer": MOLLA_TRASFERIMENTO,
		"scatter_velocity": MOLLA_DISPERSIONE_VELOCITA,
		"auto_plunger": false,
		"mech_plunger": false,
		"type": 3,
		"visible": true,
		"surface": "",
		"livello": 0,
	})
	return out


## I dati che il motore VPX di TPS già usa per costruire il mondo da una cottura (`CaricaVPX` legge `editor2d.json`:
## «urti_tutti», «fisica», «tavolo», «elementi», «pallina»), qui costruiti dai pezzi disegnati nell'editor.
## Stesso formato e stessi nomi della cottura di VUPIICS (Export2D.cpp 6036-6250).
static func dati_motore(tavolo: Dictionary) -> Dictionary:
	var urti := forme(tavolo)
	var fis: Dictionary = {}
	if ClassDB.class_exists("MotoreVPX"):
		fis = MotoreVPX.fisica_tavolo({})
	fis["palette"] = []
	for p in palette(tavolo):
		(fis["palette"] as Array).append(_fisica_paletta(p))
	fis["bumper"] = []
	for p in bumper(tavolo):
		(fis["bumper"] as Array).append(_fisica_bumper(p))
	fis["fionde"] = _fisica_fionde(tavolo, urti)
	fis["molle"] = []
	for p in lanciatore(tavolo):
		(fis["molle"] as Array).append(_fisica_molla(p))
	var bordi := [0.0, 0.0, 952.0, 2162.0]
	var dim = tavolo.get("dimensioni", null)
	if dim is Vector2:
		bordi = [0.0, 0.0, float(dim.x) * VPU_PER_MM, float(dim.y) * VPU_PER_MM]
	elif tavolo.has("campo"):
		bordi = [0.0, 0.0, float(tavolo["campo"]) * VPU_PER_MM, 1240.0 * VPU_PER_MM]
	return {
		"formato_editor": 3,
		"pallina": {"raggio": PALLINA_RAGGIO, "massa": PALLINA_MASSA},
		"fisica": fis,
		"tavolo": {"bordi": bordi},
		"urti_tutti": urti,
		"elementi": elementi(tavolo),
	}


## Le proprietà dei pezzi che il motore rilegge da `elementi` (`proprieta` coi nomi delle proprietà di script di
## VUPIICS, gli stessi che Export2D.cpp scrive in `elementi`). Per ora la molla (F4b-1); spinner, cancelli, buche e
## bersagli arrivano con F4b-2.
static func elementi(tavolo: Dictionary) -> Array:
	var out: Array = []
	for p in lanciatore(tavolo):
		out.append({
			"nome": str(p["name"]),
			"tipo": "molla",
			"proprieta": {
				"Name": str(p["name"]),
				"X": float(p["center"]["x"]),
				"Y": float(p["center"]["y"]),
				"Width": float(p["width"]),
				"Stroke": float(p["stroke"]),
				"Height": float(p["height"]),
				"ParkPosition": float(p["park_position"]),
				"FireSpeed": float(p["speed_fire"]),
				"PullSpeed": float(p["speed_pull"]),
				"MechStrength": float(p["mech_strength"]),
				"MomentumXfer": float(p["momentum_transfer"]),
				"ScatterVelocity": float(p["scatter_velocity"]),
				"AutoPlunger": bool(p["auto_plunger"]),
				"MechPlunger": bool(p["mech_plunger"]),
				"ZAdjust": 0.0,
				"Visible": bool(p["visible"]),
				"Surface": "",
			},
		})
	return out


# ================================================================================================================
## Una paletta dell'editor → pezzo «flipper» di VUPIICS (campi del JSON dei pezzi: center, start_angle, end_angle,
## base_radius, end_radius, flipper_radius_max, strength, return, mass, ramp_up, torque_damping…).
static func _pezzo_paletta(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "paletta%d" % indice
	var perno := _v2(e.get("perno", Vector2.ZERO))
	var verso := float(e.get("verso", 1.0))
	# lunghezza = flipper_radius_max: importa_vpx.gd 638 `"lunghezza": clampf(flipper_radius_max * MM, 30, 110)`
	var lung := float(e.get("lunghezza", 60.0)) * VPU_PER_MM
	# spessore del perno = base_radius: importa_vpx.gd 639 `"spessore": clampf(base_radius * MM, 6, 16)`
	var rb := float(e.get("spessore", PALETTA_RAGGIO_BASE * MM)) * VPU_PER_MM
	var ang := _angoli_paletta(tavolo, e, verso)
	return {
		"$type": "flipper",
		"name": nome,
		"center": {"x": perno.x * VPU_PER_MM, "y": perno.y * VPU_PER_MM},
		"start_angle": ang[0],
		"end_angle": ang[1],
		"base_radius": rb,
		"end_radius": PALETTA_RAGGIO_PUNTA,
		"flipper_radius_max": lung,
		"flipper_radius_min": 0.0,
		"mass": PALETTA_MASSA,
		"strength": PALETTA_FORZA,
		"return": PALETTA_RITORNO,
		"ramp_up": PALETTA_SALITA,
		"torque_damping": PALETTA_SMORZAMENTO_FINE,
		"torque_damping_angle": PALETTA_ANGOLO_SMORZAMENTO,
		"elasticity": PALETTA_ELASTICITA,
		"elasticity_falloff": PALETTA_CALO,
		"friction": PALETTA_ATTRITO,
		"scatter": PALETTA_DISPERSIONE_GRADI,
		"height": PALETTA_ALTEZZA,
		"visible": true,
		"enabled": bool(e.get("solido_iniziale", true)),
		"override_physics": 0,
		"surface": "",
		"livello": int(e.get("livello", 0)),
		"comando": str(e.get("comando", "")),
	}


## Angoli della paletta in GRADI come li vuole VUPIICS. Inverso di MisuraFisicaVPX.rot_da_vpx (editor/fisica_vpx.gd
## righe 314-318), che fa: `rot = deg(gradi - 90)`, e per `verso < 0` (paletta di destra, lunghezza verso sinistra)
## toglie un mezzo giro. Quindi: `gradi = deg(rot) + 90 + (180 se verso < 0)`.
## La rotazione di riposo/alzata dell'editor è quella di `tavolo_fisico.rot_paletta` (righe 2131-2135):
## `rot_riposo`/`rot_alto` del pezzo se ci sono, altrimenti `paletta_angoli` del tavolo × verso.
## Se il pezzo porta già gli angoli di VUPIICS (`vpx_angoli`, scritti da importa_vpx.gd riga 642) si usano quelli.
static func _angoli_paletta(tavolo: Dictionary, e: Dictionary, verso: float) -> Array:
	if e.get("vpx_angoli") is Vector2:
		var va: Vector2 = e["vpx_angoli"]
		return [float(va.x), float(va.y)]
	var ang = tavolo.get("paletta_angoli", Vector2(0.5, -0.5))
	var a0 := 0.5
	var a1 := -0.5
	if ang is Vector2:
		a0 = float((ang as Vector2).x)
		a1 = float((ang as Vector2).y)
	var riposo := float(e.get("rot_riposo", a0 * verso))
	var alto := float(e.get("rot_alto", a1 * verso))
	return [_gradi_da_rotazione(riposo, verso), _gradi_da_rotazione(alto, verso)]


static func _gradi_da_rotazione(rot: float, verso: float) -> float:
	var g := rad_to_deg(rot) + 90.0 + (180.0 if verso < 0.0 else 0.0)
	return wrapf(g, -180.0, 180.0)


## La riga di `fisica.palette` della cottura per questa paletta (Export2D.cpp 6090-6093: parte, centro, raggio_base,
## raggio_punta, lunghezza, angolo_inizio, angolo_fine, forza, ritorno, massa, elasticita, caduta_elasticita, attrito,
## dispersione_gradi, salita_bobina, smorzamento_fine, angolo_smorzamento).
static func _fisica_paletta(p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	return {
		"parte": str(p["name"]),
		"centro": [float(c["x"]), float(c["y"])],
		"raggio_base": float(p["base_radius"]),
		"raggio_punta": float(p["end_radius"]),
		"lunghezza": float(p["flipper_radius_max"]),
		"angolo_inizio": float(p["start_angle"]),
		"angolo_fine": float(p["end_angle"]),
		"forza": float(p["strength"]),
		"ritorno": float(p["return"]),
		"massa": float(p["mass"]),
		"elasticita": float(p["elasticity"]),
		"caduta_elasticita": float(p["elasticity_falloff"]),
		"attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]),
		"salita_bobina": float(p["ramp_up"]),
		"smorzamento_fine": float(p["torque_damping"]),
		"angolo_smorzamento": float(p["torque_damping_angle"]),
	}


## La forma d'urto «paletta» della cottura: solo il riquadro (la geometria la sa PalettaVPX). Il riquadro è quello di
## `HitFlipper::CalcHitBBox`: centro ± (flipper_radius + end_radius + 0.1) (verificato sulla cottura: RightFlipper del
static func _urto_paletta(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["flipper_radius_max"]) + float(p["end_radius"]) + 0.1
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + float(p["height"])
	return {
		"parte": str(p["name"]),
		"tipo": "paletta",
		"ruolo": "nulla",
		"attivo": bool(p["enabled"]),
		"box": [x - r, y - r, zl, x + r, y + r, zh],
		"elasticita": float(p["elasticity"]),
		"caduta_elasticita": float(p["elasticity_falloff"]),
		"attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
	}


## Un bumper dell'editor → pezzo «bumper» di VUPIICS (campi del JSON dei pezzi).
static func _pezzo_bumper(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "bumper%d" % indice
	var pos := _v2(e.get("pos", Vector2.ZERO))
	# raggio: importa_vpx.gd 645 `"raggio": clampf(radius * MM, 12, 45)` → radius = raggio × VPU_PER_MM
	var r := float(e.get("raggio", 26.0)) * VPU_PER_MM
	return {
		"$type": "bumper",
		"name": nome,
		"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
		"radius": r,
		"force": _forza_bumper(tavolo, e),
		"threshold": BUMPER_SOGLIA,
		"scatter": BUMPER_DISPERSIONE_GRADI,
		"height_scale": BUMPER_ALTEZZA,
		"ring_speed": 0.5,
		"orientation": 0.0,
		"collidable": true,
		"hit_event": true,
		"cap_visible": true,
		"base_visible": true,
		"ring_visible": true,
		"skirt_visible": true,
		"surface": "",
		"livello": int(e.get("livello", 0)),
	}


## Forza del bumper in VPU/VPT (quella che `BumperHitCircle::Collide` aggiunge alla velocità: physics/collideex.cpp 37).
## L'editor la dà in mm/s nel campo `forza` (scheda bumper) o, se manca, col predefinito del suo motore
## (`spinta_bumper` 760 mm/s, tavolo_fisico.gd riga 549). 1 VPU/VPT = MM mm per 10 ms = 53,975 mm/s: × VPT / MM
## (è l'unità di `importa_cottura.gd` 582, `forza = k[1] * 0.53975 * 100`, al contrario).
static func _forza_bumper(tavolo: Dictionary, e: Dictionary) -> float:
	var mm_s := BUMPER_FORZA_EDITOR
	var f = tavolo.get("fisica", {})
	if f is Dictionary and f.has("spinta_bumper"):
		mm_s = float(f["spinta_bumper"])
	if e.has("forza"):
		mm_s = float(e["forza"])
	return maxf(mm_s, 0.0) * VPT / MM


## La riga di `fisica.bumper` (Export2D.cpp 6098-6100: parte, forza, soglia, dispersione_gradi).
static func _fisica_bumper(p: Dictionary) -> Dictionary:
	return {"parte": str(p["name"]), "forza": float(p["force"]), "soglia": 0.0,
		"dispersione_gradi": float(p["scatter"])}


## La forma d'urto «cerchio» del bumper, come `Bumper::PhysicSetup` (parts/bumper.cpp 124-128): cerchio del raggio del
## pezzo, in quota dalla superficie a superficie + HeightScale (nella cottura: Bumper1 raggio 40, box 110,49…190,49,
## z 0…65). Elasticità e attrito restano i predefiniti di HitObject (0.3 / 0.3): Bumper::PhysicSetup non li cambia.
static func _urto_bumper(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["radius"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + float(p["height_scale"])
	return {
		"parte": str(p["name"]),
		"tipo": "cerchio",
		"ruolo": "nulla",
		"attivo": bool(p["collidable"]),
		"p": [x, y, r],
		"box": [x - r, y - r, zl, x + r, y + r, zh],
		"elasticita": BUMPER_ELASTICITA,
		"caduta_elasticita": 0.0,
		"attrito": BUMPER_ATTRITO,
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
	}


## La forma d'urto «molla» della cottura: il riquadro di `HitPlunger::CalcHitBBox` (physics/hitplunger.cpp 66-75) col
## pezzo di `Plunger::PhysicSetup` (parts/plunger.cpp 144): da X−Width a X+Width, da Y−Stroke a Y+Height, in quota
## z … z + PLUNGERHEIGHT (50). Verificato sulla cottura: Plunger (900,73, 2090,07) width 25 stroke 180 height 20 →
## box [875,63, 1909,97, 0, 925,83, 2110,17, 50].
static func _urto_molla(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var w := float(p["width"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	return {
		"parte": str(p["name"]),
		"tipo": "molla",
		"ruolo": "nulla",
		"attivo": true,
		"box": [x - w - 0.1, y - float(p["stroke"]) - 0.1, zl, x + w + 0.1, y + float(p["height"]) + 0.1, zl + MOLLA_ALTEZZA_URTO],
		"elasticita": BUMPER_ELASTICITA,
		"caduta_elasticita": 0.0,
		"attrito": BUMPER_ATTRITO,
		"dispersione_gradi": 0.0,
		"soglia": 0.0,
		"eventi": false,
	}


## La riga di `fisica.molle` (Export2D.cpp 6110-6115: parte, velocita_lancio, forza_meccanica, corsa, riposo,
## trasferimento, dispersione_velocita, automatica).
static func _fisica_molla(p: Dictionary) -> Dictionary:
	return {
		"parte": str(p["name"]),
		"velocita_lancio": float(p["speed_fire"]),
		"forza_meccanica": float(p["mech_strength"]),
		"corsa": float(p["stroke"]),
		"riposo": float(p["park_position"]),
		"trasferimento": float(p["momentum_transfer"]),
		"dispersione_velocita": float(p["scatter_velocity"]),
		"automatica": bool(p["auto_plunger"]),
	}


## Le righe di `fisica.fionde` (Export2D.cpp 6101-6105: parte, p, forza, soglia) per ogni forma «fionda» del tavolo:
## il motore (`carica_vpx.gd` `_crea`, ramo «fionda») prende forza e soglia da qui, per nome del pezzo.
static func _fisica_fionde(tavolo: Dictionary, urti: Array) -> Array:
	var per_nome := {}
	for p in muri(tavolo):
		if p is Dictionary and str(p.get("$type", "")) == "surface":
			per_nome[str(p.get("name", ""))] = [float(p.get("slingshot_force", MURO_FORZA_FIONDA)),
				float(p.get("slingshot_threshold", MURO_SOGLIA_FIONDA))]
	for p in fionde(tavolo):
		if p is Dictionary:
			per_nome[str(p.get("name", ""))] = [float(p.get("slingshot_force", FIONDA_FORZA)),
				float(p.get("slingshot_threshold", MURO_SOGLIA_FIONDA))]
	var out: Array = []
	for u in urti:
		if not u is Dictionary or str(u.get("tipo", "")) != "fionda":
			continue
		var nome := str(u.get("parte", ""))
		var v = per_nome.get(nome, [MURO_FORZA_FIONDA, MURO_SOGLIA_FIONDA])
		out.append({"parte": nome, "p": u.get("p", []), "forza": float(v[0]), "soglia": float(v[1])})
	return out


# ================================================================================================================
## Un muro → il suo pezzo di VUPIICS ({} se non ha punti a sufficienza).
static func _pezzo(tavolo: Dictionary, m: Dictionary, indice: int) -> Dictionary:
	var geo := _geometria(m)
	var punti: Array = geo["punti"]
	var chiuso: bool = geo["chiuso"]
	var fionda: Array = geo["fionda"]
	if punti.size() < 2:
		return {}
	if chiuso and punti.size() < 3:
		# una forma chiusa con meno di 3 punti non è un poligono: si tratta come una linea aperta
		chiuso = false
		geo["chiuso"] = false
		fionda[fionda.size() - 1] = false
	var tipo := str(m.get("tipo", "metallo"))
	var nome := str(m.get("id", ""))
	if nome == "":
		nome = "muro%d" % indice
	var collidable := bool(m.get("solido_iniziale", true))
	var quote := _quote(tavolo, m)
	var hb: float = quote[0]
	var ht: float = quote[1]
	var seg_fionda := _fionde_per_segmento(fionda, punti.size(), chiuso)
	var ha_fionda := seg_fionda.any(func(v): return bool(v))

	# gomma (senza tratti-fionda): pezzo «rubber» di VUPIICS
	if tipo == "gomma" and not ha_fionda:
		var giri: Array = punti if chiuso else _anello_sottile(punti, GOMMA_APERTA_SEPARAZIONE)
		if giri.size() < 3:
			return {}
		var flag_vuoti: Array = []
		flag_vuoti.resize(giri.size())
		flag_vuoti.fill(false)
		# altezza di disegno: quella dell'editor se c'è, altrimenti il predefinito della gomma di VUPIICS (25 VPU)
		var h_display := hb + (float(m["altezza"]) * VPU_PER_MM if m.has("altezza") else GOMMA_ALTEZZA)
		return _pezzo_gomma(nome, giri, flag_vuoti, hb, h_display, collidable)

	# muro chiuso o pieno (metallo/legno, o gomma con tratti-fionda): Surface col poligono dei suoi punti
	if chiuso:
		var pol := {"punti": punti, "fionda": seg_fionda}
		return _pezzo_surface(nome, pol, hb, ht, _forza_fionda(m), collidable)

	# muro aperto: legno = blocco verso l'esterno (la faccia toccata è la linea); metallo = lamina sottile
	var pol_aperto: Dictionary
	if tipo == "legno":
		pol_aperto = _blocco_legno(tavolo, punti, seg_fionda)
	else:
		var lamina := clampf(float(m.get("lamina", LAMINA_PREDEFINITA)), LAMINA_MIN, LAMINA_MAX)
		pol_aperto = _banda_metallo(punti, seg_fionda, lamina)
	if (pol_aperto["punti"] as Array).size() < 3:
		return {}
	return _pezzo_surface(nome, pol_aperto, hb, ht, _forza_fionda(m), collidable)


## Quote del pezzo in VPU: [height_bottom, height_top]. Il muro sta sul suo livello (`livello` → quota del piano);
## l'altezza è `altezza` dell'editor (mm) in VPU, oppure l'altezza del piano per i fianchi generati dai piani rialzati
## (`da_piano`), oppure il predefinito di VUPIICS (50 VPU).
static func _quote(tavolo: Dictionary, m: Dictionary) -> Array:
	var hb := _quota_livello_mm(tavolo, m) * VPU_PER_MM
	var ht := hb + MURO_ALTEZZA
	if m.has("altezza"):
		ht = hb + float(m["altezza"]) * VPU_PER_MM
	elif m.has("da_piano"):
		var ap := _altezza_piano_mm(tavolo, str(m["da_piano"]))
		if ap > 0.0:
			ht = ap * VPU_PER_MM
	if ht <= hb:
		ht = hb + MURO_ALTEZZA
	return [hb, ht]


static func _quota_livello_mm(tavolo: Dictionary, m: Dictionary) -> float:
	var livello := int(m.get("livello", 0))
	if livello <= 0:
		return 0.0
	var livelli = tavolo.get("livelli", {})
	if not livelli is Dictionary:
		return 0.0
	var lv = livelli.get(livello, livelli.get(str(livello), null))
	if lv is Dictionary:
		return float(lv.get("altezza", 0.0))
	return 0.0


static func _altezza_piano_mm(tavolo: Dictionary, id_piano: String) -> float:
	for p in tavolo.get("piani", []):
		if p is Dictionary and str(p.get("id", "")) == id_piano:
			return float(p.get("altezza", 0.0))
	return 0.0


## La forza dei tratti-fionda dell'editor (mm/s) → `slingshot_force` di VUPIICS (VPU/VPT), con lo stesso rapporto che
## l'importazione usa nel verso opposto (importa_vpx.gd: `slingshot_force × MM × 15` → forza_fionda in mm/s).
## Vale per i tratti-fionda dei muri (`forza_fionda`) e per il gruppo `fionde` (`forza`, misurata o del pezzo).
static func _forza_fionda(m: Dictionary) -> float:
	if m.has("forza_fionda"):
		return maxf(float(m["forza_fionda"]) * VPU_PER_MM / 15.0, 0.0)
	if m.has("forza"):
		return maxf(float(m["forza"]) * VPU_PER_MM / 15.0, 0.0)
	return MURO_FORZA_FIONDA


# ================================================================================================================
## I punti del muro (mm) senza doppioni: ["punti": Array[Vector2], "fionda": Array[bool] per punto, "chiuso": bool].
## La "fionda" di un punto vale per il tratto che PARTE da quel punto (come `slingshot` nei dragpoint di VUPIICS).
## I tratti-fionda dell'editor (`fionde_tratti`, coppie di punti di controllo) vengono riportati sui tratti della linea.
static func _geometria(m: Dictionary) -> Dictionary:
	var raw: Array = []
	for q in m.get("punti", []):
		raw.append(_v2(q))
	if raw.size() < 2:
		return {"punti": [], "fionda": [], "chiuso": false}
	var pieno := bool(m.get("pieno", false))
	var chiuso_flag := bool(m.get("chiuso", false))
	var ripetuto: bool = raw.size() >= 4 and raw[0].distance_to(raw[raw.size() - 1]) <= EPS_PUNTI
	var chiuso: bool = pieno or ripetuto or (chiuso_flag and raw.size() >= 3)
	if chiuso and raw.size() >= 2 and raw[0].distance_to(raw[raw.size() - 1]) <= EPS_PUNTI:
		raw.remove_at(raw.size() - 1)
	var N := raw.size()
	if N < 2:
		return {"punti": [], "fionda": [], "chiuso": false}
	# tratti-fionda: quelli salvati sull'editor, o ricavati da controllo+fionda come fa CurveEditor.rigenera
	var tratti: Array = []
	if m.has("fionde_tratti") and m["fionde_tratti"] is Array:
		tratti = (m["fionde_tratti"] as Array).duplicate()
	if tratti.is_empty() and m.has("controllo") and m.has("fionda") and m["fionda"] is Array:
		var c: Array = []
		for q in m.get("controllo", []):
			c.append(_v2(q))
		var fio: Array = m["fionda"]
		var nc := c.size()
		var ch_c := chiuso_flag and nc >= 3
		for i in (nc if ch_c else nc - 1):
			if i < fio.size() and bool(fio[i]):
				tratti.append([c[i], c[(i + 1) % nc]])
	# quali tratti della linea (indici in raw) sono fionda
	var seg_raw: Array = []
	seg_raw.resize(N)
	seg_raw.fill(false)
	for tr in tratti:
		if not tr is Array or tr.size() < 2:
			continue
		var a := _v2(tr[0])
		var b := _v2(tr[1])
		var trovato := false
		for i in N:
			if raw[i].distance_to(a) > EPS_PUNTI:
				continue
			var limite := (i + N) if chiuso else N
			for j in range(i + 1, limite):
				if raw[j % N].distance_to(b) <= EPS_PUNTI:
					for k in range(i, j):
						seg_raw[k % N] = true
					trovato = true
					break
			if trovato:
				break
	# pulizia dei punti consecutivi coincidenti (l'editor ne ripete ad ogni angolo)
	var punti: Array = []
	var idx: Array = []
	for i in N:
		if punti.is_empty() or raw[i].distance_to(punti[punti.size() - 1]) > EPS_PUNTI:
			punti.append(raw[i])
			idx.append(i)
	if chiuso and punti.size() > 1 and punti[0].distance_to(punti[punti.size() - 1]) <= EPS_PUNTI:
		punti.remove_at(punti.size() - 1)
		idx.remove_at(idx.size() - 1)
	var n := punti.size()
	var fionda: Array = []
	fionda.resize(n)
	fionda.fill(false)
	if n >= 2:
		for i in n:
			if not chiuso and i == n - 1:
				break
			var da: int = idx[i]
			var fine: int = 0
			if chiuso and i + 1 >= n:
				fine = idx[0] + N
			else:
				fine = idx[i + 1]
			for k in range(da, fine):
				if seg_raw[k % N]:
					fionda[i] = true
					break
	return {"punti": punti, "fionda": fionda, "chiuso": chiuso}


## La fionda per segmento: per un poligono chiuso l'ultimo punto è il tratto che chiude (ultimo → primo); per una
## linea aperta l'ultimo punto non ha tratto (falso).
static func _fionde_per_segmento(fionda: Array, n: int, chiuso: bool) -> Array:
	var out: Array = []
	out.resize(n)
	for i in n:
		out[i] = bool(fionda[i]) if i < fionda.size() and (chiuso or i < n - 1) else false
	return out


## Anello sottile chiuso attorno a una linea aperta (gomma aperta): lato A avanti a +delta, lato B indietro a -delta.
static func _anello_sottile(punti: Array, delta: float) -> Array:
	var nrm := _normali_segmenti(punti, null)
	var nrm_v := _normali_ai_vertici(punti, false, nrm)
	var out: Array = []
	for i in punti.size():
		out.append(punti[i] + nrm_v[i] * delta)
	for i in range(punti.size() - 1, -1, -1):
		out.append(punti[i] - nrm_v[i] * delta)
	return out


## Banda sottile chiusa attorno a una linea aperta (lamina metallo): lati a ±half, punte arrotondate.
## Ritorna {"punti": Array[Vector2] mm, "fionda": Array[bool]}.
static func _banda_metallo(punti: Array, seg_fionda: Array, half: float) -> Dictionary:
	var n := punti.size()
	var nrm := _normali_segmenti(punti, null)
	var nrm_v := _normali_ai_vertici(punti, false, nrm)
	var A: Array = []
	var B: Array = []
	for i in n:
		A.append(punti[i] + nrm_v[i] * half)
		B.append(punti[i] - nrm_v[i] * half)
	var poly: Array = []
	var flags: Array = []
	# lato A avanti (i tratti-fionda valgono su entrambi i lati della lamina)
	for i in n:
		poly.append(A[i])
		flags.append(bool(seg_fionda[i]) if i < n - 1 else false)
	# punta di fine: semicerchio da A[n-1] a B[n-1] attorno a punti[n-1], passando oltre la punta
	var c_end: Vector2 = punti[n - 1]
	var ne: Vector2 = nrm_v[n - 1].normalized()
	for k in range(1, PASSI_RACCORDO):
		var ang := PI * float(k) / float(PASSI_RACCORDO)
		poly.append(c_end + ne.rotated(ang) * half)
		flags.append(false)
	# lato B indietro
	for i in range(n - 1, -1, -1):
		poly.append(B[i])
		flags.append(bool(seg_fionda[i - 1]) if i > 0 else false)
	# punta di inizio: semicerchio da B[0] a A[0] attorno a punti[0], passando dietro l'inizio
	var c_start: Vector2 = punti[0]
	var n0: Vector2 = nrm_v[0].normalized()
	for k in range(1, PASSI_RACCORDO):
		var ang := PI * float(k) / float(PASSI_RACCORDO)
		poly.append(c_start + (-n0).rotated(ang) * half)
		flags.append(false)
	return {"punti": poly, "fionda": flags}


## Blocco di legno di un muro aperto: faccia interna = la linea del muro (è quella che la pallina tocca), blocco verso
## l'esterno (via dal centro del tavolo, come l'editor) per `LEGNO_SPESSORE` mm.
## Ritorna {"punti": Array[Vector2] mm, "fionda": Array[bool]}.
static func _blocco_legno(tavolo: Dictionary, punti: Array, seg_fionda: Array) -> Dictionary:
	var n := punti.size()
	var centro := Vector2(float(tavolo.get("centro_x", 0.0)), 600.0)
	var nrm_seg: Array = []
	for i in n - 1:
		var d: Vector2 = (punti[i + 1] - punti[i]).normalized()
		var nv := Vector2(d.y, -d.x)
		var mezzo: Vector2 = (punti[i] + punti[i + 1]) * 0.5
		if nv.dot(mezzo - centro) < 0.0:
			nv = -nv
		nrm_seg.append(nv)
	var nrm_v := _normali_ai_vertici(punti, false, nrm_seg)
	var fuori: Array = []
	for i in n:
		fuori.append(punti[i] + nrm_v[i] * LEGNO_SPESSORE)
	var poly: Array = []
	var flags: Array = []
	for i in n:
		poly.append(punti[i])
		flags.append(bool(seg_fionda[i]) if i < n - 1 else false)
	for i in range(n - 1, -1, -1):
		poly.append(fuori[i])
		flags.append(false)
	return {"punti": poly, "fionda": flags}


## Normalina di ogni segmento di una polilinea. Se `verso` non è null, ognuna viene girata per allontanarsi da quel
## punto (centro del tavolo); altrimenti resta la normale sinistra della direzione del segmento.
static func _normali_segmenti(punti: Array, verso) -> Array:
	var out: Array = []
	for i in punti.size() - 1:
		var d: Vector2 = (punti[i + 1] - punti[i]).normalized()
		var nv := Vector2(d.y, -d.x)
		if verso != null:
			var mezzo: Vector2 = (punti[i] + punti[i + 1]) * 0.5
			if nv.dot(mezzo - verso) < 0.0:
				nv = -nv
		out.append(nv)
	return out


## Normale (con giunto a mitra, limitato a 2 volte l'ampiezza) a ogni vertice di una polilinea.
static func _normali_ai_vertici(punti: Array, chiuso: bool, nrm_seg: Array) -> Array:
	var n := punti.size()
	var out: Array = []
	for i in n:
		var n1 := Vector2.ZERO
		var n2 := Vector2.ZERO
		if chiuso:
			n1 = nrm_seg[(i - 1 + n) % n]
			n2 = nrm_seg[i % n]
		else:
			if i > 0:
				n1 = nrm_seg[i - 1]
			if i < n - 1:
				n2 = nrm_seg[i]
		out.append(_mitra(n1, n2))
	return out


static func _mitra(n1: Vector2, n2: Vector2) -> Vector2:
	if n1 == Vector2.ZERO:
		return n2
	if n2 == Vector2.ZERO:
		return n1
	var bis := n1 + n2
	if bis.length_squared() < 1e-8:
		return n1
	bis = bis.normalized()
	var c := clampf(bis.dot(n1), 0.5, 1.0)
	return bis / c


# ================================================================================================================
## Pezzo «surface» di VUPIICS (stessi campi del JSON dei pezzi: `$type`, `name`, `dragpoints`, altezze, fisica…).
static func _pezzo_surface(nome: String, poligono: Dictionary, hb: float, ht: float, forza: float, collidable: bool) -> Dictionary:
	var drag: Array = []
	# giro antiorario come lo vuole VUPIICS (NormalizeWindingOrder): così non raddoppia i lati delle forme
	var canon := _canonico(poligono["punti"], poligono["fionda"])
	var punti: Array = canon["punti"]
	var fio: Array = canon["fionda"]
	for i in punti.size():
		var p: Vector2 = punti[i]
		drag.append({
			"center": {"x": p.x * VPU_PER_MM, "y": p.y * VPU_PER_MM},
			"position_z": 0.0,
			"smooth": false,
			"slingshot": bool(fio[i]) if i < fio.size() else false,
		})
	return {
		"$type": "surface",
		"name": nome,
		"dragpoints": drag,
		"collidable": collidable,
		"droppable": false,
		"elasticity": MURO_ELASTICITA,
		"elasticity_falloff": MURO_CALO,
		"friction": MURO_ATTRITO,
		"scatter": MURO_DISPERSIONE_GRADI,
		"threshold": MURO_SOGLIA,
		"slingshot_force": forza,
		"slingshot_threshold": MURO_SOGLIA_FIONDA,
		"height_bottom": hb,
		"height_top": ht,
		"hitEvent": false,
		"is_bottom_solid": false,
		"physics_material": "",
		"overwrite_physics": true,
		"visible": true,
	}


## Giro antiorario di VUPIICS (`math/MeshUtils.h`: `DetermineWindingOrder` + `NormalizeWindingOrder`).
## Il vertice d'angolo è quello con y minima (a parità, x minima); il determinante dei tre vertici attorno a lui
## dice se il giro è orario: in quel caso si gira al contrario e i segni di fionda si spostano con i loro tratti
## (la fionda di un punto vale per il tratto che parte da quel punto).
static func _canonico(punti: Array, fionda: Array) -> Dictionary:
	var n := punti.size()
	if n <= 2:
		return {"punti": punti, "fionda": fionda}
	var i_min := 0
	for i in n:
		var p: Vector2 = punti[i]
		var q: Vector2 = punti[i_min]
		if p.y < q.y or (p.y == q.y and p.x < q.x):
			i_min = i
	var a: Vector2 = punti[(i_min - 1 + n) % n]
	var b: Vector2 = punti[i_min]
	var c: Vector2 = punti[(i_min + 1) % n]
	var det := (b.x * c.y + a.x * b.y + a.y * c.x) - (a.y * b.x + b.y * c.x + a.x * c.y)
	if det <= 0.0:
		return {"punti": punti, "fionda": fionda}
	var rp: Array = []
	var rf: Array = []
	for j in n:
		rp.append(punti[n - 1 - j])
		rf.append(bool(fionda[(n - 2 - j + n) % n]) if (n - 2 - j + n) % n < fionda.size() else false)
	return {"punti": rp, "fionda": rf}


## Pezzo «rubber» di VUPIICS (predefiniti della gomma nuova di VPX). `hb` = quota del livello (VPU), `h_display` =
## altezza di disegno (VPU): il tubo che colpisce sta all'altezza del centro della pallina (25 VPU sopra il piano,
## predefinito di VUPIICS), non all'altezza di disegno.
static func _pezzo_gomma(nome: String, punti: Array, fionde: Array, hb: float, h_display: float, collidable: bool) -> Dictionary:
	var drag: Array = []
	for i in punti.size():
		var p: Vector2 = punti[i]
		drag.append({
			"center": {"x": p.x * VPU_PER_MM, "y": p.y * VPU_PER_MM},
			"position_z": 0.0,
			"smooth": false,
			"slingshot": bool(fionde[i]) if i < fionde.size() else false,
		})
	if h_display <= hb:
		h_display = hb + GOMMA_ALTEZZA
	return {
		"$type": "rubber",
		"name": nome,
		"dragpoints": drag,
		"collidable": collidable,
		"elasticity": GOMMA_ELASTICITA,
		"elasticity_falloff": GOMMA_CALO,
		"friction": GOMMA_ATTRITO,
		"scatter": GOMMA_DISPERSIONE_GRADI,
		"thickness": GOMMA_SPESSORE,
		"height_top": h_display,
		"hit_height": hb + GOMMA_ALTEZZA_COLPITA,
		"rot_x": 0.0,
		"rot_y": 0.0,
		"rot_z": 0.0,
		"static_rendering": true,
		"hitEvent": false,
		"visible": true,
		"material": "",
		"physics_material": "",
		"overwrite_physics": true,
	}


# ================================================================================================================
## Pezzo «surface» (formato JSON dei pezzi) → dati per MotoreVPX.forme_muro (stessi campi di
## tools/confronta_forme_vupiics.gd: dragpoints x/y/z/liscio/fionda, valori fisici, altezze, playfield).
static func _dati_muro(pezzo: Dictionary) -> Dictionary:
	var punti: Array = []
	for p in pezzo.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
		punti.append({
			"x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)),
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
			"fionda": bool(p.get("slingshot", false)),
		})
	return {
		"nome": str(pezzo.get("name", "")),
		"dragpoints": punti,
		"materiali": {},
		"physics_material": str(pezzo.get("physics_material", "")),
		"overwrite_physics": bool(pezzo.get("overwrite_physics", true)),
		"elasticita": float(pezzo.get("elasticity", MURO_ELASTICITA)),
		"caduta_elasticita": float(pezzo.get("elasticity_falloff", MURO_CALO)),
		"attrito": float(pezzo.get("friction", MURO_ATTRITO)),
		"dispersione_gradi": float(pezzo.get("scatter", MURO_DISPERSIONE_GRADI)),
		"threshold": float(pezzo.get("threshold", MURO_SOGLIA)),
		"slingshot_force": float(pezzo.get("slingshot_force", MURO_FORZA_FIONDA)),
		"slingshot_threshold": float(pezzo.get("slingshot_threshold", MURO_SOGLIA_FIONDA)),
		"height_bottom": float(pezzo.get("height_bottom", 0.0)),
		"height_top": float(pezzo.get("height_top", MURO_ALTEZZA)),
		"is_bottom_solid": bool(pezzo.get("is_bottom_solid", false)),
		"collidable": bool(pezzo.get("collidable", true)),
		"hit_event": bool(pezzo.get("hitEvent", false)),
		"droppable": bool(pezzo.get("droppable", false)),
		"playfield": true,
	}


## Pezzo «rubber» (formato JSON dei pezzi) → dati per MotoreVPX.forme_gomma.
static func _dati_gomma(pezzo: Dictionary) -> Dictionary:
	var punti: Array = []
	for p in pezzo.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
		punti.append({
			"x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)),
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
		})
	return {
		"nome": str(pezzo.get("name", "")),
		"dragpoints": punti,
		"materiali": {},
		"material": str(pezzo.get("material", "")),
		"physics_material": str(pezzo.get("physics_material", "")),
		"overwrite_physics": bool(pezzo.get("overwrite_physics", true)),
		"elasticita": float(pezzo.get("elasticity", GOMMA_ELASTICITA)),
		"caduta_elasticita": float(pezzo.get("elasticity_falloff", GOMMA_CALO)),
		"attrito": float(pezzo.get("friction", GOMMA_ATTRITO)),
		"dispersione_gradi": float(pezzo.get("scatter", GOMMA_DISPERSIONE_GRADI)),
		"height": float(pezzo.get("height_top", GOMMA_ALTEZZA)),
		"hit_height": float(pezzo.get("hit_height", GOMMA_ALTEZZA_COLPITA)),
		"thickness": int(pezzo.get("thickness", GOMMA_SPESSORE)),
		"rot_x": float(pezzo.get("rot_x", 0.0)),
		"rot_y": float(pezzo.get("rot_y", 0.0)),
		"rot_z": float(pezzo.get("rot_z", 0.0)),
		"static_rendering": bool(pezzo.get("static_rendering", true)),
		"collidable": bool(pezzo.get("collidable", true)),
		"hit_event": bool(pezzo.get("hitEvent", false)),
		"playfield": true,
		"profilo_109": false,
	}


static func _v2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Dictionary:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO
