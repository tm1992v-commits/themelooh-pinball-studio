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
## 21/12/2026: se il risultato `res://` ESISTE come file/cartella VERA sul disco si restituisce il percorso di disco
## (`PercorsiVPX.su_disco`), perché nel gioco esportato `DirAccess` su `res://` guarda SOLO dentro il .pck
## mentre cottura e pack sono cartelle vere accanto all'eseguibile (lo script del tavolo non si accendeva).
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
		return su_disco(v)
	# 3) relativo: rispetto alla cartella del tavolo
	var base := cartella_tavolo_arg if cartella_tavolo_arg != "" else cartella_tavolo
	if base == "":
		return v
	return su_disco(base.path_join(v).simplify_path())

## 21/12/2026: un `res://` che esiste come file/cartella VERA sul disco diventa il suo percorso di disco: nel gioco
## esportato `res://` guarda solo dentro il .pck, ma cottura e pack sono cartelle vere accanto all'eseguibile.
## La cartella base è quella dell'ESEGUIBILE nel gioco esportato (`OS.get_executable_path().get_base_dir()`: lì
## `ProjectSettings.globalize_path("res://x")` dà `<cartella CORRENTE>/x`, sbagliato se si avvia da un'altra cartella),
## mentre nell'editor è la cartella del progetto (`ProjectSettings.globalize_path("res://")`). Se il risultato non
## esiste resta com'era; `user://` non si tocca.
static func su_disco(p: String) -> String:
	if p.begins_with("res://"):
		var base := OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
		var g := base.path_join(p.trim_prefix("res://")).simplify_path()
		if DirAccess.dir_exists_absolute(g) or FileAccess.file_exists(g):
			return g
	return p
