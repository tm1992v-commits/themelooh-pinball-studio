# SPDX-License-Identifier: GPL-3.0-or-later
## PINBALL EDITOR 2D – plugin di Godot (0.36, 29/11/2026). GPLv3+.
## Cosa fa quando si attiva (Progetto → Impostazioni del progetto → Plugin → «Pinball Editor 2D»):
## - aggiunge una scheda «Pinball» nello schermo principale di Godot (accanto a 2D, 3D, Script, AssetLib) con l'editor
##   dei tavoli completo: pezzi, missioni, luci, regia, simulatore, CONTROLLA, GIOCA, importazione da VPX, esportazione;
## - registra i tre autoload che usa il gioco (Parametri, Audio, Comandi) e li toglie quando si disattiva;
## - aggiunge i comandi nel menu Progetto → Strumenti (gioca il tavolo aperto, controllalo, apri la guida).
## Il gioco (cartella runtime: motore, motore_vpx, grafica, audio, scenes) non dipende da questo file: un gioco
## esportato funziona anche con il plugin spento. I tavoli si salvano in res://pinball_tavoli/ del progetto.
@tool
extends EditorPlugin

const BASE := "res://addons/themelooh_pinball_studio/"
const AUTOLOAD := {
	"Parametri": BASE + "motore/parametri.gd",
	"Audio": BASE + "motore/audio.gd",
	"Comandi": BASE + "motore/comandi.gd",
	"Caricamento": BASE + "motore/barra_caricamento.gd",      # la barra di caricamento: deve restare l'ultima
}
const MENU_GIOCA := "TheMelooh Pinball Studio: gioca il tavolo aperto"
const MENU_CONTROLLA := "TheMelooh Pinball Studio: controlla il tavolo aperto"
const MENU_GUIDA := "TheMelooh Pinball Studio: guida"
## le cartelle che nel gioco esportato per PC devono stare VERE accanto all'eseguibile (vedi il file)
const CARTELLE_VERE := preload("res://addons/themelooh_pinball_studio/editor/esporta_cartelle_vere.gd")

var _schermo: Control = null
var _cartelle_vere: EditorExportPlugin = null

func _enable_plugin() -> void:
	for n in AUTOLOAD:
		if not ProjectSettings.has_setting("autoload/" + n):
			add_autoload_singleton(n, AUTOLOAD[n])

func _disable_plugin() -> void:
	for n in AUTOLOAD:
		if str(ProjectSettings.get_setting("autoload/" + n, "")).trim_prefix("*") == AUTOLOAD[n]:
			remove_autoload_singleton(n)

func _enter_tree() -> void:
	# gli autoload servono anche all'editor dei tavoli: se il progetto è appena stato aperto con il plugin attivo
	# e mancano (es. tolti a mano), si rimettono
	_enable_plugin()
	var scena: PackedScene = load(BASE + "editor/editor.tscn")
	_schermo = scena.instantiate()
	_schermo.set_meta("dentro_godot", true)
	_schermo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	EditorInterface.get_editor_main_screen().add_child(_schermo)
	_make_visible(false)
	add_tool_menu_item(MENU_GIOCA, func(): if _schermo and _schermo.has_method("gioca_da_godot"): _schermo.gioca_da_godot())
	add_tool_menu_item(MENU_CONTROLLA, func():
		if _schermo and _schermo.has_method("controlla_da_godot"):
			EditorInterface.set_main_screen_editor("Pinball")
			_schermo.controlla_da_godot())
	add_tool_menu_item(MENU_GUIDA, func(): OS.shell_open("https://github.com/tm1992v-commits/pinball-editor-2d#readme"))
	# in esportazione: copia gioco/cottura, gioco/pack e scripts accanto all'eseguibile del PC (e le toglie dal .pck)
	_cartelle_vere = CARTELLE_VERE.new()
	add_export_plugin(_cartelle_vere)
	# sviluppo: PINBALL_FOTO=file.png apre la scheda «Pinball», salva una foto dell'editor di Godot e chiude
	if OS.has_environment("PINBALL_FOTO"):
		_foto.call_deferred(OS.get_environment("PINBALL_FOTO"))

func _foto(file: String) -> void:
	await get_tree().create_timer(4.0).timeout
	EditorInterface.set_main_screen_editor("Pinball")
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(file)
	print("FOTO_PLUGIN ", file)
	get_tree().quit()

func _exit_tree() -> void:
	if _cartelle_vere:
		remove_export_plugin(_cartelle_vere)
		_cartelle_vere = null
	for m in [MENU_GIOCA, MENU_CONTROLLA, MENU_GUIDA]:
		remove_tool_menu_item(m)
	if _schermo:
		_schermo.queue_free()
		_schermo = null

func _has_main_screen() -> bool:
	return true

func _make_visible(visible: bool) -> void:
	if _schermo:
		_schermo.visible = visible

func _get_plugin_name() -> String:
	return "Pinball"

func _get_plugin_icon() -> Texture2D:
	return load(BASE + "icona_plugin.svg")
