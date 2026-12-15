// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D v0.31 – TIMBRI della vernice (dal modo «Sprite spruzzi» di Color Domination, codice di Carmelo).
// Il timbro nuovo SOSTITUISCE quello sotto (niente fusione): i colori delle squadre non si mescolano mai.
// Pixel dello spruzzo mezzi trasparenti scartati (bordo netto). Colore con alfa 0 = cancella.
shader_type canvas_item;
render_mode blend_disabled;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	if (a < 0.5) {
		discard;
	}
	COLOR = vec4(COLOR.rgb, COLOR.a > 0.5 ? 1.0 : 0.0);
}
