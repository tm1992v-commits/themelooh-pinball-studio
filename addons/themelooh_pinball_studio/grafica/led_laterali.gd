# SPDX-License-Identifier: GPL-3.0-or-later
## LED ai lati del tavolo (25/12/2026): legge led.json della cottura e li disegna con UN MultiMesh.
## I colori si calcolano nello shader: niente lavoro per fotogramma, solo la lettura dello stato ogni 0,2 s.
## "colori" in led.json (facoltativo, ogni voce facoltativa): {"gioco": ["#a","#b"], "multiball": ["#a","#b"],
## "attesa": ["#a","#b"], "tilt": ["#a"]} in esadecimale; senza voci restano i colori predefiniti.
extends Node2D

var modo := "gioco"

var _mmi: MultiMeshInstance2D = null
var _mat: ShaderMaterial = null
var _modi: Array = []
var _tempo := 0.0
var _valuta: Callable = Callable()

const CODICE_SHADER := """
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

uniform int modo = 0;
uniform vec2 mezza = vec2(5.0, 9.5);
uniform float alone = 24.0;
uniform vec2 lato = vec2(58.0, 67.0);
uniform vec3 gioco_a = vec3(0.89, 0.0, 0.1);
uniform vec3 gioco_b = vec3(0.16, 0.64, 0.91);
uniform vec3 multi_a = vec3(1.0, 0.75, 0.2);
uniform vec3 multi_b = vec3(0.89, 0.0, 0.1);
uniform vec3 tilt_c = vec3(1.0, 0.1, 0.05);
uniform bool attesa_tinte = false;
uniform vec3 attesa_a = vec3(1.0);
uniform vec3 attesa_b = vec3(1.0);

varying flat float v_f;

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

void vertex() {
	v_f = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 p = (UV - 0.5) * lato;
	float t = TIME;
	vec3 c;
	float a;
	if (modo == 1) {
		// attesa: arcobaleno che scorre lungo il giro, o due tinte del tavolo
		if (attesa_tinte) {
			c = mix(attesa_a, attesa_b, 0.5 + 0.5 * sin(t * 1.6 - v_f * 6.2831853 * 3.0));
		} else {
			c = hsv(fract(t * 0.18 + v_f * 2.0), 0.85, 1.0);
		}
		a = 1.0;
	} else if (modo == 2) {
		// multiball: testa luminosa che gira
		float testa = fract(t * 1.4);
		float dd = abs(v_f - testa);
		dd = min(dd, 1.0 - dd);
		c = mix(multi_a, multi_b, step(0.5, fract(v_f * 8.0)));
		a = clamp(1.0 - dd * 6.0, 0.15, 1.0);
	} else if (modo == 3) {
		// tilt: rosso fioco
		c = tilt_c;
		a = 0.15;
	} else {
		// gioco: rosso e azzurro che si alternano
		float k = 0.5 + 0.5 * sin(t * 1.2 - v_f * 6.2831853 * 2.0);
		c = mix(gioco_a, gioco_b, k);
		a = 0.85;
	}
	// rettangolo arrotondato (raggio 3): distanza con segno
	vec2 q = abs(p) - (mezza - vec2(3.0));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 3.0;
	float corpo = 1.0 - smoothstep(-0.7, 0.7, d);
	float bordo = (1.0 - smoothstep(0.7, 2.2, d)) * smoothstep(-0.7, 0.7, d);
	// alone: somma luce (premoltiplicato, alpha 0)
	float h = pow(clamp(1.0 - d / alone, 0.0, 1.0), 2.0) * 0.5 * a;
	vec3 col = c * h;
	float al = 0.0;
	// bordo scuro largo ~1,5 pixel attorno
	col = col * (1.0 - bordo) + vec3(0.03) * bordo;
	al = bordo;
	// corpo opaco con cuore chiaro
	vec3 cb = c * (0.15 + 1.1 * a) + vec3(0.55) * a * (1.0 - smoothstep(0.0, mezza.x, length(p)));
	col = col * (1.0 - corpo) + cb * corpo;
	al = al + corpo * (1.0 - al);
	COLOR = vec4(col, al);
}
"""

## Tinte di una voce di "colori" come Vector3 del shader; null se la voce non è valida o ha meno di minimo elementi.
func _tinte_voce(colori: Dictionary, chiave: String, minimo: int) -> Variant:
	if not colori.has(chiave):
		return null
	var v = colori[chiave]
	if typeof(v) != TYPE_ARRAY or (v as Array).size() < minimo:
		return null
	var tinte: Array = []
	for i in minimo:
		var s = v[i]
		if typeof(s) != TYPE_STRING or not Color.html_is_valid(s):
			return null
		var c := Color.html(s)
		tinte.append(Vector3(c.r, c.g, c.b))
	return tinte

## Applica le tinte facoltative di "colori" nel shader; le voci mancanti o non valide restano predefinite.
func _metti_colori(colori: Dictionary) -> void:
	var t = _tinte_voce(colori, "gioco", 2)
	if t != null:
		_mat.set_shader_parameter("gioco_a", t[0])
		_mat.set_shader_parameter("gioco_b", t[1])
	t = _tinte_voce(colori, "multiball", 2)
	if t != null:
		_mat.set_shader_parameter("multi_a", t[0])
		_mat.set_shader_parameter("multi_b", t[1])
	t = _tinte_voce(colori, "attesa", 2)
	if t != null:
		_mat.set_shader_parameter("attesa_a", t[0])
		_mat.set_shader_parameter("attesa_b", t[1])
		_mat.set_shader_parameter("attesa_tinte", true)
	t = _tinte_voce(colori, "tilt", 1)
	if t != null:
		_mat.set_shader_parameter("tilt_c", t[0])

## Legge led.json e crea il MultiMesh dei LED. Restituisce il numero di LED (0 se manca o non valido).
func prepara(percorso: String, valuta: Callable) -> int:
	_valuta = valuta
	if not FileAccess.file_exists(percorso):
		return 0
	var testo := FileAccess.get_file_as_string(percorso)
	var dato = JSON.parse_string(testo)
	if typeof(dato) != TYPE_DICTIONARY or not dato.has("led") or typeof(dato["led"]) != TYPE_ARRAY:
		return 0
	var led: Array = dato["led"]
	if led.is_empty():
		return 0
	var dim := Vector2(10.0, 19.0)
	if dato.has("dimensione") and typeof(dato["dimensione"]) == TYPE_ARRAY and (dato["dimensione"] as Array).size() >= 2:
		dim = Vector2(float(dato["dimensione"][0]), float(dato["dimensione"][1]))
	var alone := float(dato.get("alone", 24.0))
	_modi = dato.get("modi", []) if typeof(dato.get("modi", [])) == TYPE_ARRAY else []
	var lato := Vector2(dim.x + 2.0 * alone, dim.y + 2.0 * alone)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = lato
	mm.mesh = quad
	mm.instance_count = led.size()
	var n := led.size()
	for i in n:
		var v: Array = led[i]
		var pos := Vector2(float(v[0]), float(v[1]))
		var rot := PI * 0.5 if (v.size() > 2 and int(v[2]) != 0) else 0.0
		mm.set_instance_transform_2d(i, Transform2D(rot, pos))
		mm.set_instance_custom_data(i, Color(float(i) / float(n), 0.0, 0.0, 0.0))
	var sh := Shader.new()
	sh.code = CODICE_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("modo", 0)
	_mat.set_shader_parameter("mezza", dim * 0.5)
	_mat.set_shader_parameter("alone", alone)
	_mat.set_shader_parameter("lato", lato)
	if dato.has("colori") and typeof(dato["colori"]) == TYPE_DICTIONARY:
		_metti_colori(dato["colori"])
	_mmi = MultiMeshInstance2D.new()
	_mmi.multimesh = mm
	_mmi.material = _mat
	add_child(_mmi)
	return n

## Chiede le condizioni dello script: la prima vera vince, altrimenti "gioco".
func aggiorna_modo() -> void:
	var nuovo := "gioco"
	for coppia in _modi:
		if typeof(coppia) != TYPE_ARRAY or (coppia as Array).size() < 2:
			continue
		var r = _valuta.call(str(coppia[1]))
		var vero := false
		if typeof(r) == TYPE_BOOL:
			vero = r
		elif typeof(r) == TYPE_INT or typeof(r) == TYPE_FLOAT:
			vero = float(r) != 0.0
		if vero:
			nuovo = str(coppia[0])
			break
	if nuovo == modo:
		return
	modo = nuovo
	if _mat != null:
		var n := 0
		match modo:
			"attesa": n = 1
			"multiball": n = 2
			"tilt": n = 3
		_mat.set_shader_parameter("modo", n)

func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= 0.2:
		_tempo -= 0.2
		if _tempo > 0.2:
			_tempo = 0.0
		aggiorna_modo()
