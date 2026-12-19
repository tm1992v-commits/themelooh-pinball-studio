// SPDX-License-Identifier: GPL-3.0-or-later
// G2b (18/12/2026): sprite di Play2D con fusione normale SRC_ALPHA / INVSRC_ALPHA, come fs_dmd.sc (sprite, TEX):
//   COLOR.rgb = texel.rgb * vColor.rgb * vColor.a;  COLOR.a = texel.a
// Il colore del vertice e' il vColor_Intensity del C++: l'alfa scala SOLO l'rgb, l'alfa del texel resta quello.
// (In Play2D.cpp DrawQuad/DrawFrame/DrawMoved* passano vColor_Intensity = (1,1,1,1); DrawBakedSprite passa (1,1,1,alpha).)
shader_type canvas_item;

varying vec4 v_colore;

void vertex() {
	v_colore = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * v_colore.rgb * v_colore.a, tex.a);
}
