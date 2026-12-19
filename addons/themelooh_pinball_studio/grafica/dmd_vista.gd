# SPDX-License-Identifier: GPL-3.0-or-later
## D1c7 (18/12/2026): la texture del DMD letto dal motore (`MotoreVPX.dammi_dmd()`), rifatta SOLO quando cambia il
## frame_id, come VUPIICS: `Renderer::RenderBuiltInDisplay` (renderer/Renderer.cpp 1670: ricarica la texture solo se
## `frameId` o il sorgente cambiano) e `textbox.cpp:288` (`dmd.state.frameId != m_uploadedFrameId`).
## I formati sono quelli di ControllerPlugin.h 193-196 e BaseTexture::Update (textbox.cpp:290-296):
##   1 CTLPI_DISPLAY_FORMAT_LUM32F  = un float per punto (luminanza, BW_FP32)
##   2 CTLPI_DISPLAY_FORMAT_SRGB888 = tre byte sRGB per punto
##   3 CTLPI_DISPLAY_FORMAT_SRGB565 = un uint16 per punto
extends RefCounted

const FORMATO_LUM32F := 1
const FORMATO_SRGB888 := 2
const FORMATO_SRGB565 := 3

var texture: ImageTexture = null
var frame_id: int = -1
var larghezza: int = 0
var altezza: int = 0
var formato: int = 0
var aggiornamenti: int = 0   # quante volte la texture è stata rifatta (per le prove)
## H1 (19/12/2026): formato di Image dell'ultima texture (L8 o RGB8) e quante volte è stata aggiornata sul posto
## con `ImageTexture.update()` invece di rifarla (per le prove: a fotogramma nuovo si riusa la stessa texture).
var formato_img: int = 0
var aggiornamenti_sul_posto: int = 0
## H1: in headless il RenderingServer finto ignora texture_2d_update (get_image() resterebbe il primo fotogramma):
## lì, dove non si disegna, la texture si rifà come prima; con la finestra vera si aggiorna sul posto con update().
var _aggiorna_sul_posto := DisplayServer.get_name() != "headless"

## D1c7c: i 7 profili DMD di VUPIICS con i valori PREDEFINITI di src/core/Settings_properties.inl:776-845
## (indice = profile di SetupDMDRender; 0 = Profile1 «Legacy Renderer» 0x2D52FF/0x404040/25/0.75/0.90/0.1,
## 1 = Profile2 «Classic Neon plasma DMD» 0.6, 2 = Red Led 0x1523FF, 3 = Green Led 0x23FF15, 4 = Yellow Led
## 0x23FFFF, 5 = Generic Plasma 0xFFFFFF 0.6, 6 = Generic Led 0xFFFFFF 0.75). Campi: [DotTint, UnlitDotColor,
## DotBrightness, DotSize, DotSharpness, DiffuseGlow].
const PROFILI_DMD := [
	[0x2D52FF, 0x404040, 25.0, 0.75, 0.90, 0.1],
	[0x2D52FF, 0x404040, 25.0, 0.60, 0.90, 0.1],
	[0x1523FF, 0x404040, 25.0, 0.75, 0.90, 0.1],
	[0x23FF15, 0x404040, 25.0, 0.75, 0.90, 0.1],
	[0x23FFFF, 0x404040, 25.0, 0.75, 0.90, 0.1],
	[0xFFFFFF, 0x404040, 25.0, 0.60, 0.90, 0.1],
	[0xFFFFFF, 0x404040, 25.0, 0.75, 0.90, 0.1],
]

## D1c7c: InvsRGB di Helpers.fxh:322-330 (sRGB -> lineare), come Renderer.cpp:336-346 la applica a DotTint e
## UnlitDotColor; convertColor (utils/color.h:23-28) è solo componente/255 (COLORREF 0x00BBGGRR).
static func inv_srgb(c: float) -> float:
	if c <= 0.04045:
		return c * (1.0 / 12.92)
	return pow(c * (1.0 / 1.055) + (0.055 / 1.055), 2.4)

static func coloref_a_rgb(c: int) -> Color:
	return Color(float(c & 255) / 255.0, float(c & 65280) / 65280.0, float(c & 16711680) / 16711680.0)

## D1c7c: uniformi del materiale DMD calcolate COME Renderer::SetupDMDRender (Renderer.cpp:1125-1149) e
## SetupDisplayRenderer (Renderer.cpp:983-1029). Profilo 0..6 (PROFILI_DMD). color_tint è il dispTint del chiamante
## (flasher: Color del pezzo /255 come convertColor flasher.cpp:1105; tabellone: (1,1,1) Renderer.cpp:1694),
## brightness = color.w (flasher) o 1 (tabellone). add_blend_mod e output_mode = ColorSpace (0 linear, 1 Reinhard,
## 2 Reinhard_sRGB, Renderer.h:169-174).
static func uniformi_dmd(profile: int, bw: bool, color_tint: Color, brightness: float, w: int, h: int,
		add_blend_mod: float, output_mode: int,
		glass_tint := Color(1, 1, 1), glass_roughness := 0.0, has_glass := false) -> Dictionary:
	var pr: Array = PROFILI_DMD[clampi(profile, 0, PROFILI_DMD.size() - 1)]
	var dot_rgb := coloref_a_rgb(int(pr[0]))
	var dot_lin := Color(inv_srgb(dot_rgb.r), inv_srgb(dot_rgb.g), inv_srgb(dot_rgb.b))
	var unlit_rgb := coloref_a_rgb(int(pr[1]))
	var unlit_lin := Color(inv_srgb(unlit_rgb.r), inv_srgb(unlit_rgb.g), inv_srgb(unlit_rgb.b))
	var dot_brightness := float(pr[2])
	var dot_size := float(pr[3])
	var dot_sharp := float(pr[4])
	var diffuse := float(pr[5])
	var full_brightness := brightness * dot_brightness
	# Renderer.cpp:1130-1133: dotColor = BW ? color * m_dmdDotColor[profile].rgb : color
	var dc := Color(color_tint.r * dot_lin.r, color_tint.g * dot_lin.g, color_tint.b * dot_lin.b) if bw else color_tint
	return {
		"vColor_Intensity": Vector4(dc.r * full_brightness, dc.g * full_brightness, dc.b * full_brightness, diffuse),
		"staticColor_Alpha": Vector4(unlit_lin.r, unlit_lin.g, unlit_lin.b, float(output_mode)),
		"vRes_Alpha_time": Vector4(float(w), float(h), add_blend_mod, 0.0),
		# Renderer.cpp:1142-1147
		"displayProperties": Vector4(1.0 if (not bw) else 0.0,
			0.5 * (1.0 + (1.0 / (2.0 + 0.5)) * dot_size / 2.0),
			0.5 + 0.5 * (dot_size * (1.0 - dot_sharp)), 0.0),
		# SetupDisplayRenderer Renderer.cpp:986-990
		"glassTint_Roughness": Vector4(glass_tint.r, glass_tint.g, glass_tint.b, glass_roughness),
		"w_h_height": Vector4(0.0, 0.0, 0.0, 1.0 if has_glass else 0.0),
	}

static func imposta_material_dmd(mat: ShaderMaterial, u: Dictionary) -> void:
	for k in u:
		mat.set_shader_parameter(k, u[k])

## Image del fotogramma nel formato del sorgente: L8 per LUM32F (il float 0..1 diventa luminanza 8 bit),
## RGB8 per SRGB888 e SRGB565 decodificato (bit 15..11 R, 10..5 G, 4..0 B, come la sorgente 5-6-5).
## H1 (19/12/2026): i byte del fotogramma diventano Image con `Image.create_from_data` (una copia sola, niente
## `set_pixel` per punto, che costava 3,5 ms su un DMD 256x64). I formati che vanno convertiti (LUM32F -> L8,
## SRGB565 -> RGB8) si convertono in un PackedByteArray; SRGB888 è già RGB8. Stessi valori di prima:
## - LUM32F: L8 = uint8_t(clamp(lum,0,1) * 255) (troncamento, come Image::set_pixel su L8: 0,5 -> 127)
## - SRGB565: bit 15..11 R, 10..5 G, 4..0 B, come prima ((v>>11)&31)*255/31 ecc.
static func crea_image(d: Dictionary) -> Image:
	var w := int(d.get("larghezza", 0))
	var h := int(d.get("altezza", 0))
	var fmt := int(d.get("formato", 0))
	var dati = d.get("dati", PackedByteArray())
	if w <= 0 or h <= 0 or not (dati is PackedByteArray):
		return null
	var b: PackedByteArray = dati
	var n := w * h
	if fmt == FORMATO_LUM32F:
		if b.size() < n * 4:
			return null
		if b.size() > n * 4:
			b = b.slice(0, n * 4)
		# H1: RF (un float per punto) -> L8 in C++ con Image.convert: stesso troncamento di set_pixel su L8
		# (0,5 -> 127, verificato), ma senza il giro di 4096 set_pixel in GDScript.
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, b)
		if img == null:
			return null
		img.convert(Image.FORMAT_L8)
		return img
	if fmt == FORMATO_SRGB888:
		if b.size() < n * 3:
			return null
		if b.size() > n * 3:
			b = b.slice(0, n * 3)
		return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, b)
	if fmt == FORMATO_SRGB565:
		if b.size() < n * 2:
			return null
		var p := PackedByteArray()
		p.resize(n * 3)
		for i in n:
			var v := int(b[i * 2]) | (int(b[i * 2 + 1]) << 8)
			p[i * 3] = int(float(((v >> 11) & 0x1F) * 255) / 31.0)
			p[i * 3 + 1] = int(float(((v >> 5) & 0x3F) * 255) / 63.0)
			p[i * 3 + 2] = int(float((v & 0x1F) * 255) / 31.0)
		return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, p)
	return null

## Aggiorna la texture se il fotogramma è nuovo (frame_id diverso o dimensioni/formato diversi). true se ha rifatto
## la texture. Come VUPIICS: a frame_id uguale non si tocca niente.
func aggiorna(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	var fid := int(d.get("frame_id", -1))
	var w := int(d.get("larghezza", 0))
	var h := int(d.get("altezza", 0))
	var fmt := int(d.get("formato", 0))
	if texture != null and fid == frame_id and w == larghezza and h == altezza and fmt == formato:
		return false
	var img := crea_image(d)
	if img == null:
		return false
	# H1: se la texture c'è già con la stessa misura e lo stesso formato di Image si aggiorna sul posto con update()
	# (niente ImageTexture nuova a ogni fotogramma); altrimenti si crea.
	if _aggiorna_sul_posto and texture != null and texture.get_width() == w and texture.get_height() == h \
		and formato_img == img.get_format():
		texture.update(img)
		aggiornamenti_sul_posto += 1
	else:
		texture = ImageTexture.create_from_image(img)
	formato_img = img.get_format()
	frame_id = fid
	larghezza = w
	altezza = h
	formato = fmt
	aggiornamenti += 1
	return true
