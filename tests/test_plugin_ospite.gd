# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA D1c1 (18/12/2026): l'ospite dei plugin (MotoreVPX.avvia_plugin) chiama FlexDMDPluginLoad di VUPIICS e
## registra le sue classi script. Il numero atteso è contato nello stesso test dal sorgente copiato identico:
## righe `RegisterFlexDMD_<Classe>(regLambda);` di FlexDMDPluginLoad (le classi passate a RegisterScriptClass).
## Nota DATO: FlexDMDPlugin.cpp definisce 27 PSC_CLASS_START ma ne registra 24; VideoDef, ImageSequenceDef e AssetSrc
## hanno il PSC_CLASS_START e la loro Register...() non viene mai chiamata da FlexDMDPluginLoad (in VUPIICS e' cosi').
## Avvio: godot --headless --path . res://tests/test_plugin_ospite.tscn
extends Node

var ok := 0
var falliti := 0

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")

func _ready() -> void:
	await get_tree().process_frame
	ok = 0
	falliti = 0
	if not ClassDB.class_exists("MotoreVPX"):
		print("FALLITO  classe nativa MotoreVPX caricata")
		print("==== PLUGIN OSPITE: 0 OK, 1 FALLITI ====")
		get_tree().quit(1)
		return
	ok += 1
	print("OK       classe nativa MotoreVPX caricata")
	var m = ClassDB.instantiate("MotoreVPX")
	var atteso := _conta_classi_vupiics()
	var n: int = int(m.call("avvia_plugin"))
	print("classi registrate = ", n, " (RegisterFlexDMD_*(regLambda) in FlexDMDPlugin.cpp = ", atteso, ")")
	if atteso > 0 and n == atteso:
		ok += 1
		print("OK       FlexDMDPluginLoad chiamato da TPS, classi registrate == RegisterFlexDMD_*(regLambda)")
	else:
		falliti += 1
		print("FALLITO  classi registrate ", n, " != ", atteso)
	var o_b2s: Dictionary = m.call("crea_plugin", "b2s.server")
	if o_b2s.has("estraneo"):
		ok += 1
		print("OK       crea_plugin(b2s.server) = estraneo ", o_b2s["estraneo"])
	else:
		falliti += 1
		print("FALLITO  crea_plugin(b2s.server) = ", o_b2s)
	var o_fx: Dictionary = m.call("crea_plugin", "flexdmd.flexdmd")
	if o_fx.has("estraneo"):
		ok += 1
		print("OK       crea_plugin(flexdmd.flexdmd) = estraneo ", o_fx["estraneo"])
	else:
		falliti += 1
		print("FALLITO  crea_plugin(flexdmd.flexdmd) = ", o_fx)
	var n2: int = int(m.call("avvia_plugin"))
	if n2 == n and n2 > 0:
		ok += 1
		print("OK       seconda avvia_plugin dà lo stesso numero")
	else:
		falliti += 1
		print("FALLITO  seconda avvia_plugin: ", n2)
	m = null
	_prova_script_plugin()
	_prova_vpinmame_senza_rom()
	_prova_dmd_chiusura()
	print("==== PLUGIN OSPITE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

## P1e-b: VPinMAME.Controller oggetto VERO senza ROM (nessuna ROM scaricata): nessun crash e errore come VUPIICS.
func _prova_vpinmame_senza_rom() -> void:
	var pack := "user://prova_vpinmame_senza_rom"
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	var f := FileAccess.open(pack.path_join("table.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Tavolo1"}))
	f.close()
	f = FileAccess.open(pack.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string("""Option Explicit
Sub Tavolo1_Init
	Dim v
	Set v = CreateObject("VPinMAME.Controller")
	Debug.Print "VPM=" & TypeName(v)
	v.GameName = "nonesiste"
	v.Run
	Debug.Print "DOPO"
	Set v = Nothing
End Sub
""")
	f.close()
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [])
	st.avvia()
	var r: Dictionary = st.rapporto()
	var uscita := str(r["uscita"])
	var errori := str(r["errori"])
	var vpm_vero := uscita.contains("VPM=Object")
	var errore_giusto := errori.contains("Game name not found") or (r["errori"] as Array).is_empty()
	if caricato and vpm_vero and errore_giusto:
		ok += 1
		print("OK       VPinMAME senza ROM: oggetto vero e ", "errore «Game name not found» come VUPIICS" if not (r["errori"] as Array).is_empty() else "Run senza errore")
	else:
		falliti += 1
		print("FALLITO  VPinMAME senza ROM: uscita ", uscita, " errori ", errori)


func _conta_classi_vupiics() -> int:
	var percorso := ProjectSettings.globalize_path("res://").path_join(
		"../motore_cpp/vpx_originale/plugins/flexdmd/FlexDMDPlugin.cpp").simplify_path()
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		print("file non trovato: ", percorso)
		return -1
	var testo := f.get_as_text()
	var re := RegEx.new()
	re.compile("RegisterFlexDMD_[A-Za-z0-9_]+\\(regLambda\\)")
	var n := re.search_all(testo).size()
	# P1b: HelloScript registra 1 classe (RegisterScriptClass), WMP 3 (RegisterWMP_*(regLambda)); gli altri plugin
	# copiati (HelloWorld, UpscaleDMD, AlphaDMD, Nixie) non registrano classi script.
	for coppia in [["helloscript/helloscript.cpp", "RegisterScriptClass\\(&"], ["wmp/WMPPlugin.cpp", "RegisterWMP_[A-Za-z0-9_]+\\(regLambda\\)"], ["pup/PUPPlugin.cpp", "RegisterPUP_[A-Za-z0-9_]+\\("], ["b2s/B2SPlugin.cpp", "RegisterB2S_[A-Za-z0-9_]+\\(classLambda\\)"], ["pinmame/PinMAMEPlugin.cpp", "RegisterPinMAME_[A-Za-z0-9_]+\\(regLambda\\)"]]:
		var f2 := FileAccess.open(ProjectSettings.globalize_path("res://").path_join(
			"../motore_cpp/vpx_originale/plugins/" + coppia[0]).simplify_path(), FileAccess.READ)
		if f2 == null:
			print("file non trovato: ", coppia[0])
			return -1
		var re2 := RegEx.new()
		re2.compile(coppia[1])
		n += re2.search_all(f2.get_as_text()).size()
	return n


## D1c2 + D1c3 (18/12/2026): lo script VERO del tavolo (ScriptTavoloVPX, CreateObject riscritto in CreatePluginObject)
## riceve l'oggetto VERO del plugin (DynamicDispatch) per FlexDMD.FlexDMD e UltraDMD.DMDObject.
func _prova_script_plugin() -> void:
	var pack := "user://prova_plugin_ospite"
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	var f := FileAccess.open(pack.path_join("table.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Tavolo1"}))
	f.close()
	f = FileAccess.open(pack.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string("""Option Explicit
Sub Tavolo1_Init
	Dim d, u
	Set d = CreateObject("FlexDMD.FlexDMD")
	d.Width = 128
	d.Height = 32
	d.GameName = "x"
	d.Run = True
	Debug.Print "TN=" & TypeName(d)
	Debug.Print "W=" & d.Width
	Debug.Print "H=" & d.Height
	Debug.Print "G=" & d.GameName
	Debug.Print "R=" & d.Run
	d.Run = False
	Dim w, c
	Set w = CreateObject("WMPlayer.OCX")
	w.URL = ""
	Set c = w.controls
	Debug.Print "WMP=" & TypeName(w) & "|" & TypeName(c)
	Set c = Nothing
	Set w = Nothing
	Dim b
	Set b = CreateObject("B2S.Server")
	b.B2SName = "x"
	b.Run = True
	b.B2SSetData 1, 1
	b.Stop
	Debug.Print "B2S=" & TypeName(b)
	Set b = Nothing
	Dim p
	Set p = CreateObject("PinUpPlayer.PinDisplay")
	p.B2SInit "", "x"
	p.B2SData "D", 1
	Debug.Print "PUP=" & TypeName(p)
	Set p = Nothing
	Set u = CreateObject("UltraDMD.DMDObject")
	u.Init
	Debug.Print "U=" & TypeName(u)
	Set u = Nothing
	Set d = Nothing
	Debug.Print "FINE"
End Sub
""")
	f.close()
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [])
	var r: Dictionary = st.rapporto()
	if caricato and (r["errori"] as Array).is_empty():
		ok += 1
		print("OK       script FlexDMD: carica() vero, nessun errore")
	else:
		falliti += 1
		print("FALLITO  script FlexDMD carica(): ", str(r["errori"]))
	var avviato: bool = st.avvia()
	r = st.rapporto()
	if avviato and (r["errori"] as Array).is_empty():
		ok += 1
		print("OK       script FlexDMD: avvia() vero, nessun errore di script")
	else:
		falliti += 1
		print("FALLITO  script FlexDMD avvia(): ", str(r["errori"]))
	var uscita: Array = r["uscita"]
	var testo := ""
	for x in uscita:
		testo += str(x) + "|"
	if testo.contains("W=128") and testo.contains("H=32") and testo.contains("G=x"):
		ok += 1
		print("OK       script FlexDMD: valori riletti W=128 H=32 G=x")
	else:
		falliti += 1
		print("FALLITO  script FlexDMD valori: ", testo)
	if testo.contains("TN=") and testo.contains("R=True") and testo.contains("U=") and testo.contains("FINE"):
		ok += 1
		print("OK       script FlexDMD: TypeName, Run=True, UltraDMD.Init, FINE")
	else:
		falliti += 1
		print("FALLITO  script FlexDMD uscita: ", testo)
	print("     uscita: ", testo)


## D1c4 + D1c5 + D1c6 (18/12/2026): il DMD di FlexDMD letto come VUPIICS (ResURIResolver, DefaultDmdUri), i callback
## differiti a ogni passo, la chiusura del motore (OnGameEnd + UnloadPlugins) e la ripartenza pulita dell'ospite.
func _prova_dmd_chiusura() -> void:
	var pack := "user://prova_plugin_dmd"
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	var f := FileAccess.open(pack.path_join("table.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Tavolo1"}))
	f.close()
	f = FileAccess.open(pack.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string("""Option Explicit
Dim gDmd, gLabel, gFont
Sub Tavolo1_Init
	Set gDmd = CreateObject("FlexDMD.FlexDMD")
	gDmd.Width = 128
	gDmd.Height = 32
	gDmd.GameName = "x"
	gDmd.Show = True
	gDmd.Run = True
	Set gFont = gDmd.NewFont("FlexDMD.Resources.teeny_tiny_pixls-5.fnt", 16777215, 0, 0)
	Set gLabel = gDmd.NewLabel("L", gFont, "CIAO")
	gDmd.Stage.AddActor gLabel
End Sub
""")
	f.close()
	var motore = ClassDB.instantiate("MotoreVPX")
	var vuoto0: Dictionary = motore.call("dammi_dmd")
	if vuoto0.is_empty():
		ok += 1
		print("OK       dammi_dmd() prima di avviare: vuoto")
	else:
		falliti += 1
		print("FALLITO  dammi_dmd() prima di avviare: ", vuoto0.keys())
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [])
	var r: Dictionary = st.rapporto()
	var avviato: bool = st.avvia()
	r = st.rapporto()
	if caricato and avviato and (r["errori"] as Array).is_empty():
		ok += 1
		print("OK       DMD: carica+avvia senza errori di script")
	else:
		falliti += 1
		print("FALLITO  DMD carica/avvia: ", str(r["errori"]))
	OS.delay_msec(120)
	motore.call("avanza_ms", 16)
	var d1: Dictionary = motore.call("dammi_dmd")
	var d1_ok := (not d1.is_empty()) and int(d1.get("larghezza", 0)) == 128 and int(d1.get("altezza", 0)) == 32 \
		and (d1.get("dati", PackedByteArray()) as PackedByteArray).size() == 128 * 32 * 4
	if d1_ok:
		ok += 1
		print("OK       dammi_dmd(): 128x32, formato ", int(d1["formato"]), ", frame_id ", int(d1["frame_id"]))
	else:
		falliti += 1
		print("FALLITO  dammi_dmd(): ", d1.keys(), " ", d1.get("larghezza", -1), "x", d1.get("altezza", -1))
	motore.call("script_esegui", "gLabel.Text = \"MONDO\"")
	OS.delay_msec(150)
	motore.call("avanza_ms", 16)
	OS.delay_msec(60)
	var d2: Dictionary = motore.call("dammi_dmd")
	if (not d2.is_empty()) and int(d2.get("frame_id", -1)) > int(d1.get("frame_id", -1)):
		ok += 1
		print("OK       dammi_dmd(): frame_id cresce col testo cambiato (", int(d1["frame_id"]), " -> ", int(d2["frame_id"]), ")")
	else:
		falliti += 1
		print("FALLITO  dammi_dmd() frame_id: ", d1.get("frame_id", -1), " -> ", d2.get("frame_id", -1))
	var nonnulli := 0
	if not d2.is_empty():
		for x in (d2.get("dati", PackedByteArray()) as PackedByteArray):
			if x != 0:
				nonnulli += 1
	if nonnulli > 0:
		ok += 1
		print("OK       dammi_dmd(): pixel non nulli dopo il cambio testo (", nonnulli, " byte)")
	else:
		falliti += 1
		print("FALLITO  dammi_dmd(): nessun pixel non nullo dopo il cambio testo")
	# Chiusura del motore: OnGameEnd + UnloadPlugins (plugin_ospite_ferma) quando l'ultimo motore muore.
	st = null
	motore = null
	var m2 = ClassDB.instantiate("MotoreVPX")
	var dopo: Dictionary = m2.call("dammi_dmd")
	if dopo.is_empty():
		ok += 1
		print("OK       dopo la chiusura: nessun sorgente DMD")
	else:
		falliti += 1
		print("FALLITO  dopo la chiusura dammi_dmd(): ", dopo.keys())
	var n3: int = int(m2.call("avvia_plugin"))
	if n3 == _conta_classi_vupiics():
		ok += 1
		print("OK       dopo la chiusura: l'ospite riparte pulito (", n3, " classi)")
	else:
		falliti += 1
		print("FALLITO  riavvio ospite dopo chiusura: ", n3)
	var o3: Dictionary = m2.call("crea_plugin", "flexdmd.flexdmd")
	if o3.has("estraneo"):
		ok += 1
		print("OK       dopo la chiusura: crea_plugin(flexdmd.flexdmd) = estraneo ", o3["estraneo"])
	else:
		falliti += 1
		print("FALLITO  dopo la chiusura crea_plugin: ", o3)
	m2 = null
	print("     chiusura completata senza crash")
