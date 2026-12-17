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
		var img := Image.create(w, h, false, Image.FORMAT_L8)
		for i in n:
			var lum := b.decode_float(i * 4)
			img.set_pixel(i % w, i / w, Color(clampf(lum, 0.0, 1.0), 0.0, 0.0, 1.0))
		return img
	if fmt == FORMATO_SRGB888:
		if b.size() < n * 3:
			return null
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		for i in n:
			img.set_pixel(i % w, i / w, Color8(b[i * 3], b[i * 3 + 1], b[i * 3 + 2]))
		return img
	if fmt == FORMATO_SRGB565:
		if b.size() < n * 2:
			return null
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		for i in n:
			var v := int(b[i * 2]) | (int(b[i * 2 + 1]) << 8)
			var r := ((v >> 11) & 0x1F) * 255 / 31
			var g := ((v >> 5) & 0x3F) * 255 / 63
			var bl := (v & 0x1F) * 255 / 31
			img.set_pixel(i % w, i / w, Color8(r, g, bl))
		return img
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
	texture = ImageTexture.create_from_image(img)
	frame_id = fid
	larghezza = w
	altezza = h
	formato = fmt
	aggiornamenti += 1
	return true
