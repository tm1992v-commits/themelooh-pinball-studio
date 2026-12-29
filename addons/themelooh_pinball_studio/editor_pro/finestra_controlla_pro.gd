# SPDX-License-Identifier: GPL-3.0-or-later
## CP10d - finestra «Controlla il tavolo»: elenco dei problemi di ControllaPro e «Sistema tu».
class_name FinestraControllaPro
extends Window

signal scelto(nomi: Array, pos: Vector2)

const ROSSO := Color(0.90, 0.22, 0.22)
const ARANCIO := Color(0.95, 0.62, 0.10)
const AZZURRO := Color(0.35, 0.68, 0.95)
# spostamento massimo per singolo pezzo, e lato massimo del rettangolo che si può spostare
const SPOSTA_MAX := 35.0
const LATO_MAX := 200.0
# dopo lo spostamento il varco deve diventare almeno 70: 70 - misura
const VARCO_BUONO := 70.0

var documento = null
var elenco: ItemList = null
var conto: Label = null
var pulsante_sistema: Button = null
var _radice: VBoxContainer = null
var _pallini: Dictionary = {}              # livello → ImageTexture

# ---------------------------------------------------------------- «Sistema tu»

## Sposta i pezzi piccoli dei varchi per allargarli. Tutto in un gruppo: un solo Annulla.
## Restituisce {"spostati": [nomi], "lasciati": [testi]}.
static func sistema(doc) -> Dictionary:
	var spostati: Array = []
	var lasciati: Array = []
	if doc == null:
		return {"spostati": spostati, "lasciati": lasciati}
	var voci: Array = ControllaPro.problemi(doc)
	var quanti := {"varchi": _conta(voci, "varchi"), "fuori": _conta(voci, "fuori")}
	doc.inizia_gruppo()
	for v in voci:
		var d: Dictionary = v
		if str(d.get("tipo", "")) != "varchi":
			continue
		var testo := str(d.get("testo", ""))
		var pz: Array = d.get("pezzi", [])
		if pz.size() < 2 or not d.has("misura"):
			lasciati.append(testo)
			continue
		var a := str(pz[0])
		var b := str(pz[1])
		var ca := _box(doc, a)
		var cb := _box(doc, b)
		if not bool(ca[0]) or not bool(cb[0]):
			lasciati.append(testo)
			continue
		var ra: Rect2 = ca[1]
		var rb: Rect2 = cb[1]
		# il pezzo più piccolo (area del rettangolo)
		var nome := a
		var mio := ra
		var altro := rb
		if rb.get_area() < ra.get_area():
			nome = b
			mio = rb
			altro = ra
		if maxf(mio.size.x, mio.size.y) >= LATO_MAX:
			lasciati.append(testo)
			continue
		if doc.pezzi.has(nome) and bool((doc.pezzi[nome] as Dictionary).get("ui_locked", false)):
			lasciati.append(testo)
			continue
		var distanza := VARCO_BUONO - float(d.get("misura", 0.0))
		if distanza <= 0.0 or distanza > SPOSTA_MAX:
			lasciati.append(testo)
			continue
		# direzione che allontana i due centri: dal centro dell'altro verso il mio
		var verso := mio.get_center() - altro.get_center()
		if verso.length() < 0.001:
			lasciati.append(testo)
			continue
		var scarto := verso.normalized() * distanza
		doc.sposta([nome], scarto)
		var nuovo := _box(doc, nome)
		if not bool(nuovo[0]) or (nuovo[1] as Rect2).get_center().distance_to(mio.get_center()) < 0.001:
			lasciati.append(testo)
			continue
		var dopo: Array = ControllaPro.problemi(doc)
		var varchi_dopo := _conta(dopo, "varchi")
		var fuori_dopo := _conta(dopo, "fuori")
		if varchi_dopo >= int(quanti["varchi"]) or fuori_dopo > int(quanti["fuori"]):     # D40: «spostato» solo se un varco sparisce davvero
			doc.sposta([nome], -scarto)
			lasciati.append(testo)
			continue
		quanti["varchi"] = varchi_dopo
		quanti["fuori"] = fuori_dopo
		spostati.append(nome)
	doc.fine_gruppo()
	return {"spostati": spostati, "lasciati": lasciati}

static func _conta(voci: Array, tipo: String) -> int:
	var n := 0
	for v in voci:
		if str((v as Dictionary).get("tipo", "")) == tipo:
			n += 1
	return n

## Rettangolo che contiene il pezzo: [trovato, Rect2].
static func _box(doc, nome: String) -> Array:
	if doc == null or not doc.pezzi.has(nome):
		return [false, Rect2()]
	var p = doc.pezzi[nome]
	if not (p is Dictionary):
		return [false, Rect2()]
	var punti: Array = []
	if p.get("dragpoints", null) is Array:
		for dp in p["dragpoints"]:
			if dp is Dictionary and dp.get("center", null) is Dictionary:
				punti.append(Vector2(float(dp["center"].get("x", 0.0)), float(dp["center"].get("y", 0.0))))
	elif p.get("center", null) is Dictionary:
		var c := Vector2(float(p["center"].get("x", 0.0)), float(p["center"].get("y", 0.0)))
		var r := float(p.get("radius", 0.0))
		punti.append(c - Vector2(r, r))
		punti.append(c + Vector2(r, r))
	elif p.get("position", null) is Dictionary:
		punti.append(Vector2(float(p["position"].get("x", 0.0)), float(p["position"].get("y", 0.0))))
	if punti.is_empty():
		return [false, Rect2()]
	var r2 := Rect2(punti[0], Vector2.ZERO)
	for pt in punti:
		r2 = r2.expand(pt)
	return [true, r2]

# ---------------------------------------------------------------- finestra

func _ready() -> void:
	title = "Controlla il tavolo"
	close_requested.connect(hide)

func apri(doc) -> void:
	documento = doc
	title = "Controlla il tavolo"
	if _radice == null:
		_costruisci()
	_aggiorna()
	size = Vector2i(620, 520)
	popup_centered(Vector2i(620, 520))

func _costruisci() -> void:
	_radice = VBoxContainer.new()
	_radice.name = "Radice"
	_radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radice.add_theme_constant_override("separation", 6)
	add_child(_radice)
	conto = Label.new()
	conto.name = "Conto"
	_radice.add_child(conto)
	elenco = ItemList.new()
	elenco.name = "Elenco"
	elenco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	elenco.item_selected.connect(_su_scelto)
	_radice.add_child(elenco)
	var riga := HBoxContainer.new()
	riga.name = "Pulsanti"
	_radice.add_child(riga)
	var ancora := Button.new()
	ancora.name = "ControllaDiNuovo"
	ancora.text = "Controlla di nuovo"
	ancora.pressed.connect(_su_ricontrolla)
	riga.add_child(ancora)
	pulsante_sistema = Button.new()
	pulsante_sistema.name = "Sistema"
	pulsante_sistema.text = "Sistema tu"
	pulsante_sistema.pressed.connect(_su_sistema)
	riga.add_child(pulsante_sistema)
	var chiudi := Button.new()
	chiudi.name = "Chiudi"
	chiudi.text = "Chiudi"
	chiudi.pressed.connect(hide)
	riga.add_child(chiudi)

func _pallino(livello: String) -> Texture2D:
	if _pallini.has(livello):
		return _pallini[livello]
	var colore := AZZURRO
	if livello == "errore":
		colore = ROSSO
	elif livello == "potenziale":
		colore = ARANCIO
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 14:
			var d := Vector2(float(x) - 6.5, float(y) - 6.5).length()
			img.set_pixel(x, y, colore if d <= 6.0 else Color(0.0, 0.0, 0.0, 0.0))
	var tex := ImageTexture.create_from_image(img)
	_pallini[livello] = tex
	return tex

func _aggiorna(messaggio := "") -> void:
	var voci: Array = ControllaPro.problemi(documento) if documento != null else []
	elenco.clear()
	var conta := {"errore": 0, "potenziale": 0, "info": 0}
	var con_varco := false
	for v in voci:
		var d: Dictionary = v
		var liv := str(d.get("livello", "info"))
		conta[liv] = int(conta.get(liv, 0)) + 1
		if str(d.get("tipo", "")) == "varchi":
			con_varco = true
		elenco.add_item(str(d.get("testo", "")), _pallino(liv))
		elenco.set_item_metadata(elenco.item_count - 1, d)
	conto.text = messaggio if messaggio != "" else _testo_conto(conta)
	pulsante_sistema.disabled = not con_varco

func _testo_conto(conta: Dictionary) -> String:
	var parti: Array = []
	var e := int(conta.get("errore", 0))
	var p := int(conta.get("potenziale", 0))
	var i := int(conta.get("info", 0))
	if e > 0:
		parti.append("%d %s" % [e, "errore" if e == 1 else "errori"])
	if p > 0:
		parti.append("%d da guardare" % p)
	if i > 0:
		parti.append("%d %s" % [i, "nota" if i == 1 else "note"])
	if parti.is_empty():
		return "Tutto a posto"
	return ", ".join(parti)

func _su_ricontrolla() -> void:
	_aggiorna()

func _su_sistema() -> void:
	if documento == null:
		return
	var r: Dictionary = sistema(documento)
	var sp: Array = r.get("spostati", [])
	var ls: Array = r.get("lasciati", [])
	var msg := "Spostati %d %s, lasciati %d." % [sp.size(), "pezzo" if sp.size() == 1 else "pezzi", ls.size()]
	if not sp.is_empty():
		msg += " Ctrl+Z per tornare indietro"
	_aggiorna(msg)

func _su_scelto(idx: int) -> void:
	var d = elenco.get_item_metadata(idx)
	if not (d is Dictionary):
		return
	scelto.emit((d as Dictionary).get("pezzi", []) as Array, (d as Dictionary).get("pos", Vector2.ZERO) as Vector2)
