# SPDX-License-Identifier: GPL-3.0-or-later
## Prova (29/11, punto D): luci con la logica di VPX (LuciVPX: light.cpp + bulb.cpp originali) – accensione, lampeggio
extends SceneTree
func _init() -> void:
	if not ClassDB.class_exists("LuciVPX"):
		print("LUCI: classe LuciVPX assente")
		quit(1)
		return
	var l = ClassDB.instantiate("LuciVPX")
	var a: int = l.aggiungi(1.0, 1, 0.2, 0.1, "10", 125, 0.0)      # lineare: su 0,2 per ms, giù 0,1 per ms
	var b: int = l.aggiungi(1.0, 0, 0.2, 0.2, "1100", 100, 2.0)    # nessun fader, lampeggio 1100 ogni 100 ms
	var c: int = l.aggiungi(1.0, 2, 0.2, 0.2, "10", 125, 0.0)      # incandescente (bulb.cpp, BULB_44)
	l.imposta_stato(a, 1.0)
	l.imposta_stato(c, 1.0)
	var r := []
	for t in 12:
		l.avanza(10)
		r.append("%d ms: lin %.2f | lamp %s | inc %.2f" % [(t + 1) * 10, l.intensita(a), "acceso" if l.accesa(b) else "spento", l.intensita(c)])
	l.imposta_stato(a, 0.0)
	l.imposta_stato(c, 0.0)
	for t in 6:
		l.avanza(10)
		r.append("spegne +%d ms: lin %.2f | inc %.2f" % [(t + 1) * 10, l.intensita(a), l.intensita(c)])
	for x in r:
		print("LUCI ", x)
	quit()
