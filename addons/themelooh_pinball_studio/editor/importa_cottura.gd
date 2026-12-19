# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## IMPORTA LA GRAFICA COTTA DA VPX (Pinball Editor 2D v0.34, 27/11/2026).
## Dopo «Importa → Tavolo di Visual Pinball X» (forme e fisica), questa funzione porta nel tavolo le IMMAGINI cotte
## dall'esportazione 2D di VPX (cartella «<tavolo>_2d»: play2d.json, fondo.png, sopra.png, atlas.png, palla.png):
##  - fondo: il piano con tutti i pezzi fissi, ritagliato esattamente sul rettangolo del tavolo (mm);
##  - sopra: ciò che sta sopra la pallina sul piano (rampe, fili, plastiche) → decorazione «sopra» bloccata;
##  - pezzi mobili: palette, spinner, cancelletti, bersagli, bumper, luci e molla ricevono le loro immagini a fotogrammi
##    (grafica/cotto.gd), riconosciuti dal nome che avevano in VPX;
##  - pallina: l'immagine della pallina di VPX.
## I pezzi fissi (muri, gomme, rampe, buche…) diventano «solo fisica»: si vedono nel fondo, la pallina li sente uguale,
## nell'editor restano un contorno che si può spostare e cambiare. Funziona per OGNI tavolo cotto con la vista piatta
## dall'alto (quella dell'editor); con altre viste si ferma e lo dice.
## Nessun codice di VPX: si leggono solo i file dell'esportazione (formato nostro) e le matrici della telecamera.
class_name ImportaCottura

const MM := ImportaVPX.MM
const LATO_FONDO := 2048                  # limite del Raspberry: 2048 px per lato
## tipo nell'esportazione → elenco dei pezzi nell'editor
const TIPI := {"flipper": "palette", "spinner": "spinner", "cancello": "cancelli", "bersaglio": "bersagli",
	"bumper": "bumper", "luce": "inserti", "trigger": "sensori"}
## pezzi fissi che si vedono nel fondo
const FISSI := ["muri", "elastici", "buche", "kickback", "piani", "fionde", "rampe"]
const Pacchetto := preload("pacchetto_cottura.gd")   # 0.37: controllo del pacchetto versionato

static func importa(desc: Dictionary, cartella: String) -> Dictionary:
	var rapporto := Pacchetto.verifica(cartella)
	if rapporto["livello"] == Pacchetto.ERRORE:
		return {"ok": false, "messaggio": "Importazione non riuscita.\n" + str(rapporto["testo"]), "rapporto": rapporto}
	var fj := cartella.path_join("play2d.json")
	if not FileAccess.file_exists(fj):
		return {"ok": false, "messaggio": "In questa cartella non c'è una cottura di VPX (manca play2d.json)"}
	var js = JSON.parse_string(FileAccess.get_file_as_string(fj))
	if not js is Dictionary or not js.get("inv_vp") is Array or (js["inv_vp"] as Array).size() != 16 or not js.get("parti") is Array:
		return {"ok": false, "messaggio": "play2d.json non è leggibile (esportazione troppo vecchia?): rifai la cottura"}
	var W := float(js.get("larghezza", 0))
	var H := float(js.get("altezza", 0))
	var vp := _inverti(js["inv_vp"])
	if vp.is_empty() or W <= 0.0 or H <= 0.0:
		return {"ok": false, "messaggio": "La telecamera della cottura non è valida: rifai la cottura"}
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var t_vpx: Vector2 = desc.get("vpx_tavolo", dim / MM)
	# angoli del tavolo nell'immagine
	var p00 := _px(vp, W, H, Vector2.ZERO)
	var p10 := _px(vp, W, H, Vector2(t_vpx.x, 0))
	var p01 := _px(vp, W, H, Vector2(0, t_vpx.y))
	var p11 := _px(vp, W, H, t_vpx)
	var largo_su := p10.x - p00.x
	var largo_giu := p11.x - p01.x
	if absf(largo_su - largo_giu) > 0.01 * absf(largo_su) or absf(p10.y - p00.y) > 2.0 or absf(p01.x - p00.x) > 2.0:
		return {"ok": false, "messaggio": "La cottura non è vista piatta dall'alto (il tavolo è in prospettiva): rifalla con il profilo «editor_dallalto»"}
	# pixel -> mm (vista dall'alto: trasformazione semplice, uguale in ogni punto)
	var asse_x := (p10 - p00) / dim.x            # pixel per ogni mm lungo x
	var asse_y := (p01 - p00) / dim.y
	var a_mm := Transform2D(asse_x, asse_y, p00).affine_inverse()
	var px_mm := asse_x.length()
	if not desc.get("immagini") is Dictionary:
		desc["immagini"] = {}
	var lib: Dictionary = desc["immagini"]
	var fatto := {"fondo": false, "sopra": false, "pallina": false, "molla": false}
	# 02/12: UNA sola soglia sopra/sotto la pallina per tutto: quella della cottura (play2d.json «soglia_sopra», 60 unità VPX = pallina 50 + 10),
	# la stessa dello strato «sopra», della mappa delle quote e delle immagini dei flasher e dei pezzi dello script
	desc["soglia_sopra"] = float(js.get("soglia_sopra", ImportaVPX.SOPRA_PALLINA))
	var ritaglio := Rect2i(Vector2i(p00.round()), Vector2i((p11 - p00).round()))
	# 1) fondo
	# (si salva dopo il punto 4: prima ci si sommano le luci sempre accese, es. l'illuminazione generale GI)
	var img := Image.load_from_file(cartella.path_join("fondo.png"))
	var fondo_img: Image = img.get_region(ritaglio) if img else null
	if fondo_img:
		fondo_img.convert(Image.FORMAT_RGBA8)
	# luci: cosa fa lo script del tavolo (sempre accese, lampeggianti, legate a un pezzo o a una situazione)
	var sl := LuciScriptVPX.analizza(PercorsiVPX.percorso_vpx(desc, "vpx_pack"))
	var luci_fondo := 0
	# 2) strato sopra la pallina
	desc["decorazioni"] = (desc.get("decorazioni", []) as Array).filter(func(de): return str(de.get("id", "")) != "cotto_sopra")
	img = Image.load_from_file(cartella.path_join("sopra.png")) if FileAccess.file_exists(cartella.path_join("sopra.png")) else null
	if img:
		var sopra := img.get_region(ritaglio)
		if sopra.get_used_rect().size != Vector2i.ZERO:
			lib["cotto_sopra"] = _png(_adatta(sopra, LATO_FONDO))
			desc["decorazioni"].append({"id": "cotto_sopra", "pos": dim * 0.5, "dim": dim, "angolo": 0.0, "sopra": true,
				"bloccata": true, "immagine": {"nome": "cotto_sopra", "modo": "sostituisce", "dim": dim}})
			fatto["sopra"] = true
	# 2b) immagini piatte di VPX (flasher: scritte e figurine sopra le luci, dischi, decorazioni). Il gioco 2D di VPX le
	# disegna dal vivo, quindi NON sono nel fondo cotto: si prendono dal tavolo in formato aperto (cartella pack).
	var grandi: Array = []               # 01/12: luci grandi (parete, lampi, battaglie, cartelli luminosi…)
	# R11A: timer e buche comandati dallo script (letti dal CORPO: stato dopo il caricamento, chi li accende e li spegne).
	# Va letto PRIMA delle luci: una luce scritta nel corpo di un timer (`fback.State = 1`) non resta spenta, segue il timer.
	var letto_timer := TimerScriptVPX.analizza(desc)
	TimerScriptVPX.aggancia(desc, letto_timer, false)      # silenzioso: le righe si stampano una volta sola (sotto)
	var flasher := _flasher(desc, dim, sl, grandi)
	# F1b (18/12/2026): i FLASHER VIVI (dati per disegnarli dallo stato vero dello script, come VUPIICS DrawFlashers)
	var flasher_vivi := _flasher_vivi(desc, cartella, vp, W, H, a_mm)
	var mec := MeccanicheScriptVPX.applica(desc)   # porte e decorazioni che girano, dallo script del tavolo
	# 3) pallina: prima l'immagine che il tavolo usa davvero (VPX: «ball image» o quella che lo script mette), poi la
	# pallina vera cotta nell'atlante, ultima la pallina d'acciaio generica dell'esportazione (palla.png)
	# v0.35 (D-030): l'atlante può avere più pagine (atlas.png, atlas_1.png…, ognuna al massimo 2048 × 2048)
	var pagine: Array = []
	for k in 64:
		var fp := cartella.path_join("atlas.png" if k == 0 else "atlas_%d.png" % k)
		if not FileAccess.file_exists(fp):
			break
		pagine.append(Image.load_from_file(fp))
	var atlante: Image = pagine[0] if not pagine.is_empty() else null
	var pal := _pallina(desc, js, cartella, pagine)
	if pal["img"] != null:
		lib["pallina"] = _png(pal["img"])
		desc["pallina_img"] = "pallina"
		fatto["pallina"] = true
		fatto["pallina_da"] = pal["da"]
	# 4) pezzi mobili dall'atlante
	var presi := {}
	var mancanti: Array = []
	var luci_ambiente := 0
	var immagini := 0
	if atlante:
		for p in js["parti"]:
			var tipo := str(p.get("tipo", ""))
			var nome := str(p.get("nome", ""))
			var fot: Array = p.get("fotogrammi", [])
			if fot.is_empty():
				continue
			var e := {}
			var chiave := ""
			var zona := Rect2()               # dove può stare l'immagine del pezzo (mm): taglia gli oggetti vicini
			if tipo == "lanciatore":
				e = desc.get("lancio", {})
				chiave = "lancio"
				var lp: Vector2 = e.get("pos", Vector2.ZERO)
				zona = Rect2(Vector2(lp.x - 20.0, lp.y - 40.0), Vector2(40.0, dim.y - lp.y + 60.0))
			elif tipo == "script":
				# 29/11 (punto C): pezzo che lo script mostra/nasconde (anche invisibile all'avvio): immagine «mostrato»
				chiave = "pezzi_script"
				e = {"id": nome, "nome": nome, "mostra_nascondi": bool(p.get("mostra_nascondi", true)),
					"con_paletta": bool(p.get("con_paletta", false))}
				zona = Rect2(Vector2(-1e5, -1e5), Vector2(2e5, 2e5))
			elif tipo == "script_rot":
				# 0.37 (01/12): immagini del giro di un pezzo che lo script gira «in profondità» (RotX/RotY), una ogni 30°:
				# le usa l'immagine sul piano che gira a fotogrammi (AzioniScriptVPX); F1a: anche lo stato vivo
				chiave = "pezzi_script"
				e = {"id": nome + "_giri", "nome": nome, "giri": true,
					"mostra_nascondi": bool(p.get("mostra_nascondi", true)),
					"con_paletta": bool(p.get("con_paletta", false)),
					"giro": str(p.get("proprieta_giro", ""))}
				zona = Rect2(Vector2(-1e5, -1e5), Vector2(2e5, 2e5))
			elif TIPI.has(tipo):
				chiave = TIPI[tipo]
				e = _trova(desc, chiave, nome)
				if e.is_empty():
					if chiave == "inserti":
						# luci grandi d'ambiente (GI) e lampi: il convertitore non le prende. Se lo script le tiene SEMPRE
						# accese (es. «GiOn» all'inizio della partita) si sommano una volta per tutte al fondo.
						# VERA disegnata da Godot (si spegne senza palline, nel tilt, a fine partita; effetti), non più
						# dipinta nel fondo. GI_NEL_FONDO = true rimette il modo di prima.
						if fondo_img and sl["accese"].has(nome.to_lower()) and not GI_NEL_FONDO \
								and _luce_grande(desc, nome, fot, pagine, a_mm, px_mm, sl, grandi):
							grandi[-1]["luce_modo"] = "gi"
							grandi[-1]["gi"] = true
						elif fondo_img and sl["accese"].has(nome.to_lower()):
							for q in fot.slice(0, 1):
								_somma(fondo_img, _pagina(pagine, q), q, Vector2i(int(q.get("x", 0)), int(q.get("y", 0))) - ritaglio.position)
							luci_fondo += 1
						elif fondo_img and _luce_grande(desc, nome, fot, pagine, a_mm, px_mm, sl, grandi):
							pass
						else:
							luci_ambiente += 1
					else:
						mancanti.append(nome)
					continue
				zona = _zona(chiave, e)
			else:
				continue                      # palla: già presa da palla.png
			var valori: Array = fot.map(func(q): return float(q.get("valore", 0.0)))
			var fs := _normalizza(tipo, valori)
			if tipo == "script_rot":
				fs = valori.map(func(x): return fposmod(float(x) / 360.0, 1.0))
				e["angoli"] = valori.duplicate()
			if tipo == "flipper" and e.get("vpx_angoli") is Vector2:
				# 0 = riposo, 1 = alzata, dagli angoli veri di VPX: l'esportazione mette le immagini in ordine di angolo,
				# che per la paletta sinistra è dall'alzata al riposo (era al contrario)
				var va: Vector2 = e["vpx_angoli"]
				if absf(va.y - va.x) > 0.1:
					fs = valori.map(func(x): return clampf((wrapf(rad_to_deg(float(x)) - va.x, -180.0, 180.0)) / (va.y - va.x), 0.0, 1.0))
			var c := {"f": [], "img": [], "rect": [], "ciclico": tipo == "spinner"}
			for i in fot.size():
				var q: Dictionary = fot[i]
				var w := int(q.get("w", 0))
				var h := int(q.get("h", 0))
				if w <= 0 or h <= 0:
					if tipo == "trigger" or tipo == "script_rot":
						# stato senza niente da mostrare (rollover tutto giù): fotogramma vuoto, non si disegna
						c["f"].append(fs[i])
						c["img"].append("")
						c["rect"].append(Rect2())
					continue
				var at: Image = _pagina(pagine, q)
				if at == null:
					continue
				var reg := Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h)
				var pezzo := at.get_region(reg)
				# solo la parte che sta nella zona del pezzo (l'esportazione a volte prende anche un oggetto vicino)
				var o := Vector2(float(q.get("x", 0)), float(q.get("y", 0)))
				var z0 := (a_mm.affine_inverse() * zona.position) - o
				var z1 := (a_mm.affine_inverse() * zona.end) - o
				var taglio := Rect2i(Vector2i(z0.min(z1).floor()), Vector2i((z0.max(z1) - z0.min(z1)).ceil())).intersection(Rect2i(0, 0, w, h))
				if taglio.size.x <= 0 or taglio.size.y <= 0:
					continue
				pezzo = pezzo.get_region(taglio)
				var usato := pezzo.get_used_rect()
				if usato.size.x <= 0 or usato.size.y <= 0:
					continue
				pezzo = pezzo.get_region(usato)
				var alto_sx := o + Vector2(taglio.position + usato.position)
				var n_img := "c_%s_%s_%d" % [chiave, str(e.get("id", nome)), i]
				lib[n_img] = _png(pezzo)
				c["f"].append(fs[i])
				c["img"].append(n_img)
				c["rect"].append(Rect2(a_mm * alto_sx, Vector2(usato.size) / px_mm))
				immagini += 1
				if q.get("perno") is Array and str(q.get("modo", "")) != "":
					# v0.35 (D-030): una sola immagine, mossa dal gioco attorno al perno vero della cottura
					c["modo"] = str(q["modo"])
					c["perno"] = a_mm * Vector2(float(q["perno"][0]), float(q["perno"][1]))
					c["valore"] = float(q.get("valore", 0.0))
					c["scala_min"] = float(q.get("scala_min", 0.02))
					if q.get("asse") is Array:
						c["asse"] = (a_mm.basis_xform(Vector2(float(q["asse"][0]), float(q["asse"][1])))).normalized()
			if (c["img"] as Array).is_empty() or ((c["img"] as Array).all(func(x): return str(x) == "")):
				continue
			if tipo == "trigger":
				# animazione del rollover (play2d.json «animazione»): quanto scende (unità VPX) e a che velocità (unità/ms)
				var an: Dictionary = p.get("animazione", {}) if p.get("animazione") is Dictionary else {}
				c["limite"] = maxf(0.001, absf(float(an.get("limite", 0.0))))
				c["velocita"] = maxf(0.001, float(an.get("velocita", 0.0)))
			e["cotto"] = c
			if chiave == "pezzi_script":
				if not desc.get("pezzi_script") is Array:
					desc["pezzi_script"] = []
				desc["pezzi_script"] = (desc["pezzi_script"] as Array).filter(func(q): return str(q.get("nome", "")) != nome or bool(q.get("giri", false)) != bool(e.get("giri", false)))
				desc["pezzi_script"].append(e)
			if chiave == "inserti":
				e["luce_cotta"] = true        # immagine della luce accesa: si somma al fondo (come la luce vera)
				LuciScriptVPX.applica(e, nome, sl, desc)
			presi[chiave] = int(presi.get(chiave, 0)) + 1
	TimerScriptVPX.aggancia(desc, letto_timer, false)      # ora ci sono gli inserti: le luci dei timer si agganciano
	# 01/12: le immagini delle luci grandi di prima si tolgono (reimportazione) e si mettono quelle nuove
	for v in desc.get("luci_grandi", []):
		lib.erase(str(v.get("img", "")))
	desc["luci_grandi"] = grandi
	for v in grandi:
		lib[str(v["img"])] = v["_png"]
		v.erase("_png")
	if fondo_img:
		lib["fondo_tavolo"] = _png(_adatta(fondo_img, LATO_FONDO))
		desc["fondo"] = "fondo_tavolo"
		fatto["fondo"] = true
	# 4a) informazioni per l'editor scritte dalla cottura (editor2d.json, file a parte: il gioco 2D di VPX non lo legge)
	var info := _info_editor(desc, cartella)
	# R8H (06/12): SEQUENZE DI LUCI del tavolo (i pezzi «lightseq» di VPX): quali luci animano e quando partono
	# (attesa, tilt, effetti delle regole). Il comportamento delle animazioni è in grafica/sequenze_luci.gd.
	var sq := SequenzeScriptVPX.analizza(PercorsiVPX.percorso_vpx(desc, "vpx_pack"), desc)
	if (sq["sequenze"] as Array).is_empty():
		desc.erase("sequenze_luci")
	else:
		desc["sequenze_luci"] = sq["sequenze"]
	# cottura ci aveva tolto sotto le immagini dei pezzi dello script nascosti all'avvio (vedi _restituisci_sopra)
	var sopra_rimessi := _restituisci_sopra(desc, cartella, js, pagine, ritaglio)
	if sopra_rimessi > 0:
		info["messaggio"] = str(info.get("messaggio", "")) + " Strato sopra la pallina: %d punti rimessi (la cottura li aveva tolti sotto pezzi dello script nascosti all'avvio)." % sopra_rimessi
	# 02/12: mappa delle QUOTE (altezza del pezzo visibile in ogni punto): la pallina del motore VPX si disegna sopra lo strato «sopra» e
	# resta nascosta solo dove un pezzo sta più in alto di lei (vedi _mappa_quota)
	var quota_ok := _mappa_quota(desc, cartella, js, ritaglio)
	# R7: si dice CHIARO cosa è cambiato per la pallina sotto le plastiche trasparenti (questa frase finisce nel diario)
	if desc.get("trasparenza_mappa") is Dictionary:
		var tm: Dictionary = desc["trasparenza_mappa"]
		info["messaggio"] = str(info.get("messaggio", "")) + " Plastiche trasparenti (cottura nuova): %d punti con una plastica sopra la parte solida (%d pezzi nella cottura, %d punti dichiarati) e %d punti coperti da qualcosa che non è una plastica nota. La pallina che sta SOTTO una plastica ma SOPRA la parte solida ora si vede al valore di trasparenza (es. opacità 0,70 = 30 %%)." % [
			int(tm.get("pixel", 0)), int(tm.get("pezzi", 0)), int(tm.get("pixel_cottura", 0)), int(tm.get("coperti", 0))]
	if FileAccess.file_exists(cartella.path_join("editor2d.json")):
		desc["vpx_cottura"] = cartella         # 0.36: il motore VPX (TavoloVPX) si costruisce da qui
	ImportaVPX.aggiorna_mezze(desc)           # tavoli importati prima del 28/11: rampe larghe come in VPX
	# 4b) tabellone: lo schienale del tavolo VPX (.directb2s) se c'è, altrimenti resta quello dell'editor
	var tab_msg := ""
	var b2s := ImportaTabellone.cerca([PercorsiVPX.percorso_vpx(desc, "vpx_pack"), cartella])
	if b2s != "":
		var rt := ImportaTabellone.metti(desc, ImportaTabellone.leggi(b2s), b2s.get_file())
		tab_msg = " Tabellone: %s." % ("schienale «%s»" % b2s.get_file() if rt["ok"] else "schienale illeggibile, resta quello che c'è")
	else:
		# R8A: senza schienale resta quello che il tavolo ha già (lo sfondo del pack importato con le forme, se c'è)
		tab_msg = " Tabellone: nessuno schienale (.directb2s) del tavolo, resta quello che c'è (lo sfondo del pack, se importato)."
	# 5) pezzi fissi: si vedono nel fondo, qui resta la fisica
	var fissi := 0
	if fatto["fondo"]:
		for k in FISSI:
			for e in desc.get(k, []):
				if e is Dictionary and str(e.get("id", "")) != "sponda":
					e["solo_fisica"] = true
					fissi += 1
		desc["grafica_cotta"] = true
		desc["aspetto"] = "piatto"        # vista dall'alto vera: niente spostamenti del finto 3D sopra le immagini
	var parti: Array = []
	for k in presi:
		parti.append("%d %s" % [presi[k], SchedeEditor.scheda(k).get("breve", SchedeEditor.scheda(k).get("nome", k)).to_lower() if k != "lancio" else "molla"])
	var msg := "Grafica cotta importata: %s%s%s; %s (%d immagini). %d pezzi fissi ora «solo fisica» (si vedono nel fondo)." % [
		"fondo" if fatto["fondo"] else "SENZA fondo", ", strato sopra la pallina" if fatto["sopra"] else "",
		", pallina" if fatto["pallina"] else "", ", ".join(parti) if not parti.is_empty() else "nessun pezzo mobile", immagini, fissi]
	if flasher > 0:
		msg += " %d immagini piatte (flasher) come decorazioni." % flasher
	if fatto["pallina"]:
		msg += " Pallina: %s." % fatto["pallina_da"]
	var cl := LuciScriptVPX.conta(desc)
	msg += " Luci: %d con la loro regola dallo script (%s) e %d governate dalla regola multiball (contatore del blocco, jackpot, super jackpot%s), %d da rifare nei mattoncini." % [cl["con_regola"], cl["riassunto"], int(cl.get("governate", 0)), (": " + str(cl.get("riassunto_governate", ""))) if int(cl.get("governate", 0)) > 0 else "", cl["senza"]]
	if luci_fondo > 0:
		msg += " %d luci sempre accese (illuminazione generale) messe nel fondo." % luci_fondo
	if not grandi.is_empty():
		msg += " %d luci grandi (parete, lampi, luci delle situazioni) con la loro immagine." % grandi.size()
	msg += " " + SequenzeScriptVPX.riassunto(desc)
	if luci_ambiente > 0:
		msg += " %d luci d'ambiente o lampi non usate (non sono luci del piano)." % luci_ambiente
	if int(mec["porte"]) + int(mec["girano"]) + int(mec.get("magneti", 0)) + int(mec.get("piatti", 0)) > 0:
		msg += " Dallo script: %d porte che si aprono da sole, %d decorazioni che girano, %d magneti, %d piatti rotanti." % [
			mec["porte"], mec["girano"], mec.get("magneti", 0), mec.get("piatti", 0)]
	if not (mec.get("magneti_da_fare", []) as Array).is_empty() or not (mec.get("piatti_da_fare", []) as Array).is_empty():
		msg += " DA FARE: " + "; ".join((mec.get("magneti_da_fare", []) as Array) + (mec.get("piatti_da_fare", []) as Array)) + "."
	msg += tab_msg
	msg += " " + Pacchetto.breve(rapporto)
	if str(info.get("messaggio", "")) != "":
		msg += " " + str(info["messaggio"])
	if not mancanti.is_empty():
		msg += " Non trovati nel tavolo (%d): %s." % [mancanti.size(), ", ".join(mancanti.slice(0, 8)) + ("…" if mancanti.size() > 8 else "")]
	# G6 (a-1/a-7, 03/12): cambi di STATO dei pezzi riconosciuti nello script (collisione, abbassato, rotazione, altezza):
	# quanti il motore li rifà da solo (regola d'evento) e quanti restano da rifare con le regole dell'editor
	if desc.get("vpx_script") is Dictionary:
		var stati: Array = (desc["vpx_script"] as Dictionary).get("stati_pezzi", [])
		if not stati.is_empty():
			var agganciati := 0
			for i in stati.size():
				if ScriptVPX.agganciata(i, stati):
					agganciati += 1
			msg += " Stato dei pezzi dallo script: %d cambi (%d agganciati al motore, %d da rifare con le regole)." % [
				stati.size(), agganciati, stati.size() - agganciati]
	# 01/12 (scaletta passo 1): CENSIMENTO del tavolo originale, pezzo per pezzo: niente scartato in silenzio
	var cotti := {}
	for q in js["parti"]:
		cotti[str(q.get("nome", "")).to_lower()] = true
	var cens := CensimentoVPX.analizza(PercorsiVPX.percorso_vpx(desc, "vpx_pack"), desc, cotti)
	desc["censimento_vpx"] = {"conta": cens["conta"], "mancanti": cens["mancanti"]}
	if not (cens["voci"] as Array).is_empty():
		msg += " " + CensimentoVPX.riga(cens)
		if not (cens["mancanti"] as Array).is_empty():
			msg += " MANCANO: " + "; ".join((cens["mancanti"] as Array).slice(0, 6)) + ("…" if (cens["mancanti"] as Array).size() > 6 else "") + "."
	return {"ok": fatto["fondo"], "messaggio": msg if fatto["fondo"] else "Manca fondo.png: " + msg, "presi": presi,
		"mancanti": mancanti, "immagini": immagini, "fissi": fissi, "luci": cl, "luci_fondo": luci_fondo,
		"tabellone": b2s, "pallina_da": str(fatto.get("pallina_da", "")), "rapporto": rapporto, "censimento": cens}

## 02/12 — STRATO «SOPRA» COMPLETO. La cottura (sopra.png) mette nello strato sopra la pallina tutto ciò che sta più in alto della soglia
## (play2d.json «soglia_sopra»), ma poi lo CANCELLA sotto ogni immagine di pezzo mobile, anche sotto le immagini dei pezzi dello script che
## all'avvio sono NASCOSTI (es. il riflesso «Fspot», 341 × 309 px, mostrato solo quando la buca viene colpita): lì il disco beige alto 220 e le
## sue pareti sparivano dallo strato sopra e la pallina passava SOPRA. Qui si rifà la scelta dall'altezza vera: distanza.bin (distanza di ogni
## pixel dalla telecamera) + camera + inv_vp di play2d.json danno la quota del pezzo visibile in quel pixel (stessa formula del cuocitore: ricostruisce
## il vecchio strato sopra con 2 pixel di differenza su 630 mila), e dove la quota è sopra la soglia sotto un pezzo nascosto all'avvio si rimette l'alfa.
## I pezzi visibili all'avvio (palette, bumper, bersagli, pezzi dello script mostrati) restano come prima: lì l'immagine viva sostituisce quella cotta.
## Vale per ogni tavolo cotto con distanza.bin; senza, non cambia niente. Restituisce quanti pixel ha rimesso.
static func _restituisci_sopra(desc: Dictionary, cartella: String, js: Dictionary, pagine: Array, ritaglio: Rect2i) -> int:
	var f_dist := cartella.path_join("distanza.bin")
	var f_sopra := cartella.path_join("sopra.png")
	if not FileAccess.file_exists(f_dist) or not FileAccess.file_exists(f_sopra) or pagine.is_empty():
		return 0
	var cam = js.get("camera")
	var inv_a = js.get("inv_vp")
	var W := int(js.get("larghezza", 0))
	var H := int(js.get("altezza", 0))
	if not cam is Array or (cam as Array).size() != 3 or not inv_a is Array or (inv_a as Array).size() != 16 or W <= 0 or H <= 0:
		return 0
	# pezzi dello script nascosti all'avvio (stato letto dalla cottura in _info_editor)
	var nascosti := {}
	for e in desc.get("pezzi_script", []):
		if e is Dictionary and not bool(e.get("giri", false)) and e.has("visibile") and not bool(e["visibile"]):
			nascosti[str(e.get("nome", "")).to_lower()] = true
	if nascosti.is_empty():
		return 0
	var dist := FileAccess.get_file_as_bytes(f_dist).to_float32_array()
	if dist.size() != W * H:
		return 0
	var sopra := Image.load_from_file(f_sopra)
	if sopra == null or sopra.get_width() != W or sopra.get_height() != H:
		return 0
	sopra.convert(Image.FORMAT_RGBA8)
	var dati := sopra.get_data()
	var soglia := float(js.get("soglia_sopra", 60.0))
	var zv := float(js.get("z_vicino", 0.0))
	var banda := int(roundf(float(H) * float(js.get("fascia_alto", 0.0))))
	var m: Array = inv_a
	var cz := float(cam[2])
	var rimessi := 0
	for p in js.get("parti", []):
		if str(p.get("tipo", "")) != "script" or not nascosti.has(str(p.get("nome", "")).to_lower()):
			continue
		for q in p.get("fotogrammi", []):
			var w := int(q.get("w", 0))
			var h := int(q.get("h", 0))
			if w <= 0 or h <= 0:
				continue
			var at: Image = _pagina(pagine, q)
			if at == null:
				continue
			var pezzo := at.get_region(Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h))
			pezzo.convert(Image.FORMAT_RGBA8)
			var maschera := pezzo.get_data()
			var x0 := int(q.get("x", 0))
			var y0 := int(q.get("y", 0))
			for yy in h:
				var Y := y0 + yy
				if Y < banda or Y >= H:
					continue
				for xx in w:
					var X := x0 + xx
					if X < 0 or X >= W or maschera[(yy * w + xx) * 4 + 3] == 0:
						continue
					var i := (Y * W + X) * 4
					if dati[i + 3] != 0:
						continue
					var d := dist[Y * W + X]
					if d > 1.0e8:
						continue
					# quota del punto visto: camera + direzione del raggio × distanza (direzione = tra due profondità del pixel)
					var nx := (float(X) + 0.5) / float(W) * 2.0 - 1.0
					var ny := 1.0 - (float(Y) + 0.5) / float(H) * 2.0
					var a := _proietta_inv(m, nx, ny, zv)
					var b := _proietta_inv(m, nx, ny, zv + 0.5)
					var dir := (b - a).normalized()
					if cz + dir.z * d > soglia:
						dati[i + 3] = 255
						rimessi += 1
	if rimessi == 0:
		return 0
	var nuovo := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, dati)
	var taglio := nuovo.get_region(ritaglio)
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var lib: Dictionary = desc["immagini"]
	lib["cotto_sopra"] = _png(_adatta(taglio, LATO_FONDO))
	var ha_deco := false
	for de in desc.get("decorazioni", []):
		if str(de.get("id", "")) == "cotto_sopra":
			ha_deco = true
	if not ha_deco:
		desc["decorazioni"].append({"id": "cotto_sopra", "pos": dim * 0.5, "dim": dim, "angolo": 0.0, "sopra": true,
			"bloccata": true, "immagine": {"nome": "cotto_sopra", "modo": "sostituisce", "dim": dim}})
	return rimessi

## 02/12 — MAPPA DELLE QUOTE. Prima la pallina del motore VPX stava sempre SOTTO lo strato «sopra», anche quando in VPX corre SOPRA a una
## rampa (sulla rampa in alto a sinistra spariva). In VPX la pallina è nascosta nei punti dove la superficie visibile sta più in alto di lei.
## Qui si salva quell'altezza per ogni punto del tavolo (da distanza.bin + camera + inv_vp, come _restituisci_sopra), a metà risoluzione.
## R7 (05/12/2026): la cottura può avere anche `trasparenza.bin` (1 byte per pixel: 255 = sopra la parte solida non c'è niente,
## 1..254 = plastiche trasparenti con (1 − opacità) × 254, 0 = coperto da qualcosa che non è una plastica nota) e
## `distanza_opaca.bin` (distanza dalla camera delle sole superfici solide). Con quelle, la stessa immagine porta TRE dati per
## punto: R = quota del primo pezzo visibile, G = quota della parte solida sotto, B = trasparenza. La pallina che sta fra la
## parte solida e la plastica si vede al valore B/254 (VPX: attraverso la plastica si vede la pallina), quella sotto la parte
## solida resta nascosta come prima. Tavoli senza la chiave `trasparenza` in play2d.json: immagine in grigi come oggi, un byte
## per punto, nessun costo in più. Restituisce true se la mappa è stata creata.
const QUOTA_PASSO := 2
const QUOTA_UNITA := 2.0
static func _mappa_quota(desc: Dictionary, cartella: String, js: Dictionary, ritaglio: Rect2i) -> bool:
	var lib: Dictionary = desc["immagini"]
	lib.erase("cotto_quota")
	desc.erase("quota_mappa")
	desc.erase("trasparenza_mappa")
	var f_dist := cartella.path_join("distanza.bin")
	var cam = js.get("camera")
	var inv_a = js.get("inv_vp")
	var W := int(js.get("larghezza", 0))
	var H := int(js.get("altezza", 0))
	if not FileAccess.file_exists(f_dist) or not cam is Array or (cam as Array).size() != 3 or not inv_a is Array or (inv_a as Array).size() != 16 or W <= 0 or H <= 0:
		return false
	var dist := FileAccess.get_file_as_bytes(f_dist).to_float32_array()
	if dist.size() != W * H:
		return false
	# R7: plastiche trasparenti (due file facoltativi, dichiarati in play2d.json «trasparenza»). Se mancano o non tornano
	# con le misure dell'immagine si butta solo questo dato: la mappa resta quella di oggi.
	var tr: Dictionary = js["trasparenza"] if js.get("trasparenza") is Dictionary else {}
	var tr_bytes := PackedByteArray()
	var opaca := PackedFloat32Array()
	var f_tr := cartella.path_join(str(tr.get("file", ""))) if str(tr.get("file", "")) != "" else ""
	var f_op := cartella.path_join(str(tr.get("distanza_opaca", ""))) if str(tr.get("distanza_opaca", "")) != "" else ""
	if f_tr != "" and f_op != "" and FileAccess.file_exists(f_tr) and FileAccess.file_exists(f_op) and int(tr.get("byte_pixel", 1)) == 1:
		tr_bytes = FileAccess.get_file_as_bytes(f_tr)
		opaca = FileAccess.get_file_as_bytes(f_op).to_float32_array()
		if tr_bytes.size() != W * H or opaca.size() != W * H:
			tr_bytes = PackedByteArray()
			opaca = PackedFloat32Array()
	var con_plastiche := tr_bytes.size() == W * H and opaca.size() == W * H
	var zv := float(js.get("z_vicino", 0.0))
	var cz := float(cam[2])
	var m: Array = inv_a
	var w := ritaglio.size.x / QUOTA_PASSO
	var h := ritaglio.size.y / QUOTA_PASSO
	var dati := PackedByteArray()
	dati.resize(w * h * (3 if con_plastiche else 1))
	var plastici := 0
	var coperti := 0
	if con_plastiche:
		for v in tr_bytes:
			if v == 0:
				coperti += 1
			elif v < 255:
				plastici += 1
	for j in h:
		var Y := ritaglio.position.y + j * QUOTA_PASSO + QUOTA_PASSO / 2
		if Y < 0 or Y >= H:
			continue
		var ny := 1.0 - (float(Y) + 0.5) / float(H) * 2.0
		for i in w:
			var X := ritaglio.position.x + i * QUOTA_PASSO + QUOTA_PASSO / 2
			if X < 0 or X >= W:
				continue
			var p := Y * W + X
			var d := dist[p]
			if d > 1.0e8:
				if con_plastiche:
					dati[(j * w + i) * 3 + 2] = 255     # niente sopra: la pallina si vede
				continue
			var nx := (float(X) + 0.5) / float(W) * 2.0 - 1.0
			var a := _proietta_inv(m, nx, ny, zv)
			var b := _proietta_inv(m, nx, ny, zv + 0.5)
			var dz := (b - a).normalized().z
			var quota := cz + dz * d
			if not con_plastiche:
				dati[j * w + i] = clampi(int(roundf(quota / QUOTA_UNITA)), 0, 255)
				continue
			# quota della parte SOLIDA sotto (stessa formula, con la distanza delle sole superfici solide). Se in un punto
			# la cottura non dà una superficie solida, si usa la quota visibile: la regola torna quella di oggi, mai un buco.
			var dop := opaca[p]
			var quota_op := quota if dop > 1.0e8 else cz + dz * dop
			var k := (j * w + i) * 3
			dati[k] = clampi(int(roundf(quota / QUOTA_UNITA)), 0, 255)
			dati[k + 1] = clampi(int(roundf(quota_op / QUOTA_UNITA)), 0, 255)
			dati[k + 2] = tr_bytes[p]
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8 if con_plastiche else Image.FORMAT_L8, dati)
	lib["cotto_quota"] = Marshalls.raw_to_base64(img.save_png_to_buffer())
	desc["quota_mappa"] = {"unita": QUOTA_UNITA, "margine": 10.0, "soglia": float(js.get("soglia_sopra", 60.0))}
	if con_plastiche:
		desc["trasparenza_mappa"] = {"unita": QUOTA_UNITA, "byte_pixel": int(tr.get("byte_pixel", 1)),
			"pezzi": int(tr.get("pezzi", 0)), "pixel": plastici, "coperti": coperti,
			"pixel_cottura": int(tr.get("pixel", 0)), "file": str(tr.get("file", ""))}
	return true

## Punto del tavolo (x, y, z) di un pixel a una data profondità: vettore riga × matrice inversa (convenzione di VPX).
static func _proietta_inv(m: Array, nx: float, ny: float, nz: float) -> Vector3:
	var q: Array = [0.0, 0.0, 0.0, 0.0]
	for j in 4:
		q[j] = nx * float(m[j]) + ny * float(m[4 + j]) + nz * float(m[8 + j]) + float(m[12 + j])
	var w := float(q[3])
	return Vector3(float(q[0]) / w, float(q[1]) / w, float(q[2]) / w)

## TOLLERANZA DI VPX negli urti: il suo motore lascia passare la pallina in un varco più stretto di qualche centesimo
## di millimetro (risolve le piccole sovrapposizioni); il nostro è rigido. Con la stessa misura la pallina restava
## incastrata dove i progettisti di VPX hanno lasciato un varco «giusto giusto» (tavolo pilota: 49,9 unità per una
## pallina da 50). Si toglie 0,1 mm al raggio solo per gli urti: una differenza che non si vede.
const TOLLERANZA_VPX := 0.1

## R8B (04/12): salva nel tavolo i RITORNI fra buche riconosciuti dallo script di VPX. Formato: desc["ritorni"] =
## [{"da": id buca d'ingresso, "a": id buca d'uscita, "tempo": s, "angolo": °, "forza": mm/s, "inclinazione": °,
##   "fonte": "script", "vpx": [nome VPX d'ingresso, nome VPX d'uscita]}]. Solo i ritorni con TUTTE E DUE le buche già
## importate come pezzi dell'editor (dalla R8B le buche dei ritorni si importano come kicker).
static func _salva_ritorni(desc: Dictionary) -> void:
	var da_script: Dictionary = {}
	if desc.get("vpx_script") is Dictionary:
		da_script = (desc["vpx_script"] as Dictionary).get("ritorni", {})
	var out: Array = []
	if da_script.is_empty():
		desc["ritorni"] = out
		return
	var buca_di_vpx := {}
	for bu in desc.get("buche", []):
		if str(bu.get("vpx", "")) != "":
			buca_di_vpx[str(bu["vpx"]).to_lower()] = bu
	for chi in da_script:
		var r: Dictionary = da_script[chi]
		var entrata: Dictionary = buca_di_vpx.get(str(chi).to_lower(), {})
		var uscita: Dictionary = buca_di_vpx.get(str(r.get("a", "")).to_lower(), {})
		if entrata.is_empty() or uscita.is_empty():
			continue
		var k: Array = r.get("kick", [0.0, 0.0, 0.0])
		out.append({
			"da": str(entrata["id"]), "a": str(uscita["id"]),
			"tempo": float(r.get("tempo_ms", 0)) / 1000.0,
			"angolo": float(k[0]) if k.size() > 0 else 0.0,
			"forza": float(k[1]) * 0.53975 * 100.0 if k.size() > 1 else 0.0,
			"inclinazione": float(k[2]) if k.size() > 2 else 0.0,
			"multiball": int(r.get("multiball", 0)),
			"fonte": "script",
			"vpx": [str(chi).to_lower(), str(r.get("a", "")).to_lower()],
		})
	desc["ritorni"] = out

## Legge editor2d.json (scritto dalla cottura): misura vera della pallina (anche se la decide lo script) e forme esatte
## degli urti di VPX (salvate nel tavolo per i controlli e le ricostruzioni). Senza il file non cambia niente.
static func _info_editor(desc: Dictionary, cartella: String) -> Dictionary:
	var f := cartella.path_join("editor2d.json")
	if not FileAccess.file_exists(f):
		return {"messaggio": "(cottura senza informazioni per l'editor: rifalla con il VPX aggiornato per la fisica esatta)"}
	var j = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not j is Dictionary:
		return {"messaggio": "(editor2d.json illeggibile)"}
	# 29/11 (punto C): stato all'avvio e proprietà dei pezzi dello script (Visible / IsDropped / Collidable)
	var per_nome := {}
	for q in j.get("pezzi_script", []):
		per_nome[str(q.get("nome", "")).to_lower()] = q
	for e in desc.get("pezzi_script", []):
		var q: Dictionary = per_nome.get(str(e.get("nome", "")).to_lower(), {})
		for k in ["proprieta", "visibile", "abbassato", "solido"]:
			if q.has(k):
				e[k] = q[k]
	# («Height») decide se l'immagine sta sopra o sotto la pallina, come per le altre immagini piatte (SOPRA_PALLINA)
	# 02/12: per OGNI tipo di pezzo (non solo i flasher) la quota più alta che ha in VPX: flasher «Height», primitiva «Z», rampa la maggiore tra
	# «HeightBottom» e «HeightTop», muro «HeightTop», gomma e altri «Height»
	var alt_flasher := {}
	for q in j.get("elementi", []):
		if q is Dictionary and q.get("proprieta") is Dictionary:
			var pr: Dictionary = q["proprieta"]
			var quota := 0.0
			match str(q.get("tipo", "")):
				"flasher", "gomma", "decalcomania", "testo", "paletta", "cancello", "spinner":
					quota = float(pr.get("Height", 0.0))
				"primitiva":
					quota = float(pr.get("Z", 0.0))
				"rampa":
					quota = maxf(float(pr.get("HeightBottom", 0.0)), float(pr.get("HeightTop", 0.0)))
				"muro":
					quota = maxf(float(pr.get("HeightBottom", 0.0)), float(pr.get("HeightTop", 0.0)))
				_:
					continue
			alt_flasher[str(q.get("nome", "")).to_lower()] = quota
	for e in desc.get("pezzi_script", []):
		var kn := str(e.get("nome", "")).to_lower()
		if alt_flasher.has(kn):
			e["altezza_vpx"] = alt_flasher[kn]
	luci_vpx(desc, j)
	MaschereLuci.genera(desc)              # 01/12: luci disegnate da Godot con la mappa delle luci di VPX
	# 01/12: motore VPX e regole dello script DENTRO il tavolo (vale anche esportato, senza le cartelle del PC)
	desc["vpx_motore"] = CaricaVPX.impacchetta(j)
	desc["vpx_script"] = ScriptVPX.analizza(PercorsiVPX.percorso_vpx(desc, "vpx_pack"))
	# R8B (04/12): i RITORNI fra buche riconosciuti nello script si SALVANO nel tavolo (prima si rileggevano dallo script
	# a ogni partita). Le due buche del ritorno ora sono pezzi veri del tavolo (ImportaVPX le importa come kicker).
	_salva_ritorni(desc)
	# 0.37 (01/12, IMP-001): pezzi dello script → immagini sul piano con le azioni dell'editor (mostra, appare, gira…)
	var az := AzioniScriptVPX.applica(desc)
	# R11A: le decorazioni dei pezzi dello script sono nate adesso: si aggancia di nuovo (idempotente) e si stampa UNA volta
	# cosa lo script comanda davvero (timer accesi/spenti, pezzi che girano solo accesi, luci che li seguono, buche abilitate)
	var tm := TimerScriptVPX.aggancia(desc, TimerScriptVPX.analizza(desc))
	var r := float((j.get("pallina", {}) as Dictionary).get("raggio", 25.0)) * MM
	desc["raggio_pallina"] = maxf(5.0, r - TOLLERANZA_VPX)
	desc["raggio_pallina_vpx"] = r
	var urti: Array = j.get("urti", []) if j.get("urti") is Array else []
	var stretti := varchi_stretti(urti, r)
	desc["vpx_varchi_stretti"] = stretti
	# v0.35: parametri fisici veri del tavolo (cottura formato 2) e misure dei tiri giocati in VPX (misura2d.json)
	var fv := MisuraFisicaVPX.applica(desc, cartella, j)
	var msg := "Pezzi dello script: %d diventati immagini con le azioni dell'editor, %d fermi (elenco nel diario). " % [az["riconosciuti"], (az["fermi"] as Array).size()]
	if int(tm["timer"]) + int(tm["buche"]) > 0:
		msg += "Comandati dallo script: %d timer (%d immagini girano solo col timer acceso, %d luci lo seguono) e %d buche abilitate/spente dallo script. " % [
			int(tm["timer"]), int(tm["gira"]), int(tm["luci"]), int(tm["buche"])]
	if not (tm["non_agganciate"] as Array).is_empty():
		msg += "DA FARE (comandi dello script non agganciati, %d): %s. " % [(tm["non_agganciate"] as Array).size(),
			"; ".join(PackedStringArray((tm["non_agganciate"] as Array).slice(0, 6)))]
	desc["vpx_azioni_fermi"] = az["fermi"]
	msg += "Fisica da VPX: pallina %.2f mm di raggio (come in VPX), %d forme di urto lette, %d varchi «giusti giusti» resi passabili come in VPX." % [r, urti.size(), stretti.size()]
	if int(fv["palette"]) > 0:
		msg += " %d palette con i loro angoli veri." % fv["palette"]
	if bool(fv["misura"]):
		msg += " Misura dei tiri in VPX usata: gravità %d mm/s², movimento vero delle palette, %d bumper e %d fionde con la loro spinta." % [int(fv["gravita"]), fv["bumper"], fv["fionde"]]
	if int(fv.get("passa", 0)) > 0:
		msg += " %d muri che in VPX la pallina non tocca (troppo bassi o sospesi): senza collisione." % fv["passa"]
	if int(fv.get("kicker", 0)) > 0:
		msg += " %d kicker con l'uscita misurata." % fv["kicker"]
	# R4 (03/12/2026): misura dei tiri mancante → lo si dice CHIARO (e questa frase finisce nel diario del progetto, che
	# scrive il messaggio di ogni comando): la gravità misurata, il movimento vero delle palette e le spinte misurate di
	# bumper e fionde NON entrano nel tavolo. Se una misura sta in una cartella vicina (nome con «misura») si indica e
	# basta: non si carica da sola, perché la misura deve essere quella della cottura giusta.
	if bool(fv.get("misura_mancante", false)):
		msg += " ATTENZIONE: manca la misura dei tiri fatta in VPX (misura2d.json non c'è nella cartella «%s»): senza quel file nel tavolo NON entrano la gravità misurata, il movimento vero delle palette e la spinta misurata di bumper e fionde (valgono i valori della cottura). Grafica e forme d'urto non c'entrano, niente è rovinato: la misura si può aggiungere dopo con «Aggiorna da cottura» (VPC_VPCommunity/misura_2d.py)." % cartella
		var vicina := str(fv.get("misura_vicina", ""))
		if vicina != "":
			msg += " Trovata in «%s»: copiala nella cartella della cottura (non si carica da sola)." % vicina
	return {"urti": urti.size(), "raggio": r, "stretti": stretti, "fisica": fv, "messaggio": msg}

## Varchi tra due pezzi diversi, all'altezza della pallina sul piano, più stretti della pallina ma entro la tolleranza
## di VPX: [centro (mm), larghezza (mm), pezzo A, pezzo B]. Solo linee e cerchi (le pareti verticali del piano).
static func varchi_stretti(urti: Array, r_mm: float) -> Array:
	var seg: Array = []               # [a, b, nome] in mm; i cerchi come punto con raggio
	var cer: Array = []
	var alto := 2.0 * r_mm / MM       # unità VPX: la pallina sul piano va da 0 a 2r
	for u in urti:
		if not u is Dictionary:
			continue
		var z: Array = u.get("z", [0, 0])
		if z.size() < 2 or float(z[0]) > alto * 0.9 or float(z[1]) < 1.0:
			continue
		var p: Array = u.get("p", [])
		match str(u.get("tipo", "")):
			"linea", "fionda":
				if p.size() >= 4:
					seg.append([Vector2(float(p[0]), float(p[1])) * MM, Vector2(float(p[2]), float(p[3])) * MM, str(u.get("parte", ""))])
			"cerchio":
				if p.size() >= 3:
					cer.append([Vector2(float(p[0]), float(p[1])) * MM, float(p[2]) * MM, str(u.get("parte", ""))])
	var out: Array = []
	var visti := {}
	var d_min := 2.0 * r_mm - 2.0 * TOLLERANZA_VPX - 0.05
	var d_max := 2.0 * r_mm
	for i in seg.size():
		for k in range(i + 1, seg.size()):
			if seg[i][2] == seg[k][2]:
				continue
			var dd := _dist_seg(seg[i][0], seg[i][1], seg[k][0], seg[k][1])
			if dd[0] >= d_min and dd[0] < d_max:
				var chiave := "%s|%s" % [seg[i][2], seg[k][2]]
				if not visti.has(chiave):
					visti[chiave] = true
					out.append([dd[1], dd[0], seg[i][2], seg[k][2]])
	return out

## Distanza minima tra due segmenti e punto di mezzo del varco.
static func _dist_seg(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array:
	var best := INF
	var mid := Vector2.ZERO
	for q in [[a, c, d], [b, c, d], [c, a, b], [d, a, b]]:
		var p: Vector2 = Geometry2D.get_closest_point_to_segment(q[0], q[1], q[2])
		var l: float = p.distance_to(q[0])
		if l < best:
			best = l
			mid = (p + Vector2(q[0])) * 0.5
	return [best, mid]

## Pallina: {"img": Image o null, "da": da dove}. Ordine: immagine del tavolo VPX (cartella pack) → pallina vera cotta
## (atlante, tipo «palla») → palla.png (pallina d'acciaio generica dell'esportazione).
## Pagina dell'atlante di un fotogramma (cotture vecchie: una pagina sola).
static func _pagina(pagine: Array, q: Dictionary) -> Image:
	var k := int(q.get("pagina", 0))
	return pagine[k] if k >= 0 and k < pagine.size() else null

static func _pallina(desc: Dictionary, js: Dictionary, cartella: String, pagine: Array) -> Dictionary:
	var pack := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
	var nome := LuciScriptVPX.immagine_pallina(pack)
	if nome != "":
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			var f := pack.path_join("images").path_join(nome + "." + est)
			if FileAccess.file_exists(f):
				var im := Image.load_from_file(f)
				if im:
					return {"img": _disco(im, 128), "da": "immagine «%s» del tavolo" % nome}
	for p in js.get("parti", []):
		if str(p.get("tipo", "")) == "palla" and not (p.get("fotogrammi", []) as Array).is_empty():
			var q: Dictionary = p["fotogrammi"][0]
			var at: Image = _pagina(pagine, q)
			if at:
				var w := int(q.get("w", 0))
				var h := int(q.get("h", 0))
				if w > 4 and h > 4:
					var reg := Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h)
					return {"img": _disco(at.get_region(reg), 128), "da": "pallina vera cotta da VPX"}
	if FileAccess.file_exists(cartella.path_join("palla.png")):
		var im2 := Image.load_from_file(cartella.path_join("palla.png"))
		if im2:
			return {"img": im2, "da": "pallina d'acciaio generica (il tavolo non ne ha una sua)"}
	return {"img": null, "da": ""}

## Immagine quadrata → pallina rotonda di lato n px con il bordo morbido (fuori dal cerchio trasparente).
static func _disco(src: Image, n: int) -> Image:
	var im := src.duplicate() as Image
	im.convert(Image.FORMAT_RGBA8)
	var lato := mini(im.get_width(), im.get_height())
	im = im.get_region(Rect2i((im.get_width() - lato) / 2, (im.get_height() - lato) / 2, lato, lato))
	im.resize(n, n, Image.INTERPOLATE_LANCZOS)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length() / (n * 0.5)
			var col := im.get_pixel(x, y)
			col.a *= clampf((1.0 - d) * n * 0.5, 0.0, 1.0)
			im.set_pixel(x, y, col)
	return im

## Somma (come una luce: colore × trasparenza) un fotogramma dell'atlante al fondo, nel punto `dove` (pixel del fondo).
static func _somma(fondo: Image, atlante: Image, q: Dictionary, dove: Vector2i) -> void:
	var w := int(q.get("w", 0))
	var h := int(q.get("h", 0))
	if w <= 0 or h <= 0:
		return
	var reg := Rect2i(int(roundf(float(q["u0"]) * atlante.get_width())), int(roundf(float(q["v0"]) * atlante.get_height())), w, h)
	var dst := Rect2i(dove, Vector2i(w, h)).intersection(Rect2i(Vector2i.ZERO, fondo.get_size()))
	if dst.size.x <= 0 or dst.size.y <= 0:
		return
	var pezzo := atlante.get_region(Rect2i(reg.position + dst.position - dove, dst.size))
	pezzo.convert(Image.FORMAT_RGBA8)
	var base := fondo.get_region(dst)
	var a := pezzo.get_data()
	var b := base.get_data()
	var i := 0
	while i < a.size():
		var al := a[i + 3]
		if al > 0:
			b[i] = mini(255, b[i] + (a[i] * al) / 255)
			b[i + 1] = mini(255, b[i + 1] + (a[i + 1] * al) / 255)
			b[i + 2] = mini(255, b[i + 2] + (a[i + 2] * al) / 255)
		i += 4
	fondo.blit_rect(Image.create_from_data(dst.size.x, dst.size.y, false, Image.FORMAT_RGBA8, b), Rect2i(Vector2i.ZERO, dst.size), dst.position)

## Flasher visibili del tavolo VPX (cartella pack ricordata dal convertitore) → decorazioni con la loro immagine:
## sotto la pallina se stanno sul piano, «sopra» se sono più alte della pallina. Saltati: ombre della pallina, flasher
## luminosi (si sommano alla luce: li accende lo script), fuori dal tavolo, senza immagine. Restituisce quanti.
static func _flasher(desc: Dictionary, dim: Vector2, sl := {}, grandi: Array = []) -> int:
	desc["decorazioni"] = (desc.get("decorazioni", []) as Array).filter(func(de): return not bool(de.get("da_flasher", false)))
	var pack := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
	var dp := pack.path_join("parts")
	if pack == "" or not DirAccess.dir_exists_absolute(dp):
		return 0
	var lib: Dictionary = desc["immagini"]
	var n := 0
	for f in DirAccess.get_files_at(dp):
		if f.get_extension() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
		if not p is Dictionary or str(p.get("$type", "")) != "flasher" or not bool(p.get("visible", true)):
			continue
		var nome := f.get_basename()
		var im := str(p.get("image", ""))
		var luminoso := bool(p.get("add_blend", false))
		# 01/12: un flasher LUMINOSO che lo script mostra in una situazione (es. «mission.Visible = 1» quando parte una
		# battaglia) diventa una luce grande con la sua immagine, accesa dalla stessa regola
		if luminoso and not (sl.get("routine", {}) as Dictionary).has(nome.to_lower()):
			continue
		if im == "" or "shadow" in nome.to_lower():
			continue
		var pv := ImportaVPX._punti(p)
		var r := ImportaVPX._box(pv)
		if r.size.x < 2.0 or r.size.y < 2.0 or not Rect2(Vector2.ZERO, dim).has_point(r.get_center()):
			continue
		var file := ""
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			if FileAccess.file_exists(pack.path_join("images").path_join(im + "." + est)):
				file = pack.path_join("images").path_join(im + "." + est)
				break
		if file == "":
			continue
		var dati := PittorePezzi.importa(file, 2048 if maxf(r.size.x, r.size.y) > 300.0 else 1024)
		if dati == "":
			continue
		var n_img := "flasher_" + nome.to_lower().validate_filename()
		if luminoso:
			var eg := {"id": "lg_" + nome.to_lower().validate_filename(), "vpx": nome, "img": n_img, "rect": Rect2(r.get_center() - r.size * 0.5, r.size),
				"colore": Color.WHITE, "pos": r.get_center(), "_png": dati, "alta": float(p.get("height", 0.0)) >= float(desc.get("soglia_sopra", ImportaVPX.SOPRA_PALLINA))}
			LuciScriptVPX.applica(eg, nome, sl, desc)
			if str(eg.get("luce_modo", "")) != "":
				grandi.append(eg)
			continue
		lib[n_img] = dati
		desc["decorazioni"].append({"id": "vpx_" + nome.to_lower().validate_filename(), "vpx": nome, "da_flasher": true,
			"pos": r.get_center(), "dim": r.size, "angolo": deg_to_rad(float(p.get("rotation_z", 0.0))),
			"opacita": clampf(float(p.get("alpha", 100.0)) / 100.0, 0.0, 1.0), "sopra": float(p.get("height", 0.0)) >= float(desc.get("soglia_sopra", ImportaVPX.SOPRA_PALLINA)),
			"immagine": {"nome": n_img, "modo": "sostituisce", "dim": r.size}})
		n += 1
	return n

## ---- F1b (18/12/2026): FLASHER VIVI come VUPIICS (renderer/Play2D.cpp DrawFlashers 3165-3320; parts/flasher.cpp) ----
## Rotazioni di un flasher di VPX attorno al centro del riquadro dei suoi punti, poi in alto di Height: GetPlay2DQuad
## (parts/flasher.cpp 960-976) = Translate(-c) * RotZ * RotY * RotX * Translate(cx, cy, Height) con la convenzione a
## vettore riga di VPX, quindi si applicano nell'ordine RotZ → RotY → RotX. I vertici della curva di un flasher hanno
## sempre z = 0 (Flasher::RenderSetup 879-887). Restituisce il punto (x, y) ruotato e la z (per l'altezza).
static func _flasher_ruota(p: Vector2, cx: float, cy: float, rot: Vector3, altezza: float) -> Vector3:
	var x := p.x - cx
	var y := p.y - cy
	var z := 0.0
	var a := deg_to_rad(rot.z)
	var c := cos(a)
	var s := sin(a)
	var x1 := x * c - y * s
	var y1 := x * s + y * c
	a = deg_to_rad(rot.y)
	c = cos(a)
	s = sin(a)
	var x2 := x1 * c + z * s
	var z2 := -x1 * s + z * c
	a = deg_to_rad(rot.x)
	c = cos(a)
	s = sin(a)
	var y3 := y1 * c - z2 * s
	var z3 := y1 * s + z2 * c
	return Vector3(x2 + cx, y3 + cy, z3 + altezza)

## Quadro di un flasher proiettato nell'immagine della cottura (F1b, parte 1: solo dati).
## Regole di VUPIICS: parts/flasher.cpp GetPlay2DQuad 960-976 (solo 4 punti e NESSUN punto «liscio»: altrimenti la curva
## ha più di 4 vertici e VUPIICS non lo disegna) e RenderSetup 872-935 (coordinate tu/tv: ImageAlignment 1 =
## ImageModeWrap sul riquadro del flasher, 0 = ImageModeWorld sul tavolo intero: x/(right-left), y/(bottom-top)).
## La proiezione in pixel è quella di VUPIICS (Play2D.cpp DrawFlashers 3202-3215): _px3, con il termine z e la
## divisione per w. MISURATO: così il riquadro di Fspot (Height 228) combacia con il suo riquadro cotto da VUPIICS in
## play2d.json (x 177, y 170, w 341, h 309); senza z sbaglierebbe di ~1,4 px, e un flasher visto di taglio (Flasher003
## `tavolo` = riquadro del tavolo in unità VPX (left, top, right, bottom) per ImageAlignment 0.
## Restituisce {"px": 4 Vector2 in pixel della cottura (ordine dei punti), "uv": 4 Vector2 (stesso ordine)} oppure {}.
static func flasher_quad(prop: Dictionary, punti: Array, vp: PackedFloat64Array, W: float, H: float, tavolo := Rect2()) -> Dictionary:
	if punti.size() != 4 or vp.size() != 16 or W <= 0.0 or H <= 0.0:
		return {}
	var pp: PackedVector2Array = PackedVector2Array()
	for q in punti:
		if not q is Dictionary or not (q.get("p") is Array) or (q["p"] as Array).size() < 2:
			return {}
		if bool(q.get("liscio", false)):
			return {}                      # punto di curva: più di 4 vertici, VUPIICS non lo disegna
		pp.append(Vector2(float(q["p"][0]), float(q["p"][1])))
	var riquadro := Rect2(pp[0], Vector2.ZERO)
	for p in pp:
		riquadro = riquadro.expand(p)
	if riquadro.size.x <= 0.0 or riquadro.size.y <= 0.0:
		return {}
	var cx := riquadro.get_center().x
	var cy := riquadro.get_center().y
	var rot := Vector3(float(prop.get("RotX", 0.0)), float(prop.get("RotY", 0.0)), float(prop.get("RotZ", 0.0)))
	var h := float(prop.get("Height", 0.0))
	var px := PackedVector2Array()
	for p in pp:
		var v := _flasher_ruota(p, cx, cy, rot, h)
		px.append(_px3(vp, W, H, v))
	# area proiettata (formula di Gauss): sotto 1 pixel² il quadro non si vede (visto di taglio)
	var area := 0.0
	for i in 4:
		var a := px[i]
		var b := px[(i + 1) % 4]
		area += a.x * b.y - b.x * a.y
	if absf(area) * 0.5 < 1.0:
		return {}
	var uv := PackedVector2Array()
	var avvolgi := int(prop.get("ImageAlignment", 1)) == 1
	for p in pp:
		if avvolgi:
			uv.append(Vector2((p.x - riquadro.position.x) / riquadro.size.x, (p.y - riquadro.position.y) / riquadro.size.y))
		else:
			uv.append(Vector2(p.x / maxf(tavolo.size.x, 1e-9), p.y / maxf(tavolo.size.y, 1e-9)))
	return {"px": px, "uv": uv}

## Alfa di un flasher come VUPIICS DrawFlashers: FlasherAlphaFull (Play2D.cpp 3100-3126) = Opacity · IntensityScale / 100,
## NON limitato a 1 (un tavolo che dichiara Opacity 800 chiede una luce 8 volte il suo colore); FlasherOpacity = lo
## stesso valore limitato a 1, e 0 quando il flasher è nascosto o senza colore (allora non si disegna).
## Restituisce [alfa_piena, opacita]. La LightMap (d.m_szLightmap) non è esportata dalla cottura: N.D.
static func flasher_alfa(prop: Dictionary) -> Array:
	var alfa_piena := float(prop.get("Opacity", 100.0)) * float(prop.get("IntensityScale", 1.0)) / 100.0
	if not bool(prop.get("Visible", true)) or int(prop.get("Color", 0xFFFFFF)) == 0:
		return [alfa_piena, 0.0]
	return [alfa_piena, maxf(0.0, minf(alfa_piena, 1.0))]

## F1b: elenco dei FLASHER VIVI del tavolo (quelli che con lo script vero si disegnano dal vivo come in VUPIICS
## DrawFlashers): per ogni elemento «flasher» di editor2d.json con quadro valido salva nome, copia delle proprietà,
## 4 angoli in mm (dai pixel della cottura con la stessa a_mm di tutti gli altri pezzi), uv, altezza (Height, unità VPX)
## e «script» (vero se è anche un pezzo dello script: quelli li disegna F1a, come s_scriptCotti di VUPIICS).
## Salva anche la cartella delle immagini del pack (desc["vpx_immagini"]) da cui il gioco carica l'immagine che lo
## script dà al flasher (ImageA). Restituisce quanti flasher vivi ha trovato.
static func _flasher_vivi(desc: Dictionary, cartella: String, vp: PackedFloat64Array, W: float, H: float, a_mm: Transform2D) -> int:
	desc.erase("flasher_vivi")
	desc.erase("vpx_immagini")
	var pack := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
	if pack != "" and DirAccess.dir_exists_absolute(pack.path_join("images")):
		desc["vpx_immagini"] = pack.path_join("images")
	var f := cartella.path_join("editor2d.json")
	if not FileAccess.file_exists(f):
		return 0
	var j = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not j is Dictionary:
		return 0
	var bordi: Array = []
	if (j as Dictionary).get("tavolo") is Dictionary and ((j as Dictionary)["tavolo"] as Dictionary).get("bordi") is Array:
		bordi = ((j as Dictionary)["tavolo"] as Dictionary)["bordi"]
	var tavolo := Rect2()
	if bordi.size() >= 4:
		tavolo = Rect2(float(bordi[0]), float(bordi[1]), float(bordi[2]) - float(bordi[0]), float(bordi[3]) - float(bordi[1]))
	var script_parti := {}
	for q in (j as Dictionary).get("pezzi_script", []):
		if q is Dictionary and str(q.get("nome", "")) != "":
			script_parti[str(q["nome"]).to_lower()] = true
	var out: Array = []
	for q in (j as Dictionary).get("elementi", []):
		if not q is Dictionary or str(q.get("tipo", "")) != "flasher" or not q.get("proprieta") is Dictionary:
			continue
		var prop: Dictionary = q["proprieta"]
		var punti: Array = q.get("punti", []) if q.get("punti") is Array else []
		var quad := flasher_quad(prop, punti, vp, W, H, tavolo)
		if quad.is_empty():
			continue
		var nome := str(q.get("nome", ""))
		var mm := PackedVector2Array()
		for p in quad["px"]:
			mm.append(a_mm * (p as Vector2))
		out.append({"nome": nome, "proprieta": prop.duplicate(true), "angoli": mm, "uv": quad["uv"],
			"altezza": float(prop.get("Height", 0.0)), "script": script_parti.has(nome.to_lower())})
	desc["flasher_vivi"] = out
	return out.size()

## Pezzo dell'editor con quel nome di VPX (campo «vpx» messo dal convertitore; per i tavoli vecchi: l'id).
## 01/12 (punto D): dati VPX di ogni luce del piano (dalla cottura, editor2d.json «elementi» di tipo luce) salvati
## DENTRO il tavolo, in «luce_vpx»: così la regia li usa con il motore delle luci di VPX (LuciVPX, light.cpp GPL)
## anche su un altro dispositivo, senza le cartelle della cottura. Restituisce quante luci ha preso.
static func luci_vpx(desc: Dictionary, j: Dictionary) -> int:
	var per_nome := {}
	var forme := {}
	for q in j.get("elementi", []):
		if q is Dictionary and str(q.get("tipo", "")) == "luce" and q.get("proprieta") is Dictionary:
			per_nome[str(q.get("nome", "")).to_lower()] = q["proprieta"]
			forme[str(q.get("nome", "")).to_lower()] = q.get("punti", [])
	var n := 0
	for e in (desc.get("inserti", []) as Array) + (desc.get("luci_grandi", []) as Array):
		if not e is Dictionary:
			continue
		var p: Dictionary = per_nome.get(str(e.get("vpx", e.get("id", ""))).to_lower(), {})
		if p.is_empty():
			continue
		e["luce_vpx"] = {
			"intensita": float(p.get("Intensity", 1.0)) * float(p.get("IntensityScale", 1.0)),
			"fader": int(p.get("Fader", 1)),
			"su": float(p.get("FadeSpeedUp", 0.2)),
			"giu": float(p.get("FadeSpeedDown", 0.2)),
			"schema": str(p.get("BlinkPattern", "10")),
			"intervallo": int(p.get("BlinkInterval", 125)),
			"stato": float(p.get("State", 0.0)),
			"colore": int(p.get("Color", 0xFFFFFF)),
			"colore_pieno": int(p.get("ColorFull", 0xFFFFFF)),
			"raggio": float(p.get("Falloff", 50.0)) * MM,
			"sfumatura": float(p.get("FalloffPower", 2.0)),
			# 01/12: mappa della luce per disegnarla in Godot (maschera): centro e forma in mm, lampadina sì/no
			"centro": Vector2(float(p.get("X", 0.0)), float(p.get("Y", 0.0))) * MM,
			"forma": forma_mm(forme.get(str(e.get("vpx", e.get("id", ""))).to_lower(), [])),
			"lampadina": bool(p.get("Bulb", false)),
		}
		n += 1
	return n

## 01/12: LUCE GRANDE (parete di fondo, lampi, luci delle battaglie…): una luce di VPX che non è un inserto del
## tavolo e che lo script NON tiene sempre accesa. Prende l'immagine cotta della luce accesa (fotogramma più acceso),
## ritagliata sul disegno e rimpicciolita a 1/SCALA_LUCI_GRANDI: una luce grande è sfumata, così pesa 16 volte meno
## e si vede uguale. La regia la accende come gli inserti (regola dello script + motore luci di VPX). false = niente.
const SCALA_LUCI_GRANDI := 4
const GI_NEL_FONDO := false

static func _luce_grande(desc: Dictionary, nome: String, fot: Array, pagine: Array, a_mm: Transform2D, px_mm: float, sl: Dictionary, grandi: Array) -> bool:
	var q: Dictionary = fot[0]
	for x in fot:
		if float(x.get("valore", 0.0)) > float(q.get("valore", 0.0)):
			q = x
	var w := int(q.get("w", 0))
	var h := int(q.get("h", 0))
	var at: Image = _pagina(pagine, q)
	if w <= 0 or h <= 0 or at == null:
		return false
	var pezzo := at.get_region(Rect2i(int(roundf(float(q["u0"]) * at.get_width())), int(roundf(float(q["v0"]) * at.get_height())), w, h))
	var usato := pezzo.get_used_rect()
	if usato.size.x <= 0 or usato.size.y <= 0:
		return false
	pezzo = pezzo.get_region(usato)
	pezzo.convert(Image.FORMAT_RGBA8)
	pezzo.resize(maxi(1, usato.size.x / SCALA_LUCI_GRANDI), maxi(1, usato.size.y / SCALA_LUCI_GRANDI), Image.INTERPOLATE_LANCZOS)
	var alto_sx := Vector2(float(q.get("x", 0)), float(q.get("y", 0))) + Vector2(usato.position)
	var id := "lg_" + nome.to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	var e := {"id": id, "vpx": nome, "img": "c_luci_grandi_" + id, "rect": Rect2(a_mm * alto_sx, Vector2(usato.size) / px_mm),
		"colore": Color.WHITE, "_png": _png(pezzo)}
	e["pos"] = (e["rect"] as Rect2).get_center()
	LuciScriptVPX.applica(e, nome, sl, desc)
	grandi.append(e)
	return true

## Forma di una luce di VPX (punti in unità VPX, «liscio» = punto di una curva) -> poligono in mm. Le parti curve si
## addolciscono con una curva di Catmull-Rom chiusa (4 tratti per lato): stessa forma, pochi punti.
static func forma_mm(punti: Array) -> PackedVector2Array:
	var pp: Array = []
	for q in punti:
		if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 2:
			pp.append([Vector2(float(q["p"][0]), float(q["p"][1])) * MM, bool(q.get("liscio", false))])
	var out := PackedVector2Array()
	var n := pp.size()
	if n < 3:
		return out
	for i in n:
		var p1: Vector2 = pp[i][0]
		var p2: Vector2 = pp[(i + 1) % n][0]
		out.append(p1)
		if bool(pp[i][1]) or bool(pp[(i + 1) % n][1]):
			var p0: Vector2 = pp[(i - 1 + n) % n][0]
			var p3: Vector2 = pp[(i + 2) % n][0]
			for k in range(1, 4):
				var t := float(k) / 4.0
				out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	return out

## Colore VPX (intero 0x00BBGGRR, come Windows COLORREF) -> Color di Godot.
static func colore_vpx(c: int) -> Color:
	return CaricaVPX.colore_vpx(c)

static func _trova(desc: Dictionary, chiave: String, nome: String) -> Dictionary:
	var id := nome.to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	var per_id := {}
	for e in desc.get(chiave, []):
		if e is Dictionary:
			if str(e.get("vpx", "")) == nome:
				return e
			per_id[str(e.get("id", ""))] = e
	return per_id.get(id, {})

## Zona (mm) in cui sta l'immagine del pezzo.
static func _zona(chiave: String, e: Dictionary) -> Rect2:
	var r := 0.0
	var c: Vector2 = e.get("pos", Vector2.ZERO)
	match chiave:
		"palette":
			c = e["perno"]
			r = float(e.get("lunghezza", 70.0)) + float(e.get("spessore", 11.6)) + 8.0
		"spinner", "cancelli":
			r = float(e.get("larghezza", 40.0)) * 0.5 + 12.0
		"bumper":
			r = float(e.get("raggio", 25.0)) + 12.0
		"bersagli":
			var d: Vector2 = e.get("dim", Vector2(24, 8))
			r = maxf(d.x, d.y) * 0.5 + 12.0
		"inserti":
			var d: Vector2 = e.get("dim", Vector2(20, 20))
			r = maxf(d.x, d.y) * 0.75 + 10.0
		"sensori":
			var d: Vector2 = e.get("dim", Vector2(32, 32))
			r = maxf(d.x, d.y) * 0.5 + 30.0      # il filo del rollover (WireA…D) sporge dalla zona sensibile
	return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)

## Valori dell'esportazione → 0..1 (vedi grafica/cotto.gd).
static func _normalizza(tipo: String, v: Array) -> Array:
	if v.size() <= 1:
		return [0.0]
	match tipo:
		"spinner":
			return v.map(func(x): return fposmod(float(x) / TAU, 1.0))
		"cancello", "bersaglio":
			var m := 0.0
			for x in v:
				m = maxf(m, absf(float(x)))
			return v.map(func(x): return absf(float(x)) / m if m > 0.0 else 0.0)
		"trigger":
			# spostamento verticale del rollover (VPX: 0 = alzato a riposo, -L = abbassato): 1 = alzato, 0 = abbassato
			var lo2: float = v.min()
			var hi2: float = v.max()
			return v.map(func(x): return (float(x) - lo2) / (hi2 - lo2) if hi2 > lo2 else 1.0)
		"bumper":
			var lo: float = v.min()
			var hi: float = v.max()
			return v.map(func(x): return (float(x) - lo) / (hi - lo) if hi > lo else 1.0)
	# palette e molla: dal primo fotogramma (riposo) all'ultimo
	var a := float(v[0])
	var b := float(v[v.size() - 1])
	return v.map(func(x): return clampf((float(x) - a) / (b - a), 0.0, 1.0) if absf(b - a) > 1e-6 else 0.0)

## Pixel dell'immagine per un punto del tavolo (unità VPX, sul piano z = 0). Convenzione di VPX: vettore riga × matrice.
static func _px(vp: PackedFloat64Array, W: float, H: float, p: Vector2) -> Vector2:
	var q := [0.0, 0.0, 0.0, 0.0]
	for j in 4:
		q[j] = p.x * vp[j] + p.y * vp[4 + j] + vp[12 + j]
	var X: float = q[0] / q[3]
	var Y: float = q[1] / q[3]
	return Vector2((X + 1.0) * 0.5 * W - 0.5, (1.0 - Y) * 0.5 * H - 0.5)

## F1b: come _px ma con la z: proiezione della camera della cottura di VUPIICS (Play2D.cpp DrawFlashers 3202-3215:
## `c[k] = x*s_vp[k] + y*s_vp[4+k] + z*s_vp[8+k] + s_vp[12+k]`, poi x = c[0]/c[3], y = c[1]/c[3]). Restituisce i pixel
## della cottura (stessa convenzione -0,5 di _px). INF se il punto è dietro la camera (w = 0).
static func _px3(vp: PackedFloat64Array, W: float, H: float, p: Vector3) -> Vector2:
	if vp.size() != 16:
		return Vector2(INF, INF)
	var q := [0.0, 0.0, 0.0, 0.0]
	for j in 4:
		q[j] = p.x * vp[j] + p.y * vp[4 + j] + p.z * vp[8 + j] + vp[12 + j]
	if absf(q[3]) < 1e-12:
		return Vector2(INF, INF)
	var X: float = q[0] / q[3]
	var Y: float = q[1] / q[3]
	return Vector2((X + 1.0) * 0.5 * W - 0.5, (1.0 - Y) * 0.5 * H - 0.5)

## Inversa di una matrice 4×4 (16 numeri per righe). Vuota se non si può.
static func _inverti(m: Array) -> PackedFloat64Array:
	var a: Array = []
	for i in 4:
		var riga: Array = []
		for j in 4:
			riga.append(float(m[i * 4 + j]))
		for k in 4:
			riga.append(1.0 if k == i else 0.0)
		a.append(riga)
	for c in 4:
		var piv := c
		for r in range(c + 1, 4):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-18:
			return PackedFloat64Array()
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		var pv: float = a[c][c]
		for k in 8:
			a[c][k] /= pv
		for r in 4:
			if r != c:
				var f: float = a[r][c]
				for k in 8:
					a[r][k] -= f * a[c][k]
	var out := PackedFloat64Array()
	for i in 4:
		for j in 4:
			out.append(a[i][4 + j])
	return out

static func _adatta(img: Image, lato: int) -> Image:
	var m := maxi(img.get_width(), img.get_height())
	if m > lato:
		var k := float(lato) / float(m)
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return img

static func _png(img: Image) -> String:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return Marshalls.raw_to_base64(img.save_png_to_buffer())
