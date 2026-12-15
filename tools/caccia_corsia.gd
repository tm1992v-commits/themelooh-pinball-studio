# SPDX-License-Identifier: GPL-3.0-or-later
## Caccia alla pallina che resta nella corsia di lancio (LANE-001, 02/12/2026), tavoli col motore VPX.
## Gioca da solo (lancio e palette automatici) con multiball da N palline messe in coda come fa il gioco, e per ogni giro
## segnala: palline FERME dentro la corsia (non quella in attesa sulla molla) per più di 3 s, e palline nate SOPRA un'altra
## (distanza < 2 raggi) quando la corsia non era libera.
## Con --lancio_casuale il lancio non è automatico: una mano finta tiene la molla un tempo a caso (0,05-1,6 s, anche troppo poco
## e la pallina ricade) come fa una persona.
## Uso: godot --headless --fixed-fps 60 --path . res://tools/caccia_corsia.tscn -- --tavolo_file=F [--giri=10] [--palline=5] [--secondi=40] [--seme=N] [--lancio_casuale]
extends Node

func _ready() -> void:
	await get_tree().process_frame
	var desc: Dictionary = FileTavolo.leggi(Parametri.arg("tavolo_file"))
	var giri := int(Parametri.arg("giri")) if Parametri.arg("giri") != "" else 10
	var n_pall := int(Parametri.arg("palline")) if Parametri.arg("palline") != "" else 5
	var secondi := float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 40.0
	var seme := int(Parametri.arg("seme")) if Parametri.arg("seme") != "" else 2112
	var ferme_tot := 0
	var sovrapposte_tot := 0
	var lanci_tot := 0
	for g in giri:
		seed(seme + g)
		var t := TavoloVPX.new(desc)
		add_child(t)
		t.autoplay = true
		var mano := Parametri.argomenti.has("lancio_casuale")
		var tieni := -1.0               # secondi di molla tenuta ancora (mano finta)
		await get_tree().physics_frame
		if t.fisica == null or t._molla == null:
			print("CORSIA ERRORE: motore VPX o molla non disponibili (%s)" % t.errore)
			get_tree().quit(1)
			return
		var m = t._molla
		var raggio := float(t.r_pallina) / TavoloVPX.MM
		var ferma := {}                 # pallina VPX -> secondi fermo in corsia
		var segnalate := {}
		var visti := {}
		var nascite: Array = []
		var ferme := 0
		var sovrapposte := 0
		var lanci := 0
		var pic_prima = null
		var dt := 1.0 / float(Engine.physics_ticks_per_second)
		var ricadute: Array = []
		t.evento.connect(func(tipo, _id, pos): if tipo == "ricaduta": ricadute.append(snappedf(float(t.t_gioco), 0.1)))
		t.aggiungi_palline(n_pall, true)
		for f in int(secondi / dt):
			await get_tree().physics_frame
			# lanci contati: la pallina in corsia diventa nulla
			if pic_prima != null and t.pallina_in_corsia == null:
				lanci += 1
			pic_prima = t.pallina_in_corsia
			if mano:
				# la mano finta: se c'è una pallina sulla molla e nessuno la sta caricando, comincia a tenerla; poi lascia
				t._auto_lancio = -1.0
				if t.pallina_in_corsia != null and tieni < 0.0 and not t.caricando:
					t.inizia_carica()
					tieni = randf_range(0.05, 1.6)
				elif tieni >= 0.0:
					tieni -= dt
					if tieni < 0.0:
						t.lancia(1.0)
						tieni = -1.0
			var vbs: Array = t.fisica.palline
			if Parametri.argomenti.has("traccia_corsia") and f % 30 == 0:
				var righe: Array = []
				for vb in vbs:
					righe.append("(%.0f,%.0f v%.1f%s)" % [vb.pos.x, vb.pos.y, vb.vel.length(), "*" if t._pallina_di.has(vb) and t._pallina_di[vb] == t.pallina_in_corsia else ""])
				print("TRACCIA giro %d t=%.1f coda %d in_corsia %s caricando %s tieni %.2f molla pos %.1f  %s" % [g, f * dt, t._coda.size(), t.pallina_in_corsia != null, t.caricando, tieni, m.pos, " ".join(righe)])
			# ogni pallina nuova: quanto è vicina alla più vicina (in raggi) nell'attimo in cui nasce
			for vb in vbs:
				if not visti.has(vb):
					visti[vb] = true
					var minimo := 1.0e9
					for o in vbs:
						if o != vb:
							minimo = minf(minimo, (o.pos - vb.pos).length())
					if minimo < 1.0e8:
						print("CORSIA_NASCITA giro %d t=%.1f altra pallina a %.1f raggi (%.0f mm)  velocita altra %.2f" % [g, f * dt, minimo / raggio, minimo * TavoloVPX.MM, 0.0])
						nascite.append(minimo / raggio)
			# nate sopra un'altra
			for a in vbs.size():
				for b in range(a + 1, vbs.size()):
					var dd: float = (vbs[a].pos - vbs[b].pos).length()
					if dd < raggio * 1.6 and not segnalate.has(vbs[a]) and not segnalate.has(vbs[b]):
						segnalate[vbs[a]] = true
						sovrapposte += 1
						print("CORSIA_SOVRAPPOSTA giro %d t=%.1f distanza %.1f (2 raggi = %.1f) pos %s" % [g, f * dt, dd, raggio * 2.0, vbs[a].pos])
			for vb in vbs:
				var dentro: bool = vb.pos.x > m.x - 10.0 and vb.pos.x < m.x2 + 10.0 and vb.pos.y > t.fisica.piano.normal.y * 0.0 + m.pos - 900.0
				var in_attesa: bool = t._pallina_di.has(vb) and t._pallina_di[vb] == t.pallina_in_corsia
				if dentro and vb.vel.length() < 0.5 and not vb.locked_in_kicker and (not in_attesa or (mano and tieni < 0.0 and float(ferma.get(vb, 0.0)) > 30.0)):
					ferma[vb] = float(ferma.get(vb, 0.0)) + dt
					if float(ferma[vb]) > 3.0 and float(ferma[vb]) < 3.0 + dt * 1.5 and not in_attesa:
						ferme += 1
						print("CORSIA_FERMA giro %d t=%.1f pos %s vel %.3f palline %d coda %d in_corsia %s" % [g, f * dt, vb.pos, vb.vel.length(), vbs.size(), t._coda.size(), t.pallina_in_corsia != null])
				else:
					ferma[vb] = 0.0
			if vbs.is_empty() and t._coda.is_empty():
				t.aggiungi_palline(n_pall, true)      # multiball finito: se ne rimette un altro
		nascite.sort()
		print("CORSIA_NASCITE giro %d: %d nascite con un'altra pallina vicina, distanza minima (raggi) %s" % [g, nascite.size(), str(nascite.slice(0, 3))])
		print("CORSIA_RICADUTE giro %d: lanci %d, palline tornate giù sulla molla %d" % [g, lanci, ricadute.size()])
		print("CORSIA_GIRO %d: lanci %d, ferme in corsia %d, nate sopra un'altra %d" % [g, lanci, ferme, sovrapposte])
		ferme_tot += ferme
		sovrapposte_tot += sovrapposte
		lanci_tot += lanci
		t.queue_free()
		await get_tree().process_frame
	print("CORSIA_FINE giri %d palline %d: lanci %d, ferme in corsia %d, nate sopra un'altra %d" % [giri, n_pall, lanci_tot, ferme_tot, sovrapposte_tot])
	get_tree().quit()
