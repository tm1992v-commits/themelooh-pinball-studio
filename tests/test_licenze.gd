# SPDX-License-Identifier: GPL-3.0-or-later
## LICENCE GUARD (task LIC-003, 26/11/2026). Fails when a source file names an external pinball project or carries a
## foreign licence header without being listed in docs/licensing/SOURCE_PROVENANCE.md.
## Rule of the project: an unverified external source is BLOCKED (docs/licensing/LICENSE_AUDIT.md).
## Use: godot --headless --path . res://tests/test_licenze.tscn
extends Node

var ok := 0
var falliti := 0

const ESTENSIONI := ["gd", "gdshader", "py", "sh"]
const SALTA := ["res://.godot", "res://build", "res://gioco", "res://foto"]
## names of external code projects and markers of code taken from elsewhere
const SEGNALI := "(?i)(\\bvpx\\b|\\bvpe\\b|visual pinball|vpinball|mission pinball|\\bmpf\\b|license:\\s*gplv3|tradott[oa] da|translated from|ported from)"
## licence headers other than ours
const SPDX := "SPDX-License-Identifier:\\s*([A-Za-z0-9.+-]+)"


func _prova(nome: String, vero: bool) -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome)


## The register is docs/licensing/SOURCE_PROVENANCE.md in the public repository; in the development workspace the
## documents live next to the app, in ../pubblico/docs/.
static func registro() -> String:
	for p in ["res://docs/licensing/SOURCE_PROVENANCE.md",
			ProjectSettings.globalize_path("res://").path_join("../pubblico/docs/licensing/SOURCE_PROVENANCE.md")]:
		if FileAccess.file_exists(p):
			return FileAccess.get_file_as_string(p)
	return ""


static func sorgenti(dir := "res://") -> Array:
	var out: Array = []
	for s in SALTA:
		if dir.begins_with(s):
			return out
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.get_extension() in ESTENSIONI:
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if not sub.begins_with("."):
			out.append_array(sorgenti(dir.path_join(sub)))
	return out


## Files that need a provenance row but have none. Returns [path, reason].
static func non_dichiarati(testo_registro: String) -> Array:
	var re := RegEx.create_from_string(SEGNALI)
	var re_spdx := RegEx.create_from_string(SPDX)
	var mancanti: Array = []
	for f in sorgenti():
		var t := FileAccess.get_file_as_string(f)
		var rel: String = f.trim_prefix("res://")
		var m := re.search(t)
		var motivo := ""
		if m != null:
			motivo = "names «%s»" % m.get_string()
		for ms in re_spdx.search_all(t):
			if ms.get_string(1) != "GPL-3.0-or-later":
				motivo = "licence header %s" % ms.get_string(1)
		if motivo != "" and not testo_registro.contains("`%s`" % rel):
			mancanti.append([rel, motivo])
	return mancanti


func _ready() -> void:
	var reg := registro()
	_prova("the provenance register exists", reg != "")
	var lista := sorgenti()
	_prova("source files found (%d)" % lista.size(), lista.size() > 50)
	# the guard must catch a new file: an invented text that names VPX is not in the register
	var re := RegEx.create_from_string(SEGNALI)
	_prova("the guard recognises a VPX mention", re.search("# translated from VPX hitflipper.cpp") != null)
	_prova("the guard ignores normal text", re.search("# la paletta spinge la pallina") == null)
	var mancanti := non_dichiarati(reg)
	for x in mancanti:
		print("         not in SOURCE_PROVENANCE.md: ", x[0], " (", x[1], ")")
	_prova("every external source is declared in SOURCE_PROVENANCE.md (%d missing)" % mancanti.size(), mancanti.is_empty())
	print("==== LICENZE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
