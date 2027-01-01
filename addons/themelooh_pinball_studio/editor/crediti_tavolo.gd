# SPDX-License-Identifier: GPL-3.0-or-later
## 01/01/2027: testo dei crediti del tavolo, pronto e libero. Chiave ASSENTE = mai scritto (si propone il modello),
## chiave presente = vale cosi' com'e', anche vuota. Il file che l'autore apre col blocco note ha in cima le istruzioni
## con # (non si vedono nel gioco); il gioco mostra subito il testo nuovo senza riesportare.
extends RefCounted

const SEGNA_NOME := "(scrivi qui il tuo nome)"
const SEGNA_SEZIONE := "(scrivi qui: nome - che cosa ha fatto - licenza - sito)"
const SEZIONI := ["SCRIPT E MECCANICHE", "GRAFICA E ANIMAZIONI", "MUSICHE E SUONI", "COLLABORATORI"]
const ISTRUZIONI := "# CREDITI DEL TAVOLO - si apre col blocco note e si cambia liberamente.\n# Il gioco mostra subito il testo nuovo, senza riesportare il tavolo.\n# Le righe che cominciano con # non si vedono nel gioco.\n# Le righe vuote separano i blocchi del testo.\n# Le attribuzioni obbligatorie stanno in CREDITI_E_LICENZE.txt."

## Testo pronto del tavolo: titolo, autore e le quattro sezioni con la riga segnaposto.
static func modello(titolo: String, autore: String) -> String:
	var blocchi: Array = [titolo.to_upper()]
	blocchi.append(("UN PINBALL DI " + autore.strip_edges().to_upper()) if autore.strip_edges() != "" else SEGNA_NOME)
	for sez in SEZIONI:
		blocchi.append(str(sez) + "\n" + SEGNA_SEZIONE)
	return "\n\n".join(blocchi)

## Il testo dei crediti del tavolo: quello scritto se la chiave c'e' (anche vuota), altrimenti il modello.
static func testo(campi: Dictionary, titolo: String, autore: String) -> String:
	if campi.has("crediti"):
		return str(campi["crediti"])
	return modello(titolo, autore)

## Testo per il gioco: via i segnaposto (e i titoli rimasti vuoti solo per quello), righe vuote mai doppie.
static func per_gioco(t: String) -> String:
	var righe: Array = Array(t.split("\n"))
	var out: Array = []
	var i := 0
	while i < righe.size():
		var riga := str(righe[i])
		var s := riga.strip_edges()
		if s == SEGNA_NOME or s == SEGNA_SEZIONE:
			i += 1
			continue
		if _titolo_maiuscolo(s) and _sotto_c_era_solo_segnaposto(righe, i):
			i += 1
			continue
		if s == "":
			if not out.is_empty() and str(out[-1]) != "":
				out.append("")
		else:
			out.append(riga)
		i += 1
	return "\n".join(out).strip_edges()

static func _titolo_maiuscolo(s: String) -> bool:
	return s != "" and s == s.to_upper() and s != s.to_lower()

static func _sotto_c_era_solo_segnaposto(righe: Array, i: int) -> bool:
	var j := i + 1
	var segnaposto := false
	while j < righe.size():
		var s := str(righe[j]).strip_edges()
		if s == "":
			break
		if s == SEGNA_NOME or s == SEGNA_SEZIONE:
			segnaposto = true
		else:
			return false
		j += 1
	return segnaposto

## Testo del file da aprire col blocco note: istruzioni con #, riga vuota, poi il testo.
static func in_file(t: String) -> String:
	return ISTRUZIONI + "\n\n" + t

## Testo letto dal file: via il BOM, i \r e il primo blocco di righe con # (le istruzioni).
static func da_file(contenuto: String) -> String:
	var c := contenuto
	if c.length() > 0 and c.unicode_at(0) == 0xFEFF:
		c = c.substr(1)
	var righe: Array = Array(c.replace("\r", "").split("\n"))
	var i := 0
	while i < righe.size() and str(righe[i]).strip_edges().begins_with("#"):
		i += 1
	while i < righe.size() and str(righe[i]).strip_edges() == "":
		i += 1
	return "\n".join(righe.slice(i)).strip_edges()
