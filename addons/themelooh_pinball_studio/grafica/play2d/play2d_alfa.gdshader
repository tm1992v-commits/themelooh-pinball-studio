// SPDX-License-Identifier: GPL-3.0-or-later
// Q1 (18/12/2026): ALFA FINALE come VUPIICS Play2D.cpp 4177-4196 (R21I): a fine fotogramma l'alfa di tutto il
// bersaglio torna a 1 SENZA toccare i colori (in C++: COLORWRITEENABLE = 8, solo il bit dell'alfa; il quad a tutto
// schermo restituisce alfa 1). In Godot la fusione dei canvas item non scrive l'alfa del bersaglio (resta quello che
// fondo.png ha scritto con blend_disabled nella copia piena del fondo, Play2D.cpp 4087): quindi questo quad, disegnato
// per ultimo con blend_disabled (sostituisce RGBA) e a tutto schermo (bande del fit comprese), rilegge i colori dello
// schermo gia' disegnato in questo fotogramma (hint_screen_texture) e riscrive gli stessi RGB con alfa 1.
shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D schermo : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	COLOR = vec4(texture(schermo, SCREEN_UV).rgb, 1.0);
}
