# SPDX-License-Identifier: GPL-3.0-or-later
## Materiali 3D della cottura PRO: un materiale VPX (dizionario) diventa un materiale di Godot con la luce di VPX
## (luce_vpx.gdshader). Valori come Shader::SetMaterial di VPX. Rifatto il 28/12/2026: prima usava le luci di Godot e i
## metalli venivano neri, i bianchi senza rilievo.
@tool
class_name MaterialiPro
extends RefCounted

const CODICE := preload("res://addons/themelooh_pinball_studio/cottura_pro/luce_vpx.gdshader")
const COLORE_SENZA_MATERIALE := 0xB469FF     # Editor_DefaultMaterialColor di VPX

## Il metallo che Spinner::Render usa per la staffa, qualunque sia il materiale del pezzo.
const STAFFA := {"type": 1, "base_color": 0x202020, "wrap_lighting": 0.9, "glossy_color": 0x606060, "roughness": 0.4,
	"glossy_image_lerp": 1.0, "thickness": 0.05, "clearcoat_color": 0x202020, "edge": 1.0, "edge_alpha": 1.0}

## Lo zoccolo e il vetro delle lampadine: Light::Render li ha fissi.
const ZOCCOLO := {"type": 0, "base_color": 0x181818, "wrap_lighting": 0.5, "glossy_color": 0xB4B4B4, "roughness": 0.9,
	"glossy_image_lerp": 1.0, "thickness": 0.05, "clearcoat_color": 0, "edge": 1.0, "edge_alpha": 1.0}
const VETRO := {"type": 0, "base_color": 0, "wrap_lighting": 0.5, "glossy_color": 0xFFFFFF, "roughness": 0.9, "glossy_image_lerp": 1.0,
	"thickness": 0.05, "clearcoat_color": 0xFFFFFF, "edge": 1.0, "edge_alpha": 1.0, "is_opacity_active": true, "opacity": 0.2}

static var _shader: Dictionary = {}


## Colore da intero VPX 0xBBGGRR (rosso nel byte basso).
static func colore(c: int) -> Color:
	return Color(float(c & 0xFF) / 255.0, float((c >> 8) & 0xFF) / 255.0, float((c >> 16) & 0xFF) / 255.0, 1.0)


static func _vettore(c: int) -> Vector3:
	var k := colore(c)
	return Vector3(k.r, k.g, k.b)


static func _codice(trasparente: bool, somma: bool = false, dritte: bool = false, copre: bool = true) -> Shader:
	var chiave := ("somma" if somma else ("trasparente" if trasparente else "pieno")) + ("_dritte" if dritte else "") + ("" if copre else "_lascia")
	if not _shader.has(chiave):
		var s := Shader.new()
		var t := CODICE.code
		if somma:
			t = t.replace("//ALFA\n", "render_mode blend_add, depth_draw_never;\n").replace("//SOMMA", "ALBEDO = per_godot(in_srgb(tonalita(px.rgb * px.a * tinta * alfa_pezzo)));")
		elif trasparente:
			t = t.replace("//ALFA_USO", "ALPHA = a;").replace("//ALFA\n", "render_mode blend_mix, %s;\n" % ("depth_draw_always" if copre else "depth_draw_never"))
		if dritte:
			t = t.replace("cull_disabled", "cull_back")
		s.code = t
		_shader[chiave] = s
	return _shader[chiave]


## Ambiente per la luce: {nitido, lobi, diffuso: Texture2D} da un'immagine a 360 gradi, come EnvmapPrecalc di VPX.
static func ambiente(img: Image) -> Dictionary:
	var p: Image = img.duplicate()
	if p.is_compressed():
		p.decompress()
	var lineare := p.get_format() in [Image.FORMAT_RGBE9995, Image.FORMAT_RGBF, Image.FORMAT_RGBAF, Image.FORMAT_RGBH, Image.FORMAT_RGBAH]
	p.clear_mipmaps()
	if not lineare:
		p.convert(Image.FORMAT_RGBA8)
		p.srgb_to_linear()
	p.convert(Image.FORMAT_RGBF)
	if p.get_width() > 1024:
		p.resize(1024, 512, Image.INTERPOLATE_BILINEAR)
	var nitido := ImageTexture.create_from_image(p)
	var b: Image = p.duplicate()
	while b.get_width() >= 256:
		b.shrink_x2()
	b.resize(128, 64, Image.INTERPOLATE_BILINEAR)
	var rgb := b.get_data().to_float32_array()
	var dati := PackedByteArray()
	var w := 128
	var h := 64
	while true:
		# livello alto h: lobo di potenza 0,75 h² − 1, preso come Phong di potenza un quarto
		dati.append_array(GeometriaVPX.filtra_ambiente(rgb, 128, 64, w, h, maxf(0.75 * h * h - 1.0, 2.0) * 0.25).to_byte_array())
		if w == 1 and h == 1:
			break
		w = maxi(w / 2, 1)
		h = maxi(h / 2, 1)
	return {
		"nitido": nitido,
		"lobi": ImageTexture.create_from_image(Image.create_from_data(128, 64, true, Image.FORMAT_RGBF, dati)),
		"diffuso": ImageTexture.create_from_image(Image.create_from_data(64, 32, false, Image.FORMAT_RGBF,
			GeometriaVPX.filtra_ambiente(rgb, 128, 64, 64, 32, 1.0).to_byte_array())),
	}


## Vero se il pezzo si fonde con ciò che ha dietro. Come VPX: solo con l'opacità accesa e (opacità sotto 0,999 o immagine
## con trasparenza o pezzo sbiadito).
static func trasparente(m: Dictionary, immagine: Texture2D, alfa_pezzo: float = 1.0) -> bool:
	if not bool(m.get("is_opacity_active", false)):
		return false
	if float(m.get("opacity", 1.0)) < 0.999 or alfa_pezzo < 1.0:
		return true
	if immagine == null:
		return false
	var im := immagine.get_image()
	return im != null and im.detect_alpha() != Image.ALPHA_NONE


## Materiale 3D da un materiale VPX (m vuoto = pezzo senza materiale); scena = i valori di luce preparati dal fotografo;
## forma = ciò che dipende dal pezzo: luce_spenta, e per le primitive tinta (0xBBGGRR), alfa (0..1), somma (si aggiunge),
## copre (use_depth_mask: falso = ciò che si disegna dopo gli passa davanti anche se sta più in basso).
static func crea(m: Dictionary, immagine: Texture2D, scena: Dictionary = {}, forma: Dictionary = {}) -> ShaderMaterial:
	var metallo := int(m.get("type", 0)) == 1
	var opacita := float(m.get("opacity", 1.0)) if bool(m.get("is_opacity_active", false)) else 1.0
	var alfa_pezzo := float(forma.get("alfa", 1.0))
	var mat := ShaderMaterial.new()
	# chi ha l'opacità accesa si disegna nel giro dei trasparenti anche se è pieno, in ordine di depth_bias (primitive.cpp,
	# DrawMesh); le primitive ferme no
	var dopo := trasparente(m, immagine, alfa_pezzo) or (bool(m.get("is_opacity_active", false)) and not bool(forma.get("ferma", false)))
	mat.shader = _codice(dopo, bool(forma.get("somma", false)), bool(forma.get("dritte", false)), bool(forma.get("copre", true)))
	var v := {
		"base": _vettore(int(m.get("base_color", COLORE_SENZA_MATERIALE))),
		"lucido": Vector3.ZERO if metallo else _vettore(int(m.get("glossy_color", 0))),
		"smalto": _vettore(int(m.get("clearcoat_color", 0))),
		"ruvidita": pow(2.0, 10.0 * float(m.get("roughness", 0.0)) + 1.0),
		"avvolge": float(m.get("wrap_lighting", 0.0)),
		"bordo": float(m.get("edge", 1.0)),
		"spessore": float(m.get("thickness", 0.05)),
		"alfa_bordo": float(m.get("edge_alpha", 1.0)),
		"lucido_immagine": 0.0 if metallo else float(m.get("glossy_image_lerp", 1.0)),
		"opacita": opacita,
		"metallo": metallo,
		"con_immagine": immagine != null,
		"luce_spenta": float(forma.get("luce_spenta", 0.0)),
		"piano_di_gioco": bool(forma.get("piano_di_gioco", false)),
		"luce_sotto": float(forma.get("luce_sotto", 1.0)),
		"tinta": _vettore(int(forma.get("tinta", 0xFFFFFF))),
		"alfa_pezzo": alfa_pezzo,
	}
	if immagine != null:
		v["immagine"] = immagine
		v["soglia_alfa"] = float(immagine.get_meta("soglia", -1.0))
	v.merge(scena)
	for k in v:
		mat.set_shader_parameter(k, v[k])
	return mat
