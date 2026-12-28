# SPDX-License-Identifier: GPL-3.0-or-later
## Fotografo della cottura PRO (MP5): scena 3D nascosta in un SubViewport, scatta dall'alto (stessa proiezione di
## CameraPro) coi materiali VPX e ridà l'immagine 2D. Il 3D non resta mai acceso.
@tool
class_name FotografoPro
extends Node

const SCALA := 0.01

## nome materiale -> dizionario materiale VPX
var materiali: Dictionary = {}
## nome immagine -> Texture2D
var immagini: Dictionary = {}

var _vp: SubViewport
var _cx := 0.0
var _cy := 0.0
var _cz := 0.0
var _w := 0
var _h := 0
var _avvisato := false
var _scena: Dictionary = {}
var _cam3: Camera3D
var _px_vicino := 0.0       # quanto è grande un pixel dell'immagine sul piano vicino della telecamera
var _vicino := 0.0
var _lontano := 0.0
var _materiali_pronti: Dictionary = {}
var _trasparenti: Dictionary = {}
var _scala_px := 0.0
## Riempito da `copri`: ciò che del tavolo fermo sta davanti ai pezzi mobili. Una forma con «libera» vero non lo guarda.
var _copertura: Dictionary = {}


## I valori di luce di un tavolo VPX (table.json), come Renderer::SetupShaders.
static func luce_tavolo(tavola: Dictionary) -> Dictionary:
	var g := float(tavola.get("global_emission_scale", 1.0))
	var r := float(tavola.get("right", 952.0))
	var b := float(tavola.get("bottom", 2162.0))
	var z := float(tavola.get("light_height", 1000.0))
	return {
		"amb_forza": float(tavola.get("env_emission_scale", 2.0)) * g,
		"luce_ambiente": MaterialiPro._vettore(int(tavola.get("light_ambient", 0))) * g,
		"luce_colore": MaterialiPro._vettore(int(tavola.get("light_emission", 0))) * float(tavola.get("light_emission_scale", 1.0)) * g,
		"luce_1": Vector3(r * 0.5, b / 3.0, z),
		"luce_2": Vector3(r * 0.5, b * 2.0 / 3.0, z),
		"luce_portata": float(tavola.get("light_range", 1000000.0)),
		"tono": int(tavola.get("tonemapper", 1)),
		"esposizione": float(tavola.get("exposure", 1.0)),
	}


## Costruisce la scena 3D nascosta secondo la telecamera data. luce = luce_tavolo(...) (vuota: solo l'ambiente);
## riflessi = immagine a 360 gradi del tavolo (null: la nostra, disegnata a codice).
func prepara(camera: CameraPro, luce: Dictionary = {}, riflessi: Image = null) -> void:
	_cx = camera.cx
	_cy = camera.cy
	_cz = camera.cz
	_w = camera.w_px
	_h = camera.h_px
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(_w * 2, _h * 2)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var amb := MaterialiPro.ambiente(riflessi if riflessi != null else _riflessi_nostri())
	_scena = luce.duplicate()
	_scena["amb_nitido"] = amb["nitido"]
	_scena["amb_lobi"] = amb["lobi"]
	_scena["amb_diffuso"] = amb["diffuso"]
	_scena["occhio"] = Vector3(camera.cx, camera.cy, camera.cz)
	_scena["centro"] = Vector2(camera.cx, camera.cy)

	var near := (camera.cz - 3000.0) * SCALA
	var far := (camera.cz + 3000.0) * SCALA
	var cam3 := Camera3D.new()
	cam3.keep_aspect = Camera3D.KEEP_HEIGHT
	var fov := rad_to_deg(2.0 * atan(camera.h_px * 0.5 / (camera.k * camera.cz)))
	if fov < 1.0:
		cam3.projection = Camera3D.PROJECTION_FRUSTUM
		cam3.set_frustum(near * camera.h_px / (camera.k * camera.cz), Vector2.ZERO, near, far)
	else:
		cam3.fov = fov
		cam3.near = near
		cam3.far = far
	cam3.transform = Transform3D(
		Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)),
		Vector3(0, camera.cz * SCALA, 0))
	cam3.current = true
	_vp.add_child(cam3)
	_cam3 = cam3
	_px_vicino = near / (camera.k * camera.cz)
	_vicino = near
	_lontano = far
	_materiali_pronti.clear()
	_scala_px = camera.k * camera.cz


## Ambiente disegnato a codice per i riflessi: soffitto chiaro con due strisce di luce, pavimento scuro.
static func _riflessi_nostri() -> Image:
	var img := Image.create(256, 128, false, Image.FORMAT_RGBF)
	for y in 128:
		var alto := 1.0 - float(y) / 127.0
		var base := lerpf(0.08, 0.7, smoothstep(0.35, 1.0, alto))
		for x in 256:
			var striscia := 1.4 if (alto > 0.6 and alto < 0.72 and (x % 128) > 24 and (x % 128) < 88) else 0.0
			var v := base + striscia
			img.set_pixel(x, y, Color(v, v, v))
	return img


## Scatta tutto il tavolo: pezzi = [{"forme": Array}]. Ridà l'immagine 2D (o null senza scheda video).
func scatta(pezzi: Array) -> Image:
	return scatta_riquadro(pezzi, Rect2i(0, 0, _w, _h))


## La stessa immagine di `scatta`, ma solo dentro il riquadro (in pixel): serve ai pezzi mobili, che si fotografano uno
## alla volta. La telecamera resta ferma e si sposta solo il suo tronco, così la prospettiva è quella del tavolo intero.
func scatta_riquadro(pezzi: Array, riquadro: Rect2i) -> Image:
	if DisplayServer.get_name() == "headless":
		if not _avvisato:
			_avvisato = true
			push_warning("FotografoPro: senza scheda video (headless) non si scatta")
		return null
	if _vp == null or riquadro.size.x <= 0 or riquadro.size.y <= 0:
		return null
	_vp.size = riquadro.size * 2
	var c := Vector2(riquadro.position) + Vector2(riquadro.size) * 0.5 - Vector2(_w, _h) * 0.5
	_cam3.projection = Camera3D.PROJECTION_FRUSTUM
	_cam3.set_frustum(riquadro.size.y * _px_vicino, Vector2(c.x, -c.y) * _px_vicino, _vicino, _lontano)
	var nodi: Array[MeshInstance3D] = []
	for p in pezzi:
		var d: Dictionary = p
		for f in d.get("forme", []):
			var forma: Dictionary = f
			var mesh := _mesh(forma)
			if mesh == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = forma["pronto"] if forma.has("pronto") else _materiale(forma)
			mi.sorting_offset = -float(forma.get("ordine", 0.0)) * SCALA     # depth_bias: più è alto, prima si disegna
			_vp.add_child(mi)
			nodi.append(mi)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	# il disegno è immediato (niente attesa di due fotogrammi a scatto), quindi le posizioni si aggiornano a mano
	for n in nodi:
		n.force_update_transform()
	_cam3.force_update_transform()
	RenderingServer.force_draw(false)
	var img: Image = _vp.get_texture().get_image()
	for n in nodi:
		n.free()
	nodi.clear()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	# 28/12/2026, measured: over a transparent background the viewport gives colours ALREADY multiplied by alpha, so they
	# are not multiplied again. The reduction is exactly 2:1: the average of 4 pixels (Lanczos left a halo on the edges).
	img.shrink_x2()
	_ridividi_alfa(img)
	return img


## Da qui in poi le forme si fotografano come se il tavolo fermo fosse lì davanti: opaca e tutto = distanze (come
## distanza.bin) dei soli pezzi pieni e di tutti; plastiche = immagine premoltiplicata dei soli pezzi trasparenti.
func copri(opaca: PackedFloat32Array, tutto: PackedFloat32Array, plastiche: Image) -> void:
	_copertura = {
		"coperto": true,
		"dist_opaca": ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_RF, opaca.to_byte_array())),
		"dist_tutto": ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_RF, tutto.to_byte_array())),
		"velo": ImageTexture.create_from_image(plastiche),
		"foto_misura": Vector2(_w, _h),
		"foto_scala": _scala_px,
	}
	_materiali_pronti.clear()


## Che cosa si fotografa da qui in poi: 0 il tavolo come si vede; 1 la luce prima delle curve dei toni, scritta come
## c / (1 + c) (serve a sommarci le lampade); 2 quanta luce da sotto lascia passare ogni punto;
## 3 come 0, senza i punti del tutto pieni.
func modo(quale: int) -> void:
	_scena["foto_modo"] = quale
	_materiali_pronti.clear()


## Vero se la forma lascia vedere ciò che ha dietro (tenuto da parte: vedi _materiale).
func trasparente(forma: Dictionary) -> bool:
	var chiave := [str(forma.get("materiale", "")), str(forma.get("immagine", "")), forma.get("alfa", 1.0)]
	if not _trasparenti.has(chiave):
		var md: Dictionary = materiali.get(chiave[0], {})
		_trasparenti[chiave] = MaterialiPro.trasparente(md, immagini.get(chiave[1] if chiave[1] != "" else str(md.get("image", "")), null), float(chiave[2]))
	return _trasparenti[chiave]


## Vero se la forma, pur trasparente, può avere punti del tutto pieni (per esempio dove la sua immagine è piena).
func puo_essere_piena(forma: Dictionary) -> bool:
	var md: Dictionary = materiali.get(str(forma.get("materiale", "")), {})
	return float(md.get("opacity", 1.0)) * float(forma.get("alfa", 1.0)) > 0.99


## Vero se l'immagine della forma ha punti che la soglia di trasparenza taglia via.
func bucata(forma: Dictionary) -> bool:
	var md: Dictionary = materiali.get(str(forma.get("materiale", "")), {})
	var nome := str(forma.get("immagine", ""))
	var tx: Texture2D = immagini.get(nome if nome != "" else str(md.get("image", "")), null)
	if tx == null or float(tx.get_meta("soglia", -1.0)) < 0.0:
		return false
	if not tx.has_meta("con_alfa"):
		tx.set_meta("con_alfa", tx.get_image().detect_alpha() != Image.ALPHA_NONE)
	return tx.get_meta("con_alfa")


## Materiale di una forma. Si tiene da parte: guardare la trasparenza di un'immagine grande a ogni scatto costa troppo.
func _materiale(forma: Dictionary) -> ShaderMaterial:
	var nome := str(forma.get("materiale", ""))
	var md: Dictionary = materiali.get(nome, {})
	var nome_img := str(forma.get("immagine", ""))
	if nome_img == "":
		nome_img = str(md.get("image", ""))
	var immagine: Texture2D = immagini.get(nome_img, null)
	var chiave := [md, immagine, forma.get("luce_spenta", 0.0), forma.get("tinta", 0xFFFFFF), forma.get("alfa", 1.0), forma.get("somma", false), forma.get("libera", false), forma.get("luce_sotto", 1.0), forma.get("dritte", false), forma.get("copre", true), forma.get("ferma", false), forma.get("piano_di_gioco", false)]
	if not _materiali_pronti.has(chiave):
		var scena := _scena
		if not _copertura.is_empty() and not bool(forma.get("libera", false)):
			scena = _scena.merged(_copertura)
		_materiali_pronti[chiave] = MaterialiPro.crea(md, immagine, scena, forma)
	return _materiali_pronti[chiave]


## La pallina (centro e raggio in unità del tavolo), con la sua immagine riflessa e il tavolo finito sotto.
## come = {immagine, graffi: Texture2D o null, sferica: bool, riflesso: float}
func scatta_palla(centro: Vector3, raggio: float, fondo: Image, come: Dictionary, riquadro: Rect2i) -> Image:
	var sfera := SphereMesh.new()
	sfera.radial_segments = 96
	sfera.rings = 48
	var a := sfera.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = centro + v[i] * (raggio / sfera.radius)
	var im: Image = fondo.duplicate()
	im.generate_mipmaps()
	var scena := _scena.merged({"palla": true, "palla_dove": Vector4(centro.x, centro.y, centro.z, raggio),
		"palla_sferica": bool(come.get("sferica", true)), "palla_con_immagine": come.get("immagine") != null,
		"palla_lineare": come.get("immagine") != null and not (come["immagine"].get_image().get_format() in [Image.FORMAT_L8, Image.FORMAT_LA8, Image.FORMAT_RGB8, Image.FORMAT_RGBA8]),
		"palla_con_graffi": come.get("graffi") != null, "palla_riflesso": clampf(float(come.get("riflesso", 1.0)), 0.0, 1.0),
		"graffi": come.get("graffi"), "piano": ImageTexture.create_from_image(im),
		"foto_misura": Vector2(_w, _h), "foto_scala": _scala_px})
	var mat := MaterialiPro.crea({"roughness": 0.8}, come.get("immagine"), scena)
	return scatta_riquadro([{"forme": [{"vertici": v, "normali": n, "indici": a[Mesh.ARRAY_INDEX], "pronto": mat}]}], riquadro)


## Riquadro non trasparente allargato di 1 pixel e tagliato all'immagine.
static func ritaglia(img: Image) -> Dictionary:
	if img == null:
		return {"immagine": img, "x": 0, "y": 0, "w": 0, "h": 0}
	var r := img.get_used_rect()
	if r.size.x <= 0 or r.size.y <= 0:
		return {"immagine": img, "x": 0, "y": 0, "w": 0, "h": 0}
	var x := maxi(r.position.x - 1, 0)
	var y := maxi(r.position.y - 1, 0)
	var x2 := mini(r.position.x + r.size.x + 1, img.get_width())
	var y2 := mini(r.position.y + r.size.y + 1, img.get_height())
	return {"immagine": img, "x": x, "y": y, "w": x2 - x, "h": y2 - y}


## Libera la scena 3D.
func chiudi() -> void:
	if _vp != null and is_instance_valid(_vp):
		if _vp.get_parent() != null:
			_vp.get_parent().remove_child(_vp)
		_vp.queue_free()
	_vp = null


func _mesh(f: Dictionary) -> ArrayMesh:
	var vertici: PackedVector3Array = f.get("vertici", PackedVector3Array())
	var indici: PackedInt32Array = f.get("indici", PackedInt32Array())
	if vertici.is_empty() or indici.is_empty():
		return null
	var normali: PackedVector3Array = f.get("normali", PackedVector3Array())
	var uv: PackedVector2Array = f.get("uv", PackedVector2Array())
	var nv := vertici.size()
	var v := PackedVector3Array()
	v.resize(nv)
	var n := PackedVector3Array()
	n.resize(nv)
	for i in range(nv):
		var p: Vector3 = vertici[i]
		v[i] = Vector3(p.x - _cx, p.z, p.y - _cy) * SCALA
		if i < normali.size():
			var nn: Vector3 = normali[i]
			n[i] = Vector3(nn.x, nn.z, nn.y).normalized()
		else:
			n[i] = Vector3.UP
	if uv.size() != nv:
		var u2 := PackedVector2Array()
		u2.resize(nv)
		uv = u2
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indici
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Dopo il rimpicciolimento su immagine premoltiplicata: ridivide il colore per l'alfa dove alfa > 0.
func _ridividi_alfa(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var d := img.get_data()
	var n := w * h
	var i := 0
	while i < n:
		var a := d[i * 4 + 3]
		if a > 0 and a < 255:
			var f := 255.0 / float(a)
			d[i * 4] = mini(int(float(d[i * 4]) * f + 0.5), 255)
			d[i * 4 + 1] = mini(int(float(d[i * 4 + 1]) * f + 0.5), 255)
			d[i * 4 + 2] = mini(int(float(d[i * 4 + 2]) * f + 0.5), 255)
		i += 1
	img.set_data(w, h, false, Image.FORMAT_RGBA8, d)
