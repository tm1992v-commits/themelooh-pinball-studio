# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): le DECISIONI di Play2D sulle LUCI e sui FLASHER (passo G1b del
## piano PIANO_GRAFICA_COME_PLAY2D.md; nessun disegno). Per un fotogramma di gioco restituisce l'elenco di ciò che Play2D
## disegnerebbe: luci() = DrawLightsPass (2821-3065, senza i log, la diagnosi s_diag e i rami di prova PLAY2D_LUCI_TUTTE
## / PLAY2D_TUTTE_ACCESE / PLAY2D_PROVA_ALONE; il controllo del formato del bersaglio s_alphaOutput non serve qui) e
## flasher(sopra_palline) = le decisioni di DrawFlashers (3165-3320) con FlasherOpacity (3100-3110), FlasherAlphaFull
## (3117-3125), FlasherFullOpacity (3130-3136) e TableHeightAt (3070-3091). Lo stato vivo si legge da Play2DFonte; la
## cottura da Play2DDati (G0: parti, fotogrammi, vp, camera, distanza.bin, atlas, flasher_cotti, flasher_script).
## Ogni voce di luci(): {parte (nome), tipo ("luce" / "luce_alone" / "bagliore"), fotogramma (indice in
## parte.fotogrammi), f, dx, dy, bagliore (null oppure {cx, cy, premoltiplicato})}.
## Ogni voce di flasher(): {nome, tipo ("cotto" / "vivo"), ...} — vedi le due funzioni sotto.
class_name Play2DLuci
extends RefCounted

# Caricati per percorso: le decisioni si provano anche quando la cache delle classi globali non conosce ancora questi
# file (stessa scelta di tests/test_play2d_dati.gd e play2d_scelte.gd).
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DFonte := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd")

## Play2D.cpp:2960: if (f < 0.004f) continue — sotto questa intensità la luce non si disegna
const SOGLIA_LUCE := 0.004
## Play2D.cpp:3103,3133,3180: FlasherData::RenderMode::FLASHER (flasher.h:25)
const MODO_FLASHER := 0
## Play2D.cpp:3282,3302-3304: FlasherData::AB_NONE / AB_ADD / AB_ABSORB (flasher.h:61-63)
const AB_NONE := 0
const AB_ADD := 1
const AB_ABSORB := 2

## La cottura (strutture di Play2DDati): vp, camera, distanza, atlas, parti, flasher_cotti, flasher_script
var _dati: Play2DDati
## Lo stato vivo (fonte: luci del tavolo, flasher del tavolo, palline)
var _fonte: Play2DFonte
## s_parts (Play2D.cpp:187, riempito a 1257): le parti di dati.parti con almeno un fotogramma, nell'ordine della
## cottura. In C++ una parte senza fotogrammi non entra in s_parts (1257).
var _parti: Array = []
## Indice in «dati.parti» -> indice in s_parts (-1 se la parte non ha fotogrammi)
var _s_parti_di_parte := PackedInt32Array()
## s_flaCotti (Play2D.cpp:637, riempito a 1303-1313): nome -> [indice del nucleo «flasher», indice dell'alone
## «flasher_alone»] in «dati.parti», come Play2DDati.flasher_cotti. In C++ gli indici sono in s_parts e una voce entra
## solo se almeno una delle due immagini è in s_parts (1303 scorre s_parts): qui la stessa condizione si controlla in _init.
var _fla_cotti := {}
## s_litCount (Play2D.cpp:225, 2831, 2975): quante luci «luce» sono state contate nell'ultima chiamata a luci()
var _accese := 0
## G5b (prestazioni, stessi risultati): le parti luce/luce_alone con fotogrammi, con i campi fissi della cottura gia'
## letti (nome, tipo, tinge, mobile, rif, e per ogni fotogramma intensita_cotta, pagina, colore, bagliore)
var _parti_luce: Array = []


func _init(dati: Play2DDati, fonte: Play2DFonte) -> void:
	_dati = dati
	_fonte = fonte
	# Play2D.cpp:1257: if (!sp.frames.empty()) s_parts.push_back(...)
	_s_parti_di_parte.resize(dati.parti.size())
	for i in dati.parti.size():
		var sp: Dictionary = dati.parti[i]
		var frames = sp.get("fotogrammi", null)
		if frames is Array and (frames as Array).size() > 0:
			_s_parti_di_parte[i] = _parti.size()
			_parti.append(sp)
		else:
			_s_parti_di_parte[i] = -1
	# Play2D.cpp:1303-1313: s_flaCotti. I dati sono quelli letti da G0 (dati.flasher_cotti, indici in dati.parti); come in
	# C++ (che scorre s_parts) una voce esiste solo se almeno una delle due immagini è una parte con fotogrammi.
	for nome in dati.flasher_cotti:
		var indici = dati.flasher_cotti[nome]
		if not indici is Array or (indici as Array).size() != 2:
			continue
		if _indice_s_parti(int(indici[0])) >= 0 or _indice_s_parti(int(indici[1])) >= 0:
			_fla_cotti[str(nome)] = [int(indici[0]), int(indici[1])]
	for sp in _parti:
		var parte: Dictionary = sp
		var kind := str(parte["tipo"])
		if kind != "luce" and kind != "luce_alone":
			continue
		var frames: Array = parte["fotogrammi"]
		if frames.is_empty():
			continue
		var nf := frames.size()
		var f_cotta := PackedFloat64Array()
		var f_pagina := PackedInt32Array()
		var f_colore := PackedInt32Array()
		f_cotta.resize(nf)
		f_pagina.resize(nf)
		f_colore.resize(nf)
		var f_bag: Array = []
		for i in nf:
			var fr: Dictionary = frames[i]
			f_cotta[i] = float(fr["intensita_cotta"])
			f_pagina[i] = int(fr["pagina"])
			f_colore[i] = int(fr["colore"])
			var bg = fr["bagliore"]
			f_bag.append(bg if bg is Dictionary else null)
		var rifv = parte.get("rif", [0.0, 0.0, 0.0])
		_parti_luce.append({
			"nome": str(parte["nome"]), "kind": kind, "tinge": bool(parte.get("tinge", false)),
			"mobile": bool(parte.get("mobile", false)),
			"rif": [float(rifv[0]), float(rifv[1]), float(rifv[2])],
			"frames": frames, "cotta": f_cotta, "pagina": f_pagina, "colore": f_colore, "bagliore": f_bag,
		})


## Indice in s_parts di una parte di dati.parti (-1 se manca o non ha fotogrammi)
func _indice_s_parti(indice_parti: int) -> int:
	if indice_parti < 0 or indice_parti >= _s_parti_di_parte.size():
		return -1
	return _s_parti_di_parte[indice_parti]


## Passo delle luci: DrawLightsPass (Play2D.cpp:2821-3065). Elenco delle luci che Play2D disegnerebbe in questo
## fotogramma, nell'ordine di s_parts (la cottura). Per ogni parte «luce» / «luce_alone»:
##  - una luce_alone che tinge non si disegna (2887-2888);
##  - il fotogramma è quello del colore vivo della luce, o il più vicino in RGB (somma delle tre differenze, con <),
##    saltando i fotogrammi senza colore (< 0) (2895-2930); con un fotogramma solo resta quello (2896);
##  - full = intensita_cotta del fotogramma se > 0, altrimenti intensità * scala del .vpx (2934);
##  - f = full > 0 ? min(intensità viva / full, 1) : 0 (2940); f < 0.004: la luce non c'è (2960-2973);
##  - una luce che tinge dà la voce «bagliore» col centro proiettato (ProiettaBakePixel 2698-2710 di
##    m_vCenter/m_bulbHaloHeight) e premoltiplicato sì/no, oppure niente se il fotogramma non ha bagliore o la pagina
##    dell'atlante non c'è (2980-3024);
##  - una luce mobile sposta l'immagine cotta di (dx, dy) = proiezione viva - proiezione di rif (3027-3037);
##  - senza la pagina dell'atlante l'immagine non si disegna (3048-3049), ma la luce è già contata (2974-2975).
## NON tradotti (per richiesta): i log, la diagnosi s_diag/s_diagLuci (2941-2959, 3061-3064), i rami di prova
## PLAY2D_LUCI_TUTTE / PLAY2D_TUTTE_ACCESE / PLAY2D_PROVA_ALONE (2935-2939, 2962-2971, 2988-2994) e il formato del
## bersaglio s_alphaOutput (2861-2879).
func luci() -> Array:
	var out: Array = []
	# Play2D.cpp:2823-2824: if (s_atlas.empty()) return; — senza pagine di atlante non si disegna niente e s_litCount
	# NON viene azzerato (l'azzeramento è a 2831, dopo questo ritorno)
	if _dati.atlas.is_empty():
		return out
	# Play2D.cpp:2831: s_litCount = 0;
	_accese = 0
	# G5b: intensita' viva e colore vivo sono gli stessi per la parte «luce» e il suo «luce_alone» (stesso nome):
	# si leggono una volta per nome in questa chiamata (i valori vivi cambiano a ogni fotogramma, la cache e' locale)
	var viva_di := {}
	var colore_vivo_di := {}
	var n_pagine := _dati.atlas.size()
	for p in _parti_luce:
		var pl: Dictionary = p
		var kind: String = pl["kind"]
		var nome: String = pl["nome"]
		# Play2D.cpp:2887-2888: l'alone cotto di una luce che tinge tiene dentro il tavolo: non si disegna
		if kind == "luce_alone" and bool(pl["tinge"]):
			continue
		var frames: Array = pl["frames"]
		var nf := frames.size()
		# Play2D.cpp:2895-2930: il fotogramma del colore vivo (esatto, oppure il più vicino in RGB)
		var pfr := 0
		if nf > 1:
			var vivo: int
			if colore_vivo_di.has(nome):
				vivo = int(colore_vivo_di[nome])
			else:
				vivo = _fonte.luce_colore(nome)
				colore_vivo_di[nome] = vivo
			var colori: PackedInt32Array = pl["colore"]
			var vicino := -1
			var distanza := 1 << 30
			for i in nf:
				var col := colori[i]
				if col < 0:
					continue  # 2903-2904
				if col == vivo:
					vicino = i
					distanza = 0
					break  # 2905-2910
				# 2911-2914: dr + dg + db (differenze assolute dei tre canali)
				var dr := absi((col & 255) - (vivo & 255))
				var dg := absi(((col >> 8) & 255) - ((vivo >> 8) & 255))
				var db := absi(((col >> 16) & 255) - ((vivo >> 16) & 255))
				var d := dr + dg + db
				if d < distanza:  # 2915: <, a pari distanza resta il primo
					distanza = d
					vicino = i
			if vicino >= 0:
				pfr = vicino  # 2921-2922
		# Play2D.cpp:2934: full = fr.intensitaCotta > 0 ? fr.intensitaCotta : intensity * intensity_scale
		var full: float = (pl["cotta"] as PackedFloat64Array)[pfr]
		if full <= 0.0:
			full = _fonte.luce_intensita(nome) * _fonte.luce_scala_intensita(nome)
		# Play2D.cpp:2940: f = full > 0 ? min(currentIntensity / full, 1) : 0
		var f := 0.0
		if full > 0.0:
			var viva: float
			if viva_di.has(nome):
				viva = float(viva_di[nome])
			else:
				viva = _fonte.luce_intensita_viva(nome)
				viva_di[nome] = viva
			f = minf(viva / full, 1.0)
		# Play2D.cpp:2960-2973: f < 0.004 -> niente
		if f < SOGLIA_LUCE:
			continue
		# Play2D.cpp:2974-2975: if (sp.kind == "luce") s_litCount++; (prima del controllo del tinge)
		if kind == "luce":
			_accese += 1
		# Play2D.cpp:2980-3024: una luce che tinge si disegna SOLO come il suo bagliore
		if bool(pl["tinge"]):
			var bg = (pl["bagliore"] as Array)[pfr]
			if not bg is Dictionary:
				continue  # 2982: fr.haBagliore falso
			var b: Dictionary = bg
			# 2982: fr.bagW > 0 && fr.bagH > 0 && fr.bagPagina >= 0 && fr.bagPagina < (int)s_atlas.size()
			if not (float(b["w"]) > 0.0 and float(b["h"]) > 0.0 and int(b["pagina"]) >= 0 and int(b["pagina"]) < n_pagine):
				continue
			# 2986: lbx = m_vCenter.x, lby = m_vCenter.y, lbz = m_bulbHaloHeight
			var lc := _fonte.luce_centro(nome)
			var la := _fonte.luce_altezza_alone(nome)
			# 2996: ProiettaBakePixel((float)lbx, (float)lby, (float)lbz, bxc, byc)
			var bp := _proietta_bake_pixel(lc.x, lc.y, la)
			if not bool(bp[0]):
				continue
			out.append({
				"parte": nome,
				"tipo": "bagliore",
				"fotogramma": pfr,
				"f": f,
				"dx": 0.0,
				"dy": 0.0,
				"bagliore": {
					"cx": float(bp[1]),
					"cy": float(bp[2]),
					"premoltiplicato": bool(b["premoltiplicato"]),  # 3004 (fr.bagPremoltiplicato)
				},
			})
			continue
		# Play2D.cpp:3027-3037: luce mobile: si sposta dalla posizione di cottura (rif) a quella viva
		var dxp := 0.0
		var dyp := 0.0
		if bool(pl["mobile"]) and _dati.ha_vp:
			var lc := _fonte.luce_centro(nome)
			var la := _fonte.luce_altezza_alone(nome)
			# 3031: ProiettaBakePixel(m_vCenter.x, m_vCenter.y, m_bulbHaloHeight, lx, ly)
			var plp := _proietta_bake_pixel(lc.x, lc.y, la)
			var rif: Array = pl["rif"]
			# 3032: ProiettaBakePixel(sp.rifX, sp.rifY, sp.rifZ, rx, ry)
			var pr := _proietta_bake_pixel(float(rif[0]), float(rif[1]), float(rif[2]))
			if bool(plp[0]) and bool(pr[0]):
				dxp = float(plp[1]) - float(pr[1])  # 3034
				dyp = float(plp[2]) - float(pr[2])  # 3035
		# Play2D.cpp:3048-3049: if (!Page(fr).sampler) continue; (in TPS la pagina c'è se il file dell'atlante esiste)
		var pagina := (pl["pagina"] as PackedInt32Array)[pfr]
		if pagina < 0 or pagina >= n_pagine:
			continue
		out.append({
			"parte": nome,
			"tipo": kind,
			"fotogramma": pfr,
			"f": f,
			"dx": dxp,
			"dy": dyp,
			"bagliore": null,
		})
	return out


## s_litCount (Play2D.cpp:225, 2831, 2975): quante luci «luce» sono state contate dall'ultima chiamata a luci(). Le
## luci «luce_alone» non si contano (2974); una luce che tinge si conta (2974 viene prima di 2980) anche quando il suo
## bagliore poi non si disegna; senza pagine di atlante il conteggio resta quello di prima (2823-2824 prima di 2831).
func accese() -> int:
	return _accese


## Passo dei flasher: DrawFlashers (Play2D.cpp:3165-3320). sopra_palline = false: i flasher bassi (davanti alle palline,
## 4096); true: quelli alti (dopo le palline). Elenco delle voci, nell'ordine dei flasher del tavolo (s_flashers,
## 1299-1301, 3177). Per ognuno:
##  - salta chi non si vede, chi è bloccato da un light sequencer fuori partita, chi non è renderMode FLASHER e chi non ha
##    colore (3179-3181, la stessa condizione di FlasherOpacity);
##  - salta chi sta dal lato sbagliato della pallina più alta: (m_height < topBall) == overBalls (3182-3183);
##  - salta i flasher disegnati da una parte dello script (s_scriptCotti = Play2DDati.flasher_script, 3184-3191);
##  - salta chi ha opacità 0 (FlasherOpacity, 3192-3194);
##  - flasher COTTO (s_flaCotti): f = min(opacità / opacità piena, 1) (se l'opacità piena è 0, f = 0 e niente), voce
##    {nome, tipo "cotto", f, sopra (indice in dati.parti della parte «flasher»), alone (indice della parte
##    «flasher_alone»)} — la copertura del tavolo è già dentro l'immagine cotta (3197-3209);
##  - flasher VIVO: senza immagine nel tavolo o senza quadro a 4 punti niente (3211-3216); i 4 angoli si proiettano con
##    la camera della cottura (3219-3227) o con la vista viva della fonte (3228-3234); se il centro del quadro è sotto un
##    pezzo statico del tavolo (TableHeightAt > m_height + 10) niente (3239-3241); voce {nome, tipo "vivo", immagine,
##    alphaPiena (FlasherAlphaFull, NON limitato a 1), colore Vector3(r, g, b) in 0..1, modula, addBlend, quad (i 4
##    angoli proiettati in spazio clip)}.
## NON tradotti qui (sono del disegno, G4): le copie velate dei flasher vivi (VeloFlasherImage, 3275-3288), i due passi
## di fusione (3302-3310), il controllo della pagina dell'atlante delle immagini cotte (DrawBakedSprite 3142) e i
## contatori di log s_flaCottiN/s_flaViviN/s_flaScriptN (3168, 3189, 3203, 3210, 3316-3318).
func flasher(sopra_palline: bool) -> Array:
	var out: Array = []
	# Play2D.cpp:3169-3172: topBall = la quota della pallina visibile più alta (-1e9 se nessuna)
	var top_ball := -1e9
	for b in _fonte.palline():
		if bool((b as Dictionary)["visibile"]):
			top_ball = maxf(top_ball, ((b as Dictionary)["pos"] as Vector3).z)
	# Play2D.cpp:3177: for (Flasher* fl : s_flashers)
	for n in _fonte.nomi_flasher():
		var nome: String = str(n)
		# Play2D.cpp:3179-3181
		if not _fonte.flasher_visibile(nome):
			continue
		if _fonte.flasher_bloccato_ls(nome) and not _fonte.flasher_in_play_state(nome):
			continue
		if _fonte.flasher_modo_render(nome) != MODO_FLASHER:
			continue
		var colore_i: int = _fonte.flasher_colore(nome)
		if colore_i == 0:
			continue
		# Play2D.cpp:3182-3183: if ((d.m_height < topBall) == overBalls) continue;
		var altezza: float = _fonte.flasher_altezza(nome)
		if (altezza < top_ball) == sopra_palline:
			continue
		# Play2D.cpp:3184-3191: flasher disegnato da una parte dello script (s_scriptCotti, 1320-1322)
		if _dati.flasher_script.has(nome):
			continue
		# Play2D.cpp:3192-3194: FlasherOpacity (3100-3110), con le condizioni gia' controllate qui sopra
		# Le condizioni di FlasherOpacity (3103: visibile, bloccato+inPlay, modo, colore) sono gia' vere qui sopra:
		# si leggono alpha, lightmap e scala una volta sola (stesso valore di flasher_opacita(nome))
		var alpha_grezza: float = _fonte.flasher_alpha(nome)
		var scala_int: float = _fonte.flasher_scala_intensita(nome)
		var alpha_eff := alpha_grezza
		var lm_nome: String = _fonte.flasher_lightmap(nome)
		if lm_nome != "" and _fonte.luce_esiste(lm_nome):
			alpha_eff *= _rapporto_lightmap(lm_nome)
		# Play2D.cpp:3109: min(alpha * d.m_intensity_scale / 100.f, 1.f)
		var opacita_calcolata := minf(alpha_eff * scala_int / 100.0, 1.0)
		if opacita_calcolata <= 0.0:
			continue
		# Play2D.cpp:3195-3209: flasher cotto
		if _fla_cotti.has(nome):
			# 3199: FlasherFullOpacity (3130-3136): visibile/modo/colore gia' veri, min(alpha * scala / 100, 1)
			var piena: float = minf(alpha_grezza * scala_int / 100.0, 1.0)
			# 3200: f = full > 0 ? min(opacity / full, 1) : 0
			var f := 0.0
			if piena > 0.0:
				f = minf(opacita_calcolata / piena, 1.0)
			if f <= 0.0:
				continue  # 3201-3202
			var indici: Array = _fla_cotti[nome]
			out.append({
				"nome": nome,
				"tipo": "cotto",
				"f": f,
				"sopra": int(indici[0]),  # 3204: nucleo («flasher»)
				"alone": int(indici[1]),  # 3206: alone («flasher_alone»)
			})
			continue
		# Play2D.cpp:3211-3213: flasher vivo, l'immagine del tavolo deve esistere
		if not _fonte.flasher_ha_immagine(nome):
			continue
		# Play2D.cpp:3214-3216: GetPlay2DQuad (4 punti, altrimenti niente)
		var q = _fonte.flasher_quadro(nome)
		if not q is Array or (q as Array).size() != 4:
			continue
		# Play2D.cpp:3217-3236: i 4 angoli in spazio clip (camera della cottura, oppure la vista viva)
		var clip: Array = []
		for v in q:
			var p: Vector3 = v
			if _dati.ha_vp:
				# 3222-3226: c[k] = v.x*vp[k] + v.y*vp[4+k] + v.z*vp[8+k] + vp[12+k]; v.x = c0/c3; v.y = c1/c3
				var vp := _dati.vp
				var c0 := p.x * vp[0] + p.y * vp[4] + p.z * vp[8] + vp[12]
				var c1 := p.x * vp[1] + p.y * vp[5] + p.z * vp[9] + vp[13]
				var c3 := p.x * vp[3] + p.y * vp[7] + p.z * vp[11] + vp[15]
				clip.append(Vector2(c0 / c3, c1 / c3))
			else:
				# 3228-3234: mvp.GetModelViewProj(0).MultiplyVector(p) — la proiezione viva della fonte (raggio 0 non
				# serve a questo punto, si prende solo cx, cy)
				var pv: Vector3 = _fonte.proietta_viva(p, 0.0)
				clip.append(Vector2(pv.x, pv.y))
		# Play2D.cpp:3239-3241: centro del quadro in pixel cotti; se il tavolo statico è più alto del flasher + 10 il
		# flasher è coperto e non si disegna
		var qx: float = (float((clip[0] as Vector2).x) + float((clip[1] as Vector2).x) + float((clip[2] as Vector2).x) + float((clip[3] as Vector2).x)) * 0.25
		var qy: float = (float((clip[0] as Vector2).y) + float((clip[1] as Vector2).y) + float((clip[2] as Vector2).y) + float((clip[3] as Vector2).y)) * 0.25
		if _dati.ha_vp and _table_height_at(int((qx + 1.0) * 0.5 * _dati.baked_w), int((1.0 - qy) * 0.5 * _dati.baked_h)) > altezza + 10.0:
			continue
		# Play2D.cpp:3260-3262: FlasherAlphaFull (3117-3125) = alpha (con lightmap) * scala / 100, non limitato a 1
		var alpha_piena: float = alpha_eff * scala_int / 100.0
		# 3261: colore = le tre componenti di m_color (0x00BBGGRR) divise per 255
		var colore := Vector3(
			float(colore_i & 0xFF) / 255.0,
			float((colore_i >> 8) & 0xFF) / 255.0,
			float((colore_i >> 16) & 0xFF) / 255.0)
		# 3262: modula = min(max(m_modulate_vs_add, 0.0001), 0.9999)
		var modula := minf(maxf(_fonte.flasher_modula_vs_add(nome), 0.0001), 0.9999)
		out.append({
			"nome": nome,
			"tipo": "vivo",
			"immagine": _fonte.flasher_immagine(nome),  # 3211: d.m_szImageA
			"alphaPiena": alpha_piena,
			"colore": colore,
			"modula": modula,
			"addBlend": _fonte.flasher_add_blend(nome),  # 3282, 3302-3310: AB_NONE / AB_ADD / AB_ABSORB
			"quad": clip,  # 3217-3236: i 4 angoli proiettati, prima di FitVerts
		})
	return out


## FlasherOpacity (Play2D.cpp:3100-3110): opacità con cui il flasher si disegna adesso, 0 = non disegnato (nascosto,
## bloccato da un light sequencer fuori partita, non renderMode FLASHER, senza colore, oppure spento dalla lightmap).
## Limitata a 1: dice «quanto è opaco adesso», non l'alfa del disegno (quella è flasher_alpha_piena).
func flasher_opacita(nome: String) -> float:
	# 3103: !m_isVisible || (m_lockedByLS && !m_inPlayState) || m_renderMode != FLASHER || m_color == 0 -> 0
	if not _fonte.flasher_visibile(nome) \
			or (_fonte.flasher_bloccato_ls(nome) and not _fonte.flasher_in_play_state(nome)) \
			or _fonte.flasher_modo_render(nome) != MODO_FLASHER \
			or _fonte.flasher_colore(nome) == 0:
		return 0.0
	# 3105-3108: alpha = (float)d.m_alpha; con la lightmap (se la luce esiste nel tavolo) per l'intensità viva della luce
	var alpha: float = _fonte.flasher_alpha(nome)
	var lm: String = _fonte.flasher_lightmap(nome)
	if lm != "" and _fonte.luce_esiste(lm):
		alpha *= _rapporto_lightmap(lm)
	# 3109: min(alpha * d.m_intensity_scale / 100.f, 1.f)
	return minf(alpha * _fonte.flasher_scala_intensita(nome) / 100.0, 1.0)


## FlasherAlphaFull (Play2D.cpp:3117-3125): l'alfa che il flasher ha davvero in VPX (Flasher::Render 1105):
## alpha * intensity_scale / 100, NON limitata a 1 (alpha 800 chiede una luce 8 volte il suo colore). Nessun controllo di
## visibilità, colore o renderMode: quelli sono di FlasherOpacity.
func flasher_alpha_piena(nome: String) -> float:
	# 3120-3123
	var alpha: float = _fonte.flasher_alpha(nome)
	var lm: String = _fonte.flasher_lightmap(nome)
	if lm != "" and _fonte.luce_esiste(lm):
		alpha *= _rapporto_lightmap(lm)
	# 3124: alpha * d.m_intensity_scale / 100.f
	return alpha * _fonte.flasher_scala_intensita(nome) / 100.0


## FlasherFullOpacity (Play2D.cpp:3130-3136): opacità del flasher cotto alla piena intensità della sua lightmap (la
## stessa formula di FlasherOpacity con la lightmap a fondo scala, rapporto 1). Nessun controllo di m_lockedByLS.
func flasher_opacita_piena(nome: String) -> float:
	# 3133: !m_isVisible || m_renderMode != FLASHER || m_color == 0 -> 0
	if not _fonte.flasher_visibile(nome) \
			or _fonte.flasher_modo_render(nome) != MODO_FLASHER \
			or _fonte.flasher_colore(nome) == 0:
		return 0.0
	# 3135: min((float)d.m_alpha * d.m_intensity_scale / 100.f, 1.f)
	return minf(_fonte.flasher_alpha(nome) * _fonte.flasher_scala_intensita(nome) / 100.0, 1.0)


# Luce della lightmap di un flasher (Play2D.cpp:3108, 3123): l'intensità viva sulla sua intensità piena, 0 se la luce
# non può accendersi (intensità o scala a zero).
func _rapporto_lightmap(nome_luce: String) -> float:
	var intensita: float = _fonte.luce_intensita(nome_luce)
	var scala: float = _fonte.luce_scala_intensita(nome_luce)
	if intensita != 0.0 and scala != 0.0:
		return _fonte.luce_intensita_viva(nome_luce) / (intensita * scala)
	return 0.0


# Page(fr).sampler != nullptr (Play2D.cpp:146-150, 3048): in TPS la pagina dell'atlante esiste se il file c'è
# (Play2DDati.atlas, Play2D.cpp:1018-1025)
func _pagina_ok(pagina: int) -> bool:
	return pagina >= 0 and pagina < _dati.atlas.size()


# ProiettaBakePixel (Play2D.cpp:2698-2710): un punto del piano del tavolo (x, y, quota) in pixel dell'immagine cotta,
# con la camera della cottura (s_vp, doppia precisione). Restituisce [riuscito, px, py]: come il C++, falso senza la
# camera della cottura o se il punto cade dietro di essa (|q3| < 1e-12).
func _proietta_bake_pixel(x: float, y: float, z: float) -> Array:
	# 2700-2701
	if not _dati.ha_vp:
		return [false, 0.0, 0.0]
	# 2702-2704
	var vp := _dati.vp
	var q0 := x * vp[0] + y * vp[4] + z * vp[8] + vp[12]
	var q1 := x * vp[1] + y * vp[5] + z * vp[9] + vp[13]
	var q3 := x * vp[3] + y * vp[7] + z * vp[11] + vp[15]
	# 2705-2706
	if absf(q3) < 1e-12:
		return [false, 0.0, 0.0]
	# 2707-2708
	var px := (q0 / q3 + 1.0) * 0.5 * _dati.baked_w
	var py := (1.0 - q1 / q3) * 0.5 * _dati.baked_h
	return [true, px, py]


# TableHeightAt (Play2D.cpp:3070-3091): quota (unità VPX) del tavolo statico visto in un pixel cotto, dalla mappa di
# distanza (distanza.bin) e dalla camera della cottura; -1e9 dove non c'è tavolo.
func _table_height_at(X: int, Y: int) -> float:
	# 3072-3074
	var W := int(_dati.baked_w)
	var H := int(_dati.baked_h)
	if _dati.distanza.is_empty() or X < 0 or Y < 0 or X >= W or Y >= H:
		return -1e9
	# 3075-3077
	var d: float = float(_dati.distanza[Y * W + X])
	if d > 1e8:
		return -1e9
	# 3078: nx, ny del centro del pixel in spazio normalizzato
	var nx := (float(X) + 0.5) / float(W) * 2.0 - 1.0
	var ny := 1.0 - (float(Y) + 0.5) / float(H) * 2.0
	# 3079-3085: due punti sul raggio (z_vicino e z_vicino + 0.5) con la matrice inversa della cottura
	var m := _dati.inv_vp
	var zn := _dati.z_vicino
	var a0 := nx * m[0] + ny * m[4] + zn * m[8] + m[12]
	var a1 := nx * m[1] + ny * m[5] + zn * m[9] + m[13]
	var a2 := nx * m[2] + ny * m[6] + zn * m[10] + m[14]
	var a3 := nx * m[3] + ny * m[7] + zn * m[11] + m[15]
	var zn2 := zn + 0.5
	var b0 := nx * m[0] + ny * m[4] + zn2 * m[8] + m[12]
	var b1 := nx * m[1] + ny * m[5] + zn2 * m[9] + m[13]
	var b2 := nx * m[2] + ny * m[6] + zn2 * m[10] + m[14]
	var b3 := nx * m[3] + ny * m[7] + zn2 * m[11] + m[15]
	# 3086-3089: direzione del raggio e sua lunghezza
	var d0 := b0 / b3 - a0 / a3
	var d1 := b1 / b3 - a1 / a3
	var d2 := b2 / b3 - a2 / a3
	var l := sqrt(d0 * d0 + d1 * d1 + d2 * d2)
	# 3090: s_cam[2] + dir[2] / l * d (falso se l == 0)
	if not (l > 0.0):
		return -1e9
	return _dati.camera[2] + d2 / l * d
