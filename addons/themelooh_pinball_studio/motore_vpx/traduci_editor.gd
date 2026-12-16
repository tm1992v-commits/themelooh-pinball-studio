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


## Le forme d'urto dei muri del tavolo, generate col codice ORIGINALE di VUPIICS (F2) a partire dai pezzi di
## `muri(tavolo)`, nel formato «urti_tutti» della cottura (stessi campi: parte, tipo, ruolo, p, box, elasticita…).
static func forme(tavolo: Dictionary) -> Array:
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
static func _forza_fionda(m: Dictionary) -> float:
	if m.has("forza_fionda"):
		return maxf(float(m["forza_fionda"]) * VPU_PER_MM / 15.0, 0.0)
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
