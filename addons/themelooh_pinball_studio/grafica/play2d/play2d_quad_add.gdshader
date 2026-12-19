// SPDX-License-Identifier: GPL-3.0-or-later
// G2b (18/12/2026): sprite di Play2D con fusione additiva SRC_ALPHA / ONE (Godot blend_add = SRC_ALPHA, ONE), come
// fs_dmd.sc (sprite, TEX): COLOR.rgb = texel.rgb * vColor.rgb * vColor.a, COLOR.a = texel.a.
// Il C++ la usa per le luci (DrawLightsPass 2829-2830, 3054-3056), per il bagliore non premoltiplicato (3013-3014)
// e per l'alone dei flasher cotti (DrawBakedSprite 3159-3160 con DESTBLEND = ONE).
shader_type canvas_item;
render_mode blend_add;

varying vec4 v_colore;

void vertex() {
	v_colore = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * v_colore.rgb * v_colore.a, tex.a);
}
