// SPDX-License-Identifier: GPL-3.0-or-later
// G8 (19/12/2026): flasher vivo con fusione normale, AB_NONE di VUPIICS Play2D.cpp:3310
// (SRCBLEND = SRC_ALPHA, DESTBLEND = INVSRC_ALPHA) e fs_dmd.sc:139: rgb = texel * colore * alfa_piena,
// alfa = texel.a. Nessuna lettura dello schermo: la fusione normale di Godot (SRC_ALPHA / INVSRC_ALPHA) fa il resto.
shader_type canvas_item;
render_mode blend_mix;

uniform vec4 colore = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alfa_piena = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * colore.rgb * alfa_piena, tex.a);
}
