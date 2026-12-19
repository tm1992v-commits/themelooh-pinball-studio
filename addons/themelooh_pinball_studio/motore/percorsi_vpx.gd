# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## PERCORSI DELLA COTTURA E DEL PACK (E2, 19/12/2026): UN SOLO POSTO che risolve le chiavi del tavolo
## `desc["vpx_cottura"]`, `desc["vpx_pack"]`, `desc["vpx_immagini"]`, `desc["vpx_fisica"]`.
## Regole (valgono per ogni tavolo, D-029):
##  - argomento da riga di comando `--vpx_cottura=` / `--vpx_pack=`: ha la priorità (come faceva `_pack_dello_script`);
##  - valore assoluto (o `res://` / `user://`): resta così com'è;
##  - valore RELATIVO: si risolve rispetto alla cartella del file `.tavolo` (argomento `cartella_tavolo`, oppure la
##    cartella corrente del tavolo aperto in questo processo, `PercorsiVPX.cartella_tavolo`). In un gioco esportato la
##    cartella del tavolo è `res://gioco/` e le chiavi scritte dall'esportazione sono «cottura», «pack», «pack/images».
## Se non si conosce nessuna cartella, il valore torna com'era (compatibilità con i percorsi relativi di prima).
class_name PercorsiVPX

## Le quattro chiavi del tavolo che puntano a file della cottura o del pack.
const CHIAVI := ["vpx_cottura", "vpx_pack", "vpx_immagini", "vpx_fisica"]
## Argomenti da riga di comando che hanno la precedenza sulla chiave omonima del tavolo.
const ARGOMENTI := ["vpx_cottura", "vpx_pack"]
## Cartella del file `.tavolo` del tavolo in uso in questo processo (la imposta chi apre il tavolo: `main.gd`,
## `FileTavolo` / `ProgettoEditor.apri` / `ProgettoEditor.salva`, le prove). "" = sconosciuta.
static var cartella_tavolo := ""

## Risolve la chiave `chiave` del tavolo: argomento prioritario, assoluto invariato, relativo rispetto a `cartella_tavolo`.
static func percorso_vpx(desc: Dictionary, chiave: String, cartella_tavolo_arg := "") -> String:
	# 1) argomento da riga di comando (solo per le chiavi che ne hanno uno): prioritario
	if chiave in ARGOMENTI and Parametri.argomenti.has(chiave):
		var arg := str(Parametri.arg(chiave)).strip_edges()
		if arg != "":
			return arg
	var v := str(desc.get(chiave, "")).strip_edges()
	if v == "":
		return ""
	# 2) già un percorso completo (o una risorsa di Godot): così com'è
	if v.begins_with("res://") or v.begins_with("user://") or v.is_absolute_path():
		return v
	# 3) relativo: rispetto alla cartella del tavolo
	var base := cartella_tavolo_arg if cartella_tavolo_arg != "" else cartella_tavolo
	if base == "":
		return v
	return base.path_join(v).simplify_path()
