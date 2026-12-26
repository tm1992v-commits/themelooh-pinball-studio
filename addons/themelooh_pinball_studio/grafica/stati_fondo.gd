# SPDX-License-Identifier: GPL-3.0-or-later
## Stati del fondo (26/12/2026): lo stesso tavolo fotografato con luci diverse, scelto dallo script del tavolo.
## stati.json accanto a play2d.json: {"passaggio": secondi, "stati": [{"nome", "foto" (relativa), "quando" (condizione VBScript)}]}.
## "tinte" (facoltativo): {nome della scena animata: [r, g, b]}, la luce che le figure prendono in quello stato.
## Vince la prima condizione vera; nessuna vera = fondo.png. Senza stati.json il fondo resta quello di sempre.
extends Node
const OGNI := 0.25            # secondi fra due domande allo script

var stato := ""               # "" = fondo.png
var _stati: Array = []        # [{nome, tex, quando}]
var _fondo: Texture2D = null
var _mat: ShaderMaterial = null
var _valuta: Callable = Callable()
var _passaggio := 1.5
var _peso := 1.0
var _attesa := 0.0
var _nodo_scena: Callable = Callable()         # nome della scena -> nodo (null se non c'è)
var _tinte_da := {}
var _tinte_a := {}

func prepara(percorso: String, fondo: Texture2D, materiale: ShaderMaterial, valuta: Callable) -> int:
	_stati.clear()
	_fondo = fondo
	_mat = materiale
	_valuta = valuta
	var dato = JSON.parse_string(FileAccess.get_file_as_string(percorso)) if FileAccess.file_exists(percorso) else null
	if typeof(dato) != TYPE_DICTIONARY or fondo == null or materiale == null:
		return 0
	_passaggio = maxf(0.01, float(dato.get("passaggio", 1.5)))
	for s in dato.get("stati", []):
		var foto := percorso.get_base_dir().path_join(str(s.get("foto", "")))
		var img: Image = Image.load_from_file(foto) if FileAccess.file_exists(foto) else null
		if img == null:
			push_warning("stati_fondo: manca la foto " + foto)
			continue
		_stati.append({"nome": str(s["nome"]), "tex": ImageTexture.create_from_image(img), "quando": str(s["quando"]), "tinte": s.get("tinte", {})})
	return _stati.size()

func peso() -> float:
	return _peso

func _vera(e: String) -> bool:
	return risposta_vera(_valuta.call(e))

## Risposta dello script a una condizione: numero, vero/falso oppure le stesse cose a parole ("0", "-1", "True"). Unica regola, anche per i LED.
static func risposta_vera(r) -> bool:
	if typeof(r) == TYPE_STRING:
		return r != "" and r != "0" and r.to_lower() != "false"
	return r != null and bool(r)

func _foto(nome: String) -> Texture2D:
	for s in _stati:
		if s["nome"] == nome:
			return s["tex"]
	return _fondo

func tinge(nodo_scena: Callable) -> void:
	_nodo_scena = nodo_scena

func _tinte(nome: String) -> Dictionary:
	for s in _stati:
		if s["nome"] == nome:
			return s["tinte"]
	return {}

func _applica_tinte() -> void:
	if not _nodo_scena.is_valid():
		return
	var k := smoothstep(0.0, 1.0, _peso)
	var nomi := _tinte_da.duplicate()
	nomi.merge(_tinte_a)
	for n in nomi:
		var nodo = _nodo_scena.call(n)
		if nodo != null:
			var da: Array = _tinte_da.get(n, [1, 1, 1])
			var a: Array = _tinte_a.get(n, [1, 1, 1])
			nodo.modulate = Color(da[0], da[1], da[2]).lerp(Color(a[0], a[1], a[2]), k)

func avanza(delta: float) -> void:
	if _stati.is_empty():
		return
	if _peso < 1.0:                       # un passaggio iniziato si finisce: niente salti di luce
		_peso = minf(1.0, _peso + delta / _passaggio)
		_mat.set_shader_parameter("peso", _peso)
		_applica_tinte()
		return
	_attesa -= delta
	if _attesa > 0.0:
		return
	_attesa = OGNI
	var nuovo := ""
	for s in _stati:
		if _vera(s["quando"]):
			nuovo = s["nome"]
			break
	if nuovo == stato:
		return
	_mat.set_shader_parameter("stato_a", _foto(stato))
	_mat.set_shader_parameter("stato_b", _foto(nuovo))
	_mat.set_shader_parameter("peso", 0.0)
	_mat.set_shader_parameter("a_stati", true)
	_tinte_da = _tinte(stato)
	_tinte_a = _tinte(nuovo)
	stato = nuovo
	_peso = 0.0

func _process(delta: float) -> void:
	avanza(delta)
