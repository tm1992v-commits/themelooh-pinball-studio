// SPDX-License-Identifier: GPL-3.0-or-later
// F1b (18/12/2026): FLASHER VIVO — la fusione di VUPIICS DrawFlashers (renderer/Play2D.cpp 3165-3320) e del colore
// dello sprite di fs_dmd.sc 139: L = texel.rgb * colore * alfa_piena (alfa_piena = Opacity * IntensityScale / 100,
// NON limitata a 1), alpha del texel = texel.a.
//   modo 0 (AB_NONE):   alpha normale    -> dst' = L * texel.a + dst * (1 - texel.a)   (COLOR = vec4(L, texel.a))
//   modo 1 (AB_ADD):    dst' = dst + dst * m * L + (1 - m) * L * texel.a   (m = clamp(ModulateVsAdd, 0.0001, 0.9999))
//   modo 2 (AB_ABSORB): dst' = L + dst * (1 - texel.a)
// La schermata (quella disegnata finora) si legge con hint_screen_texture; per i modi 1 e 2 il conto con dst si fa
// qui e l'uscita è opaca (COLOR.a = 1, fusione normale), quindi il risultato è identico alle passate di VUPIICS
// (due passate add per AB_ADD, premultiplied per AB_ABSORB). Un solo disegno invece di due.
shader_type canvas_item;

uniform sampler2D schermo : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 colore = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alfa_piena = 1.0;
uniform float m = 0.5;
uniform int modo = 0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 L = tex.rgb * colore.rgb * alfa_piena;
	if (modo == 1) {
		vec3 dst = texture(schermo, SCREEN_UV).rgb;
		// 18/12 Opus: c'è anche dst (prima mancava: il tavolo sotto diventava nero)
		COLOR = vec4(dst + dst * m * L + (1.0 - m) * L * tex.a, 1.0);
	} else if (modo == 2) {
		vec3 dst = texture(schermo, SCREEN_UV).rgb;
		COLOR = vec4(L + dst * (1.0 - tex.a), 1.0);
	} else {
		COLOR = vec4(L, tex.a);
	}
}
