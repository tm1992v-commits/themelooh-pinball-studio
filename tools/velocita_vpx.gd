# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## VELOCITÀ DEL MOTORE VPX (29/11, piano «MONDO C++»): tiri di prova sul tavolo cotto, a passi di un fotogramma (16 ms
## di fisica, come nel gioco); misura il tempo di calcolo medio per ms e il PICCO per fotogramma. Confronta motore C++
## completo (MotoreVPX) e GDScript: lanciare due volte, la seconda con MOTORE_VPX_MONDO=0 o MOTORE_VPX_SOLO_GDSCRIPT=1.
## Uso: godot --headless --path PE2D_SOSPESO_editor_con_toppe res://tools/velocita_vpx.tscn -- --cottura=CARTELLA [--pack=CARTELLA]
## Tiri: verso i pezzi indicati con --verso=Nome1,Nome2 (predefiniti: Target8, Target9, Bumper1, Spinner1) da 120 VPU
## sotto, più veloce e più piano. Codice nostro.

func _arg(nome: String, pred := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return pred

func _ready() -> void:
	var file := _arg("cottura").path_join("editor2d.json")
	var js = JSON.parse_string(FileAccess.get_file_as_string(file))
	var r := CaricaVPX.da_info(js)
	var f: FisicaVPX = r["fisica"]
	if _arg("pack") != "":
		var sv := ScriptVPX.analizza(_arg("pack"))
		f.limiti_velocita = sv["limiti_velocita"]
		f.imposta_regole_pezzi(sv["regole_pezzi"])
	print("MOTORE: ", "C++ completo (MotoreVPX)" if f.mondo != null else "GDScript (" + f.perche_gdscript + ")" + (" + test d'urto in C++" if f.nativo != null else ""))
	var pos := {}
	for e in js.get("elementi", []):
		var p: Dictionary = e.get("proprieta", {})
		if p.has("X") and p.has("Y"):
			pos[str(e.get("nome", ""))] = Vector2(float(p["X"]), float(p["Y"]))
	var picco_tot := 0.0
	var somma := 0.0
	var ms_tot := 0
	for nome in _arg("verso", "Target8,Target9,Bumper1,Spinner1").split(","):
		if not pos.has(nome):
			print("%-10s non trovato" % nome)
			continue
		for v in [4.0, 12.0, 25.0]:
			for dx in [-20.0, 0.0, 20.0]:
				f.palline.clear()
				var c: Vector2 = pos[nome]
				f.nuova_pallina(Vector3(c.x + dx, c.y + 120.0, 25.0), Vector3(0.0, -v, 0.0), 25.0, 1.0)
				var picco := 0.0
				var t0 := Time.get_ticks_usec()
				for _k in 125:                     # 2 s in fotogrammi da 16 ms
					var t := Time.get_ticks_usec()
					f.avanza_ms(16)
					picco = maxf(picco, (Time.get_ticks_usec() - t) / 1000.0)
				var tot := (Time.get_ticks_usec() - t0) / 1000.0
				somma += tot
				ms_tot += 2000
				picco_tot = maxf(picco_tot, picco)
				print("%-10s v %4.0f dx %4.0f | %.3f ms di calcolo per ms, picco %.2f ms per fotogramma da 16 ms" % [nome, v, dx, tot / 2000.0, picco])
	print("TOTALE: %.3f ms di calcolo per ms, picco massimo %.2f ms per fotogramma (16 ms di fisica)" % [somma / maxf(1, ms_tot), picco_tot])
	get_tree().quit()
