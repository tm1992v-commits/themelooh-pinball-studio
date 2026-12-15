# SPDX-License-Identifier: GPL-3.0-or-later
## R13A (10/12/2026): IMPAGINAZIONE DEL TABELLONE — una regola sola per tutti gli stili.
##
## Le scritte del tabellone si mettono UNA SOTTO L'ALTRA con la loro altezza vera più uno spazio minimo; se la fascia
## non basta si riduce la grandezza del testo piccolo e dei messaggi (mai sotto un minimo leggibile), così non si
## sovrappongono MAI. Le cifre del punteggio si rimpiccioliscono se la loro larghezza supera lo spazio libero fra il
## margine sinistro e la zona dei pulsanti rotondi (telecamera, ☰): le cifre non entrano mai in quella zona.
##
## «Altezza vera» = l'inchiostro della scritta: il riquadro delle lettere DAVVERO disegnate (il contorno compreso),
## letto dai riquadri dei glifi del font. Non è la riga intera del font (`get_height`) perché quella comprende anche
## lo spazio vuoto sopra e sotto le lettere: con quella misura due scritte sembrerebbero sovrapposte anche quando fra
## le lettere c'è un dito d'aria. Il riquadro dei glifi si legge da qualunque font (anche uno importato in un tavolo),
## quindi la regola vale per tutti i tavoli e non è un numero ritoccato a mano per uno stile.
##
## Qui non si disegna niente e non si conosce nessuno stile: si ricevono delle righe (con la loro misura) e si
## restituisce dove va ognuna. Lo usano il tabellone in gioco (`interfaccia/hud.gd`) e l'anteprima dell'editor.
class_name TabelloneImpagina
extends RefCounted

## Spazio minimo fra due righe di scritte (px sulla fascia da 720×150, contorno compreso).
const SPAZIO := 3.0
## Distanza minima di una scritta dal bordo alto e dal bordo basso della fascia.
const MARGINE := 4.0
## Sotto questa grandezza un testo non si rimpicciolisce più (leggibilità).
const CORPO_MINIMO := 10

## Riquadri dei glifi già letti dal font: "font|corpo|glifo" → riquadro rispetto al pennino e alla linea di base.
static var _glifi := {}
## Inchiostro delle scritte già misurate: "font|corpo|testo" → riquadro rispetto all'inizio del testo.
static var _inchiostri := {}

# ================================================================ l'inchiostro di una scritta
## Il riquadro delle lettere davvero disegnate, rispetto all'inizio del testo (x) e alla linea di base (y: negativo
## sopra la linea, positivo sotto). Riquadro vuoto se la scritta è fatta solo di spazi.
static func inchiostro(font: Font, testo: String, corpo: int) -> Rect2:
	if font == null or testo == "":
		return Rect2()
	var chiave := "%d|%d|%s" % [font.get_instance_id(), corpo, testo]
	if _inchiostri.has(chiave):
		return _inchiostri[chiave]
	var ts := TextServerManager.get_primary_interface()
	var riga := ts.create_shaped_text()
	ts.shaped_text_add_string(riga, testo, font.get_rids(), corpo)
	ts.shaped_text_shape(riga)
	var pennino := 0.0
	var r := Rect2()
	var primo := true
	for g in ts.shaped_text_get_glyphs(riga):
		var idx: int = int(g["index"])
		var passo := float(g["advance"])
		var scarto: Vector2 = g["offset"]
		if idx != 0:
			var gl := _glifo(ts, g["font_rid"], corpo, idx)
			if gl.size.x > 0.5 and gl.size.y > 0.5:
				var pezzo := Rect2(Vector2(pennino, 0.0) + scarto + gl.position, gl.size)
				r = pezzo if primo else r.merge(pezzo)
				primo = false
		pennino += passo
	ts.free_rid(riga)
	if primo:
		# solo spazi: si ripiega sulla riga del font (non c'è inchiostro da misurare)
		r = Rect2(0.0, -font.get_ascent(corpo), pennino, font.get_height(corpo))
	if _inchiostri.size() > 400:
		_inchiostri.clear()
	_inchiostri[chiave] = r
	return r

## Il riquadro di un glifo (già disegnato nella pagina del font), rispetto al pennino e alla linea di base.
static func _glifo(ts: TextServer, rid: RID, corpo: int, idx: int) -> Rect2:
	var chiave := "%s|%d|%d" % [str(rid.get_id()), corpo, idx]
	if _glifi.has(chiave):
		return _glifi[chiave]
	var dim := Vector2i(maxi(1, corpo), 0)
	ts.font_render_glyph(rid, dim, idx)
	var r := Rect2()
	var ti := ts.font_get_glyph_texture_idx(rid, dim, idx)
	var uv := ts.font_get_glyph_uv_rect(rid, dim, idx)
	if ti >= 0 and uv.size.x >= 1.0 and uv.size.y >= 1.0:
		var img: Image = ts.font_get_texture_image(rid, dim, ti)
		if img != null:
			var dentro := img.get_region(Rect2i(uv))
			var usato := dentro.get_used_rect()
			if usato.size.x > 0 and usato.size.y > 0:
				r = Rect2(ts.font_get_glyph_offset(rid, dim, idx) + Vector2(usato.position), Vector2(usato.size))
	if _glifi.size() > 800:
		_glifi.clear()
	_glifi[chiave] = r
	return r

# ================================================================ misura di una riga
## Larghezza (avanzamento, come la centra l'etichetta) e quanto la scritta sporge sopra e sotto la linea di base,
## contorno compreso. `contorno` = px di contorno attorno alle lettere (0 = nessuno).
static func misura_testo(font: Font, testo: String, corpo: int, contorno: int) -> Dictionary:
	if font == null:
		return {"largo": 0.0, "sopra": 0.0, "sotto": 0.0}
	var c := float(maxi(0, contorno))
	var ink := inchiostro(font, testo, corpo)
	var largo := font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	if ink.size.x > 0.0:
		largo = maxf(largo, ink.end.x - minf(0.0, ink.position.x))
	return {"largo": largo + c * 2.0,
		"sopra": maxf(0.0, -ink.position.y) + c, "sotto": maxf(0.0, ink.end.y) + c}

# ================================================================ mettere le righe in fila
## `righe`: un dizionario per scritta con
##   chiave      nome della scritta (per ritrovarla nel risultato)
##   misura      Callable(corpo) → {largo, sopra, sotto} (dipende dalla grandezza: si richiama se cala)
##   corpo       grandezza voluta
##   corpo_min   grandezza minima consentita (sotto non si scende)
##   riducibile  true se questa scritta può calare per far stare tutto nella fascia
##   centro_x    centro orizzontale voluto (px sulla fascia)
##   y           dove deve cominciare l'inchiostro (px dall'alto della fascia)
## `limiti`: sx, dx (spazio libero orizzontale), alto, basso (spazio libero verticale).
## Restituisce {chiave: {corpo, largo, centro_x, inchiostro}} con l'inchiostro in px della fascia.
static func sistema(righe: Array, limiti: Dictionary) -> Dictionary:
	var sx := float(limiti.get("sx", MARGINE))
	var dx := float(limiti.get("dx", 720.0 - MARGINE))
	var alto := float(limiti.get("alto", MARGINE))
	var basso := float(limiti.get("basso", 150.0 - MARGINE))
	var n := righe.size()
	var corpo: Array = []
	var mis: Array = []
	for i in n:
		corpo.append(int(righe[i].get("corpo", 20)))
		mis.append({})
	# ---- 1. larghezza: nessuna scritta (le cifre per prime) entra nella zona dei pulsanti
	for i in n:
		var centro := float(righe[i].get("centro_x", 360.0))
		var c := int(corpo[i])
		while true:
			mis[i] = (righe[i]["misura"] as Callable).call(c)
			var libero := 2.0 * minf(centro - sx, dx - centro)
			if float(mis[i]["largo"]) <= libero or c <= CORPO_MINIMO:
				break
			c -= 1
		corpo[i] = c
	# ---- 2. altezza: una riga sotto l'altra; se non ci stanno, cala la scritta più grande che può calare
	var ordine: Array = []
	for i in n:
		ordine.append(i)
	ordine.sort_custom(func(a, b): return float(righe[a].get("y", 0.0)) < float(righe[b].get("y", 0.0)))
	var alti: Array = []
	while true:
		alti = []
		var cursore := alto
		for i in ordine:
			var inizio := maxf(float(righe[i].get("y", alto)), cursore)
			alti.append(inizio)
			cursore = inizio + float(mis[i]["sopra"]) + float(mis[i]["sotto"]) + SPAZIO
		if cursore - SPAZIO <= basso:
			break
		# cala prima la scritta che lo stile vuole piccola, poi i messaggi; a pari merito la più grande
		var scelta := -1
		for i in ordine:
			if not bool(righe[i].get("riducibile", false)):
				continue
			if int(corpo[i]) <= int(righe[i].get("corpo_min", CORPO_MINIMO)):
				continue
			if scelta < 0:
				scelta = i
				continue
			var prima_i := int(righe[i].get("prima", 0))
			var prima_s := int(righe[scelta].get("prima", 0))
			if prima_i < prima_s or (prima_i == prima_s and int(corpo[i]) > int(corpo[scelta])):
				scelta = i
		if scelta < 0:
			break      # niente più da ridurre: meglio una scritta fuori misura che due sovrapposte
		corpo[scelta] = int(corpo[scelta]) - 1
		mis[scelta] = (righe[scelta]["misura"] as Callable).call(int(corpo[scelta]))
	# ---- 3. il risultato
	var out := {}
	for k in n:
		var i := int(ordine[k])
		var largo := float(mis[i]["largo"])
		var centro := float(righe[i].get("centro_x", 360.0))
		if largo >= dx - sx:
			centro = (sx + dx) * 0.5
		else:
			centro = clampf(centro, sx + largo * 0.5, dx - largo * 0.5)
		out[str(righe[i]["chiave"])] = {
			"corpo": int(corpo[i]),
			"largo": largo,
			"centro_x": centro,
			"inchiostro": Rect2(Vector2(centro - largo * 0.5, float(alti[k])),
				Vector2(largo, float(mis[i]["sopra"]) + float(mis[i]["sotto"]))),
		}
	return out
