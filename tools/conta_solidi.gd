# SPDX-License-Identifier: GPL-3.0-or-later
## CONTEGGIO DELLE FORME D'URTO ATTIVE ALL'AVVIO (G6, 03/12/2026, passo a-5).
## Serve a dimostrare con i numeri che importare i pezzi che partono spenti (`solido_iniziale = false`) NON aggiunge
## collisioni all'avvio, e che il motore VPX non cambia (le sue forme vengono dalla cottura: `attivo`).
## - motore dell'editor: costruisce il tavolo (`TavoloFisico`) e conta le forme di collisione ACCESE nell'albero;
## - motore VPX: conta le forme con `attivo` nella cottura salvata dentro il tavolo (è quello che il motore applica,
##   `CaricaVPX` → `o.enabled`) e dice quante forme il motore ha dovuto saltare.
## Uso: godot --headless --path . res://tools/conta_solidi.tscn -- --tavolo=FILE.tavolo [--pezzi=a,b,c]
## Legge soltanto: non salva niente.
extends Node

func _ready() -> void:
	var f := Parametri.arg("tavolo")
	var desc := FileTavolo.leggi(f)
	if desc.is_empty():
		print("CONTA SOLIDI: tavolo non leggibile: %s" % f)
		get_tree().quit(2)
		return
	var chiesti: Array = Parametri.arg("pezzi").split(",", false) if Parametri.arg("pezzi") != "" else []
	print("=== CONTA SOLIDI: %s" % f)
	# --- motore VPX: forma per forma, come le applica CaricaVPX (`attivo` della cottura)
	var vpx_attive := 0
	var vpx_totali := 0
	var per_pezzo_vpx := {}
	var r := CaricaVPX.da_motore(desc.get("vpx_motore"))
	var js: Dictionary = CaricaVPX.spacchetta(desc.get("vpx_motore")) if desc.get("vpx_motore") is Dictionary else {}
	for u in js.get("urti_tutti", []):
		if not u is Dictionary:
			continue
		vpx_totali += 1
		var a := bool(u.get("attivo", true))
		if a:
			vpx_attive += 1
		var p := str(u.get("parte", "")).to_lower()
		if not per_pezzo_vpx.has(p):
			per_pezzo_vpx[p] = [0, 0]
		per_pezzo_vpx[p][0] += 1
		if a:
			per_pezzo_vpx[p][1] += 1
	print("motore VPX: %d forme, %d ACCESE all'avvio, %d spente (cottura «attivo»)%s" % [vpx_totali, vpx_attive, vpx_totali - vpx_attive,
		(" — il motore ha saltato %s" % str(r.get("saltati", {}))) if r.get("fisica") != null else ""])
	# --- motore dell'editor: costruisce il tavolo e conta le forme accese
	var t := TavoloFisico.new(desc)
	add_child(t)
	await get_tree().process_frame          # le disattivazioni sono «deferred»: serve un fotogramma
	await get_tree().process_frame
	var conta := {"accese": 0, "spente": 0}
	_conta(t, conta)
	print("motore editor: %d forme ACCESE all'avvio, %d spente (totale %d)" % [conta["accese"], conta["spente"], conta["accese"] + conta["spente"]])
	print("pezzi con collisione comandabile: %d (di cui spenti all'avvio: %d)" % [t.solidi.size(), t.solidi.values().filter(func(v): return not bool(v)).size()])
	for id in chiesti:
		var e := {}
		for k in ["muri", "rampe", "porte"]:
			for x in desc.get(k, []):
				if x is Dictionary and str(x.get("id", "")) == id:
					e = x
		var pv: Array = per_pezzo_vpx.get(str(e.get("vpx", "")).to_lower(), [-1, -1])
		print("  %-16s nel tavolo: %s | solido_iniziale: %s | nel motore editor acceso: %s | forme VPX (accese/totali): %s/%s" % [
			id, "sì" if not e.is_empty() else "NO", str(e.get("solido_iniziale", true)),
			str(t.solido_acceso(id)) if t.solidi.has(id) else "non comandabile",
			str(pv[1]) if pv[0] >= 0 else "-", str(pv[0]) if pv[0] >= 0 else "-"])
	get_tree().quit(0)

func _conta(n: Node, c: Dictionary) -> void:
	for x in n.get_children():
		if x is CollisionShape2D or x is CollisionPolygon2D:
			if x.disabled:
				c["spente"] += 1
			else:
				c["accese"] += 1
		_conta(x, c)
