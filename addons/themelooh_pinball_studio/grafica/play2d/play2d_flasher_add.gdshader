// SPDX-License-Identifier: GPL-3.0-or-later
// G8 (19/12/2026): flasher vivo AB_ADD di VUPIICS Play2D.cpp:3247-3308: la fusione di VPX e' due passate additive
//   (i)  dst' = dst + dst * m * L        (DST_COLOR / ONE)
//   (ii) dst' = dst + (1 - m) * L * tex.a (SRC_ALPHA / ONE)
// con L = texel.rgb * colore * alfa_piena (alfa_piena NON limitata a 1, Play2D.cpp:3124).
// In un solo disegno servono i colori GIA' sullo schermo in questo punto della sequenza: questo shader li legge con
// hint_screen_texture. ATTENZIONE (provato con Godot 4.7): in 2D la copia dello schermo non si aggiorna fra un canvas
// item e l'altro; Play2DVista inserisce un BackBufferCopy prima di ogni flasher che usa questo shader e prima del
// passaggio finale dell'alfa (vedi _copia_schermo in play2d_vista.gd).
shader_type canvas_item;

uniform sampler2D schermo : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 colore = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alfa_piena = 1.0;
uniform float m = 0.5;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 L = tex.rgb * colore.rgb * alfa_piena;
	vec3 dst = texture(schermo, SCREEN_UV).rgb;
	COLOR = vec4(dst + dst * m * L + (1.0 - m) * L * tex.a, 1.0);
}
