# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): la PALLINA DISEGNATA SOLO DOVE SI VEDE (passo G5 del piano
## PIANO_GRAFICA_COME_PLAY2D.md). Funzioni tradotte, con la riga del C++ accanto a ogni blocco:
##  - LoadCpuImage 656-672 (i pixel della pallina in memoria, RGBA8: una copia per ogni pagina d'atlante usata dai
##    fotogrammi della parte «palla» piu' palla.png, come IsReady 1284-1297),
##  - PoseDepth 198-224 (mappa di profondita' di una posa, cache di 8 file come s_profCache),
##  - ProjectBall 594-630, BallBestFrame 1479-1528, DrawBall 1530-1544 (solo i dati: il comando lo fa Play2DVista),
##  - PATCH / COVER_RING / Cover 621-632,
##  - SampleBilinear 1552-1578,
##  - DrawBallMasked 1580-2031, SENZA la diagnosi (PLAY2D_COPERTURA, PLAY2D_REGISTRO_PALLA, regReport, report, log),
##    senza la modalita' foto s_fotoTraspNascosta (vale sempre falso, come chiede il compito) e senza il conteggio
##    «disco_margine» (rc = r * 1.12, solo diagnostica, 1677-1678). I pixel della toppa sono RGBA8, riga per riga,
##    larghezza w e altezza h (la toppa vera nel C++ e' PATCH x PATCH: la copia nella texture la fa Play2DVista);
##  - TableHeightAt 3070-3097 (nel C++ serve solo alla diagnosi del C++; qui e' pubblica per le prove).
## Nessun disegno: maschera() restituisce solo dati (risultato puro, provabile senza finestra).
## G5b (18/12/2026): il ciclo per pixel e' in C++ (classe Play2DPallaCpp dell'estensione motore_vpx, copiata da
## Play2D.cpp): maschera() usa quella se la classe esiste (ClassDB.class_exists) e altrimenti il GDScript di oggi
## (maschera_gdscript, che resta come riferimento per le prove). La scelta del fotogramma (BallBestFrame) e delle pose
## attive (ScriptPartFrame) resta qui; il resto (ProjectBall, copertura, pose con profondita', SampleBilinear,
## quadrante della pallina e plastica) e' in Play2DPallaCpp.
class_name Play2DPalla
extends RefCounted

# Caricati per percorso: il file compila anche senza la cache delle classi globali (stessa scelta di G0/G1/G2).
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DFonte := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd")

## Play2D.cpp:621 (constexpr int PATCH = 128)
const PATCH := 128
## Play2D.cpp:625 (constexpr int COVER_RING = 4)
const COVER_RING := 4

## Tampone per il giro in singola precisione dove il C++ usa float (ProjectBall 609-611, il riquadro 1619-1620)
static var _f32b := PackedFloat32Array([0.0])
## Pixel delle immagini della pallina in memoria: percorso -> {w, h, px} (in C++: s_ballPages / s_ballSimple, 541-542)
static var _immagini := {}
## Mappe di profondita' delle pose: file -> PackedByteArray (byte, uint16 little endian) o null (PoseDepth 198-224)
static var _prof := {}
static var _prof_ordine: Array = []
## Dati RGBA8 delle plastiche (dati.plastica_piu / plastica_meno, Image) per istanza di Image (s_plasticaPiu/Meno, 546)
static var _plastiche := {}
## G5b: istanza C++ (Play2DPallaCpp) e i valori con cui e' stata caricata (la cottura per cartella/dimensioni, la vista
## per camera/inv_vp/vp/z_vicino). _cpp_c_e: -1 non ancora controllato, 0 la classe non c'e', 1 c'e'.
static var _cpp = null
static var _cpp_c_e := -1
static var _cpp_cartella := ""
static var _cpp_larghezza := -1
static var _cpp_altezza := -1
static var _cpp_camera := PackedFloat64Array()
static var _cpp_inv_vp := PackedFloat64Array()
static var _cpp_vp := PackedFloat64Array()
static var _cpp_z := 0.0


## Giro in singola precisione (float del C++): PackedFloat32Array arrotonda come un float.
static func _f32(x: float) -> float:
	_f32b[0] = x
	return _f32b[0]


# ---------------------------------------------------------------------------------------------------------------------
# ProjectBall (Play2D.cpp:594-630): centro e raggio orizzontale in spazio clip, restituisce Vector3(cx, cy, rx)

static func _proietta_vp(vp: PackedFloat64Array, x: float, y: float, z: float) -> Vector2:
	# 598-608: q[k] = x*vp[k] + y*vp[4+k] + z*vp[8+k] + vp[12+k]; ox = q[0]/q[3], oy = q[1]/q[3]
	var q0 := x * vp[0] + y * vp[4] + z * vp[8] + vp[12]
	var q1 := x * vp[1] + y * vp[5] + z * vp[9] + vp[13]
	var q3 := x * vp[3] + y * vp[7] + z * vp[11] + vp[15]
	return Vector2(q0 / q3, q1 / q3)


static func project_ball(dati: Play2DDati, p: Vector3, raggio: float, fonte: Play2DFonte) -> Vector3:
	# Play2D.cpp:594-630: con la camera della cottura (s_haveVP) usa s_vp, altrimenti la vista viva (mvp)
	if dati.ha_vp:
		var c := _proietta_vp(dati.vp, p.x, p.y, p.z)
		var e := _proietta_vp(dati.vp, p.x + raggio, p.y, p.z)
		return Vector3(c.x, c.y, absf(e.x - c.x))
	if fonte != null:
		return fonte.proietta_viva(p, raggio)
	return Vector3(p.x, p.y, absf(raggio))


# ---------------------------------------------------------------------------------------------------------------------
# Immagini in memoria (LoadCpuImage 656-672, RGBA8; in C++ BallImage {tex, w, h, px})

static func _carica_immagine_cpu(percorso: String) -> Dictionary:
	# Play2D.cpp:656-672: RGBA8 in memoria; vuoto quando il file manca o non si legge (BallImage vuota, LoadCpuImage falso)
	if percorso == "":
		return {}
	if _immagini.has(percorso):
		var c = _immagini[percorso]
		return c if c is Dictionary else {}
	if not FileAccess.file_exists(percorso):
		_immagini[percorso] = null
		return {}
	var img := Image.load_from_file(percorso)
	if img == null:
		_immagini[percorso] = null
		return {}
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)  # 660-661: Convert(SRGBA)
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		_immagini[percorso] = null
		return {}
	var out := {"w": w, "h": h, "px": img.get_data()}
	_immagini[percorso] = out
	return out


static func _immagine_plastica(img) -> Dictionary:
	# dati.plastica_piu / plastica_meno sono gia' Image RGBA8 (LoadCpuImage in Play2DDati._leggi, 1089-1094)
	if img == null or not (img is Image):
		return {}
	var id: int = (img as Image).get_instance_id()
	if _plastiche.has(id):
		var c = _plastiche[id]
		return c if c is Dictionary else {}
	var im: Image = img
	var w := im.get_width()
	var h := im.get_height()
	if w <= 0 or h <= 0:
		_plastiche[id] = null
		return {}
	var out := {"w": w, "h": h, "px": im.get_data()}
	_plastiche[id] = out
	return out


# ---------------------------------------------------------------------------------------------------------------------
# PoseDepth (Play2D.cpp:198-224): profondita' della posa (n uint16 little endian); null se manca o non si legge

static func pose_depth(cartella: String, file: String, n: int) -> PackedByteArray:
	# 200-201: file vuoto o n <= 0 -> nullptr (senza mettere in cache)
	if file == "" or n <= 0:
		return PackedByteArray()
	if _prof.has(file):
		var c = _prof[file]
		return c if c is PackedByteArray else PackedByteArray()
	var v := PackedByteArray()
	# 204-213: fopen, fread di n uint16; se la lettura non e' completa il vettore si svuota
	var p := cartella.path_join(file)
	if FileAccess.file_exists(p):
		var raw := FileAccess.get_file_as_bytes(p)
		if raw.size() >= n * 2:
			v = raw
	# 214-216: chiusura e avviso (in C++ PLOGW; qui nessun log)
	# 217-222: cache di 8 file, si scarta il primo (s_profOrder)
	while _prof.size() >= 8 and not _prof_ordine.is_empty():
		_prof.erase(_prof_ordine[0])
		_prof_ordine.remove_at(0)
	_prof_ordine.append(file)
	_prof[file] = v  # 223-224: anche il fallimento si tiene in cache (slot vuoto -> nullptr)
	return v


# ---------------------------------------------------------------------------------------------------------------------
# BallBestFrame (Play2D.cpp:1479-1528): il fotogramma cotto della pallina (Dictionary) o null = palla.png

## G5b: i fotogrammi delle parti «palla» (s_parts con kind == "palla", Play2D.cpp:1495-1497), in ordine: la ricerca
## volta e si tiene sulla cottura (stessa scelta di scelte._parti in Play2DScelte).
static func _frames_palla(dati: Play2DDati) -> Array:
	if dati.has_meta("p2d_frames_palla"):
		return dati.get_meta("p2d_frames_palla")
	var out: Array = []
	for sp in dati.parti:
		var spd: Dictionary = sp
		if str(spd["tipo"]) != "palla":
			continue
		for fr in spd["fotogrammi"]:
			out.append(fr)
	dati.set_meta("p2d_frames_palla", out)
	return out


static func ball_best_frame(dati: Play2DDati, ball: Dictionary):
	# 1481-1482: PLAY2D_PALLA_SEMPLICE -> nullptr
	if OS.get_environment("PLAY2D_PALLA_SEMPLICE") != "":
		return null
	var p: Vector3 = ball["pos"]
	var img := str(ball.get("immagine", ""))
	var dec := str(ball.get("decal", ""))
	var dm := 1 if int(ball.get("decal_mode", 0)) != 0 else 0
	var vicino = null
	var uguale = null
	var oggi = null
	var d_vicino := 1e30
	var d_uguale := 1e30
	var con_aspetto := false
	for fr in _frames_palla(dati):
		var f: Dictionary = fr
		# 1499: d = sqrf(f.bx - p.x) + sqrf(f.by - p.y)
		var dx := float(f["bx"]) - p.x
		var dy := float(f["by"]) - p.y
		var d := dx * dx + dy * dy
		if vicino == null or d < d_vicino:  # 1500-1504
			vicino = f
			d_vicino = d
		if oggi == null:  # 1505-1506
			oggi = f
		var fdm := int(f["decal_mode"])
		if fdm < 0:  # 1507-1508: pacchetto vecchio, nessun aspetto cotto
			continue
		con_aspetto = true  # 1509
		if str(f["immagine"]) != img or fdm != dm or str(f["decal"]) != dec:  # 1510-1511
			continue
		if uguale == null or d < d_uguale:  # 1512-1516
			uguale = f
			d_uguale = d
	if not con_aspetto:  # 1518-1519
		return vicino
	if uguale != null:  # 1520-1521
		return uguale
	# 1522-1527: nessuna posa per questo aspetto: si disegna «oggi» (primo fotogramma), o il piu' vicino
	return oggi if oggi != null else vicino


# ---------------------------------------------------------------------------------------------------------------------
# TableHeightAt (Play2D.cpp:3070-3097): quota (unita' VPX) del tavolo statico visto in un pixel cotto, -1e9 se vuoto

static func table_height_at(dati: Play2DDati, X: int, Y: int) -> float:
	var W := int(dati.baked_w)
	var H := int(dati.baked_h)
	if dati.distanza.is_empty() or X < 0 or Y < 0 or X >= W or Y >= H:
		return -1e9
	var d: float = dati.distanza[Y * W + X]  # 3075
	if d > 1e8:
		return -1e9
	# 3078-3086: raggio dal pixel a z_vicino e a z_vicino + 0.5 (doppia precisione)
	var nx := (X + 0.5) / W * 2.0 - 1.0
	var ny := 1.0 - (Y + 0.5) / H * 2.0
	var m := dati.inv_vp
	var zn := dati.z_vicino
	var a := [0.0, 0.0, 0.0, 0.0]
	var b := [0.0, 0.0, 0.0, 0.0]
	for k in 4:
		a[k] = nx * m[k] + ny * m[4 + k] + zn * m[8 + k] + m[12 + k]
		b[k] = nx * m[k] + ny * m[4 + k] + (zn + 0.5) * m[8 + k] + m[12 + k]
	var dir := [0.0, 0.0, 0.0]
	for k in 3:
		dir[k] = b[k] / b[3] - a[k] / a[3]
	var l := sqrt(dir[0] * dir[0] + dir[1] * dir[1] + dir[2] * dir[2])
	return dati.camera[2] + dir[2] / l * d if l > 0.0 else -1e9


# ---------------------------------------------------------------------------------------------------------------------
# DrawBallMasked (Play2D.cpp:1580-2031): risultato puro

static func _ha_prof(fr: Dictionary) -> bool:
	var pr = fr.get("prof", null)
	return pr is Dictionary and bool((pr as Dictionary).get("ha_prof", false))


## G5b: true se la classe C++ Play2DPallaCpp dell'estensione motore_vpx c'e' (guardata una volta sola)
static func _cpp_esiste() -> bool:
	if _cpp_c_e < 0:
		_cpp_c_e = 1 if ClassDB.class_exists("Play2DPallaCpp") else 0
	return _cpp_c_e == 1


## G5b: le parti con almeno un fotogramma che ha la mappa di profondita' (Play2D.cpp:1900-1902), indici in scelte._parti
static func _indici_con_prof(scelte) -> Array:
	var parti: Array = scelte._parti
	if scelte.has_meta("p2d_parti_prof"):
		return scelte.get_meta("p2d_parti_prof")
	var con_prof_indici: Array = []
	for i in parti.size():
		for fr in (parti[i] as Dictionary)["fotogrammi"]:
			if _ha_prof(fr):
				con_prof_indici.append(i)
				break
	scelte.set_meta("p2d_parti_prof", con_prof_indici)
	return con_prof_indici


## 25/12/2026: prepara la classe C++ della pallina durante il caricamento della vista,
## cosi' la prima pallina non ferma il gioco (prima si faceva alla prima chiamata di _maschera_cpp).
static func prepara_cpp(dati: Play2DDati) -> void:
	if dati.distanza.is_empty() or not dati.ha_vp or not _cpp_esiste():
		return
	if _cpp == null or _cpp_cartella != dati.cartella or _cpp_larghezza != int(dati.larghezza) \
			or _cpp_altezza != int(dati.altezza):
		_cpp = ClassDB.instantiate("Play2DPallaCpp")
		_cpp_cartella = dati.cartella
		_cpp_larghezza = int(dati.larghezza)
		_cpp_altezza = int(dati.altezza)
		_cpp.carica(dati.cartella, int(dati.larghezza), int(dati.altezza), dati.camera, dati.inv_vp, float(dati.z_vicino))
		_cpp_camera = PackedFloat64Array()
		_cpp_inv_vp = PackedFloat64Array()
		_cpp_vp = PackedFloat64Array()
	if _cpp_camera != dati.camera or _cpp_inv_vp != dati.inv_vp or _cpp_vp != dati.vp \
			or _cpp_z != float(dati.z_vicino):
		_cpp.imposta_vista(dati.camera, dati.inv_vp, dati.vp, float(dati.z_vicino))
		_cpp_camera = dati.camera
		_cpp_inv_vp = dati.inv_vp
		_cpp_vp = dati.vp
		_cpp_z = float(dati.z_vicino)


## Play2D.cpp:1897-1906: le pose disegnate in questo fotogramma con la mappa di profondita' (ScriptPartFrame).
## Una volta per fotogramma, uguale per tutte le palline (01/01/2027).
static func pose_attive(dati: Play2DDati, scelte) -> Array:
	var pose: Array = []
	if scelte != null:
		var parti: Array = scelte._parti
		for i in _indici_con_prof(scelte):
			var sp: Dictionary = parti[int(i)]
			var fi: int = scelte._script_part_frame(sp, int(i))
			if fi < 0:
				continue
			var pf: Dictionary = sp["fotogrammi"][fi]
			if not _ha_prof(pf):
				continue
			var prof_pf: Dictionary = pf["prof"]
			pose.append({
				"x": float(pf["x"]), "y": float(pf["y"]), "w": float(pf["w"]), "h": float(pf["h"]),
				"opacita": float(prof_pf["opacita"]), "file": str(prof_pf["file"]), "base": float(prof_pf["base"]),
				"scala": float(prof_pf["scala"]), "ha_prof": true, "cartella": dati.prof_cartella,
			})
	return pose


## G5b: DrawBallMasked per mezzo della classe C++ Play2DPallaCpp (stesso risultato di maschera_gdscript).
## Il fotogramma (BallBestFrame) e le pose attive (ScriptPartFrame) si scelgono qui, come nel C++ Play2D;
## il ciclo per pixel e' in C++ (play2d_palla.cpp, copiato da Play2D.cpp 1580-2031).
static func _maschera_cpp(dati: Play2DDati, ball: Dictionary, scelte, pose = null) -> Dictionary:
	prepara_cpp(dati)
	# Play2D.cpp:1593-1604: il fotogramma scelto da BallBestFrame (null = palla.png)
	var best = ball_best_frame(dati, ball)
	var fr := {}
	if best != null:
		var bf: Dictionary = best
		fr = {"pagina": int(bf["pagina"]), "u0": float(bf["u0"]), "v0": float(bf["v0"]),
			"u1": float(bf["u1"]), "v1": float(bf["v1"])}
	# Play2D.cpp:1897-1906: le pose disegnate in questo fotogramma con la mappa di profondita' (ScriptPartFrame)
	var pose_use: Array = pose_attive(dati, scelte) if pose == null else pose
	var p: Vector3 = ball["pos"]
	var r: Dictionary = _cpp.maschera(p, float(ball["raggio"]), fr, pose_use)
	r["fotogramma"] = best
	return r


## F15 (01/01/2027): coperture di tutte le palline visibili calcolate insieme con Play2DPallaCpp.maschere
## (piu' core). Stessi risultati di _maschera_cpp, nello stesso ordine: una voce per pallina.
## null se manca la distanza, la camera o la classe C++ con maschere.
static func maschere(dati: Play2DDati, palline_viste: Array, scelte, pose, piu_core: bool):
	if dati.distanza.is_empty() or not dati.ha_vp or not _cpp_esiste():
		return null
	prepara_cpp(dati)
	if not _cpp.has_method("maschere"):
		return null
	var elenco: Array = []
	var migliori: Array = []
	for ball in palline_viste:
		var b: Dictionary = ball
		var best = ball_best_frame(dati, b)
		var fr := {}
		if best != null:
			var bf: Dictionary = best
			fr = {"pagina": int(bf["pagina"]), "u0": float(bf["u0"]), "v0": float(bf["v0"]),
				"u1": float(bf["u1"]), "v1": float(bf["v1"])}
		elenco.append([b["pos"], float(b["raggio"]), fr])
		migliori.append(best)
	var risultati = _cpp.maschere(elenco, pose, piu_core)
	if not (risultati is Array):
		return null
	var res: Array = risultati
	for i in res.size():
		var r: Dictionary = res[i]
		r["fotogramma"] = migliori[i]
		res[i] = r
	return res


## Calcola come va disegnata una pallina (DrawBallMasked 1580-2031, senza diagnosi): usa la classe C++
## Play2DPallaCpp se c'e' (G5b), altrimenti il GDScript di oggi (maschera_gdscript).
## Restituisce un Dictionary:
##   disegna: bool     — false: niente da disegnare (nessun pixel visibile, riquadro vuoto, niente distanza)
##   intera: bool      — true: si disegna la pallina intera come DrawBall (1530-1544), con «fotogramma»
##   fotogramma: Dictionary o null — il fotogramma scelto da BallBestFrame (null = palla.png)
##   cx, cy, rx, ry    — proiezione (spazio clip) e raggi; servono a DrawBall e al riquadro
##   x0, y0, w, h      — riquadro in pixel della cottura della toppa (solo se ne' intera ne' niente)
##   pixel: PackedByteArray — RGBA8 della toppa, riga per riga, w x h (solo se ne' intera ne' niente)
##   n_disco, n_davanti, nascosti, visibili, coerente, posa: conteggi (per le prove)
static func maschera(dati: Play2DDati, ball: Dictionary, scelte, fonte: Play2DFonte, aspetto_uscita := 0.0, pose = null) -> Dictionary:
	# il C++ usa la camera della cottura (s_haveVP); senza inv_vp invertibile resta il GDScript (ProjectBall della vista viva)
	if dati.distanza.is_empty() or not dati.ha_vp or not _cpp_esiste():
		return maschera_gdscript(dati, ball, scelte, fonte, aspetto_uscita)
	return _maschera_cpp(dati, ball, scelte, pose)


## La traduzione GDScript di DrawBallMasked (G5), riferimento delle prove e ripiego quando il C++ non c'e'.
## Stesso risultato di maschera().
static func maschera_gdscript(dati: Play2DDati, ball: Dictionary, scelte, fonte: Play2DFonte, aspetto_uscita := 0.0) -> Dictionary:
	# Play2D.cpp:1582-1583: if (s_dist.empty()) return;
	if dati.distanza.is_empty():
		return {"disegna": false, "intera": false, "fotogramma": null}
	var W := int(dati.baked_w)
	var H := int(dati.baked_h)
	var p: Vector3 = ball["pos"]
	var raggio := float(ball["raggio"])
	# 1585-1590: ProjectBall; in C++ cx, cy, rx sono float (609-611)
	var pr := project_ball(dati, p, raggio, fonte)
	var cx := _f32(pr.x)
	var cy := _f32(pr.y)
	var rx := _f32(pr.z)
	# 1591: ry = s_haveVP ? rx * s_bakedW / s_bakedH : rx * outW / outH
	var ry: float
	if dati.ha_vp:
		ry = _f32(_f32(rx * dati.baked_w) / dati.baked_h)
	else:
		var asp := aspetto_uscita if aspetto_uscita > 0.0 else dati.baked_w / maxf(1.0, dati.baked_h)
		ry = _f32(rx * _f32(asp))
	# 1593-1606: lo stesso fotogramma di DrawBall e i suoi pixel in memoria
	var best = ball_best_frame(dati, ball)
	var img := {}
	var u0 := 0.0
	var v0 := 0.0
	var u1 := 1.0
	var v1 := 1.0
	if best != null:
		var bf: Dictionary = best
		var pg := int(bf["pagina"])
		# 1290-1292: atlas.png per la pagina 0, atlas_<pg>.png per le altre
		var percorso := ""
		if pg >= 0 and pg < dati.atlas.size():
			percorso = dati.atlas[pg]
		img = _carica_immagine_cpu(percorso)
		u0 = float(bf["u0"])
		v0 = float(bf["v0"])
		u1 = float(bf["u1"])
		v1 = float(bf["v1"])
	else:
		img = _carica_immagine_cpu(dati.palla)  # 1297: palla.png
	# 1607-1617: niente pixel in memoria (o raggio nullo): la pallina si disegna intera (DrawBall)
	if img.is_empty() or rx <= 0.0 or ry <= 0.0:
		return {"disegna": true, "intera": true, "fotogramma": best, "cx": cx, "cy": cy, "rx": rx, "ry": ry}
	# 1619-1622: riquadro di pixel cotti sotto il disco proiettato, un pixel piu' largo (tutto in float nel C++)
	var q0 := _f32(_f32(_f32(cx - rx) + 1.0) * 0.5)
	var x0 := maxi(0, int(floor(_f32(q0 * _f32(W)))) - 1)
	var q1 := _f32(_f32(_f32(cx + rx) + 1.0) * 0.5)
	var x1 := mini(W, int(ceil(_f32(q1 * _f32(W)))) + 1)
	var q2 := _f32(_f32(1.0 - _f32(cy + ry)) * 0.5)
	var y0 := maxi(0, int(floor(_f32(q2 * _f32(H)))) - 1)
	var q3 := _f32(_f32(1.0 - _f32(cy - ry)) * 0.5)
	var y1 := mini(H, int(ceil(_f32(q3 * _f32(H)))) + 1)
	var w := mini(x1 - x0, PATCH)
	var h := mini(y1 - y0, PATCH)
	if w <= 0 or h <= 0:
		return {"disegna": false, "intera": false, "fotogramma": best, "cx": cx, "cy": cy, "rx": rx, "ry": ry}
	# 1623: il raggio vero: la profondita' della pallina e il contorno di quello che e' coperto
	var rr := raggio
	# 1624-1628: tutta la geometria del raggio in doppia precisione (vedi la nota su s_cam / s_invVP)
	var cam0 := dati.camera[0]
	var cam1 := dati.camera[1]
	var cam2 := dati.camera[2]
	var ocx := p.x - cam0
	var ocy := p.y - cam1
	var ocz := p.z - cam2
	var oc2 := ocx * ocx + ocy * ocy + ocz * ocz
	var m := dati.inv_vp
	var m0 := m[0]
	var m1 := m[1]
	var m2 := m[2]
	var m3 := m[3]
	var m4 := m[4]
	var m5 := m[5]
	var m6 := m[6]
	var m7 := m[7]
	var m8 := m[8]
	var m9 := m[9]
	var m10 := m[10]
	var m11 := m[11]
	var m12 := m[12]
	var m13 := m[13]
	var m14 := m[14]
	var m15 := m[15]
	var zn := dati.z_vicino
	var dist := dati.distanza
	var ha_trasp := not dati.trasparenza.is_empty()
	var dist_op := dati.distanza_opaca
	var trasp := dati.trasparenza
	var ha_opaca := not dist_op.is_empty()
	# 1629-1630: copertura di ogni pixel del riquadro (0..255) e 1 dove la copertura viene da un pezzo trasparente.
	# I due vettori partono da zero (size w*h: nel C++ statici di PATCH*PATCH, i pixel fuori dal disco non si azzerano;
	# qui partono tutti a 0, come al primo fotogramma del C++); si scrivono solo i valori diversi da 0.
	var hit := PackedByteArray()
	hit.resize(w * h)
	var trasp_hit := PackedByteArray()
	trasp_hit.resize(w * h)
	var oc2_rr := oc2 - rr * rr
	var n_disc := 0
	var n_davanti := 0
	var wf := float(W)
	var hf := float(H)
	# 1706: X = ((double)(x0 + x) + 0.5) / (double)W * 2.0 - 1.0: lineare in x (stessa formula, passo 2/W)
	var x_passo := 2.0 / wf
	var x_iniz := (float(x0) + 0.5) / wf * 2.0 - 1.0
	# 1707-1708: q[k] = X*m[k] + Y*m[4+k] + z_vicino*m[8+k] + m[12+k]. La parte di z_vicino e quella di Y non dipendono
	# da x: si calcolano una volta per pallina / per riga (stessa formula, in doppia precisione)
	var k0 := zn * m8 + m12
	var k1 := zn * m9 + m13
	var k2 := zn * m10 + m14
	var k3 := zn * m11 + m15
	for y in h:
		# 1703: Y = 1.0 - ((double)(y0 + y) + 0.5) / (double)H * 2.0
		var Y := 1.0 - (float(y0 + y) + 0.5) / hf * 2.0
		var r0 := Y * m4 + k0
		var r1 := Y * m5 + k1
		var r2 := Y * m6 + k2
		var r3 := Y * m7 + k3
		var riga := y * w
		for x in w:
			var X := x_iniz + x * x_passo
			# 1707-1708
			var a0 := X * m0 + r0
			var a1 := X * m1 + r1
			var a2 := X * m2 + r2
			var a3 := X * m3 + r3
			# 1709-1710: d = q/q3 - s_cam
			var d0 := a0 / a3 - cam0
			var d1 := a1 / a3 - cam1
			var d2 := a2 / a3 - cam2
			# 1711-1712
			var len := sqrt(d0 * d0 + d1 * d1 + d2 * d2)
			if len <= 0.0:  # 1713-1714
				continue
			var ic := riga + x
			# 1720: b = (oc . d) / len
			var b := (ocx * d0 + ocy * d1 + ocz * d2) / len
			# 1722-1723: solo il raggio vero della pallina nasconde qualcosa
			var disc := b * b - oc2_rr
			if disc <= 0.0:  # 1724-1726: il raggio manca la pallina
				continue
			n_disc += 1
			# 1731: i = (y0 + y) * W + (x0 + x)
			var ib := (y0 + y) * W + (x0 + x)
			# 1732: hitDist = b - sqrt(discReal) - 0.5
			var hit_dist := b - sqrt(disc) - 0.5
			# 1741: il tavolo e' davanti alla superficie della pallina
			if dist[ib] < hit_dist:
				n_davanti += 1
				# 1751: pezzo trasparente davanti e tavolo opaco dietro la pallina
				var solo_trasp := ha_trasp and ha_opaca and trasp[ib] > 0 and trasp[ib] < 255 and dist_op[ib] >= hit_dist
				# 1743: c = 255 (coperta); 1753/1764/1767: vediTrasp (s_fotoTraspNascosta vale sempre falso) ->
				# copertura 0 e traspHit = 1
				if solo_trasp:
					trasp_hit[ic] = 1
				else:
					hit[ic] = 255
	# 1877-1895: controllo di coerenza: meno di meta' del disco trovato dai raggi -> si copre tutto il disco proiettato
	# 1877: raggio della pallina come e' disegnata, in pixel cotti
	var r_pix := rx * 0.5 * wf
	var coerente := true
	if float(n_disc) < 0.5 * PI * r_pix * r_pix:
		# 1889-1894
		var cxp := (cx + 1.0) * 0.5 * wf
		var cyp := (1.0 - cy) * 0.5 * hf
		var rr2 := r_pix * r_pix
		for y in h:
			var dy := float(y0 + y) - cyp
			for x in w:
				var dx := float(x0 + x) - cxp
				if dx * dx + dy * dy <= rr2:
					hit[y * w + x] = 255
		coerente = false
	# 1897-1949: le POSE dei pezzi mobili con profondita' (R21A): la posa disegnata in QUESTO fotogramma copre la pallina
	var posa_coperti := 0
	if scelte != null:
		var parti: Array = scelte._parti
		# 1900-1902: le parti che hanno almeno una posa con profondita' (non cambiano fra un fotogramma e l'altro:
		# gli indici si preparano una volta e si tengono sulla scelte, come i dati della cottura)
		var con_prof_indici: Array = _indici_con_prof(scelte)
		for i in con_prof_indici:
			var sp: Dictionary = parti[int(i)]
			var frames: Array = sp["fotogrammi"]
			# 1906: la posa disegnata in questo fotogramma (la stessa che disegna DrawScriptParts)
			var fi: int = scelte._script_part_frame(sp, int(i))
			if fi < 0:
				continue
			var pf: Dictionary = frames[fi]
			if not _ha_prof(pf):
				continue  # 1907
			var prof_pf: Dictionary = pf["prof"]
			if _f32(float(prof_pf["opacita"])) < _f32(0.999) or float(pf["w"]) <= 0.0 or float(pf["h"]) <= 0.0:
				continue  # 1907 (pf->opacita < 0.999f)
			# 1909: (int)lroundf di x, y, w, h (float nel C++)
			var fx0 := int(round(_f32(float(pf["x"]))))
			var fy0 := int(round(_f32(float(pf["y"]))))
			var fw := int(round(_f32(float(pf["w"]))))
			var fh := int(round(_f32(float(pf["h"]))))
			# 1910-1913: intersezione col riquadro della pallina
			var ax0 := maxi(x0, fx0)
			var ax1 := mini(x0 + w, fx0 + fw)
			var ay0 := maxi(y0, fy0)
			var ay1 := mini(y0 + h, fy0 + fh)
			if fw <= 0 or fh <= 0 or ax1 <= ax0 or ay1 <= ay0:
				continue
			# 1914: PoseDepth(pf->profFile, fw * fh)
			var prof: Dictionary = pf["prof"]
			var mappa := pose_depth(dati.prof_cartella, str(prof["file"]), fw * fh)
			if mappa.is_empty():
				continue
			var base := _f32(float(prof["base"]))
			var scala := _f32(float(prof["scala"]))
			for y in range(ay0, ay1):
				# 1922-1923: Xp, Yp del pixel
				var Yp := 1.0 - (float(y) + 0.5) / hf * 2.0
				for x in range(ax0, ax1):
					var v := mappa.decode_u16(((y - fy0) * fw + (x - fx0)) * 2)
					if v == 0:  # 1926-1927: la posa non copre questo pixel
						continue
					var Xp := (float(x) + 0.5) / wf * 2.0 - 1.0
					# 1923-1931: raggio del pixel contro la sfera vera
					var b0 := Xp * m0 + Yp * m4 + zn * m8 + m12
					var b1 := Xp * m1 + Yp * m5 + zn * m9 + m13
					var b2 := Xp * m2 + Yp * m6 + zn * m10 + m14
					var b3 := Xp * m3 + Yp * m7 + zn * m11 + m15
					var e0 := b0 / b3 - cam0
					var e1 := b1 / b3 - cam1
					var e2 := b2 / b3 - cam2
					var lp := sqrt(e0 * e0 + e1 * e1 + e2 * e2)
					if lp <= 0.0:
						continue
					var bp := (ocx * e0 + ocy * e1 + ocz * e2) / lp
					var discp := bp * bp - oc2_rr
					if discp <= 0.0:  # 1933-1934: questo pixel non e' sulla pallina
						continue
					var hit_posa := bp - sqrt(discp) - 0.5  # 1935
					var dist_posa := base - v * scala  # 1936: profBase - v * profScala
					if dist_posa < hit_posa:  # 1937
						hit[(y - y0) * w + (x - x0)] = 255  # la posa e' davanti: nascosta, come in VPX
						posa_coperti += 1
	# 1954-1960: niente davanti e controllo coerente: la pallina va per la strada normale (DrawBall)
	if n_davanti == 0 and coerente and posa_coperti == 0:
		return {
			"disegna": true, "intera": true, "fotogramma": best, "cx": cx, "cy": cy, "rx": rx, "ry": ry,
			"n_disco": n_disc, "n_davanti": 0, "coerente": true, "posa": 0,
		}
	# 1961-2022: pixel della toppa. Con copertura 0 la pallina viene come la disegnava DrawBall; con 255 non resta niente
	var pw := float(img["w"])
	var ph := float(img["h"])
	var pwi := int(pw)
	var phi := int(ph)
	var px_palla: PackedByteArray = img["px"]
	var piu := _immagine_plastica(dati.plastica_piu)
	var meno := _immagine_plastica(dati.plastica_meno)
	var ha_plastica := not piu.is_empty() and not meno.is_empty()
	var piu_px: PackedByteArray = piu.get("px", PackedByteArray())
	var piu_w := int(piu.get("w", 1))
	var piu_h := int(piu.get("h", 1))
	var meno_px: PackedByteArray = meno.get("px", PackedByteArray())
	var meno_w := int(meno.get("w", 1))
	var meno_h := int(meno.get("h", 1))
	var pixel := PackedByteArray()
	pixel.resize(w * h * 4)  # gia' a zero: il pixel coperto (cov >= 255) resta (0,0,0,0) senza scriverlo (1968-1969)
	var nascosti := 0
	var visibili := 0
	# 1974-1977: fx = ((u0 + tx*(u1-u0)) * pw) - 0.5 con tx lineare in X (lineare in x): stessa formula in due parti
	var fx_passo := (x_passo / (2.0 * rx)) * (u1 - u0) * pw
	var fx_iniz := (u0 + ((x_iniz - (cx - rx)) / (2.0 * rx)) * (u1 - u0)) * pw - 0.5
	var pw1 := pw - 1.0
	var ph1 := ph - 1.0
	var piu_w1 := piu_w - 1
	var piu_h1 := piu_h - 1
	var meno_w1 := meno_w - 1
	var meno_h1 := meno_h - 1
	var piu_w1_f := float(piu_w1)
	var piu_h1_f := float(piu_h1)
	var meno_w1_f := float(meno_w1)
	var meno_h1_f := float(meno_h1)
	for y in h:
		# 1960-1963: ty = ((double)c.y + (double)ry - Y) / (2.0 * (double)ry); fy = (...) * ph - 0.5
		var Y := 1.0 - (float(y0 + y) + 0.5) / hf * 2.0
		var ty := (cy + ry - Y) / (2.0 * ry)
		var fy := (v0 + ty * (v1 - v0)) * ph - 0.5
		# 1554-1558: yc = clamp(fy, 0, h-1), iy = int(yc), iy1 = min(iy+1, h-1), ay = yc - iy: fy non cambia sulla
		# riga, quindi si calcolano una volta per riga
		var yc := clampf(fy, 0.0, ph1)
		var iy := int(yc)
		var iy1 := mini(iy + 1, phi - 1)
		var ay := yc - iy
		var riga_b0 := iy * pwi * 4
		var riga_b1 := iy1 * pwi * 4
		# 1999-2000: by = (y0 + y) + 0.5 non cambia sulla riga: la parte di y dei due campioni della plastica si prepara qui
		var by := float(y0 + y) + 0.5
		var ycp := clampf(by, 0.0, piu_h1_f)
		var iyp := int(ycp)
		var iyp1 := mini(iyp + 1, piu_h1)
		var ayp := ycp - iyp
		var riga_p0 := iyp * piu_w * 4
		var riga_p1 := iyp1 * piu_w * 4
		var ycm := clampf(by, 0.0, meno_h1_f)
		var iym := int(ycm)
		var iym1 := mini(iym + 1, meno_h1)
		var aym := ycm - iym
		var riga_m0 := iym * meno_w * 4
		var riga_m1 := iym1 * meno_w * 4
		var riga := y * w
		for x in w:
			var cov := hit[riga + x]
			if cov > 0:
				nascosti += 1
			if cov >= 255:  # 1966-1971: coperto del tutto: niente della pallina (pixel gia' a zero)
				continue
			var o := (riga + x) * 4
			# 1973-1977: X, tx, fx
			var fx := fx_iniz + x * fx_passo
			# 1979: SampleBilinear(*img, fx, fy, s) — 1552-1578: xc fermo ai bordi (1554), i 4 pixel intorno (1556-1562),
			# per ogni canale a = p00 + (p10 - p00)*ax, b = p01 + (p11 - p01)*ax, out = a + (b - a)*ay
			var xc := clampf(fx, 0.0, pw1)
			var ix := int(xc)
			var ix1 := mini(ix + 1, pwi - 1)
			var ax := xc - ix
			var i00 := riga_b0 + ix * 4
			var i10 := riga_b0 + ix1 * 4
			var i01 := riga_b1 + ix * 4
			var i11 := riga_b1 + ix1 * 4
			var p00 := float(px_palla[i00])
			var p10 := float(px_palla[i10])
			var p01 := float(px_palla[i01])
			var p11 := float(px_palla[i11])
			var s0 := p00 + (p10 - p00) * ax
			var t0 := p01 + (p11 - p01) * ax
			s0 = s0 + (t0 - s0) * ay
			p00 = float(px_palla[i00 + 1])
			p10 = float(px_palla[i10 + 1])
			p01 = float(px_palla[i01 + 1])
			p11 = float(px_palla[i11 + 1])
			var s1 := p00 + (p10 - p00) * ax
			t0 = p01 + (p11 - p01) * ax
			s1 = s1 + (t0 - s1) * ay
			p00 = float(px_palla[i00 + 2])
			p10 = float(px_palla[i10 + 2])
			p01 = float(px_palla[i01 + 2])
			p11 = float(px_palla[i11 + 2])
			var s2 := p00 + (p10 - p00) * ax
			t0 = p01 + (p11 - p01) * ax
			s2 = s2 + (t0 - s2) * ay
			p00 = float(px_palla[i00 + 3])
			p10 = float(px_palla[i10 + 3])
			p01 = float(px_palla[i01 + 3])
			p11 = float(px_palla[i11 + 3])
			var s3 := p00 + (p10 - p00) * ax
			t0 = p01 + (p11 - p01) * ax
			s3 = s3 + (t0 - s3) * ay
			if trasp_hit[riga + x] != 0 and ha_plastica:
				# 1980-2008 (R17H): t·B + V, con V = plastica_piu - plastica_meno e t = trasparenza.bin / 254
				var ib := (y0 + y) * W + (x0 + x)
				var t := clampf(float(trasp[ib]) / 254.0, 0.0, 1.0)
				var bx := float(x0 + x) + 0.5
				# 1999-2000: SampleBilinear(s_plasticaPiu, bx, by, dp) e SampleBilinear(s_plasticaMeno, bx, by, dm)
				var xcp := clampf(bx, 0.0, piu_w1_f)
				var ixp := int(xcp)
				var ixp1 := mini(ixp + 1, piu_w1)
				var axp := xcp - ixp
				var j00 := riga_p0 + ixp * 4
				var j10 := riga_p0 + ixp1 * 4
				var j01 := riga_p1 + ixp * 4
				var j11 := riga_p1 + ixp1 * 4
				var d0 := float(piu_px[j00]) + (float(piu_px[j10]) - float(piu_px[j00])) * axp
				var dp := float(piu_px[j01]) + (float(piu_px[j11]) - float(piu_px[j01])) * axp
				d0 = d0 + (dp - d0) * ayp
				var d1 := float(piu_px[j00 + 1]) + (float(piu_px[j10 + 1]) - float(piu_px[j00 + 1])) * axp
				dp = float(piu_px[j01 + 1]) + (float(piu_px[j11 + 1]) - float(piu_px[j01 + 1])) * axp
				d1 = d1 + (dp - d1) * ayp
				var d2 := float(piu_px[j00 + 2]) + (float(piu_px[j10 + 2]) - float(piu_px[j00 + 2])) * axp
				dp = float(piu_px[j01 + 2]) + (float(piu_px[j11 + 2]) - float(piu_px[j01 + 2])) * axp
				d2 = d2 + (dp - d2) * ayp
				var xcm := clampf(bx, 0.0, meno_w1_f)
				var ixm := int(xcm)
				var ixm1 := mini(ixm + 1, meno_w1)
				var axm := xcm - ixm
				var k00 := riga_m0 + ixm * 4
				var k10 := riga_m0 + ixm1 * 4
				var k01 := riga_m1 + ixm * 4
				var k11 := riga_m1 + ixm1 * 4
				var e0 := float(meno_px[k00]) + (float(meno_px[k10]) - float(meno_px[k00])) * axm
				var dm := float(meno_px[k01]) + (float(meno_px[k11]) - float(meno_px[k01])) * axm
				e0 = e0 + (dm - e0) * aym
				var e1 := float(meno_px[k00 + 1]) + (float(meno_px[k10 + 1]) - float(meno_px[k00 + 1])) * axm
				dm = float(meno_px[k01 + 1]) + (float(meno_px[k11 + 1]) - float(meno_px[k01 + 1])) * axm
				e1 = e1 + (dm - e1) * aym
				var e2 := float(meno_px[k00 + 2]) + (float(meno_px[k10 + 2]) - float(meno_px[k00 + 2])) * axm
				dm = float(meno_px[k01 + 2]) + (float(meno_px[k11 + 2]) - float(meno_px[k01 + 2])) * axm
				e2 = e2 + (dm - e2) * aym
				# 2003-2006: s[k] = s[k] * t + dp[k] - dm[k]
				s0 = s0 * t + d0 - e0
				s1 = s1 * t + d1 - e1
				s2 = s2 * t + d2 - e2
			# 2010-2013: colore arrotondato e limitato 0..255; alfa = s[3] * (255 - cov) / 255
			pixel[o] = clampi(int(round(s0)), 0, 255)
			pixel[o + 1] = clampi(int(round(s1)), 0, 255)
			pixel[o + 2] = clampi(int(round(s2)), 0, 255)
			var a := clampi(int(round(s3 * float(255 - cov) / 255.0)), 0, 255)
			pixel[o + 3] = a
			if a > 0:
				visibili += 1
	if visibili == 0:  # 2017-2021: niente della pallina si vede: nessun quadro da disegnare
		return {
			"disegna": false, "intera": false, "fotogramma": best, "x0": x0, "y0": y0, "w": w, "h": h,
			"pixel": PackedByteArray(), "n_disco": n_disc, "n_davanti": n_davanti, "nascosti": nascosti,
			"visibili": 0, "coerente": coerente, "posa": posa_coperti,
		}
	# 2022-2029: la toppa va disegnata sul riquadro (x0, y0, w, h) con le uv 0..w/PATCH, 0..h/PATCH
	return {
		"disegna": true, "intera": false, "fotogramma": best, "cx": cx, "cy": cy, "rx": rx, "ry": ry,
		"x0": x0, "y0": y0, "w": w, "h": h, "pixel": pixel,
		"n_disco": n_disc, "n_davanti": n_davanti, "nascosti": nascosti, "visibili": visibili,
		"coerente": coerente, "posa": posa_coperti,
	}
