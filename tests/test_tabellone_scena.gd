# SPDX-License-Identifier: GPL-3.0-or-later
## Prove della scena del tabellone: pezzi, ricerca, ritaglio, cornice, ridimensionamento, mosse, sporca, velocita'.

extends Node

const Scena = preload("res://addons/themelooh_pinball_studio/grafica/tabellone/scena.gd")

var ok := 0
var falliti := 0

func _verifica(nome: String, cond: bool, dettaglio := "") -> void:
	if cond:
		ok += 1
		print("OK - ", nome)
	else:
		falliti += 1
		print("FALLITO - ", nome, " ", dettaglio)

func _conta_accesi(img: Image) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.r8 > 8 or c.g8 > 8 or c.b8 > 8:
				n += 1
	return n

func _ready() -> void:
	prova_allinea()
	prova_ricerca()
	prova_aggiunta_padre()
	prova_taglio()
	prova_invisibile()
	prova_trasparenza()
	prova_ridimensiona()
	prova_ridimensiona_grande()
	prova_ridimensiona_trasparente()
	prova_cornice()
	prova_mosse()
	prova_sporca()
	prova_velocita()
	prova_avanza_staccati()
	prova_figure_uguali()
	prova_ferma()
	prova_dimentica()
	print("==== TABELLONE SCENA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)

func prova_allinea() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var r := s.nuovo("cornice", "R")
	s.metti(r, "dim", Vector2(24, 7))
	s.aggiungi(st, r)
	var attesi := [
		Vector2(64, 16), Vector2(52, 16), Vector2(40, 16),
		Vector2(64, 12.5), Vector2(52, 12.5), Vector2(40, 12.5),
		Vector2(64, 9), Vector2(52, 9), Vector2(40, 9),
	]
	var tutto := true
	for come in 9:
		s.allinea(r, 64, 16, come)
		var p: Vector2 = s.leggi(r, "pos")
		if not p.is_equal_approx(attesi[come]):
			tutto = false
			print("  allinea %d: %s invece di %s" % [come, str(p), str(attesi[come])])
	_verifica("allinea tutti i 9 casi", tutto)

func prova_ricerca() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	var ga := s.nuovo("gruppo", "Primo")
	var gb := s.nuovo("gruppo", "Secondo")
	var p1 := s.nuovo("testo", "Bersaglio")
	var p2 := s.nuovo("testo", "Bersaglio")
	s.aggiungi(st, ga)
	s.aggiungi(st, gb)
	s.aggiungi(ga, p1)
	s.aggiungi(gb, p2)
	_verifica("trova vince il gruppo che viene prima", s.trova(st, "Bersaglio") == p1)
	_verifica("trova con genere", s.trova(st, "Bersaglio", "testo") == p1 and s.trova(st, "Bersaglio", "cornice") == 0)
	_verifica("trova maiuscole diverse non trovato", s.trova(st, "bersaglio") == 0)
	_verifica("trova assente da' 0", s.trova(st, "NonEsiste") == 0)

func prova_aggiunta_padre() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	var ga := s.nuovo("gruppo", "A")
	var gb := s.nuovo("gruppo", "B")
	var p := s.nuovo("testo", "P")
	s.aggiungi(st, ga)
	s.aggiungi(st, gb)
	s.aggiungi(ga, p)
	s.aggiungi(ga, p)
	_verifica("aggiunta doppia non ripete", s.leggi(ga, "figli").size() == 1 and s.leggi(ga, "figli")[0] == p)
	s.aggiungi(gb, p)
	_verifica("cambio padre lascia il vecchio", s.leggi(ga, "figli").is_empty() and s.leggi(gb, "figli").size() == 1 and s.leggi(p, "padre") == gb)
	s.svuota(gb)
	_verifica("svuota stacca e lascia vivi", s.leggi(gb, "figli").is_empty() and s.pezzi.has(p) and s.leggi(p, "padre") == 0)

func prova_taglio() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(32, 16))
	var g := s.nuovo("gruppo", "G")
	s.metti(g, "taglio", true)
	s.metti(g, "dim", Vector2(10, 10))
	s.aggiungi(st, g)
	var c := s.nuovo("cornice", "C")
	s.metti(c, "piena", true)
	s.metti(c, "colore_dentro", Color.WHITE)
	s.metti(c, "dim", Vector2(20, 10))
	s.aggiungi(g, c)
	var n1 := _conta_accesi(s.componi())
	_verifica("taglio limita a 10x10", n1 == 100, str(n1))
	var s2 := Scena.new()
	var st2 := s2.nuovo("gruppo", "Stage")
	s2.metti(st2, "dim", Vector2(32, 16))
	var g2 := s2.nuovo("gruppo", "G")
	s2.metti(g2, "taglio", true)
	s2.metti(g2, "dim", Vector2(10, 10))
	s2.aggiungi(st2, g2)
	var h := s2.nuovo("gruppo", "H")
	s2.metti(h, "taglio", true)
	s2.metti(h, "dim", Vector2(4, 4))
	s2.metti(h, "pos", Vector2(2, 2))
	s2.aggiungi(g2, h)
	var c2 := s2.nuovo("cornice", "C")
	s2.metti(c2, "piena", true)
	s2.metti(c2, "colore_dentro", Color.WHITE)
	s2.metti(c2, "dim", Vector2(20, 20))
	s2.aggiungi(h, c2)
	var n2 := _conta_accesi(s2.componi())
	_verifica("tagli annidati si sommano", n2 == 16, str(n2))

func prova_invisibile() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(16, 16))
	var g := s.nuovo("gruppo", "G")
	s.metti(g, "visibile", false)
	s.aggiungi(st, g)
	var c := s.nuovo("cornice", "C")
	s.metti(c, "piena", true)
	s.metti(c, "colore_dentro", Color.WHITE)
	s.metti(c, "dim", Vector2(8, 8))
	s.aggiungi(g, c)
	var n := _conta_accesi(s.componi())
	_verifica("invisibile nasconde anche il figlio", n == 0, str(n))
	s.metti(g, "visibile", true)
	var n2 := _conta_accesi(s.componi())
	_verifica("visibile mostra il figlio", n2 == 64, str(n2))

func prova_trasparenza() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(4, 4))
	var p := s.nuovo("immagine", "I")
	var fig := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	fig.fill(Color(1, 1, 1, 0.5))
	s.metti_figura(p, fig)
	s.aggiungi(st, p)
	var img := s.componi()
	var val := img.get_pixel(1, 1).r8
	_verifica("trasparenza al 50%", absi(int(val) - 127) <= 2, str(val))

func prova_ridimensiona() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(4, 1))
	var p := s.nuovo("immagine", "I")
	var fig := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	fig.set_pixel(0, 0, Color(1, 0, 0, 1))
	fig.set_pixel(1, 0, Color(0, 0, 0, 1))
	s.metti_figura(p, fig)
	s.metti(p, "dim", Vector2(4, 1))
	s.aggiungi(st, p)
	var img := s.componi()
	var atteso := [255, 127, 0, 0]
	var r := []
	var buono := true
	for x in 4:
		var v := img.get_pixel(x, 0).r8
		r.append(v)
		if absi(int(v) - atteso[x]) > 2:
			buono = false
	_verifica("ridimensiona 2x1 -> 4x1", buono, str(r))

func prova_ridimensiona_grande() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var p := s.nuovo("immagine", "I")
	s.aggiungi(st, p)
	var peggio := 0.0
	for ciclo in 3:
		var fig := Image.create(128, 32, false, Image.FORMAT_RGBA8)
		fig.fill(Color8(51, 102, 204, 255))
		s.metti_figura(p, fig)
		s.metti(p, "dim", Vector2(256, 64))
		var t0 := Time.get_ticks_usec()
		var img := s.componi()
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > peggio:
			peggio = ms
		if ciclo == 0:
			var col := img.get_pixel(100, 30)
			_verifica("ridimensiona 128x32 -> 256x64 colore giusto", absi(col.r8 - 51) <= 2 and absi(col.g8 - 102) <= 2 and absi(col.b8 - 204) <= 2, "%d,%d,%d" % [col.r8, col.g8, col.b8])
	print("tempo opaca 128x32 -> 256x64: %.3f ms" % peggio)
	_verifica("opaca 128x32 portata a 256x64 sotto 3 ms", peggio < 3.0, "%.3f ms" % peggio)

func prova_ridimensiona_trasparente() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(128, 128))
	var p := s.nuovo("immagine", "I")
	s.aggiungi(st, p)
	var fig := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			fig.set_pixel(x, y, Color8(200, 100, 50, (x * 255) / 63))
	s.metti_figura(p, fig)
	s.metti(p, "dim", Vector2(128, 128))
	var t0 := Time.get_ticks_usec()
	var scalata: Image = s._immagine_figura(p)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("tempo trasparente 64x64 -> 128x128: %.3f ms" % ms)
	_verifica("trasparente 64x64 -> 128x128 sotto 10 ms", ms < 10.0, "%.3f ms" % ms)
	_verifica("trasparente 64x64 -> 128x128 dimensioni", scalata.get_width() == 128 and scalata.get_height() == 128, "%dx%d" % [scalata.get_width(), scalata.get_height()])
	var colore_ok := true
	var alfa_ok := true
	var conta := 0
	var peggio := 0
	var alfa_prima := -1
	for x in 128:
		for y_ in [0, 32, 64, 96, 127]:
			var c := scalata.get_pixel(x, y_)
			if c.a8 > 32:
				conta += 1
				var d := maxi(maxi(absi(c.r8 - 200), absi(c.g8 - 100)), absi(c.b8 - 50))
				if d > peggio:
					peggio = d
				if d > 6:
					colore_ok = false
			if y_ == 32:
				if c.a8 + 1 < alfa_prima:
					alfa_ok = false
				alfa_prima = c.a8
	_verifica("trasparente: colore resta 200,100,50 dove alfa > 32", colore_ok and conta > 100, "scarto max %d su %d punti" % [peggio, conta])
	_verifica("trasparente: alfa cresce in modo continuo", alfa_ok, "ultimo alfa %d" % alfa_prima)
	var img := s.componi()
	var accesi := _conta_accesi(img)
	_verifica("componi mostra la figura trasparente sulla tela", accesi > 1000, "punti accesi %d" % accesi)
	var cx := img.get_pixel(100, 60)
	_verifica("componi: figura visibile nel punto con alfa alto", cx.r8 > 50, "%d,%d,%d" % [cx.r8, cx.g8, cx.b8])

func prova_cornice() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(40, 20))
	var c := s.nuovo("cornice", "C")
	s.metti(c, "dim", Vector2(40, 20))
	s.aggiungi(st, c)
	var n1 := _conta_accesi(s.componi())
	_verifica("cornice 40x20 spessore 2 = 224", n1 == 224, str(n1))
	var s2 := Scena.new()
	var st2 := s2.nuovo("gruppo", "Stage")
	s2.metti(st2, "dim", Vector2(4, 32))
	var c2 := s2.nuovo("cornice", "C")
	s2.metti(c2, "dim", Vector2(1, 32))
	s2.aggiungi(st2, c2)
	var n2 := _conta_accesi(s2.componi())
	_verifica("cornice 1x32 = 32", n2 == 32, str(n2))
	var s3 := Scena.new()
	var st3 := s3.nuovo("gruppo", "Stage")
	s3.metti(st3, "dim", Vector2(40, 20))
	var c3 := s3.nuovo("cornice", "C")
	s3.metti(c3, "dim", Vector2(40, 20))
	s3.metti(c3, "piena", true)
	s3.metti(c3, "colore_dentro", Color.WHITE)
	s3.aggiungi(st3, c3)
	var n3 := _conta_accesi(s3.componi())
	_verifica("cornice piena 40x20 = 800", n3 == 800, str(n3))

func _nuovo_con_pedina() -> Array:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var p := s.nuovo("cornice", "Pedina")
	s.metti(p, "dim", Vector2(8, 8))
	s.aggiungi(st, p)
	var desc := {"tipo": "ripeti", "volte": -1, "mossa": {"tipo": "fila", "mosse": [
		{"tipo": "vai", "x": 100.0, "y": 2.0, "durata": 0.0},
		{"tipo": "attesa", "durata": 0.5},
		{"tipo": "vai", "x": 20.0, "y": 10.0, "durata": 1.0},
		{"tipo": "attesa", "durata": 0.5},
	]}}
	s.muovi(p, desc)
	return [s, p]

func prova_mosse() -> void:
	var a := _nuovo_con_pedina()
	var s: RefCounted = a[0]
	var p: int = a[1]
	var b := _nuovo_con_pedina()
	var s2: RefCounted = b[0]
	var p2: int = b[1]
	var tempi := [0.25, 1.0, 1.75, 2.25]
	var attesi := [Vector2(100, 2), Vector2(60, 6), Vector2(20, 10), Vector2(100, 2)]
	var fatti := 0
	var t_prec := 0.0
	for i in tempi.size():
		s.avanza(tempi[i] - t_prec)
		t_prec = tempi[i]
		var obiettivo := int(round(tempi[i] * 100.0))
		while fatti < obiettivo:
			s2.avanza(0.01)
			fatti += 1
		var q: Vector2 = s.leggi(p, "pos")
		var q2: Vector2 = s2.leggi(p2, "pos")
		_verifica("mossa a %.2f s = %s" % [tempi[i], str(attesi[i])],
			q.distance_to(attesi[i]) <= 0.1 and q2.distance_to(attesi[i]) <= 0.1 and q.distance_to(q2) <= 0.1,
			"singolo=%s passi=%s" % [str(q), str(q2)])
	var s3 := Scena.new()
	var st3 := s3.nuovo("gruppo", "Stage")
	s3.metti(st3, "dim", Vector2(64, 64))
	var x1 := s3.nuovo("cornice", "A")
	var x2 := s3.nuovo("cornice", "B")
	s3.aggiungi(st3, x1)
	s3.aggiungi(st3, x2)
	var desc := {"tipo": "vai", "x": 50.0, "y": 10.0, "durata": 1.0}
	s3.muovi(x1, desc)
	s3.muovi(x2, desc)
	s3.avanza(0.5)
	var qa: Vector2 = s3.leggi(x1, "pos")
	var qb: Vector2 = s3.leggi(x2, "pos")
	_verifica("mossa copiata per due pezzi", qa.distance_to(Vector2(25, 5)) < 0.01 and qb.distance_to(Vector2(25, 5)) < 0.01, "%s %s" % [str(qa), str(qb)])
	var s4 := Scena.new()
	var st4 := s4.nuovo("gruppo", "Stage")
	s4.metti(st4, "dim", Vector2(16, 16))
	var z := s4.nuovo("cornice", "Z")
	s4.aggiungi(st4, z)
	s4.muovi(z, {"tipo": "ripeti", "volte": -1, "mossa": {"tipo": "vai", "x": 5.0, "y": 5.0, "durata": 0.0}})
	var t0 := Time.get_ticks_msec()
	s4.avanza(0.1)
	var dt := Time.get_ticks_msec() - t0
	var qz: Vector2 = s4.leggi(z, "pos")
	_verifica("ripeti di durata 0 non blocca", dt < 100 and qz == Vector2(5, 5), "%d ms %s" % [dt, str(qz)])
	var s5 := Scena.new()
	var st5 := s5.nuovo("gruppo", "Stage")
	s5.metti(st5, "dim", Vector2(32, 32))
	var q1 := s5.nuovo("cornice", "Q")
	s5.muovi(q1, {"tipo": "vai", "x": 10.0, "y": 0.0, "durata": 1.0})
	s5.avanza(0.5)
	var qq: Vector2 = s5.leggi(q1, "pos")
	_verifica("mossa di pezzo staccato non avanza", qq == Vector2.ZERO, str(qq))

func prova_sporca() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(32, 32))
	var p := s.nuovo("cornice", "P")
	s.metti(p, "dim", Vector2(8, 8))
	s.aggiungi(st, p)
	s.componi()
	_verifica("sporca falsa dopo componi", s.sporca == false)
	s.metti(p, "pos", s.leggi(p, "pos"))
	_verifica("metti stesso valore non sporca", s.sporca == false)
	s.metti(p, "pos", Vector2(6, 6))
	_verifica("metti valore diverso sporca", s.sporca == true)
	s.componi()
	s.muovi(p, {"tipo": "vai", "x": 6.0, "y": 6.0, "durata": 0.0})
	s.avanza(0.1)
	_verifica("mossa che non sposta non sporca", s.sporca == false)
	s.muovi(p, {"tipo": "vai", "x": 20.0, "y": 6.0, "durata": 1.0})
	s.avanza(0.5)
	_verifica("mossa che sposta sporca", s.sporca == true)
	s.componi()
	s.avanza(0.5)
	_verifica("fine mossa che sposta sporca", s.sporca == true)
	s.componi()
	s.avanza(0.5)
	_verifica("avanza senza mosse non sporca", s.sporca == false)

func prova_velocita() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var ids := []
	for i in 41:
		var fig := Image.create(12, 22, false, Image.FORMAT_RGBA8)
		fig.fill(Color(float(i) / 41.0, 0.5, 0.2, 1.0))
		var id := s.nuovo("immagine", "F%d" % i)
		s.metti(id, "pos", Vector2((i % 20) * 12, int(i / 20) * 22))
		s.metti_figura(id, fig)
		s.aggiungi(st, id)
		ids.append(id)
	s.componi()
	var peggio := 0.0
	for ciclo in 3:
		for id in ids:
			var fig := Image.create(12, 22, false, Image.FORMAT_RGBA8)
			fig.fill(Color(0.1 * ciclo, float(id % 7) / 7.0, 0.6, 1.0))
			s.metti_figura(id, fig)
		var t0 := Time.get_ticks_usec()
		s.componi()
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > peggio:
			peggio = ms
	print("tempo componi 41 figure: %.3f ms" % peggio)
	_verifica("41 figure 12x22 su 256x64: componi sotto 2 ms", peggio < 2.0, "%.3f ms" % peggio)

func prova_avanza_staccati() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var p := s.nuovo("cornice", "Mossa")
	s.metti(p, "dim", Vector2(8, 8))
	s.aggiungi(st, p)
	s.muovi(p, {"tipo": "vai", "x": 100.0, "y": 2.0, "durata": 2.0})
	for i in 5000:
		s.nuovo("cornice", "Staccato%d" % i)
	s.avanza(0.01)
	var peggio := 0.0
	for ciclo in 3:
		var t0 := Time.get_ticks_usec()
		s.avanza(0.01)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > peggio:
			peggio = ms
	print("tempo avanza 5000 staccati + 1 mossa: %.3f ms" % peggio)
	var q: Vector2 = s.leggi(p, "pos")
	_verifica("avanza con 5000 pezzi staccati: sotto 0,2 ms", peggio < 0.2 and q.x > 0.0, "%.3f ms %s" % [peggio, str(q)])

func prova_figure_uguali() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(256, 64))
	var fig := Image.create(24, 44, false, Image.FORMAT_RGBA8)
	fig.fill(Color(0.3, 0.6, 0.9, 1.0))
	s.componi()
	var peggio := 0.0
	for ciclo in 3:
		s.svuota(st)
		for i in 40:
			var id := s.nuovo("immagine", "F%d" % i)
			s.metti(id, "pos", Vector2((i % 20) * 12, int(i / 20) * 22))
			s.metti_figura(id, fig)
			s.metti(id, "dim", Vector2(12, 22))
			s.aggiungi(st, id)
		var t0 := Time.get_ticks_usec()
		s.componi()
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > peggio:
			peggio = ms
	print("tempo componi 40 pezzi rifatti stessa figura 24x44 -> 12x22: %.3f ms" % peggio)
	_verifica("40 pezzi nuova figura 24x44 -> 12x22: componi sotto 2 ms", peggio < 2.0, "%.3f ms" % peggio)

func prova_ferma() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(64, 64))
	var p := s.nuovo("cornice", "P")
	s.metti(p, "dim", Vector2(8, 8))
	s.aggiungi(st, p)
	s.muovi(p, {"tipo": "vai", "x": 20.0, "y": 0.0, "durata": 1.0})
	s.avanza(0.5)
	var q1: Vector2 = s.leggi(p, "pos")
	s.ferma(p)
	s.avanza(0.5)
	var q2: Vector2 = s.leggi(p, "pos")
	_verifica("ferma toglie tutte le mosse", q1.distance_to(Vector2(10, 0)) < 0.01 and q2 == q1 and s._con_mosse.is_empty(), "%s %s" % [str(q1), str(q2)])

func prova_dimentica() -> void:
	var s := Scena.new()
	var st := s.nuovo("gruppo", "Stage")
	s.metti(st, "dim", Vector2(64, 64))
	var dentro := s.nuovo("cornice", "Dentro")
	s.aggiungi(st, dentro)
	s.dimentica(dentro)
	_verifica("dimentica non tocca un pezzo attaccato", s.pezzi.has(dentro))
	s.dimentica(1)
	_verifica("dimentica non tocca il pezzo 1", s.pezzi.has(1))
	var g := s.nuovo("gruppo", "Staccato")
	var figlio := s.nuovo("cornice", "Figlio")
	s.aggiungi(g, figlio)
	s.muovi(g, {"tipo": "vai", "x": 10.0, "y": 0.0, "durata": 1.0})
	s.dimentica(g)
	_verifica("dimentica cancella lo staccato e stacca i figli",
		not s.pezzi.has(g) and s.pezzi.has(figlio) and s.leggi(figlio, "padre") == 0 and s._con_mosse.is_empty())
	s.avanza(0.5)
	_verifica("avanza dopo dimentica non lascia mosse", s._con_mosse.is_empty())
