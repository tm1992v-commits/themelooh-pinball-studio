// SPDX-License-Identifier: GPL-3.0-or-later
// G2b (18/12/2026): bagliore premoltiplicato con SRCBLEND = DST_ALPHA, DESTBLEND = ONE (Play2D.cpp 3004-3011, R21B).
// Godot non ha DST_ALPHA in CanvasItem: LIMITE DICHIARATO (vedi G2b_rapporto.md), l'alfa del bersaglio in VPX e' la
// forma del tavolo scritta da fondo.png (R21E, 4085-4087), quindi qui il bagliore si moltiplica per l'alfa di
// fondo.png nello stesso punto (VERTEX e' la posizione nel fotogramma cotto, in pixel; cotto = larghezza/altezza).
// COLOR.rgb = texel.rgb * vColor.rgb * vColor.a * fondo.a; COLOR.a = 1 cosi' blend_add (SRC_ALPHA, ONE) somma il solo rgb.
shader_type canvas_item;
render_mode blend_add;

uniform sampler2D fondo : filter_linear, repeat_disable;
uniform vec2 cotto = vec2(1.0, 1.0);

varying vec4 v_colore;
varying vec2 v_pos;

void vertex() {
	v_colore = COLOR;
	v_pos = VERTEX;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 uv = v_pos / cotto;
	float a_fondo = 0.0;
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		a_fondo = texture(fondo, uv).a;
	}
	COLOR = vec4(tex.rgb * v_colore.rgb * v_colore.a * a_fondo, 1.0);
}
