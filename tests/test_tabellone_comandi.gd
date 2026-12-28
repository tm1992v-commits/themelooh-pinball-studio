# SPDX-License-Identifier: GPL-3.0-or-later
## Prove di tabellone_comandi.gd: valori iniziali, tabella membri, figure/dmd, immagine, segmenti, memoria.

extends Node

const Comandi = preload("res://addons/themelooh_pinball_studio/motore_vpx/tabellone_comandi.gd")
const Segmenti = preload("res://addons/themelooh_pinball_studio/grafica/tabellone/segmenti.gd")

var ok := 0
var falliti := 0
var cartella := "user://test_tabellone_comandi/immagini"

func _verifica(nome: String, cond: bool, dettaglio := "") -> void:
	if cond:
		ok += 1
		print("OK - ", nome)
	else:
		falliti += 1
		print("FALLITO - ", nome, " ", dettaglio)

func _nuovo() -> Array:
	var cont := [0]
	var c = Comandi.new()
	var callable := func() -> int:
		cont[0] += 1
		return cont[0]
	c.prepara(callable, cartella)
	var tab: int = c.crea()
	return [c, tab, cont]

func _salva(nome: String, col: Color) -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(col)
	img.save_png(ProjectSettings.globalize_path(cartella.path_join(nome)))

func _salva_png_in(dir: String, nome: String, col: Color) -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(col)
	img.save_png(ProjectSettings.globalize_path(dir.path_join(nome)))

func _salva_jpg_in(dir: String, nome: String, col: Color) -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.fill(col)
	img.save_jpg(ProjectSettings.globalize_path(dir.path_join(nome)))

func _nuovo_senza_cartella() -> Array:
	var cont := [0]
	var c = Comandi.new()
	var callable := func() -> int:
		cont[0] += 1
		return cont[0]
	c.prepara(callable, "")
	var tab: int = c.crea()
	return [c, tab, cont]

func _relativo_a_res(assoluto: String) -> String:
	var da := ProjectSettings.globalize_path("res://").simplify_path().split("/", false)
	var a := assoluto.simplify_path().split("/", false)
	var i := 0
	while i < da.size() and i < a.size() and da[i] == a[i]:
		i += 1
	var parti: Array = []
	for j in range(i, da.size()):
		parti.append("..")
	for j in range(i, a.size()):
		parti.append(a[j])
	return "/".join(parti)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cartella))
	_salva("prova1.png", Color8(100, 50, 200, 255))
	_salva("PROVA2.PNG", Color8(10, 20, 30, 255))
	_salva("prova3.png", Color8(40, 40, 40, 255))
	_salva("prova4.png", Color8(60, 60, 60, 255))
	_salva("prova5.png", Color8(80, 80, 80, 255))
	_salva_grande("grande.png", false)
	_salva_grande("trasp.png", true)
	prova_iniziali()
	prova_tabella()
	prova_errori()
	prova_dmd()
	prova_dmd_velocita()
	prova_getlabel()
	prova_frame_id()
	prova_blocco()
	prova_acceso()
	prova_segmenti()
	prova_punto1_segmenti_packed()
	prova_punto2_memoria()
	prova_punto3_font()
	prova_punto4_clearactions()
	prova_punto5_conversioni()
	prova_punto6_campo()
	prova_punto7_valore()
	prova_senza_cartella()
	print("==== TABELLONE COMANDI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)

func prova_iniziali() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	_verifica("ha(tabellone)", c.ha(tab))
	_verifica("ha(inventato) falso", not c.ha(999999))
	_verifica("Width 128", c.chiama(tab, "Width", 0, []) == [true, 128], str(c.chiama(tab, "Width", 0, [])))
	_verifica("Height 32", c.chiama(tab, "Height", 0, []) == [true, 32])
	_verifica("Run false", c.chiama(tab, "Run", 0, []) == [true, false])
	_verifica("Show true", c.chiama(tab, "Show", 0, []) == [true, true])
	_verifica("Clear false", c.chiama(tab, "Clear", 0, []) == [true, false])
	_verifica("RenderMode 0", c.chiama(tab, "RenderMode", 0, []) == [true, 0])
	_verifica("Version 1009", c.chiama(tab, "Version", 0, []) == [true, 1009])
	_verifica("GameName vuoto", c.chiama(tab, "GameName", 0, []) == [true, ""])
	_verifica("TableFile vuoto", c.chiama(tab, "TableFile", 0, []) == [true, ""])
	_verifica("ProjectFolder vuoto", c.chiama(tab, "ProjectFolder", 0, []) == [true, ""])
	_verifica("Color 0", c.chiama(tab, "Color", 0, []) == [true, 0])
	_verifica("maiuscole Width", c.chiama(tab, "wIdTh", 0, []) == [true, 128])
	_verifica("maiuscole Version", c.chiama(tab, "vErSiOn", 0, []) == [true, 1009])
	_verifica("proprieta' in modo 2", c.chiama(tab, "Width", 2, []) == [true, 128])
	_verifica("metodo senza argomenti in modo 0", c.chiama(tab, "LockRenderThread", 0, []) == [true])
	_verifica("UnlockRenderThread", c.chiama(tab, "UnLockRenderThread", 2, []) == [true])
	_verifica("vs scrittura vietata su Version", c.chiama(tab, "Version", 1, [5]) == [false])
	_verifica("Width cambia il fondale", c.chiama(tab, "Width", 1, [256]) == [true] and c.chiama(tab, "Width", 0, []) == [true, 256])

func _valore(genere: String, membro: String, vt: Dictionary, vp: Dictionary, vtx: Dictionary, vim: Dictionary, vcn: Dictionary) -> Variant:
	match genere:
		"tabellone":
			return vt.get(membro, null)
		"testo":
			return vtx.get(membro, null)
		"immagine", "video":
			return vim.get(membro, null)
		"cornice":
			return vcn.get(membro, null)
	return vp.get(membro, null)

func prova_tabella() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var font: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 16777215, 0, 1])[1]
	var g: Dictionary = c.chiama(tab, "NewGroup", 2, ["G"])[1]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["L", font, "ciao"])[1]
	var img: Dictionary = c.chiama(tab, "NewImage", 2, ["I", "VPX.prova1"])[1]
	var vid: Dictionary = c.chiama(tab, "NewVideo", 2, ["V", "VPX.prova1"])[1]
	var fr: Dictionary = c.chiama(tab, "NewFrame", 2, ["F"])[1]
	var fab: Dictionary = c.chiama(g["parte"], "ActionFactory", 0, [])[1]
	var mv: Dictionary = c.chiama(fab["parte"], "MoveTo", 2, [10, 20, 1.0])[1]
	var fig: Dictionary = c.chiama(img["parte"], "Bitmap", 0, [])[1]
	var tab2: int = c.crea()
	var istanze := {
		"tabellone": tab2, "pezzo": g["parte"], "gruppo": g["parte"], "testo": lbl["parte"],
		"immagine": img["parte"], "video": vid["parte"], "cornice": fr["parte"],
		"fabbrica": fab["parte"], "mossa": mv["parte"], "figura": fig["parte"], "carattere": font["parte"],
	}
	var vt := {"width": 160, "height": 40, "run": true, "show": true, "clear": true, "gamename": "Gioco",
		"tablefile": "res://x/t.vpx", "projectfolder": "res://x", "color": 16711680, "rendermode": 1, "segments": [1, 2, 3]}
	var vp := {"name": "Rinominato", "x": 7.0, "y": 8.0, "width": 30.0, "height": 12.0, "visible": false, "clip": true}
	var vtx := {"text": 12, "font": font}
	var vim := {"bitmap": fig}
	var vcn := {"thickness": 5, "bordercolor": 16711680, "fill": true, "fillcolor": 255}
	var arghi := {
		"tabellone": {"lockrenderthread": [], "unlockrenderthread": [], "newgroup": ["NuovoG"],
			"newlabel": ["NuovoL", font, "ciao"], "newframe": ["NuovoF"], "newimage": ["NuovoI", "VPX.prova1"],
			"newvideo": ["NuovoV", "VPX.PROVA2"], "newfont": ["Font-13.fnt", 255, 0, 1]},
		"pezzo": {"setbounds": [1, 2, 30, 40], "setposition": [3, 4], "setsize": [10, 20],
			"setalignedposition": [5, 6, 4], "addaction": [mv], "clearactions": []},
		"gruppo": {"addactor": [fr], "removeactor": [fr], "removeall": [], "haschild": ["L"],
			"getgroup": ["G"], "getlabel": ["L"], "getimage": ["I"], "getvideo": ["V"], "getframe": ["F"]},
		"fabbrica": {"moveto": [10, 20, 1.0], "wait": [0.5], "sequence": [], "repeat": [mv, 3]},
		"mossa": {"add": [mv]},
	}
	var tutti_ok := true
	for genere in ["tabellone", "pezzo", "gruppo", "testo", "immagine", "video", "cornice", "figura", "carattere", "fabbrica", "mossa"]:
		if not Comandi.TABELLA.has(genere):
			tutti_ok = false
			continue
		var parte: int = istanze[genere]
		for membro in Comandi.TABELLA[genere]:
			var voce: Dictionary = Comandi.TABELLA[genere][membro]
			var es: Array = c.chiama(parte, membro, 3, [])
			if es != [true]:
				_verifica("tabella %s.%s esiste" % [genere, membro], false, str(es))
				tutti_ok = false
			var t: String = voce["t"]
			if t == "rw" or t == "r":
				var r: Array = c.chiama(parte, membro, 0, [])
				if r.is_empty() or r[0] != true:
					_verifica("tabella %s.%s lettura" % [genere, membro], false, str(r))
					tutti_ok = false
			if t == "rw" or t == "w":
				var val = _valore(genere, membro, vt, vp, vtx, vim, vcn)
				var w: Array = c.chiama(parte, membro, 1, [val])
				if w != [true]:
					_verifica("tabella %s.%s scrittura" % [genere, membro], false, str(w))
					tutti_ok = false
			if t == "fn":
				var ar: Array = []
				if arghi.has(genere) and arghi[genere].has(membro):
					ar = arghi[genere][membro]
				var r2: Array = c.chiama(parte, membro, 2, ar)
				if r2.is_empty() or r2[0] != true:
					_verifica("tabella %s.%s metodo" % [genere, membro], false, str(r2))
					tutti_ok = false
	if tutti_ok:
		ok += 1
		print("OK - ogni membro della tabella in lettura e scrittura")
	_verifica("Width scritto 160", c.chiama(tab2, "Width", 0, []) == [true, 160])
	_verifica("Testo numero 12 diventa \"12\"", c.chiama(lbl["parte"], "Text", 0, []) == [true, "12"], str(c.chiama(lbl["parte"], "Text", 0, [])))
	_verifica("NewFont altezza 13 = grande", _font_grande(c, tab, "Font-f7by13.fnt"))
	_verifica("NewFont altezza 5 = piccolo", not _font_grande(c, tab, "Font-5.fnt"))

func _font_grande(c, tab: int, risorsa: String) -> bool:
	var f: Dictionary = c.chiama(tab, "NewFont", 2, [risorsa, 255, 0, 0])[1]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["ProvaFont", f, "A"])[1]
	var w_piccola: float = c.chiama(lbl["parte"], "Height", 0, [])[1]
	var f2: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 255, 0, 0])[1]
	var lbl2: Dictionary = c.chiama(tab, "NewLabel", 2, ["ProvaFont2", f2, "A"])[1]
	var w5: float = c.chiama(lbl2["parte"], "Height", 0, [])[1]
	return w_piccola > w5

func prova_errori() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	_verifica("membro inventato [false]", c.chiama(tab, "Pippo", 0, []) == [false])
	_verifica("membro inventato modo 2 [false]", c.chiama(tab, "Pippo", 2, [1]) == [false])
	var prima: int = a[2][0]
	_verifica("modo 3 senza effetti NewGroup", c.chiama(tab, "NewGroup", 3, ["X"]) == [true] and a[2][0] == prima)
	_verifica("modo 3 senza effetti Width", c.chiama(tab, "Width", 3, []) == [true] and c.chiama(tab, "Width", 0, [])[1] == 128)
	_verifica("modo 3 inventato [false]", c.chiama(tab, "Pippo", 3, []) == [false])
	var r: Array = c.chiama(tab, "NewImage", 2, ["X", "VPX.nonesiste"])
	_verifica("NewImage mancante", r.size() == 2 and r[0] == true and r[1].has("niente"), str(r))
	var r2: Array = c.chiama(tab, "NewImage", 2, ["X", "IMG.prova1"])
	_verifica("NewImage prefisso sbagliato", r2.size() == 2 and r2[1].has("niente"), str(r2))
	var r3: Array = c.chiama(tab, "NewImage", 2, ["X", "vpx.prova1"])
	_verifica("NewImage prefisso maiuscolo rifiutato", r3.size() == 2 and r3[1].has("niente"), str(r3))

func prova_dmd() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var n: Dictionary = c.chiama(tab, "NewImage", 2, ["Normale", "VPX.PROVA1"])[1]
	_verifica("nome senza badare alle maiuscole", not n.has("niente"))
	_verifica("immagine normale 2x2", c.chiama(n["parte"], "Width", 0, [])[1] == 2.0 and c.chiama(n["parte"], "Height", 0, [])[1] == 2.0)
	var d: Dictionary = c.chiama(tab, "NewImage", 2, ["Dmd", "VPX.prova1&dmd=2"])[1]
	_verifica("dmd=2 meta' misura", c.chiama(d["parte"], "Width", 0, [])[1] == 1.0 and c.chiama(d["parte"], "Height", 0, [])[1] == 1.0)
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	c.chiama(st, "AddActor", 2, [d])
	c.chiama(tab, "RenderMode", 1, [2])
	c.chiama(tab, "Run", 1, [true])
	var im: Dictionary = c.immagine()
	var dati: PackedByteArray = im["dati"]
	var r8: int = dati[0]
	var g8: int = dati[1]
	var b8: int = dati[2]
	_verifica("dmd=2 RGB 100,50,200 *1.24 = 124,62,248 (+-2 nativo)", absi(r8 - 124) <= 2 and absi(g8 - 62) <= 2 and absi(b8 - 248) <= 2, "%d,%d,%d" % [r8, g8, b8])

func _salva_grande(nome: String, con_alpha: bool) -> void:
	var img := Image.create(512, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 512:
			var a := 255
			if con_alpha:
				a = (x + y) % 256
			img.set_pixel(x, y, Color8((x * 3 + y) % 256, (x + y * 5) % 256, (x * 7) % 256, a))
	img.save_png(ProjectSettings.globalize_path(cartella.path_join(nome)))

func _dmd_lento(img: Image) -> Image:
	var src_img: Image = img.duplicate()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)
	var w := src_img.get_width()
	var h := src_img.get_height()
	var nw := w / 2
	var nh := h / 2
	var tab := PackedInt32Array()
	tab.resize(1021)
	for s in 1021:
		var val := int(round(float(s) * 0.25 * 1.24))
		tab[s] = 255 if val > 255 else val
	var src := src_img.get_data()
	var dst := PackedByteArray()
	dst.resize(nw * nh * 4)
	for y in nh:
		for x in nw:
			var base_i := ((y * 2) * w + x * 2) * 4
			var sotto := ((y * 2 + 1) * w + x * 2) * 4
			for c in 4:
				var somma: int = src[base_i + c] + src[base_i + 4 + c] + src[sotto + c] + src[sotto + 4 + c]
				dst[(y * nw + x) * 4 + c] = tab[somma]
	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	out.set_data(nw, nh, false, Image.FORMAT_RGBA8, dst)
	return out

func prova_dmd_velocita() -> void:
	var img := Image.new()
	img.load(ProjectSettings.globalize_path(cartella.path_join("grande.png")))
	var rif := _dmd_lento(img)
	var scarto := 0
	var peggio := 0.0
	for ciclo in 3:
		var a := _nuovo()
		var c = a[0]
		var tab: int = a[1]
		var t0 := Time.get_ticks_usec()
		var d: Dictionary = c.chiama(tab, "NewImage", 2, ["Dmd", "VPX.grande&dmd=2"])[1]
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > peggio:
			peggio = ms
		if ciclo == 0:
			var pz: Dictionary = c._oggetti[d["parte"]]
			var ott: Image = c._oggetti[pz["figura"]]["img"]
			var b1 := ott.get_data()
			var b2 := rif.get_data()
			for i in b1.size():
				var df := absi(int(b1[i]) - int(b2[i]))
				if df > scarto:
					scarto = df
	print("dmd=2 opaca 512x128: %.3f ms, scarto max dal giro lento %d" % [peggio, scarto])
	_verifica("dmd=2 opaca 512x128 sotto 4 ms", peggio < 4.0, "%.3f ms" % peggio)
	_verifica("dmd=2 opaca scarto dal giro lento al massimo 2", scarto <= 2, str(scarto))
	peggio = 0.0
	for ciclo in 3:
		var a2 := _nuovo()
		var c2 = a2[0]
		var tab2: int = a2[1]
		var t1 := Time.get_ticks_usec()
		var d2: Dictionary = c2.chiama(tab2, "NewImage", 2, ["Dmd", "VPX.trasp&dmd=2"])[1]
		var ms2 := float(Time.get_ticks_usec() - t1) / 1000.0
		if ms2 > peggio:
			peggio = ms2
		if ciclo == 0:
			var pz2: Dictionary = c2._oggetti[d2["parte"]]
			var ot2: Image = c2._oggetti[pz2["figura"]]["img"]
			_verifica("dmd=2 trasp 512x128 diventa 256x64", ot2.get_width() == 256 and ot2.get_height() == 64)
	print("dmd=2 trasparenza 512x128: %.3f ms" % peggio)
	_verifica("dmd=2 trasparenza 512x128 sotto 12 ms", peggio < 12.0, "%.3f ms" % peggio)

func prova_getlabel() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["a", {"niente": true}, "ciao"])[1]
	c.chiama(st, "AddActor", 2, [lbl])
	var g1: Array = c.chiama(st, "GetLabel", 2, ["a"])
	var g2: Array = c.chiama(st, "GetLabel", 2, ["a"])
	_verifica("GetLabel stessa parte", g1[0] and g2[0] and g1[1].get("parte", -1) == lbl["parte"] and g2[1].get("parte", -2) == lbl["parte"], "%s %s" % [str(g1), str(g2)])
	var g3: Array = c.chiama(st, "GetFrame", 2, ["a"])
	_verifica("GetFrame cerca solo cornici", g3[0] and g3[1].has("niente"), str(g3))
	_verifica("HasChild", c.chiama(st, "HasChild", 2, ["a"]) == [true, true])
	_verifica("HasChild falso", c.chiama(st, "HasChild", 2, ["zzz"]) == [true, false])

func prova_frame_id() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["a", {"niente": true}, "ciao"])[1]
	c.chiama(st, "AddActor", 2, [lbl])
	c.chiama(tab, "RenderMode", 1, [2])
	c.chiama(tab, "Run", 1, [true])
	var im1: Dictionary = c.immagine()
	var im2: Dictionary = c.immagine()
	_verifica("frame_id fermo se niente cambia", im1["frame_id"] == im2["frame_id"] and is_same(im1, im2), "%d %d" % [im1["frame_id"], im2["frame_id"]])
	c.chiama(lbl["parte"], "Text", 1, ["ciao!"])
	var im3: Dictionary = c.immagine()
	_verifica("frame_id +1 se cambia", im3["frame_id"] == im1["frame_id"] + 1, "%d -> %d" % [im1["frame_id"], im3["frame_id"]])
	a[0] = c

func prova_blocco() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["a", {"niente": true}, "uno"])[1]
	c.chiama(st, "AddActor", 2, [lbl])
	c.chiama(tab, "RenderMode", 1, [2])
	c.chiama(tab, "Run", 1, [true])
	var base: Dictionary = c.immagine()
	var f0: int = base["frame_id"]
	c.chiama(tab, "LockRenderThread", 2, [])
	c.chiama(lbl["parte"], "Text", 1, ["due"])
	var b1: Dictionary = c.immagine()
	_verifica("bloccato rende l'ultima immagine", is_same(base, b1) and b1["frame_id"] == f0, str(b1.get("frame_id")))
	c.chiama(tab, "LockRenderThread", 2, [])
	c.chiama(tab, "UnlockRenderThread", 2, [])
	c.chiama(lbl["parte"], "Text", 1, ["tre"])
	var b2: Dictionary = c.immagine()
	_verifica("ancora bloccato con conto 1", b2["frame_id"] == f0)
	c.chiama(tab, "UnlockRenderThread", 2, [])
	var b3: Dictionary = c.immagine()
	_verifica("sbloccato cambia frame", b3["frame_id"] == f0 + 1, "%d" % b3["frame_id"])
	c.chiama(tab, "UnlockRenderThread", 2, [])
	c.chiama(tab, "UnlockRenderThread", 2, [])
	c.chiama(tab, "LockRenderThread", 2, [])
	c.chiama(lbl["parte"], "Text", 1, ["quattro"])
	var b4: Dictionary = c.immagine()
	_verifica("conto non scende sotto 0", b4["frame_id"] == f0 + 1)
	c.chiama(tab, "UnlockRenderThread", 2, [])
	var b5: Dictionary = c.immagine()
	_verifica("sblocco finale cambia frame", b5["frame_id"] == f0 + 2)

func prova_acceso() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	c.chiama(tab, "Run", 1, [true])
	var im: Dictionary = c.immagine()
	_verifica("immagine presente con Run e Show", not im.is_empty() and im.has("dati"))
	c.chiama(tab, "Show", 1, [false])
	_verifica("Show false -> {}", c.immagine() == {})
	c.chiama(tab, "Show", 1, [true])
	c.chiama(tab, "Run", 1, [false])
	_verifica("Run false -> {}", c.immagine() == {})

func prova_segmenti() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	c.chiama(tab, "Run", 1, [true])
	c.chiama(tab, "RenderMode", 1, [3])
	var vals: Array = []
	for i in 32:
		vals.append(0x7f7f)
	c.chiama(tab, "Segments", 1, [vals])
	var im: Dictionary = c.immagine()
	_verifica("segmenti formato 1 128x32", im.get("formato", -1) == 1 and im.get("larghezza", 0) == 128 and im.get("altezza", 0) == 32, str(im.get("formato")))
	var f: PackedFloat32Array = im["dati"].to_float32_array()
	var accesi := 0
	for v in f:
		if v > 0.0:
			accesi += 1
	var rif: Image = Segmenti.disegna(vals, Color.WHITE)
	rif.convert(Image.FORMAT_L8)
	var attesi := 0
	for b in rif.get_data():
		if b > 0:
			attesi += 1
	_verifica("segmenti punti accesi come Segmenti.disegna", accesi == attesi and accesi > 0, "accesi=%d attesi=%d" % [accesi, attesi])
	var spenta: Image = Segmenti._cella(0, Color.WHITE)
	var barra := spenta.get_pixel(1, 0)
	_verifica("segmenti spenti barretta 0 valgono 2", barra.r8 == 2 and barra.g8 == 2 and barra.b8 == 2, "%d,%d,%d" % [barra.r8, barra.g8, barra.b8])
	var vuoto := spenta.get_pixel(7, 0)
	_verifica("segmenti punto (7,0) vale 0", vuoto.r8 == 0 and vuoto.g8 == 0 and vuoto.b8 == 0, "%d,%d,%d" % [vuoto.r8, vuoto.g8, vuoto.b8])

func prova_punto1_segmenti_packed() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var pf := PackedFloat64Array()
	pf.resize(32)
	for i in 32:
		pf[i] = 0.0
	pf[0] = 1.0
	var r: Array = c.chiama(tab, "Segments", 1, [pf])
	_verifica("segments PackedFloat64Array accettato", r == [true], str(r))
	var letto: Array = c.chiama(tab, "Segments", 0, [])[1]
	_verifica("segments PackedFloat64Array letto", letto.size() == 32 and letto[0] == 1 and letto[1] == 0, str(letto.size()))
	var pi := PackedInt32Array([3, 4])
	_verifica("segments PackedInt32Array accettato", c.chiama(tab, "Segments", 1, [pi]) == [true] and c.chiama(tab, "Segments", 0, [])[1] == [3, 4], str(c.chiama(tab, "Segments", 0, [])))
	var pb := PackedByteArray([7, 8])
	_verifica("segments PackedByteArray accettato", c.chiama(tab, "Segments", 1, [pb]) == [true] and c.chiama(tab, "Segments", 0, [])[1] == [7, 8])
	var misti: Array = [1, {"x": 1}, null, "5", "abc", 2.7]
	_verifica("segments valori strani = 0", c.chiama(tab, "Segments", 1, [misti]) == [true] and c.chiama(tab, "Segments", 0, [])[1] == [1, 0, 0, 5, 0, 2], str(c.chiama(tab, "Segments", 0, [])))
	var scena = c._oggetti[tab]["scena"]
	scena.sporca = false
	c.chiama(tab, "Segments", 1, [misti])
	_verifica("segments uguale non sporca", not scena.sporca)
	c.chiama(tab, "Segments", 1, [[9]])
	_verifica("segments diverso sporca", scena.sporca)

func prova_punto2_memoria() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var cont: Array = a[2]
	var risorse := ["VPX.prova1", "VPX.PROVA2", "VPX.prova3", "VPX.prova4", "VPX.prova5"]
	var pezzi_prima := 0
	for k in c._oggetti:
		if c._oggetti[k]["tipo"] == "pezzo":
			pezzi_prima += 1
	var t0 := Time.get_ticks_msec()
	for i in 20000:
		c.chiama(tab, "NewImage", 2, ["", risorse[i % 5]])
	var dt := Time.get_ticks_msec() - t0
	var pezzi_dopo := 0
	for k in c._oggetti:
		if c._oggetti[k]["tipo"] == "pezzo":
			pezzi_dopo += 1
	var nuove: int = pezzi_dopo - pezzi_prima
	print("20.000 NewImage a nome vuoto di 5 risorse: %d ms, pezzi nuovi %d" % [dt, nuove])
	_verifica("nome vuoto: al massimo 5 pezzi nuovi", nuove <= 5, str(nuove))
	var p1: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova1"])[1]
	var p2: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova1"])[1]
	_verifica("nome vuoto: stessa parte se intatto", p1.has("parte") and p1["parte"] == p2.get("parte", -2), "%s %s" % [str(p1), str(p2)])
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	c.chiama(st, "AddActor", 2, [p1])
	var p3: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova3"])[1]
	var p4: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova3"])[1]
	c.chiama(st, "AddActor", 2, [p3])
	var p5: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova3"])[1]
	_verifica("due pezzi a nome vuoto attaccati sono diversi", p3.get("parte", -1) != p5.get("parte", -2) and p3.get("parte", -3) == p4.get("parte", -4), "%s %s %s" % [str(p3), str(p4), str(p5)])
	var q1: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova4"])[1]
	var q2: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova4"])[1]
	c.chiama(q1["parte"], "Name", 1, ["cambiato"])
	var q3: Dictionary = c.chiama(tab, "NewImage", 2, ["", "VPX.prova4"])[1]
	_verifica("nome vuoto: scrittura toglie dalla memoria", q1["parte"] == q2["parte"] and q3["parte"] != q1["parte"], "%s %s" % [str(q1), str(q3)])
	var g: Dictionary = c.chiama(tab, "NewGroup", 2, ["GruppoVecchio"])[1]
	var figlio: Dictionary = c.chiama(tab, "NewLabel", 2, ["Etichetta", {"niente": true}, "ciao"])[1]
	c.chiama(g["parte"], "AddActor", 2, [figlio])
	c.chiama(st, "AddActor", 2, [g])
	c.chiama(st, "RemoveActor", 2, [g])
	for i in 10000:
		c.chiama(tab, "NewGroup", 2, ["nome_%d" % i])
	c.chiama(st, "AddActor", 2, [g])
	var trovata: Array = c.chiama(st, "GetLabel", 2, ["Etichetta"])
	_verifica("gruppo staccato e rimesso si vede ancora", trovata[0] and trovata[1].get("parte", -1) == figlio["parte"], str(trovata))

func prova_punto3_font() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var f1: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 255, 16, 2])[1]
	var f2: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 255, 16, 2])[1]
	var f3: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 65535, 16, 2])[1]
	_verifica("NewFont stessi valori = stessa parte", f1["parte"] == f2["parte"], str(f1))
	_verifica("NewFont valori diversi = parte diversa", f1["parte"] != f3["parte"], str(f3))
	_verifica("RegEx compilata una volta", c._rx_grande != null)

func prova_punto4_clearactions() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var g: Dictionary = c.chiama(tab, "NewGroup", 2, ["G"])[1]
	var fab: Dictionary = c.chiama(g["parte"], "ActionFactory", 0, [])[1]
	var mv: Dictionary = c.chiama(fab["parte"], "MoveTo", 2, [10, 20, 1.0])[1]
	c.chiama(g["parte"], "AddAction", 2, [mv])
	var sid: int = c._oggetti[g["parte"]]["sid"]
	var scena = c._oggetti[tab]["scena"]
	_verifica("mossa presente prima di ClearActions", scena.pezzi[sid]["_mosse"].size() == 1 and scena._con_mosse.has(sid))
	c.chiama(g["parte"], "ClearActions", 2, [])
	_verifica("ClearActions ferma le mosse", scena.pezzi[sid]["_mosse"].is_empty() and not scena._con_mosse.has(sid))

func prova_punto5_conversioni() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	_verifica("scrittura senza argomenti [false]", c.chiama(tab, "Width", 1, []) == [false])
	_verifica("Width con Dictionary = 0", c.chiama(tab, "Width", 1, [{"a": 1}]) == [true] and c.chiama(tab, "Width", 0, []) == [true, 0], str(c.chiama(tab, "Width", 0, [])))
	_verifica("Width con null = 0", c.chiama(tab, "Width", 1, [null]) == [true] and c.chiama(tab, "Width", 0, []) == [true, 0])
	_verifica("Width con testo numerico", c.chiama(tab, "Width", 1, ["320"]) == [true] and c.chiama(tab, "Width", 0, []) == [true, 320])
	_verifica("Width con testo strano = 0", c.chiama(tab, "Width", 1, ["abc"]) == [true] and c.chiama(tab, "Width", 0, []) == [true, 0])
	_verifica("Run vero = -1", c.chiama(tab, "Run", 1, [-1]) == [true] and c.chiama(tab, "Run", 0, []) == [true, true])
	_verifica("Run Dictionary = false", c.chiama(tab, "Run", 1, [{"a": 1}]) == [true] and c.chiama(tab, "Run", 0, []) == [true, false], str(c.chiama(tab, "Run", 0, [])))
	_verifica("Run testo 0 = false", c.chiama(tab, "Run", 1, [-1]) == [true] and c.chiama(tab, "Run", 1, ["0"]) == [true] and c.chiama(tab, "Run", 0, []) == [true, false])
	_verifica("GameName null = vuoto", c.chiama(tab, "GameName", 1, [null]) == [true] and c.chiama(tab, "GameName", 0, []) == [true, ""])
	_verifica("GameName numero = testo", c.chiama(tab, "GameName", 1, [12]) == [true] and c.chiama(tab, "GameName", 0, []) == [true, "12"])
	_verifica("GameName Dictionary = vuoto", c.chiama(tab, "GameName", 1, [{"a": 1}]) == [true] and c.chiama(tab, "GameName", 0, []) == [true, ""])
	var fr: Dictionary = c.chiama(tab, "NewFrame", 2, ["F"])[1]
	_verifica("Thickness testo numerico", c.chiama(fr["parte"], "Thickness", 1, ["5"]) == [true] and c.chiama(fr["parte"], "Thickness", 0, []) == [true, 5])
	_verifica("Thickness Dictionary = 0", c.chiama(fr["parte"], "Thickness", 1, [{"a": 1}]) == [true] and c.chiama(fr["parte"], "Thickness", 0, []) == [true, 0])
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["L", {"niente": true}, "x"])[1]
	_verifica("Text Dictionary = vuoto", c.chiama(lbl["parte"], "Text", 1, [{"a": 1}]) == [true] and c.chiama(lbl["parte"], "Text", 0, []) == [true, ""])
	_verifica("NewLabel testo null = vuoto", c.chiama(tab, "NewLabel", 2, ["L2", {"niente": true}, null])[0] == true)

func prova_punto6_campo() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["a", {"niente": true}, "ciao"])[1]
	c.chiama(st, "AddActor", 2, [lbl])
	c.chiama(tab, "RenderMode", 1, [2])
	c.chiama(tab, "Run", 1, [true])
	var im1: Dictionary = c.immagine()
	var f1: int = im1["frame_id"]
	c.chiama(tab, "RenderMode", 1, [2])
	_verifica("stesso RenderMode non sporca", not c._oggetti[tab]["scena"].sporca and c.immagine()["frame_id"] == f1)
	c.chiama(tab, "Show", 1, [false])
	c.chiama(tab, "Show", 1, [true])
	var im2: Dictionary = c.immagine()
	_verifica("riaccendere Show non cresce frame_id", im2.get("frame_id", -1) == f1, "%d %d" % [f1, im2.get("frame_id", -1)])
	c.chiama(tab, "Run", 1, [false])
	c.chiama(tab, "Run", 1, [true])
	_verifica("riaccendere Run non cresce frame_id", c.immagine().get("frame_id", -1) == f1)
	c.chiama(tab, "GameName", 1, ["Gioco"])
	var im3: Dictionary = c.immagine()
	_verifica("GameName scritto uguale non sporca", c.chiama(tab, "GameName", 1, ["Gioco"]) == [true] and not c._oggetti[tab]["scena"].sporca and c.immagine()["frame_id"] == im3["frame_id"])
	var scena = c._oggetti[tab]["scena"]
	scena.sporca = false
	c.chiama(tab, "Clear", 1, [true])
	var dopo_clear: bool = scena.sporca
	scena.sporca = false
	c.chiama(tab, "Clear", 1, [true])
	_verifica("Clear uguale non sporca", dopo_clear and not scena.sporca)

func prova_punto7_valore() -> void:
	var a := _nuovo()
	var c = a[0]
	var tab: int = a[1]
	var font: Dictionary = c.chiama(tab, "NewFont", 2, ["Font-5.fnt", 255, 0, 0])[1]
	var g: Dictionary = c.chiama(tab, "NewGroup", 2, ["G"])[1]
	var lbl: Dictionary = c.chiama(tab, "NewLabel", 2, ["L", font, "ciao"])[1]
	var img: Dictionary = c.chiama(tab, "NewImage", 2, ["I", "VPX.prova1"])[1]
	var vid: Dictionary = c.chiama(tab, "NewVideo", 2, ["V", "VPX.prova1"])[1]
	var fr: Dictionary = c.chiama(tab, "NewFrame", 2, ["F"])[1]
	var fig: Dictionary = c.chiama(img["parte"], "Bitmap", 0, [])[1]
	var fab: Dictionary = c.chiama(g["parte"], "ActionFactory", 0, [])[1]
	var mv: Dictionary = c.chiama(fab["parte"], "MoveTo", 2, [10, 20, 1.0])[1]
	var st: int = c.chiama(tab, "Stage", 0, [])[1]["parte"]
	var parti := {"tabellone": tab, "stage": st, "gruppo": g["parte"], "testo": lbl["parte"],
		"immagine": img["parte"], "video": vid["parte"], "cornice": fr["parte"],
		"figura": fig["parte"], "carattere": font["parte"], "fabbrica": fab["parte"], "mossa": mv["parte"]}
	var tutti := true
	for nome in parti:
		var r0: Array = c.chiama(parti[nome], "_valore", 0, [])
		var r3: Array = c.chiama(parti[nome], "_valore", 3, [])
		if not (r0.size() == 2 and r0[0] == true and r0[1] == null and r3 == [true]):
			tutti = false
			_verifica("_valore su %s" % nome, false, "%s %s" % [str(r0), str(r3)])
	if tutti:
		_verifica("_valore [true, null] in modo 0 e [true] in modo 3 per ogni oggetto", true)

func prova_senza_cartella() -> void:
	var dir_ass := "user://test_tabellone_comandi/assoluto"
	var dir_rel := "user://test_tabellone_comandi/relativo"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_ass.path_join("images")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_rel.path_join("images")))
	_salva_png_in(dir_ass.path_join("images"), "assoluta.png", Color8(10, 200, 30, 255))
	_salva_png_in(dir_rel.path_join("images"), "relativa.png", Color8(30, 40, 210, 255))
	_salva_jpg_in(dir_ass.path_join("images"), "foto.jpeg", Color8(200, 120, 40, 255))
	# prepara(f, "") con TableFile assoluto
	var a := _nuovo_senza_cartella()
	var c = a[0]
	var tab: int = a[1]
	c.chiama(tab, "TableFile", 1, [ProjectSettings.globalize_path(dir_ass.path_join("tavolo.vpx"))])
	var na: Dictionary = c.chiama(tab, "NewImage", 2, ["Assoluta", "VPX.assoluta"])[1]
	_verifica("TableFile assoluto trova la figura",
		not na.has("niente") and c.chiama(na["parte"], "Width", 0, [])[1] == 2.0, str(na))
	var nj: Dictionary = c.chiama(tab, "NewImage", 2, ["Foto", "VPX.foto"])[1]
	_verifica("estensione .jpeg trovata",
		not nj.has("niente") and c.chiama(nj["parte"], "Width", 0, [])[1] == 2.0, str(nj))
	# prepara(f, "") con TableFile relativo a res://
	var b := _nuovo_senza_cartella()
	var cb = b[0]
	var tab_r: int = b[1]
	var tf_rel := _relativo_a_res(ProjectSettings.globalize_path(dir_rel.path_join("tavolo.vpx")))
	cb.chiama(tab_r, "TableFile", 1, [tf_rel])
	var nr: Dictionary = cb.chiama(tab_r, "NewImage", 2, ["Relativa", "VPX.relativa"])[1]
	_verifica("TableFile relativo a res:// trova la figura",
		not nr.has("niente") and cb.chiama(nr["parte"], "Width", 0, [])[1] == 2.0, str(nr) + " tf=" + tf_rel)
