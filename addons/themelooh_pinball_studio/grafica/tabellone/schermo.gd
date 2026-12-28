# SPDX-License-Identifier: GPL-3.0-or-later
## Schermo del tabellone a puntini (TB6).
## Idea: il fotogramma diventa una texture con un texel per puntino (L8 o RGB8); il materiale
## disegna i puntini con punti.gdshader leggendo i colori dalla tavolozza 256x1 (RGB = immagine
## a una tinta, A = curva dell'immagine a colori), rigenerata solo quando cambia stile.
extends RefCounted

const SHADER := "res://addons/themelooh_pinball_studio/grafica/tabellone/punti.gdshader"

# Livelli misurati per l'arancio: [livello, r, g, b].
const ARANCIO: Array = [
	[0, 63.0, 63.0, 63.0],
	[31, 255.0, 125.0, 83.0],
	[63, 255.0, 151.0, 95.0],
	[95, 255.0, 169.0, 105.0],
	[127, 255.0, 184.0, 112.0],
	[159, 255.0, 196.0, 119.0],
	[191, 255.0, 207.0, 126.0],
	[223, 255.0, 218.0, 132.0],
	[255, 255.0, 227.0, 137.0],
]

const GRANDI := [0, 2, 3, 4, 6]

var texture: ImageTexture
var materiale: ShaderMaterial
var larghezza := 0
var altezza := 0
var formato := 0
var frame_id := -1
var aggiornamenti := 0
var aggiornamenti_sul_posto := 0

var _tavolozza: ImageTexture
var _stile := -1
var _toccamenti := 0
var _tinta := Color(1, 1, 1, 1)
var _forza := 1.0
var _fusione := 0.0

func _init() -> void:
	materiale = ShaderMaterial.new()
	var sh = load(SHADER)
	if sh != null:
		materiale.shader = sh
	materiale.set_shader_parameter("punti", Vector2(1, 1))
	materiale.set_shader_parameter("colori", false)
	imposta(Color(1, 1, 1, 1), 1.0, 0, 0.0)

func _base_stile(stile: int) -> Array:
	match stile:
		2: return [255.0, 70.0, 50.0]
		3: return [110.0, 255.0, 100.0]
		4: return [255.0, 235.0, 110.0]
		5, 6: return [255.0, 255.0, 255.0]
	return [255.0, 227.0, 137.0]

func _arancio_livello(n: int) -> Array:
	for i in range(ARANCIO.size() - 1):
		var a: Array = ARANCIO[i]
		var b: Array = ARANCIO[i + 1]
		if n <= b[0]:
			var t: float = float(n - a[0]) / float(b[0] - a[0])
			return [a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]), a[3] + t * (b[3] - a[3])]
	return [255.0, 227.0, 137.0]

func _colore_livello(n: int, stile: int) -> Array:
	if stile == 0 or stile == 1:
		return _arancio_livello(n)
	var base: Array = _base_stile(stile)
	var g_arancio: float = _arancio_livello(n)[1]
	var f: float = g_arancio / 227.0
	var acceso: Array = [base[0] * f, base[1] * f, base[2] * f]
	if n == 0:
		return [63.0, 63.0, 63.0]
	if n < 31:
		var t: float = float(n) / 31.0
		var g31: float = _arancio_livello(31)[1] / 227.0
		return [
			63.0 + t * (base[0] * g31 - 63.0),
			63.0 + t * (base[1] * g31 - 63.0),
			63.0 + t * (base[2] * g31 - 63.0)]
	return acceso

func _curva_colori(n: int) -> float:
	if n <= 51:
		return 199.0 * float(n) / 51.0
	if n < 128:
		return 199.0 + 56.0 * float(n - 51) / 77.0
	return 255.0

func _immagine_tavolozza(stile: int) -> Image:
	var byte := PackedByteArray()
	byte.resize(256 * 4)
	for n in 256:
		var c: Array = _colore_livello(n, stile)
		byte[n * 4 + 0] = clampi(roundi(c[0]), 0, 255)
		byte[n * 4 + 1] = clampi(roundi(c[1]), 0, 255)
		byte[n * 4 + 2] = clampi(roundi(c[2]), 0, 255)
		byte[n * 4 + 3] = clampi(roundi(_curva_colori(n)), 0, 255)
	return Image.create_from_data(256, 1, false, Image.FORMAT_RGBA8, byte)

func _rigenera_tavolozza() -> void:
	_tavolozza = ImageTexture.create_from_image(_immagine_tavolozza(_stile))
	materiale.set_shader_parameter("tavolozza", _tavolozza)

func aggiorna(fotogramma: Dictionary) -> bool:
	var l: int = int(fotogramma.get("larghezza", 0))
	var a: int = int(fotogramma.get("altezza", 0))
	var fm: int = int(fotogramma.get("formato", 0))
	var fid: int = int(fotogramma.get("frame_id", -1))
	if l <= 0 or a <= 0 or (fm != 1 and fm != 2):
		return false
	var dati = fotogramma.get("dati", null)
	if dati == null:
		return false
	if not (dati is PackedByteArray):
		return false
	var grezzo: PackedByteArray = dati
	var serve: int = l * a * (4 if fm == 1 else 3)
	if grezzo.size() < serve:
		return false
	if fid == frame_id and l == larghezza and a == altezza:
		return false

	var img: Image
	if fm == 1:
		# Livelli in 0.0..1.0: RF poi L8.
		img = Image.create_from_data(l, a, false, Image.FORMAT_RF, grezzo.slice(0, serve))
		img.convert(Image.FORMAT_L8)
	else:
		img = Image.create_from_data(l, a, false, Image.FORMAT_RGB8, grezzo.slice(0, serve))

	var sul_posto: bool = texture != null and l == larghezza and a == altezza and fm == formato
	if sul_posto and DisplayServer.get_name() != "headless":
		texture.update(img)
		aggiornamenti_sul_posto += 1
	else:
		texture = ImageTexture.create_from_image(img)

	larghezza = l
	altezza = a
	formato = fm
	frame_id = fid
	aggiornamenti += 1
	materiale.set_shader_parameter("punti", Vector2(l, a))
	materiale.set_shader_parameter("colori", fm == 2)
	return true

func imposta(tinta: Color, forza: float, stile: int, fusione: float) -> void:
	var toccato := false
	if stile != _stile:
		_stile = stile
		_rigenera_tavolozza()
		materiale.set_shader_parameter("scala", 1.2 if stile in GRANDI else 1.0)
		toccato = true
	if tinta != _tinta:
		_tinta = tinta
		materiale.set_shader_parameter("tinta", tinta)
		toccato = true
	if forza != _forza:
		_forza = forza
		materiale.set_shader_parameter("forza", forza)
		toccato = true
	if fusione != _fusione:
		_fusione = fusione
		materiale.set_shader_parameter("fusione", fusione)
		toccato = true
	if toccato:
		_toccamenti += 1

static func colore_da_numero(n: int) -> Color:
	return Color((n & 0xFF) / 255.0, ((n >> 8) & 0xFF) / 255.0, ((n >> 16) & 0xFF) / 255.0)
