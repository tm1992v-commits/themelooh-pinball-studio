// SPDX-License-Identifier: GPL-3.0-or-later
// D1c7c (18/12/2026): DMD di un flasher e del tabellone, traduzione FEDELE del ramo DMD di VUPIICS
// src/shaders/bgfx/fs_display.sc (VUPIICS e' compilato con BGFX: CMakeLists.txt:36, VPinballX_BGFX; il ramo legacy
// DMDShader.hlsl non si usa). Blocchi e righe di provenienza (fs_display.sc):
//   uniformi comuni        36-52   (vColor_Intensity=lit/diffuseStrength, staticColor_Alpha=unlit/displayOutputMode,
//                                   glassTint_Roughness, w_h_height=glassAmbient/hasGlass, displayProperties)
//   ReinhardToneMap        59-64   (BURN_HIGHLIGHTS 0.25, MAX_BURST 1000, CIE Y 0.176204/0.812985/0.0108109)
//   DMD                    127-133 (N_SAMPLES=2; dmdSize=xy, addBlendMod=z; coloredDMD, sdfOffset, dotThreshold)
//   vetro + DMD            166-283 (vetro 225-236; accumulo DMD 283-330: 5x5 punti, sdf, sharp, diffuse, mix col vetro)
//   miscela finale         374-410 (lum = unlitLum*unlit + litLum*lit, vetro, tonemap per displayOutputMode,
//                                   codifica additiva addBlendMod)
//   FBGamma                316-336, 353-359 di src/shaders/bgfx/common.sh (sRGB: f<=0.0031308 ? 12.92*f :
//                                   1.055*pow(f,1/2.4)-0.055; Rec709 a 338-350 e' un'altra funzione)
//   InvsRGB                322-330 di src/shaders/hlsl_glsl/Helpers.fxh (decodifica sRGB dei frame colorati: in
//                                   VUPIICS la fa il sampler hardware, fs_display.sc:313-317)
//   displayTex             fs_display.sc:33 e' un sampler legato dal renderer (Renderer.cpp:1148 SetTexture(displayTex,
//                          dmd.get())). In Godot il CanvasItem lega la propria texture al sampler predefinito TEXTURE
//                          (TextureRect.texture / Polygon2D.texture): e' quello che si campiona qui, perche' il
//                          materiale non riceve nessun parametro displayTex.
// NOTA 2D: la fusione additiva di VUPIICS usa stati di fusione speciali (fs_display.sc 394-408); in Godot il
// CanvasItem fonde in alpha normale, quindi con addBlendMod != 0 il fondo si legge con hint_screen_texture e si
// applica la stessa formula (dst' = dst + outLum*(1 - m*(1-dst)) per m>0; dst' = outLum + dst*(1-m) per m<0).
shader_type canvas_item;

uniform sampler2D displayGlass : filter_linear, repeat_disable;
uniform sampler2D schermo : hint_screen_texture, filter_linear, repeat_disable;

uniform vec4 vColor_Intensity = vec4(1.0, 1.0, 1.0, 0.0);   // lit, diffuseStrength
uniform vec4 staticColor_Alpha = vec4(0.0, 0.0, 0.0, 2.0);  // unlit, displayOutputMode
uniform vec4 glassTint_Roughness = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 w_h_height = vec4(0.0, 0.0, 0.0, 0.0);         // glassAmbient*2, hasGlass
uniform vec4 displayProperties = vec4(0.0, 0.75, 0.55, 0.0); // coloredDMD, sdfOffset, dotThreshold
uniform vec4 vRes_Alpha_time = vec4(128.0, 32.0, 0.0, 0.0);  // dmdSize, addBlendMod

#define N_SAMPLES 2
#define BURN_HIGHLIGHTS 0.25
#define MAX_BURST 1000.0

vec3 ReinhardToneMap(vec3 color)
{
	// fs_display.sc:59-64
	float l = min(dot(color, vec3(0.176204, 0.812985, 0.0108109)), MAX_BURST);
	return color * ((l * BURN_HIGHLIGHTS + 1.0) / (l + 1.0));
}

float fbGamma1(float f)
{
	// common.sh:316-336 (sRGB), usata da FBGamma (common.sh:353-359)
	if (f <= 0.0031308) {
		return 12.92 * f;
	}
	return 1.055 * pow(f, 1.0 / 2.4) - 0.055;
}

vec3 FBGamma(vec3 color)
{
	return vec3(fbGamma1(color.x), fbGamma1(color.y), fbGamma1(color.z));
}

float invGamma1(float c)
{
	// Helpers.fxh:322-330 (InvsRGB)
	if (c <= 0.04045) {
		return c * (1.0 / 12.92);
	}
	return pow(c * (1.0 / 1.055) + (0.055 / 1.055), 2.4);
}

void fragment()
{
	// fs_display.sc:225-236 (vetro)
	vec4 glass;
	float roughness;
	if (w_h_height.w != 0.0) {
		glass = texture(displayGlass, UV);
		glass.rgb *= glassTint_Roughness.rgb;
		roughness = mix(glass.a, 1.0, glassTint_Roughness.w);
	} else {
		glass = vec4(glassTint_Roughness.rgb, 0.0);
		roughness = glassTint_Roughness.w;
	}

	// fs_display.sc:283-330 (ramo DMD)
	float unlitLum = 0.0;
	vec3 litLum = vec3(0.0, 0.0, 0.0);
	vec2 dmdSize = vRes_Alpha_time.xy;
	float diffuseStrength = vColor_Intensity.w;
	bool coloredDMD = displayProperties.x != 0.0;
	float sdfOffset = displayProperties.y;
	float dotThreshold = displayProperties.z;
	vec2 dmdUv = UV * dmdSize;
	ivec2 dotPos = ivec2(floor(dmdUv));
	vec2 dotRelativePos = fract(dmdUv) - vec2(0.5, 0.5);
	float thr = 0.15 * (abs(dFdx(dmdUv.x)) + abs(dFdx(dmdUv.y)));
	float minThr = 0.5 - thr;
	float maxThr = dotThreshold + thr;
	for (int y = -N_SAMPLES; y <= N_SAMPLES; y++) {
		for (int x = -N_SAMPLES; x <= N_SAMPLES; x++) {
			ivec2 dotUv = dotPos + ivec2(x, y);
			if (dotUv.x >= 0 && dotUv.y >= 0 && dotUv.x < int(dmdSize.x) && dotUv.y < int(dmdSize.y)) {
				// SDF 0.5 al bordo del punto, cresce dentro, cala linearmente fuori (fs_display.sc:317)
				float sdf = clamp(sdfOffset - length(dotRelativePos - vec2(float(x), float(y))) * (0.5 / (float(N_SAMPLES) + 0.5)), 0.0, 1.0);
				float sharp = smoothstep(minThr, maxThr, sdf);
				float diffuse = diffuseStrength * sdf * sdf;
				float light = mix(sharp, diffuse, roughness);
				unlitLum += light;
				vec4 tex = texelFetch(TEXTURE, dotUv, 0);
				if (coloredDMD) {
					// VUPIICS: il sampler hardware decodifica sRGB (fs_display.sc:313-317); qui si decodifica a mano
					vec3 rgb = vec3(invGamma1(tex.r), invGamma1(tex.g), invGamma1(tex.b));
					litLum += light * rgb;
				} else {
					litLum += light * vec3(tex.r); // tex.rrr
				}
			}
		}
	}

	// fs_display.sc:374-390 (miscela e vetro)
	vec3 lum = unlitLum * staticColor_Alpha.rgb + litLum * vColor_Intensity.rgb;
	if (w_h_height.w != 0.0) {
		lum = mix(lum, w_h_height.rgb, 0.5 * glass.a);
	}
	lum *= glass.rgb;

	// fs_display.sc:381-390 (spazio colore: 0 lineare, 1 Reinhard lineare, 2 Reinhard sRGB)
	float outputMode = staticColor_Alpha.w;
	vec3 outLum;
	if (outputMode == 0.0) {
		outLum = lum;
	} else if (outputMode == 1.0) {
		outLum = ReinhardToneMap(lum);
	} else {
		outLum = FBGamma(ReinhardToneMap(lum));
	}

	// fs_display.sc:393-410 (fusione additiva codificata nell'uscita)
	float addBlendMod = vRes_Alpha_time.z;
	if (addBlendMod > 0.0) {
		vec3 dst = texture(schermo, SCREEN_UV).rgb;
		COLOR = vec4(dst + outLum * (1.0 - addBlendMod * (1.0 - dst)), 1.0);
	} else if (addBlendMod < 0.0) {
		vec3 dst = texture(schermo, SCREEN_UV).rgb;
		COLOR = vec4(outLum + dst * (1.0 + addBlendMod), 1.0);
	} else {
		COLOR = vec4(outLum, 1.0);
	}
}
