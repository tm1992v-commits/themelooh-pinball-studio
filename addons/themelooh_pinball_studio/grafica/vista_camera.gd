# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## INCLINAZIONE DELLA VISTA DI VUPIICS (compito I, 21/12/2026; predefinita corretta in I2, 22/12/2026).
## Quanto si sposta sullo schermo la CIMA di un pezzo alto h mm rispetto alla sua BASE, in mm del piano del tavolo
## (lo stesso verso in cui disegna PittorePezzi: x a destra, y in basso). Non è un numero scelto a mano: viene dalla
## STESSA camera di VUPIICS:
##  - se il tavolo ha una cottura (desc["vpx_cottura"], play2d.json con camera e inv_vp), dalla camera di quella cottura;
##  - altrimenti dalla VISUALE DALL'ALTO PREDEFINITA con cui VUPIICS cuoce e gioca i tavoli (ricetta delle cotture
##    <t>_linux: visuale.ini standard ViewDTLookAt=0, ViewDTFOV=1, ...), copiata testo per testo in
##    grafica/camera_vupiics.json (tools/copia_camera_vupiics.py). È una vista proprio dall'alto: la cima di un punto
##    alto sta sopra la sua base (inclinazione 0; solo la prospettiva, ~1e-4 mm per mm); i 12° dei kit NON sono la
##    visuale di gioco di VUPIICS.
##
## Come si ricava (stesse formule di Play2DDati e di VistaTavolo.mappa_cottura):
##  vp = inversa di inv_vp (Play2D.cpp:1048-1051); un punto in unità VPX diventa clip con q = p * vp, e clip -> schermo
##  è q0/q3, q1/q3. Si prende il CENTRO del tavolo sul piano (z = 0) e due passi di 1 mm lungo x e y, più un passo di
##  1 mm in quota (z): i tre vettori in clip formano la matrice 2x2 B = [bx by] del piano e il vettore c = cz della
##  quota. L'inclinazione è v = B^-1 c: mm del piano per mm di altezza. Vista dall'alto: v = 0 (la cima è sopra la
##  base) più la piccolissima prospettiva (cima verso il centro dell'immagine, ~z/D); una vista inclinata (es. i kit
##  a 12°) dà (0, -0.212586) = 12°. Vale per qualsiasi camera, anche girata o in prospettiva, perché si legge la matrice.
class_name VistaCamera

const MM := 0.53975                              # 1 unità di VPX in mm (ImportaVPX.MM = physconst.h)
const DATO := "res://addons/themelooh_pinball_studio/grafica/camera_vupiics.json"

static var _predefinita := {}                    # dati di camera_vupiics.json
static var _predefinita_letta := false
static var _predefinita_vec := Vector2.ZERO
static var _predefinita_fatta := false
static var _cache := {}                          # percorso|mtime di play2d.json -> Vector2 (inclinazione della cottura)
static var _corrente := Vector2.ZERO             # inclinazione dell'ultimo prepara(): la usa PittorePezzi.su()
static var _corrente_pronta := false
static var _forzata := Vector2.ZERO              # solo per le prove (foto PRIMA/DOPO): inclinazione imposta a mano
static var _forzata_attiva := false

## Solo per le prove e le foto PRIMA/DOPO: impone l'inclinazione invece di prenderla dalla camera.
static func forza(v: Vector2) -> void:
	_forzata = v
	_forzata_attiva = true

## Toglie l'inclinazione imposta da forza().
static func togli_forzatura() -> void:
	_forzata_attiva = false

## I dati della visuale predefinita di VUPIICS (camera_vupiics.json): vuoto se il file manca.
static func dati_predefiniti() -> Dictionary:
	if _predefinita_letta:
		return _predefinita
	_predefinita_letta = true
	var testo := ""
	if FileAccess.file_exists(DATO):
		testo = FileAccess.get_file_as_string(DATO)
	else:
		var p := ProjectSettings.globalize_path(DATO)
		if FileAccess.file_exists(p):
			testo = FileAccess.get_file_as_string(p)
	if testo != "":
		var j = JSON.parse_string(testo)
		if j is Dictionary:
			_predefinita = j
	return _predefinita

## Inclinazione della visuale dall'alto predefinita di VUPIICS (quella delle cotture <t>_linux): mm del piano per mm
## di altezza (vista proprio dall'alto: ~0).
static func predefinito() -> Vector2:
	if _forzata_attiva:
		return _forzata
	if _predefinita_fatta:
		return _predefinita_vec
	_predefinita_fatta = true
	var j := dati_predefiniti()
	_predefinita_vec = _vettore_da_json(j, Vector2.ZERO)
	return _predefinita_vec

## Inclinazione della vista del tavolo: la camera della sua cottura se c'è, altrimenti la visuale dall'alto predefinita
## di VUPIICS (quella delle cotture <t>_linux: vista proprio dall'alto).
static func vettore(desc: Dictionary) -> Vector2:
	if _forzata_attiva:
		return _forzata
	var cart := ""
	if desc.get("vpx_cottura", null) != null and str(desc.get("vpx_cottura", "")).strip_edges() != "":
		cart = PercorsiVPX.percorso_vpx(desc, "vpx_cottura")
	if cart != "":
		var fj := cart.path_join("play2d.json")
		if FileAccess.file_exists(fj):
			var chiave := "%s|%d" % [fj, FileAccess.get_modified_time(fj)]
			if _cache.has(chiave):
				return _cache[chiave]
			var js = JSON.parse_string(FileAccess.get_file_as_string(fj))
			if js is Dictionary:
				var tv := Vector2.ZERO
				if desc.get("vpx_tavolo", null) != null:
					tv = Vector2(desc["vpx_tavolo"])
				elif desc.get("dimensioni", null) != null:
					tv = Vector2(desc["dimensioni"]) / MM
				var v := _vettore_da_json(js, tv)
				_cache[chiave] = v
				return v
	return predefinito()

## Prepara l'inclinazione per il tavolo `desc`: da qui in poi PittorePezzi.su(h) usa questa.
static func prepara(desc: Dictionary) -> Vector2:
	_corrente = vettore(desc)
	_corrente_pronta = true
	return _corrente

## L'inclinazione preparata adesso (mm del piano per mm di altezza); se nessuno ha chiamato prepara(), la predefinita.
static func corrente() -> Vector2:
	if not _corrente_pronta:
		_corrente = predefinito()
		_corrente_pronta = true
	return _corrente

## Quanto vale in modulo l'inclinazione preparata (0 = vista proprio dall'alto, quella predefinita; 0.2126 = 12°).
static func k() -> float:
	return corrente().length()

## Inclinazione (mm/mm) da un JSON con "inv_vp" (16 numeri) e, per il centro del tavolo, "vpx_tavolo" [x, y] (unità VPX;
## se non c'è si usa `tv_altro`, es. desc["vpx_tavolo"] del tavolo).
static func _vettore_da_json(j: Dictionary, tv_altro: Vector2) -> Vector2:
	var inv_a = j.get("inv_vp", null)
	if not inv_a is Array or (inv_a as Array).size() != 16:
		return Vector2.ZERO
	var inv := PackedFloat64Array()
	inv.resize(16)
	for k in 16:
		inv[k] = float(inv_a[k])
	var vp := _inverti4(inv)
	if vp.size() != 16:
		return Vector2.ZERO
	var tv := tv_altro
	var tva = j.get("vpx_tavolo", null)
	if tva is Array and (tva as Array).size() >= 2:
		tv = Vector2(float(tva[0]), float(tva[1]))
	return _vettore_camera(vp, tv)

## Inclinazione della camera: vp = inversa di inv_vp (16 numeri, riga per riga: Play2D.cpp:1048-1051), tv = misura del
## tavolo in unità VPX (si guarda al centro). Restituisce mm del piano per mm di altezza.
static func _vettore_camera(vp: PackedFloat64Array, tv: Vector2) -> Vector2:
	if vp.size() != 16:
		return Vector2.ZERO
	var cx := tv.x * 0.5
	var cy := tv.y * 0.5
	var passo := 1.0 / MM                       # 1 mm in unità VPX
	var p0 := _clip(vp, cx, cy, 0.0)
	var bx := _clip(vp, cx + passo, cy, 0.0) - p0      # clip per 1 mm di piano lungo x
	var by := _clip(vp, cx, cy + passo, 0.0) - p0      # clip per 1 mm di piano lungo y
	var cz := _clip(vp, cx, cy, passo) - p0            # clip per 1 mm di altezza
	for q in [bx, by, cz]:
		if not is_finite(q.x) or not is_finite(q.y):
			return Vector2.ZERO
	var det := bx.x * by.y - by.x * bx.y                # B = [bx by]
	if absf(det) < 1e-18:
		return Vector2.ZERO
	return Vector2((by.y * cz.x - by.x * cz.y) / det, (bx.x * cz.y - bx.y * cz.x) / det)

## Punto in unità VPX -> coordinate di clip (q0/q3, q1/q3), come Play2DDati / Play2D.cpp (p * vp, riga per riga).
static func _clip(vp: PackedFloat64Array, x: float, y: float, z: float) -> Vector2:
	var q0 := x * vp[0] + y * vp[4] + z * vp[8] + vp[12]
	var q1 := x * vp[1] + y * vp[5] + z * vp[9] + vp[13]
	var q3 := x * vp[3] + y * vp[7] + z * vp[11] + vp[15]
	if absf(q3) < 1e-12:
		return Vector2(INF, INF)
	return Vector2(q0 / q3, q1 / q3)

## Inversa 4x4 in doppia precisione, come Play2D.cpp:561-591 (Invert4) e Play2DDati._inverti4: vuota se singolare.
static func _inverti4(m: PackedFloat64Array) -> PackedFloat64Array:
	if m.size() != 16:
		return PackedFloat64Array()
	var a: Array = []
	for i in 4:
		var riga: Array = []
		for j in 4:
			riga.append(m[i * 4 + j])
		for j in 4:
			riga.append(1.0 if j == i else 0.0)
		a.append(riga)
	for c in 4:
		var piv := c
		for r in range(c + 1, 4):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-12:
			return PackedFloat64Array()
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		var d: float = a[c][c]
		for j in 8:
			a[c][j] /= d
		for r in 4:
			if r != c:
				var f: float = a[r][c]
				for j in 8:
					a[r][j] -= f * a[c][j]
	var inv := PackedFloat64Array()
	inv.resize(16)
	for i in 4:
		for j in 4:
			inv[i * 4 + j] = a[i][j + 4]
	return inv
