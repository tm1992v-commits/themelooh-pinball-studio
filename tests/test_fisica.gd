# SPDX-License-Identifier: GPL-3.0-or-later
## PHYSICS TESTS of the brief (docs/testing/PHYSICS_TESTS.md §A, task PHY-001, 26/11/2026).
## Every case starts from a fixed state on a small test table and runs on the fixed physics step, so it is repeatable.
## Each case writes its trace (tick, position, speed, events) into a CSV report.
## Use: godot --headless --fixed-fps 60 --path . res://tests/test_fisica.tscn [-- --rapporto=FILE.csv]
extends Node

var t: TavoloFisico
var eventi: Array = []
var ok := 0
var falliti: Array[String] = []
var traccia: Array = []          # rows: case, tick, x, y, vx, vy, events
var misure: Array = []           # measured values printed at the end (not pass/fail)

var G: float:                     # mm/s² along the table (config/gioco.cfg; 795 since 2026-11-28, measured in VPX)
	get: return Parametri.f("gravita", 950.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_esegui.call_deferred()


static func base() -> Dictionary:
	var d := {}
	d["nome"] = "prova fisica"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	d["muri"] = [{"id": "scatola", "punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)]), "tipo": "legno"}]
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["palette"] = []
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	for k in ["fionde", "bumper", "bersagli", "buche", "rampe", "sensori", "porte", "spinner", "captive", "cancelli", "passaggi", "deviatori", "bersagli_mobili"]:
		d[k] = []
	d["bocca_rampa"] = 30.0
	return d


func _nuovo(d: Dictionary) -> void:
	if t != null:
		t.togli_tutte()
		t.queue_free()
		await get_tree().process_frame
	t = TavoloFisico.new(d)
	add_child(t)
	eventi.clear()
	t.evento.connect(func(tipo, id, _p): eventi.append("%s:%s" % [tipo, id]))
	await passi(2)


func passi(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func controlla(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
		print("OK       ", nome)
	else:
		falliti.append(nome)
		print("FALLITO  ", nome)


func _palla(pos: Vector2, vel: Vector2) -> Pallina:
	var b := t.genera_pallina(pos, vel)
	b.dal_lancio = 9.0
	return b


## Runs n physics steps logging the ball. Returns the list of positions.
func _segui(caso: String, b: Pallina, n: int) -> Array:
	var pos: Array = []
	var visti := 0
	for i in n:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		pos.append(b.global_position)
		var nuovi := ""
		if eventi.size() > visti:
			nuovi = " ".join(eventi.slice(visti))
			visti = eventi.size()
		traccia.append([caso, i, snappedf(b.global_position.x, 0.01), snappedf(b.global_position.y, 0.01),
			snappedf(b.linear_velocity.x, 0.1), snappedf(b.linear_velocity.y, 0.1), nuovi])
	return pos


func _esegui() -> void:
	await get_tree().process_frame
	await _a1_caduta()
	await _a2_muro()
	await _a3_corridoio()
	await _a4_bumper()
	await _a5_paletta()
	await _a6_rampa()
	await _a7_sopra()
	await _a8_incrocio()
	await _a9_urti_multipli()
	await _a10_alta_velocita()
	await _a11_ripetibile()
	await _a12_quota()
	await _benchmark_e_misure()
	_scrivi_rapporto()
	print("\nMEASURES:")
	for m in misure:
		print("  ", m)
	print("\n==== FISICA: %d OK, %d FALLITI ====" % [ok, falliti.size()])
	for f in falliti:
		print("  FALLITO: ", f)
	if t != null:
		t.togli_tutte()
		t.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if falliti.is_empty() else 1)


func _scrivi_rapporto() -> void:
	var f := Parametri.arg("rapporto")
	if f == "":
		f = "user://prove_fisica.csv"
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa == null:
		return
	fa.store_line("case,tick,x_mm,y_mm,vx_mm_s,vy_mm_s,events")
	for r in traccia:
		fa.store_line(",".join(r.map(func(x): return str(x))))
	print("trace: %s (%d rows)" % [ProjectSettings.globalize_path(f), traccia.size()])


# ---------------------------------------------------------------- A1 free fall along the table
func _a1_caduta() -> void:
	await _nuovo(base())
	var b := _palla(Vector2(300, 100), Vector2.ZERO)
	var n := 120                                    # 0.5 s at 240 steps/s
	await _segui("A1", b, n)
	var tempo := n / float(Engine.physics_ticks_per_second)
	var rapporto := b.linear_velocity.y / (G * tempo)
	misure.append("A1 fall: v=%.0f mm/s after %.2f s, ideal %.0f (ratio %.3f)" % [b.linear_velocity.y, tempo, G * tempo, rapporto])
	controlla(rapporto > 0.85 and rapporto < 1.02 and absf(b.linear_velocity.x) < 1.0, "A1 the ball falls along the slope with g (ratio %.3f) and no side drift" % rapporto)


# ---------------------------------------------------------------- A2 rebound on a wall
func _a2_muro() -> void:
	var d := base()
	d["muri"].append({"id": "parete", "punti": PackedVector2Array([Vector2(450, 200), Vector2(450, 700)]), "tipo": "metallo"})
	await _nuovo(d)
	var v0 := 1500.0
	var b := _palla(Vector2(300, 450), Vector2(v0, 0))
	var vmax := 0.0
	var vrit := 0.0
	for i in 120:
		await get_tree().physics_frame
		vmax = maxf(vmax, b.linear_velocity.length())
		if b.linear_velocity.x < 0.0:
			vrit = maxf(vrit, -b.linear_velocity.x)
	var e := vrit / v0
	misure.append("A2 metal wall: restitution %.2f at %.0f mm/s" % [e, v0])
	controlla(e > 0.2 and e < 0.95, "A2 the ball bounces back from the wall (restitution %.2f)" % e)
	controlla(vmax <= v0 * 1.02 + G * 0.5, "A2 no energy gained in the rebound (max %.0f mm/s)" % vmax)
	# 45° shot: normal speed comes back reduced by the restitution, tangential speed is kept (minus friction), never gained
	await _nuovo(d)
	var c := _palla(Vector2(330, 450), Vector2(1200, -1200))
	var prima := Vector2.ZERO
	var uscita := Vector2.ZERO
	for i in 120:
		var v_ora := c.linear_velocity
		await get_tree().physics_frame
		if c.linear_velocity.x < -50.0:
			prima = v_ora
			uscita = c.linear_velocity
			break
	var e45 := -uscita.x / maxf(prima.x, 1.0)
	var tang := -uscita.y / maxf(-prima.y, 1.0)
	var ang := rad_to_deg(atan2(-uscita.y, -uscita.x))
	misure.append("A2 45° shot: normal restitution %.2f, tangential kept %.2f, out angle %.1f° from the normal (frictionless ideal with e=%.2f: %.1f°)" % [e45, tang, ang, e, rad_to_deg(atan(1.0 / maxf(e, 0.01)))])
	controlla(uscita != Vector2.ZERO and absf(e45 - e) < 0.1, "A2 45° shot: same restitution as the straight shot (%.2f vs %.2f)" % [e45, e])
	controlla(tang > 0.5 and tang <= 1.02, "A2 45° shot: tangential speed kept, never gained (%.2f)" % tang)


# ---------------------------------------------------------------- A3 corridor
func _a3_corridoio() -> void:
	var d := base()
	d["muri"].append({"id": "lato_a", "punti": PackedVector2Array([Vector2(280, 800), Vector2(280, 200)]), "tipo": "metallo"})
	d["muri"].append({"id": "lato_b", "punti": PackedVector2Array([Vector2(320, 800), Vector2(320, 200)]), "tipo": "metallo"})
	await _nuovo(d)
	var b := _palla(Vector2(300, 790), Vector2(60, -2200))
	var pos := await _segui("A3", b, 240)
	var fuori := 0
	var uscita := false
	for p in pos:
		if p.y > 200.0 and p.y < 800.0 and (p.x < 280.0 or p.x > 320.0):
			fuori += 1
		if p.y < 200.0:
			uscita = true
	controlla(uscita, "A3 the ball runs through a 40 mm corridor and comes out at the far end")
	controlla(fuori == 0, "A3 the ball never leaves the corridor (%d positions outside)" % fuori)


# ---------------------------------------------------------------- A12 quota della pallina (R13B)
## R13B (10/12/2026): `quota_pallina` col motore dell'editor restituiva SEMPRE 0 (una riga scritta a mano), quindi ogni
## prova misurava quota 0 anche con la pallina in cima a una rampa. Ora legge la quota vera della pallina in millimetri
## (`Pallina.altezza` = il FONDO, più il raggio per il centro: lo stesso riferimento dei sensori in quota). Qui si prova
## sul tavolo di prova con una rampa che sale a 40 mm: sul piano la quota è un raggio (13,5 mm), sulla rampa sale.
func _a12_quota() -> void:
	var d := base()
	_rampa_semplice(d, "r", 300.0)
	await _nuovo(d)
	var b := _palla(Vector2(300, 960), Vector2.ZERO)
	await passi(4)
	var q_piano := t.quota_pallina(b)
	var fondo_piano := b.altezza
	b.metti(Vector2(300, 960), Vector2(0, -2400))
	var q_max := 0.0
	var q_rampa := 0.0
	for i in 480:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		var q := t.quota_pallina(b)
		q_max = maxf(q_max, q)
		if b.sul_binario() and q_rampa == 0.0 and q > q_piano + 5.0:
			q_rampa = q
		if eventi.has("rampa:r"):
			break
	misure.append("A12 quota della pallina: sul piano centro %.1f mm (fondo %.1f), sulla rampa %.1f mm, massima %.1f mm" % [
		q_piano, fondo_piano, q_rampa, q_max])
	controlla(absf(q_piano - t.r_pallina) < 0.6 and absf(fondo_piano) < 0.6,
		"A12 sul piano la quota del centro è un raggio (%.1f mm) e il fondo è a %.1f mm" % [q_piano, fondo_piano])
	controlla(q_rampa > q_piano + 5.0, "A12 sulla rampa quota_pallina legge la quota vera (%.1f mm), non 0" % q_rampa)
	controlla(q_max > 40.0, "A12 salendo la quota cresce con la rampa (massima %.1f mm)" % q_max)


# ---------------------------------------------------------------- A4 bumper
func _a4_bumper() -> void:
	var d := base()
	d["bumper"] = [{"id": "b", "pos": Vector2(300, 400), "raggio": 25.0}]
	await _nuovo(d)
	var b := _palla(Vector2(300, 600), Vector2(0, -600))
	var vmax := 0.0
	var colpi := 0
	for i in 240:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		if b.global_position.y < 470.0 or b.linear_velocity.y > 0.0:
			vmax = maxf(vmax, b.linear_velocity.length())
	colpi = eventi.count("bumper:b")
	misure.append("A4 bumper: ball 600 mm/s in, %.0f mm/s out, %d hit events" % [vmax, colpi])
	controlla(colpi >= 1, "A4 the bumper registers the hit")
	controlla(vmax > 600.0, "A4 the bumper kicks the ball (out %.0f mm/s > in 600)" % vmax)
	controlla(colpi <= 2, "A4 one hit is counted once (%d events)" % colpi)


# ---------------------------------------------------------------- A5 flipper
func _colpo_paletta(frac: float, attesa: int) -> float:
	var d := base()
	d["palette"] = [{"id": "sx", "perno": Vector2(200, 850), "verso": 1.0, "lunghezza": 80.0, "comando": "paletta_sx", "spessore": 12.0}]
	await _nuovo(d)
	var pal: Dictionary = d["palette"][0]
	var ang: float = t._angoli.x * float(pal["verso"])
	var spess := lerpf(12.0, 6.0, frac)
	var punto: Vector2 = pal["perno"] + Vector2(80.0 * frac, -(spess + 13.6)).rotated(ang)
	var p := _palla(punto, Vector2.ZERO)
	await passi(2 + attesa)
	Input.action_press("paletta_sx")
	var vmax := 0.0
	for i in 30:
		await get_tree().physics_frame
		if is_instance_valid(p):
			vmax = maxf(vmax, p.linear_velocity.length())
	Input.action_release("paletta_sx")
	await passi(10)
	return vmax


func _a5_paletta() -> void:
	var uguali: Array = []
	for i in 3:
		uguali.append(int(await _colpo_paletta(0.5, 0)))
	var istanti: Array = []
	for att in 6:
		istanti.append(int(await _colpo_paletta(0.5, att)))
	var mn: int = istanti.min()
	var mx: int = istanti.max()
	var scarto := 100.0 * (mx - mn) / maxf(mn, 1.0)
	misure.append("A5 flipper at 50%%: same instant %s; 6 instants %s, spread %.0f%% (D3, open)" % [str(uguali), str(istanti), scarto])
	controlla(uguali.min() == uguali.max(), "A5 the same flipper shot gives the same exit speed (%s)" % str(uguali))
	controlla(mn > 1500, "A5 the flipper launches the ball hard (min %d mm/s)" % mn)


# ---------------------------------------------------------------- A6 ramp
func _rampa_semplice(d: Dictionary, id: String, x: float) -> void:
	d["rampe"].append({"id": id, "punti": [Vector3(x, 900, 0), Vector3(x, 700, 40), Vector3(x, 500, 40), Vector3(x, 300, 0)]})


func _a6_rampa() -> void:
	var d := base()
	_rampa_semplice(d, "r", 300.0)
	await _nuovo(d)
	var b := _palla(Vector2(300, 960), Vector2(0, -2400))
	var su := false
	for i in 480:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		if b.sul_binario():
			su = true
		if eventi.has("rampa:r"):
			break
	controlla(su, "A6 the ball takes the ramp")
	controlla(eventi.has("rampa:r"), "A6 the ball completes the ramp (%s)" % str(eventi))
	controlla(is_instance_valid(b) and b.livello == 0 and not b.sul_binario() and b.global_position.y < 420.0, "A6 it leaves the ramp at the exit, back on the playfield")


# ---------------------------------------------------------------- A7 over another surface
func _a7_sopra() -> void:
	var d := base()
	_rampa_semplice(d, "r", 300.0)
	d["bumper"] = [{"id": "sotto", "pos": Vector2(300, 600), "raggio": 25.0}]
	await _nuovo(d)
	var b := _palla(Vector2(300, 960), Vector2(0, -2400))
	for i in 480:
		await get_tree().physics_frame
		if eventi.has("rampa:r"):
			break
	controlla(eventi.has("rampa:r"), "A7 the ramp passes over a bumper and is completed")
	controlla(not eventi.has("bumper:sotto"), "A7 the ball on the ramp never touches the bumper below")


# ---------------------------------------------------------------- A8 crossing
func _a8_incrocio() -> void:
	var d := base()
	d["rampe"].append({"id": "x1", "punti": [Vector3(150, 900, 0), Vector3(250, 700, 40), Vector3(350, 500, 40), Vector3(450, 300, 0)]})
	d["rampe"].append({"id": "x2", "punti": [Vector3(450, 900, 0), Vector3(350, 700, 40), Vector3(250, 500, 40), Vector3(150, 300, 0)]})
	await _nuovo(d)
	var dir := (Vector2(250, 700) - Vector2(150, 900)).normalized()
	var b := _palla(Vector2(150, 900) - dir * 60.0, dir * 2600.0)
	for i in 600:
		await get_tree().physics_frame
		if eventi.has("rampa:x1") or eventi.has("rampa:x2"):
			break
	controlla(eventi.has("rampa:x1"), "A8 at an X crossing the ball completes its own ramp (%s)" % str(eventi))
	controlla(not eventi.has("rampa:x2"), "A8 the ball is never moved to the crossing ramp")


# ---------------------------------------------------------------- A9 several collisions
func _a9_urti_multipli() -> void:
	var d := base()
	d["muri"].append({"id": "angolo", "punti": PackedVector2Array([Vector2(150, 150), Vector2(450, 150), Vector2(450, 450)]), "tipo": "metallo"})
	await _nuovo(d)
	var v0 := Vector2(1800, -1800)
	var b := _palla(Vector2(300, 320), v0)
	var vmax := 0.0
	var pos := await _segui("A9", b, 360)
	var ferma := true
	for i in range(1, pos.size()):
		if pos[i].distance_to(pos[i - 1]) > 0.05:
			ferma = false
	var e_max := v0.length() + G * 1.5
	for r in traccia:
		if r[0] == "A9":
			vmax = maxf(vmax, Vector2(r[4], r[5]).length())
	misure.append("A9 corner: max speed %.0f mm/s (start %.0f)" % [vmax, v0.length()])
	controlla(vmax <= e_max, "A9 corner shot: no energy gained over many collisions (max %.0f mm/s)" % vmax)
	controlla(not ferma, "A9 the ball does not stick in the corner")
	var dentro := true
	for p in pos:
		if p.x < 0.0 or p.x > 600.0 or p.y < 0.0:
			dentro = false
	controlla(dentro, "A9 the ball stays inside the table")


# ---------------------------------------------------------------- A10 high speed
func _a10_alta_velocita() -> void:
	var d := base()
	d["muri"].append({"id": "lama", "punti": PackedVector2Array([Vector2(400, 100), Vector2(400, 900)]), "tipo": "metallo"})
	await _nuovo(d)
	var tunnel := 0
	var prove := 0
	for v in [3200.0, 4500.0, 6000.0]:
		for k in 8:
			t.togli_tutte()
			await passi(2)
			var a := deg_to_rad(-40.0 + 10.0 * k)
			var b := _palla(Vector2(330, 500), Vector2(cos(a), sin(a)) * v)
			for i in 40:
				await get_tree().physics_frame
				if is_instance_valid(b) and b.global_position.x > 400.0:
					tunnel += 1
					break
			prove += 1
	misure.append("A10 thin wall: %d tunnels on %d shots (3200-6000 mm/s)" % [tunnel, prove])
	controlla(tunnel == 0, "A10 no tunnelling through a thin wall up to 6000 mm/s (%d / %d)" % [tunnel, prove])


# ---------------------------------------------------------------- A11 repeatable, independent of frame rate
func _corsa_fissa() -> Vector2:
	var d := base()
	d["muri"].append({"id": "angolo", "punti": PackedVector2Array([Vector2(150, 150), Vector2(450, 150), Vector2(450, 450)]), "tipo": "metallo"})
	d["muri"].append({"id": "fondo", "punti": PackedVector2Array([Vector2(0, 980), Vector2(600, 980)]), "tipo": "legno"})
	d["bumper"] = [{"id": "b", "pos": Vector2(250, 600), "raggio": 25.0}]
	await _nuovo(d)
	var b := _palla(Vector2(300, 320), Vector2(1500, -1700))
	await passi(480)
	return b.global_position if is_instance_valid(b) else Vector2(-1, -1)


## Benchmark tables (PERF-002) and the statistics of the performance monitor (PERF-001).
func _benchmark_e_misure() -> void:
	var nomi := ["t1_semplice", "t2_medio", "t3_complesso", "t4_grafica", "t5_stress"]
	var buoni := 0
	for n in nomi:
		var d := FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % n)
		if d.is_empty():
			continue
		await _nuovo(d)
		var b := _palla(Vector2(317, 300), Vector2(200, 0))
		await passi(60)
		if is_instance_valid(b):
			buoni += 1
	controlla(buoni == nomi.size(), "the 5 benchmark tables load and run (%d / %d)" % [buoni, nomi.size()])
	# 100 frames: 98 of 10 ms, one of 20 ms, one of 50 ms
	var tempi: Array = []
	for i in 98:
		tempi.append(0.010)
	tempi.append(0.020)
	tempi.append(0.050)
	var s := MisuraVelocita.statistiche(PackedFloat32Array(tempi))
	controlla(absf(s["fps_min"] - 20.0) < 0.5 and absf(s["fps_1_low"] - 20.0) < 0.5 and s["scatti"] == 1 and absf(s["ms_p99"] - 50.0) < 0.5 and absf(s["ms_p95"] - 10.0) < 0.5,
		"monitor statistics: min FPS, 1%% low, p95, p99 and stutter computed correctly %s" % str(s))


func _a11_ripetibile() -> void:
	var p1 := await _corsa_fissa()
	var p2 := await _corsa_fissa()
	misure.append("A11 two identical runs of 2 s: %s and %s" % [str(p1), str(p2)])
	controlla(p1.distance_to(p2) < 0.01, "A11 the same start gives the same trajectory (difference %.3f mm)" % p1.distance_to(p2))
	# physics lives only in _physics_process (fixed step): the drawing frame rate cannot change it
	var nel_disegno: Array = []
	for f in ["res://addons/themelooh_pinball_studio/motore/tavolo_fisico.gd", "res://addons/themelooh_pinball_studio/motore/pallina.gd", "res://addons/themelooh_pinball_studio/motore/binario.gd"]:
		if FileAccess.get_file_as_string(f).contains("func _process("):
			nel_disegno.append(f)
	controlla(nel_disegno.is_empty(), "A11 the physics code has no per-frame update, only the fixed step %s" % str(nel_disegno))
