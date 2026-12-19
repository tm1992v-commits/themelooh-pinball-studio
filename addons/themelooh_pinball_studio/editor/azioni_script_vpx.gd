# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## AZIONI DEI PEZZI DALLO SCRIPT DI UN TAVOLO VPX (Pinball Editor 2D 0.37, 01/12/2026; catalogo B2, B3, B6; IMP-001).
## I pezzi che lo script del tavolo mostra, nasconde, fa lampeggiare, gira o sposta sono cotti dall'esportazione 2D come
## immagini a parte (desc["pezzi_script"]). Qui si LEGGE il testo dello script (niente si esegue, niente si copia: lo
## script ha i suoi autori) per capire COSA fa a ogni pezzo e lo si trasforma in un'IMMAGINE SUL PIANO nativa
## dell'editor (desc["decorazioni"], segnata con «vpx_script») con le azioni dell'editor:
##   - «FlashForMs PEZZO, ms» in una Sub raggiunta da un colpo → appare per quel tempo al colpo (anim «appare»);
##   - «PEZZO.Visible = 1» e poi «= 0» nei passi di un timer (es. le pose del braccio della fionda) → appare dopo
##     «passo × intervallo» e resta per un intervallo;
##   - «PEZZO.RotZ = PEZZO.RotZ ± v» in un timer → gira sempre (velocità dal timer); RotX/RotY (giro «in profondità») →
##     gira sempre a fotogrammi, se la cottura ha le immagini del giro («script_rot»);
##   - «PEZZO.TransX/Y/Z = …» o «PEZZO.RotZ = …» in un timer acceso da un colpo → trema al colpo; senza colpo → ondeggia;
##   - «PEZZO.RotZ = PALETTA.CurrentAngle» → segue la paletta;
##   - «PEZZO.Visible = 1» in una Sub che parla di multiball, salva-pallina… → si vede in quella situazione.
## Un colpo = una Sub «NOME_Hit» / «NOME_Slingshot» / «NOME_Spin» di un pezzo del tavolo, anche attraverso le Sub che
## chiama e i timer che accende (fino a 5 passaggi). Quello che non si riconosce resta com'era (immagine ferma, visibile
## se lo era all'avvio) ed è elencato con il motivo: mai ignorato in silenzio (D-029). Vale per tutti i tavoli: niente
## nomi di tavoli o di pezzi scritti qui.
class_name AzioniScriptVPX

## tipo del pezzo VPX → evento dell'editor (RegiaDati.EVENTI) per «NOME_Hit»
const EVENTO_DI_TIPO := {"bumper": "bumper", "hittarget": "bersaglio", "trigger": "sensore", "kicker": "buca",
	"spinner": "spinner", "gate": "cancello", "rubber": "elastico", "surface": "bersaglio"}
const PROFONDITA := 5
## parole nel nome della Sub → regola «quando si vede» (RegiaDati.MODI_LUCE)
const PAROLE := [["ballsave", "salva"], ["extraball", "extra"], ["multiball", "multiball"], ["jackpot", "multiball"]]

## pack = cartella del tavolo in formato aperto; nomi = pezzi da capire (minuscoli). Restituisce
## {"azioni": {nome: {campi della decorazione + "evento_vpx"}}, "motivi": {nome: perché non riconosciuto}}.
static func analizza(pack: String, nomi: Array) -> Dictionary:
	var out := {"azioni": {}, "motivi": {}}
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		for n in nomi:
			out["motivi"][n] = "script del tavolo non trovato"
		return out
	var tipi := {}
	var intervalli := {}
	var dp := pack.path_join("parts")
	if DirAccess.dir_exists_absolute(dp):
		for f in DirAccess.get_files_at(dp):
			if f.get_extension() != "json":
				continue
			var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
			if p is Dictionary:
				tipi[f.get_basename().to_lower()] = str(p.get("$type", ""))
				if p.has("timer_interval"):
					intervalli[f.get_basename().to_lower()] = int(p["timer_interval"])
	var subs := _subs(FileAccess.get_file_as_string(fs).to_lower())
	var chiamanti := _chiamanti(subs)
	for n in nomi:
		var r := _capisci(str(n), subs, chiamanti, tipi, intervalli)
		if r.has("motivo"):
			out["motivi"][n] = r["motivo"]
		else:
			out["azioni"][n] = r
	return out

## Sub del testo: nome → Array di [passo, istruzione]. «passo» = numero del «Case N» in cui sta l'istruzione (0 fuori).
static func _subs(testo: String) -> Dictionary:
	var subs := {}
	var re_sub := RegEx.create_from_string("^\\s*(?:private\\s+|public\\s+)?sub\\s+(\\w+)")
	var re_fine := RegEx.create_from_string("^\\s*end\\s+sub\\b")
	var re_case := RegEx.create_from_string("^case\\s+(\\d+)$")
	var cur := ""
	var passo := 0
	for riga in testo.split("\n"):
		var r := riga
		var q := r.find("'")
		if q >= 0:
			r = r.substr(0, q)
		var ms := re_sub.search(r)
		if ms:
			cur = ms.get_string(1)
			subs[cur] = []
			passo = 0
			continue
		if re_fine.search(r):
			cur = ""
			continue
		if cur == "":
			continue
		for st in r.split(":"):
			var s := st.strip_edges()
			if s == "":
				continue
			var mc := re_case.search(s)
			if mc:
				passo = int(mc.get_string(1))
				continue
			if s.begins_with("end select") or s.begins_with("select case"):
				passo = 0
			subs[cur].append([passo, s])
	return subs

## Sub → Sub che la chiamano (anche «TIMER.Enabled = 1» / «PEZZO.TimerEnabled = True» → «TIMER_Timer»).
static func _chiamanti(subs: Dictionary) -> Dictionary:
	var ch := {}
	var re_t := RegEx.create_from_string("^(\\w+)\\.(?:timerenabled|enabled)\\s*=\\s*(1|true)\\b")
	var re_c := RegEx.create_from_string("^(?:call\\s+)?(\\w+)")
	for s in subs:
		for x in subs[s]:
			var st: String = x[1]
			var dest := ""
			var mt := re_t.search(st)
			if mt:
				dest = mt.get_string(1) + "_timer"
			else:
				var mc := re_c.search(st)
				if mc:
					dest = mc.get_string(1)
			if dest != "" and dest != s and subs.has(dest):
				if not ch.has(dest):
					ch[dest] = []
				if not s in ch[dest]:
					ch[dest].append(s)
	return ch

## Colpi che portano a una Sub: [[evento dell'editor, nome VPX del pezzo]] (il più vicino per primo).
static func _colpi(sub: String, chiamanti: Dictionary, tipi: Dictionary) -> Array:
	var out: Array = []
	var visti := {sub: true}
	var fila: Array = [sub]
	var re_ev := RegEx.create_from_string("^(\\w+)_(hit|slingshot|spin)$")
	for _l in PROFONDITA:
		var dopo: Array = []
		for s in fila:
			var m := re_ev.search(str(s))
			if m and tipi.has(m.get_string(1)):
				var ev := "fionda" if m.get_string(2) == "slingshot" else str(EVENTO_DI_TIPO.get(tipi[m.get_string(1)], ""))
				if ev != "":
					out.append([ev, m.get_string(1)])
			for c in chiamanti.get(s, []):
				if not visti.has(c):
					visti[c] = true
					dopo.append(c)
		fila = dopo
	return out

## Situazione (multiball…) scritta nel nome di una Sub che porta a questa, o "".
## Il primo tipo di colpo e TUTTI i pezzi che lo danno (es. un lampo acceso da due bumper): [evento, "a,b"].
static func _colpo(cl: Array) -> Array:
	var ids: Array = []
	for c in cl:
		if c[0] == cl[0][0] and not c[1] in ids:
			ids.append(c[1])
	return [cl[0][0], ",".join(PackedStringArray(ids))]

static func _situazione(sub: String, chiamanti: Dictionary) -> String:
	var visti := {sub: true}
	var fila: Array = [sub]
	for _l in PROFONDITA:
		var dopo: Array = []
		for s in fila:
			for p in PAROLE:
				if str(p[0]) in str(s):
					return str(p[1])
			for c in chiamanti.get(s, []):
				if not visti.has(c):
					visti[c] = true
					dopo.append(c)
		fila = dopo
	return ""

static func _intervallo(sub: String, intervalli: Dictionary) -> float:
	var t := sub.trim_suffix("_timer")
	var ms := int(intervalli.get(t, 10))
	return float(ms if ms > 0 else 10) / 1000.0

static func _capisci(n: String, subs: Dictionary, chiamanti: Dictionary, tipi: Dictionary, intervalli: Dictionary) -> Dictionary:
	var e := n                       # i nomi dei pezzi VPX sono solo lettere, cifre e «_»
	var re_flash := RegEx.create_from_string("^flashforms\\s+" + e + "\\s*,\\s*(\\d+)")
	var re_vis := RegEx.create_from_string("^" + e + "\\.visible\\s*=\\s*(1|0|true|false)\\b")
	var re_inc := RegEx.create_from_string("^" + e + "\\.(rotz|roty|rotx|objrotz|objroty|objrotx)\\s*=\\s*" + e + "\\.\\1\\s*([+-])\\s*([\\d.]+)")
	var re_segue := RegEx.create_from_string("^" + e + "\\.(?:rotz|objrotz)\\s*=\\s*(\\w+)\\.currentangle\\b")
	var re_muove := RegEx.create_from_string("^" + e + "\\.(transx|transy|transz|rotz|roty|rotx|objrotz|objroty|objrotx|x|y|z)\\s*=")
	var mostra: Array = []          # [sub, passo]
	var nasconde: Array = []
	var flash: Array = []           # [sub, ms]
	var giro: Array = []            # [sub, asse, gradi per passo]
	var segue := ""
	var muove: Array = []           # sub
	for s in subs:
		for x in subs[s]:
			var st: String = x[1]
			var m := re_flash.search(st)
			if m:
				flash.append([s, int(m.get_string(1))])
				continue
			m = re_vis.search(st)
			if m:
				(mostra if m.get_string(1) in ["1", "true"] else nasconde).append([s, int(x[0])])
				continue
			m = re_segue.search(st)
			if m:
				segue = m.get_string(1)
				continue
			m = re_inc.search(st)
			if m:
				giro.append([s, m.get_string(1), float(m.get_string(3)) * (-1.0 if m.get_string(2) == "-" else 1.0)])
				continue
			if re_muove.search(st) and not s in muove:
				muove.append(s)
	# 1) segue una paletta
	if segue != "":
		return {"segue_vpx": segue}
	# 2) gira sempre (in un timer)
	for g in giro:
		if str(g[0]).ends_with("_timer"):
			var vel := deg_to_rad(float(g[2])) / _intervallo(str(g[0]), intervalli)
			return {"sempre": "gira", "gira_vel": vel, "gira_asse": "z" if str(g[1]).ends_with("z") else "profondita"}
	# 3) lampeggia per un tempo quando succede qualcosa
	var cl_f: Array = []
	var ms_f := 0
	for f in flash:
		var cl := _colpi(str(f[0]), chiamanti, tipi)
		if not cl.is_empty():
			cl_f += cl
			ms_f = maxi(ms_f, int(f[1]))
	if not cl_f.is_empty():
		return {"anim": "appare", "muovi_tempo": clampf(float(ms_f) / 1000.0, 0.05, 5.0), "muovi_ritardo": 0.0,
			"reagisce": _colpo(cl_f)[0], "evento_vpx": _colpo(cl_f)[1]}
	# 4) appare a un passo di un timer e sparisce al passo dopo (pose che si susseguono)
	for a in mostra:
		var sa := str(a[0])
		for b in nasconde:
			var sb := str(b[0])
			if not sb.ends_with("_timer") or not (sa == sb or sa in chiamanti.get(sb, [])):
				continue
			var iv := _intervallo(sb, intervalli)
			var t0 := float(a[1]) * iv if sa == sb else 0.0
			var t1 := float(b[1]) * iv
			if t1 <= t0:
				continue
			var cl := _colpi(sa, chiamanti, tipi)
			if cl.is_empty():
				continue
			return {"anim": "appare", "muovi_ritardo": t0, "muovi_tempo": t1 - t0, "reagisce": _colpo(cl)[0], "evento_vpx": _colpo(cl)[1]}
	# 5) si muove in un timer: al colpo trema, senza colpo ondeggia
	for s in muove:
		if not str(s).ends_with("_timer"):
			continue
		var cl := _colpi(str(s), chiamanti, tipi)
		if cl.is_empty():
			return {"sempre": "ondeggia"}
		return {"reagisce": _colpo(cl)[0], "evento_vpx": _colpo(cl)[1], "anim": "trema"}
	# 6) si vede in una situazione
	for a in mostra:
		var sit := _situazione(str(a[0]), chiamanti)
		if sit != "":
			return {"mostra_modo": sit}
	if not mostra.is_empty() or not nasconde.is_empty():
		return {"motivo": "mostrato/nascosto dalle regole del tavolo (%s): da rifare con le regole dell'editor" % ", ".join(PackedStringArray((mostra + nasconde).map(func(x): return str(x[0]))))}
	if not muove.is_empty():
		return {"motivo": "mosso fuori da un timer (%s)" % ", ".join(PackedStringArray(muove))}
	return {"motivo": "lo script non lo cambia in un modo riconosciuto"}
