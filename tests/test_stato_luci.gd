# SPDX-License-Identifier: GPL-3.0-or-later
## D42: con lo script vero, una luce accesa nell'editor nasce accesa.
extends Node

var ok := 0
var falliti := 0

func verifica(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: ", nome)

func _ready() -> void:
	var r = load("res://addons/themelooh_pinball_studio/grafica/regia_luci_2d.gd").new()
	r.luci_vpx = ClassDB.instantiate("LuciVPX")
	var id_a: int = r.luci_vpx.aggiungi(10.0, 0, 0.2, 0.2, "10", 125, 0.0)
	var id_b: int = r.luci_vpx.aggiungi(10.0, 0, 0.2, 0.2, "10", 125, 0.0)
	var id_c: int = r.luci_vpx.aggiungi(10.0, 0, 0.2, 0.2, "10", 125, 0.0)
	r._id_vpx["a"] = [id_a, 10.0, 0.0, ""]
	r._vpx_di_script["a"] = "a"
	r._id_vpx["b"] = [id_b, 10.0, 0.0, ""]
	r._vpx_di_script["b"] = "b"
	r._id_vpx["c"] = [id_c, 10.0, 0.0, ""]
	r._vpx_di_script["c"] = "c"
	r._script_vero = Node.new()

	r._ricorda_stato("A", {"stato": 1.0})
	verifica(r._stato_editor.size() == 1 and is_equal_approx(float(r._stato_editor.get("a", -1.0)), 1.0),
		"_ricorda_stato A mette 1.0 sotto a")
	r._ricorda_stato("B", {"stato": 0.0})
	r._ricorda_stato("C", {})
	verifica(not r._stato_editor.has("b") and not r._stato_editor.has("c"),
		"B (stato 0) e C (vuoto) non mettono niente")

	for nome in r._stato_editor:
		r._su_luce_scritta(str(nome), "State", r._stato_editor[nome])
	verifica(is_equal_approx(float(r.luci_vpx.stato(id_a)), 1.0), "a accesa (1.0) dopo il ciclo")
	verifica(is_equal_approx(float(r.luci_vpx.stato(id_b)), 0.0), "b spenta (0.0) dopo il ciclo")

	r._su_luce_scritta("a", "State", 0.0)
	verifica(is_equal_approx(float(r.luci_vpx.stato(id_a)), 0.0), "scrittura State 0.0 riporta a a 0.0")

	r._script_vero.free()
	if r is Node:
		r.free()
	print("==== STATO LUCI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(falliti)
