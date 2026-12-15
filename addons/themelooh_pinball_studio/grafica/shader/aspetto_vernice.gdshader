// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D v0.31 – ASPETTO della vernice (dal modo «Sprite spruzzi» di Color Domination, codice di Carmelo).
// Lo strato dei timbri ha colori pieni; qui si aggiungono ombra (spessore), contorno nero (bordo esterno e confine
// tra due colori) e un leggero rilievo sul bordo. Si calcola UNA volta per cambiamento (strato cotto), non a ogni
// fotogramma.
shader_type canvas_item;

uniform vec2 light_from = vec2(-0.55, -0.85);
uniform float relief = 0.6;
uniform vec2 shadow_px = vec2(3.0, 4.5);
uniform float edge_px = 2.0;
uniform float outline_px = 2.5;
uniform vec4 outline_color : source_color = vec4(0.02, 0.02, 0.04, 1.0);
uniform float opacita = 0.92;
// v0.31 (Carmelo: «la vernice non deve coprire i bumper»): MASCHERA delle zone dove la vernice può stare (bianco =
// sì). Fuori dalla maschera la vernice non si vede e il contorno nero corre lungo il bordo della zona.
uniform sampler2D maschera : filter_linear;
uniform bool usa_maschera = false;

vec4 campione(sampler2D tex, vec2 uv) {
	vec4 c = texture(tex, uv);
	if (usa_maschera) {
		c.a *= step(0.5, texture(maschera, uv).r);
	}
	return c;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = campione(TEXTURE, UV);
	float body = c.a;
	float shadow = campione(TEXTURE, UV - px * shadow_px).a * (1.0 - body);
	if (body < 0.003 && shadow < 0.003) {
		discard;
	}
	float e = edge_px;
	float a_r = campione(TEXTURE, UV + vec2(px.x * e, 0.0)).a;
	float a_l = campione(TEXTURE, UV - vec2(px.x * e, 0.0)).a;
	float a_d = campione(TEXTURE, UV + vec2(0.0, px.y * e)).a;
	float a_u = campione(TEXTURE, UV - vec2(0.0, px.y * e)).a;
	float rim = body * (1.0 - (a_r + a_l + a_d + a_u) * 0.25);
	vec2 n = -vec2(a_r - a_l, a_d - a_u);
	float shade = clamp(dot(n, normalize(light_from)), -1.0, 1.0);
	vec3 col = c.rgb;
	vec3 lit = col * (1.0 + shade * 0.35 * relief * rim);
	lit += vec3(max(shade, 0.0) * rim * 0.25 * relief);
	if (outline_px > 0.0 && body > 0.5) {
		float line = 0.0;
		for (int k = 0; k < 16; k++) {
			float ang = float(k) * 0.3927;
			vec2 dir = vec2(cos(ang), sin(ang));
			vec4 far_s = campione(TEXTURE, UV + dir * px * outline_px);
			if (far_s.a < 0.5) {
				line = 1.0;
				break;
			}
			vec4 near_s = campione(TEXTURE, UV + dir * px * outline_px * 0.5);
			if (near_s.a > 0.5 && distance(near_s.rgb / near_s.a, col) > 0.2) {
				line = 1.0;
				break;
			}
		}
		lit = mix(lit, outline_color.rgb, line * outline_color.a);
	}
	float out_a = body + 0.38 * shadow;
	vec3 out_rgb = lit * body / max(out_a, 0.001);
	COLOR = vec4(out_rgb, out_a * opacita);
}
