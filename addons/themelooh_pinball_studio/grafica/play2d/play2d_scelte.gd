# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): le DECISIONI di Play2D sui pezzi (passo G1a del piano
## PIANO_GRAFICA_COME_PLAY2D.md; nessun disegno). Per un fotogramma di gioco restituisce l'elenco ordinato di ciò che
## Play2D disegnerebbe nei passi «pezzi ordinati» (DrawPezziOrdinati 2640-2677), «palette» (DrawParts con flippers = 2,
## 4097) e «sopra le palline» (DrawParts con overBalls = true, 4109), con il fotogramma scelto e il valore che lo muove.
## Funzioni tradotte: FlipperAboveBall (2086-2099), IsState (2101), PartState (2104-2121), StatePartOverBall
## (2126-2183) con ProjectBall (594-630), PezzoTrasparente (2200-2208), ProfonditaPunto (2213-2218), QuotaPezzo
## (2224-2274), ProfonditaPezzo (2278-2284), BumperPoseDistance (2351-2362), la scelta del fotogramma di DrawParts
## (2369-2475, senza il ramo di prova PLAY2D_PROVA_PEZZI 2441-2456), ScriptPartFrame (2532-2628, con l'isteresi
## ISTERESI_POSA 2588 e posaDisegnata per parte 175/2589-2597, senza i log 2598-2607) e l'ordinamento di
## DrawPezziOrdinati (2640-2677). Lo stato vivo si legge da Play2DFonte; la cottura da Play2DDati.
## Ogni voce dell'elenco: {parte (nome), tipo (sp.kind), fotogramma (indice in parte.fotogrammi), valore, modo
## (Frame::mode), mobile (SpritePart::mobile), profondita, trasparente (Pezzo2D, 2186-2193)}.
class_name Play2DScelte
extends RefCounted

# Caricati per percorso: le decisioni si provano anche quando la cache delle classi globali non conosce ancora questi
# file (stessa scelta di tests/test_play2d_dati.gd per Play2DDati).
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DFonte := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd")

## Play2D.cpp:2588: ISTERESI_POSA, di quanto una posa nuova deve essere più vicina per cambiare (mezze pose)
const ISTERESI_POSA := 0.5
## Play2D.cpp:2430-2431: (float)(2.0 * M_PI), il giro in float (fmodf/min sul giro dello spinner)
const GIRO_SPINNER := 6.2831854820251465

## La cottura (strutture di Play2DDati): camera, vp, dimensioni cotte, parti
var _dati: Play2DDati
## Lo stato vivo (fonte: tavolo, script, palline)
var _fonte: Play2DFonte
## s_parts (Play2D.cpp:187, riempito a 1257): le parti di dati.parti con almeno un fotogramma, nell'ordine della
## cottura. In C++ una parte senza fotogrammi non entra in s_parts (1257).
var _parti: Array = []
## SpritePart::posaDisegnata (Play2D.cpp:175), una per voce di _parti (parte della cottura), -1 = nessuna posa ancora
## disegnata (2589). G5c: Array (non Packed) cosi' il C++ del disegno (Play2DDisegnoCpp) e GDScript condividono lo
## stesso stato dell'isteresi (Play2DPalla lo legge da qui per le pose con profondita').
var _posa_disegnata: Array = []
## G5b (prestazioni, stessi risultati): _indici_script = parti dello script (ScriptPartFrame 2532-2628: solo
## script/script_rot/script_img/registro possono dare un fotogramma), _indici_pezzi = parti che DrawParts (2369-2410)
## puo' disegnare in pezzi_ordinati (flippers = 1: spinner, cancello, bumper, bersaglio, lanciatore, trigger),
## _indici_flipper = palette (flippers = 2), _indici_sopra = sopra le palline (2464: flipper e parti per stato).
## _nomi_con_rot: nomi che hanno anche script_rot/script_img/registro (2539-2542).
var _indici_script: Array = []
var _indici_pezzi: Array = []
var _indici_flipper: Array = []
var _indici_sopra: Array = []
var _nomi_con_rot := {}
## Dati fissi per parte: profondita' e trasparente (voce 2186-2193), punto e rettangolo di StatePartOverBall
## (2126-2160), limit/tilt del bumper (2354-2359), quota base del flipper (2088)
var _voci_statiche := {}
var _sopra_statiche := {}
var _bumper_statici := {}
var _flipper_statici := {}
## Palline del fotogramma in corso (lette una volta per chiamata di pezzi_ordinati / sopra_palline)
var _palline_frame: Array = []
var _palline_frame_pronte := false


func _init(dati: Play2DDati, fonte: Play2DFonte) -> void:
	_dati = dati
	_fonte = fonte
	# Play2D.cpp:1257: if (!sp.frames.empty()) s_parts.push_back(...)
	for p in dati.parti:
		var sp: Dictionary = p
		var frames = sp.get("fotogrammi", null)
		if frames is Array and (frames as Array).size() > 0:
			_parti.append(sp)
	_posa_disegnata.resize(_parti.size())
	_posa_disegnata.fill(-1)
	for i in _parti.size():
		var spi: Dictionary = _parti[i]
		var kind := str(spi["tipo"])
		if kind == "script" or kind == "script_rot" or kind == "script_img" or kind == "registro":
			_indici_script.append(i)
			if kind != "script":
				_nomi_con_rot[str(spi["nome"])] = true
		if kind == "spinner" or kind == "cancello" or kind == "bumper" or kind == "bersaglio" \
				or kind == "lanciatore" or kind == "trigger":
			_indici_pezzi.append(i)
		if kind == "flipper":
			_indici_flipper.append(i)
		if kind == "flipper" or kind == "bumper" or kind == "bersaglio" or kind == "lanciatore" or kind == "trigger":
			_indici_sopra.append(i)


func _palline_adesso() -> Array:
	if _palline_frame_pronte:
		return _palline_frame
	return _fonte.palline()


## Passo «pezzi ordinati»: DrawPezziOrdinati (Play2D.cpp:2640-2677). Pezzi dello script (ScriptPartFrame) e pezzi
## disegnati per stato (DrawParts con flippers = 1, 2652), ordinati: opachi dal più lontano (profondita maggiore =
## più lontano, 2663), poi i trasparenti nell'ordine della cottura; a pari profondità l'ordine della cottura (2656-2664).
func pezzi_ordinati() -> Array:
	var pezzi: Array = []
	_palline_frame = _fonte.palline()
	_palline_frame_pronte = true
	# Play2D.cpp:2644-2651: pezzi cambiati dallo script (riposo, palla e flipper esclusi: 2646-2647). ScriptPartFrame
	# (2532-2535) da' -1 per ogni altro tipo: si scorrono solo le parti dello script (_indici_script), stesso ordine.
	for i in _indici_script:
		var sp: Dictionary = _parti[int(i)]
		var fi := _script_part_frame(sp, int(i))
		if fi >= 0 and float(sp["fotogrammi"][fi]["w"]) > 0.0:
			# Play2D.cpp:2650: valore 0 per i pezzi dello script
			pezzi.append(_voce(sp, fi, 0.0))
	# Play2D.cpp:2652: DrawParts(rd, mvp, false, 1, &pezzi), raccolti invece che disegnati. _scegli_pezzo da' {} per
	# ripi, luci, script, flasher e flipper (2374-2410): si scorrono solo i tipi che puo' disegnare, stesso ordine.
	for i in _indici_pezzi:
		var voce := _scegli_pezzo(_parti[int(i)], false, 1)
		if not voce.is_empty():
			pezzi.append(voce)
	_palline_frame_pronte = false
	# Play2D.cpp:2656-2664: std::stable_sort
	return _ordina_stabile(pezzi)


## Passo «palette»: DrawParts(rd, mvp, false, 2) (Play2D.cpp:4097), solo i flipper, dopo luci e flasher bassi
## (4093-4097). In DrawParts (2376) flippers = 2 salta tutto quello che non è "flipper"; overBalls falso; nessun
func palette() -> Array:
	var out: Array = []
	# con flippers = 2 DrawParts (2376-2377) salta tutto quello che non e' flipper: si scorrono solo i flipper
	for i in _indici_flipper:
		var voce := _scegli_pezzo(_parti[int(i)], false, 2)
		if not voce.is_empty():
			out.append(voce)
	return out


## Passo «sopra le palline»: DrawParts(rd, mvp, true) (Play2D.cpp:4109), dopo DrawBallMasked (4106-4108):
## i flipper su un piano alto con una pallina che passa sotto (FlipperAboveBall, 2383) e i pezzi per stato davanti a
func sopra_palline() -> Array:
	var out: Array = []
	_palline_frame = _fonte.palline()
	_palline_frame_pronte = true
	# over_balls = true (2378-2384,2464): _scegli_pezzo puo' dare una voce solo per i flipper (flipper alti con pallina
	# sotto) e per le parti per stato; ogni altro tipo esce da 2409-2410 con {}
	for i in _indici_sopra:
		var voce := _scegli_pezzo(_parti[int(i)], true, 0)
		if not voce.is_empty():
			out.append(voce)
	_palline_frame_pronte = false
	return out


# ---------------------------------------------------------------------------------------------------------------------
# FlipperAboveBall (Play2D.cpp:2086-2099): paletta su un piano alto (superficie >= 10) con una pallina sotto, vicina
func _flipper_statico(nome: String) -> Array:
	# 2088: base = GetSurfaceHeight(flipper->m_d.m_szSurface, Center.x, Center.y) (dato fisso del tavolo: in cache)
	var fs = _flipper_statici.get(nome)
	if fs == null:
		var c0 := _fonte.centro(nome)
		fs = [c0, _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), c0.x, c0.y)]
		_flipper_statici[nome] = fs
	return fs


func _flipper_above_ball(nome: String) -> bool:
	var fs := _flipper_statico(nome)
	var c: Vector2 = fs[0]
	var quota_base: float = fs[1]
	# 2089-2090: flipper sul piano principale: le palline non gli stanno mai sotto
	if quota_base < 10.0:
		return false
	# 2091-2097: pallina visibile, p.z + raggio < base + 1, entro 400 unità dal centro della paletta
	for b in _palline_adesso():
		var p: Vector3 = b["pos"]
		var dx := p.x - c.x
		var dy := p.y - c.y
		if bool(b["visibile"]) and p.z + float(b["raggio"]) < quota_base + 1.0 and dx * dx + dy * dy < 400.0 * 400.0:
			return true
	return false


# IsState (Play2D.cpp:2101)
func _is_state(kind: String) -> bool:
	return kind == "bumper" or kind == "bersaglio" or kind == "lanciatore" or kind == "trigger"


# PartState (Play2D.cpp:2104-2121): stato del pezzo disegnato per stato (anello del bumper, bersaglio, molla, trigger)
func _part_state(sp: Dictionary) -> float:
	var nome: String = str(sp["nome"])
	# 2106: switch (sp.part->GetItemType())
	match _fonte.tipo_pezzo(nome):
		"bumper":
			# 2110-2111: GetHitCircle() ? m_bumperanim_ringAnimOffset : 0 (anello_bumper dà 0 se manca)
			return _fonte.anello_bumper(nome)
		"hittarget":
			return _fonte.scostamento_bersaglio(nome)  # 2113
		"trigger":
			return _fonte.scostamento_trigger(nome)  # 2114
		"plunger":
			# 2117-2118: GetHitPlunger() ? m_plungerMover.m_pos : 0 (posizione_molla dà 0 se manca)
			return _fonte.posizione_molla(nome)
	return 0.0  # 2120


# ProjectBall (Play2D.cpp:594-630): centro e raggio orizzontale della pallina in spazio clip. Restituisce
# Vector3(cx, cy, rx). Con la camera della cottura (s_haveVP) usa s_vp in doppia precisione (596-613); altrimenti la
# vista viva (614-619).
func _project_ball(p: Vector3, raggio: float) -> Vector3:
	if _dati.ha_vp:
		var vp := _dati.vp
		# 598-608: proj(p) e proj(p + (r, 0, 0)): q[k] = x*vp[k] + y*vp[4+k] + z*vp[8+k] + vp[12+k], ox = q0/q3, oy = q1/q3
		var c := _proietta_vp(p, vp)
		var e := _proietta_vp(Vector3(p.x + raggio, p.y, p.z), vp)
		# 609-611: cx, cy in float; rx = |ex - x|
		return Vector3(c.x, c.y, absf(e.x - c.x))
	return _fonte.proietta_viva(p, raggio)


func _proietta_vp(p: Vector3, vp: PackedFloat64Array) -> Vector2:
	var q0 := p.x * vp[0] + p.y * vp[4] + p.z * vp[8] + vp[12]
	var q1 := p.x * vp[1] + p.y * vp[5] + p.z * vp[9] + vp[13]
	var q3 := p.x * vp[3] + p.y * vp[7] + p.z * vp[11] + vp[15]
	return Vector2(q0 / q3, q1 / q3)


# StatePartOverBall (Play2D.cpp:2126-2183): un pezzo disegnato per stato nasconde una pallina che gli sta dietro
# (più lontana dall'occhio) e che lo copre sullo schermo; allora si disegna dopo le palline.
## G5c: i dati fissi di StatePartOverBall (Play2D.cpp:2126-2161) per una parte, senza le palline; [] se il tipo non
## nasconde mai una pallina (2150). Stessa cache di _state_part_over_ball.
func _sopra_statica(sp: Dictionary) -> Array:
	var nome: String = str(sp["nome"])
	var tipo := _fonte.tipo_pezzo(nome)
	if tipo != "bumper" and tipo != "hittarget" and tipo != "plunger":
		return []  # 2150: gli altri tipi non vanno mai sopra una pallina
	var chiave: String = nome + "\t" + str(sp["tipo"])
	var st = _sopra_statiche.get(chiave)
	if st == null:
		var a: Vector3
		# 2130-2151: punto del pezzo, per tipo; gli altri tipi non vanno mai sopra una pallina (2150)
		if tipo == "bumper":
			# 2134-2135: (vCenter.x, vCenter.y, GetSurfaceHeight(szSurface, x, y) + 25); per il bumper GetCenter è vCenter
			var c := _fonte.centro(nome)
			a = Vector3(c.x, c.y, _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), c.x, c.y) + 25.0)
		elif tipo == "hittarget":
			# 2140-2141: (vPosition.x, vPosition.y, vPosition.z + 25)
			var pos := _fonte.posizione_pezzo(nome)
			a = Vector3(pos.x, pos.y, pos.z + 25.0)
		else:
			# 2146-2147: (m_v.x, m_v.y - m_stroke, GetSurfaceHeight(szSurface, m_v.x, m_v.y) + 25)
			var mv := _fonte.posizione_molla_xy(nome)
			a = Vector3(mv.x, mv.y - _fonte.corsa_molla(nome), _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), mv.x, mv.y) + 25.0)
		# 2152-2160: rettangolo di schermo del pezzo (pixel cotti), su tutti i fotogrammi con w > 0
		var x0 := 1e9
		var y0 := 1e9
		var x1 := -1e9
		var y1 := -1e9
		for f in sp["fotogrammi"]:
			if float(f["w"]) > 0.0:
				x0 = minf(x0, float(f["x"]))
				y0 = minf(y0, float(f["y"]))
				x1 = maxf(x1, float(f["x"]) + float(f["w"]))
				y1 = maxf(y1, float(f["y"]) + float(f["h"]))
		# 2161: da = distanza del pezzo dall'occhio (s_cam)
		var cam := _dati.camera
		var da := sqrt((a.x - cam[0]) * (a.x - cam[0]) + (a.y - cam[1]) * (a.y - cam[1]) + (a.z - cam[2]) * (a.z - cam[2]))
		st = [a, x0, y0, x1, y1, da]
		_sopra_statiche[chiave] = st
	return st


func _state_part_over_ball(sp: Dictionary) -> bool:
	var st := _sopra_statica(sp)
	if st.is_empty():
		return false
	var ap: Vector3 = st[0]
	var qx0: float = st[1]
	var qy0: float = st[2]
	var qx1: float = st[3]
	var qy1: float = st[4]
	var da_f: float = st[5]
	var cam := _dati.camera
	# 2162-2175: ogni pallina visibile
	for b in _palline_adesso():
		if not bool(b["visibile"]):
			continue
		var p: Vector3 = b["pos"]
		# 2167-2169: ProjectBall -> bx = (cx+1)*0.5*bakedW, by = (1-cy)*0.5*bakedH, br = rx*0.5*bakedW
		var pr := _project_ball(p, float(b["raggio"]))
		var bx := (pr.x + 1.0) * 0.5 * _dati.baked_w
		var by := (1.0 - pr.y) * 0.5 * _dati.baked_h
		var br := pr.z * 0.5 * _dati.baked_w
		# 2170-2171: pallina fuori dal rettangolo del pezzo
		if bx + br < qx0 or bx - br > qx1 or by + br < qy0 or by - br > qy1:
			continue
		# 2172-2174: db > da: la pallina è più lontana del pezzo, che la copre
		var db := sqrt((p.x - cam[0]) * (p.x - cam[0]) + (p.y - cam[1]) * (p.y - cam[1]) + (p.z - cam[2]) * (p.z - cam[2]))
		if db > da_f:
			return true
	return false


# PezzoTrasparente (Play2D.cpp:2200-2208): pezzo che VPX disegna nel passaggio trasparente (flasher, primitiva con
# alpha < 100): resta fuori dall'ordinamento e va dopo tutti gli opachi.
func _pezzo_trasparente(nome: String) -> bool:
	match _fonte.tipo_pezzo(nome):
		"flasher":
			return true  # 2204
		"primitive":
			return _fonte.alpha_primitiva(nome) < 100.0  # 2205
	return false  # 2206


# ProfonditaPunto (Play2D.cpp:2213-2218): w della proiezione (distanza dall'occhio, più grande = più lontano), in
# doppia precisione. Senza camera della cottura: 0.
func _profondita_punto(x: float, y: float, z: float) -> float:
	if not _dati.ha_vp:
		return 0.0
	var vp := _dati.vp
	return x * vp[3] + y * vp[7] + z * vp[11] + vp[15]


# QuotaPezzo (Play2D.cpp:2224-2274): quota (z) della CIMA del pezzo, dai dati del motore
func _quota_pezzo(nome: String, x: float, y: float) -> float:
	if not _fonte.ha_tavolo():
		return 0.0  # 2227-2228
	match _fonte.tipo_pezzo(nome):
		"primitive":
			# 2232-2236: m_vPosition.z + 0.5 * m_vSize.z
			return _fonte.posizione_pezzo(nome).z + 0.5 * _fonte.dimensione_pezzo(nome).z
		"bumper":
			# 2237-2241: superficie(szSurface) + m_heightScale
			return _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), x, y) + _fonte.altezza_scala_bumper(nome)
		"hittarget":
			# 2242-2246: m_vPosition.z + 0.5 * m_vSize.z
			return _fonte.posizione_pezzo(nome).z + 0.5 * _fonte.dimensione_pezzo(nome).z
		"light", "trigger", "plunger":
			# 2247-2249: superficie(szSurface)
			return _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), x, y)
		"spinner", "gate":
			# 2250-2259: superficie(szSurface) + m_height
			return _fonte.altezza_superficie(_fonte.superficie_pezzo(nome), x, y) + _fonte.altezza_pezzo(nome)
		"flasher", "rubber":
			# 2260-2261: m_height
			return _fonte.altezza_pezzo(nome)
		"ramp", "surface":
			# 2262-2271: max(heightbottom, heighttop)
			return maxf(_fonte.quota_bassa(nome), _fonte.quota_alta(nome))
	# 2272: default: superficie("")
	return _fonte.altezza_superficie("", x, y)


# ProfonditaPezzo (Play2D.cpp:2278-2284): profondità del pezzo = ProfonditaPunto del suo centro alla sua quota di cima
func _profondita_pezzo(nome: String) -> float:
	# 2280-2281: !s_haveVP || g_pplayer == nullptr || g_pplayer->m_ptable == nullptr -> 0
	if not _dati.ha_vp or not _fonte.ha_tavolo():
		return 0.0
	var c := _fonte.centro(nome)  # 2282: sp.part->GetCenter()
	return _profondita_punto(c.x, c.y, _quota_pezzo(nome, c.x, c.y))  # 2283


# BumperPoseDistance (Play2D.cpp:2351-2362): quanto una posa cotta del bumper è lontana dallo stato di VPX (anello e
# inclinazione della gonna), ognuno misurato nel passo che la cottura ha potuto fare
func _bumper_statico(sp: Dictionary) -> Array:
	var nome: String = str(sp["nome"])
	var bs = _bumper_statici.get(nome)
	if bs == null:
		# 2354: limit = max(m_ringDropOffset + m_heightScale * 0.5, 1e-3)
		var limit := maxf(_fonte.scostamento_anello_bumper(nome) + _fonte.altezza_scala_bumper(nome) * 0.5, 1e-3)
		# 2355-2359: tilt = inclinazione massima fra i fotogrammi; se non c'è nesuna posa inclinata, 1
		var tilt := 0.0
		for q in sp["fotogrammi"]:
			var qx := float(q["gonna_rotx"])
			var qy := float(q["gonna_roty"])
			tilt = maxf(tilt, sqrt(qx * qx + qy * qy))
		if tilt < 1e-3:
			tilt = 1.0
		bs = [limit, tilt]
		_bumper_statici[nome] = bs
	return bs


func _bumper_pose_distance(sp: Dictionary, f: Dictionary, ring: float, rotx: float, roty: float) -> float:
	var bs := _bumper_statico(sp)
	var limit_f: float = bs[0]
	var tilt_f: float = bs[1]
	# 2360-2361: |anello - ring| / limit + |gonna - gonna viva| / tilt
	var dx := float(f["gonna_rotx"]) - rotx
	var dy := float(f["gonna_roty"]) - roty
	return absf(float(f["anello"]) - ring) / limit_f + sqrt(dx * dx + dy * dy) / tilt_f


# Distanza di un fotogramma dallo stato vivo (Play2D.cpp:2423-2434): bumper sulla posa (anello + gonna), spinner sul
# giro (distanza circolare), gli altri sul valore
func _distanza_fotogramma(sp: Dictionary, f: Dictionary, kind: String, value: float, ring: float, rotx: float, roty: float) -> float:
	if kind == "bumper":
		return _bumper_pose_distance(sp, f, ring, rotx, roty)  # 2425-2426
	var d := absf(float(f["valore"]) - value)  # 2427
	if kind == "spinner":
		# 2428-2432: d = fmodf(d, 2pi); d = min(d, 2pi - d)
		d = fmod(d, GIRO_SPINNER)
		d = minf(d, GIRO_SPINNER - d)
	return d


# Scelta del fotogramma di DrawParts (Play2D.cpp:2369-2475). Restituisce la voce dell'elenco, o {} se il pezzo non si
# disegna in questo passo. over_balls = passo dopo le palline (2364-2365); flippers: 0 = tutte le parti, 1 = tutte ma
# i flipper, 2 = solo i flipper (2366). Senza il ramo di prova PLAY2D_PROVA_PEZZI (2441-2456).
func _scegli_pezzo(sp: Dictionary, over_balls: bool, flippers: int) -> Dictionary:
	var kind: String = str(sp["tipo"])
	var nome: String = str(sp["nome"])
	# 2374-2375: riposo e palla sono disegnati da DrawRestLayer / DrawBall
	if kind == "riposo" or kind == "palla":
		return {}
	# 2376-2377: filtro dei flipper per passo
	if (flippers == 1 and kind == "flipper") or (flippers == 2 and kind != "flipper"):
		return {}
	# 2378-2384: pezzi per stato contro le palline; nel passo sopra le palline, solo i flipper alti con pallina sotto
	if _is_state(kind):
		if _state_part_over_ball(sp) != over_balls:
			return {}
	elif over_balls and (kind != "flipper" or not _flipper_above_ball(nome)):
		return {}
	# 2385-2410: il valore che muove il pezzo, per tipo
	var value := 0.0
	if kind == "flipper":
		# 2387-2391: senza HitFlipper la paletta si salta
		var a = _fonte.angolo_paletta(nome)
		if a == null:
			return {}
		value = float(a)
	elif kind == "spinner":
		# 2393-2398
		var a = _fonte.angolo_spinner(nome)
		if a == null:
			return {}
		value = float(a)
	elif kind == "cancello":
		# 2400-2405
		var a = _fonte.angolo_cancello(nome)
		if a == null:
			return {}
		value = float(a)
	elif _is_state(kind):
		# 2407-2408: PartState
		value = _part_state(sp)
	else:
		# 2409-2410: le luci sono disegnate da DrawLights; le altre parti (script, flasher) non passano di qui
		return {}
	# 2413-2421: il bumper è seguito su entrambi i numeri (anello e gonna)
	var bumper_ring := 0.0
	var bumper_rotx := 0.0
	var bumper_roty := 0.0
	if kind == "bumper":
		bumper_ring = _fonte.anello_bumper(nome)
		var gonna := _fonte.gonna_bumper(nome)
		bumper_rotx = gonna.x
		bumper_roty = gonna.y
	# 2435-2438: fotogramma più vicino allo stato vivo (a pari distanza resta il primo: il confronto è <)
	var frames: Array = sp["fotogrammi"]
	var best := 0
	var best_d := _distanza_fotogramma(sp, frames[0], kind, value, bumper_ring, bumper_rotx, bumper_roty)
	for i in range(1, frames.size()):
		var d := _distanza_fotogramma(sp, frames[i], kind, value, bumper_ring, bumper_rotx, bumper_roty)
		if d < best_d:
			best = i
			best_d = d
	# 2439-2440: w <= 0 = niente da mostrare (bersaglio abbassato)
	if float(frames[best]["w"]) <= 0.0:
		return {}
	# 2457-2460: voce raccolta (Pezzo2D: 2186-2193). In C++ profondita e trasparente si calcolano solo per la raccolta
	# (2460); qui si calcolano per ogni voce perché sono letture pure, senza effetti (non cambiano nessun passo).
	return _voce(sp, best, value)


# Voce dell'elenco: {parte, tipo, fotogramma, valore, modo, mobile, profondita, trasparente} (Pezzo2D 2186-2193)
func _voce(sp: Dictionary, fotogramma: int, valore: float) -> Dictionary:
	var fr: Dictionary = sp["fotogrammi"][fotogramma]
	var nome: String = str(sp["nome"])
	var chiave: String = nome + "\t" + str(sp["tipo"])
	var st = _voci_statiche.get(chiave)
	if st == null:
		st = {
			"profondita": _profondita_pezzo(nome),  # ProfonditaPezzo (2278-2284)
			"trasparente": _pezzo_trasparente(nome),  # PezzoTrasparente (2200-2208)
			"mobile": bool(sp["mobile"]),  # SpritePart::mobile (2673)
		}
		_voci_statiche[chiave] = st
	return {
		"parte": nome,
		"tipo": str(sp["tipo"]),
		"fotogramma": fotogramma,
		"valore": valore,
		"modo": int(fr["modo"]),  # Frame::mode (2186-2190: il disegno mosso è di G2)
		"mobile": bool(st["mobile"]),
		"profondita": float(st["profondita"]),
		"trasparente": bool(st["trasparente"]),
	}


# ScriptPartFrame (Play2D.cpp:2532-2628): indice del fotogramma della parte cambiata dallo script, -1 = niente da
# disegnare. Aggiorna _posa_disegnata[indice] per le parti «registro» (SpritePart::posaDisegnata, 2589-2597).
func _script_part_frame(sp: Dictionary, indice: int) -> int:
	var kind: String = str(sp["tipo"])
	var nome: String = str(sp["nome"])
	# 2534-2535: con_paletta (disegnata con la paletta) o tipo non dello script -> niente
	if bool(sp["con_paletta"]) or (kind != "script" and kind != "script_rot" and kind != "script_img" and kind != "registro"):
		return -1
	# 2536: shown = !showHide || (Visible && !IsDropped)
	var shown := not bool(sp["mostra_nascondi"]) or (_fonte.leggi_bool(nome, "Visible", true) and not _fonte.leggi_bool(nome, "IsDropped", false))
	var frames: Array = sp["fotogrammi"]
	if kind == "script":
		# 2539-2542: una parte che ha anche script_rot / script_img / registro è disegnata da quelle (una immagine sola)
		if _nomi_con_rot.has(nome):
			return -1
		# 2543: mostrato -> l'ultimo fotogramma (valore 1 = mostrato)
		return frames.size() - 1 if shown else -1
	# 2545-2546: nascosto -> niente
	if not shown:
		return -1
	if kind == "registro":
		# 2547-2609: parti mosse dal registro del tavolo (campi numerici, una posa per ogni combinazione)
		var campi: Array = sp["campi"]
		if campi.is_empty() or frames.is_empty():  # 2553-2554
			return -1
		var best := -1
		var best_d := 0.0
		for i in frames.size():
			var d := _punteggio_registro(sp, frames[i], nome)
			if best < 0 or d < best_d:  # 2577-2581
				best = i
				best_d = d
		# 2588-2597: isteresi: la posa già disegnata resta finché un'altra non è più vicina di ISTERESI_POSA
		if best >= 0 and _posa_disegnata[indice] >= 0:
			for i in frames.size():
				if int(frames[i]["posa"]) == _posa_disegnata[indice]:
					if _punteggio_registro(sp, frames[i], nome) - best_d <= ISTERESI_POSA:
						best = i
					break
		# 2597: sp.posaDisegnata = best ? best->posa : -1
		_posa_disegnata[indice] = int(frames[best]["posa"]) if best >= 0 else -1
		return best
	if kind == "script_rot":
		# 2610-2619: angolo dello script sul giro (360 gradi)
		var prop: String = str(sp["proprieta_giro"])
		var a := _fonte.leggi_float(nome, "RotX" if prop == "" else prop, 0.0)  # 2612
		var best := 0
		var best_d := _distanza_giro(float(frames[0]["valore"]), a)
		for i in range(1, frames.size()):
			var d := _distanza_giro(float(frames[i]["valore"]), a)  # 2614
			if d < best_d:  # 2616: <, a pari distanza resta il primo
				best = i
				best_d = d
		return best
	# 2620-2627: script_img, l'immagine che lo script ha dato al pezzo (minuscole)
	var prop_img: String = str(sp["proprieta_immagine"])
	var cur := "" if prop_img == "" else _fonte.leggi_stringa(nome, prop_img, "").to_lower()  # 2620
	var immagini: Array = sp["immagini"]
	var best := 0  # 2621: frames[0] se nessuna immagine combacia
	for k in immagini.size():
		if str(immagini[k]).to_lower() == cur:  # 2623
			for i in frames.size():
				# 2625: (int)lroundf(f.value) == (int)k (senza break: vince l'ultimo fotogramma che combacia)
				if int(round(float(frames[i]["valore"]))) == k:
					best = i
	return best


# Punteggio di una posa del registro (Play2D.cpp:2555-2571): somma, su ogni campo, della distanza dal valore vivo
# misurata nel passo del campo (sul giro di 360 gradi se il campo è un angolo)
func _punteggio_registro(sp: Dictionary, f: Dictionary, nome: String) -> float:
	var d := 0.0
	var posa := int(f["posa"])
	for c in sp["campi"]:
		var valori: Array = c["valori"]
		# 2560: vivo = ReadFloat(campo, c.valori.empty() ? 0 : c.valori.front())
		var vivo := _fonte.leggi_float(nome, str(c["nome"]), float(valori[0]) if not valori.is_empty() else 0.0)
		# 2561: v = (posa >= 0 && posa < c.valori.size()) ? c.valori[posa] : vivo
		var v := float(valori[posa]) if posa >= 0 and posa < valori.size() else vivo
		var diff := absf(vivo - v)  # 2562
		if bool(c["angolo"]):  # 2563-2567: sul giro
			diff = fmod(diff, 360.0)
			diff = minf(diff, 360.0 - diff)
		d += diff / maxf(float(c["passo"]), 1e-4)  # 2568
	return d


# Distanza sul giro di 360 gradi (Play2D.cpp:2614)
func _distanza_giro(valore: float, a: float) -> float:
	var x := fmod(absf(valore - a), 360.0)
	return minf(x, 360.0 - x)


# Ordinamento di DrawPezziOrdinati (Play2D.cpp:2656-2664): lo stesso risultato di std::stable_sort.
#  - trasparente != trasparente: prima l'opaco (!a.trasparente);
#  - tutti e due trasparenti: resta l'ordine della cottura (return false nel C++);
#  - opachi: prima il più lontano (a.profondita > b.profondita);
#  - pari profondità: resta l'ordine della cottura.
# Array.sort_custom in Godot non è stabile: la stabilità si ottiene confrontando l'indice di cottura a parità.
func _ordina_stabile(pezzi: Array) -> Array:
	var indici: Array = []
	for i in pezzi.size():
		indici.append(i)
	indici.sort_custom(func(ia: int, ib: int) -> bool:
		var a: Dictionary = pezzi[ia]
		var b: Dictionary = pezzi[ib]
		var ta: bool = bool(a["trasparente"])
		var tb: bool = bool(b["trasparente"])
		if ta != tb:
			return not ta
		if ta:
			return ia < ib
		var da: float = float(a["profondita"])
		var db: float = float(b["profondita"])
		if da != db:
			return da > db
		return ia < ib
	)
	var out: Array = []
	for i in indici:
		out.append(pezzi[i])
	return out


## G5c (18/12/2026): i dati FISSI di una parte che servono a Play2DDisegnoCpp (l'elenco dei comandi in C++):
## profondita' e trasparente (le stesse cache di _voce, Play2D.cpp 2200-2208, 2278-2284), tipo del pezzo nel tavolo
## (PartState 2104-2121, StatePartOverBall 2126-2183), limit/tilt del bumper (2351-2362), punto e rettangolo di
## StatePartOverBall (2126-2161), centro e quota base della paletta (FlipperAboveBall 2086-2099).
func statico_parte(sp: Dictionary) -> Dictionary:
	var nome: String = str(sp["nome"])
	var chiave: String = nome + "\t" + str(sp["tipo"])
	var st = _voci_statiche.get(chiave)
	if st == null:
		st = {
			"profondita": _profondita_pezzo(nome),
			"trasparente": _pezzo_trasparente(nome),
			"mobile": bool(sp["mobile"]),
		}
		_voci_statiche[chiave] = st
	var out := {"profondita": float(st["profondita"]), "trasparente": bool(st["trasparente"]),
		"mobile": bool(st["mobile"]), "tipo_pezzo": _fonte.tipo_pezzo(nome)}
	var kind: String = str(sp["tipo"])
	if kind == "bumper":
		var bs := _bumper_statico(sp)
		out["bumper_limit"] = float(bs[0])
		out["bumper_tilt"] = float(bs[1])
	if _is_state(kind):
		var st2 := _sopra_statica(sp)
		if not st2.is_empty():
			out["sopra"] = st2
	if kind == "flipper":
		var fs := _flipper_statico(nome)
		out["flipper_centro"] = fs[0]
		out["flipper_quota"] = float(fs[1])
	return out
