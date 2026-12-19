// SPDX-License-Identifier: GPL-3.0-or-later
// G2b (18/12/2026): copia piena del fondo (Play2D.cpp 4087, R21E: DrawQuad con copiaPiena = ALPHABLENDENABLE falso,
// COLORWRITEENABLE RGBMASK_RGBA): il colore e l'alfa dell'immagine sostituiscono il bersaglio senza fusione.
// Come fs_dmd.sc (sprite, TEX) con vColor = (1,1,1,1).
shader_type canvas_item;
render_mode blend_disabled;

varying vec4 v_colore;

void vertex() {
	v_colore = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * v_colore.rgb * v_colore.a, tex.a);
}
