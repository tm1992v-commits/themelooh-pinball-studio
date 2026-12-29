# SPDX-License-Identifier: GPL-3.0-or-later
## Lo script del tavolo nella cottura PRO (28/12/2026). Due cose, le stesse che fa VUPIICS prima di cuocere:
##  1. si fa girare l'AVVIO dello script e il suo primo secondo (motore di TPS, niente finestra né suoni) e i pezzi si fotografano come li
##     ha messi lui: colori, materiali, immagini, posizioni, visibili o nascosti;
##  2. si legge il TESTO per sapere quali pezzi lo script mostra, nasconde, muove o cambia d'immagine durante la partita:
##     quelli non stanno nel fondo, hanno le loro immagini (regole di FindScriptParts, Export2D.cpp di VUPIICS).
## Nessun nome di tavolo o di pezzo: vale per tutti.
@tool
class_name ScriptPro
extends RefCounted

## Quanto gioco si fa girare prima di fotografare: i timer finiscono di mettere i colori (dissolvenze). Mai più di 5 secondi veri.
const AVVIO_MS := 1000
const AVVIO_MASSIMO := 5000
const URTI_INUTILI := ["filo", "punto3d", "triangolo", "punto", "poligono"]

const PonteScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")
const PROPRIETA := ["visible", "isdropped", "rotx", "roty", "rotz", "transx", "transy", "transz", "objrotx", "objroty", "objrotz", "image", "imagea", "x", "y", "z"]
const MOSSE := ["rotx", "roty", "rotz", "transx", "transy", "transz", "objrotx", "objroty", "objrotz", "x", "y", "z"]
## Questi hanno già le loro immagini (o non ne hanno).
const CON_IMMAGINI_LORO := ["light", "flipper", "spinner", "gate", "bumper", "hittarget", "plunger", "ball", "timer", "textbox", "dispreel", "lightseq", "partgroup", "decal"]
## Argomenti di UpdateMaterial -> campi del materiale (ScriptGlobalTable::UpdateMaterial).
const CAMPI_MATERIALE := ["wrap_lighting", "roughness", "glossy_image_lerp", "thickness", "edge", "edge_alpha", "opacity", "base_color",
	"glossy_color", "clearcoat_color", "type", "is_opacity_active", "elasticity", "elasticity_falloff", "friction", "scatter_angle"]


## Fa girare l'avvio. {"scritte": {nome minuscolo: {membro minuscolo: valore}}, "materiali": {nome minuscolo: {campo: valore}},
## "errori": Array}. Se lo script non c'è o si ferma, resta ciò che ha scritto fino a lì.
static func avvia(pack_dir: String, editor2d: Dictionary) -> Dictionary:
	var out := {"scritte": {}, "materiali": {}, "errori": []}
	if not (FileAccess.file_exists(pack_dir.path_join("script.gd")) or FileAccess.file_exists(pack_dir.path_join("script.vbs"))) or not ClassDB.class_exists("MotoreVPX"):
		return out
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	if not st.carica(motore, pack_dir, [pack_dir.path_join("user"), pack_dir.path_join("scripts"), ProjectSettings.globalize_path("user://scripts"),
			ProjectSettings.globalize_path("res://scripts")], "", editor2d):
		out["errori"] = st.rapporto().get("errori", [])
		return out
	st.valori_su_disco = false      # i punteggi salvati del giocatore non si toccano
	var materiali: Dictionary = out["materiali"]
	st._motore.script_imposta_chiamata(func(parte: int, membro: String, modo: int, args: Array) -> Array:
		if parte == 0:
			_materiale(materiali, membro.to_lower(), args)
		return st._chiamata_ponte(parte, membro, modo, args))
	var ponte := PonteScript.new()
	# per l'avvio bastano i pezzi: i triangoli, i punti e gli spigoli delle maglie (su Egizio 9 secondi) non servono
	var leggero := editor2d.duplicate()
	leggero["urti_tutti"] = (editor2d.get("urti_tutti", []) as Array).filter(func(u): return not str(u.get("tipo", "")) in URTI_INUTILI)
	var fisica = CaricaVPX.da_info(leggero, 1).get("fisica")
	ponte.collega(st, fisica)
	st.orologio_di_gioco = true      # due cotture uguali danno le stesse immagini
	st.avvia()
	var t0 := Time.get_ticks_msec()
	if fisica != null:
		# lo stesso passo del gioco (TavoloVPX._physics_process): gli specchi si ricopiano solo quando servono
		for ms in AVVIO_MS:
			if st.timer_da_scattare(fisica.tempo_ms):
				st.scatta_timer(fisica.tempo_ms)
				if st.toccato:
					fisica.specchi_toccati()
			else:
				st.segna_tempo(fisica.tempo_ms)
			fisica.avanza_ms_leggero()
			if ms % 16 == 15:
				fisica.aggiorna_specchi()
				st.scatta_timer_fotogramma(-2)
				st.scatta_timer_fotogramma(-1)
				fisica.specchi_toccati()
			if Time.get_ticks_msec() - t0 > AVVIO_MASSIMO:
				break
	out["errori"] = st.rapporto().get("errori", [])
	for parte in st._memoria_n:
		var p: Dictionary = st._pezzi.get(parte, {})
		var nome := str(p.get("nome", "")).to_lower()
		if nome == "":
			continue
		var scritte := {}
		for m in st._memoria_n[parte]:
			var v = st._memoria_n[parte][m]
			if v is bool or v is int or v is float or v is String:
				scritte[m] = v
		out["scritte"][nome] = scritte
	ponte.scollega()
	st._motore.script_imposta_chiamata(Callable())
	return out


static func _materiale(materiali: Dictionary, membro: String, args: Array) -> void:
	if args.is_empty() or not (membro == "materialcolor" or membro == "updatematerial"):
		return
	var nome := str(args[0]).to_lower()
	var m: Dictionary = materiali.get_or_add(nome, {})
	if membro == "materialcolor":
		if args.size() > 1:
			m["base_color"] = int(args[1])
		return
	for i in mini(args.size() - 1, CAMPI_MATERIALE.size()):
		var campo: String = CAMPI_MATERIALE[i]
		if campo == "type":
			m[campo] = 1 if bool(args[i + 1]) else 0
		elif campo == "is_opacity_active":
			m[campo] = bool(args[i + 1])
		elif campo.ends_with("_color"):
			m[campo] = int(args[i + 1])
		else:
			m[campo] = float(args[i + 1])


## Mette nel pezzo (già copiato) i valori scritti dallo script, coi campi di dati/proprieta_vpx.json.
static func applica(p: Dictionary, scritte: Dictionary) -> void:
	var regole: Dictionary = (DatiMotorePro._tab_proprieta().get(str(p.get("$type", "")), {}) as Dictionary).get("proprieta", {})
	for nome in regole:
		var m := str(nome).to_lower()
		if not scritte.has(m):
			continue
		var v = scritte[m]
		var r = regole[nome]
		if r is Dictionary and r.has("centro"):
			var ora = DatiMotorePro.proprieta(p).get(nome)
			if ora != null:
				var punti: Array = (p.get("dragpoints", []) as Array).duplicate(true)
				for q in punti:
					q["center"][r["centro"]] = float(q["center"][r["centro"]]) + float(v) - float(ora)
				p["dragpoints"] = punti
			continue
		var campo := str(r) if r is String else str((r as Dictionary).get("campo", ""))
		if campo == "" or (r is Dictionary and not r.has("fattore")):
			continue
		if r is Dictionary:
			v = float(v) / float(r["fattore"])
		var dove := p
		var passi := campo.split(".")
		if passi.size() == 2:
			dove = (p.get(passi[0], {}) as Dictionary).duplicate()
			p[passi[0]] = dove
		var prima = dove.get(passi[-1])
		if prima is bool:
			v = bool(v) if not v is String else str(v).to_lower() == "true"
		elif prima is float or prima is int:
			if v is String and not str(v).is_valid_float():
				continue
			v = float(v)
		elif prima is String:
			v = str(v)
		dove[passi[-1]] = v


## Le istruzioni del testo, minuscole, senza commenti: [[istruzione, Sub o Function che la contiene]]
static func _istruzioni(testo: String) -> Array:
	var out: Array = []
	var corpo := ""
	for riga in testo.to_lower().split("\n"):
		var dentro := false
		var da := 0
		var pezzi: Array = []
		var n := riga.length()
		for i in riga.length():
			var c := riga[i]
			if c == "\"":
				dentro = not dentro
			elif c == "'" and not dentro:
				n = i
				break
			elif c == ":" and not dentro:
				pezzi.append(riga.substr(da, i - da))
				da = i + 1
		pezzi.append(riga.substr(da, n - da))
		for q in pezzi:
			var st := str(q).strip_edges()
			if st == "":
				continue
			for prefisso in ["public ", "private ", "default "]:
				st = st.trim_prefix(prefisso)
			var apre := st.begins_with("sub ") or st.begins_with("function ")
			out.append([st, "" if apre else corpo])
			if apre:
				corpo = st.substr(st.find(" ") + 1).get_slice("(", 0).strip_edges()
			elif st == "end sub" or st == "end function":
				corpo = ""
	return out


## I pezzi che lo script cambia durante la partita: nome minuscolo -> {"visibile", "abbassato": bool, "mosse": Array,
## "immagini": Array, "proprieta_immagine": String, "giro": "rotx"/"roty"/"", "rif": [x, y, z] o null}
static func pezzi(testo: String, parti: Array, raccolte: Dictionary, scritte: Dictionary = {}) -> Dictionary:
	var istr := _istruzioni(testo)
	var tipi := {}
	for p in parti:
		if p is Dictionary:
			tipi[str(p.get("name", "")).to_lower()] = str(p.get("$type", ""))
	var re_prop := RegEx.create_from_string("(?<![\\w.)])(\\w+)\\s*\\.\\s*(" + "|".join(PROPRIETA) + ")\\s*=(?!=)\\s*(.*)")
	var re_ass := RegEx.create_from_string("^(?:set\\s+)?(\\w+)\\s*=\\s*(array\\s*\\(.*\\)|\\w+)\\s*(?:\\(.*\\))?$")
	var re_ciclo := RegEx.create_from_string("^for\\s+each\\s+(\\w+)\\s+in\\s+(.+)$")
	var re_nome := RegEx.create_from_string("^[a-z_]\\w*$")
	var re_testo := RegEx.create_from_string("\"([^\"]+)\"")
	var nomi_array := func(expr: String) -> Array:
		var a := expr.find("(")
		return Array(expr.substr(a + 1, expr.rfind(")") - a - 1).split(",")).map(func(s): return s.strip_edges()).filter(func(s): return re_nome.search(s) != null)

	# ciò che una variabile può contenere: gli array scritti nel testo, un'altra variabile, una funzione che li costruisce
	var contiene := {}
	for q in istr:
		var m := re_ass.search(q[0])
		if m == null:
			continue
		var a := m.get_string(2)
		var valori: Array = nomi_array.call(a) if a.begins_with("array") and a.contains("(") else ([a] if re_nome.search(a) != null else [])
		for chi in [m.get_string(1), q[1]]:
			if chi != "":
				var gia: Dictionary = contiene.get_or_add(chi, {})
				for v in valori:
					gia[v] = true
	var apri := func(expr: String) -> Array:
		if expr.begins_with("array"):
			return nomi_array.call(expr)
		var visti := {}
		var da_fare: Array = [expr.get_slice("(", 0).strip_edges()]
		while not da_fare.is_empty():
			var n: String = da_fare.pop_back()
			if visti.has(n):
				continue
			visti[n] = true
			if raccolte.has(n):
				da_fare.append_array(raccolte[n])
			elif not tipi.has(n):
				da_fare.append_array((contiene.get(n, {}) as Dictionary).keys())
		return visti.keys()

	# proprietà scritte su ogni nome; dentro «For Each v In …» valgono per tutti i pezzi del giro
	var prop := {}       # nome -> {proprietà: true}
	var imgs := {}       # nome -> {"image"/"imagea": [nomi]}
	var rif := {}        # nome -> [Vector3, maschera] dove lo script lo mostra
	var ultimo := {}
	var corpo := "\u0001"
	var cicli: Array = []
	for q in istr:
		var st: String = q[0]
		if q[1] != corpo:
			corpo = q[1]
			ultimo = {}
		var mc := re_ciclo.search(st)
		if mc != null:
			cicli.append([mc.get_string(1), apri.call(mc.get_string(2).strip_edges())])
			continue
		if st.begins_with("for "):
			cicli.append(["", []])
			continue
		if st == "next" or st.begins_with("next "):
			cicli.pop_back()
			continue
		if st.begins_with("flashforms "):
			(prop.get_or_add(st.substr(11).get_slice(",", 0).strip_edges(), {}) as Dictionary)["visible"] = true
		for m in re_prop.search_all(st):
			var chi := m.get_string(1)
			var cosa := m.get_string(2)
			var valore := m.get_string(3).strip_edges()
			var nomi: Array = [chi]
			for c in cicli:
				if c[0] == chi:
					nomi = c[1]
			if cosa in ["x", "y", "z"] and valore.is_valid_float():
				var u: Array = ultimo.get_or_add(chi, [Vector3.ZERO, 0])
				var asse := ["x", "y", "z"].find(cosa)
				var v3: Vector3 = u[0]
				v3[asse] = valore.to_float()
				u[0] = v3
				u[1] = int(u[1]) | (1 << asse)
			for n in nomi:
				(prop.get_or_add(n, {}) as Dictionary)[cosa] = true
				if cosa == "image" or cosa == "imagea":
					var mt := re_testo.search(valore)
					if mt != null:
						var e: Array = (imgs.get_or_add(n, {}) as Dictionary).get_or_add(cosa, [])
						if not e.has(mt.get_string(1)):
							e.append(mt.get_string(1))
				# dove lo mostra: vince la quota più alta (un pezzo sotto il piano non si vede)
				if cosa == "visible" and valore in ["true", "1", "-1"] and ultimo.has(chi):
					var u2: Array = ultimo[chi]
					if not rif.has(n) or ((int(u2[1]) & 4) != 0 and ((int(rif[n][1]) & 4) == 0 or u2[0].z > rif[n][0].z)):
						rif[n] = u2.duplicate()
	# ciò che l'avvio ha mostrato o nascosto passando da un vettore del testo non si legge: basta che l'abbia scritto
	for n in scritte:
		for cosa in ["visible", "isdropped"]:
			if (scritte[n] as Dictionary).has(cosa):
				(prop.get_or_add(n, {}) as Dictionary)[cosa] = true

	var out := {}
	for n in prop:
		if not tipi.has(n) or CON_IMMAGINI_LORO.has(tipi[n]):
			continue
		var pr: Dictionary = prop[n]
		var im: Dictionary = imgs.get(n, {})
		var voce := {"visibile": pr.has("visible"), "abbassato": pr.has("isdropped"), "mosse": MOSSE.filter(func(k): return pr.has(k)),
			"immagini": im.get("imagea", im.get("image", [])), "proprieta_immagine": "ImageA" if im.has("imagea") else "Image",
			"giro": "rotx" if pr.has("rotx") else ("roty" if pr.has("roty") else ""), "rif": null}
		if tipi[n] == "primitive" and (pr.has("x") or pr.has("y") or pr.has("z")):
			voce["rif"] = rif[n] if rif.has(n) and (int(rif[n][1]) & 4) != 0 else [Vector3.ZERO, 0]
		if voce["visibile"] or voce["abbassato"] or not voce["mosse"].is_empty() or not voce["immagini"].is_empty():
			out[n] = voce
	return out


## nome minuscolo della raccolta -> nomi minuscoli dei suoi pezzi
static func raccolte(pack_dir: String) -> Dictionary:
	var out := {}
	var dir := pack_dir.path_join("collections")
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		var j = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
		if j is Dictionary:
			out[f.get_basename().to_lower()] = (j.get("parts", []) as Array).map(func(s): return str(s).to_lower())
	return out


## Il tavolo come lo lascia l'avvio dello script: cambia `pack` (materiali e pezzi, copie) e rende {"pezzi": come `pezzi`,
## "errori": Array}. Va chiamato DOPO aver fatto editor2d: nel gioco lo script riparte dai valori scritti nel tavolo.
static func prepara(pack: Dictionary, pack_dir: String, editor2d: Dictionary) -> Dictionary:
	var f := pack_dir.path_join("script.vbs")
	if not FileAccess.file_exists(f):
		return {"pezzi": {}, "errori": []}
	var r := avvia(pack_dir, editor2d)
	var materiali: Array = []
	for m in pack.get("materiali", []):
		var mm: Dictionary = (m as Dictionary).duplicate()
		mm.merge((r["materiali"] as Dictionary).get(str(mm.get("nome", "")).to_lower(), {}), true)
		materiali.append(mm)
	pack["materiali"] = materiali
	var parti: Array = []
	for p in pack.get("parti", []):
		var s: Dictionary = (r["scritte"] as Dictionary).get(str(p.get("name", "")).to_lower(), {})
		if s.is_empty():
			parti.append(p)
			continue
		var q: Dictionary = (p as Dictionary).duplicate()
		applica(q, s)
		if str(q.get("$type", "")) == "light":     # spenta, nascosta o nera all'avvio: si fotografa lo stesso, si accenderà
			q["visible"] = bool(p.get("visible", true)) or bool(q.get("visible", true))
			if float(q.get("intensity", 0.0)) <= 0.0:
				q["intensity"] = p.get("intensity", 10.0)
			if int(q.get("color", 0)) == 0 and int(q.get("color2", 0)) == 0:
				q["color"] = p.get("color", 0)
				q["color2"] = p.get("color2", 0)
		parti.append(q)
	pack["parti"] = parti
	return {"pezzi": pezzi(FileAccess.get_file_as_string(f), parti, raccolte(pack_dir), r["scritte"]), "errori": r["errori"]}


## Gli scatti di un pezzo cambiato dallo script: [{"tipo", "parte": campi per play2d.json, "scatti": [{"valore", "pezzo"}]}]
static func scatti(p: Dictionary, voce: Dictionary) -> Array:
	var visto := bool(p.get("visible", true)) or (str(p.get("$type", "")) == "surface" and bool(p.get("side_visible", true)))
	if not visto and not bool(voce["visibile"]):
		return []      # non si vede e lo script non lo mostra mai
	var base := p.duplicate()
	if bool(voce["visibile"]):
		base["visible"] = true
	var comuni := {"mostra_nascondi": bool(voce["visibile"]) or bool(voce["abbassato"])}
	if voce["rif"] != null:
		var pos: Dictionary = (base.get("position", {}) as Dictionary).duplicate()
		for i in 3:
			if int(voce["rif"][1]) & (1 << i):
				pos["xyz"[i]] = (voce["rif"][0] as Vector3)[i]
		base["position"] = pos
		comuni["mobile"] = true
		comuni["rif"] = [float(pos.get("x", 0.0)), float(pos.get("y", 0.0)), float(pos.get("z", 0.0))]
	var out: Array = [{"tipo": "script", "parte": comuni, "scatti": [{"valore": 1.0, "pezzo": base}]}]
	if not (voce["immagini"] as Array).is_empty():
		var s: Array = []
		for k in (voce["immagini"] as Array).size():
			var q := base.duplicate()
			q["image"] = voce["immagini"][k]
			s.append({"valore": float(k), "pezzo": q})
		out.append({"tipo": "script_img", "scatti": s,
			"parte": comuni.merged({"proprieta_immagine": voce["proprieta_immagine"], "immagini": voce["immagini"]})})
	if str(voce["giro"]) != "":
		var g: Array = []
		for k in 12:
			var q := base.duplicate()
			applica(q, {voce["giro"]: k * 30.0})
			g.append({"valore": k * 30.0, "pezzo": q})
		out.append({"tipo": "script_rot", "scatti": g, "parte": comuni.merged({"proprieta_giro": voce["giro"]})})
	return out
