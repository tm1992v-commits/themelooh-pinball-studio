# SPDX-License-Identifier: GPL-3.0-or-later
## Prova CP5: importare un modello 3D (OBJ o GLB) in una Primitiva della PRO.
extends Node

const Doc := preload("res://addons/themelooh_pinball_studio/editor_pro/documento_pro.gd")
const Foglio := preload("res://addons/themelooh_pinball_studio/editor_pro/foglio_pro.gd")
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const BASE := "user://prova_mesh_import"

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _assoluto(rel: String) -> String:
	return ProjectSettings.globalize_path(rel)

func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()

func _cancella(p: String) -> void:
	if not DirAccess.dir_exists_absolute(p):
		return
	for f in DirAccess.get_files_at(p):
		DirAccess.remove_absolute(p.path_join(f))
	for d in DirAccess.get_directories_at(p):
		_cancella(p.path_join(d))
	DirAccess.remove_absolute(p)

func _limiti(m: Dictionary) -> Dictionary:
	var vv: PackedVector3Array = m.get("vertici", PackedVector3Array())
	if vv.is_empty():
		return {}
	var mn := vv[0]
	var mx := vv[0]
	for v in vv:
		mn = Vector3(minf(mn.x, v.x), minf(mn.y, v.y), minf(mn.z, v.z))
		mx = Vector3(maxf(mx.x, v.x), maxf(mx.y, v.y), maxf(mx.z, v.z))
	return {"min": mn, "max": mx}

func _ready() -> void:
	var base := _assoluto(BASE)
	_cancella(base)
	DirAccess.make_dir_recursive_absolute(base)
	# cubo 100 x 60 x 40 centrato
	var obj := base.path_join("cubo.obj")
	var righe := PackedStringArray(["# cubo di prova"])
	for v in [Vector3(-50, -30, -20), Vector3(50, -30, -20), Vector3(50, 30, -20), Vector3(-50, 30, -20),
			Vector3(-50, -30, 20), Vector3(50, -30, 20), Vector3(50, 30, 20), Vector3(-50, 30, 20)]:
		righe.append("v %f %f %f" % [v.x, v.y, v.z])
	for f in [[1, 3, 2], [1, 4, 3], [5, 6, 7], [5, 7, 8], [1, 2, 6], [1, 6, 5],
			[2, 3, 7], [2, 7, 6], [3, 4, 8], [3, 8, 7], [4, 1, 5], [4, 5, 8]]:
		righe.append("f %d %d %d" % f)
	_scrivi(obj, "\n".join(righe) + "\n")

	var doc = Doc.new()
	var r: String = doc.nuovo(MODELLO)
	_prova("0) tavolo dal modello", r == "", r)
	var nome: String = doc.aggiungi("primitive", Vector2(300, 400))
	_prova("0b) primitiva creata", nome != "" and doc.pezzi.has(nome), nome)

	# ---- 1. importa OBJ
	r = doc.importa_mesh(nome, obj)
	var pz: Dictionary = doc.pezzi.get(nome, {})
	var atteso := "meshes/" + MeshPro._sanitize_file_name(nome) + ".glb"
	var sz: Dictionary = pz.get("size", {}) if pz.get("size", {}) is Dictionary else {}
	var uno := r == "" and bool(pz.get("use_mesh", false)) and str(pz.get("mesh", "")) == atteso \
		and is_equal_approx(float(sz.get("x", 0)), 1.0) and is_equal_approx(float(sz.get("y", 0)), 1.0) \
		and is_equal_approx(float(sz.get("z", 0)), 1.0)
	_prova("1) importa OBJ riuscito", uno, "r=%s pz=%s/%s sz=%s" % [r, str(pz.get("use_mesh")), str(pz.get("mesh")), str(sz)])

	# ---- 2. foglio.tratti
	var foglio = Foglio.new()
	foglio.size = Vector2(800, 600)
	add_child(foglio)
	foglio.imposta_documento(doc)
	await get_tree().process_frame
	var tr: Array = foglio.tratti(nome)
	var punti := 0
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for strato in tr:
		for t in strato:
			var q: PackedVector2Array = (t as Dictionary).get("p", PackedVector2Array())
			for pt in q:
				punti += 1
				mn = Vector2(minf(mn.x, pt.x), minf(mn.y, pt.y))
				mx = Vector2(maxf(mx.x, pt.x), maxf(mx.y, pt.y))
	var pos := Vector2(300, 400)
	var in_quadro := punti > 0 and absf((mx.x - mn.x) - 100.0) <= 1.0 and absf((mx.y - mn.y) - 60.0) <= 1.0 \
		and absf((mn.x + mx.x) * 0.5 - pos.x) <= 1.0 and absf((mn.y + mx.y) * 0.5 - pos.y) <= 1.0
	_prova("2) tratti del modello in 100 x 60 attorno alla posizione", in_quadro,
		"punti=%d min=%s max=%s" % [punti, str(mn), str(mx)])

	# ---- 3. annulla e ripeti
	doc.annulla()
	var dopo_annulla: Dictionary = doc.pezzi.get(nome, {})
	_prova("3a) annulla torna al prisma", not bool(dopo_annulla.get("use_mesh", false)),
		str(dopo_annulla.get("use_mesh")))
	doc.ripeti()
	var dopo_ripeti: Dictionary = doc.pezzi.get(nome, {})
	_prova("3b) ripeti torna al modello", bool(dopo_ripeti.get("use_mesh", false))
		and str(dopo_ripeti.get("mesh", "")) == atteso, str(dopo_ripeti.get("mesh")))

	# ---- 4. salva, riapri
	var pack := base.path_join("tavolo")
	r = doc.salva(pack)
	var doc2 = Doc.new()
	var ra: String = doc2.apri(pack) if r == "" else "non salvato"
	var pz2: Dictionary = doc2.pezzi.get(nome, {})
	var m2: Dictionary = MeshPro.leggi(pack, pz2) if ra == "" else {}
	var lim2 := _limiti(m2)
	var vertici2: int = (m2.get("vertici", PackedVector3Array()) as PackedVector3Array).size()
	var limiti_ok := not lim2.is_empty() \
		and (lim2["min"] as Vector3).distance_to(Vector3(-50, -30, -20)) < 0.01 \
		and (lim2["max"] as Vector3).distance_to(Vector3(50, 30, 20)) < 0.01
	_prova("4) salva e riapri: modello nel pack con gli stessi limiti",
		r == "" and ra == "" and vertici2 >= 8 and limiti_ok,
		"r=%s ra=%s vertici=%d min=%s max=%s" % [r, ra, vertici2, str(lim2.get("min")), str(lim2.get("max"))])

	# ---- 5. il GLB salvato si importa in un'altra primitiva
	var prim2: String = doc2.aggiungi("primitive", Vector2(500, 400))
	var glb_salvato := pack.path_join(atteso)
	r = doc2.importa_mesh(prim2, glb_salvato)
	var pz_alt: Dictionary = doc2.pezzi.get(prim2, {})
	var file_alt := ""
	if str(pz_alt.get("mesh", "")) != "":
		file_alt = doc2.cartella_mesh(pz_alt).path_join(str(pz_alt["mesh"]))
	_prova("5) il GLB salvato si importa in un'altra primitiva",
		r == "" and bool(pz_alt.get("use_mesh", false)) and file_alt != "" and FileAccess.file_exists(file_alt)
		and str(pz_alt.get("mesh", "")) != atteso,
		"r=%s mesh=%s file=%s" % [r, str(pz_alt.get("mesh")), file_alt])

	# ---- 6. errori: motivo non vuoto e documento non modificato
	var vuoto := base.path_join("vuoto.obj")
	_scrivi(vuoto, "")
	var txt := base.path_join("prova.txt")
	_scrivi(txt, "non sono un modello\n")
	var palla: String = doc2.aggiungi("ball", Vector2(200, 300))
	var prima := var_to_str(doc2.pezzi)
	var ver_prima: int = doc2.versione
	var motivi: Array = [
		doc2.importa_mesh(nome, base.path_join("manca.glb")),
		doc2.importa_mesh(nome, vuoto),
		doc2.importa_mesh(nome, txt),
		doc2.importa_mesh(palla, obj),
	]
	var motivi_ok := true
	for m in motivi:
		if str(m) == "":
			motivi_ok = false
	_prova("6) casi sbagliati: motivo e documento fermo",
		motivi_ok and var_to_str(doc2.pezzi) == prima and doc2.versione == ver_prima,
		str(motivi))

	# ---- 7. due primitive con lo stesso nome ripulito non si sovrascrivono
	var doc7 = Doc.new()
	doc7.nuovo(MODELLO)
	var model: Dictionary = doc7.pezzi[doc7.aggiungi("primitive", Vector2(100, 100))]
	var nomi7 := ["Mod:1", "Mod?1"]
	var dopo7 := {}
	for nm in nomi7:
		var c: Dictionary = model.duplicate(true)
		dopo7[nm] = c
	doc7._applica({}, dopo7)
	for nm in nomi7:
		doc7._file_pezzi[nm] = str(nm).replace(":", "_").replace("?", "_") + ".json"
	var r1: String = doc7.importa_mesh("Mod:1", obj)
	var r2: String = doc7.importa_mesh("Mod?1", obj)
	var m1 := str(doc7.pezzi["Mod:1"].get("mesh", ""))
	var m2b := str(doc7.pezzi["Mod?1"].get("mesh", ""))
	var f1 := doc7.cartella_mesh(doc7.pezzi["Mod:1"]).path_join(m1)
	var f2 := doc7.cartella_mesh(doc7.pezzi["Mod?1"]).path_join(m2b)
	_prova("7) stesso nome ripulito: file distinti e presenti",
		r1 == "" and r2 == "" and m1 != "" and m2b != "" and m1 != m2b
		and FileAccess.file_exists(f1) and FileAccess.file_exists(f2),
		"r1=%s r2=%s m1=%s m2=%s" % [r1, r2, m1, m2b])

	# ---- 8. duplica: stesso modello, dopo salva/riapri ci sono tutti e due
	var copie: Array = doc2.duplica([nome], Vector2(20, 20))
	var copia_nome := str(copie[0]) if not copie.is_empty() else ""
	var copia_ok: bool = copia_nome != "" and doc2.pezzi.has(copia_nome)
	if copia_ok:
		var pc: Dictionary = doc2.pezzi[copia_nome]
		copia_ok = bool(pc.get("use_mesh", false)) and str(pc.get("mesh", "")) == atteso \
			and doc2.cartella_mesh(pc) == doc2.cartella_mesh(doc2.pezzi[nome])
	_prova("8a) duplica usa lo stesso modello", copia_ok, "copia=%s" % copia_nome)
	r = doc2.salva(pack)
	var doc3 = Doc.new()
	var ra3: String = doc3.apri(pack) if r == "" else "non salvato"
	var tutti: bool = r == "" and ra3 == "" and doc3.pezzi.has(nome) and copia_nome != "" and doc3.pezzi.has(copia_nome)
	var leg_ok: bool = tutti
	if tutti:
		for nm in [nome, copia_nome]:
			var pz3: Dictionary = doc3.pezzi[nm]
			var mm: Dictionary = MeshPro.leggi(pack, pz3)
			if not bool(pz3.get("use_mesh", false)) \
					or (mm.get("vertici", PackedVector3Array()) as PackedVector3Array).size() < 8:
				leg_ok = false
	_prova("8b) duplicato: dopo salva/riapri ci sono tutti e due", leg_ok,
		"r=%s ra=%s copia=%s" % [r, ra3, copia_nome])

	print("==== MESH IMPORT PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
