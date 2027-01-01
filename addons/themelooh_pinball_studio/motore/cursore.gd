# SPDX-License-Identifier: GPL-3.0-or-later
# cursore.gd: nasconde il cursore del mouse durante la partita, come in VUPIICS (sul tavolo il puntatore non si vede).
# Si spegne da solo senza finestra (--headless), sui sistemi senza mouse o con l'argomento mostra_cursore.
# Rimedio se il cursore non torna dopo la partita: avviare con --mostra_cursore (il nodo resta inerte, il mouse resta visibile).
# Mentre il menu di gioco e' aperto il cursore torna visibile (serve per scegliere) e si rispegne quando il menu si chiude.
extends Node

var menu: Node = null
var acceso := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	acceso = OS.has_feature("linux") or OS.has_feature("windows") or OS.has_feature("macos")
	if DisplayServer.get_name() == "headless" or Parametri.argomenti.has("mostra_cursore"):
		acceso = false
	if not acceso:
		set_process(false)
		set_process_input(false)
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _process(_d: float) -> void:
	if not _menu_aperto() and Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _input(e: InputEvent) -> void:
	if not _menu_aperto() or not (e is InputEventMouseMotion):
		return
	var mm := e as InputEventMouseMotion
	if mm.device != InputEvent.DEVICE_ID_EMULATION and mm.relative.length() > 2.0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _exit_tree() -> void:
	if acceso:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Il menu di gioco e' aperto? (menu puo' non esistere: in quel caso conta chiuso)
func _menu_aperto() -> bool:
	if menu == null or not is_instance_valid(menu):
		return false
	var m: Variant = menu
	return m.aperto == true
