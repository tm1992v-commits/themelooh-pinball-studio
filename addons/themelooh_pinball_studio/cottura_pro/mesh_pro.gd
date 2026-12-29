# SPDX-License-Identifier: GPL-3.0-or-later
## Mesh delle primitive VPX (MP8a): legge il GLB del pacchetto come VUPIICS Mesh::LoadGLB (math/MeshGLTF.cpp) e
## restituisce posizioni, normali, uv e indici in unità VPX; riscrive una mesh in un GLB minimo e legge file OBJ.
## I byte si prendono dallo stato grezzo di GLTFState (JSON, buffer, accessor, bufferView): la Mesh che Godot
## genera comprime i vertici (posizioni quantizzate) e non darebbe i valori esatti di VUPIICS.
@tool
class_name MeshPro
extends RefCounted

## metri del GLB -> unità VPX (pollici * 50 / 1.0625), come VUPIICS Mesh::LoadGLB
const VPU_PER_METRO := 50.0 / (0.0254 * 1.0625)


## stesso nome file di VUPIICS JSONSerializer::SanitizeFileName (caratteri non validi -> «_», niente punti o spazi
## in fondo, «_» se vuoto)
static func _sanitize_file_name(nome: String) -> String:
	var r := ""
	for i in nome.length():
		var c := nome.unicode_at(i)
		var cattivo := c < 0x20 or c == 47 or c == 92 or c == 58 or c == 42 or c == 63 or c == 34 or c == 60 or c == 62 or c == 124
		r += "_" if cattivo else char(c)
	while r != "" and (r.ends_with(".") or r.ends_with(" ")):
		r = r.substr(0, r.length() - 1)
	if r == "" or r == "." or r == "..":
		r = "_"
	return r


## file della mesh di una primitiva: p["mesh"] se c'è e non è vuoto, altrimenti meshes/<nome ripulito>.glb
static func percorso(pack_dir: String, p: Dictionary) -> String:
	var rel := ""
	if p.get("mesh", null) is String:
		rel = p["mesh"]
	if rel == "":
		var nome := ""
		if p.get("name", null) is String:
			nome = p["name"]
		rel = "meshes/" + _sanitize_file_name(nome) + ".glb"
	return pack_dir.path_join(rel)


## true se il file è un GLB di versione 2 (testa «glTF», versione 2, lunghezza dichiarata = lunghezza del file):
## serve a non far stampare errori a Godot quando il file è rotto.
static func _glb_valido(per: String) -> bool:
	var f := FileAccess.open(per, FileAccess.READ)
	if f == null:
		return false
	var lunga := f.get_length()
	if lunga < 20:
		f.close()
		return false
	var h := f.get_buffer(12)
	f.close()
	if h.size() < 12:
		return false
	return h.decode_u32(0) == 0x46546C67 and h.decode_u32(4) == 2 and int(h.decode_u32(8)) == lunga


## Valori float di un accessor (componentType FLOAT = 5126), «componenti» per elemento, letti col byteStride del
## bufferView. Vuoto se l'accessor non si legge.
static func _accessor(accs: Array, bvs: Array, buffers: Array, indice: int, componenti: int) -> PackedFloat32Array:
	var vuoto := PackedFloat32Array()
	if indice < 0 or indice >= accs.size():
		return vuoto
	var a = accs[indice]
	if not a is Dictionary or int(a.get("componentType", 0)) != 5126:
		return vuoto
	var n := int(a.get("count", 0))
	var bi := int(a.get("bufferView", -1))
	if n <= 0 or bi < 0 or bi >= bvs.size():
		return vuoto
	var bv = bvs[bi]
	if not bv is Dictionary:
		return vuoto
	var bufi := int(bv.get("buffer", 0))
	if bufi < 0 or bufi >= buffers.size():
		return vuoto
	var buf: PackedByteArray = buffers[bufi]
	var base := int(bv.get("byteOffset", 0)) + int(a.get("byteOffset", 0))
	var dim := componenti * 4
	var passo := int(bv.get("byteStride", 0))
	if passo <= 0:
		passo = dim
	if passo < dim or base + (n - 1) * passo + dim > buf.size():
		return vuoto
	var fuori := PackedFloat32Array()
	fuori.resize(n * componenti)
	for i in n:
		var o := base + i * passo
		for k in componenti:
			fuori[i * componenti + k] = buf.decode_float(o + k * 4)
	return fuori


## Legge la mesh di una primitiva del pacchetto: {} se il file non c'è o non si legge. Come _mesh_da_glb
## (tools/confronta_forme_vupiics.gd): primo primitivo a triangoli, posizioni in unità VPX con assi (x, z, y) e
## verso dei triangoli invertito; normali con la stessa conversione degli assi senza scala e normalizzate
## ((0,0,1) se lunghezza zero), uv (u, 1 - v). Attributi assenti: normali (0,0,1), uv zero.
static func leggi(pack_dir: String, p: Dictionary) -> Dictionary:
	var per := percorso(pack_dir, p)
	if not FileAccess.file_exists(per) or not _glb_valido(per):
		return {}
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(per, st) != OK:
		return {}
	var j = st.get_json()
	if not j is Dictionary:
		return {}
	var accs = j.get("accessors", [])
	var bvs = j.get("bufferViews", [])
	if not accs is Array or not bvs is Array:
		return {}
	var buffers: Array = st.get_buffers()
	# primo primitivo a triangoli, come VUPIICS Mesh::LoadGLB
	var prim: Dictionary = {}
	for m in j.get("meshes", []):
		if not m is Dictionary:
			continue
		for q in m.get("primitives", []):
			if not q is Dictionary:
				continue
			var modo := int(q.get("mode", -1))
			if prim.is_empty() and (modo == -1 or modo == 4):
				prim = q
				break
		if not prim.is_empty():
			break
	if prim.is_empty():
		return {}
	var attrs: Dictionary = prim.get("attributes", {}) if prim.get("attributes", {}) is Dictionary else {}
	# posizioni (metri -> unità VPX, assi x, z, y)
	var fp := _accessor(accs, bvs, buffers, int(attrs.get("POSITION", -1)), 3)
	if fp.is_empty() or fp.size() % 3 != 0:
		return {}
	var nv := fp.size() / 3
	var vertici := PackedVector3Array()
	vertici.resize(nv)
	for i in nv:
		vertici[i] = Vector3(fp[i * 3] * VPU_PER_METRO, fp[i * 3 + 2] * VPU_PER_METRO, fp[i * 3 + 1] * VPU_PER_METRO)
	# normali (stessa conversione degli assi, senza scala, poi normalizzate)
	var normali := PackedVector3Array()
	normali.resize(nv)
	var fnor := _accessor(accs, bvs, buffers, int(attrs.get("NORMAL", -1)), 3)
	if fnor.size() == nv * 3:
		for i in nv:
			var nn := Vector3(fnor[i * 3], fnor[i * 3 + 2], fnor[i * 3 + 1])
			normali[i] = nn.normalized() if nn.length() > 0.0 else Vector3(0.0, 0.0, 1.0)
	else:
		normali.fill(Vector3(0.0, 0.0, 1.0))
	# uv (u, 1 - v)
	var uv := PackedVector2Array()
	uv.resize(nv)
	var fuv := _accessor(accs, bvs, buffers, int(attrs.get("TEXCOORD_0", -1)), 2)
	if fuv.size() == nv * 2:
		for i in nv:
			uv[i] = Vector2(fuv[i * 2], 1.0 - fuv[i * 2 + 1])
	else:
		uv.fill(Vector2.ZERO)
	# indici (byte, unsigned short o unsigned int), con il verso invertito come VUPIICS Mesh::LoadGLB
	var idx_idx := int(prim.get("indices", -1))
	if idx_idx < 0 or idx_idx >= accs.size():
		return {}
	var ai = accs[idx_idx]
	if not ai is Dictionary:
		return {}
	var ni := int(ai.get("count", 0))
	var bi := int(ai.get("bufferView", -1))
	if ni % 3 != 0 or bi < 0 or bi >= bvs.size():
		return {}
	var vi = bvs[bi]
	if not vi is Dictionary:
		return {}
	var ct := int(ai.get("componentType", 0))
	var csize := 1 if ct == 5121 else (2 if ct == 5123 else (4 if ct == 5125 else 0))
	var ibuf_i := int(vi.get("buffer", 0))
	if csize == 0 or ibuf_i < 0 or ibuf_i >= buffers.size():
		return {}
	var ibuf: PackedByteArray = buffers[ibuf_i]
	var ibase := int(vi.get("byteOffset", 0)) + int(ai.get("byteOffset", 0))
	var istride := int(vi.get("byteStride", 0))
	if istride <= 0:
		istride = csize
	if istride < csize or ibase + (ni - 1) * istride + csize > ibuf.size():
		return {}
	var indici := PackedInt32Array()
	indici.resize(ni)
	for t in ni / 3:
		var tri := [0, 0, 0]
		for k in 3:
			var o := ibase + (t * 3 + k) * istride
			if ct == 5121:
				tri[k] = ibuf[o]
			elif ct == 5123:
				tri[k] = ibuf.decode_u16(o)
			else:
				tri[k] = ibuf.decode_u32(o)
		indici[t * 3 + 0] = tri[0]
		indici[t * 3 + 1] = tri[2]
		indici[t * 3 + 2] = tri[1]
	return {"vertici": vertici, "normali": normali, "uv": uv, "indici": indici}


## Copia di p con «mesh_dati» se p è una primitiva con use_mesh e la mesh si legge; altrimenti p stesso.
static func con_mesh(pack_dir: String, p: Dictionary) -> Dictionary:
	if str(p.get("$type", "")) != "primitive" or not bool(p.get("use_mesh", false)):
		return p
	var m := leggi(pack_dir, p)
	if m.is_empty():
		return p
	var q: Dictionary = p.duplicate(true)
	q["mesh_dati"] = m
	return q


## Scrive un GLB minimo (JSON + un buffer: posizioni, normali, uv float32, indici uint32) che «leggi» rilegge
## identico: conversione inversa esatta (assi (x, z, y) e unità VPX -> metri, uv (u, 1 - v), verso invertito).
static func scrivi(per: String, mesh: Dictionary) -> bool:
	var vv: PackedVector3Array = mesh.get("vertici", PackedVector3Array()) if mesh.get("vertici", null) is PackedVector3Array else PackedVector3Array()
	var ii: PackedInt32Array = mesh.get("indici", PackedInt32Array()) if mesh.get("indici", null) is PackedInt32Array else PackedInt32Array()
	var n := vv.size()
	var m := ii.size()
	if n <= 0 or m <= 0 or m % 3 != 0:
		return false
	var nn := PackedVector3Array()
	if mesh.get("normali", null) is PackedVector3Array and (mesh["normali"] as PackedVector3Array).size() == n:
		nn = mesh["normali"]
	else:
		nn.resize(n)
		nn.fill(Vector3(0.0, 0.0, 1.0))
	var uu := PackedVector2Array()
	if mesh.get("uv", null) is PackedVector2Array and (mesh["uv"] as PackedVector2Array).size() == n:
		uu = mesh["uv"]
	else:
		uu.resize(n)
		uu.fill(Vector2.ZERO)
	# posizioni in metri, assi (x, z, y) inversi
	var fpos := PackedFloat32Array()
	fpos.resize(n * 3)
	var fmin := Vector3(INF, INF, INF)
	var fmax := Vector3(-INF, -INF, -INF)
	for i in n:
		var g := Vector3(vv[i].x / VPU_PER_METRO, vv[i].z / VPU_PER_METRO, vv[i].y / VPU_PER_METRO)
		fpos[i * 3 + 0] = g.x
		fpos[i * 3 + 1] = g.y
		fpos[i * 3 + 2] = g.z
		fmin = Vector3(minf(fmin.x, g.x), minf(fmin.y, g.y), minf(fmin.z, g.z))
		fmax = Vector3(maxf(fmax.x, g.x), maxf(fmax.y, g.y), maxf(fmax.z, g.z))
	var fnor := PackedFloat32Array()
	fnor.resize(n * 3)
	for i in n:
		var g := Vector3(nn[i].x, nn[i].z, nn[i].y)
		g = g.normalized() if g.length() > 0.0 else Vector3(0.0, 0.0, 1.0)
		fnor[i * 3 + 0] = g.x
		fnor[i * 3 + 1] = g.y
		fnor[i * 3 + 2] = g.z
	var fuv := PackedFloat32Array()
	fuv.resize(n * 2)
	for i in n:
		fuv[i * 2 + 0] = uu[i].x
		fuv[i * 2 + 1] = 1.0 - uu[i].y
	# indici uint32, verso invertito
	var fidx := PackedInt32Array()
	fidx.resize(m)
	for t in m / 3:
		fidx[t * 3 + 0] = ii[t * 3 + 0]
		fidx[t * 3 + 1] = ii[t * 3 + 2]
		fidx[t * 3 + 2] = ii[t * 3 + 1]
	var bpos := fpos.to_byte_array()
	var bnor := fnor.to_byte_array()
	var buv := fuv.to_byte_array()
	var bidx := fidx.to_byte_array()
	var bin := PackedByteArray()
	var opos := bin.size()
	bin.append_array(bpos)
	var onor := bin.size()
	bin.append_array(bnor)
	var ouv := bin.size()
	bin.append_array(buv)
	var oidx := bin.size()
	bin.append_array(bidx)
	var totale_bin := bin.size()
	var jj := {
		"asset": {"version": "2.0", "generator": "TheMelooh Pinball Studio MeshPro"},
		"scene": 0,
		"scenes": [{"nodes": [0]}],
		"nodes": [{"mesh": 0}],
		"meshes": [{"primitives": [{
			"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2},
			"indices": 3,
			"mode": 4,
		}]}],
		"accessors": [
			{"bufferView": 0, "componentType": 5126, "count": n, "type": "VEC3",
				"min": [fmin.x, fmin.y, fmin.z], "max": [fmax.x, fmax.y, fmax.z]},
			{"bufferView": 1, "componentType": 5126, "count": n, "type": "VEC3"},
			{"bufferView": 2, "componentType": 5126, "count": n, "type": "VEC2"},
			{"bufferView": 3, "componentType": 5125, "count": m, "type": "SCALAR"},
		],
		"bufferViews": [
			{"buffer": 0, "byteOffset": opos, "byteLength": bpos.size()},
			{"buffer": 0, "byteOffset": onor, "byteLength": bnor.size()},
			{"buffer": 0, "byteOffset": ouv, "byteLength": buv.size()},
			{"buffer": 0, "byteOffset": oidx, "byteLength": bidx.size()},
		],
		"buffers": [{"byteLength": totale_bin}],
	}
	var js := JSON.stringify(jj).to_utf8_buffer()
	while js.size() % 4 != 0:
		js.append(0x20)
	while bin.size() % 4 != 0:
		bin.append(0)
	var tot := 12 + 8 + js.size() + 8 + bin.size()
	var fuori := PackedByteArray()
	var testa := PackedByteArray()
	testa.resize(12)
	testa.encode_u32(0, 0x46546C67)
	testa.encode_u32(4, 2)
	testa.encode_u32(8, tot)
	fuori.append_array(testa)
	var c0 := PackedByteArray()
	c0.resize(8)
	c0.encode_u32(0, js.size())
	c0.encode_u32(4, 0x4E4F534A)
	fuori.append_array(c0)
	fuori.append_array(js)
	var c1 := PackedByteArray()
	c1.resize(8)
	c1.encode_u32(0, bin.size())
	c1.encode_u32(4, 0x004E4942)
	fuori.append_array(c1)
	fuori.append_array(bin)
	var f := FileAccess.open(per, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(fuori)
	f.close()
	return true


## Un indice di una faccia OBJ (1 in base, negativo = dalla fine). -1 se non valido.
static func _indice_obj(s: String, quanti: int) -> int:
	if not s.is_valid_int():
		return -1
	var i := int(s)
	if i > 0:
		i -= 1
	elif i < 0:
		i = quanti + i
	else:
		return -1
	if i < 0 or i >= quanti:
		return -1
	return i


## Un elemento di «f»: «a», «a/b», «a//c», «a/b/c» -> [v, vt, vn] (0 in base, -1 se manca). [] se non valido.
static func _punto_obj(t: String, nv: int, nt: int, nn: int) -> Array:
	var pezzi := t.split("/", true)
	if pezzi.size() == 0 or pezzi.size() > 3:
		return []
	var vi := _indice_obj(pezzi[0], nv)
	if vi < 0:
		return []
	var ti := -1
	if pezzi.size() >= 2 and pezzi[1] != "":
		ti = _indice_obj(pezzi[1], nt)
		if ti < 0:
			return []
	var ni := -1
	if pezzi.size() == 3 and pezzi[2] != "":
		ni = _indice_obj(pezzi[2], nn)
		if ni < 0:
			return []
	return [vi, ti, ni]


## Normale di una faccia OBJ da usare quando almeno un punto non ha «vn»: (b - a) x (c - a) normalizzato coi primi
## tre punti non allineati nell'ordine del file; (0, 0, 1) se non ce n'è.
static func _normale_faccia(punti: Array, vs: PackedVector3Array) -> Vector3:
	for k in range(punti.size() - 2):
		var a: Vector3 = vs[int(punti[k][0])]
		var b: Vector3 = vs[int(punti[k + 1][0])]
		var c: Vector3 = vs[int(punti[k + 2][0])]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() > 1e-24:
			return n.normalized()
	return Vector3(0.0, 0.0, 1.0)


## Converte un vettore di un file OBJ destrorso negli assi di VUPIICS: unità VPX -> (x, y, -z);
## metri con y in alto (Blender) -> (x, z, y). La scala dei «v» in metri la applica da_obj.
static func _assi_obj(v: Vector3, in_metri: bool) -> Vector3:
	if in_metri:
		return Vector3(v.x, v.z, v.y)
	return Vector3(v.x, v.y, -v.z)


## Legge un file OBJ (v, vt, vn, f con triangoli, quadrati e poligoni a ventaglio, indici negativi, forme «a»,
## «a/b», «a//c», «a/b/c»): niente materiali. Assi come VUPIICS: ogni «v» e «vn» passa da _assi_obj (unità VPX:
## (x, y, -z); metri con y in alto: (x, z, y), e i soli «v» in metri moltiplicati per VPU_PER_METRO). Le facce
## senza «vn» prendono la normale della faccia calcolata sui vertici già convertiti, quindi col segno rovesciato
## (-_normale_faccia). uv con v capovolta (1 - v), verso dei triangoli invertito. {} se il file manca o non si legge.
static func da_obj(per: String, in_metri := false) -> Dictionary:
	if not FileAccess.file_exists(per):
		return {}
	var f := FileAccess.open(per, FileAccess.READ)
	if f == null:
		return {}
	var vs := PackedVector3Array()
	var ts := PackedVector2Array()
	var ns := PackedVector3Array()
	var vertici := PackedVector3Array()
	var normali := PackedVector3Array()
	var uv := PackedVector2Array()
	var indici := PackedInt32Array()
	var per_chiave := {}
	var num_faccia := 0
	while not f.eof_reached():
		var riga := f.get_line().replace("\t", " ").strip_edges()
		if riga == "" or riga.begins_with("#"):
			continue
		var pezzi := riga.split(" ", false)
		if pezzi.is_empty():
			continue
		match pezzi[0]:
			"v":
				if pezzi.size() >= 4:
					var v := _assi_obj(Vector3(float(pezzi[1]), float(pezzi[2]), float(pezzi[3])), in_metri)
					vs.append(v * (VPU_PER_METRO if in_metri else 1.0))
			"vt":
				if pezzi.size() >= 3:
					ts.append(Vector2(float(pezzi[1]), 1.0 - float(pezzi[2])))
			"vn":
				if pezzi.size() >= 4:
					ns.append(_assi_obj(Vector3(float(pezzi[1]), float(pezzi[2]), float(pezzi[3])), in_metri))
			"f":
				var punti: Array = []
				for k in range(1, pezzi.size()):
					var pt := _punto_obj(pezzi[k], vs.size(), ts.size(), ns.size())
					if pt.is_empty():
						punti = []
						break
					punti.append(pt)
				if punti.size() < 3:
					continue
				# un punto senza «vn» prende la normale della faccia e non condivide il vertice con altre facce
				var n_faccia := Vector3(0.0, 0.0, 1.0)
				for pt in punti:
					if pt[2] < 0:
						# i vertici sono già convertiti (riflessione): il verso della faccia si rovescia
						n_faccia = -_normale_faccia(punti, vs)
						break
				var locali: Array = []
				for pt in punti:
					var chiave := "%d/%d/%d" % [pt[0], pt[1], pt[2]]
					if pt[2] < 0:
						chiave = "%d/%d/F%d" % [pt[0], pt[1], num_faccia]
					if not per_chiave.has(chiave):
						per_chiave[chiave] = vertici.size()
						vertici.append(vs[pt[0]])
						normali.append(ns[pt[2]] if pt[2] >= 0 else n_faccia)
						uv.append(ts[pt[1]] if pt[1] >= 0 else Vector2.ZERO)
					locali.append(int(per_chiave[chiave]))
				num_faccia += 1
				# poligoni a ventaglio, verso dei triangoli invertito (come le mesh di VUPIICS)
				for k in range(1, locali.size() - 1):
					indici.append(int(locali[0]))
					indici.append(int(locali[k + 1]))
					indici.append(int(locali[k]))
	f.close()
	if indici.is_empty() or vertici.is_empty():
		return {}
	return {"vertici": vertici, "normali": normali, "uv": uv, "indici": indici}
