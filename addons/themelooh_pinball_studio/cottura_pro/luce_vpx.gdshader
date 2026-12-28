// SPDX-License-Identifier: GPL-3.0-or-later
// 28/12/2026. Lighting of the parts in the PRO baking: translation to the Godot shader language of the GPLv3+ files of
// Visual Pinball X src/shaders/bgfx/{material.sh, fs_basic.sc, fs_ball.sc, fs_pp_tonemap.sc}, with their numbers. Left out: stereo,
// reflection and refraction probes, light from below, normal maps.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled;
//ALFA

uniform vec3 base = vec3(0.7);           // as in VPX the colours of the material are used without any conversion
uniform vec3 lucido = vec3(0.0);
uniform vec3 smalto = vec3(0.0);
uniform float ruvidita = 2.0;            // exp2(10 * roughness + 1)
uniform float avvolge = 0.0;
uniform float bordo = 1.0;
uniform float spessore = 0.05;
uniform float alfa_bordo = 1.0;
uniform float lucido_immagine = 1.0;
uniform float opacita = 1.0;
uniform bool metallo = false;
uniform bool con_immagine = false;
uniform vec3 tinta = vec3(1.0);           // staticColor_Alpha of the primitives
uniform float alfa_pezzo = 1.0;
uniform float luce_spenta = 0.0;         // disable_lighting_top
uniform sampler2D immagine : repeat_enable, filter_linear_mipmap_anisotropic;

uniform sampler2D amb_nitido : repeat_enable, filter_linear_mipmap;
uniform sampler2D amb_lobi : repeat_enable, filter_linear_mipmap;    // 128 x 64: every level is one glossy lobe
uniform sampler2D amb_diffuso : repeat_enable, filter_linear_mipmap;
uniform float amb_forza = 1.0;
uniform vec3 luce_ambiente = vec3(0.0);
uniform vec3 luce_colore = vec3(0.0);
uniform vec3 luce_1;
uniform vec3 luce_2;
uniform float luce_portata = 1000000.0;
uniform vec3 occhio;                     // VPX units
uniform vec2 centro;
uniform int tono = 1;                    // 0 Reinhard, 1 AgX, 2 filmic, 3 neutral
uniform float esposizione = 1.0;
uniform int foto_modo = 0;               // 0 as displayed; 1 linear colour coded as c / (1 + c); 2 share of the light from below; 3 only what is see-through
uniform bool piano_di_gioco = false;
uniform float soglia_alfa = -1.0;        // alpha test of the image: the points below are cut away, whatever the material
uniform float luce_sotto = 1.0;          // disable_lighting_below

// what the still table hides of a moving part (distances from the eye, as distanza.bin) and the see-through parts over it
uniform bool coperto = false;
uniform sampler2D dist_opaca : filter_nearest, repeat_disable;
uniform sampler2D dist_tutto : filter_nearest, repeat_disable;
uniform sampler2D velo : filter_nearest, repeat_disable;     // rgb = colour of the plastic (as displayed), a = its opacity
uniform vec2 foto_misura = vec2(1.0);
uniform float foto_scala = 1.0;          // k * eye height: pixels = units * foto_scala / depth

// the ball (fs_ball.sc): its own image as a mirror, the scratches, the table below reflected in the lower half
uniform bool palla = false;
uniform vec4 palla_dove;                 // centre and radius
uniform bool palla_sferica = true;       // sphere map; otherwise a 360 degrees image
uniform bool palla_con_immagine = false;
uniform bool palla_lineare = false;      // .hdr image: no sRGB decoding
uniform bool palla_con_graffi = false;
uniform float palla_riflesso = 1.0;
uniform sampler2D graffi : repeat_enable, filter_linear_mipmap;
uniform sampler2D piano : repeat_disable, filter_linear_mipmap;   // the finished table, as displayed

varying vec3 pos_vpx;
varying vec3 nor_vpx;

void vertex() {
	pos_vpx = vec3(VERTEX.x * 100.0 + centro.x, VERTEX.z * 100.0 + centro.y, VERTEX.y * 100.0);
	nor_vpx = vec3(NORMAL.x, NORMAL.z, NORMAL.y);
	// depth from the height of the point: same order as the perspective one, without losing digits (the eye is 130000
	// units away). At the same height the playfield wins, as in VPX, that draws it last (28/12/2026)
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	float alto = (pos_vpx.z / (1.0 - pos_vpx.z / occhio.z) + (piano_di_gioco ? 0.02 : 0.0)) / 4000.0;
	POSITION.z = mix(CLIP_SPACE_FAR, 1.0, clamp(alto, -1.0, 1.0) * 0.5 + 0.5) * POSITION.w;
}

vec2 raggio_uv(vec3 r) {
	float u = (abs(r.x) + abs(r.y) > 1e-6) ? atan(r.y, r.x) * (0.5 / PI) : 0.0;
	return vec2(0.5 + u, acos(clamp(r.z, -1.0, 1.0)) / PI);
}

// the longitude wraps, the latitude does not: without this the zenith is mixed with the nadir (half a texel)
vec3 leggi(sampler2D s, vec2 uv, float livello) {
	float mezzo = 0.5 / float(textureSize(s, int(ceil(livello))).y);
	return textureLod(s, vec2(uv.x, clamp(uv.y, mezzo, 1.0 - mezzo)), livello).rgb;
}

vec3 fresnel(vec3 spec, float ldoth, float edge) {
	return spec + (vec3(edge) - spec) * pow(1.0 - ldoth, 5.0);
}

vec3 luce_punto(vec3 luce, vec3 n, vec3 v, vec3 diffuse, vec3 glossy, float edge) {
	vec3 dir = luce - pos_vpx;
	vec3 l = normalize(dir);
	float ndotl = dot(n, l);
	vec3 o = vec3(0.0);
	if (!metallo && ndotl + avvolge > 0.0)
		o = diffuse * ((ndotl + avvolge) / ((1.0 + avvolge) * (1.0 + avvolge)));
	if (ndotl > 0.0) {
		vec3 h = normalize(l + v);
		// never above 1: rounding right under a light gave pow() a negative base (black dots, 28/12/2026)
		float ndoth = min(dot(n, h), 1.0);
		float ldoth = min(dot(l, h), 1.0);
		float vdoth = min(dot(v, h), 1.0);
		if (ndoth > 0.0 && ldoth > 0.0 && vdoth > 0.0)
			o += fresnel(glossy, ldoth, edge) * (((ruvidita + 1.0) / (8.0 * vdoth)) * pow(ndoth, ruvidita));
	}
	float d2 = dot(dir, dir);
	float q = d2 / (luce_portata * luce_portata);
	float att = clamp(1.0 - q * q, 0.0, 1.0);
	att = att * att / (d2 + 1.0);
	vec3 ambiente = metallo ? glossy : glossy + diffuse;
	vec3 r = o * luce_colore * att + ambiente * luce_ambiente;
	return luce_spenta != 0.0 ? mix(r, diffuse, luce_spenta) : r;
}

vec3 illumina(vec3 n, vec3 v, float ndotv, vec3 diffuse, vec3 glossy) {
	vec3 c = vec3(0.0);
	float dmax = max(diffuse.x, max(diffuse.y, diffuse.z));
	float gmax = max(glossy.x, max(glossy.y, glossy.z));
	float smax = max(smalto.x, max(smalto.y, smalto.z)) * 0.08;
	float somma = dmax + gmax;
	if (somma > 1.0 && luce_spenta < 1.0) {
		diffuse /= somma;
		glossy /= somma;
	}
	float edge = metallo ? 1.0 : bordo;
	if ((!metallo && dmax > 0.0) || gmax > 0.0) {
		if (luce_spenta == 1.0)
			c += 2.0 * diffuse;
		else
			c += luce_punto(luce_1, n, v, diffuse, glossy, edge) + luce_punto(luce_2, n, v, diffuse, glossy, edge);
	}
	vec3 irr = leggi(amb_diffuso, raggio_uv(n), 0.0);
	if (!metallo)
		c += diffuse * irr * amb_forza;
	vec3 r = 2.0 * ndotv * n - v;
	vec2 ruv = raggio_uv(r);
	if (gmax > 0.0 && !palla) {      // fs_ball.sc has no glossy environment
		float livello = 1.0 + 0.5 * log2((ruvidita + 1.0) / 3.0);
		vec3 env = leggi(amb_lobi, ruv, max(6.0 - livello, 0.0));      // log2(64) = 6
		float peso = 0.3 + 0.7 * clamp(0.1 * log2(ruvidita) - 0.1, 0.0, 1.0);
		vec3 gf = glossy + (vec3(edge) - glossy) * (peso * pow(1.0 - ndotv, 5.0));
		c += gf * mix(irr, env, clamp(livello - 1.0, 0.0, 1.0)) * amb_forza;
	}
	if (smax > 0.0)
		c = mix(c, leggi(amb_nitido, ruv, 0.0) * amb_forza, fresnel(smalto * 0.08, ndotv, bordo));
	return c;
}

vec3 da_srgb(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 agx(vec3 c) {
	const mat3 dentro = mat3(vec3(0.544814746488245, 0.140416948464053, 0.0888104196149096),
		vec3(0.373787398372697, 0.754137554567394, 0.178871756420858), vec3(0.0813978551390581, 0.105445496968552, 0.732317823964232));
	const mat3 fuori = mat3(vec3(1.96488741169489, -0.299313364904742, -0.164352742528393),
		vec3(-0.855988495690215, 1.32639796461980, -0.238183969428088), vec3(-0.108898916004672, -0.0270845997150571, 1.40253671195648));
	const float inc = 0.18;
	const float con = 1.25;
	float toe = (1.0 / inc - 1.0) * pow(inc, con);
	float den = pow(inc, con) + toe;
	float pend = con * pow(inc, con - 1.0) * toe / (den * den);
	float w = (16.29 - inc) * (16.29 - inc) / (1.0 - inc) * pend;
	vec3 x = dentro * max(c, vec3(0.0));
	vec3 s = pend * (x - inc);
	vec3 alto = s * (1.0 + (x - inc) / w) / (1.0 + s / (1.0 - inc)) + inc;
	vec3 p = pow(x, vec3(con));
	return fuori * min(mix(p / (p + toe), alto, greaterThanEqual(x, vec3(inc))), vec3(1.0));
}

vec3 neutro(vec3 c) {
	float x = min(c.x, min(c.y, c.z));
	c -= x < 0.08 ? x - 6.25 * x * x : 0.04;
	float picco = max(c.x, max(c.y, c.z));
	if (picco < 0.76)
		return c;
	float nuovo = 1.0 - 0.0576 / (picco + 0.24 - 0.76);
	c *= nuovo / picco;
	return mix(c, vec3(nuovo), 1.0 - 1.0 / (0.15 * (picco - nuovo) + 1.0));
}

// result: linear value whose sRGB encoding is the colour VPX shows
vec3 tonalita(vec3 c) {
	c = max(c * esposizione, vec3(0.0));
	if (tono == 0) {
		float l = min(dot(c, vec3(0.176204, 0.812985, 0.0108109)), 1000.0);
		return clamp(c * ((l * 0.25 + 1.0) / (l + 1.0)), 0.0, 1.0);
	}
	if (tono == 2) {
		vec3 x = max(vec3(0.0), min(c, vec3(1000.0)) - 0.004);
		return da_srgb(clamp((x * (6.2 * x + 0.5)) / (x * (6.2 * x + 1.7) + 0.06), 0.0, 1.0));
	}
	if (tono == 3)
		return da_srgb(pow(clamp(neutro(c), 0.0, 1.0), vec3(1.0 / 2.2)));
	return clamp(agx(c), 0.0, 1.0);
}

// Measured on 28/12/2026 in the Compatibility renderer: what is written in ALBEDO comes out as it is (no sRGB encoding),
// except that Godot passes it through its approximated decoding and encoding, which darkens the low values. So here the
// value is encoded, and that approximation undone.
vec3 in_srgb(vec3 lineare) {
	vec3 c = max(lineare, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

vec3 per_godot(vec3 s) {
	vec3 voluto = pow((s + 0.055) / 1.055, vec3(2.4));
	vec3 x = s;
	for (int i = 0; i < 4; i++)
		x -= (x * (x * (x * 0.305306011 + 0.682171111) + 0.012522878) - voluto) / (x * (x * 0.915918033 + 1.364342222) + 0.012522878);
	return x;
}

vec3 colore_palla(vec3 v) {
	vec3 n = normalize(pos_vpx - palla_dove.xyz);
	float nz = max(dot(n, v), 0.0);
	vec3 r = 2.0 * nz * n - v;           // direction seen in the mirror
	float edge = 1.0 - 2.0 * nz * nz;
	float lod = edge > 0.6 ? edge * 15.0 - 9.0 : 0.0;
	vec3 c;
	if (!palla_con_immagine)
		c = leggi(amb_nitido, raggio_uv(r), lod);
	else {
		vec2 uv = palla_sferica ? vec2(0.5 + 0.5 * n.x, 0.5 + 0.5 * n.y) : raggio_uv(r);
		c = textureLod(immagine, uv, lod).rgb;
		if (!palla_lineare)
			c = da_srgb(c);
	}
	vec3 segni = vec3(0.0);
	if (palla_con_graffi) {
		vec4 g = texture(graffi, vec2(fract(0.5935 + atan(n.y, n.x) * 0.1339), 0.5 + asin(clamp(n.z, -1.0, 1.0)) * 0.2678));
		segni = da_srgb(g.rgb) * g.a;
	}
	c = (c + segni) * amb_forza;
	if (r.z < 0.0) {
		vec2 colpo = pos_vpx.xy - r.xy * (pos_vpx.z / r.z);
		vec2 dove = (foto_misura * 0.5 + (colpo - occhio.xy) * foto_scala / occhio.z) / foto_misura;
		if (dove == clamp(dove, vec2(0.0), vec2(1.0)))
			c = mix(c, da_srgb(textureLod(piano, dove, 1.0).rgb), smoothstep(0.0, 0.15, -r.z) * palla_riflesso);
	}
	c = min(c, vec3(15.0));
	vec3 diffuse = 0.075 * (palla_con_graffi ? segni : vec3(0.0));
	return illumina(n, v, nz, diffuse, max(diffuse * 2.0, vec3(0.1))) + c * (1.0 - segni);
}

void fragment() {
	vec4 px = vec4(1.0);
	if (con_immagine) {
		px = texture(immagine, UV);
		if (px.a <= soglia_alfa)
			discard;
		px.rgb = da_srgb(px.rgb);
		if (luce_spenta < 1.0)
			px.rgb = clamp(px.rgb, 0.0, 1.0);
	}
	vec3 diffuse = px.rgb * base;
	vec3 glossy = metallo ? diffuse : (px.rgb * lucido_immagine + (1.0 - lucido_immagine)) * lucido * 0.08;
	vec3 v = normalize(occhio - pos_vpx);
	vec3 n = normalize(nor_vpx);
	float ndotv = dot(n, v);
	if (ndotv < 0.0) {
		n = -n;
		ndotv = -ndotv;
	}
	ndotv = min(ndotv, 1.0);
	vec3 mostrato = in_srgb(tonalita(palla ? colore_palla(v) : illumina(n, v, ndotv, diffuse, glossy) * tinta));
	if (coperto) {
		vec2 dove = (foto_misura * 0.5 + (pos_vpx.xy - occhio.xy) * foto_scala / (occhio.z - pos_vpx.z)) / foto_misura;
		float lontano = distance(occhio, pos_vpx) - 1.0;
		if (lontano > texture(dist_opaca, dove).r)
			discard;
		if (lontano > texture(dist_tutto, dove).r) {
			vec4 plastica = texture(velo, dove);
			mostrato = mostrato * (1.0 - plastica.a) + plastica.rgb;
		}
	}
	float a = px.a * opacita;
	if (a < 1.0)
		a = mix(a, 1.0, alfa_bordo * (1.0 - ndotv / (ndotv * (1.0 - spessore) + spessore)));
	a *= alfa_pezzo;
	if (foto_modo == 1) {
		vec3 c = max(illumina(n, v, ndotv, diffuse, glossy) * tinta, vec3(0.0));
		mostrato = in_srgb(c / (1.0 + c));
	} else if (foto_modo == 2)       // fs_basic.sc: sqrt(diffuse) * light buffer * alpha, only where the part is see-through
		mostrato = a < 1.0 ? sqrt(diffuse) * a * (1.0 - luce_sotto) * tinta : vec3(0.0);
	else if (foto_modo == 3 && a > 0.995)
		discard;
	ALBEDO = per_godot(mostrato);
	//ALFA_USO
	//SOMMA
}
