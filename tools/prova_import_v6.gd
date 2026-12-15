# SPDX-License-Identifier: GPL-3.0-or-later
## Prova (29/11): tavolo VPX (pack) + cottura con i pezzi dello script → desc.pezzi_script con immagini e stato iniziale
extends SceneTree
func _init() -> void:
	var pack := ""
	var cott := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pack="): pack = a.substr(7)
		if a.begins_with("--cottura="): cott = a.substr(10)
	var letto := ImportaVPX.leggi(pack)
	var d := LayoutBase.descrizione("classica")
	ImportaVPX.converti(letto, d)
	var r := ImportaCottura.importa(d, cott)
	print("IMPORT ok=", r.get("ok"), " | ", str(r.get("messaggio", "")).substr(0, 300))
	for e in d.get("pezzi_script", []):
		print("PEZZO ", e["nome"], " immagini=", (e["cotto"]["img"] as Array).size(), " visibile=", e.get("visibile"), " abbassato=", e.get("abbassato"), " proprieta=", e.get("proprieta"))
	quit()
