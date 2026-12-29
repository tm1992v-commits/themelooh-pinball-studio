# SPDX-License-Identifier: GPL-3.0-or-later
## Prepara un tavolo PRO come il tasto «Gioca» e scrive TAVOLO=percorso. -- --pack=CARTELLA (o --pack=nuovo)
extends Node

func _ready() -> void:
	var doc := DocumentoPro.new()
	var p: String = Parametri.arg("pack")
	var e: String = doc.nuovo("res://addons/themelooh_pinball_studio/editor_pro/modello") if p == "nuovo" else doc.apri(p)
	var ponte := PontePro.new()
	add_child(ponte)
	var r: Dictionary = await ponte.prepara(doc)
	print("ESITO ", e, " ", r.get("ok"), " ", r.get("messaggio"))
	print("TAVOLO=", ProjectSettings.globalize_path(str(r.get("tavolo", ""))))
	get_tree().quit()
