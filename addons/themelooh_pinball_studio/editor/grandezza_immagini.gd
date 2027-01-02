# SPDX-License-Identifier: GPL-3.0-or-later
## Grandezza delle immagini per i profili di esportazione.
##
## A che serve: quando si esporta il gioco, il profilo scelto decide quanto
## grandi restano le immagini copiate nella cartella del gioco. Un gioco per
## uno schermo piccolo (cabinato, telefono) con immagini più piccole occupa
## meno memoria e va più veloce.
## Come si spegne: si sceglie il profilo «intera» (nome «Originale»), che copia
## i file byte per byte, senza rimpicciolire, ritagliare o convertire (01/01/2027).
## Prova: tests/test_grandezza_immagini.tscn.
## Problemi e rimedi: se i bordi risultano poco nitidi si sceglie un profilo
## più grande e si riesporta. Gli originali della cottura non cambiano mai:
## si lavora solo sulla copia già messa nel gioco.
extends RefCounted

const PROFILI := {
	"intera": {"nome": "Originale", "fattore": 1.0},
	"tre_quarti": {"nome": "Tre quarti", "fattore": 0.75},
	"due_terzi": {"nome": "Due terzi", "fattore": 0.6667},
	"meta": {"nome": "Metà", "fattore": 0.5},
}
const PREDEFINITO := "intera"
const FILE := "esportazione.json"
const LATO_MINIMO := 256

const NOMI_RIDUCIBILI := ["fondo.png", "sopra.png", "sfondo.png", "atlas.png"]


## Legge il profilo scelto dalla chiave "grandezza_immagini" di esportazione.json.
## File assente, rotto o chiave sconosciuta -> PREDEFINITO.
static func leggi(cartella_progetto: String) -> String:
	if cartella_progetto.strip_edges().is_empty():
		return PREDEFINITO
	var percorso := cartella_progetto.path_join(FILE)
	if not FileAccess.file_exists(percorso):
		return PREDEFINITO
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	if not letto is Dictionary:
		return PREDEFINITO
	var dati: Dictionary = letto
	var profilo: Variant = dati.get("grandezza_immagini", null)
	if profilo is String and PROFILI.has(profilo):
		return profilo
	return PREDEFINITO


## Altezza di fondo.png della cottura, letta dai primi 24 byte del PNG (senza
## caricare l'immagine). File assente o non PNG -> 0.
static func altezza_cottura(cartella_cottura: String) -> int:
	var cartella := cartella_cottura.strip_edges()
	if cartella.is_empty():
		return 0
	var percorso := cartella.path_join("fondo.png")
	if not FileAccess.file_exists(percorso):
		return 0
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return 0
	var testa := f.get_buffer(24)
	f.close()
	if testa.size() < 24:
		return 0
	if testa[0] != 0x89 or testa[1] != 0x50 or testa[2] != 0x4E or testa[3] != 0x47:
		return 0
	return (testa[20] << 24) | (testa[21] << 16) | (testa[22] << 8) | testa[23]


## Testo del profilo per il menu: con l'altezza nota mostra l'altezza ridotta.
static func etichetta(profilo: String, altezza: int) -> String:
	if not PROFILI.has(profilo):
		return ""
	var nome := str(PROFILI[profilo]["nome"])
	if profilo == "intera":
		if altezza <= 0:
			return "%s · immagini intatte" % nome
		return "%s · alta %d punti · immagini intatte" % [nome, altezza]
	if altezza <= 0:
		return nome
	var fattore: float = PROFILI[profilo]["fattore"]
	return "%s · alta %d punti" % [nome, roundi(altezza * fattore)]


## Scrive il profilo scelto in esportazione.json, conservando le altre chiavi.
static func scrivi(cartella_progetto: String, profilo: String) -> bool:
	if cartella_progetto.strip_edges().is_empty() or not PROFILI.has(profilo):
		return false
	var percorso := cartella_progetto.path_join(FILE)
	var dati := {}
	if FileAccess.file_exists(percorso):
		var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(percorso))
		if not letto is Dictionary:
			return false
		dati = letto
	dati["grandezza_immagini"] = profilo
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(dati, "  ", false))
	f.close()
	return true


## True per le immagini che si possono ridurre: fondo.png, sopra.png, sfondo.png,
## atlas.png e atlas_N.png (con N numero).
static func da_ridurre(nome: String) -> bool:
	var n := nome.to_lower()
	if NOMI_RIDUCIBILI.has(n):
		return true
	if not (n.begins_with("atlas_") and n.ends_with(".png")):
		return false
	var numero := n.substr(6, n.length() - 10)
	if numero.is_empty():
		return false
	for c in numero:
		if not "0123456789".contains(c):
			return false
	return true


## Riduce le immagini della COPIA già messa nel gioco (cartella_cottura) secondo
## il profilo. Ritorna {"ok", "immagini", "mb_prima", "mb_dopo", "errore"}.
static func riduci(cartella_cottura: String, profilo: String) -> Dictionary:
	var risultato := {"ok": true, "immagini": 0, "mb_prima": 0.0, "mb_dopo": 0.0, "errore": ""}
	if not PROFILI.has(profilo) or profilo == "intera":
		return risultato
	var fattore: float = PROFILI[profilo]["fattore"]
	var cartella := cartella_cottura.strip_edges()
	if cartella.is_empty() or not DirAccess.dir_exists_absolute(cartella):
		return risultato
	for nome in DirAccess.get_files_at(cartella):
		if not da_ridurre(nome):
			continue
		var percorso := cartella.path_join(nome)
		var percorso_assoluto := percorso if percorso.is_absolute_path() else ProjectSettings.globalize_path(percorso)
		var im := Image.load_from_file(percorso_assoluto)
		if im == null or im.is_empty():
			risultato["ok"] = false
			risultato["errore"] = "immagine non leggibile: %s" % nome
			return risultato
		var larghezza := im.get_width()
		var altezza := im.get_height()
		if larghezza <= LATO_MINIMO or altezza <= LATO_MINIMO:
			continue
		risultato["mb_prima"] = float(risultato["mb_prima"]) + _mb(im)
		if is_equal_approx(fattore, 0.5) and larghezza % 2 == 0 and altezza % 2 == 0:
			im.shrink_x2()
		else:
			im.resize(roundi(larghezza * fattore), roundi(altezza * fattore), Image.INTERPOLATE_BILINEAR)
		risultato["mb_dopo"] = float(risultato["mb_dopo"]) + _mb(im)
		if im.save_png(percorso_assoluto) != OK:
			risultato["ok"] = false
			risultato["errore"] = "salvataggio fallito: %s" % nome
			return risultato
		risultato["immagini"] = int(risultato["immagini"]) + 1
	return risultato


## Riga da mostrare nel riepilogo dell'esportazione ("" se nessuna immagine ridotta).
static func riga(r: Dictionary) -> String:
	var n := int(r.get("immagini", 0))
	if n <= 0:
		return ""
	return " · immagini ridotte: %d (%d -> %d MB)" % [n, roundi(float(r.get("mb_prima", 0.0))), roundi(float(r.get("mb_dopo", 0.0)))]


static func _mb(im: Image) -> float:
	var larghezza := im.get_width()
	var altezza := im.get_height()
	if larghezza <= 0 or altezza <= 0:
		return 0.0
	var byte_per_pixel := float(im.get_data_size()) / float(larghezza * altezza)
	return float(larghezza) * float(altezza) * byte_per_pixel / 1000000.0
