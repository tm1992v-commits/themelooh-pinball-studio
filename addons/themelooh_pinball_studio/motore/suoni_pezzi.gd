# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SUONI DEI PEZZI DI UN TAVOLO IMPORTATO DA VPX (R8C, 05/12/2026, R3 terza parte).
## I dati stanno nel tavolo, in `desc["suoni_pezzi"]`:
##   { "<id del pezzo>": { "<evento dell'editor>": {"vpx": "<nome VPX>", "da": "<Sub dello script>", "caso": bool,
##                                                "suoni": [{"file": "suoni/<nome>.wav", "gain": 0.83}, …]} } }
## - `suoni` è un ELENCO perché lo script spesso sceglie un suono a caso fra più («RandomSoundFlipper»): `caso` = true
##   quando la scelta è dello script e quindi la facciamo anche noi;
## - `gain` è il guadagno LINEARE calcolato come in VPX (AudioPlayer::PlaySound): (volume del suono/100 + volume scritto
##   dallo script) × table_sound_volume del tavolo — vedi editor/suoni_script_vpx.gd;
## - `file` è il file COPIATO accanto al tavolo (`<cartella del tavolo>/suoni/`), mai dentro il file .tavolo: i suoni
##   agganciati si copiano al salvataggio con `copia()`, solo quelli (non tutti i suoni del pack).
## I suoni che lo script fa partire ma che il nostro motore non può agganciare (unhit, bersaglio abbattuto/rialzato,
## fine corsa, timer, routine di regole) NON si perdono in silenzio: sono in `desc["suoni_non_agganciabili"]` con la Sub
## che li fa partire e il motivo (D-029), e finiscono nel rapporto dell'importazione.
## Runtime: `scegli()` dice al gioco quale file far partire per un evento; lo fa `motore/main.gd::_suono_tavolo`.
class_name SuoniPezzi

const CARTELLA := "suoni"                    # sottocartella accanto al file del tavolo
const EST := ["wav", "mp3", "ogg"]
const CHIAVE := "suoni_pezzi"
const CHIAVE_NO := "suoni_non_agganciabili"

## Tutti i suoni di un pezzo: {evento: voce}. {} se il pezzo non ha suoni del tavolo.
static func del_pezzo(desc: Dictionary, id: String) -> Dictionary:
	var t := desc.get(CHIAVE, {})
	if not t is Dictionary:
		return {}
	var v = t.get(id, {})
	return v if v is Dictionary else {}

## La voce di UN evento del pezzo: {"suoni": [...], …}. {} se quel pezzo/evento non ha un suono del tavolo.
static func evento(desc: Dictionary, id: String, tipo: String) -> Dictionary:
	var v = del_pezzo(desc, id).get(tipo, {})
	return v if v is Dictionary else {}

## Il suono da far partire per quel pezzo e quell'evento: {"file": percorso relativo, "gain": guadagno lineare} oppure {}.
## Con più suoni (lo script sceglieva a caso) ne sceglie uno a caso, come lo script.
static func scegli(desc: Dictionary, id: String, tipo: String) -> Dictionary:
	var v := evento(desc, id, tipo)
	var elenco = v.get("suoni", [])
	if not elenco is Array or elenco.is_empty():
		return {}
	var e: Dictionary = elenco[randi() % elenco.size()] if elenco.size() > 1 else elenco[0]
	if not e is Dictionary or str(e.get("file", "")) == "":
		return {}
	return {"file": str(e["file"]), "gain": float(e.get("gain", 1.0))}

## Tutti i file usati dal tavolo (percorso relativo → quante volte è usato), per la copia e per il registro licenze.
static func file_usati(desc: Dictionary) -> Dictionary:
	var out := {}
	var t := desc.get(CHIAVE, {})
	if not t is Dictionary:
		return out
	for id in t:
		var ev = t[id]
		if not ev is Dictionary:
			continue
		for k in ev:
			var voce = ev[k]
			if not voce is Dictionary:
				continue
			for e in voce.get("suoni", []):
				if e is Dictionary and str(e.get("file", "")) != "":
					out[str(e["file"])] = int(out.get(str(e["file"]), 0)) + 1
	# R13F (12/12/2026): anche i suoni delle REGOLE (desc["suoni_regole"]: le voci che partono dalle Sub) sono file del
	# tavolo: si copiano accanto al tavolo come gli altri (`copia`), si esportano e si contano nel registro delle licenze.
	var regole_file := SuoniRegole.file_usati(desc)
	for rel in regole_file:
		out[str(rel)] = int(out.get(str(rel), 0)) + int(regole_file[rel])
	return out

## COPIA DEI SUONI DI UN TAVOLO IMPORTATO accanto al file del tavolo (`<cartella>/suoni/`), SOLO quelli agganciati a un
## evento. Sorgente: la cartella `sounds/` del pack VPX (`desc["vpx_pack"]`, che nei tavoli importati può essere scritta
## in modo relativo). Un file già copiato con la stessa dimensione non si ricopia (salvare spesso non costa niente).
## Restituisce {"file": quanti copiati, "mb": MB copiati, "totali": quanti servono, "mancanti": [nomi]}.
static func copia(desc: Dictionary, cartella: String) -> Dictionary:
	var out := {"file": 0, "mb": 0.0, "totali": 0, "mancanti": []}
	var usati := file_usati(desc)
	out["totali"] = usati.size()
	if usati.is_empty() or cartella == "":
		return out
	var pack := sorgente(desc, cartella)
	if pack == "":
		out["mancanti"] = usati.keys()
		return out
	var suoni_pack := pack.path_join("sounds")
	var dest := cartella.path_join(CARTELLA)
	for rel in usati:
		var nome := str(rel).get_file()
		var da := suoni_pack.path_join(nome)
		var a := dest.path_join(nome)
		if FileAccess.file_exists(a) and FileAccess.get_file_as_bytes(a).size() == FileAccess.get_file_as_bytes(da).size():
			continue
		if not FileAccess.file_exists(da):
			out["mancanti"].append(nome)
			continue
		DirAccess.make_dir_recursive_absolute(dest)
		if DirAccess.copy_absolute(da, a) != OK:
			out["mancanti"].append(nome)
			continue
		out["file"] = int(out["file"]) + 1
		out["mb"] = float(out["mb"]) + float(FileAccess.get_file_as_bytes(a).size()) / 1048576.0
	return out

## Cartella `sounds/` del pack di VPX da cui copiare: `desc["vpx_pack"]` così com'è, poi rispetto alla cartella del
## tavolo e alla sua cartella superiore (nei tavoli importati il pack è scritto in modo relativo, es.
static func sorgente(desc: Dictionary, cartella: String) -> String:
	var p := PercorsiVPX.percorso_vpx(desc, "vpx_pack", cartella)
	if p == "":
		return ""
	if DirAccess.dir_exists_absolute(p) or DirAccess.open(p) != null:
		return p
	# compatibilità: un pack scritto relativo rispetto alla cartella superiore del tavolo (tavoli molto vecchi)
	if not p.is_absolute_path() and not p.begins_with("res://") and not p.begins_with("user://") and cartella != "":
		var c := cartella.get_base_dir().path_join(p)
		if DirAccess.dir_exists_absolute(c) or DirAccess.open(c) != null:
			return c
	return ""

## Riga per il rapporto dell'importazione: quanti pezzi hanno un suono del tavolo, quanti file, quanti suoni non
## agganciabili (con il perché più comune). "" se il tavolo non ha niente da dire sui suoni.
static func riassunto(desc: Dictionary) -> String:
	var t := desc.get(CHIAVE, {})
	var pezzi := 0
	var eventi := 0
	var suoni := 0
	var casuali := 0
	if t is Dictionary:
		for id in t:
			var ev = t[id]
			if not ev is Dictionary or ev.is_empty():
				continue
			pezzi += 1
			for k in ev:
				var voce = ev[k]
				if not voce is Dictionary:
					continue
				eventi += 1
				suoni += (voce.get("suoni", []) as Array).size()
				if bool(voce.get("caso", false)):
					casuali += 1
	if pezzi == 0:
		return ""
	return "Suoni dei pezzi: %d pezzi, %d eventi agganciati (%d suoni%s), file %d" % [pezzi, eventi, suoni,
		", %d scelti a caso dallo script" % casuali if casuali > 0 else "", file_usati(desc).size()]

## Riga per il rapporto: i suoni che lo script fa partire ma che non si possono agganciare (perché).
static func riassunto_non_agganciabili(desc: Dictionary) -> String:
	var l = desc.get(CHIAVE_NO, [])
	if not l is Array or l.is_empty():
		return ""
	var motivi := {}
	for e in l:
		if e is Dictionary:
			var m := str(e.get("perche", "?"))
			motivi[m] = int(motivi.get(m, 0)) + 1
	var parti: Array = []
	for m in motivi:
		parti.append("%d %s" % [int(motivi[m]), m])
	return "Suoni non agganciabili: %d (%s)" % [(l as Array).size(), "; ".join(parti)]
