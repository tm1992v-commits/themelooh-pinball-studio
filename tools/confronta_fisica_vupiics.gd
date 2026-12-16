# SPDX-License-Identifier: GPL-3.0-or-later
## CONFRONTO DELLA FISICA DEL TAVOLO CHIESTA AL MOTORE CON LA COTTURA DI VUPIICS (compito F3, 16/12/2026).
## Per ogni --cottura=CARTELLA:
##  1. legge <cottura>/tavolo/table.json (i campi del tavolo, con i nomi del formato JSON di VUPIICS) e chiama
##     MotoreVPX.fisica_tavolo (che usa il codice ORIGINALE di VUPIICS: il lerp di core/player.cpp:654-656 e
##     PhysicsEngine::SetGravity, più il materiale del piano di PhysicsEngine.cpp:314-317 / Export2D.cpp:6077-6078);
##  2. confronta i numeri ottenuti con <cottura>/editor2d.json → fisica (quelli con cui VUPIICS ha davvero giocato il
##     tavolo) BIT A BIT, come float32 (pendenza_gradi, gravita_forza, gravita[0..2], piano: attrito, elasticita,
##     caduta_elasticita, dispersione_gradi); riga finale «==== FISICA TAVOLO: uguale|diversa ====»;
##  3. costruisce il mondo C++ (MotoreVPX, classe nativa) con la sezione fisica di quella cottura e stampa in esadecimale
##     i 3 float di m_gravity del motore VERO (PhysicsEngine::GetGravity): con i dati della cottura dev'essere identico
##     bit a bit a fisica.gravita; rifà lo stesso con la fisica dei soli dati vecchi (senza pendenza_gradi/gravita_forza,
##     pendenza e forza ricavate dal vettore gravità) per mostrare la differenza di prima della correzione.
## Nessun nome di tavolo o di pezzo qui dentro: vale per qualunque cartella di cottura.
## Uso: godot --headless --path . res://tools/confronta_fisica_vupiics.tscn -- --cottura=CARTELLA [--cottura=ALTRA]
## Legge soltanto: non scrive niente.
extends Node

## i numeri di «fisica» che questo strumento confronta, con il nome che hanno nella cottura
const SCALARI := ["pendenza_gradi", "gravita_forza"]
const PIANO := ["attrito", "elasticita", "caduta_elasticita", "dispersione_gradi"]
var _diversi := 0


func _ready() -> void:
	await get_tree().process_frame
	var cartelle := _cartelle()
	if cartelle.is_empty():
		print("CONFRONTO FISICA TAVOLO: manca l'argomento --cottura=CARTELLA")
		get_tree().quit(2)
		return
	if not ClassDB.class_exists("MotoreVPX"):
		print("CONFRONTO FISICA TAVOLO: la classe nativa MotoreVPX non e' caricata")
		get_tree().quit(3)
		return
	for c in cartelle:
		_confronta(c)
	print("==== FISICA TAVOLO: %s ====" % ("uguale" if _diversi == 0 else "diversa"))
	get_tree().quit(0 if _diversi == 0 else 1)


## tutte le cartelle passate con --cottura= (anche più d'una), nell'ordine della riga di comando
func _cartelle() -> Array:
	var out: Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cottura="):
			var c := a.substr("--cottura=".length())
			if c != "" and not out.has(c):
				out.append(c)
	if out.is_empty():
		var c := Parametri.arg("cottura")
		if c != "":
			out.append(c)
	return out


func _confronta(cartella: String) -> void:
	print("cottura: %s" % cartella)
	var tavolo = _json(cartella.path_join("tavolo/table.json"))
	if not tavolo is Dictionary:
		print("  table.json non leggibile: confronto saltato")
		_diversi += 1
		return
	var ed = _json(cartella.path_join("editor2d.json"))
	if not ed is Dictionary or not ed.get("fisica", null) is Dictionary:
		print("  editor2d.json non leggibile o senza «fisica»: confronto saltato")
		_diversi += 1
		return
	var fis: Dictionary = ed["fisica"]
	var ottenuta: Dictionary = MotoreVPX.fisica_tavolo(tavolo)
	var piano_att: Dictionary = fis.get("piano", {}) if fis.get("piano", {}) is Dictionary else {}
	var piano_ott: Dictionary = ottenuta.get("piano", {}) if ottenuta.get("piano", {}) is Dictionary else {}
	for k in SCALARI:
		_confronta_uno(k, float(ottenuta.get(k, NAN)), float(fis.get(k, NAN)))
	var gr_ott: Array = ottenuta.get("gravita", [])
	var gr_att: Array = fis.get("gravita", [])
	for i in 3:
		_confronta_uno("gravita[%d]" % i, float(gr_ott[i]) if i < gr_ott.size() else NAN,
			float(gr_att[i]) if i < gr_att.size() else NAN)
	for k in PIANO:
		_confronta_uno("piano." + k, float(piano_ott.get(k, NAN)), float(piano_att.get(k, NAN)))
	_prova_mondo(fis)


## un numero: uguale solo se i due float32 hanno gli stessi 32 bit
func _confronta_uno(nome: String, motore: float, cottura: float) -> void:
	var a := _esadecimale(motore)
	var b := _esadecimale(cottura)
	var uguale := a == b
	if not uguale:
		_diversi += 1
	print("  %-26s motore 0x%s %s | cottura 0x%s %s -> %s" % [nome, a, _decimale(motore), b, _decimale(cottura),
		"uguale" if uguale else "DIVERSO"])


## Il mondo C++ costruito con la sezione «fisica» della cottura deve avere m_gravity (PhysicsEngine::GetGravity)
## identico bit a bit a fisica.gravita. Si stampa anche il mondo con i soli dati vecchi (pendenza e forza ricavate dal
## vettore gravità, cioè com'era prima di F3) per vedere la differenza.
func _prova_mondo(fis: Dictionary) -> void:
	var att: Array = fis.get("gravita", [0.0, 0.0, 0.0])
	for vecchi in [false, true]:
		var f: Dictionary = fis.duplicate(true)
		if vecchi:
			f.erase("pendenza_gradi")
			f.erase("gravita_forza")
		var r: Dictionary = CaricaVPX.da_info({"fisica": f, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": [], "elementi": []})
		var fisica = r.get("fisica")
		var gm = fisica.mondo.gravita_mondo() if fisica != null and fisica.mondo != null else PackedFloat32Array()
		if gm.size() != 3:
			print("  mondo C++ (%s): non costruito (%s)" % ["dati vecchi" if vecchi else "fisica della cottura", fisica.perche_gdscript if fisica != null else "?"])
			_diversi += 1
			continue
		var uguale := true
		var riga: Array = []
		for i in 3:
			var a := _esadecimale(gm[i])
			var b := _esadecimale(float(att[i]))
			if a != b:
				uguale = false
			riga.append("0x%s %s" % [a, _decimale(gm[i])])
		print("  m_gravity del mondo C++ (%s): %s -> %s" % ["fisica della cottura" if not vecchi else "soli dati vecchi di prima di F3",
			", ".join(riga), ("identica a fisica.gravita bit a bit" if uguale else "DIVERSA da fisica.gravita") if not vecchi else "differenza di prima della correzione"])
		if not vecchi and not uguale:
			_diversi += 1


func _json(percorso: String):
	if not FileAccess.file_exists(percorso):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(percorso))


## i 32 bit del float32 che contiene questo numero, in esadecimale
func _esadecimale(v: float) -> String:
	return "%08x" % PackedFloat32Array([v]).to_byte_array().decode_u32(0)


func _decimale(v: float) -> String:
	return str(PackedFloat32Array([v])[0])
