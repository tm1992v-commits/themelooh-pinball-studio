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
## F4b (18/12/2026, 19/12/2026): anche i PEZZI CHE SI MUOVONO diventano pezzi di VUPIICS (palette → flipper, bumper,
## fionde → surface con «slingshot», lancio → plunger, buche e kickback → kicker, spinner, cancelli e muri
## `senso_unico` → gate a senso unico, porte → surface spegnibile o gate a due sensi, bersagli → hittarget, sensori →
## trigger), con gli stessi campi del JSON dei pezzi di VUPIICS e i suoi predefiniti; `dati_motore(tavolo)` mette insieme i dati di una cottura (`urti_tutti`, `fisica` con palette,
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
# --- F4b-2 (19/12/2026): predefiniti degli altri pezzi (core/Settings_properties.inl) ---
# spinner: righe 1280-1293
const SPINNER_ALTEZZA := 60.0
const SPINNER_SMORZAMENTO := 0.9879        # AntiFriction
const SPINNER_ELASTICITA := 0.3
const SPINNER_MOSTRA_STAFFE := true
# cancello/porta a barra (gate): righe 1052-1069; GateType 1 = GateWireW (vpinball_standalone_i.h 721-726)
const CANCELLO_ALTEZZA := 50.0
const CANCELLO_ANGOLO_MIN := 0.0
const CANCELLO_ANGOLO_MAX := 90.0
const CANCELLO_SMORZAMENTO := 0.985        # AntiFriction
const CANCELLO_GRAVITA := 0.25             # GravityFactor
const CANCELLO_ELASTICITA := 0.3
const CANCELLO_ATTRITO := 0.02
const CANCELLO_STAFFE := true
const CANCELLO_TIPO := 1
# buca/kickback (kicker): righe 1100-1111; KickType 0 = KickerInvisible
const BUCA_ACCURATEZZA := 0.5
const BUCA_ALTEZZA := 35.0
const BUCA_DISPERSIONE := 0.0
const BUCA_LEGACY := true
const BUCA_RIDUZIONE_LEGACY := 0.6        # parts/kicker.cpp 100: il cerchio d'urto è più piccolo del disegno
const BUCA_RIDUZIONE_SCARICO := 0.75
# bersaglio: righe 1073-1096; TargetType 4 = HitTargetRectangle, 2 = DropTargetSimple (vpinball_standalone_i.h 711-720)
const BERSAGLIO_SCALA := 32.0
const BERSAGLIO_ELASTICITA := 0.35
const BERSAGLIO_CALO := 0.5
const BERSAGLIO_ATTRITO := 0.2
const BERSAGLIO_DISPERSIONE := 5.0
const BERSAGLIO_SOGLIA := 2.0
const BERSAGLIO_VELOCITA_GIU := 0.2
const BERSAGLIO_RITARDO_ALZATA := 100
const BERSAGLIO_TIPO_FISSO := 4
const BERSAGLIO_TIPO_ABBATTIBILE := 2
# sensore (trigger): righe 1377-1390; TriggerShape 1 = TriggerWireA (vpinball_standalone_i.h 662-671)
const SENSORE_ALTEZZA := 50.0
const SENSORE_FORMA := 1
# spessore della "pelle" di VPX (physics/physconst.h riga 57: PHYS_SKIN = 25, il raggio della pallina)
const PELLE := 25.0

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
		for p in porte_surface(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p)))
	for p in bumper(tavolo):
		out.append(_urto_bumper(tavolo, p))
	for p in palette(tavolo):
		out.append(_urto_paletta(tavolo, p))
	for p in lanciatore(tavolo):
		out.append(_urto_molla(tavolo, p))
	for p in buche(tavolo):
		out.append(_urti_kicker(tavolo, p))
	for p in kickback(tavolo):
		out.append(_urti_kicker(tavolo, p))
	for p in spinner(tavolo):
		out.append_array(_urti_spinner(tavolo, p))
	for p in cancelli(tavolo):
		out.append_array(_urti_gate(tavolo, p))
	for p in bersagli(tavolo):
		out.append_array(_urti_bersaglio(tavolo, p))
	for p in sensori(tavolo):
		out.append_array(_urti_sensore(tavolo, p))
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
	for p in spinner(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "spinner", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Length": float(p["length"]), "Height": float(p["height"]), "Rotation": float(p["rotation"]),
			"AngleMin": float(p["angle_min"]), "AngleMax": float(p["angle_max"]),
			"Damping": float(p["damping"]), "Elasticity": float(p["elasticity"]),
			"ShowBracket": bool(p["show_bracket"]), "Visible": bool(p["visible"]), "Surface": ""}})
	for p in cancelli(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "cancello", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Length": float(p["length"]), "Height": float(p["height"]), "Rotation": float(p["rotation"]),
			"CloseAngle": float(p["angle_min"]), "OpenAngle": float(p["angle_max"]),
			"Damping": float(p["damping"]), "GravityFactor": float(p["gravity_factor"]),
			"TwoWay": bool(p["two_way"]), "Collidable": bool(p["collidable"]),
			"DrawStyle": int(p["type"]), "Elasticity": float(p["elasticity"]),
			"Friction": float(p["friction"]), "Scatter": float(p["scatter"]),
			"ShowBracket": bool(p["show_bracket"]), "Visible": bool(p["visible"]), "Surface": ""}})
	for p in buche(tavolo) + kickback(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "kicker", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Radius": float(p["radius"]), "Orientation": float(p["orientation"]),
			"HitHeight": float(p["hit_height"]), "HitAccuracy": float(p["hit_accuracy"]),
			"FallThrough": bool(p["fall_through"]), "Legacy": bool(p["legacy"]),
			"Enabled": bool(p["enabled"]), "Scatter": float(p["scatter"]),
			"DrawStyle": int(p["type"]), "Surface": "", "Material": ""}})
	for p in bersagli(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "bersaglio", "proprieta": {
			"Name": str(p["name"]), "X": float(p["position"]["x"]), "Y": float(p["position"]["y"]),
			"Z": float(p["position"]["z"]),
			"ScaleX": float(p["size"]["x"]), "ScaleY": float(p["size"]["y"]), "ScaleZ": float(p["size"]["z"]),
			"Orientation": float(p["orientation"]), "DrawStyle": int(p["target_type"]),
			"DropSpeed": float(p["drop_speed"]), "RaiseDelay": int(p["raise_delay"]),
			"IsDropped": bool(p["is_dropped"]), "Visible": bool(p["visible"]),
			"HasHitEvent": bool(p["hit_event"]), "Threshold": float(p["threshold"]),
			"HitThreshold": float(p["threshold"]), "Collidable": bool(p["collidable"]),
			"LegacyMode": bool(p["legacy_mode"]), "OverwritePhysics": bool(p["overwrite_physics"]),
			"Elasticity": float(p["elasticity"]), "ElasticityFalloff": float(p["elasticity_falloff"]),
			"Friction": float(p["friction"]), "Scatter": float(p["scatter"]),
			"PhysicsMaterial": "", "Material": "", "Surface": ""}})
	for p in sensori(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "sensore", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Radius": float(p["radius"]), "HitHeight": float(p["hit_height"]),
			"TriggerShape": int(p["shape"]), "Rotation": float(p["rotation"]),
			"Enabled": bool(p["enabled"]), "Visible": bool(p["visible"]),
			"WireThickness": float(p["wire_thickness"]), "Surface": ""}})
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
# F4b-2 (19/12/2026): buche e kickback (kicker), spinner, cancelli / porte / muri a senso unico (gate), bersagli
# (hittarget), sensori (trigger).

## Le buche del tavolo → pezzi «kicker» di VUPIICS (il cilindro che prende la pallina).
static func buche(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("buche", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if e is Dictionary:
			out.append(_pezzo_kicker(tavolo, e, i, "buca"))
	return out


## I kickback del tavolo (recupero nella corsia esterna) → pezzi «kicker» con la bocca verso l'alto: in VPX il
## kickback non è un tipo di pezzo, è un kicker che lo script calcia (`Kick 0, forza`).
static func kickback(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("kickback", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if e is Dictionary:
			out.append(_pezzo_kicker(tavolo, e, i, "kickback"))
	return out


## Gli spinner del tavolo → pezzi «spinner» di VUPIICS.
static func spinner(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("spinner", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "spinner%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		out.append({
			"$type": "spinner",
			"name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			# larghezza ← Length: importa_vpx.gd 702 `"larghezza": clampf(length * MM, 20, 70)`
			"length": float(e.get("larghezza", 38.0)) * VPU_PER_MM,
			"height": SPINNER_ALTEZZA,
			# angolo ← Rotation: importa_vpx.gd 702 `"angolo": deg_to_rad(rotation)`
			"rotation": rad_to_deg(float(e.get("angolo", 0.0))),
			"angle_min": 0.0,
			"angle_max": 0.0,
			"damping": SPINNER_SMORZAMENTO,
			"elasticity": SPINNER_ELASTICITA,
			"show_bracket": SPINNER_MOSTRA_STAFFE,
			"visible": true,
			"surface": "",
			"livello": int(e.get("livello", 0)),
		})
	return out


## I cancelli del tavolo (la pallina passa in un verso solo) → gate a senso unico (`two_way` falso), più un gate per
## ogni tratto dei muri `senso_unico` di F4a e per ogni porta a barra (`porte` con `stile` = «barra»).
static func cancelli(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("cancelli", [])
	if elenco is Array:
		for i in elenco.size():
			var e = elenco[i]
			if not e is Dictionary:
				continue
			var nome := str(e.get("id", ""))
			if nome == "":
				nome = "cancello%d" % i
			out.append(_pezzo_gate(nome, _v2(e.get("pos", Vector2.ZERO)),
				float(e.get("larghezza", 46.0)) * VPU_PER_MM, rad_to_deg(float(e.get("angolo", 0.0))),
				false, int(e.get("livello", 0))))
	# muri `senso_unico`: un gate per ogni tratto (in VUPIICS il senso unico si fa col gate, non col muro)
	for m in tavolo.get("muri", []):
		if not m is Dictionary or not bool(m.get("senso_unico", false)) or bool(m.get("passa_pallina", false)):
			continue
		var geo := _geometria(m)
		var punti: Array = geo["punti"]
		var chiuso: bool = geo["chiuso"]
		var quanti := punti.size() if chiuso else punti.size() - 1
		var base := str(m.get("id", "muro"))
		for k in quanti:
			var a: Vector2 = punti[k]
			var b: Vector2 = punti[(k + 1) % punti.size()]
			if a.distance_to(b) < EPS_PUNTI:
				continue
			out.append(_pezzo_gate("%s#%d" % [base, k], (a + b) * 0.5, a.distance_to(b) * VPU_PER_MM,
				rad_to_deg((b - a).angle()), false, int(m.get("livello", 0))))
	# porte a barra (ruotano sulla cerniera): gate a due sensi
	for e in tavolo.get("porte", []):
		if not e is Dictionary or str(e.get("stile", "porta")) != "barra":
			continue
		var punti: Array = []
		for q in e.get("punti", []):
			punti.append(_v2(q))
		if punti.size() < 2:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "barra"
		var a2: Vector2 = punti[0]
		var b2: Vector2 = punti[punti.size() - 1]
		out.append(_pezzo_gate(nome, (a2 + b2) * 0.5, a2.distance_to(b2) * VPU_PER_MM,
			rad_to_deg((b2 - a2).angle()), true, int(e.get("livello", 0))))
	return out


## Le porte dell'editor che restano muri (stile «porta»: spariscono quando sono aperte) → pezzi «surface» di VUPIICS
## con `collidable` = not `aperta` (in VPX lo script fa `Wall.Collidable = 0/1`).
static func porte_surface(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("porte", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary or str(e.get("stile", "porta")) == "barra":
			continue
		var punti: Array = []
		for q in e.get("punti", []):
			punti.append(_v2(q))
		if punti.size() < 2:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "porta%d" % i
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var ht := hb + MURO_ALTEZZA
		var lamina := clampf(float(e.get("lamina", LAMINA_PREDEFINITA)), LAMINA_MIN, LAMINA_MAX)
		var seg: Array = []
		seg.resize(punti.size())
		seg.fill(false)
		var pol := _banda_metallo(punti, seg, lamina)
		if (pol["punti"] as Array).size() < 3:
			continue
		var pez := _pezzo_surface(nome, pol, hb, ht, MURO_FORZA_FIONDA, not bool(e.get("aperta", false)))
		pez["livello"] = int(e.get("livello", 0))
		out.append(pez)
	return out


## I bersagli del tavolo (fissi e abbattibili) → pezzi «hittarget» di VUPIICS.
static func bersagli(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("bersagli", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		out.append(_pezzo_bersaglio(tavolo, e, i))
	return out


## I sensori del tavolo (rettangolo `pos` + `dim`) → pezzi «trigger» di VUPIICS a filo (TriggerWireA) col rettangolo
## come curva di 4 punti: in VPX il trigger è un poligono, e i 4 segmenti + il poligono sono le sue forme d'urto.
static func sensori(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("sensori", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "sensore%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var dim := _v2(e.get("dim", Vector2(36, 8)))
		var hx := absf(dim.x) * 0.5
		var hy := absf(dim.y) * 0.5
		# 4 punti del rettangolo nel giro canonico di VUPIICS (NormalizeWindingOrder: antiorario)
		var punti: Array = [Vector2(pos.x - hx, pos.y - hy), Vector2(pos.x + hx, pos.y - hy),
			Vector2(pos.x + hx, pos.y + hy), Vector2(pos.x - hx, pos.y + hy)]
		var canon := _canonico(punti, [false, false, false, false])
		var drag: Array = []
		for q in canon["punti"]:
			drag.append({"center": {"x": (q as Vector2).x * VPU_PER_MM, "y": (q as Vector2).y * VPU_PER_MM},
				"position_z": 0.0, "smooth": false, "slingshot": false})
		out.append({
			"$type": "trigger",
			"name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			"radius": 0.0,
			"hit_height": SENSORE_ALTEZZA,
			"rotation": 0.0,
			"shape": SENSORE_FORMA,
			"dragpoints": drag,
			"enabled": true,
			"visible": not bool(e.get("invisibile", false)),
			"wire_thickness": 0.0,
			"surface": "",
			"livello": int(e.get("livello", 0)),
			"quota": float(e.get("quota", 0.0)),
		})
	return out


# ================================================================================================================
## Buca o kickback → pezzo «kicker» di VUPIICS. `radius` è il raggio del pezzo (come `Radius` della cottura) e
## `radius_urto` quello del cerchio d'urto, ridotto come in `parts/kicker.cpp` righe 100-101.
static func _pezzo_kicker(tavolo: Dictionary, e: Dictionary, indice: int, prefisso: String) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "%s%d" % [prefisso, indice]
	var pos := _v2(e.get("pos", Vector2.ZERO))
	var raggio_mm := float(e.get("raggio", 14.0))
	var dir := _v2(e.get("uscita_dir", Vector2(0, -1)))
	var scarico := prefisso == "buca" and str(e.get("tipo", "tiene")) == "scarico"
	if prefisso == "kickback":
		# il kickback dell'editor è un rettangolo (`dim`): il kicker di VPX è un cerchio che lo contiene
		var dim := _v2(e.get("dim", Vector2(40, 12)))
		raggio_mm = maxf(absf(dim.x), absf(dim.y)) * 0.5
		dir = Vector2(0, -1)          # `_crea_kickback`: rimanda la pallina in su
	var r := raggio_mm * VPU_PER_MM
	# orientamento del calcio: inverso di importa_vpx.gd 669 (`uscita_dir = (sin a, −cos a)`)
	var orient := rad_to_deg(atan2(dir.x, -dir.y)) if dir != Vector2.ZERO else 0.0
	var riduzione := BUCA_RIDUZIONE_SCARICO if scarico else BUCA_RIDUZIONE_LEGACY
	return {
		"$type": "kicker",
		"name": nome,
		"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
		"radius": r,
		"radius_urto": r * riduzione,
		"orientation": orient,
		"hit_height": BUCA_ALTEZZA,
		"hit_accuracy": BUCA_ACCURATEZZA,
		"fall_through": scarico,
		"legacy": BUCA_LEGACY,
		"enabled": true,
		"scatter": BUCA_DISPERSIONE,
		"type": 0,
		"surface": "",
		"livello": int(e.get("livello", 0)),
		"uscita_vel": float(e.get("uscita_vel", 0.0)),
	}


## Un gate di VUPIICS (cancello a senso unico, muro `senso_unico`, porta a barra). `lung` in VPU, `rot_gradi` in
## gradi (0° = asse lungo +x, come `tangent = (cos rotation, sin rotation)` di parts/gate.cpp 232).
static func _pezzo_gate(nome: String, centro: Vector2, lung: float, rot_gradi: float, due_sensi: bool, livello: int) -> Dictionary:
	return {
		"$type": "gate",
		"name": nome,
		"center": {"x": centro.x * VPU_PER_MM, "y": centro.y * VPU_PER_MM},
		"length": lung,
		"height": CANCELLO_ALTEZZA,
		"rotation": rot_gradi,
		"angle_min": CANCELLO_ANGOLO_MIN,
		"angle_max": CANCELLO_ANGOLO_MAX,
		"two_way": due_sensi,
		"damping": CANCELLO_SMORZAMENTO,
		"gravity_factor": CANCELLO_GRAVITA,
		"elasticity": CANCELLO_ELASTICITA,
		"friction": CANCELLO_ATTRITO,
		"scatter": 0.0,
		"collidable": true,
		"show_bracket": CANCELLO_STAFFE,
		"type": CANCELLO_TIPO,
		"visible": true,
		"surface": "",
		"livello": livello,
	}


## Un bersaglio dell'editor → pezzo «hittarget» di VUPIICS. Faccia: l'editor conta i colpi dal lato +y del rettangolo
## (`tavola_fisico.normale_bersaglio`: «la faccia che guarda verso le palette»). In VUPIICS il piano d'urto dei
## bersagli abbattibili sta a y = +0,18·ScaleY col la normale verso +y (`hittarget.cpp` 268-313, verificato su una
## cottura: Target15, rot_z −90°, i triangoli con eventi stanno a +8,18 VPU dal punto, normale +y) e la mesh sta
## intorno a y = 0: la faccia di VPX è dunque il +y locale, come quella dell'editor. Perciò `orientation` = angolo,
## senza giri aggiuntivi (è l'inverso esatto di `importa_vpx.gd` 681: `angolo = deg_to_rad(rot_z)`).
## `size.x` ← `dim.x` (`importa_vpx.gd` 681: `dim.x = clamp(size.x × MM, 12, 40)`); lo spessore `dim.y` l'importatore
## non lo rilegge (lo scrive sempre 8 mm), quindi ScaleY e ScaleZ restano i predefiniti di VUPIICS (32).
static func _pezzo_bersaglio(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "bersaglio%d" % indice
	var pos := _v2(e.get("pos", Vector2.ZERO))
	var dim := _v2(e.get("dim", Vector2(24, 8)))
	var abbattibile := bool(e.get("abbattibile", false))
	var sx := maxf(absf(dim.x), 1.0) * VPU_PER_MM
	var ang := rad_to_deg(float(e.get("angolo", 0.0)))
	return {
		"$type": "hittarget",
		"name": nome,
		"position": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM, "z": 0.0},
		"size": {"x": sx, "y": BERSAGLIO_SCALA, "z": BERSAGLIO_SCALA},
		"orientation": ang,
		"target_type": BERSAGLIO_TIPO_ABBATTIBILE if abbattibile else BERSAGLIO_TIPO_FISSO,
		# `rimbalzo` dell'editor (se c'è) è l'elasticità del bersaglio; gli altri valori sono i predefiniti di VUPIICS
		"elasticity": float(e.get("rimbalzo", BERSAGLIO_ELASTICITA)),
		"elasticity_falloff": BERSAGLIO_CALO,
		"friction": BERSAGLIO_ATTRITO,
		"scatter": BERSAGLIO_DISPERSIONE,
		"threshold": BERSAGLIO_SOGLIA,
		"hit_event": true,
		"legacy_mode": false,
		"is_dropped": false,
		"drop_speed": BERSAGLIO_VELOCITA_GIU,
		"raise_delay": BERSAGLIO_RITARDO_ALZATA,
		"collidable": true,
		"visible": not bool(e.get("invisibile", false)),
		"overwrite_physics": true,
		"surface": "",
		"livello": int(e.get("livello", 0)),
	}


# ================================================================================================================
## Le forme d'urto (formato «urti_tutti») dei pezzi di F4b-2.
static func _urti_kicker(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["radius_urto"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	return {
		"parte": str(p["name"]),
		"tipo": "sensore",
		"ruolo": "kicker",
		"attivo": bool(p["enabled"]),
		"p": [x, y, r],
		"box": [x - r, y - r, zl, x + r, y + r, zl + float(p["hit_height"])],
		"elasticita": 0.3,
		"caduta_elasticita": 0.0,
		"attrito": 0.3,
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
	}


static func _urti_spinner(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = p["center"]
	var cx := float(c["x"])
	var cy := float(c["y"])
	var lung := float(p["length"])
	var ra := deg_to_rad(float(p["rotation"]))
	var t := Vector2(cos(ra), sin(ra))
	# riquadro dei due segmenti d'asse estesi di PHYS_SKIN (physics/collideex.cpp 911-946), quota 0..2·PHYS_SKIN
	var half := lung * 0.5 + PELLE
	var a := Vector2(cx, cy) - t * half
	var b := Vector2(cx, cy) + t * half
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	out.append({
		"parte": str(p["name"]), "tipo": "spinner", "ruolo": "nulla", "attivo": true,
		"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zl + 2.0 * PELLE],
		"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": 0.3,
		"dispersione_gradi": 0.0, "soglia": 0.0, "eventi": false,
	})
	if bool(p["show_bracket"]):
		# le due staffe (parts/spinner.cpp 185-199): cerchi di raggio length·0,075 ai capi dell'asse
		var hs := lung * 0.5 + lung * 0.1875
		var rz := lung * 0.075
		for sgn: float in [-1.0, 1.0]:
			var q := Vector2(cx, cy) + t * (hs * sgn)
			out.append({
				"parte": str(p["name"]), "tipo": "cerchio", "ruolo": "nulla", "attivo": true,
				"p": [q.x, q.y, rz],
				"box": [q.x - rz, q.y - rz, zl + float(p["height"]), q.x + rz, q.y + rz, zl + float(p["height"]) + 30.0],
				"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
				"soglia": 0.0, "eventi": false,
			})
	return out


static func _urti_gate(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = p["center"]
	var cx := float(c["x"])
	var cy := float(c["y"])
	var lung := float(p["length"])
	var ra := deg_to_rad(float(p["rotation"]))
	var t := Vector2(cos(ra), sin(ra))
	# riquadro del segmento d'asse esteso di PHYS_SKIN (physics/collideex.cpp 181-200), quota 0..2·PHYS_SKIN
	var half := lung * 0.5
	var hs := half + PELLE
	var a := Vector2(cx, cy) - t * hs
	var b := Vector2(cx, cy) + t * hs
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + 2.0 * PELLE
	out.append({
		"parte": str(p["name"]), "tipo": "cancello", "ruolo": "nulla", "attivo": bool(p["collidable"]),
		"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
		"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]), "soglia": 0.0, "eventi": true,
	})
	if not bool(p["two_way"]):
		# il segmento rigido del senso unico: da centro + (half+25)·tangente a centro − (half+25)·tangente
		# (parts/gate.cpp 268-278); il motore lo attacca al cancello come «blockseg» (carica_vpx.gd 229-231)
		out.append({
			"parte": str(p["name"]), "tipo": "linea", "ruolo": "nulla", "attivo": bool(p["collidable"]),
			"p": [b.x, b.y, a.x, a.y],
			"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
			"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": float(p["friction"]),
			"dispersione_gradi": float(p["scatter"]), "soglia": 0.0, "eventi": false,
		})
	if bool(p["show_bracket"]):
		# staffe (parts/gate.cpp 280-288): due cerchi di raggio 0,01 ai capi, in quota 0..Height
		for sgn: float in [-1.0, 1.0]:
			var q := Vector2(cx, cy) + t * (half * sgn)
			out.append({
				"parte": str(p["name"]), "tipo": "cerchio", "ruolo": "nulla", "attivo": true,
				"p": [q.x, q.y, 0.01],
				"box": [q.x - 0.01, q.y - 0.01, zl, q.x + 0.01, q.y + 0.01, zl + float(p["height"])],
				"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
				"soglia": 0.0, "eventi": false,
			})
	return out


## Le forme d'urto di un bersaglio: i triangoli, gli spigoli e i vertici della mesh del suo tipo, scalati per `size`,
## ruotati di `orientation` e spostati su `position`, come `HitTarget::PhysicSetup` (parts/hittarget.cpp 219-345).
## Per i bersagli abbattibili c'è in più il piano d'urto davanti (quello che manda l'evento e li fa cadere).
static func _urti_bersaglio(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var pos: Dictionary = p["position"]
	var sz: Dictionary = p["size"]
	var px := float(pos["x"])
	var py := float(pos["y"])
	var pz := float(pos["z"]) + _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var sx := float(sz["x"])
	var sy := float(sz["y"])
	var szz := float(sz["z"])
	var ra := deg_to_rad(float(p["orientation"]))
	var cs := cos(ra)
	var sn := sin(ra)
	var tt := int(p["target_type"])
	var abbattibile := tt == 1 or tt == 2 or tt == 7
	var elast := float(p["elasticity"])
	var calo := float(p["elasticity_falloff"])
	var attr := float(p["friction"])
	var disp := float(p["scatter"])
	var soglia := float(p["threshold"])
	var con_eventi := bool(p["hit_event"]) and bool(p["collidable"])
	var v: Array = _vertici_mesh(_vertici_bersaglio(abbattibile), sx, sy, szz, cs, sn, px, py, pz)
	var ind: Array = _indici_bersaglio(abbattibile)
	var spigoli := {}
	# i triangoli del corpo: eventi solo se il bersaglio è in modo «legacy» (hittarget.cpp 250-260, 325-343)
	_aggiungi_triangoli(out, p["name"], v, ind, bool(p["legacy_mode"]) and con_eventi, elast, calo, attr, disp, soglia, spigoli)
	# i vertici (HitPoint di ogni vertice della mesh)
	for q in v:
		out.append({"parte": str(p["name"]), "tipo": "punto3d", "ruolo": "bersaglio",
			"attivo": bool(p["collidable"]), "box": [q.x, q.y, q.z, q.x, q.y, q.z],
			"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
			"soglia": soglia, "eventi": bool(p["legacy_mode"]) and con_eventi})
	if abbattibile and not bool(p["legacy_mode"]):
		# il piano d'urto davanti (hittarget.cpp 268-313): i suoi vertici hanno y + 0,18 × ScaleY
		var pv: Array = []
		var piano := BersagliMeshVPX.PIANO_VERT
		var n: int = piano.size() / 3
		for i in n:
			var x: float = float(piano[i * 3]) * sx
			var y: float = (float(piano[i * 3 + 1]) + float(BersagliMeshVPX.PIANO_OFFSET)) * sy
			var z: float = float(piano[i * 3 + 2]) * szz
			pv.append(Vector3(x * cs - y * sn + px, x * sn + y * cs + py, z + pz))
		_aggiungi_triangoli(out, p["name"], pv, BersagliMeshVPX.PIANO_IND, con_eventi, elast, calo, attr, disp, soglia, spigoli)
		for q in pv:
			out.append({"parte": str(p["name"]), "tipo": "punto3d", "ruolo": "bersaglio",
				"attivo": bool(p["collidable"]), "box": [q.x, q.y, q.z, q.x, q.y, q.z],
				"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
				"soglia": soglia, "eventi": con_eventi})
	return out


static func _vertici_bersaglio(abbattibile: bool) -> Array:
	return BersagliMeshVPX.DROP_VERT if abbattibile else BersagliMeshVPX.RETTANGOLO_VERT


static func _indici_bersaglio(abbattibile: bool) -> Array:
	return BersagliMeshVPX.DROP_IND if abbattibile else BersagliMeshVPX.RETTANGOLO_IND


## Vertici della mesh scalati per (sx, sy, sz), ruotati di ra con (cs, sn) e spostati su (px, py, pz), come
## `HitTarget::TransformVertices` (hittarget.cpp 426-445).
static func _vertici_mesh(vert: Array, sx: float, sy: float, sz: float, cs: float, sn: float, px: float, py: float, pz: float) -> Array:
	var out: Array = []
	for i in range(0, vert.size(), 3):
		var x: float = float(vert[i]) * sx
		var y: float = float(vert[i + 1]) * sy
		var z: float = float(vert[i + 2]) * sz
		out.append(Vector3(x * cs - y * sn + px, x * sn + y * cs + py, z + pz))
	return out


## I triangoli (tipo «triangolo», nel verso di VPX: i0, i2, i1) e i loro spigoli (tipo «filo», una volta sola per
## coppia di vertici, come `addedEdges` di hittarget.cpp 354-360).
static func _aggiungi_triangoli(out: Array, nome: String, v: Array, ind: Array, eventi: bool,
		elast: float, calo: float, attr: float, disp: float, soglia: float, spigoli: Dictionary) -> void:
	var i := 0
	while i + 2 < ind.size():
		var i0: int = int(ind[i])
		var i1: int = int(ind[i + 1])
		var i2: int = int(ind[i + 2])
		i += 3
		if i0 >= v.size() or i1 >= v.size() or i2 >= v.size():
			continue
		var A: Vector3 = v[i0]
		var B: Vector3 = v[i2]
		var C: Vector3 = v[i1]
		var nrm := (C - A).cross(B - A)
		if nrm.length_squared() < 1e-12:
			continue                      # triangolo degenere (HitTriangle::IsDegenerate)
		nrm = nrm.normalized()
		out.append({"parte": nome, "tipo": "triangolo", "ruolo": "bersaglio", "attivo": true,
			"p": [A.x, A.y, A.z, B.x, B.y, B.z, C.x, C.y, C.z],
			"normale": [nrm.x, nrm.y, nrm.z],
			"box": [minf(A.x, minf(B.x, C.x)), minf(A.y, minf(B.y, C.y)), minf(A.z, minf(B.z, C.z)),
				maxf(A.x, maxf(B.x, C.x)), maxf(A.y, maxf(B.y, C.y)), maxf(A.z, maxf(B.z, C.z))],
			"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
			"soglia": soglia, "eventi": eventi})
		for coppia in [[i0, i1, A, B], [i1, i2, B, C], [i2, i0, C, A]]:
			var ka: int = mini(int(coppia[0]), int(coppia[1]))
			var kb: int = maxi(int(coppia[0]), int(coppia[1]))
			var k := "%d|%d" % [ka, kb]
			if spigoli.has(k):
				continue
			spigoli[k] = true
			var P: Vector3 = coppia[2]
			var Q: Vector3 = coppia[3]
			out.append({"parte": nome, "tipo": "filo", "ruolo": "bersaglio", "attivo": true,
				"p": [P.x, P.y, P.z, Q.x, Q.y, Q.z],
				"box": [minf(P.x, Q.x), minf(P.y, Q.y), minf(P.z, Q.z), maxf(P.x, Q.x), maxf(P.y, Q.y), maxf(P.z, Q.z)],
				"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
				"soglia": soglia, "eventi": eventi})


## Le forme d'urto di un sensore: un segmento per lato del rettangolo (in quota 0…HitHeight−8) e il poligono in cima
## (a 2·PHYS_SKIN), come `Trigger::PhysicSetup` (parts/trigger.cpp 167-205).
static func _urti_sensore(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var drag: Array = p.get("dragpoints", [])
	var pts: Array = []
	for d in drag:
		if d is Dictionary:
			var c: Dictionary = d.get("center", {})
			pts.append(Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))))
	if pts.size() < 3:
		return out
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM + float(p.get("quota", 0.0)) * VPU_PER_MM
	var zh := zl + maxf(float(p["hit_height"]) - 8.0, 0.0)
	var zp := zl + 2.0 * PELLE
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		out.append({"parte": str(p["name"]), "tipo": "sensore", "ruolo": "sensore", "attivo": true,
			"p": [a.x, a.y, b.x, b.y],
			"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
			"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
			"soglia": 0.0, "eventi": false})
	var pol: Array = []
	var bmin := Vector3(1e30, 1e30, zp)
	var bmax := Vector3(-1e30, -1e30, zp)
	for q in pts:
		pol.append([q.x, q.y, zp])
		bmin = Vector3(minf(bmin.x, q.x), minf(bmin.y, q.y), zp)
		bmax = Vector3(maxf(bmax.x, q.x), maxf(bmax.y, q.y), zp)
	out.append({"parte": str(p["name"]), "tipo": "poligono", "ruolo": "sensore", "attivo": true, "p": pol,
		"box": [bmin.x, bmin.y, bmin.z, bmax.x, bmax.y, bmax.z],
		"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
		"soglia": 0.0, "eventi": false})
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
