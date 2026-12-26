# SPDX-License-Identifier: GPL-3.0-or-later
## Scene animate sul tavolo (25/12/2026): legge scene.json della cottura e disegna sprite a fotogrammi.
## "guarda" {primo, quanti}: a riposo mostra il fotogramma girato verso la pallina piu' vicina (primo = tutta a sinistra, ultimo = tutta a destra).
## "valore" {id, primo, quanti}: a riposo mostra il fotogramma numero = espressione dello script (es. pagine trovate).
## Livello "sotto": shader che buca lo sprite dove passa la pallina; "segue": lo sprite insegue la pallina vicina.
extends Node2D

const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")
const CODICE_SHADER := """
shader_type canvas_item;

uniform int quante = 0;
uniform vec3 palline[8];
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	for (int i = 0; i < quante; i++) {
		COLOR.a *= smoothstep(palline[i].z - 1.0, palline[i].z + 1.0, distance(p, palline[i].xy));
	}
}
"""

var _palline: Callable = Callable()
var _nodi := {}
var _scene: Array = []
var _per_tipo := {}
var _shader: Shader = null
var _orologio := 0.0
var _serve_palline := false
var _conta_script: Callable = Callable()        # dà il dizionario "nome Sub -> quante volte chiamata" dello script del tavolo
var _valuta: Callable = Callable()              # risponde a un'espressione dello script del tavolo
var _quando := {}                               # espressioni ascoltate -> ultimo valore visto (null = mai letto)
var _quando_giro := 0
var _quando_attesa := 0.0
const QUANDO_OGNI := 0.25                       # ogni espressione viene chiesta circa 4 volte al secondo, una per fotogramma
var _sub_viste := {}                            # Sub ascoltate dalle scene -> ultimo conteggio visto (-1 = mai letto)

## Eventi di tipo "script" (id = nome della Sub, es. GateRampL_Hit): servono per i pezzi che nell'editor non esistono e conosce solo lo script.
## Evento "quando": id = espressione dello script; parte se il valore sale (falso -> vero, o un conteggio che cresce).
func valuta_script(valuta: Callable) -> void:
	_valuta = valuta
	for e in _quando:
		_quando[e] = null

func _ascolta_quando(delta: float) -> void:
	_quando_attesa -= delta
	if _quando_attesa > 0.0:
		return
	_quando_attesa += QUANDO_OGNI / _quando.size()
	_quando_attesa = maxf(_quando_attesa, 0.0)
	var espressioni := _quando.keys()
	_quando_giro = (_quando_giro + 1) % espressioni.size()
	var e: String = espressioni[_quando_giro]
	var r = _valuta.call(e)
	if r == null or str(r) == "":
		return
	var testo := str(r).to_lower()
	var ora := 1.0 if testo in ["-1", "true"] else (0.0 if testo == "false" else testo.to_float())
	var prima = _quando[e]
	_quando[e] = ora
	if prima != null and ora > float(prima):
		evento("quando", e, Vector2.ZERO)

func conta_script(conta: Callable) -> void:
	_conta_script = conta
	for nome in _sub_viste:
		_sub_viste[nome] = -1

func _ascolta_script() -> void:
	var conta = _conta_script.call()
	if typeof(conta) != TYPE_DICTIONARY:
		return
	for nome in _sub_viste:
		var ora := int(conta.get(nome, 0))
		var prima := int(_sub_viste[nome])
		_sub_viste[nome] = ora
		if prima >= 0 and ora > prima:
			evento("script", nome, Vector2.ZERO)

## Legge scene.json e crea uno Sprite2D per scena. Restituisce quante scene ha creato.
func prepara(percorso: String, palline: Callable) -> int:
	_palline = palline
	_nodi.clear()
	_scene.clear()
	_per_tipo.clear()
	_sub_viste.clear()
	_quando.clear()
	_orologio = 0.0
	_serve_palline = false
	_shader = null
	if not FileAccess.file_exists(percorso):
		return 0
	var testo := FileAccess.get_file_as_string(percorso)
	var dato = JSON.parse_string(testo)
	if typeof(dato) != TYPE_DICTIONARY or not dato.has("scene") or typeof(dato["scene"]) != TYPE_ARRAY:
		return 0
	var base := percorso.get_base_dir()
	var immagini := {}
	var creati := 0
	for voce in dato["scene"]:
		if typeof(voce) != TYPE_DICTIONARY:
			continue
		var sc: Dictionary = voce
		var nome := str(sc.get("nome", ""))
		var foglio := str(sc.get("foglio", ""))
		if foglio == "":
			push_warning("scene.json: scena '%s' senza foglio" % nome)
			continue
		var rq_ar = sc.get("riquadro", [])
		if not (rq_ar is Array) or (rq_ar as Array).size() < 2:
			push_warning("scene.json: scena '%s' senza riquadro valido" % nome)
			continue
		var rq := Vector2(float(rq_ar[0]), float(rq_ar[1]))
		if rq.x <= 0.0 or rq.y <= 0.0:
			push_warning("scene.json: scena '%s' con riquadro <= 0" % nome)
			continue
		var percorso_foglio := foglio
		if not (foglio.begins_with("res://") or foglio.begins_with("user://") or foglio.begins_with("/")):
			percorso_foglio = base.path_join(foglio)
		if not immagini.has(percorso_foglio):
			var img: Image = null
			if FileAccess.file_exists(percorso_foglio):
				img = Image.load_from_file(percorso_foglio)
			if img != null:
				Barra.passo("foglio")
			if img == null or img.is_empty():
				immagini[percorso_foglio] = null
			else:
				immagini[percorso_foglio] = {"tex": ImageTexture.create_from_image(img), "dim": Vector2i(img.get_width(), img.get_height())}
		var foglia = immagini[percorso_foglio]
		if foglia == null:
			push_warning("scene.json: scena '%s' con foglio mancante o illeggibile: %s" % [nome, percorso_foglio])
			continue
		var dim: Vector2i = foglia["dim"]
		if rq.x > float(dim.x) or rq.y > float(dim.y):
			push_warning("scene.json: scena '%s' con riquadro piu' grande del foglio" % nome)
			continue
		var centro := Vector2.ZERO
		var cen = sc.get("centro", [])
		if cen is Array and (cen as Array).size() >= 2:
			centro = Vector2(float(cen[0]), float(cen[1]))
		var scala := float(sc.get("scala", 1.0))
		var sprite := Sprite2D.new()
		sprite.texture = foglia["tex"]
		sprite.centered = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.hframes = int(float(dim.x) / rq.x)
		sprite.vframes = int(float(dim.y) / rq.y)
		sprite.position = centro
		sprite.scale = Vector2.ONE * scala
		var sotto := str(sc.get("livello", "sopra")) == "sotto"
		sprite.z_index = 0 if sotto else 1
		var mat: ShaderMaterial = null
		if sotto:
			if _shader == null:
				_shader = Shader.new()
				_shader.code = CODICE_SHADER
			mat = ShaderMaterial.new()
			mat.shader = _shader
			sprite.material = mat
		add_child(sprite)
		var serie := {}
		var sr = sc.get("serie", {})
		if sr is Dictionary:
			for chiave in sr:
				var s = sr[chiave]
				if typeof(s) != TYPE_DICTIONARY:
					continue
				var quanti := int(s.get("quanti", 0))
				if quanti <= 0:
					continue
				serie[str(chiave)] = {"primo": int(s.get("primo", 0)), "quanti": quanti, "al_secondo": float(s.get("al_secondo", 0.0))}
		var riposo := str(sc.get("riposo", ""))
		if riposo != "" and not serie.has(riposo):
			riposo = ""
		var segue = null
		if typeof(sc.get("segue")) == TYPE_DICTIONARY:
			var sg: Dictionary = sc["segue"]
			var rg = sg.get("raggio", [])
			if rg is Array and (rg as Array).size() >= 2:
				segue = {"raggio": Vector2(float(rg[0]), float(rg[1])), "distanza": float(sg.get("distanza", 0.0)), "velocita": float(sg.get("velocita", 0.0))}
		var guarda = null
		if typeof(sc.get("guarda")) == TYPE_DICTIONARY and int(sc["guarda"].get("quanti", 0)) > 1:
			guarda = {"primo": int(sc["guarda"].get("primo", 0)), "quanti": int(sc["guarda"]["quanti"]), "ora": -1.0}
		var valore = null
		if typeof(sc.get("valore")) == TYPE_DICTIONARY and int(sc["valore"].get("quanti", 0)) > 0:
			valore = {"id": str(sc["valore"].get("id", "")), "primo": int(sc["valore"].get("primo", 0)), "quanti": int(sc["valore"]["quanti"])}
			_quando[valore["id"]] = null
		if segue != null or sotto or guarda != null:
			_serve_palline = true
		var stato := {
			"nodo": sprite, "centro": centro, "scala": scala, "riquadro": rq,
			"serie": serie, "riposo": riposo,
			"corrente": riposo, "ciclica": riposo != "", "tempo": 0.0,
			"segue": segue, "guarda": guarda, "valore": valore, "mat": mat, "ultime_palline": 0,
			"giro": 0,          # quanti finali già visti
			"tacca": -1,        # serie "a tacche": fotogramma a cui fermarsi e restare (-1 = serie normale)
		}
		if sc.has("eventi") and sc["eventi"] is Array:
			for ev in sc["eventi"]:
				if typeof(ev) != TYPE_DICTIONARY or not ev.has("tipo"):
					continue
				var tipo := str(ev["tipo"])
				var ev_stato := {
					"serie": str(ev.get("serie", "")),
					"ha_id": ev.has("id"),
					"id": str(ev.get("id", "")).to_lower(),
					"pausa": float(ev.get("pausa", 0.0)),
					"ultimo": -1.0,
					"passo": int(ev.get("passo", 0)),
					"alla_fine": ev["alla_fine"] if ev.get("alla_fine") is Array else [str(ev.get("alla_fine", ""))],   # più finali = uno per volta, a turno
				}
				if tipo == "script" and ev.has("id"):
					_sub_viste[str(ev["id"])] = -1
				if tipo == "quando" and ev.has("id"):
					_quando[str(ev["id"])] = null
				if not _per_tipo.has(tipo):
					_per_tipo[tipo] = []
				_per_tipo[tipo].append([stato, ev_stato])
		_scene.append(stato)
		_nodi[nome] = sprite
		creati += 1
		_aggiorna(stato, 0.0)
	return creati

## Sprite della scena con quel nome (null se non c'e').
func nodo(nome: String) -> Sprite2D:
	return _nodi.get(nome, null)

## Evento del tavolo: per ogni scena la prima voce che combacia fa partire la sua serie dal primo fotogramma.
func evento(tipo: String, id: String, _pos: Vector2) -> void:
	if not _per_tipo.has(tipo):
		return
	var fatte: Array = []
	var id_min := id.to_lower()
	for coppia in _per_tipo[tipo]:
		var st: Dictionary = coppia[0]
		if fatte.has(st["nodo"]):
			continue
		var voce: Dictionary = coppia[1]
		if bool(voce["ha_id"]) and str(voce["id"]) != id_min:
			continue
		fatte.append(st["nodo"])
		var nome_serie := str(voce["serie"])
		var serie: Dictionary = st["serie"]
		if not serie.has(nome_serie):
			continue
		var ultimo := float(voce["ultimo"])
		var pausa := float(voce["pausa"])
		if ultimo >= 0.0 and _orologio - ultimo < pausa:
			continue
		voce["ultimo"] = _orologio
		var da := 0
		if int(voce["passo"]) > 0:
			# a tacche: ogni evento fa avanzare di "passo" fotogrammi e lì si resta; finite le tacche parte la serie "alla_fine"
			if int(st["tacca"]) < 0 and not bool(st["ciclica"]) and str(st["corrente"]) != "":
				continue        # il finale non si interrompe
			da = maxi(int(st["tacca"]), 0)
			st["tacca"] = da + int(voce["passo"])
			if int(st["tacca"]) >= int(serie[nome_serie]["quanti"]):
				st["tacca"] = -1
				da = 0
				var finali: Array = voce["alla_fine"]
				nome_serie = "" if finali.is_empty() else str(finali[int(st["giro"]) % finali.size()])
				st["giro"] = int(st["giro"]) + 1
				if not serie.has(nome_serie):
					nome_serie = str(st["riposo"])
		else:
			st["tacca"] = -1
		st["corrente"] = nome_serie
		st["ciclica"] = nome_serie != "" and nome_serie == str(st["riposo"])
		st["tempo"] = 0.0 if da == 0 else (float(da) + 0.001) / maxf(float(serie[nome_serie]["al_secondo"]), 0.001)

## Fa scorrere l'orologio e aggiorna fotogrammi, inseguimenti e buchi nello shader.
func avanza(delta: float) -> void:
	_orologio += delta
	if not _sub_viste.is_empty() and _conta_script.is_valid():
		_ascolta_script()
	if not _quando.is_empty() and _valuta.is_valid():
		_ascolta_quando(delta)
	var palline_ora: Array = []
	if _serve_palline and _palline.is_valid():
		var r = _palline.call()
		if r is Array:
			palline_ora = r
	for st in _scene:
		_aggiorna(st, delta)
		var sprite: Sprite2D = st["nodo"]
		if bool(st["ciclica"]):
			if st["guarda"] != null:
				_guarda(st, sprite, palline_ora, delta)
			if st["valore"] != null:
				_valore(st, sprite)
		if st["segue"] != null:
			_segue(st, sprite, palline_ora, delta)
		if st["mat"] != null:
			_buche(st, sprite, palline_ora)

func _process(delta: float) -> void:
	avanza(delta)

func _aggiorna(st: Dictionary, delta: float) -> void:
	var sprite: Sprite2D = st["nodo"]
	var corrente := str(st["corrente"])
	var visibile := false
	var frame := 0
	if corrente != "":
		st["tempo"] = float(st["tempo"]) + delta
		var serie: Dictionary = st["serie"]
		var s: Dictionary = serie[corrente]
		var quanti := int(s["quanti"])
		var indice := int(float(st["tempo"]) * float(s["al_secondo"]))
		if int(st["tacca"]) >= 0:
			indice = mini(indice, int(st["tacca"]))
		if bool(st["ciclica"]):
			frame = int(s["primo"]) + (indice % quanti)
			visibile = true
		elif indice >= quanti:
			var riposo := str(st["riposo"])
			if riposo != "":
				st["corrente"] = riposo
				st["ciclica"] = true
				st["tempo"] = 0.0
				var sr: Dictionary = serie[riposo]
				frame = int(sr["primo"])
				visibile = true
			else:
				st["corrente"] = ""
				st["tempo"] = 0.0
		else:
			frame = int(s["primo"]) + indice
			visibile = true
	if sprite.frame != frame:
		sprite.frame = frame
	if sprite.visible != visibile:
		sprite.visible = visibile

func _segue(st: Dictionary, sprite: Sprite2D, palline_ora: Array, delta: float) -> void:
	var centro: Vector2 = st["centro"]
	var sg: Dictionary = st["segue"]
	var spost := Vector2.ZERO
	var migliore := -1.0
	var d_vicino := Vector2.ZERO
	for b in palline_ora:
		if typeof(b) != TYPE_VECTOR3:
			continue
		var d := Vector2(b.x, b.y) - centro
		var distanza := d.length()
		if migliore < 0.0 or distanza < migliore:
			migliore = distanza
			d_vicino = d
	if migliore >= 0.0 and d_vicino.length() > 0.0:
		var dist_r := float(sg["distanza"])
		var fattore := 1.0 if dist_r <= 0.0 else minf(1.0, migliore / dist_r)
		spost = d_vicino.normalized() * (sg["raggio"] as Vector2) * fattore
	sprite.position = sprite.position.move_toward(centro + spost, float(sg["velocita"]) * delta)

## Gira verso la pallina piu' vicina, al massimo 8 fotogrammi al secondo; senza palline torna in avanti.
func _guarda(st: Dictionary, sprite: Sprite2D, palline_ora: Array, delta: float) -> void:
	var g: Dictionary = st["guarda"]
	var ultimo := float(int(g["quanti"]) - 1)
	var meta := ultimo * 0.5
	var vicino := INF
	for b in palline_ora:
		if typeof(b) != TYPE_VECTOR3:
			continue
		var d := Vector2(b.x, b.y) - (st["centro"] as Vector2)
		if d.length() < vicino:
			vicino = d.length()
			var gradi := rad_to_deg(atan2(-d.y, d.x))                # 180 = sinistra, 90 = su, 0 = destra
			if gradi < 0.0:
				gradi = 180.0 if d.x < 0.0 else 0.0
			meta = (180.0 - gradi) / 180.0 * ultimo
	g["ora"] = meta if float(g["ora"]) < 0.0 else move_toward(float(g["ora"]), meta, 8.0 * delta)
	sprite.frame = int(g["primo"]) + roundi(float(g["ora"]))

func _valore(st: Dictionary, sprite: Sprite2D) -> void:
	var v: Dictionary = st["valore"]
	var letto = _quando.get(v["id"])
	sprite.frame = int(v["primo"]) + (0 if letto == null else clampi(int(letto), 0, int(v["quanti"]) - 1))

func _buche(st: Dictionary, sprite: Sprite2D, palline_ora: Array) -> void:
	var mat: ShaderMaterial = st["mat"]
	var scala := float(st["scala"])
	if scala <= 0.0:
		scala = 1.0
	var meta: Vector2 = (st["riquadro"] as Vector2) * 0.5
	var trovate := PackedVector3Array()
	var n := 0
	for b in palline_ora:
		if typeof(b) != TYPE_VECTOR3 or n >= 8:
			continue
		var raggio_local := float(b.z) / scala
		var locale := (Vector2(b.x, b.y) - sprite.position) / scala
		if absf(locale.x) > meta.x + raggio_local or absf(locale.y) > meta.y + raggio_local:
			continue
		trovate.append(Vector3(locale.x, locale.y, raggio_local))
		n += 1
	if n == 0 and int(st["ultime_palline"]) == 0:
		return
	var tutte := PackedVector3Array()
	tutte.resize(8)
	for i in n:
		tutte[i] = trovate[i]
	mat.set_shader_parameter("palline", tutte)
	mat.set_shader_parameter("quante", n)
	st["ultime_palline"] = n
