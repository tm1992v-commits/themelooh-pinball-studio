# SPDX-License-Identifier: GPL-3.0-or-later
## Strumento (01/12): porta DENTRO un tavolo già importato i dati della cottura VPX che oggi l'importazione salva nel
## tavolo: dati delle luci («luce_vpx»), motore VPX («vpx_motore», forme d'urto e fisica in binario compresso), regole
## riconosciute dallo script («vpx_script», solo i risultati: lo script non si copia e non si esegue). Senza rifare
## l'importazione. Scrive in --uscita (il tavolo di partenza non si tocca; --uscita uguale a --tavolo = lo aggiorna).
## Uso: godot --headless --path . -s tools/aggiorna_da_cottura.gd -- --tavolo=A.tavolo --cottura=DIR --uscita=B.tavolo
##      [--pack=DIR del tavolo VPX in formato aperto, se diverso da quello ricordato nel tavolo]
##      [--reimporta: rifà anche l'importazione della grafica cotta (luci grandi, pezzi dello script…)]
extends SceneTree
func _init() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else ""
	PercorsiVPX.cartella_tavolo = str(a.get("tavolo", "")).get_base_dir()
	var d := FileTavolo.leggi(str(a.get("tavolo", "")))
	var j = JSON.parse_string(FileAccess.get_file_as_string(str(a.get("cottura", "")).path_join("editor2d.json")))
	if d.is_empty() or not j is Dictionary:
		print("ERRORE: tavolo o cottura non leggibili")
		quit(1)
		return
	if a.has("reimporta"):
		# rifà l'importazione della grafica cotta (immagini, luci, pezzi dello script, luci grandi) sul tavolo: missioni,
		# regole e scelte del progettista restano (come «Importa → Grafica cotta da VPX» nell'editor)
		var ri := ImportaCottura.importa(d, str(a.get("cottura", "")))
		print("REIMPORTA ok=", ri.get("ok"), " | ", str(ri.get("messaggio", "")).substr(0, 900))
		if not bool(ri.get("ok", false)):
			quit(1)
			return
	var n := ImportaCottura.luci_vpx(d, j)
	var nm := MaschereLuci.genera(d)
	print("MASCHERE: ", nm, " luci disegnate da Godot")
	d["vpx_motore"] = CaricaVPX.impacchetta(j)
	var pack := str(a.get("pack", ""))
	if pack == "":
		pack = PercorsiVPX.percorso_vpx(d, "vpx_pack")
	d["vpx_script"] = ScriptVPX.analizza(pack)
	var sv: Dictionary = d["vpx_script"]
	var err := FileTavolo.salva(d, str(a.get("uscita", "")))
	print("AGGIORNATO: luci VPX %d su %d (inserti + luci grandi); motore VPX %.1f MB compressi; script: %d limiti di velocità, %d regole dei pezzi, %d calci; salvato=%s" % [
		n, (d.get("inserti", []) as Array).size() + (d.get("luci_grandi", []) as Array).size(), str(d["vpx_motore"]["dati"]).length() / 1e6,
		(sv["limiti_velocita"] as Array).size(), (sv["regole_pezzi"] as Array).size(), (sv["calci"] as Dictionary).size(), error_string(err)])
	quit(0 if err == OK else 1)
