# SPDX-License-Identifier: GPL-3.0-or-later
# CP12c — licenze delle risorse del tavolo e crediti del gioco esportato.
class_name LicenzePro
extends RefCounted

const CARTELLA_MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello_vupiics"
const AUTORE_MODELLO := "Visual Pinball X, example table"
const FONTE_MODELLO := "https://github.com/vpinball/vpinball"
const LICENZA_MODELLO := "GPL-3.0-or-later"

# Sottocartelle del modello -> elenco dei nomi file senza estensione (minuscoli).
static var _elenchi: Dictionary = {}
static var _md5_file: Dictionary = {}


static func _base(nome_file: String) -> String:
	return nome_file.get_basename().to_lower()


# Impronte md5 dei file del modello nella sottocartella, calcolate una volta sola.
static func _impronte(sottocartella: String) -> Dictionary:
	if _elenchi.has(sottocartella):
		return _elenchi[sottocartella]
	var fuori: Dictionary = {}
	var cart := CARTELLA_MODELLO.path_join(sottocartella)
	var d := DirAccess.open(cart)
	if d != null:
		for f in d.get_files():
			var md5 := FileAccess.get_md5(cart.path_join(f))
			if md5 != "":
				fuori[md5] = _base(f)
	_elenchi[sottocartella] = fuori
	return fuori


static func _md5_di(percorso: String) -> String:
	if percorso == "" or not FileAccess.file_exists(percorso):
		return ""
	var k := percorso + "|" + str(FileAccess.get_modified_time(percorso))
	if _md5_file.has(k):
		return str(_md5_file[k])
	var md5 := FileAccess.get_md5(percorso)
	_md5_file[k] = md5
	return md5


static func _file_di(doc, tipo: String, nome: String) -> String:
	var p := ""
	if tipo == "immagine":
		if doc.immagini is Dictionary and doc.immagini.get(nome) is Dictionary:
			p = str(doc._percorso_file_risorsa("immagine", doc.immagini[nome]))
	elif tipo == "suono":
		if doc.suoni is Dictionary and doc.suoni.get(nome) is Dictionary:
			p = str(doc._percorso_file_risorsa("suono", doc.suoni[nome]))
	elif tipo == "modello":
		if doc.pezzi is Dictionary and doc.pezzi.get(nome) is Dictionary:
			var pezzo: Dictionary = doc.pezzi[nome]
			var mesh := str(pezzo.get("mesh", ""))
			if mesh != "":
				p = str(doc.cartella_mesh(pezzo)).path_join(mesh)
	if p == "" or not FileAccess.file_exists(p):
		return ""
	return p


# Vero se il file della risorsa nel documento ha la stessa impronta di un file del modello.
static func _del_modello(doc, tipo: String, nome: String) -> bool:
	var sotto := "images"
	if tipo == "suono":
		sotto = "sounds"
	elif tipo == "modello":
		sotto = "meshes"
	var md5 := _md5_di(_file_di(doc, tipo, nome))
	if md5 == "":
		return false
	return _impronte(sotto).has(md5)


static func _tipo_di(chiave: String) -> String:
	var i := chiave.find(":")
	return chiave.substr(0, i) if i >= 0 else ""


static func _nome_di(chiave: String) -> String:
	var i := chiave.find(":")
	return chiave if i < 0 else chiave.substr(i + 1)


static func _licenze_doc(doc) -> Dictionary:
	if doc.gioco is Dictionary and doc.gioco.get("licenze") is Dictionary:
		return doc.gioco["licenze"]
	return {}


static func risorse(doc) -> Array:
	var visti := {}
	var chiavi: Array = []
	if doc.immagini is Dictionary:
		for n in doc.immagini.keys():
			var k := "immagine:" + str(n)
			if not visti.has(k):
				visti[k] = true
				chiavi.append(k)
	if doc.suoni is Dictionary:
		for n in doc.suoni.keys():
			var k2 := "suono:" + str(n)
			if not visti.has(k2):
				visti[k2] = true
				chiavi.append(k2)
	if doc.pezzi is Dictionary:
		for n in doc.pezzi.keys():
			var p = doc.pezzi[n]
			if p is Dictionary and str(p.get("$type", "")) == "primitive" and bool(p.get("use_mesh", false)) and str(p.get("mesh", "")) != "":
				var k3 := "modello:" + str(n)
				if not visti.has(k3):
					visti[k3] = true
					chiavi.append(k3)
	var lic := _licenze_doc(doc)
	var voci: Array = []
	for chiave in chiavi:
		var tipo := _tipo_di(chiave)
		var nome := _nome_di(chiave)
		var voce: Dictionary = lic.get(chiave, {}) if lic.get(chiave) is Dictionary else {}
		var autore := str(voce.get("autore", ""))
		var fonte := str(voce.get("fonte", ""))
		var licenza := str(voce.get("licenza", ""))
		var modifiche := str(voce.get("modifiche", ""))
		var del_mod := _del_modello(doc, tipo, nome)
		if del_mod:
			if autore == "":
				autore = AUTORE_MODELLO
			if fonte == "":
				fonte = FONTE_MODELLO
		if licenza == "":
			licenza = LICENZA_MODELLO if del_mod else "sconosciuta"
		voci.append({
			"chiave": chiave,
			"tipo": tipo,
			"nome": nome,
			"autore": autore,
			"fonte": fonte,
			"licenza": licenza,
			"modifiche": modifiche,
		})
	voci.sort_custom(func(a, b):
		if a["tipo"] != b["tipo"]:
			return a["tipo"] < b["tipo"]
		var na: String = str(a["nome"]).to_lower()
		var nb: String = str(b["nome"]).to_lower()
		if na != nb:
			return na < nb
		return a["chiave"] < b["chiave"])
	return voci


# Chiavi la cui licenza è sconosciuta o non è una sigla nota di LicenzeProgetto.LICENZE.
static func mancanti(doc) -> Array:
	var fuori: Array = []
	for r in risorse(doc):
		var l := str(r.get("licenza", ""))
		if l == "" or l == "sconosciuta" or not LicenzeProgetto.LICENZE.has(l):
			fuori.append(str(r.get("chiave", "")))
	return fuori


# Risorse non libere: licenza sconosciuta oppure licenza nota ma non libera.
static func non_libere(doc) -> Array:
	var fuori: Array = []
	for r in risorse(doc):
		var l := str(r.get("licenza", ""))
		if not LicenzeProgetto.LICENZE.has(l):
			fuori.append(str(r.get("chiave", "")))
		elif not bool(LicenzeProgetto.LICENZE[l].get("libera", false)):
			fuori.append(str(r.get("chiave", "")))
	return fuori


static func imposta(doc, chiavi: Array, campi: Dictionary) -> String:
	var copia: Dictionary = {}
	var attuale = doc.gioco.get("licenze", {}) if doc.gioco is Dictionary else {}
	if attuale is Dictionary:
		copia = attuale.duplicate(true)
	for k in chiavi:
		var chiave := str(k)
		var voce: Dictionary = {}
		if copia.get(chiave) is Dictionary:
			voce = copia[chiave].duplicate(true)
		for campo in campi.keys():
			voce[str(campo)] = campi[campo]
		copia[chiave] = voce
	return str(doc.imposta_gioco("licenze", copia))


static func _licenza_lunga(sigla: String) -> String:
	if LicenzeProgetto.LICENZE.has(sigla):
		var n := str(LicenzeProgetto.LICENZE[sigla].get("nome", ""))
		if n != "":
			return n
	return sigla


static func _riga_risorsa(r: Dictionary) -> String:
	return "- %s | autore: %s | licenza: %s | fonte: %s | modifiche: %s" % [
		str(r.get("nome", "")),
		str(r.get("autore", "")),
		_licenza_lunga(str(r.get("licenza", ""))),
		str(r.get("fonte", "")),
		str(r.get("modifiche", "")),
	]


## D38: registro in tabella delle risorse del tavolo, coerente con CREDITI_E_LICENZE.txt.
static func testo_registro(doc) -> String:
	var righe: Array = ["# Registro delle risorse del tavolo", "", "| Risorsa | Tipo | Autore | Fonte | Licenza |", "|---|---|---|---|---|"]
	for r in risorse(doc):
		var l := str(r.get("licenza", ""))
		var nota := _licenza_lunga(l)
		if l == "" or l == "sconosciuta" or not LicenzeProgetto.LICENZE.has(l):
			nota = "DA DICHIARARE"
		var celle: Array = []
		for c in [r.get("nome", ""), r.get("tipo", ""), r.get("autore", ""), r.get("fonte", ""), nota]:
			celle.append(str(c).replace("|", "/").replace("\n", " "))
		righe.append("| " + " | ".join(celle) + " |")
	righe.append("")
	righe.append("Fondo del tavolo: fotografato dall'editor con le risorse qui sopra. Crediti completi in CREDITI_E_LICENZE.txt.")
	righe.append("")
	return "\n".join(righe)


static func testo_crediti(doc) -> String:
	var righe: Array = []
	var nome_tavola := ""
	if doc.tavola is Dictionary:
		nome_tavola = str(doc.tavola.get("name", ""))
	var titolo := str(doc.gioco.get("titolo", nome_tavola)) if doc.gioco is Dictionary else nome_tavola
	if titolo == "":
		titolo = nome_tavola
	righe.append(titolo)
	righe.append("")
	var crediti := str(doc.gioco.get("crediti", "")) if doc.gioco is Dictionary else ""
	if crediti != "":
		righe.append(crediti)
		righe.append("")
	righe.append("Risorse del tavolo")
	var con_licenza: Array = []
	var da_completare: Array = []
	for r in risorse(doc):
		var l := str(r.get("licenza", ""))
		if l == "" or l == "sconosciuta" or not LicenzeProgetto.LICENZE.has(l):
			da_completare.append(r)
		else:
			con_licenza.append(r)
	for r in con_licenza:
		righe.append(_riga_risorsa(r))
	if con_licenza.is_empty():
		righe.append("- nessuna")
	if not da_completare.is_empty():
		righe.append("")
		righe.append("DA COMPLETARE")
		for r in da_completare:
			righe.append(_riga_risorsa(r))
	righe.append("")
	righe.append("Motore e programma")
	righe.append("- TheMelooh Pinball Studio — editor e gioco — GPL-3.0-or-later")
	righe.append("- Fisica e script di Visual Pinball X (VUPIICS) — GPL-3.0-or-later")
	righe.append("- Godot Engine — MIT")
	for rr in LicenzeProgetto.RISORSE_EDITOR:
		if not (rr is Dictionary):
			continue
		var riga := "- %s | autore: %s | licenza: %s | fonte: %s" % [
			str(rr.get("nome", "")),
			str(rr.get("autore", "")),
			str(rr.get("licenza", "")),
			str(rr.get("fonte", "")),
		]
		var url := str(rr.get("url", ""))
		if url != "":
			riga += " | " + url
		var mod := str(rr.get("modifiche", ""))
		if mod != "":
			riga += " | modifiche: " + mod
		righe.append(riga)
	righe.append("")
	righe.append("I testi completi sono nella cartella LICENZE.")
	righe.append("")
	return "\n".join(righe)


static func _assoluto(percorso: String) -> String:
	if percorso.begins_with("user://") or percorso.begins_with("res://"):
		return ProjectSettings.globalize_path(percorso)
	return percorso


static func _copia_cartella(da: String, a: String) -> String:
	var err := DirAccess.make_dir_recursive_absolute(a)
	if err != OK:
		return "cartella non creata: " + a
	var d := DirAccess.open(da)
	if d == null:
		return "cartella non leggibile: " + da
	for f in d.get_files():
		var e := DirAccess.copy_absolute(da.path_join(f), a.path_join(f))
		if e != OK:
			return "copia fallita: " + f
	for s in d.get_directories():
		var e2 := _copia_cartella(da.path_join(s), a.path_join(s))
		if e2 != "":
			return e2
	return ""


static func _rimuovi_cartella(percorso: String) -> void:
	var d := DirAccess.open(percorso)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(percorso.path_join(f))
	for s in d.get_directories():
		_rimuovi_cartella(percorso.path_join(s))
	DirAccess.remove_absolute(percorso)


# Scrive CREDITI_E_LICENZE.txt e la cartella LICENZE/ nella cartella del gioco. "" = riuscito.
static func scrivi(doc, cartella: String) -> String:
	if cartella == "":
		return "cartella vuota"
	var base := _assoluto(cartella)
	var err := DirAccess.make_dir_recursive_absolute(base)
	if err != OK:
		return "cartella non creata: " + base
	var f := FileAccess.open(base.path_join("CREDITI_E_LICENZE.txt"), FileAccess.WRITE)
	if f == null:
		return "non scrivo CREDITI_E_LICENZE.txt"
	f.store_string(testo_crediti(doc))
	f.close()
	var fr := FileAccess.open(base.path_join("LICENZE_GRAFICA_E_MUSICA.md"), FileAccess.WRITE)
	if fr == null:
		return "non scrivo LICENZE_GRAFICA_E_MUSICA.md"
	fr.store_string(testo_registro(doc))
	fr.close()
	var c_era := DirAccess.dir_exists_absolute(base.path_join("LICENSES"))
	LicenzeProgetto.scrivi_licenze(base)
	var da := base.path_join("LICENSES")
	var a := base.path_join("LICENZE")
	if not DirAccess.dir_exists_absolute(da):
		return "cartella LICENSES non creata"
	var e := _copia_cartella(da, a)
	if e != "":
		return e
	if not c_era:
		_rimuovi_cartella(da)
	return ""
