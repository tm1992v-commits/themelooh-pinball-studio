// SPDX-License-Identifier: GPL-3.0-or-later
// Tabellone a puntini: ogni pixel legge il livello del suo puntino dal texel del tabellone (TEXTURE),
// prende il colore dalla tavolozza 256x1 e disegna il puntino con la forma misurata.
// Quando il puntino e' piccolo il raggio cresce (profilo letto a r/g, tagliato ai bordi della casella)
// per non perdere luce; la copertura del pixel e' la media di 4 punti dentro il pixel e sotto i 4
// pixel per puntino il pixel passa gradualmente al colore medio della casella.

shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

uniform vec2 punti = vec2(1.0, 1.0);
uniform sampler2D tavolozza : filter_linear, repeat_disable;
uniform bool colori = false;
uniform vec4 tinta : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float forza = 1.0;
uniform float fusione = 0.0;
uniform float scala = 1.2;

// Tabelle misurate, colonne = pixel per puntino: 2, 3, 4, 5, 6, 8, 16, 32.
// Guadagno del raggio: il profilo si legge a r/g (fuori tabella vale la colonna estrema).
const float GUAD_ROSSO[8] = float[8](2.61, 2.07, 1.68, 1.41, 1.30, 1.30, 1.09, 1.0);
const float GUAD_GB[8] = float[8](1.86, 1.65, 1.47, 1.30, 1.25, 1.23, 1.04, 1.0);
const float GUAD_SPENTO[8] = float[8](1.68, 1.42, 1.30, 1.20, 1.16, 1.11, 1.03, 1.0);
const float GUAD_COL255[8] = float[8](2.61, 1.85, 1.57, 1.32, 1.22, 1.22, 1.02, 1.0);
const float GUAD_COL128[8] = float[8](2.05, 1.62, 1.43, 1.25, 1.21, 1.18, 1.03, 1.0);
const float GUAD_COL51[8] = float[8](1.69, 1.48, 1.33, 1.18, 1.15, 1.12, 1.02, 1.0);

// Copertura media della casella a una tinta (colonne = pixel per puntino: 0.5, 1, 2, 3, 4),
// serve sotto i 4 pixel per puntino dove il pixel prende il colore medio della casella (misurata a scala 1).
const float MEDIA_ROSSO[5] = float[5](1.0, 1.0, 1.0, 0.95, 0.75);
const float MEDIA_GB[5] = float[5](1.07, 0.895, 0.68, 0.55, 0.44);
const float MEDIA_SPENTO[5] = float[5](1.095, 0.84, 0.50, 0.36, 0.30);

// A colori: luminosita' (0-255) del colore medio della casella, per componente.
// Righe = livello della componente: 0, 5, 13, 26, 51, 90, 128, 191, 255.
// Colonne = pixel per puntino: 0.5, 1, 2, 3, 4. La riga 0 vale anche per il puntino tutto spento.
const float MEDIA_C0[5] = float[5](69.0, 53.0, 32.0, 22.0, 19.0);
const float MEDIA_C5[5] = float[5](89.0, 69.0, 44.0, 32.0, 26.0);
const float MEDIA_C13[5] = float[5](112.0, 89.0, 58.0, 43.0, 35.0);
const float MEDIA_C26[5] = float[5](149.0, 121.0, 82.0, 61.0, 50.0);
const float MEDIA_C51[5] = float[5](212.0, 178.0, 128.0, 99.0, 79.0);
const float MEDIA_C90[5] = float[5](255.0, 250.0, 190.0, 146.0, 120.0);
const float MEDIA_C128[5] = float[5](255.0, 255.0, 240.0, 184.0, 142.0);
const float MEDIA_C191[5] = float[5](255.0, 255.0, 255.0, 212.0, 169.0);
const float MEDIA_C255[5] = float[5](255.0, 255.0, 255.0, 234.0, 191.0);

// Interpolazione lineare fra le colonne 2,3,4,5,6,8,16,32 pixel per puntino.
float interp8(float ppd, float g2, float g3, float g4, float g5, float g6, float g8, float g16, float g32) {
	float v = g2;
	v = mix(v, g3, clamp(ppd - 2.0, 0.0, 1.0));
	v = mix(v, g4, clamp(ppd - 3.0, 0.0, 1.0));
	v = mix(v, g5, clamp(ppd - 4.0, 0.0, 1.0));
	v = mix(v, g6, clamp(ppd - 5.0, 0.0, 1.0));
	v = mix(v, g8, clamp((ppd - 6.0) / 2.0, 0.0, 1.0));
	v = mix(v, g16, clamp((ppd - 8.0) / 8.0, 0.0, 1.0));
	v = mix(v, g32, clamp((ppd - 16.0) / 16.0, 0.0, 1.0));
	return v;
}

// Interpolazione lineare fra le colonne 0.5, 1, 2, 3, 4 pixel per puntino.
float interp5(float ppd, float m05, float m1, float m2, float m3, float m4) {
	float v = m05;
	v = mix(v, m1, clamp((ppd - 0.5) / 0.5, 0.0, 1.0));
	v = mix(v, m2, clamp(ppd - 1.0, 0.0, 1.0));
	v = mix(v, m3, clamp(ppd - 2.0, 0.0, 1.0));
	v = mix(v, m4, clamp(ppd - 3.0, 0.0, 1.0));
	return v;
}

float d_media(float ppd) {
	return interp5(ppd, 34.0, 27.0, 16.0, 11.0, 9.0);
}

float guad_rosso(float ppd) {
	return interp8(ppd, GUAD_ROSSO[0], GUAD_ROSSO[1], GUAD_ROSSO[2], GUAD_ROSSO[3], GUAD_ROSSO[4], GUAD_ROSSO[5], GUAD_ROSSO[6], GUAD_ROSSO[7]);
}

float guad_gb(float ppd) {
	return interp8(ppd, GUAD_GB[0], GUAD_GB[1], GUAD_GB[2], GUAD_GB[3], GUAD_GB[4], GUAD_GB[5], GUAD_GB[6], GUAD_GB[7]);
}

float guad_spento(float ppd) {
	return interp8(ppd, GUAD_SPENTO[0], GUAD_SPENTO[1], GUAD_SPENTO[2], GUAD_SPENTO[3], GUAD_SPENTO[4], GUAD_SPENTO[5], GUAD_SPENTO[6], GUAD_SPENTO[7]);
}

float guad_col255(float ppd) {
	return interp8(ppd, GUAD_COL255[0], GUAD_COL255[1], GUAD_COL255[2], GUAD_COL255[3], GUAD_COL255[4], GUAD_COL255[5], GUAD_COL255[6], GUAD_COL255[7]);
}

float guad_col128(float ppd) {
	return interp8(ppd, GUAD_COL128[0], GUAD_COL128[1], GUAD_COL128[2], GUAD_COL128[3], GUAD_COL128[4], GUAD_COL128[5], GUAD_COL128[6], GUAD_COL128[7]);
}

float guad_col51(float ppd) {
	return interp8(ppd, GUAD_COL51[0], GUAD_COL51[1], GUAD_COL51[2], GUAD_COL51[3], GUAD_COL51[4], GUAD_COL51[5], GUAD_COL51[6], GUAD_COL51[7]);
}

float media_rosso(float ppd) {
	return interp5(ppd, MEDIA_ROSSO[0], MEDIA_ROSSO[1], MEDIA_ROSSO[2], MEDIA_ROSSO[3], MEDIA_ROSSO[4]);
}

float media_gb(float ppd) {
	return interp5(ppd, MEDIA_GB[0], MEDIA_GB[1], MEDIA_GB[2], MEDIA_GB[3], MEDIA_GB[4]);
}

float media_spento(float ppd) {
	return interp5(ppd, MEDIA_SPENTO[0], MEDIA_SPENTO[1], MEDIA_SPENTO[2], MEDIA_SPENTO[3], MEDIA_SPENTO[4]);
}

// Guadagno di una componente a colori: interpolazione lineare fra 51, 128 e 255 (sotto 51 vale 51).
// Si calcolano solo i due profili che servono: livello <= 128 usa 51 e 128, sopra usa 128 e 255.
float guad_colore(float ppd, float livello) {
	float lv = clamp(livello, 51.0, 255.0);
	if (lv <= 128.0) {
		return mix(guad_col51(ppd), guad_col128(ppd), clamp((lv - 51.0) / 77.0, 0.0, 1.0));
	}
	return mix(guad_col128(ppd), guad_col255(ppd), clamp((lv - 128.0) / 127.0, 0.0, 1.0));
}

// A colori: luminosita' (0-255) del colore medio della casella, per componente.
// Interpolazione lineare in colonna (pixel per puntino) e in riga (livello della componente).
float media_colore(float ppd, float livello) {
	// Si calcolano solo le due righe fra cui cade il livello, con lo stesso peso;
	// fuori tabella vale la riga estrema.
	if (livello <= 0.0) {
		return interp5(ppd, MEDIA_C0[0], MEDIA_C0[1], MEDIA_C0[2], MEDIA_C0[3], MEDIA_C0[4]);
	}
	if (livello >= 255.0) {
		return interp5(ppd, MEDIA_C255[0], MEDIA_C255[1], MEDIA_C255[2], MEDIA_C255[3], MEDIA_C255[4]);
	}
	if (livello < 5.0) {
		float a = interp5(ppd, MEDIA_C0[0], MEDIA_C0[1], MEDIA_C0[2], MEDIA_C0[3], MEDIA_C0[4]);
		float b = interp5(ppd, MEDIA_C5[0], MEDIA_C5[1], MEDIA_C5[2], MEDIA_C5[3], MEDIA_C5[4]);
		return mix(a, b, clamp(livello / 5.0, 0.0, 1.0));
	}
	if (livello < 13.0) {
		float a = interp5(ppd, MEDIA_C5[0], MEDIA_C5[1], MEDIA_C5[2], MEDIA_C5[3], MEDIA_C5[4]);
		float b = interp5(ppd, MEDIA_C13[0], MEDIA_C13[1], MEDIA_C13[2], MEDIA_C13[3], MEDIA_C13[4]);
		return mix(a, b, clamp((livello - 5.0) / 8.0, 0.0, 1.0));
	}
	if (livello < 26.0) {
		float a = interp5(ppd, MEDIA_C13[0], MEDIA_C13[1], MEDIA_C13[2], MEDIA_C13[3], MEDIA_C13[4]);
		float b = interp5(ppd, MEDIA_C26[0], MEDIA_C26[1], MEDIA_C26[2], MEDIA_C26[3], MEDIA_C26[4]);
		return mix(a, b, clamp((livello - 13.0) / 13.0, 0.0, 1.0));
	}
	if (livello < 51.0) {
		float a = interp5(ppd, MEDIA_C26[0], MEDIA_C26[1], MEDIA_C26[2], MEDIA_C26[3], MEDIA_C26[4]);
		float b = interp5(ppd, MEDIA_C51[0], MEDIA_C51[1], MEDIA_C51[2], MEDIA_C51[3], MEDIA_C51[4]);
		return mix(a, b, clamp((livello - 26.0) / 25.0, 0.0, 1.0));
	}
	if (livello < 90.0) {
		float a = interp5(ppd, MEDIA_C51[0], MEDIA_C51[1], MEDIA_C51[2], MEDIA_C51[3], MEDIA_C51[4]);
		float b = interp5(ppd, MEDIA_C90[0], MEDIA_C90[1], MEDIA_C90[2], MEDIA_C90[3], MEDIA_C90[4]);
		return mix(a, b, clamp((livello - 51.0) / 39.0, 0.0, 1.0));
	}
	if (livello < 128.0) {
		float a = interp5(ppd, MEDIA_C90[0], MEDIA_C90[1], MEDIA_C90[2], MEDIA_C90[3], MEDIA_C90[4]);
		float b = interp5(ppd, MEDIA_C128[0], MEDIA_C128[1], MEDIA_C128[2], MEDIA_C128[3], MEDIA_C128[4]);
		return mix(a, b, clamp((livello - 90.0) / 38.0, 0.0, 1.0));
	}
	if (livello < 191.0) {
		float a = interp5(ppd, MEDIA_C128[0], MEDIA_C128[1], MEDIA_C128[2], MEDIA_C128[3], MEDIA_C128[4]);
		float b = interp5(ppd, MEDIA_C191[0], MEDIA_C191[1], MEDIA_C191[2], MEDIA_C191[3], MEDIA_C191[4]);
		return mix(a, b, clamp((livello - 128.0) / 63.0, 0.0, 1.0));
	}
	float a = interp5(ppd, MEDIA_C191[0], MEDIA_C191[1], MEDIA_C191[2], MEDIA_C191[3], MEDIA_C191[4]);
	float b = interp5(ppd, MEDIA_C255[0], MEDIA_C255[1], MEDIA_C255[2], MEDIA_C255[3], MEDIA_C255[4]);
	return mix(a, b, clamp((livello - 191.0) / 64.0, 0.0, 1.0));
}

// A colori: luminosita' (0-255) al centro del puntino acceso per componente.
// Lineare a tratti sul livello: 0 -> 40, 5 -> 82, 13 -> 103, 26 -> 138, 51 -> 199, 90 -> 255, oltre 255.
float centro_colore(float livello) {
	float v = 40.0;
	v = mix(v, 82.0, clamp(livello / 5.0, 0.0, 1.0));
	v = mix(v, 103.0, clamp((livello - 5.0) / 8.0, 0.0, 1.0));
	v = mix(v, 138.0, clamp((livello - 13.0) / 13.0, 0.0, 1.0));
	v = mix(v, 199.0, clamp((livello - 26.0) / 25.0, 0.0, 1.0));
	v = mix(v, 255.0, clamp((livello - 51.0) / 39.0, 0.0, 1.0));
	return v;
}

// A una tinta: colore al centro (0-255), lineare a tratti sul livello 0-31.
vec3 centro_tinta(float livello) {
	float lv = clamp(livello, 0.0, 31.0);
	vec3 c = vec3(63.0, 63.0, 63.0);
	c = mix(c, vec3(105.0, 66.0, 64.0), clamp(lv / 1.0, 0.0, 1.0));
	c = mix(c, vec3(132.0, 69.0, 65.0), clamp((lv - 1.0) / 1.0, 0.0, 1.0));
	c = mix(c, vec3(153.0, 72.0, 66.0), clamp((lv - 2.0) / 1.0, 0.0, 1.0));
	c = mix(c, vec3(170.0, 76.0, 67.0), clamp((lv - 3.0) / 1.0, 0.0, 1.0));
	c = mix(c, vec3(198.0, 83.0, 68.0), clamp((lv - 4.0) / 2.0, 0.0, 1.0));
	c = mix(c, vec3(220.0, 90.0, 70.0), clamp((lv - 6.0) / 2.0, 0.0, 1.0));
	c = mix(c, vec3(255.0, 104.0, 76.0), clamp((lv - 8.0) / 8.0, 0.0, 1.0));
	c = mix(c, vec3(255.0, 125.0, 83.0), clamp((lv - 16.0) / 15.0, 0.0, 1.0));
	return c;
}

// A una tinta: peso del passaggio spento-acceso (forma e copertura media).
// Lineare a tratti: 0 -> 0, 1 -> 0.09, 4 -> 0.15, 8 -> 0.18, 16 -> 0.33,
// 31 -> 0.65, 63 -> 0.9, 127 -> 1.
float peso_una_tinta(float livello) {
	float v = 0.0;
	v = mix(v, 0.09, clamp(livello / 1.0, 0.0, 1.0));
	v = mix(v, 0.15, clamp((livello - 1.0) / 3.0, 0.0, 1.0));
	v = mix(v, 0.18, clamp((livello - 4.0) / 4.0, 0.0, 1.0));
	v = mix(v, 0.33, clamp((livello - 8.0) / 8.0, 0.0, 1.0));
	v = mix(v, 0.65, clamp((livello - 16.0) / 15.0, 0.0, 1.0));
	v = mix(v, 0.9, clamp((livello - 31.0) / 32.0, 0.0, 1.0));
	v = mix(v, 1.0, clamp((livello - 63.0) / 64.0, 0.0, 1.0));
	return v;
}

// A colori: quanto togliere (sbiancatura) per componente. v = colore del puntino 0-255, mx = massima.
vec3 sbianca_c(vec3 v, float mx, bool acceso) {
	vec3 c;
	c.r = v.r > 0.0 ? 1.45 * min(1.0, 1.2 * (mx - v.r) / mx) : (acceso ? 1.0 : 0.0);
	c.g = v.g > 0.0 ? 1.45 * min(1.0, 1.2 * (mx - v.g) / mx) : (acceso ? 1.0 : 0.0);
	c.b = v.b > 0.0 ? 1.45 * min(1.0, 1.2 * (mx - v.b) / mx) : (acceso ? 1.0 : 0.0);
	return c;
}

// Profili a una tinta, interpolazione lineare fra i punti misurati (per r in parti di casella).
// Verde/blu di un puntino acceso a livello 255.
float forma_gb(float r) {
	float v = 1.0;
	v = mix(v, 0.88, clamp((r - 0.125) / 0.0625, 0.0, 1.0));
	v = mix(v, 0.61, clamp((r - 0.1875) / 0.0625, 0.0, 1.0));
	v = mix(v, 0.0, clamp((r - 0.25) / 0.0625, 0.0, 1.0));
	return v;
}

// Il rosso cala dopo gli altri canali (bordo rosso).
float forma_rosso(float r) {
	float v = 1.0;
	v = mix(v, 0.0, clamp((r - 0.27) / 0.0425, 0.0, 1.0));
	return v;
}

// Forma del puntino spento.
float forma_spenta(float r) {
	float v = 1.0;
	v = mix(v, 0.81, clamp((r - 0.125) / 0.0625, 0.0, 1.0));
	v = mix(v, 0.41, clamp((r - 0.1875) / 0.0625, 0.0, 1.0));
	v = mix(v, 0.0, clamp((r - 0.25) / 0.0625, 0.0, 1.0));
	return v;
}

// Forma di una componente a colori: la larghezza cresce col livello; interpolazione lineare
// fra i profili misurati a 51, 128 e 255 (sotto 51 vale quello di 51).
float forma_colore(float r, float livello) {
	float lv = clamp(livello, 51.0, 255.0);
	// Si calcolano solo i due profili che servono: <= 128 usa 51 e 128, sopra usa 128 e 255.
	if (lv <= 128.0) {
		float p51 = 1.0;
		p51 = mix(p51, 0.95, clamp((r - 0.14) / 0.03, 0.0, 1.0));
		p51 = mix(p51, 0.87, clamp((r - 0.17) / 0.03, 0.0, 1.0));
		p51 = mix(p51, 0.74, clamp((r - 0.20) / 0.035, 0.0, 1.0));
		p51 = mix(p51, 0.56, clamp((r - 0.235) / 0.035, 0.0, 1.0));
		p51 = mix(p51, 0.29, clamp((r - 0.27) / 0.03, 0.0, 1.0));
		p51 = mix(p51, 0.0, clamp((r - 0.30) / 0.03, 0.0, 1.0));
		float p128 = 1.0;
		p128 = mix(p128, 0.84, clamp((r - 0.235) / 0.035, 0.0, 1.0));
		p128 = mix(p128, 0.5, clamp((r - 0.27) / 0.03, 0.0, 1.0));
		p128 = mix(p128, 0.0, clamp((r - 0.30) / 0.03, 0.0, 1.0));
		return mix(p51, p128, clamp((lv - 51.0) / 77.0, 0.0, 1.0));
	}
	float p128 = 1.0;
	p128 = mix(p128, 0.84, clamp((r - 0.235) / 0.035, 0.0, 1.0));
	p128 = mix(p128, 0.5, clamp((r - 0.27) / 0.03, 0.0, 1.0));
	p128 = mix(p128, 0.0, clamp((r - 0.30) / 0.03, 0.0, 1.0));
	float p255 = 1.0;
	p255 = mix(p255, 0.87, clamp((r - 0.27) / 0.03, 0.0, 1.0));
	p255 = mix(p255, 0.0, clamp((r - 0.30) / 0.03, 0.0, 1.0));
	return mix(p128, p255, clamp((lv - 128.0) / 127.0, 0.0, 1.0));
}

// Quattro punti a un quarto di pixel dal centro del pixel, limitati alla casella; r = |punto| / scala.
vec4 raggi_pixel(vec2 dentro, float px_casella, float inv_sc) {
	vec2 o = vec2(px_casella * 0.25);
	vec2 lo = vec2(-0.5);
	vec2 hi = vec2(0.5);
	vec2 p0 = clamp(dentro + vec2(-o.x, -o.y), lo, hi);
	vec2 p1 = clamp(dentro + vec2(-o.x, o.y), lo, hi);
	vec2 p2 = clamp(dentro + vec2(o.x, -o.y), lo, hi);
	vec2 p3 = clamp(dentro + vec2(o.x, o.y), lo, hi);
	return vec4(length(p0), length(p1), length(p2), length(p3)) * inv_sc;
}

float cov_gb(vec4 rr, float g) {
	vec4 q = rr / max(g, 0.001);
	// Oltre 0.3125 la forma vale 0 in tutti e quattro i punti: copertura 0 senza valutarla.
	if (min(min(q.x, q.y), min(q.z, q.w)) > 0.3125) {
		return 0.0;
	}
	return (forma_gb(q.x) + forma_gb(q.y) + forma_gb(q.z) + forma_gb(q.w)) * 0.25;
}

float cov_rosso(vec4 rr, float g) {
	vec4 q = rr / max(g, 0.001);
	// Oltre 0.3125 la forma vale 0 in tutti e quattro i punti: copertura 0 senza valutarla.
	if (min(min(q.x, q.y), min(q.z, q.w)) > 0.3125) {
		return 0.0;
	}
	return (forma_rosso(q.x) + forma_rosso(q.y) + forma_rosso(q.z) + forma_rosso(q.w)) * 0.25;
}

float cov_spenta(vec4 rr, float g) {
	vec4 q = rr / max(g, 0.001);
	// Oltre 0.3125 la forma vale 0 in tutti e quattro i punti: copertura 0 senza valutarla.
	if (min(min(q.x, q.y), min(q.z, q.w)) > 0.3125) {
		return 0.0;
	}
	return (forma_spenta(q.x) + forma_spenta(q.y) + forma_spenta(q.z) + forma_spenta(q.w)) * 0.25;
}

float cov_colore(vec4 rr, float g, float livello) {
	vec4 q = rr / max(g, 0.001);
	// Oltre 0.33 la forma vale 0 in tutti e quattro i punti: copertura 0 senza valutarla.
	if (min(min(q.x, q.y), min(q.z, q.w)) > 0.33) {
		return 0.0;
	}
	return (forma_colore(q.x, livello) + forma_colore(q.y, livello) + forma_colore(q.z, livello) + forma_colore(q.w, livello)) * 0.25;
}

vec4 leggi_tavolozza(int n) {
	return texelFetch(tavolozza, ivec2(clamp(n, 0, 255), 0), 0);
}

void fragment() {
	vec2 pos = UV * punti;
	vec2 cella = clamp(floor(pos), vec2(0.0), max(punti - 1.0, vec2(0.0)));
	float px_casella = max(fwidth(pos.x), fwidth(pos.y));
	float ppd = 1.0 / max(px_casella, 1e-6);
	float sc = max(scala, 0.001);
	vec2 dentro = pos - cella - 0.5;
	vec4 rr = raggi_pixel(dentro, px_casella, 1.0 / sc);

	vec4 lv = texelFetch(TEXTURE, ivec2(cella), 0);

	float f = clamp(forza, 0.0, 4.0);
	float rid = min(f, 1.0);
	float w = 0.0;
	float wtinta = 0.0;
	bool acceso = false;
	vec3 col = vec3(0.0);
	vec3 v = vec3(0.0);
	float mx = 0.0;
	vec3 c_sb = vec3(0.0);
	float lum = 0.0;

	if (!colori) {
		int livello = clamp(int(round(lv.r * 255.0)), 0, 255);
		int eff = clamp(int(floor(float(livello) * rid + 0.5)), 0, 255);
		float lvf = float(eff);
		vec3 c255 = eff < 31 ? centro_tinta(lvf) : leggi_tavolozza(eff).rgb * 255.0;
		if (f > 1.0) {
			c255 = min(c255 * f, vec3(255.0));
		}
		col = c255 / 255.0;
		w = peso_una_tinta(lvf);
		wtinta = eff >= 1 ? 1.0 : 0.0;
	} else {
		v = lv.rgb * 255.0 * rid;
		mx = max(v.r, max(v.g, v.b));
		acceso = mx > 0.5;
		// Luminosita' al centro per componente (dalla tabella a tratti); puntino spento: 63.
		vec3 col255 = acceso
			? vec3(centro_colore(v.r), centro_colore(v.g), centro_colore(v.b))
			: vec3(63.0);
		lum = min(1.0, 0.8 * (v.r / 255.0) + (v.g / 255.0) + 0.18 * (v.b / 255.0));
		c_sb = acceso ? sbianca_c(v, mx, true) : vec3(0.0);
		col255 = max(col255 - vec3(25.0 * lum) * c_sb, vec3(0.0));
		if (f > 1.0) {
			col255 = min(col255 * f, vec3(255.0));
		}
		col = col255 / 255.0;
		w = acceso ? 1.0 : 0.0;
		wtinta = w;
	}

	// La tinta moltiplica solo i puntini accesi.
	col *= mix(vec3(1.0), tinta.rgb, wtinta);

	// Sotto i 4 pixel per puntino il pixel passa gradualmente al colore medio della casella.
	float s2 = sc * sc;
	float t_medio = clamp((4.0 - ppd) / 2.0, 0.0, 1.0);

	// Puntino pieno: guadagni, coperture e forme servono solo se t_medio < 1.0.
	vec3 rgb_pieno = vec3(0.0);
	if (t_medio < 1.0) {
		vec3 cov;
		if (!colori) {
			// A una tinta: cop_rosso/cop_gb solo con w > 0, cop_spenta solo con w < 1.
			if (w > 0.0) {
				float cop_gb = cov_gb(rr, guad_gb(ppd));
				float cop_rosso = cov_rosso(rr, guad_rosso(ppd));
				if (w < 1.0) {
					float cop_spenta = cov_spenta(rr, guad_spento(ppd));
					cov = vec3(mix(cop_spenta, cop_rosso, w), mix(cop_spenta, cop_gb, w), mix(cop_spenta, cop_gb, w));
				} else {
					cov = vec3(cop_rosso, cop_gb, cop_gb);
				}
			} else {
				cov = vec3(cov_spenta(rr, guad_spento(ppd)));
			}
		} else if (acceso) {
			cov = vec3(
				cov_colore(rr, guad_colore(ppd, v.r), v.r),
				cov_colore(rr, guad_colore(ppd, v.g), v.g),
				cov_colore(rr, guad_colore(ppd, v.b), v.b));
		} else {
			// A colori con puntino spento: serve solo la copertura del puntino spento.
			cov = vec3(cov_spenta(rr, guad_spento(ppd)));
		}
		rgb_pieno = col * cov;
	}

	// Colore medio della casella: serve solo se t_medio > 0.0.
	vec3 rgb_medio = vec3(0.0);
	if (t_medio > 0.0) {
		if (!colori) {
			vec3 cov_media = vec3(
				mix(media_spento(ppd), media_rosso(ppd), w),
				mix(media_spento(ppd), media_gb(ppd), w),
				mix(media_spento(ppd), media_gb(ppd), w)) * s2;
			rgb_medio = col * cov_media;
		} else {
			// A colori il colore medio della casella si legge direttamente dalla tabella (0-255).
			// La riga 0 vale anche per il puntino tutto spento.
			vec3 m = acceso
				? vec3(media_colore(ppd, v.r), media_colore(ppd, v.g), media_colore(ppd, v.b))
				: vec3(media_colore(ppd, 0.0));
			m = max(m - vec3(d_media(ppd) * lum) * c_sb, vec3(0.0));
			if (f > 1.0) {
				m = min(m * f, vec3(255.0));
			}
			rgb_medio = m / 255.0 * mix(vec3(1.0), tinta.rgb, w);
		}
	}

	vec3 rgb;
	if (t_medio <= 0.0) {
		rgb = clamp(rgb_pieno, vec3(0.0), vec3(1.0));
	} else if (t_medio >= 1.0) {
		rgb = clamp(rgb_medio, vec3(0.0), vec3(1.0));
	} else {
		rgb = clamp(mix(rgb_pieno, rgb_medio, t_medio), vec3(0.0), vec3(1.0));
	}
	if (fusione >= 0.0) {
		float a = 1.0 - clamp(fusione, 0.0, 1.0);
		COLOR = vec4(rgb * a, a);
	} else {
		float c = max(rgb.r, max(rgb.g, rgb.b));
		COLOR = vec4(0.0, 0.0, 0.0, clamp(-fusione, 0.0, 1.0) * c);
	}
}
