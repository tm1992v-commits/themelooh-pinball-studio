# SPDX-License-Identifier: GPL-3.0-or-later
## Strumento (01/12, scaletta passo 1): censimento di un tavolo VPX in formato aperto contro un tavolo dell'editor.
## Uso: godot --headless --path . -s tools/censimento.gd -- --pack=DIR [--tavolo=FILE.tavolo] [--cottura=DIR] [--tutti]
## Senza --tavolo dice solo cosa lo script cambia (utile prima dell'importazione). --tutti elenca anche i pezzi a posto.
extends SceneTree
func _init() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else ""
	var desc := FileTavolo.leggi(str(a["tavolo"])) if a.has("tavolo") else {}
	var cotti := {}
	if a.has("cottura") and FileAccess.file_exists(str(a["cottura"]).path_join("play2d.json")):
		var js = JSON.parse_string(FileAccess.get_file_as_string(str(a["cottura"]).path_join("play2d.json")))
		if js is Dictionary:
			for q in js.get("parti", []):
				cotti[str(q.get("nome", "")).to_lower()] = true
	var r := CensimentoVPX.analizza(str(a.get("pack", "")), desc, cotti)
	print(CensimentoVPX.riga(r))
	for v in r["voci"]:
		if a.has("tutti") or v["categoria"] in ["MANCA", "escluso", "fermo"]:
			print("  %-8s %-10s %-28s %s" % [v["categoria"], v["tipo"], v["nome"], v["motivo"]])
	quit()
