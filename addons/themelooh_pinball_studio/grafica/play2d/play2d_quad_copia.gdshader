// SPDX-License-Identifier: GPL-3.0-or-later
// G2b (18/12/2026): copia piena del fondo (Play2D.cpp 4087, R21E: DrawQuad con copiaPiena = ALPHABLENDENABLE falso,
// COLORWRITEENABLE RGBMASK_RGBA): il colore e l'alfa dell'immagine sostituiscono il bersaglio senza fusione.
// Come fs_dmd.sc (sprite, TEX) con vColor = (1,1,1,1).
shader_type canvas_item;
render_mode blend_disabled;

// Stati del fondo (stati_fondo.gd): spenti se la cottura non ha stati.json.
uniform bool a_stati = false;
uniform sampler2D stato_a : filter_linear, repeat_disable;
uniform sampler2D stato_b : filter_linear, repeat_disable;
uniform float peso = 1.0;

varying vec4 v_colore;

void vertex() {
	v_colore = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (a_stati) {
		tex = mix(texture(stato_a, UV), texture(stato_b, UV), smoothstep(0.0, 1.0, peso));
	}
	COLOR = vec4(tex.rgb * v_colore.rgb * v_colore.a, tex.a);
}
