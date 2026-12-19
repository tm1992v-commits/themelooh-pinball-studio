// SPDX-License-Identifier: GPL-3.0-or-later
// G8 (19/12/2026): flasher vivo AB_ABSORB di VUPIICS Play2D.cpp:3258-3260, 3302-3303
// (ONE / INVSRC_ALPHA): dst' = L + dst * (1 - tex.a), con L = texel.rgb * colore * alfa_piena.
// In Godot blend_premul_alpha e' ONE / ONE_MINUS_SRC_ALPHA con COLOR.a = tex.a: la stessa formula, senza leggere lo
// schermo.
shader_type canvas_item;
render_mode blend_premul_alpha;

uniform vec4 colore = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alfa_piena = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * colore.rgb * alfa_piena, tex.a);
}
