# SPDX-License-Identifier: GPL-3.0-or-later
## G2a (18/12/2026): la FONTE VERA di TPS per Play2D. Sottoclasse di Play2DFonte: legge lo STATO VIVO del tavolo cotto
## giocato con lo script vero (TavoloVPX: fisica FisicaVPX/MotoreVPX, ScriptTavoloVPX.valore_pezzo, palline) e i DATI
## FISSI del .vpx (pack VUPIICS «tavolo/parts/<nome>.json» e cottura editor2d.json «elementi»). Ogni metodo cita il
## campo C++ di VUPIICS (Play2D.cpp) e il punto di TPS. I dati che TPS non ha restano i predefiniti della classe base
## (anello_bumper, gonna_bumper, scostamento_trigger, flasher_bloccato_ls, flasher_in_play_state, proietta_viva): vedi
## strumenti_privati/compiti/G2a_rapporto.md.
class_name Play2DFonteTPS
extends "res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd"

## W1 (25/12/2026): editor2d.json letto una volta sola, con cache leggera (qui non serve «urti_tutti»).
const LetturaCottura = preload("res://addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd")

const TIPO_EL := {"bumper": "bumper", "flasher": "flasher", "luce": "light", "paletta": "flipper",
    "spinner": "spinner", "cancello": "gate", "primitiva": "primitive", "bersaglio": "hittarget",
    "sensore": "trigger", "molla": "plunger", "gomma": "rubber", "rampa": "ramp", "muro": "surface"}
const TIPI_VPX := ["bumper", "hittarget", "trigger", "plunger", "flipper", "spinner", "gate", "primitive",
    "flasher", "light", "rubber", "ramp", "surface"]

## E3 (19/12/2026): valori fissi del motore VPX usati anche quando il tavolo gira col motore TPS (TavoloFisico) o
## senza lo script vero. MM = unità VPX -> millimetri (stessa costante di TavoloVPX.MM); l'abbassamento di un bersaglio
## abbattuto nel motore TPS è DROP_TARGET_LIMIT di VUPIICS (motore_vpx/bersagli_vpx.gd 16).
const DROP_BERSAGLIO := 52.0
const PARK_PREDEFINITO := 0.5 / 3.0      # VUPIICS core/Settings_properties.inl 1177 (ParkPosition)
var _tavolo = null
var _dati = null
var _fisica = null
var _script = null
var _pack := ""
var _cartella := ""
var _vpx_id = null                       # nome VPX (minuscolo) -> [categoria del tavolo, id nell'editor] (E3)
var _spin_ang := {}                      # E3: angolo accumulato degli spinner col motore TPS (nome minuscolo -> rad)
var _spin_t := {}                        # E3: ultimo t_gioco in cui si è aggiornato l'angolo dello spinner
var _el := {}
var _el_ordine: Array = []
var _tavolo_bordi: Array = []
var _caricata := false
var _file_parti := {}
var _file_parti_letto := false
var _pezzi := {}
var _immagini := {}
var _immagini_lette := false
var _luci = null
var _luci_id := {}
var _luci_ultimo := {}
var _luci_ms := 0
## G7 (18/12/2026): vera se la LuciVPX e' quella della regia (usa_luci_vpx): la regia riceve lo stato dallo script
## (L1) e la fa avanzare lei, quindi qui non si sincronizza ne' si avanza. _luci_mie = le luci che la regia non ha e
## che la fonte aggiunge alla stessa LuciVPX (sincronizzate qui, senza avanzare il tempo).
var _luci_condivisa := false
var _luci_mie := {}
## G8 (19/12/2026): PROVA --foto_tavolo, tradotta da VUPIICS Play2D.cpp FotoTavolo (3748-3761): a ogni fotogramma
## ogni luce e' forzata a <frazione> * (Intensity * IntensityScale), oppure a quella sola piena con «una» e le altre
## a 0, oppure ai valori di un file registrato, e le palline sono nascoste (b->m_d.m_visible = false, 3776-3778).
## Spenta di default (_foto_attiva = false): il gioco normale non cambia.
var _foto_attiva := false
var _foto_luci := 0.0
var _foto_una := ""                  # nome (minuscolo) dell'unica luce accesa; "" = nessuna
var _foto_stato := {}                # nome minuscolo -> intensita' corrente registrata
var _foto_stato_attivo := false
var _foto_palline_nascoste := false
## G5b (prestazioni, stessi risultati): cache dei dati FISSI del tavolo (pack/editor2d) e dei nomi in minuscolo.
## Le proprieta' dello script (valore_pezzo) si leggono sempre dal vivo: qui si tiene solo cio' che non cambia
## durante la partita (geometrie, tipi, nomi dei flasher, e il ripiego editor2d di _prop, gia' in minuscolo).
var _nl_cache := {}
var _pr_lower := {}
var _pr_lower_di := {}
var _tipo_cache := {}
var _centro_cache := {}
var _pos_cache := {}
var _dim_cache := {}
var _sup_cache := {}
var _sup_dati := {}
var _scala_bumper_cache := {}
var _anello_bumper_cache := {}
var _altezza_cache := {}
var _qbassa_cache := {}
var _qalta_cache := {}
var _alpha_cache := {}
var _molla_xy_cache := {}
var _molla_stroke_cache := {}
var _luce_esiste_cache := {}
var _fla_lightmap_cache := {}
var _fla_modo_cache := {}
var _fla_altezza_cache := {}
var _fla_addblend_cache := {}
var _fla_immagine_cache := {}
var _fla_quadro_pts := {}
var _fla_quadro_cache := {}
var _fla_uv_punti := {}
var _fla_uv_cache := {}
var _nomi_flasher_cache = null
## G5b: il risultato di _prop per (nome, proprieta') resta finche' lo script non scrive nulla (_versione_memoria);
## le proprieta' che cambiano senza scritture dello script (IsDropped dalla fisica, i timer) non si tengono in cache.
var _prop_cache := {}
var _prop_versione := -1
var _prop_assente := RefCounted.new()


## Nome/proprieta' in minuscolo, tenuto in cache (il confronto dei nomi dei pezzi e' senza maiuscole in VUPIICS)
func _nl(nome: String) -> String:
    var r = _nl_cache.get(nome)
    if r == null:
        r = str(nome).to_lower()
        _nl_cache[nome] = r
    return r


## E3: mappa nome VPX (minuscolo) -> [categoria, id] del tavolo: campo «vpx» dei pezzi delle varie liste di desc.
## Serve a passare dal nome della parte in play2d.json all'id del pezzo nell'editor (palette/palline/spinner/... del
## motore TPS). Costruita una volta sola.
func _mappa_vpx() -> Dictionary:
    if _vpx_id != null:
        return _vpx_id
    _vpx_id = {}
    if _tavolo == null:
        return _vpx_id
    var d = _tavolo.get("d")
    if not (d is Dictionary):
        return _vpx_id
    for cat in ["palette", "bumper", "bersagli", "fionde", "spinner", "cancelli", "sensori", "buche", "muri",
            "rampe", "porte", "lame", "elastici", "decorazioni", "inserti", "luci_grandi", "pezzi_script", "bersagli_mobili"]:
        var lista = (d as Dictionary).get(cat, [])
        if lista is Array:
            for e in lista:
                if e is Dictionary:
                    var vpx := str((e as Dictionary).get("vpx", ""))
                    if vpx != "":
                        _vpx_id[vpx.to_lower()] = [cat, str((e as Dictionary).get("id", ""))]
    return _vpx_id


## E3: id nell'editor del pezzo col nome VPX «nome» ("" se il tavolo non gliel'ha). cat = categoria attesa o "".
func _id_editor(nome: String, cat: String = "") -> String:
    var m := _mappa_vpx()
    var v = m.get(_nl(nome), null)
    if v is Array:
        if cat == "" or str((v as Array)[0]) == cat:
            return str((v as Array)[1])
    return ""


## E3: valore del primo fotogramma cotto di una parte (la posa di riposo della fonte editor, play2d_fonte_editor.gd):
## angolo di palette/spinner/cancello quando il motore non ha il pezzo o non esiste un dato vivo. null se manca.
func _valore_riposo(nome: String, tipo: String):
    if _dati == null:
        return null
    var k := _nl(nome)
    for p in _dati.parti:
        var part: Dictionary = p
        if str(part.get("tipo", "")) != tipo or _nl(str(part.get("nome", ""))) != k:
            continue
        var fr = part.get("fotogrammi", null)
        if fr is Array and (fr as Array).size() > 0:
            return float(((fr as Array)[0] as Dictionary).get("valore", 0.0))
        return null
    return null


## Proprieta' lower dell'elemento editor2d (nome minuscolo -> {prop minuscola: valore}); costruita una volta.
func _pr_lower_di_el(k: String) -> Dictionary:
    if _pr_lower_di.has(k):
        return _pr_lower_di[k]
    _carica()
    var d := {}
    var el = _el.get(k, null)
    if el is Dictionary and (el as Dictionary).get("proprieta") is Dictionary:
        var pr: Dictionary = (el as Dictionary)["proprieta"]
        for kk in pr:
            d[str(kk).to_lower()] = pr[kk]
    _pr_lower_di[k] = d
    return d


## tavolo = TavoloVPX (con fisica e script vero); _dati = Play2DDati (facoltativo: i dati fissi vengono dalla
## cottura/pack del tavolo, lo stato vivo da motore e script).
func _init(tavolo, dati = null) -> void:
    _tavolo = tavolo
    _dati = dati
    if tavolo != null:
        _fisica = tavolo.get("fisica")
        if tavolo.has_method("script_tavolo"):
            _script = tavolo.script_tavolo()
        if tavolo.has_method("_pack_dello_script"):
            _pack = str(tavolo._pack_dello_script())
        if tavolo.has_method("_cartella_cottura"):
            _cartella = str(tavolo._cartella_cottura())
        # E3: con un tavolo che non è TavoloVPX (TavoloFisico) o senza i suoi metodi, i dati fissi si risolvono dalla
        # cottura passata (Play2DDati.cartella) e dalle chiavi del tavolo con PercorsiVPX.
        var cart_tav := str(tavolo.get("cartella_tavolo")) if tavolo.get("cartella_tavolo") != null else ""
        var d = tavolo.get("d")
        if _cartella == "" and _dati != null and _dati.get("cartella") != null:
            _cartella = str(_dati.cartella)
        if _cartella == "" and d is Dictionary:
            var cc := PercorsiVPX.percorso_vpx(d, "vpx_cottura", cart_tav)
            if cc != "" and (FileAccess.file_exists(cc.path_join("editor2d.json")) or FileAccess.file_exists(cc.path_join("play2d.json"))):
                _cartella = cc
        if _pack == "" and d is Dictionary:
            var pk := PercorsiVPX.percorso_vpx(d, "vpx_pack", cart_tav)
            if pk != "" and DirAccess.dir_exists_absolute(pk.path_join("parts")):
                _pack = pk


## editor2d.json «elementi» (TavoloVPX._cartella_cottura o _dati_cottura_del_tavolo): ordine del tavolo = table.json
## «parts» del pack. Senza cartella: pack nella sottocartella «tavolo/» della cottura.
func _carica() -> void:
    if _caricata:
        return
    _caricata = true
    var j: Dictionary = {}
    if _tavolo != null:
        if _cartella != "":
            var f := _cartella.path_join("editor2d.json")
            if FileAccess.file_exists(f):
                var x = LetturaCottura.leggera(f)
                if x is Dictionary:
                    j = x
        if j.is_empty() and _tavolo.has_method("_dati_cottura_del_tavolo"):
            var y = _tavolo._dati_cottura_del_tavolo()
            if y is Dictionary:
                j = y
    for el in j.get("elementi", []):
        if el is Dictionary and str((el as Dictionary).get("nome", "")) != "":
            var nome := str((el as Dictionary).get("nome", ""))
            _el[nome.to_lower()] = el
            _el_ordine.append(nome)
    # editor2d.json «tavolo.bordi» = [left, top, right, bottom] del tavolo in unità VPX (per flasher_uv ImageAlignment 0)
    if j.get("tavolo") is Dictionary and (j["tavolo"] as Dictionary).get("bordi") is Array:
        _tavolo_bordi = (j["tavolo"] as Dictionary)["bordi"]
    if _pack == "" and _cartella != "":
        var t := _cartella.path_join("tavolo")
        if DirAccess.dir_exists_absolute(t.path_join("parts")):
            _pack = t


func _nome_file_parte(nome: String) -> String:
    if not _file_parti_letto:
        _file_parti_letto = true
        if _pack != "":
            var dir := _pack.path_join("parts")
            if DirAccess.dir_exists_absolute(dir):
                for f in DirAccess.get_files_at(dir):
                    var s := str(f)
                    if s.get_extension().to_lower() == "json":
                        _file_parti[s.get_basename().to_lower()] = s.get_basename()
    return str(_file_parti.get(nome.to_lower(), ""))


## Dato del pack del pezzo (parts/<nome>.json, campi m_* di VUPIICS JSONSerializer); null se manca.
func _dato(nome: String):
    var k := nome.to_lower()
    if _pezzi.has(k):
        return _pezzi[k]
    _carica()
    var d = null
    if _pack != "":
        var fn := _nome_file_parte(nome)
        if fn != "":
            var f := _pack.path_join("parts").path_join(fn + ".json")
            if FileAccess.file_exists(f):
                var x = JSON.parse_string(FileAccess.get_file_as_string(f))
                if x is Dictionary:
                    d = x
    _pezzi[k] = d
    return d


func _el_di(nome: String):
    _carica()
    return _el.get(_nl(nome), null)


func _pr(el) -> Dictionary:
    if el is Dictionary and (el as Dictionary).get("proprieta") is Dictionary:
        return (el as Dictionary)["proprieta"]
    return {}


## Proprietà come la vede lo script (Play2D.cpp ReadProp 2477-2489): ScriptTavoloVPX.valore_pezzo (memoria dello script
## + valori della cottura, come F1a); poi editor2d.json; null se non c'è.
func _prop(nome: String, prop: String, def = null):
    var kn := _nl(nome)
    var kp := _nl(prop)
    var dinamica := kp == "isdropped" or kp == "interval" or kp == "enabled" or kp == "timerinterval" or kp == "timerenabled"
    var chiave := ""
    if not dinamica:
        if _script != null:
            # ScriptTavoloVPX ha _versione_memoria; uno script finto di prova no: allora niente cache (si legge sempre)
            var ver = _script.get("_versione_memoria")
            if ver != null:
                if int(ver) != _prop_versione:
                    _prop_cache.clear()
                    _prop_versione = int(ver)
            else:
                dinamica = true
        if not dinamica:
            chiave = kn + "\t" + kp
            if _prop_cache.has(chiave):
                var cv = _prop_cache[chiave]
                return def if is_same(cv, _prop_assente) else cv
    var ris = null
    if _script != null:
        var v = _script.valore_pezzo(nome, prop, null)
        if v != null:
            ris = v
    if ris == null:
        # ripiego editor2d (fisso): chiavi gia' in minuscolo, come il confronto senza maiuscole di sopra
        var pr := _pr_lower_di_el(kn)
        if not pr.is_empty() and pr.has(kp):
            ris = pr[kp]
    if not dinamica:
        _prop_cache[chiave] = _prop_assente if ris == null else ris
    if ris == null:
        return def
    return ris


static func _a_float(v, def: float) -> float:
    if v == null:
        return def
    if v is bool:
        return 1.0 if v else 0.0
    if v is int or v is float:
        return float(v)
    if v is String and (v as String).strip_edges().is_valid_float():
        return (v as String).strip_edges().to_float()
    return def


static func _a_string(v, def: String) -> String:
    return v if v is String else def


# ---------------------------------------------------------------- pezzi
## Play2D.cpp:2106,2130,2202,2230 (parte->GetItemType()): pack $type (nomi ItemTypeEnum) o editor2d tipo (TIPO_EL).
func tipo_pezzo(nome: String) -> String:
    var k := _nl(nome)
    if _tipo_cache.has(k):
        return str(_tipo_cache[k])
    var d = _dato(nome)
    var r := ""
    if d is Dictionary:
        var t := str((d as Dictionary).get("$type", "")).to_lower()
        if TIPI_VPX.has(t):
            r = t
    if r == "":
        var el = _el_di(nome)
        if el is Dictionary:
            r = str(TIPO_EL.get(str((el as Dictionary).get("tipo", "")).to_lower(), "altro"))
        else:
            r = super.tipo_pezzo(nome)
    _tipo_cache[k] = r
    return r


## Play2D.cpp:2282 (sp.part->GetCenter()): pack center / position x,y (hittarget.cpp:675, primitive.cpp:1209-1212) /
## riquadro dragpoints (m_curve.GetCenter()); editor2d X,Y o punti.
func centro(nome: String) -> Vector2:
    var k := _nl(nome)
    if _centro_cache.has(k):
        return _centro_cache[k]
    var ris := Vector2.ZERO
    var fatto := false
    var d = _dato(nome)
    if d is Dictionary:
        var j: Dictionary = d
        if j.get("center") is Dictionary:
            var c: Dictionary = j["center"]
            ris = Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
            fatto = true
        elif j.get("position") is Dictionary:
            var p: Dictionary = j["position"]
            ris = Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
            fatto = true
        elif j.get("dragpoints") is Array:
            var lo := Vector2(INF, INF)
            var hi := Vector2(-INF, -INF)
            for q in (j["dragpoints"] as Array):
                if q is Dictionary and q.get("center") is Dictionary:
                    var cq: Dictionary = q["center"]
                    var v := Vector2(float(cq.get("x", 0.0)), float(cq.get("y", 0.0)))
                    lo = lo.min(v)
                    hi = hi.max(v)
            if lo.x != INF:
                ris = (lo + hi) * 0.5
                fatto = true
    if not fatto:
        var el = _el_di(nome)
        if el is Dictionary:
            var tp := str((el as Dictionary).get("tipo", "")).to_lower()
            if tp in ["flasher", "rampa", "gomma", "muro"] and (el as Dictionary).get("punti") is Array:
                var lo2 := Vector2(INF, INF)
                var hi2 := Vector2(-INF, -INF)
                for q in ((el as Dictionary)["punti"] as Array):
                    if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 2:
                        var v2 := Vector2(float(q["p"][0]), float(q["p"][1]))
                        lo2 = lo2.min(v2)
                        hi2 = hi2.max(v2)
                if lo2.x != INF:
                    ris = (lo2 + hi2) * 0.5
                    fatto = true
            if not fatto:
                var pr := _pr_lower_di_el(_nl(nome))
                if pr.has("x") and pr.has("y"):
                    ris = Vector2(_a_float(pr["x"], 0.0), _a_float(pr["y"], 0.0))
                    fatto = true
    if not fatto:
        ris = super.centro(nome)
    _centro_cache[k] = ris
    return ris


## Play2D.cpp:2235,2241 (m_vPosition di primitive e hittarget): pack position.
func posizione_pezzo(nome: String) -> Vector3:
    var k := _nl(nome)
    if _pos_cache.has(k):
        return _pos_cache[k]
    var ris := Vector3.ZERO
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("position") is Dictionary:
        var p: Dictionary = (d as Dictionary)["position"]
        ris = Vector3(float(p.get("x", 0.0)), float(p.get("y", 0.0)), float(p.get("z", 0.0)))
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("x") and pr.has("y") and pr.has("z"):
            ris = Vector3(_a_float(pr["x"], 0.0), _a_float(pr["y"], 0.0), _a_float(pr["z"], 0.0))
        else:
            ris = super.posizione_pezzo(nome)
    _pos_cache[k] = ris
    return ris


## Play2D.cpp:2235,2245 (m_vSize di primitive e hittarget): pack size; editor2d Size_X/ScaleX.
func dimensione_pezzo(nome: String) -> Vector3:
    var k := _nl(nome)
    if _dim_cache.has(k):
        return _dim_cache[k]
    var ris := Vector3.ZERO
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("size") is Dictionary:
        var s: Dictionary = (d as Dictionary)["size"]
        ris = Vector3(float(s.get("x", 0.0)), float(s.get("y", 0.0)), float(s.get("z", 0.0)))
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("size_x") or pr.has("scalex"):
            ris = Vector3(_a_float(pr.get("size_x", pr.get("scalex")), 0.0), _a_float(pr.get("size_y", pr.get("scaley")), 0.0),
                _a_float(pr.get("size_z", pr.get("scalez")), 0.0))
        else:
            ris = super.dimensione_pezzo(nome)
    _dim_cache[k] = ris
    return ris


## Play2D.cpp:2088,2135,2136,2147,2229,2247-2272 (m_d.m_szSurface): pack surface o editor2d Surface.
func superficie_pezzo(nome: String) -> String:
    var k := _nl(nome)
    if _sup_cache.has(k):
        return str(_sup_cache[k])
    var ris := ""
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("surface") is String:
        ris = str((d as Dictionary)["surface"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.get("surface") is String:
            ris = str(pr["surface"])
        else:
            ris = super.superficie_pezzo(nome)
    _sup_cache[k] = ris
    return ris


## Play2D.cpp:2229 (PinTable::GetSurfaceHeight, pintable.cpp 5743-5757): muro (Surface) = height_top; rampa =
## Ramp::GetSurfaceHeight (ramp.cpp 349-388) sulla polilinea dei dragpoints (x, y, position_z).
func _sup_dati_di(nome_sup: String) -> Dictionary:
    var k := _nl(nome_sup)
    if _sup_dati.has(k):
        return _sup_dati[k]
    var r := {"tipo": "nessuna", "v": 0.0, "hb": 0.0, "ht": 0.0, "pts": []}
    _carica()
    var el = _el.get(k, null)
    if el is Dictionary:
        var tp := str((el as Dictionary).get("tipo", "")).to_lower()
        var d = _dato(nome_sup)
        if tp == "muro":
            r["tipo"] = "muro"
            if d is Dictionary and (d as Dictionary).has("height_top"):
                r["v"] = float((d as Dictionary)["height_top"])
            else:
                r["v"] = _a_float(_pr_lower_di_el(k).get("heighttop"), 0.0)
        elif tp == "rampa":
            r["tipo"] = "rampa"
            var pts: Array = []
            var hb := 0.0
            var ht := 0.0
            if d is Dictionary:
                hb = float((d as Dictionary).get("height_bottom", 0.0))
                ht = float((d as Dictionary).get("height_top", 0.0))
                for q in (d as Dictionary).get("dragpoints", []):
                    if q is Dictionary and q.get("center") is Dictionary:
                        var cq: Dictionary = q["center"]
                        pts.append(Vector3(float(cq.get("x", 0.0)), float(cq.get("y", 0.0)), float(q.get("position_z", 0.0))))
            else:
                var prl := _pr_lower_di_el(k)
                hb = _a_float(prl.get("heightbottom"), 0.0)
                ht = _a_float(prl.get("heighttop"), 0.0)
                for q in (el as Dictionary).get("punti", []):
                    if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 3:
                        pts.append(Vector3(float(q["p"][0]), float(q["p"][1]), float(q["p"][2])))
            r["hb"] = hb
            r["ht"] = ht
            r["pts"] = pts
            if pts.size() < 2:
                r["tipo"] = "nessuna"
    _sup_dati[k] = r
    return r


func altezza_superficie(nome_sup: String, x: float, y: float) -> float:
    if nome_sup == "":
        return 0.0
    var sd := _sup_dati_di(nome_sup)
    var tp: String = sd["tipo"]
    if tp == "muro":
        return float(sd["v"])
    if tp != "rampa":
        return 0.0
    var pts: Array = sd["pts"]
    var hb: float = sd["hb"]
    var ht: float = sd["ht"]
    var p2 := Vector2(x, y)
    var best := INF
    var i_seg := -1
    var out_p := p2
    for i in range(pts.size() - 1):
        var a: Vector3 = pts[i]
        var b: Vector3 = pts[i + 1]
        var ab := Vector2(b.x - a.x, b.y - a.y)
        var l2 := ab.length_squared()
        var t := 0.0 if l2 == 0.0 else clampf((p2 - Vector2(a.x, a.y)).dot(ab) / l2, 0.0, 1.0)
        var q2 := Vector2(a.x, a.y) + ab * t
        var dq := p2.distance_squared_to(q2)
        if dq < best:
            best = dq
            i_seg = i
            out_p = q2
    if i_seg < 0:
        return 0.0
    var tot := 0.0
    var start := 0.0
    for i2 in range(1, pts.size()):
        var dl: float = Vector2(pts[i2].x - pts[i2 - 1].x, pts[i2].y - pts[i2 - 1].y).length()
        if i2 <= i_seg:
            start += dl
        tot += dl
    start += out_p.distance_to(Vector2(pts[i_seg].x, pts[i_seg].y))
    return float(pts[i_seg].z + ((start / tot) if tot != 0.0 else 0.0) * (ht - hb) + hb)


## Play2D.cpp:2240,2354 (Bumper::m_d.m_heightScale): pack height_scale / editor2d HeightScale.
func altezza_scala_bumper(nome: String) -> float:
    var k := _nl(nome)
    if _scala_bumper_cache.has(k):
        return float(_scala_bumper_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("height_scale"):
        ris = float((d as Dictionary)["height_scale"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("heightscale"):
            ris = _a_float(pr["heightscale"], 0.0)
        else:
            ris = super.altezza_scala_bumper(nome)
    _scala_bumper_cache[k] = ris
    return ris


## Play2D.cpp:2354 (Bumper::m_d.m_ringDropOffset): pack ring_drop_offset / editor2d RingDropOffset.
func scostamento_anello_bumper(nome: String) -> float:
    var k := _nl(nome)
    if _anello_bumper_cache.has(k):
        return float(_anello_bumper_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("ring_drop_offset"):
        ris = float((d as Dictionary)["ring_drop_offset"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("ringdropoffset"):
            ris = _a_float(pr["ringdropoffset"], 0.0)
        else:
            ris = super.scostamento_anello_bumper(nome)
    _anello_bumper_cache[k] = ris
    return ris


## G2c (18/12/2026): id della parte del mondo C++ del pezzo «nome» col genere dato (fisica_vpx.gd G_BUMPER = 1,
## G_SENSORE = 2): _parti_per_nome e _info_parte del motore vivo (FisicaVPX). -1 se il motore non è in C++ o manca.
func _parte_anim(nome: String, genere: int) -> int:
    if _fisica == null or _fisica.mondo == null:
        return -1
    var pn = _fisica.get("_parti_per_nome")
    var ip = _fisica.get("_info_parte")
    if not (pn is Dictionary) or not (ip is Array):
        return -1
    for pid_v in (pn as Dictionary).get(nome.to_lower(), []):
        var pid := int(pid_v)
        if pid >= 0 and pid < (ip as Array).size() and int(((ip as Array)[pid] as Array)[1]) == genere:
            return pid
    return -1


## G2c (18/12/2026): Play2D.cpp 2110-2111,2417-2418 (Bumper::GetHitCircle() null se manca;
## BumperHitCircle::m_bumperanim_ringAnimOffset): valore vivo del motore C++ (MotoreVPX.anim_bumper, aggiornato da
## anima_fotogramma con Bumper::UpdateAnimation di VUPIICS). 0 se il pezzo non è un bumper o non ha il cerchio d'urto.
func anello_bumper(nome: String) -> float:
    var pid := _parte_anim(nome, 1)
    if pid >= 0:
        var v: PackedFloat32Array = _fisica.mondo.anim_bumper(pid)
        if v.size() >= 3:
            return float(v[0])
    return super.anello_bumper(nome)


## G2c (18/12/2026): Play2D.cpp 2419-2420 (Bumper::GetSkirtRotXForExport2D / GetSkirtRotYForExport2D = m_rotx/m_roty
## in gradi, calcolati da Bumper::UpdateSkirt di VUPIICS con la posizione della pallina del colpo).
func gonna_bumper(nome: String) -> Vector2:
    var pid := _parte_anim(nome, 1)
    if pid >= 0:
        var v: PackedFloat32Array = _fisica.mondo.anim_bumper(pid)
        if v.size() >= 3:
            return Vector2(float(v[1]), float(v[2]))
    return super.gonna_bumper(nome)


## G2c (18/12/2026): Play2D.cpp 2114 (Trigger::GetAnimOffset = m_animHeightOffset): valore vivo del motore C++
## (MotoreVPX.anim_trigger, aggiornato da anima_fotogramma con Trigger::UpdateAnimation di VUPIICS).
func scostamento_trigger(nome: String) -> float:
    var pid := _parte_anim(nome, 2)
    if pid >= 0:
        var v: float = float(_fisica.mondo.anim_trigger(pid))
        if not is_nan(v):
            return v
    return super.scostamento_trigger(nome)


## Play2D.cpp:2253,2258,2260,2261 (m_d.m_height di spinner, gate, flasher, rubber): pack height / editor2d Height.
func altezza_pezzo(nome: String) -> float:
    var k := _nl(nome)
    if _altezza_cache.has(k):
        return float(_altezza_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("height"):
        ris = float((d as Dictionary)["height"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("height"):
            ris = _a_float(pr["height"], 0.0)
        else:
            ris = super.altezza_pezzo(nome)
    _altezza_cache[k] = ris
    return ris


## Play2D.cpp:2265,2270 (m_heightbottom di ramp e surface): pack height_bottom / editor2d HeightBottom.
func quota_bassa(nome: String) -> float:
    var k := _nl(nome)
    if _qbassa_cache.has(k):
        return float(_qbassa_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("height_bottom"):
        ris = float((d as Dictionary)["height_bottom"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("heightbottom"):
            ris = _a_float(pr["heightbottom"], 0.0)
        else:
            ris = super.quota_bassa(nome)
    _qbassa_cache[k] = ris
    return ris


## Play2D.cpp:2265,2270 (m_heighttop di ramp e surface): pack height_top / editor2d HeightTop.
func quota_alta(nome: String) -> float:
    var k := _nl(nome)
    if _qalta_cache.has(k):
        return float(_qalta_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("height_top"):
        ris = float((d as Dictionary)["height_top"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("heighttop"):
            ris = _a_float(pr["heighttop"], 0.0)
        else:
            ris = super.quota_alta(nome)
    _qalta_cache[k] = ris
    return ris


## Play2D.cpp:2205 (Primitive::m_d.m_alpha < 100): pack alpha / editor2d Opacity (in percento).
func alpha_primitiva(nome: String) -> float:
    var k := _nl(nome)
    if _alpha_cache.has(k):
        return float(_alpha_cache[k])
    var ris := 100.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("alpha"):
        ris = float((d as Dictionary)["alpha"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("opacity"):
            ris = _a_float(pr["opacity"], 100.0)
        else:
            ris = super.alpha_primitiva(nome)
    _alpha_cache[k] = ris
    return ris


func _paletta(nome: String):
    var k := nome.to_lower()
    if _fisica != null:
        for p in _fisica.palette:
            if str(p.get("parte")).to_lower() == k:
                return p
    if _tavolo != null:
        var pvp = _tavolo.get("_palette_vpx")
        var pals = _tavolo.get("palette")
        if pvp is Dictionary and pals is Dictionary:
            for id in pvp:
                if pals.has(id) and is_instance_valid(pals[id]) and pals[id].has_meta("info"):
                    var info: Dictionary = pals[id].get_meta("info")
                    if str(info.get("vpx", info.get("id", ""))).to_lower() == k:
                        return pvp[id]
    return null


## E3: la paletta del motore TPS (TavoloFisico): nodo AnimatableBody2D di tavolo.palette, trovato per nome VPX del
## pezzo (desc «palette[].vpx» o, se manca, il nome VPX/id del pezzo). null se non c'è.
func _nodo_paletta_tps(nome: String):
    if _tavolo == null:
        return null
    var pals = _tavolo.get("palette")
    if not (pals is Dictionary):
        return null
    var k := _nl(nome)
    var id := _id_editor(nome, "palette")
    if id != "" and pals.has(id) and is_instance_valid(pals[id]):
        return pals[id]
    for pid in pals:
        var nodo = pals[pid]
        if not is_instance_valid(nodo):
            continue
        if str(pid).to_lower() == k:
            return nodo
        if nodo.has_meta("info"):
            var info: Dictionary = nodo.get_meta("info")
            if str(info.get("vpx", info.get("id", ""))).to_lower() == k:
                return nodo
    return null


## Play2D.cpp:2388-2391 (HitFlipper::m_flipperMover.m_angleCur, radianti): PalettaVPX.angle_cur del motore vivo
## (fisica.palette, sincronizzato da MotoreVPX.stato_paletta a ogni passo); null se non c'è HitFlipper.
## E3: col motore TPS l'angolo è la rotazione del nodo della paletta convertita in angolo VPX con la stessa formula di
## TraduciEditor._gradi_da_rotazione (inverso di MisuraFisicaVPX.rot_da_vpx): gradi = deg(rot)+90+(180 se verso<0).
## Senza né motore né pezzo si usa la posa di riposo della cottura (primo fotogramma, come Play2DFonteEditor).
func angolo_paletta(nome: String) -> Variant:
    var p = _paletta(nome)
    if p != null:
        return float(p.angle_cur)
    if _fisica == null:
        var nodo = _nodo_paletta_tps(nome)
        if nodo != null:
            var info: Dictionary = {}
            if nodo.has_meta("info"):
                info = nodo.get_meta("info")
            var verso := float(info.get("verso", 1.0))
            var rot := float(nodo.rotation)
            return deg_to_rad(rad_to_deg(rot) + 90.0 + (180.0 if verso < 0.0 else 0.0))
    return _valore_riposo(nome, "flipper")


func _mobile(nome: String, lista: Array):
    var k := nome.to_lower()
    for p in lista:
        if str(p.get("parte")).to_lower() == k:
            return p
        var d = p.get("dati")
        if d is Dictionary and str((d as Dictionary).get("Name", "")).to_lower() == k:
            return p
    return null


## Play2D.cpp:2395-2398 (HitSpinner::m_spinnerMover.m_angle, radianti): SpinnerVPX.angle (stato_mobile del mondo).
## E3: col motore TPS l'angolo non esiste: si accumula da spinner_vel (giri/s) e spinner_verso col tempo di gioco
## (tavolo.t_gioco), come faceva la vecchia vista. Il valore Play2D è angolo di riposo cotto + accumulato: col riposo
## a PI/2, sin(PI/2 + a) = cos(a), la stessa lamina schiacciata del vecchio disegno. Senza motore: posa di riposo.
func angolo_spinner(nome: String) -> Variant:
    if _fisica != null:
        var p = _mobile(nome, _fisica.spinner)
        return null if p == null else float(p.angle)
    var riposo = _valore_riposo(nome, "spinner")
    if _tavolo != null:
        var id := _id_editor(nome, "spinner")
        if id != "":
            var k := _nl(nome)
            var t := float(_tavolo.get("t_gioco")) if _tavolo.get("t_gioco") != null else 0.0
            var dt := maxf(0.0, t - float(_spin_t.get(k, t)))
            _spin_t[k] = t
            var vel := 0.0
            var verso := 1.0
            var sv = _tavolo.get("spinner_vel")
            if sv is Dictionary:
                vel = float((sv as Dictionary).get(id, 0.0))
            var sve = _tavolo.get("spinner_verso")
            if sve is Dictionary:
                verso = float((sve as Dictionary).get(id, 1.0))
            var a := fposmod(float(_spin_ang.get(k, 0.0)) + vel * verso * TAU * dt, TAU)
            _spin_ang[k] = a
            return (float(riposo) if riposo != null else PI * 0.5) + a
    return riposo


## Play2D.cpp:2402-2405 (HitGate::m_gateMover.m_angle, radianti): CancelloVPX.angle (stato_mobile del mondo).
## E3: col motore TPS l'apertura (0 chiuso ... 1 aperto) viene da TavoloFisico.apertura_cancello(id); il valore Play2D
## col modo "stringi" è l'angolo di riposo cotto * (1 - apertura): chiuso = larghezza piena, aperto = di taglio.
func angolo_cancello(nome: String) -> Variant:
    if _fisica != null:
        var p = _mobile(nome, _fisica.cancelli)
        return null if p == null else float(p.angle)
    var riposo = _valore_riposo(nome, "cancello")
    if _tavolo != null:
        var id := _id_editor(nome, "cancelli")
        if id != "":
            var ap := 0.0
            if _tavolo.has_method("apertura_cancello"):
                ap = float(_tavolo.apertura_cancello(id))
            else:
                var ca = _tavolo.get("cancello_apertura")
                if ca is Dictionary and (ca as Dictionary).has(id):
                    ap = float((ca as Dictionary)[id])
            return (float(riposo) if riposo != null else PI * 0.5) * clampf(1.0 - ap, 0.0, 1.0)
    return riposo


## Play2D.cpp:2113 (HitTarget::GetAnimOffset = m_moveAnimationOffset): BersagliVPX.Bersaglio.offset (0 su, -52 giù).
## E3: col motore TPS c'è solo bersagli_giu[id] (true = abbattuto): abbattuto -> -52 (DROP_TARGET_LIMIT di VUPIICS),
## in piedi -> 0. I bersagli non abbattibili non hanno stato nel motore TPS: restano a 0 (posa di riposo).
func scostamento_bersaglio(nome: String) -> float:
    if _fisica != null:
        var bz = _fisica.bersaglio(nome)
        return 0.0 if bz == null else float(bz.offset)
    if _tavolo != null:
        var id := _id_editor(nome, "bersagli")
        if id != "":
            var bg = _tavolo.get("bersagli_giu")
            if bg is Dictionary and bool((bg as Dictionary).get(id, false)):
                return -DROP_BERSAGLIO
    return super.scostamento_bersaglio(nome)


## Play2D.cpp:2117-2118 (HitPlunger::m_plungerMover.m_pos): MollaVPX.pos (stato_mobile del mondo), 0 se manca.
## E3: col motore TPS si usa la geometria del pezzo (posizione e corsa dai dati fissi) e tavolo.carica (0..1):
## frame_start = y, frame_end = y - corsa, riposo = frame_end + ParkPosition*corsa (MollaVPX._init), tirata piena = y.
func posizione_molla(nome: String) -> float:
    if _fisica != null:
        var p = _mobile(nome, _fisica.molle)
        return 0.0 if p == null else float(p.pos)
    if _tavolo != null and _tavolo.get("carica") != null:
        var xy := posizione_molla_xy(nome)
        var stroke := corsa_molla(nome)
        var frame_start := xy.y
        var frame_end := frame_start - stroke
        var rest := frame_end + _park_position(nome) * stroke
        return rest + clampf(float(_tavolo.get("carica")), 0.0, 1.0) * (frame_start - rest)
    return 0.0


## ParkPosition del lanciatore: proprietà dello script, poi editor2d, poi pack, poi il predefinito di VUPIICS (0.5/3).
func _park_position(nome: String) -> float:
    var v = _prop(nome, "ParkPosition", null)
    if v != null:
        return _a_float(v, PARK_PREDEFINITO)
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("park_position"):
        return float((d as Dictionary)["park_position"])
    return PARK_PREDEFINITO


## Play2D.cpp:2147 (Plunger::m_d.m_v): pack center / editor2d X,Y.
func posizione_molla_xy(nome: String) -> Vector2:
    var k := _nl(nome)
    if _molla_xy_cache.has(k):
        return _molla_xy_cache[k]
    var ris := Vector2.ZERO
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("center") is Dictionary:
        var c: Dictionary = (d as Dictionary)["center"]
        ris = Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("x") and pr.has("y"):
            ris = Vector2(_a_float(pr["x"], 0.0), _a_float(pr["y"], 0.0))
        else:
            ris = super.posizione_molla_xy(nome)
    _molla_xy_cache[k] = ris
    return ris


## Play2D.cpp:2147 (Plunger::m_d.m_stroke): pack stroke / editor2d Stroke.
func corsa_molla(nome: String) -> float:
    var k := _nl(nome)
    if _molla_stroke_cache.has(k):
        return float(_molla_stroke_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("stroke"):
        ris = float((d as Dictionary)["stroke"])
    else:
        var pr := _pr_lower_di_el(k)
        if pr.has("stroke"):
            ris = _a_float(pr["stroke"], 0.0)
        else:
            ris = super.corsa_molla(nome)
    _molla_stroke_cache[k] = ris
    return ris


# ---------------------------------------------------------------- ReadBool / ReadFloat / ReadString (script)
## Play2D.cpp:2491-2501 (ReadBool -> VariantChangeType VT_BOOL): valore dello script (valore_pezzo) convertito.
func leggi_bool(nome: String, proprieta: String, predefinito: bool) -> bool:
    var v = _prop(nome, proprieta, null)
    if v == null:
        return predefinito
    if v is bool:
        return v
    if v is int or v is float:
        return float(v) != 0.0
    if v is String:
        var s := (v as String).strip_edges().to_lower()
        if s == "true":
            return true
        if s == "false":
            return false
        if s.is_valid_float():
            return s.to_float() != 0.0
    return predefinito


## Play2D.cpp:2502-2512 (ReadFloat -> VariantChangeType VT_R4).
func leggi_float(nome: String, proprieta: String, predefinito: float) -> float:
    var v = _prop(nome, proprieta, null)
    if v == null:
        return predefinito
    if v is bool:
        return 1.0 if v else 0.0
    if v is int or v is float:
        return float(v)
    if v is String and (v as String).strip_edges().is_valid_float():
        return (v as String).strip_edges().to_float()
    return predefinito


## Play2D.cpp:2513-2521 (ReadString: se manca o non è VT_BSTR -> "").
func leggi_stringa(nome: String, proprieta: String, _predefinito: String) -> String:
    var v = _prop(nome, proprieta, null)
    return v if v is String else ""


# ---------------------------------------------------------------- palline e tavolo
## Valore di un membro grafico della pallina in _ball_memoria (chiavi in minuscolo nello script: image, frontdecal,
## decalmode); null se lo script non l'ha scritto (vale PALLINA_GRAFICHE).
static func _mem_pallina(mem: Dictionary, chiave: String):
    if mem.has(chiave):
        return mem[chiave]
    for k in mem:
        if str(k).to_lower() == chiave:
            return mem[k]
    return null


static func _mem_bool(v) -> bool:
    if v is bool:
        return v
    if v is int or v is float:
        return float(v) != 0.0
    if v is String:
        var s := (v as String).strip_edges().to_lower()
        if s == "true" or s == "1" or s == "-1":
            return true
    return false


## Play2D.cpp:2091,2162 (g_pplayer->m_vball: GetPosition, GetRadius, m_d.m_visible): fisica.palline (PallaVPX) e
## Visible della pallina dallo script (_ball_memoria, PALLINA_GRAFICHE.visible = true).
## G7: anche l'ASPETTO della pallina per BallBestFrame (Play2D.cpp 1481-1516: m_d.m_szImage? Image, FrontDecal,
## DecalMode -> immagine, decal, decal_mode): dallo script (_ball_memoria) con i predefiniti di PALLINA_GRAFICHE
## (image "", frontdecal "", decalmode false -> 0).
func palline() -> Array:
    var out: Array = []
    if _fisica != null:
        for p in _fisica.palline:
            var vis := true
            var img := ""
            var dec := ""
            var dm := 0
            if _script != null:
                var pp = _script.get("_palline_parte")
                if pp is Dictionary and (pp as Dictionary).has(p):
                    var parte = (pp as Dictionary)[p]
                    var bm = _script.get("_ball_memoria")
                    if bm is Dictionary and (bm as Dictionary).has(parte):
                        var d = (bm as Dictionary)[parte]
                        if d is Dictionary:
                            var mem: Dictionary = d
                            if mem.has("visible"):
                                vis = _mem_bool(mem["visible"])
                            var v_img = _mem_pallina(mem, "image")
                            if v_img is String:
                                img = str(v_img)
                            var v_dec = _mem_pallina(mem, "frontdecal")
                            if v_dec is String:
                                dec = str(v_dec)
                            dm = 1 if _mem_bool(_mem_pallina(mem, "decalmode")) else 0
            if _foto_palline_nascoste:
                vis = false                     # G8: VUPIICS Play2D.cpp:3776-3778 (b->m_d.m_visible = false)
            out.append({"pos": p.pos, "raggio": float(p.radius), "visibile": vis,
                "immagine": img, "decal": dec, "decal_mode": dm})
        return out
    # E3: motore TPS (TavoloFisico): le Palline del tavolo, in millimetri -> unità VPX (TavoloVPX.MM). La quota è il
    # centro della pallina (tavolo.quota_pallina, mm). L'aspetto (image/decal/decal_mode) dipende dallo script, che qui
    # non c'è: restano i predefiniti (vuoti), come per una pallina senza scritture dello script.
    if _tavolo != null:
        var lista = _tavolo.get("palline")
        if lista is Array:
            var mm := TavoloVPX.MM
            var r_mm := float(_tavolo.get("r_pallina")) if _tavolo.get("r_pallina") != null else 13.5
            for b in lista:
                if not is_instance_valid(b):
                    continue
                var vis := not bool(b.nascosta)
                if _foto_palline_nascoste:
                    vis = false
                var pp2: Vector2 = b.global_position if b.is_inside_tree() else b.position
                var z_mm := 0.0
                if _tavolo.has_method("quota_pallina"):
                    z_mm = float(_tavolo.quota_pallina(b))
                out.append({"pos": Vector3(pp2.x / mm, pp2.y / mm, z_mm / mm), "raggio": r_mm / mm,
                    "visibile": vis, "immagine": "", "decal": "", "decal_mode": 0})
    return out


## Play2D.cpp:2278-2284 (g_pplayer != nullptr && g_pplayer->m_ptable != nullptr).
## E3: vale per ogni tavolo (anche TavoloFisico, che non ha «fisica»): la fonte esiste solo col tavolo.
func ha_tavolo() -> bool:
    return _tavolo != null


# ---------------------------------------------------------------- luci (DrawLightsPass 2821-3065)
func _int_luce(nome: String, prop: String, def: float) -> float:
    var v = _prop(nome, prop, null)
    return def if v == null else _a_float(v, def)


## Play2D.cpp:2898,2950 (light->m_d.m_color, COLORREF 0x00BBGGRR): Color dello script (valore_pezzo).
func luce_colore(nome: String) -> int:
    var v = _prop(nome, "Color", null)
    if v == null:
        return super.luce_colore(nome)
    if v is bool:
        return 1 if v else 0
    return int(v) if (v is int or v is float) else super.luce_colore(nome)


## Play2D.cpp:2934,3108,3123 (light->m_d.m_intensity): Intensity dello script.
func luce_intensita(nome: String) -> float:
    return _int_luce(nome, "Intensity", super.luce_intensita(nome))


## Play2D.cpp:2934,3108,3123 (light->m_d.m_intensity_scale): IntensityScale dello script.
func luce_scala_intensita(nome: String) -> float:
    return _int_luce(nome, "IntensityScale", super.luce_scala_intensita(nome))


## Play2D.cpp:2986,3031 (light->m_d.m_vCenter): X, Y dello script; se mancano, pack center.
func luce_centro(nome: String) -> Vector2:
    var vx = _prop(nome, "X", null)
    var vy = _prop(nome, "Y", null)
    if vx != null and vy != null:
        return Vector2(_a_float(vx, 0.0), _a_float(vy, 0.0))
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("center") is Dictionary:
        var c: Dictionary = (d as Dictionary)["center"]
        return Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
    return super.luce_centro(nome)


## Play2D.cpp:2986,3031 (light->m_d.m_bulbHaloHeight): BulbHaloHeight dello script; pack bulb_halo_height.
func luce_altezza_alone(nome: String) -> float:
    var v = _prop(nome, "BulbHaloHeight", null)
    if v != null:
        return _a_float(v, 28.0)
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("bulb_halo_height"):
        return float((d as Dictionary)["bulb_halo_height"])
    return super.luce_altezza_alone(nome)


## G7 (18/12/2026): usa la LuciVPX della regia (vista.regia.luci_vpx, la stessa di L1) e la sua mappa nome script
## (minuscolo) -> id (dagli id di regia._id_vpx / regia._vpx_di_script). La regia riceve lo stato dallo script subito
## (luce_scritta) e la fa avanzare a ogni fotogramma: qui non si crea una seconda LuciVPX, non si riscrivono gli stati
## ne' si avanza il tempo. Le luci della cottura che la regia non ha si aggiungono alla stessa LuciVPX (sincronizzate
## qui leggendo lo script, senza avanzare). Senza questa chiamata resta il modo di prima (LuciVPX propria).
func usa_luci_vpx(luci, mappa: Dictionary) -> void:
    if luci == null:
        return
    _luci = luci
    _luci_condivisa = true
    _luci_id.clear()
    _luci_ultimo.clear()
    _luci_mie.clear()
    for k in mappa:
        _luci_id[str(k).to_lower()] = int(mappa[k])
    _luci_ms = 0


## Aggiunge alla LuciVPX condivisa una luce della cottura che la regia non ha (stessi dati di _assicura_luci).
func _aggiungi_luce_condivisa(k: String) -> void:
    _carica()
    var nome := ""
    if _el.has(k):
        var el = _el[k]
        if el is Dictionary and str((el as Dictionary).get("tipo", "")).to_lower() == "luce":
            for n in _el_ordine:
                if str(n).to_lower() == k:
                    nome = str(n)
                    break
    if nome == "":
        return
    var inten := _int_luce(nome, "Intensity", 10.0)
    var scala := _int_luce(nome, "IntensityScale", 1.0)
    var fader := int(roundf(_int_luce(nome, "Fader", 1.0)))
    var su := _int_luce(nome, "FadeSpeedUp", 0.2)
    var giu := _int_luce(nome, "FadeSpeedDown", 0.2)
    var pat := _a_string(_prop(nome, "BlinkPattern", null), "10")
    var iv := int(roundf(_int_luce(nome, "BlinkInterval", 125.0)))
    var st := _int_luce(nome, "State", 0.0)
    var id: int = _luci.aggiungi(inten * scala, fader, su, giu, pat, iv, st)
    _luci_id[k] = id
    _luci_ultimo[id] = [st, pat, iv]
    _luci_mie[k] = true


## State/BlinkPattern/BlinkInterval dallo script per una luce aggiunta qui alla LuciVPX condivisa (niente avanza).
func _sincronizza_luce(k: String) -> void:
    if _luci == null or not _luci_id.has(k):
        return
    var id: int = int(_luci_id[k])
    var st := _int_luce(k, "State", 0.0)
    var pat := _a_string(_prop(k, "BlinkPattern", null), "10")
    var iv := int(roundf(_int_luce(k, "BlinkInterval", 125.0)))
    var ult: Array = _luci_ultimo.get(id, [st, pat, iv])
    if st != float(ult[0]):
        _luci.imposta_stato(id, st)
        ult[0] = st
    if pat != str(ult[1]):
        _luci.imposta_schema(id, pat)
        ult[1] = pat
    if iv != int(ult[2]):
        _luci.imposta_intervallo(id, iv)
        ult[2] = iv
    _luci_ultimo[id] = ult


## LuciVPX (C++ light.cpp di VUPIICS: la stessa che usa la regia L1): tutte le luci della cottura in ordine del tavolo.
func _assicura_luci() -> void:
    if _luci != null or not ClassDB.class_exists("LuciVPX"):
        return
    _luci = ClassDB.instantiate("LuciVPX")
    _carica()
    for nome in _el_ordine:
        var el = _el[str(nome).to_lower()]
        if str((el as Dictionary).get("tipo", "")).to_lower() != "luce":
            continue
        var inten := _int_luce(nome, "Intensity", 10.0)
        var scala := _int_luce(nome, "IntensityScale", 1.0)
        var fader := int(roundf(_int_luce(nome, "Fader", 1.0)))
        var su := _int_luce(nome, "FadeSpeedUp", 0.2)
        var giu := _int_luce(nome, "FadeSpeedDown", 0.2)
        var pat := _a_string(_prop(nome, "BlinkPattern", null), "10")
        var iv := int(roundf(_int_luce(nome, "BlinkInterval", 125.0)))
        var st := _int_luce(nome, "State", 0.0)
        var id: int = _luci.aggiungi(inten * scala, fader, su, giu, pat, iv, st)
        _luci_id[str(nome).to_lower()] = id
        _luci_ultimo[id] = [st, pat, iv]


## State/BlinkPattern/BlinkInterval scritti dallo script (valore_pezzo) passati a LuciVPX solo quando cambiano, poi
## avanzo del tempo di gioco (fisica.tempo_ms, la stessa unità di Player::FireTimers/UpdateAnimation).
func _sincronizza_luci() -> void:
    if _luci_condivisa:
        return
    for k in _luci_id:
        var id: int = int(_luci_id[k])
        var st := _int_luce(k, "State", 0.0)
        var pat := _a_string(_prop(k, "BlinkPattern", null), "10")
        var iv := int(roundf(_int_luce(k, "BlinkInterval", 125.0)))
        var ult: Array = _luci_ultimo[id]
        if st != float(ult[0]):
            _luci.imposta_stato(id, st)
            ult[0] = st
        if pat != str(ult[1]):
            _luci.imposta_schema(id, pat)
            ult[1] = pat
        if iv != int(ult[2]):
            _luci.imposta_intervallo(id, iv)
            ult[2] = iv
    var t_ms := 0
    if _fisica != null:
        t_ms = int(_fisica.tempo_ms)
    elif _tavolo != null and _tavolo.get("t_gioco") != null:
        t_ms = int(float(_tavolo.get("t_gioco")) * 1000.0)
    if t_ms > _luci_ms:
        _luci.avanza(t_ms - _luci_ms)
        _luci_ms = t_ms


## Play2D.cpp:2940,3108,3123 (light->m_currentIntensity): LuciVPX.intensita del light.cpp di VUPIICS (fade, blink,
## fader). Senza LuciVPX: intensità * scala * stato (clampLightState).
## G7: con la LuciVPX della regia (usa_luci_vpx) si legge solo: stato e tempo li gestisce la regia (L1).
## G8: con la prova --foto_tavolo accesa il valore e' quello forzato (foto_tavolo_luci), come light->m_currentIntensity
## che FotoTavolo riscrive a ogni fotogramma prima di disegnare (Play2D.cpp:3748-3761).
func luce_intensita_viva(nome: String) -> float:
    var viva := _luce_intensita_viva(nome)
    if not _foto_attiva:
        return viva
    return _foto_viva(nome, _int_luce(nome, "Intensity", 10.0), _int_luce(nome, "IntensityScale", 1.0), viva)


func _luce_intensita_viva(nome: String) -> float:
    _assicura_luci()
    if _luci == null:
        var st := _int_luce(nome, "State", 0.0)
        if st < 0.0:
            st = 1.0
        elif st > 1.0:
            st = 1.0
        return _int_luce(nome, "Intensity", 10.0) * _int_luce(nome, "IntensityScale", 1.0) * st
    var k := _nl(nome)
    if _luci_condivisa:
        if not _luci_id.has(k):
            _aggiungi_luce_condivisa(k)
        if not _luci_id.has(k):
            return 0.0
        if _luci_mie.has(k):
            _sincronizza_luce(k)
        return float(_luci.intensita(int(_luci_id[k])))
    _sincronizza_luci()
    return 0.0 if not _luci_id.has(k) else float(_luci.intensita(int(_luci_id[k])))


## G8 (19/12/2026): prova --foto_tavolo (VUPIICS Play2D.cpp FotoTavolo 3748-3761). libere=true lascia le luci come
## le ha il gioco; altrimenti ogni luce vale «luci» * (Intensity * IntensityScale), oppure — se «una» non e' vuoto —
## quella sola a livello pieno e le altre a 0, oppure i valori del file registrato («stato», registrato=true).
## I nomi si confrontano senza maiuscole come GetLight() di VPX (pintable.cpp:5029): in C++ le luci del tavolo si
## cercano cosi' e lo script (VBScript) non distingue le maiuscole.
func foto_tavolo_luci(libere: bool, luci: float, una: String, stato: Dictionary, registrato: bool) -> void:
    _foto_attiva = not libere
    _foto_luci = luci
    _foto_una = una.to_lower()
    _foto_stato = stato
    _foto_stato_attivo = registrato


## G8: nasconde tutte le palline (VUPIICS Play2D.cpp 3776-3778: b->m_d.m_visible = false).
func foto_tavolo_nascondi_palline(si: bool) -> void:
    _foto_palline_nascoste = si


## G8: l'intensita' corrente forzata di una luce della prova foto (0 se spenta). «inten» e «scala» sono Intensity e
## IntensityScale vivi (light->m_d.m_intensity * m_intensity_scale, Play2D.cpp:3757).
func _foto_viva(nome: String, inten: float, scala: float, viva: float) -> float:
    if not _foto_attiva:
        return viva
    var k := nome.to_lower()
    if _foto_stato_attivo:
        return float(_foto_stato.get(k, 0.0))
    var full := inten * scala
    if _foto_una != "":
        return full if k == _foto_una else 0.0
    return _foto_luci * full


## Play2D.cpp:3107,3122 (g_pplayer->m_ptable->GetLight(d.m_szLightmap) != nullptr): esiste una luce del tavolo con
## quel nome (editor2d «luce» o pack $type light), confronto senza maiuscole (pintable.cpp 5029, 5016-5036).
func luce_esiste(nome: String) -> bool:
    if nome == "":
        return false
    var k := _nl(nome)
    if _luce_esiste_cache.has(k):
        return bool(_luce_esiste_cache[k])
    _carica()
    var ris := false
    var el = _el.get(k, null)
    if el is Dictionary and str((el as Dictionary).get("tipo", "")).to_lower() == "luce":
        ris = true
    else:
        var d = _dato(nome)
        ris = d is Dictionary and str((d as Dictionary).get("$type", "")).to_lower() == "light"
    _luce_esiste_cache[k] = ris
    return ris


# ---------------------------------------------------------------- flasher (DrawFlashers 3165-3320)
## Play2D.cpp:1299-1301,3177 (s_flashers): pezzi di tipo flasher nell'ordine del tavolo (editor2d «elementi»).
func nomi_flasher() -> Array:
    if _nomi_flasher_cache != null:
        return _nomi_flasher_cache
    _carica()
    var out: Array = []
    for nome in _el_ordine:
        var el = _el[_nl(str(nome))]
        if el is Dictionary and str((el as Dictionary).get("tipo", "")).to_lower() == "flasher":
            out.append(nome)
    _nomi_flasher_cache = out
    return out


## Play2D.cpp:3103,3133,3180 (FlasherData::m_isVisible): Visible dello script.
func flasher_visibile(nome: String) -> bool:
    var v = _prop(nome, "Visible", null)
    if v == null:
        return super.flasher_visibile(nome)
    if v is bool:
        return v
    if v is int or v is float:
        return float(v) != 0.0
    var s := _a_string(v, "").strip_edges().to_lower()
    if s == "true":
        return true
    if s == "false":
        return false
    return super.flasher_visibile(nome)


## Play2D.cpp:3103,3133,3180 (FlasherData::m_renderMode): pack render_mode; se lo script ha scritto DMD (put_DMD di
## flasher.cpp 615-616) e il valore differisce da render_mode == DMD, vince DMD (1) o FLASHER (0).
func flasher_modo_render(nome: String) -> int:
    var k := _nl(nome)
    var rm: int
    if _fla_modo_cache.has(k):
        rm = int(_fla_modo_cache[k])
    else:
        rm = 0
        var d = _dato(nome)
        if d is Dictionary:
            rm = int((d as Dictionary).get("render_mode", 0))
        elif bool(_pr_lower_di_el(k).get("dmd", false)):
            rm = 1
        _fla_modo_cache[k] = rm
    var v = _prop(nome, "DMD", null)
    if v != null:
        var b := bool(v) if v is bool else (float(v) != 0.0 if (v is int or v is float) else (rm == 1))
        if b != (rm == 1):
            rm = 1 if b else 0
    return rm


## Play2D.cpp:3103,3133,3180,3261 (FlasherData::m_color): Color dello script.
func flasher_colore(nome: String) -> int:
    var v = _prop(nome, "Color", null)
    if v == null:
        return super.flasher_colore(nome)
    if v is bool:
        return 1 if v else 0
    return int(v) if (v is int or v is float) else super.flasher_colore(nome)


## Play2D.cpp:3105,3120,3135 ((float)FlasherData::m_alpha): Opacity dello script.
func flasher_alpha(nome: String) -> float:
    var v = _prop(nome, "Opacity", null)
    return super.flasher_alpha(nome) if v == null else _a_float(v, 100.0)


## Play2D.cpp:3106,3121 (FlasherData::m_szLightmap): pack lightmap (non è proprietà dello script).
func flasher_lightmap(nome: String) -> String:
    var k := _nl(nome)
    if _fla_lightmap_cache.has(k):
        return str(_fla_lightmap_cache[k])
    var ris := ""
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("lightmap") is String:
        ris = str((d as Dictionary)["lightmap"])
    else:
        ris = super.flasher_lightmap(nome)
    _fla_lightmap_cache[k] = ris
    return ris


## Play2D.cpp:3109,3124,3135 (FlasherData::m_intensity_scale): IntensityScale dello script.
func flasher_scala_intensita(nome: String) -> float:
    var v = _prop(nome, "IntensityScale", null)
    return super.flasher_scala_intensita(nome) if v == null else _a_float(v, 1.0)


## Play2D.cpp:3182,3240 (FlasherData::m_height): Height dello script; pack height.
func flasher_altezza(nome: String) -> float:
    var v = _prop(nome, "Height", null)
    if v != null:
        return _a_float(v, 50.0)
    var k := _nl(nome)
    if _fla_altezza_cache.has(k):
        return float(_fla_altezza_cache[k])
    var ris := 0.0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("height"):
        ris = float((d as Dictionary)["height"])
    else:
        ris = super.flasher_altezza(nome)
    _fla_altezza_cache[k] = ris
    return ris


## Play2D.cpp:3262 (FlasherData::m_modulate_vs_add): ModulateVsAdd dello script.
func flasher_modula_vs_add(nome: String) -> float:
    var v = _prop(nome, "ModulateVsAdd", null)
    return super.flasher_modula_vs_add(nome) if v == null else _a_float(v, 0.9)


## Play2D.cpp:3282,3302-3310 (FlasherData::m_addBlend): AddBlendMode dello script; pack add_blend.
func flasher_add_blend(nome: String) -> int:
    var v = _prop(nome, "AddBlendMode", null)
    if v != null:
        return int(roundf(_a_float(v, 0.0)))
    var k := _nl(nome)
    if _fla_addblend_cache.has(k):
        return int(_fla_addblend_cache[k])
    var ris := 0
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).has("add_blend"):
        ris = int((d as Dictionary)["add_blend"])
    else:
        ris = super.flasher_add_blend(nome)
    _fla_addblend_cache[k] = ris
    return ris


## Play2D.cpp:3211 (FlasherData::m_szImageA): ImageA dello script; pack image.
func flasher_immagine(nome: String) -> String:
    var v = _prop(nome, "ImageA", null)
    if v is String:
        return v
    var k := _nl(nome)
    if _fla_immagine_cache.has(k):
        return str(_fla_immagine_cache[k])
    var ris := ""
    var d = _dato(nome)
    if d is Dictionary and (d as Dictionary).get("image") is String:
        ris = str((d as Dictionary)["image"])
    else:
        ris = super.flasher_immagine(nome)
    _fla_immagine_cache[k] = ris
    return ris


## Play2D.cpp:3211-3213 (g_pplayer->m_ptable->GetImage(m_szImageA) != nullptr): immagine del tavolo = file non .json in
## pack/images/ (confronto senza maiuscole, pintable.cpp 5038-5058).
func _assicura_immagini() -> void:
    if not _immagini_lette:
        _immagini_lette = true
        if _pack != "":
            var dir := _pack.path_join("images")
            if DirAccess.dir_exists_absolute(dir):
                for f in DirAccess.get_files_at(dir):
                    var s := str(f)
                    if s.get_extension().to_lower() != "json":
                        _immagini[s.get_basename().to_lower()] = true


func flasher_ha_immagine(nome: String) -> bool:
    var img := flasher_immagine(nome)
    if img == "":
        return false
    _assicura_immagini()
    return _immagini.has(img.to_lower())


## VUPIICS parts/flasher.cpp 960-976 (GetPlay2DQuad): 4 vertici non lisci (altrimenti più di 4: falso); rotazione
## attorno al centro del riquadro RotZ -> RotY -> RotX, poi + Height (stessa formula di importa_cottura._flasher_ruota
## 872-891, F1b; senza il filtro d'area 953).
func flasher_quadro(nome: String) -> Array:
    var k := _nl(nome)
    var st = _fla_quadro_pts.get(k)
    if st == null:
        var el = _el_di(nome)
        var pts: Array = []
        var liscio := false
        if el is Dictionary and (el as Dictionary).get("punti") is Array:
            for q in ((el as Dictionary)["punti"] as Array):
                if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 2:
                    if bool(q.get("liscio", false)):
                        liscio = true
                        break
                    pts.append(Vector2(float(q["p"][0]), float(q["p"][1])))
        if liscio or pts.size() != 4:
            st = []
        else:
            var lo: Vector2 = pts[0]
            var hi: Vector2 = pts[0]
            for p in pts:
                lo = lo.min(p)
                hi = hi.max(p)
            st = [pts, (lo + hi) * 0.5]
        _fla_quadro_pts[k] = st
    if (st as Array).is_empty():
        return []
    var pts0: Array = st[0]
    var c: Vector2 = st[1]
    var d = _dato(nome)
    var rx = _prop(nome, "RotX", null)
    var ry = _prop(nome, "RotY", null)
    var rz = _prop(nome, "RotZ", null)
    var hh = _prop(nome, "Height", null)
    var rot := Vector3(
        _a_float(rx, float((d as Dictionary).get("rotation_x", 0.0)) if d is Dictionary else 0.0),
        _a_float(ry, float((d as Dictionary).get("rotation_y", 0.0)) if d is Dictionary else 0.0),
        _a_float(rz, float((d as Dictionary).get("rotation_z", 0.0)) if d is Dictionary else 0.0))
    var alt := _a_float(hh, float((d as Dictionary).get("height", 0.0)) if d is Dictionary else 0.0)
    var ck = _fla_quadro_cache.get(k)
    if ck is Array and (ck as Array).size() == 3 and ck[0] == rot and ck[1] == alt:
        return ck[2]
    var out: Array = []
    for p in pts0:
        out.append(_flasher_ruota(p, c.x, c.y, rot, alt))
    _fla_quadro_cache[k] = [rot, alt, out]
    return out


static func _flasher_ruota(p: Vector2, cx: float, cy: float, rot: Vector3, altezza: float) -> Vector3:
    var x := p.x - cx
    var y := p.y - cy
    var z := 0.0
    var a := deg_to_rad(rot.z)
    var co := cos(a)
    var si := sin(a)
    var x1 := x * co - y * si
    var y1 := x * si + y * co
    a = deg_to_rad(rot.y)
    co = cos(a)
    si = sin(a)
    var x2 := x1 * co + z * si
    var z2 := -x1 * si + z * co
    a = deg_to_rad(rot.x)
    co = cos(a)
    si = sin(a)
    var y3 := y1 * co - z2 * si
    var z3 := y1 * si + z2 * co
    return Vector3(x2 + cx, y3 + cy, z3 + altezza)

## parts/flasher.cpp 906-926 (RenderSetup): tu/tv dei 4 punti del flasher, nello stesso ordine di flasher_quadro.
## ImageAlignment 1 (ImageModeWrap, il predefinito: Settings_properties.inl 1016): sul riquadro dei punti,
## (p - min) / (max - min) con 0 se il riquadro e' piatto (910-911); 0 (ImageModeWorld): sul tavolo intero,
## x / (right - left), y / (bottom - top) (912-913, 923-924) con i bordi del tavolo di editor2d.json («tavolo.bordi»),
## le stesse formule di importa_cottura.flasher_quad (F1b, 903-940). [] se il flasher non ha 4 punti senza curve.
func flasher_uv(nome: String) -> Array:
    var k_uv := _nl(nome)
    var pts = _fla_uv_punti.get(k_uv)
    if pts == null:
        var el = _el_di(nome)
        var pp: Array = []
        var liscio := false
        if el is Dictionary and (el as Dictionary).get("punti") is Array:
            for q in ((el as Dictionary)["punti"] as Array):
                if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 2:
                    if bool(q.get("liscio", false)):
                        liscio = true
                        break
                    pp.append(Vector2(float(q["p"][0]), float(q["p"][1])))
        pts = [] if (liscio or pp.size() != 4) else pp
        _fla_uv_punti[k_uv] = pts
    if (pts as Array).is_empty():
        return super.flasher_uv(nome)
    # riquadro dei punti, la stessa costruzione di F1b (importa_cottura.flasher_quad): min e max di x, y
    var riquadro := Rect2(pts[0], Vector2.ZERO)
    for p in pts:
        riquadro = riquadro.expand(p)
    # ImageAlignment: dallo script, poi editor2d.json, poi pack («alignment»); predefinito 1 = ImageModeWrap
    var align := 1
    var v = _prop(nome, "ImageAlignment", null)
    if v is bool:
        align = 1 if v else 0
    elif v is int or v is float:
        align = int(v)
    elif v is String and (v as String).strip_edges().is_valid_int():
        align = (v as String).strip_edges().to_int()
    else:
        var d = _dato(nome)
        if d is Dictionary and (d as Dictionary).has("alignment"):
            align = int((d as Dictionary)["alignment"])
    var uv_ck = _fla_uv_cache.get(k_uv)
    if uv_ck is Array and (uv_ck as Array).size() == 2 and int(uv_ck[0]) == align:
        return uv_ck[1]
    var out: Array = []
    if align == 1:
        # 910-911, 918-919: inv_width / inv_height 0 se il riquadro e' piatto (stesse divisioni di F1b)
        var bw := riquadro.size.x
        var bh := riquadro.size.y
        for p in pts:
            out.append(Vector2((p.x - riquadro.position.x) / bw if bw != 0.0 else 0.0,
                (p.y - riquadro.position.y) / bh if bh != 0.0 else 0.0))
    else:
        # 912-913, 923-924: inv_tablewidth / inv_tableheight; a bordo mancante o nullo la stessa guardia di F1b
        _carica()
        var w := 0.0
        var h := 0.0
        if _tavolo_bordi.size() >= 4:
            w = float(_tavolo_bordi[2]) - float(_tavolo_bordi[0])
            h = float(_tavolo_bordi[3]) - float(_tavolo_bordi[1])
        for p in pts:
            out.append(Vector2(p.x / maxf(w, 1e-9), p.y / maxf(h, 1e-9)))
    _fla_uv_cache[k_uv] = [align, out]
    return out


# ================================================================ G5c (18/12/2026): ISTANTANEA DELLO STATO VIVO PER IL C++
## Il disegno Play2D in C++ (Play2DDisegnoCpp, copiato da VUPIICS Play2D.cpp) riceve i dati fissi una volta
## (prepara_istantanea_play2d) e a ogni fotogramma SOLO array di numeri in blocco (istantanea_play2d): niente
## centinaia di chiamate GDScript per pezzo, luce e flasher. I valori fissi si leggono qui una volta con gli stessi
## ripieghi di _prop (editor2d «elementi[].proprieta» in minuscolo), i valori vivi dalla memoria dello script
## (_script._memoria_n, Play2D.cpp ReadProp 2477-2521) e dal motore (fisica, LuciVPX.tutte).
const P2D_K_ALTRO := 0
const P2D_K_SCRIPT := 1
const P2D_K_SCRIPT_ROT := 2
const P2D_K_SCRIPT_IMG := 3
const P2D_K_REGISTRO := 4
const P2D_K_FLIPPER := 5
const P2D_K_SPINNER := 6
const P2D_K_CANCELLO := 7
const P2D_K_BUMPER := 8
const P2D_K_BERSAGLIO := 9
const P2D_K_TRIGGER := 10
const P2D_K_LANCIATORE := 11
const P2D_K_LUCE := 12
const P2D_KINDS := {"script": 1, "script_rot": 2, "script_img": 3, "registro": 4, "flipper": 5, "spinner": 6,
    "cancello": 7, "bumper": 8, "bersaglio": 9, "trigger": 10, "lanciatore": 11, "luce": 12, "luce_alone": 12}
const P2D_TIPO_STATE := {"bumper": 1, "hittarget": 2, "trigger": 3, "plunger": 4}
## Sentinella per «lo script non ha questa proprieta'» (oggetto unico, confrontato con is_same)
var _p2d_sent := RefCounted.new()
## Tabelle dell'istantanea (prepara_istantanea_play2d)
var _p2d := {}


static func _conv_bool_leggi(v, def: bool) -> bool:
    # Play2D.cpp:2491-2501 ReadBool (VariantChangeType VT_BOOL), come leggi_bool
    if v is bool:
        return v
    if v is int or v is float:
        return float(v) != 0.0
    if v is String:
        var s := (v as String).strip_edges().to_lower()
        if s == "true":
            return true
        if s == "false":
            return false
        if s.is_valid_float():
            return s.to_float() != 0.0
    return def


static func _conv_bool_fla_vis(v) -> bool:
    # come flasher_visibile: solo "true"/"false" fra le stringhe, altrimenti il predefinito true
    if v is bool:
        return v
    if v is int or v is float:
        return float(v) != 0.0
    if v is String:
        var s := (v as String).strip_edges().to_lower()
        if s == "true":
            return true
        if s == "false":
            return false
    return true


static func _conv_colore_live(v, def: int) -> int:
    # come luce_colore / flasher_colore: un valore vivo non convertibile da' il predefinito della base
    if v is bool:
        return 1 if v else 0
    if v is int or v is float:
        return int(v)
    return def


## Valore STATICO di una proprieta' di un pezzo: quello di editor2d (elementi[].proprieta, chiavi minuscole), che e'
## il ripiego di _prop quando lo script non ha scritto la proprieta' (Play2D.cpp ReadProp: la parte viva risponde
## con i valori di cottura). null = nessun valore statico.
func statico_prop(nome: String, prop: String):
    var pr := _pr_lower_di_el(_nl(nome))
    var kp := _nl(prop)
    if pr.has(kp):
        return pr[kp]
    return null


## Dati fissi di una luce per il disegno in C++ (i ripieghi statici di luce_colore, luce_intensita,
## luce_scala_intensita, luce_centro, luce_altezza_alone, senza la memoria dello script).
func statico_luce(nome: String) -> Dictionary:
    var out := {}
    var v = statico_prop(nome, "Color")
    out["colore_dif"] = super.luce_colore(nome) if v == null else _conv_colore_live(v, super.luce_colore(nome))
    v = statico_prop(nome, "Intensity")
    out["int_dif"] = 10.0 if v == null else _a_float(v, 10.0)
    v = statico_prop(nome, "IntensityScale")
    out["scala_dif"] = 1.0 if v == null else _a_float(v, 1.0)
    v = statico_prop(nome, "BulbHaloHeight")
    if v != null:
        out["halo_dif"] = _a_float(v, 28.0)
    else:
        var d = _dato(nome)
        if d is Dictionary and (d as Dictionary).has("bulb_halo_height"):
            out["halo_dif"] = float((d as Dictionary)["bulb_halo_height"])
        else:
            out["halo_dif"] = 28.0
    v = statico_prop(nome, "X")
    out["has_sx"] = v != null
    out["sx"] = _a_float(v, 0.0) if v != null else 0.0
    v = statico_prop(nome, "Y")
    out["has_sy"] = v != null
    out["sy"] = _a_float(v, 0.0) if v != null else 0.0
    var d2 = _dato(nome)
    if d2 is Dictionary and (d2 as Dictionary).get("center") is Dictionary:
        var c: Dictionary = (d2 as Dictionary)["center"]
        out["pack_cx"] = float(c.get("x", 0.0))
        out["pack_cy"] = float(c.get("y", 0.0))
    else:
        out["pack_cx"] = 0.0
        out["pack_cy"] = 0.0
    v = statico_prop(nome, "State")
    out["state_dif"] = 0.0 if v == null else _a_float(v, 0.0)
    return out


## Dati fissi di un flasher per il disegno in C++ (i ripieghi statici di flasher_visibile, flasher_modo_render,
## flasher_colore, flasher_alpha, flasher_scala_intensita, flasher_modo_render, flasher_modula_vs_add,
## flasher_add_blend, flasher_immagine, flasher_altezza, flasher_lightmap, e i 4 punti di GetPlay2DQuad /
## RenderSetup di parts/flasher.cpp 906-976, senza la memoria dello script).
func statico_flasher(nome: String) -> Dictionary:
    var out := {}
    var d = _dato(nome)
    if d is Dictionary:
        out["modo_base"] = int((d as Dictionary).get("render_mode", 0))
    elif bool(_pr_lower_di_el(_nl(nome)).get("dmd", false)):
        out["modo_base"] = 1
    else:
        out["modo_base"] = 0
    var v = statico_prop(nome, "Visible")
    out["vis_dif"] = true if v == null else _conv_bool_fla_vis(v)
    v = statico_prop(nome, "Color")
    out["colore_dif"] = 0x32C832 if v == null else _conv_colore_live(v, 0x32C832)
    v = statico_prop(nome, "Opacity")
    out["alpha_dif"] = 100.0 if v == null else _a_float(v, 100.0)
    v = statico_prop(nome, "IntensityScale")
    out["scala_dif"] = 1.0 if v == null else _a_float(v, 1.0)
    v = statico_prop(nome, "ModulateVsAdd")
    out["modula_dif"] = 0.9 if v == null else _a_float(v, 0.9)
    var pack_h = null
    if d is Dictionary and (d as Dictionary).has("height"):
        pack_h = float((d as Dictionary)["height"])
    out["pack_height"] = pack_h
    v = statico_prop(nome, "Height")
    if v != null:
        out["altezza_dif"] = _a_float(v, 50.0)
        out["quad_alt_dif"] = _a_float(v, float(pack_h) if pack_h != null else 0.0)
    else:
        out["altezza_dif"] = float(pack_h) if pack_h != null else 50.0
        out["quad_alt_dif"] = float(pack_h) if pack_h != null else 0.0
    v = statico_prop(nome, "AddBlendMode")
    if v != null:
        out["addblend_dif"] = int(roundf(_a_float(v, 0.0)))
    elif d is Dictionary and (d as Dictionary).has("add_blend"):
        out["addblend_dif"] = int((d as Dictionary)["add_blend"])
    else:
        out["addblend_dif"] = 0
    v = statico_prop(nome, "ImageA")
    if v is String:
        out["immagine_dif"] = v
    elif d is Dictionary and (d as Dictionary).get("image") is String:
        out["immagine_dif"] = str((d as Dictionary)["image"])
    else:
        out["immagine_dif"] = ""
    v = statico_prop(nome, "ImageAlignment")
    if v is bool:
        out["align_dif"] = 1 if v else 0
    elif v is int or v is float:
        out["align_dif"] = int(v)
    elif v is String and (v as String).strip_edges().is_valid_int():
        out["align_dif"] = (v as String).strip_edges().to_int()
    elif d is Dictionary and (d as Dictionary).has("alignment"):
        out["align_dif"] = int((d as Dictionary)["alignment"])
    else:
        out["align_dif"] = 1
    var rp := Vector3(
        float((d as Dictionary).get("rotation_x", 0.0)) if d is Dictionary else 0.0,
        float((d as Dictionary).get("rotation_y", 0.0)) if d is Dictionary else 0.0,
        float((d as Dictionary).get("rotation_z", 0.0)) if d is Dictionary else 0.0)
    var rot := Vector3.ZERO
    var props := ["RotX", "RotY", "RotZ"]
    for k in 3:
        var vv = statico_prop(nome, props[k])
        rot[k] = _a_float(vv, rp[k]) if vv != null else rp[k]
    out["pack_rot"] = rp
    out["rot_dif"] = rot
    var el = _el_di(nome)
    var pts: Array = []
    var liscio := false
    if el is Dictionary and (el as Dictionary).get("punti") is Array:
        for q in ((el as Dictionary)["punti"] as Array):
            if q is Dictionary and q.get("p") is Array and (q["p"] as Array).size() >= 2:
                if bool(q.get("liscio", false)):
                    liscio = true
                    break
                pts.append(Vector2(float(q["p"][0]), float(q["p"][1])))
    if liscio or pts.size() != 4:
        out["ha_punti"] = false
        out["punti"] = PackedFloat64Array()
        out["centro"] = PackedFloat64Array()
    else:
        var lo: Vector2 = pts[0]
        var hi: Vector2 = pts[0]
        for p2 in pts:
            lo = lo.min(p2)
            hi = hi.max(p2)
        var c2: Vector2 = (lo + hi) * 0.5
        var pa := PackedFloat64Array()
        pa.resize(8)
        for i2 in 4:
            pa[i2 * 2] = pts[i2].x
            pa[i2 * 2 + 1] = pts[i2].y
        out["ha_punti"] = true
        out["punti"] = pa
        out["centro"] = PackedFloat64Array([c2.x, c2.y])
    _carica()
    var w := 0.0
    var h := 0.0
    if _tavolo_bordi.size() >= 4:
        w = float(_tavolo_bordi[2]) - float(_tavolo_bordi[0])
        h = float(_tavolo_bordi[3]) - float(_tavolo_bordi[1])
    out["bordi"] = PackedFloat64Array([w, h])
    var lm := ""
    if d is Dictionary and (d as Dictionary).get("lightmap") is String:
        lm = str((d as Dictionary)["lightmap"])
    out["lm"] = lm
    out["lm_esiste"] = lm != "" and luce_esiste(lm)
    if out["lm_esiste"]:
        var sl := statico_luce(lm)
        out["lm_int_dif"] = float(sl["int_dif"])
        out["lm_scala_dif"] = float(sl["scala_dif"])
        out["lm_state_dif"] = float(sl["state_dif"])
        out["lm_pid"] = int(_script._per_nome.get(_nl(lm), -1)) if (_script != null and _script.get("_per_nome") is Dictionary) else -1
    else:
        out["lm_int_dif"] = 10.0
        out["lm_scala_dif"] = 1.0
        out["lm_state_dif"] = 0.0
        out["lm_pid"] = -1
    return out


## Chiavi della memoria dello script che il disegno legge (Play2D.cpp ReadProp 2477-2521); il valore e' il posto.
static var _p2d_chiavi_luce := {"color": 1, "intensity": 2, "intensityscale": 3, "x": 4, "y": 5,
    "bulbhaloheight": 6, "state": 7}
static var _p2d_chiavi_fla := {"visible": 1, "dmd": 2, "color": 3, "opacity": 4, "intensityscale": 5, "height": 6,
    "modulatevsadd": 7, "addblendmode": 8, "imagea": 9, "imagealignment": 10, "rotx": 11, "roty": 12, "rotz": 13}


## G5c: prepara le tabelle dell'istantanea e restituisce il DIZIONARIO DI CONFIGURAZIONE per Play2DDisegnoCpp
## (dati della cottura, parti fisse, flasher, pagine). Chiamata una volta da Play2DVista.
func prepara_istantanea_play2d(dati, scelte, luci, s_parti: Array, pagine: Dictionary) -> Dictionary:
    _carica()
    _assicura_immagini()
    var mem: Dictionary = {}
    var per_nome: Dictionary = {}
    var stati_pezzi: Dictionary = {}
    if _script != null:
        var m0 = _script.get("_memoria_n")
        if m0 is Dictionary:
            mem = m0
        var k0 = _script.get("_per_nome")
        if k0 is Dictionary:
            per_nome = k0
        var s0 = _script.get("_stati_pezzi")
        if s0 is Dictionary:
            stati_pezzi = s0
    var n_parti: int = s_parti.size()
    var nomi_con_rot := {}
    for sp0 in s_parti:
        var kk0 := str((sp0 as Dictionary)["tipo"])
        if kk0 == "script_rot" or kk0 == "script_img" or kk0 == "registro":
            nomi_con_rot[str((sp0 as Dictionary)["nome"])] = true
    var profondita := PackedFloat64Array()
    profondita.resize(n_parti)
    var trasparente := PackedByteArray()
    trasparente.resize(n_parti)
    var tipo_state := PackedInt32Array()
    tipo_state.resize(n_parti)
    var sopra_ok := PackedByteArray()
    sopra_ok.resize(n_parti)
    var sopra_dati := PackedFloat64Array()
    sopra_dati.resize(n_parti * 5)
    var bumper := PackedFloat64Array()
    bumper.resize(n_parti * 2)
    var flipper := PackedFloat64Array()
    flipper.resize(n_parti * 3)
    var luce_uidx := PackedInt32Array()
    luce_uidx.resize(n_parti)
    luce_uidx.fill(-1)
    var reg_campi: Array = []
    reg_campi.resize(n_parti)
    for i0 in n_parti:
        reg_campi[i0] = []
    # descrittori compatti per categoria (array tipizzati: l'istantanea per fotogramma non tocca dizionari)
    var sc_i := PackedInt32Array()
    var sc_pid := PackedInt32Array()
    var sc_kc := PackedInt32Array()
    var sc_fl := PackedByteArray()
    var sc_prop := PackedStringArray()
    var sc_rot := PackedFloat64Array()
    var sc_img := PackedStringArray()
    var sc_regstart := PackedInt32Array()
    var sc_campi: Array = []
    var sc_bz: Array = []
    var mc_i := PackedInt32Array()
    var mc_kc := PackedInt32Array()
    var mc_nome := PackedStringArray()
    var mc_ref: Array = []
    var st_i := PackedInt32Array()
    var st_kc := PackedInt32Array()
    var st_nome := PackedStringArray()
    var st_tp := PackedInt32Array()
    var st_eng := PackedInt32Array()
    var st_bz: Array = []
    var st_pm: Array = []
    var mobili: Array = []
    var luci_map := {}
    var luci_nl := PackedStringArray()
    var luci_pid := PackedInt32Array()
    var luci_base := PackedFloat64Array()   # 6 per luce: colore, intensita, scala, alone, centro x, centro y
    var luci_xy := PackedFloat64Array()     # 6 per luce: has_sx, sx, has_sy, sy, pack_cx, pack_cy
    var luci_state := PackedFloat64Array()
    var luci_id := PackedInt32Array()
    var luci_mia := PackedByteArray()
    var reg_tot := 0
    var bumper_pids := PackedInt32Array()
    var trigger_pids := PackedInt32Array()
    var fisica = _fisica
    for i in n_parti:
        var sp: Dictionary = s_parti[i]
        var nome := str(sp["nome"])
        var kind := str(sp["tipo"])
        var st: Dictionary = scelte.statico_parte(sp)
        profondita[i] = float(st["profondita"])
        trasparente[i] = 1 if bool(st["trasparente"]) else 0
        var tp_code: int = int(P2D_TIPO_STATE.get(str(st["tipo_pezzo"]), 0))
        tipo_state[i] = tp_code
        if st.has("sopra"):
            var sz: Array = st["sopra"]
            sopra_ok[i] = 1
            sopra_dati[i * 5] = float(sz[1])
            sopra_dati[i * 5 + 1] = float(sz[2])
            sopra_dati[i * 5 + 2] = float(sz[3])
            sopra_dati[i * 5 + 3] = float(sz[4])
            sopra_dati[i * 5 + 4] = float(sz[5])
        if st.has("bumper_limit"):
            bumper[i * 2] = float(st["bumper_limit"])
            bumper[i * 2 + 1] = float(st["bumper_tilt"])
        if st.has("flipper_centro"):
            var fc: Vector2 = st["flipper_centro"]
            flipper[i * 3] = fc.x
            flipper[i * 3 + 1] = fc.y
            flipper[i * 3 + 2] = float(st["flipper_quota"])
        var pid := -1
        if _script != null:
            var pv = per_nome.get(nome.to_lower(), null)
            if pv != null:
                pid = int(pv)
        var kc: int = int(P2D_KINDS.get(kind, 0))
        if kc >= P2D_K_SCRIPT and kc <= P2D_K_REGISTRO:
            var vv = statico_prop(nome, "Visible")
            var vis_d: bool = true if vv == null else _conv_bool_leggi(vv, true)
            var vd = statico_prop(nome, "IsDropped")
            var isd_d: bool = false if vd == null else _conv_bool_leggi(vd, false)
            var fl := (1 if bool(sp.get("mostra_nascondi", true)) else 0) | (2 if vis_d else 0) | (4 if isd_d else 0)
            var bz = null
            var tps := str(st["tipo_pezzo"])
            if tps == "hittarget" and fisica != null:
                bz = fisica.bersaglio(nome)
                fl |= 8
            elif tps == "surface" or tps == "wall":
                fl |= 16
            sc_i.append(i)
            sc_pid.append(pid)
            sc_kc.append(kc)
            sc_fl.append(fl)
            sc_prop.append("")
            sc_rot.append(0.0)
            sc_img.append("")
            sc_regstart.append(-1)
            sc_campi.append([])
            sc_bz.append(bz)
            var kpos := sc_i.size() - 1
            if kc == P2D_K_SCRIPT_ROT:
                var prop := str(sp.get("proprieta_giro", ""))
                if prop == "":
                    prop = "RotX"
                var vp0 = statico_prop(nome, prop)
                sc_prop[kpos] = prop.to_lower()
                sc_rot[kpos] = 0.0 if vp0 == null else _a_float(vp0, 0.0)
            elif kc == P2D_K_SCRIPT_IMG:
                var prop_i := str(sp.get("proprieta_immagine", ""))
                var vi0 = statico_prop(nome, prop_i) if prop_i != "" else null
                sc_prop[kpos] = prop_i.to_lower()
                sc_img[kpos] = (vi0 as String).to_lower() if vi0 is String else ""
            elif kc == P2D_K_REGISTRO:
                var campi_d: Array = []
                for c0 in sp.get("campi", []):
                    var cd0: Dictionary = c0
                    var cnome := str(cd0["nome"])
                    var valori0: Array = cd0["valori"]
                    var defv: float = float(valori0[0]) if not valori0.is_empty() else 0.0
                    var vc0 = statico_prop(nome, cnome)
                    var dif0: float = defv if vc0 == null else _a_float(vc0, defv)
                    campi_d.append({"nome": cnome.to_lower(), "def": defv, "dif": dif0})
                    var vals64 := PackedFloat64Array(valori0)
                    (reg_campi[i] as Array).append({"angolo": bool(cd0["angolo"]), "passo": float(cd0["passo"]),
                        "valori": vals64})
                sc_campi[kpos] = campi_d
                sc_regstart[kpos] = reg_tot
                reg_tot += campi_d.size()
        elif kc == P2D_K_LUCE:
            var nl := nome.to_lower()
            var ui = luci_map.get(nl, null)
            if ui == null:
                ui = luci_nl.size()
                luci_map[nl] = ui
                var sl := statico_luce(nome)
                luci_nl.append(nl)
                luci_pid.append(pid)
                var has_sx: bool = bool(sl["has_sx"])
                var has_sy: bool = bool(sl["has_sy"])
                var ob := luci_base.size()
                luci_base.resize(ob + 6)
                luci_base[ob] = float(sl["colore_dif"])
                luci_base[ob + 1] = float(sl["int_dif"])
                luci_base[ob + 2] = float(sl["scala_dif"])
                luci_base[ob + 3] = float(sl["halo_dif"])
                if has_sx and has_sy:
                    luci_base[ob + 4] = float(sl["sx"])
                    luci_base[ob + 5] = float(sl["sy"])
                else:
                    luci_base[ob + 4] = float(sl["pack_cx"])
                    luci_base[ob + 5] = float(sl["pack_cy"])
                var ox := luci_xy.size()
                luci_xy.resize(ox + 6)
                luci_xy[ox] = 1.0 if has_sx else 0.0
                luci_xy[ox + 1] = float(sl["sx"])
                luci_xy[ox + 2] = 1.0 if has_sy else 0.0
                luci_xy[ox + 3] = float(sl["sy"])
                luci_xy[ox + 4] = float(sl["pack_cx"])
                luci_xy[ox + 5] = float(sl["pack_cy"])
                luci_state.append(float(sl["state_dif"]))
                luci_id.append(int(_luci_id[nl]) if _luci_id.has(nl) else -1)
                luci_mia.append(1 if _luci_mie.has(nl) else 0)
            luce_uidx[i] = int(ui)
        elif kc == P2D_K_FLIPPER or kc == P2D_K_SPINNER or kc == P2D_K_CANCELLO:
            var ref = null
            if kc == P2D_K_FLIPPER:
                ref = _paletta(nome)
            elif fisica != null:
                ref = _mobile(nome, fisica.spinner if kc == P2D_K_SPINNER else fisica.cancelli)
            mc_i.append(i)
            mc_kc.append(kc)
            mc_nome.append(nome)
            mc_ref.append(ref)
        elif kc >= P2D_K_BUMPER and kc <= P2D_K_LANCIATORE:
            st_i.append(i)
            st_kc.append(kc)
            st_nome.append(nome)
            st_tp.append(tp_code)
            var eng := -1
            if fisica != null and fisica.mondo != null:
                if tp_code == 1:
                    var pe1 := _parte_anim(nome, 1)
                    if pe1 >= 0:
                        eng = bumper_pids.size()
                        bumper_pids.append(pe1)
                elif tp_code == 3:
                    var pe3 := _parte_anim(nome, 2)
                    if pe3 >= 0:
                        eng = trigger_pids.size()
                        trigger_pids.append(pe3)
            st_eng.append(eng)
            var bz2 = null
            if tp_code == 2 and fisica != null:
                bz2 = fisica.bersaglio(nome)
            st_bz.append(bz2)
            var pm = null
            if tp_code == 4 and fisica != null:
                pm = _mobile(nome, fisica.molle)
            st_pm.append(pm)
        if bool(sp.get("mobile", false)):
            var rif: Array = sp.get("rif", [0.0, 0.0, 0.0])
            var defx := float(rif[0])
            var defy := float(rif[1])
            var defz := float(rif[2])
            var vx = statico_prop(nome, "X")
            var vy = statico_prop(nome, "Y")
            var vz = statico_prop(nome, "Z")
            mobili.append({"i": i, "pid": pid,
                "dif": [defx if vx == null else _a_float(vx, defx), defy if vy == null else _a_float(vy, defy),
                    defz if vz == null else _a_float(vz, defz)],
                "def": [defx, defy, defz]})
    var pagine_ok := PackedByteArray()
    var n_atlas: int = dati.atlas.size()
    pagine_ok.resize(n_atlas)
    for k in n_atlas:
        pagine_ok[k] = 1 if pagine.has(k) else 0
    var s_di_parti := PackedInt32Array()
    s_di_parti.resize(dati.parti.size())
    s_di_parti.fill(-1)
    var conta := 0
    for ip in dati.parti.size():
        var frames0 = (dati.parti[ip] as Dictionary).get("fotogrammi", null)
        if frames0 is Array and (frames0 as Array).size() > 0:
            s_di_parti[ip] = conta
            conta += 1
    var fla_cotti := {}
    for nome_c in luci._fla_cotti:
        var ind: Array = luci._fla_cotti[nome_c]
        var a := int(ind[0])
        var b := int(ind[1])
        var sa := int(s_di_parti[a]) if a >= 0 and a < s_di_parti.size() else -1
        var sb := int(s_di_parti[b]) if b >= 0 and b < s_di_parti.size() else -1
        if sa >= 0 or sb >= 0:
            fla_cotti[str(nome_c)] = [sa, sb]
    var fla_script: Array = []
    for nm in dati.flasher_script:
        fla_script.append(str(nm))
    var nomi_fla: Array = nomi_flasher()
    var flashers_cfg: Array = []
    var fla_pid := PackedInt32Array()
    var fla_base := PackedFloat64Array()
    var fla_pack := PackedFloat64Array()
    var fla_imm_dif := PackedStringArray()
    var fla_ha_imm := PackedByteArray()
    var fla_lm_nl := PackedStringArray()
    var fla_lm_pid := PackedInt32Array()
    var fla_lm_esiste := PackedByteArray()
    var fla_lm_id := PackedInt32Array()
    var fla_lm_mia := PackedByteArray()
    var fla_lm_state := PackedFloat64Array()
    for nf in nomi_fla:
        var nome_f := str(nf)
        var sf := statico_flasher(nome_f)
        var pvf = per_nome.get(nome_f.to_lower(), null)
        fla_pid.append(int(pvf) if pvf != null else -1)
        var ob2 := fla_base.size()
        fla_base.resize(ob2 + 16)
        fla_base[ob2] = 1.0 if bool(sf["vis_dif"]) else 0.0
        fla_base[ob2 + 1] = float(sf["modo_base"])
        fla_base[ob2 + 2] = float(sf["colore_dif"])
        fla_base[ob2 + 3] = float(sf["alpha_dif"])
        fla_base[ob2 + 4] = float(sf["scala_dif"])
        fla_base[ob2 + 5] = float(sf["altezza_dif"])
        fla_base[ob2 + 6] = float(sf["modula_dif"])
        fla_base[ob2 + 7] = float(sf["addblend_dif"])
        fla_base[ob2 + 8] = float(sf["align_dif"])
        var rt: Vector3 = sf["rot_dif"]
        var pr: Vector3 = sf["pack_rot"]
        fla_base[ob2 + 9] = rt.x
        fla_base[ob2 + 10] = rt.y
        fla_base[ob2 + 11] = rt.z
        fla_base[ob2 + 12] = float(sf["quad_alt_dif"])
        fla_base[ob2 + 13] = 0.0
        fla_base[ob2 + 14] = float(sf["lm_int_dif"])
        fla_base[ob2 + 15] = float(sf["lm_scala_dif"])
        var op := fla_pack.size()
        fla_pack.resize(op + 4)
        fla_pack[op] = float(sf["pack_height"]) if sf["pack_height"] != null else 0.0
        fla_pack[op + 1] = pr.x
        fla_pack[op + 2] = pr.y
        fla_pack[op + 3] = pr.z
        var imd := str(sf["immagine_dif"])
        fla_imm_dif.append(imd)
        fla_ha_imm.append(1 if _immagini.has(imd.to_lower()) else 0)
        var lm := str(sf["lm"])
        var lmnl := lm.to_lower()
        fla_lm_nl.append(lmnl)
        fla_lm_pid.append(int(sf["lm_pid"]))
        fla_lm_esiste.append(1 if bool(sf["lm_esiste"]) else 0)
        fla_lm_id.append(int(_luci_id[lmnl]) if _luci_id.has(lmnl) else -1)
        fla_lm_mia.append(1 if _luci_mie.has(lmnl) else 0)
        fla_lm_state.append(float(sf["lm_state_dif"]) if bool(sf["lm_esiste"]) else 0.0)
        flashers_cfg.append({"nome": nome_f, "ha_punti": bool(sf["ha_punti"]), "punti": sf["punti"],
            "centro": sf["centro"], "bordi": sf["bordi"]})
    var immagini_pack_arr: Array = []
    for k2 in _immagini:
        immagini_pack_arr.append(str(k2))
    var cfg := {
        "baked_w": float(dati.baked_w), "baked_h": float(dati.baked_h),
        "ha_vp": bool(dati.ha_vp), "vp": dati.vp, "camera": dati.camera, "inv_vp": dati.inv_vp,
        "z_vicino": float(dati.z_vicino),
        "distanza": dati.distanza, "ha_distanza": not dati.distanza.is_empty(),
        "soglia_sopra": float(dati.soglia_sopra),
        "n_atlas": n_atlas, "pagine_ok": pagine_ok,
        "ha_fondo": pagine.has("fondo"), "ha_sopra": pagine.has("sopra"), "ha_palla": pagine.has("palla"),
        "parti": s_parti,
        "profondita": profondita, "trasparente": trasparente, "tipo_state": tipo_state,
        "sopra_ok": sopra_ok, "sopra_dati": sopra_dati, "bumper": bumper, "flipper": flipper,
        "luce_uidx": luce_uidx, "n_luci": luci_nl.size(), "reg_campi": reg_campi,
        "flashers": flashers_cfg, "fla_cotti": fla_cotti, "fla_script": fla_script,
        "immagini_pack": immagini_pack_arr, "posa_disegnata": scelte._posa_disegnata,
    }
    _p2d = {"mem": mem, "per_nome": per_nome, "stati_pezzi": stati_pezzi, "luci_obj": _luci,
        "luci_condivisa": _luci_condivisa,
        "sc_i": sc_i, "sc_pid": sc_pid, "sc_kc": sc_kc, "sc_fl": sc_fl, "sc_prop": sc_prop, "sc_rot": sc_rot,
        "sc_img": sc_img, "sc_regstart": sc_regstart, "sc_campi": sc_campi, "sc_bz": sc_bz,
        "mc_i": mc_i, "mc_kc": mc_kc, "mc_nome": mc_nome, "mc_ref": mc_ref,
        "st_i": st_i, "st_kc": st_kc, "st_nome": st_nome, "st_tp": st_tp, "st_eng": st_eng, "st_bz": st_bz, "st_pm": st_pm,
        "luci_nl": luci_nl, "luci_pid": luci_pid, "luci_base": luci_base, "luci_xy": luci_xy,
        "luci_state": luci_state, "luci_id": luci_id, "luci_mia": luci_mia,
        "fla_pid": fla_pid, "fla_base": fla_base, "fla_pack": fla_pack, "fla_imm_dif": fla_imm_dif,
        "fla_ha_imm": fla_ha_imm, "fla_lm_nl": fla_lm_nl, "fla_lm_pid": fla_lm_pid,
        "fla_lm_esiste": fla_lm_esiste, "fla_lm_id": fla_lm_id, "fla_lm_mia": fla_lm_mia,
        "fla_lm_state": fla_lm_state,
        "reg_tot": reg_tot, "mobili": mobili, "immagini_pack": _immagini,
        "bumper_pids": bumper_pids, "trigger_pids": trigger_pids,
        "fisica": fisica, "n_parti": n_parti, "n_luci": luci_nl.size(), "n_fla": nomi_fla.size()}
    return cfg


## G5c: lo stato vivo di questo fotogramma in BLOCCO, per Play2DDisegnoCpp.comandi(). Array di numeri (e le due
## stringhe: immagine del pezzo script_img e nome immagine del flasher). Indici: parti = s_parts, luci = nomi unici
## delle luci (luce e luce_alone insieme), flasher = nomi_flasher.
func istantanea_play2d(palline: Array) -> Dictionary:
    var p2d: Dictionary = _p2d
    var n_parti: int = int(p2d["n_parti"])
    var n_luci: int = int(p2d["n_luci"])
    var n_fla: int = int(p2d["n_fla"])
    var mem: Dictionary = p2d["mem"]
    var sent = _p2d_sent
    var pf := PackedFloat64Array()
    pf.resize(n_parti * 6)
    var pb := PackedByteArray()
    pb.resize(n_parti * 2)
    var ps: Array = []
    ps.resize(n_parti)
    var reg_tot: int = int(p2d["reg_tot"])
    var reg := PackedFloat64Array()
    reg.resize(reg_tot)
    var n_ball := palline.size()
    var ball := PackedFloat64Array()
    ball.resize(n_ball * 5)
    for i in n_ball:
        var b: Dictionary = palline[i]
        var p: Vector3 = b["pos"]
        ball[i * 5] = p.x
        ball[i * 5 + 1] = p.y
        ball[i * 5 + 2] = p.z
        ball[i * 5 + 3] = float(b["raggio"])
        ball[i * 5 + 4] = 1.0 if bool(b.get("visibile", true)) else 0.0
    # 1) parti dello script: mostrato + valore vivo
    var stati_pezzi: Dictionary = p2d["stati_pezzi"]
    var sc_i: PackedInt32Array = p2d["sc_i"]
    var sc_pid: PackedInt32Array = p2d["sc_pid"]
    var sc_kc: PackedInt32Array = p2d["sc_kc"]
    var sc_fl: PackedByteArray = p2d["sc_fl"]
    var sc_prop: PackedStringArray = p2d["sc_prop"]
    var sc_rot: PackedFloat64Array = p2d["sc_rot"]
    var sc_img: PackedStringArray = p2d["sc_img"]
    var sc_regstart: PackedInt32Array = p2d["sc_regstart"]
    var sc_campi: Array = p2d["sc_campi"]
    var sc_bz: Array = p2d["sc_bz"]
    for n in sc_i.size():
        var i: int = sc_i[n]
        var pid: int = sc_pid[n]
        var md = mem.get(pid) if pid >= 0 else null
        var fl: int = sc_fl[n]
        var shown := true
        if (fl & 1) != 0:
            var vis := (fl & 2) != 0
            if md != null:
                var v = md.get("visible", sent)
                if not is_same(v, sent):
                    vis = _conv_bool_leggi(v, true)
            var isd := (fl & 4) != 0
            var da_mem := false
            if md != null:
                var v2 = md.get("isdropped", sent)
                if not is_same(v2, sent):
                    da_mem = true
                    isd = _conv_bool_leggi(v2, false)
            if not da_mem:
                if (fl & 8) != 0 and sc_bz[n] != null:
                    isd = bool(sc_bz[n].is_dropped)
                elif (fl & 16) != 0 and pid >= 0:
                    var stp = stati_pezzi.get(pid, null)
                    if stp is Dictionary and stp.has("isdropped") and stp["isdropped"] != null:
                        isd = bool(stp["isdropped"])
            shown = vis and not isd
        pb[i * 2] = 1 if shown else 0
        var kc: int = sc_kc[n]
        if kc == P2D_K_SCRIPT_ROT:
            var a: float = sc_rot[n]
            if md != null:
                var vr = md.get(sc_prop[n], sent)
                if not is_same(vr, sent):
                    a = _a_float(vr, 0.0)
            pf[i * 6] = a
            pb[i * 2 + 1] = 1
        elif kc == P2D_K_SCRIPT_IMG:
            var s_img: String = sc_img[n]
            if md != null:
                var vi = md.get(sc_prop[n], sent)
                if not is_same(vi, sent):
                    s_img = (vi as String).to_lower() if vi is String else ""
            ps[i] = s_img
            pb[i * 2 + 1] = 1
        elif kc == P2D_K_REGISTRO:
            var campi: Array = sc_campi[n]
            var rs: int = sc_regstart[n]
            for c in campi.size():
                var cd: Dictionary = campi[c]
                var val: float = float(cd["dif"])
                if md != null:
                    var vc = md.get(str(cd["nome"]), sent)
                    if not is_same(vc, sent):
                        val = _a_float(vc, float(cd["def"]))
                reg[rs + c] = val
            pb[i * 2 + 1] = 1
    # 2) meccanici (palette, spinner, cancelli)
    var mc_i: PackedInt32Array = p2d["mc_i"]
    var mc_kc: PackedInt32Array = p2d["mc_kc"]
    var mc_nome: PackedStringArray = p2d["mc_nome"]
    var mc_ref: Array = p2d["mc_ref"]
    for n in mc_i.size():
        var im: int = mc_i[n]
        var ref = mc_ref[n]
        var kc_m: int = mc_kc[n]
        var val_m = null
        if ref != null:
            val_m = float(ref.angle_cur) if kc_m == P2D_K_FLIPPER else float(ref.angle)
        else:
            # E3: motore TPS (nessun oggetto FisicaVPX) o pezzo mancante: stesse funzioni della fonte (con la posa di
            # riposo quando il dato non esiste), così il disegno C++ e quello GDScript danno lo stesso risultato.
            var nome_m: String = mc_nome[n]
            if kc_m == P2D_K_FLIPPER:
                val_m = angolo_paletta(nome_m)
            elif kc_m == P2D_K_SPINNER:
                val_m = angolo_spinner(nome_m)
            else:
                val_m = angolo_cancello(nome_m)
        if val_m == null:
            pb[im * 2 + 1] = 0
        else:
            pf[im * 6] = float(val_m)
            pb[im * 2 + 1] = 1
    # 3) pezzi per stato
    var fisica = p2d["fisica"]
    var mondo = fisica.mondo if fisica != null else null
    var bumper_pids: PackedInt32Array = p2d["bumper_pids"]
    var trigger_pids: PackedInt32Array = p2d["trigger_pids"]
    var bumper_tutti = mondo.anim_bumper_pids(bumper_pids) if mondo != null and bumper_pids.size() > 0 else PackedFloat32Array()
    var trigger_tutti = mondo.anim_trigger_pids(trigger_pids) if mondo != null and trigger_pids.size() > 0 else PackedFloat32Array()
    var st_i: PackedInt32Array = p2d["st_i"]
    var st_kc: PackedInt32Array = p2d["st_kc"]
    var st_nome: PackedStringArray = p2d["st_nome"]
    var st_tp: PackedInt32Array = p2d["st_tp"]
    var st_eng: PackedInt32Array = p2d["st_eng"]
    var st_bz: Array = p2d["st_bz"]
    var st_pm: Array = p2d["st_pm"]
    for n in st_i.size():
        var ib: int = st_i[n]
        var offb := ib * 6
        var kc2: int = st_kc[n]
        var tp: int = st_tp[n]
        if kc2 == P2D_K_BUMPER:
            var eng: int = st_eng[n]
            if eng >= 0 and eng * 3 + 2 < bumper_tutti.size():
                pf[offb] = float(bumper_tutti[eng * 3])
                pf[offb + 1] = float(bumper_tutti[eng * 3 + 1])
                pf[offb + 2] = float(bumper_tutti[eng * 3 + 2])
        else:
            if tp == 1:
                var eng1: int = st_eng[n]
                if eng1 >= 0 and eng1 * 3 < bumper_tutti.size():
                    pf[offb] = float(bumper_tutti[eng1 * 3])
            elif tp == 2:
                if st_bz[n] != null:
                    pf[offb] = float(st_bz[n].offset)
                else:
                    pf[offb] = scostamento_bersaglio(st_nome[n])
            elif tp == 3:
                var eng3: int = st_eng[n]
                if eng3 >= 0 and eng3 < trigger_tutti.size():
                    pf[offb] = float(trigger_tutti[eng3])
                else:
                    pf[offb] = scostamento_trigger(st_nome[n])
            elif tp == 4:
                if st_pm[n] != null:
                    pf[offb] = float(st_pm[n].pos)
                else:
                    pf[offb] = posizione_molla(st_nome[n])
        pb[ib * 2 + 1] = 1
    # 4) parti mobili
    for mo in p2d["mobili"]:
        var md_mo: Dictionary = mo
        var idx: int = int(md_mo["i"])
        var pid_m: int = int(md_mo["pid"])
        var dif: Array = md_mo["dif"]
        var dft: Array = md_mo["def"]
        var x := float(dif[0])
        var y := float(dif[1])
        var z := float(dif[2])
        if pid_m >= 0:
            var mm = mem.get(pid_m)
            if mm != null:
                var vx = mm.get("x", sent)
                if not is_same(vx, sent):
                    x = _a_float(vx, float(dft[0]))
                var vy = mm.get("y", sent)
                if not is_same(vy, sent):
                    y = _a_float(vy, float(dft[1]))
                var vz = mm.get("z", sent)
                if not is_same(vz, sent):
                    z = _a_float(vz, float(dft[2]))
        pf[idx * 6 + 3] = x
        pf[idx * 6 + 4] = y
        pf[idx * 6 + 5] = z
    # 5) luci
    var luci_obj = p2d["luci_obj"]
    var condivisa: bool = bool(p2d["luci_condivisa"])
    var todas := PackedFloat32Array()
    if luci_obj != null:
        if not condivisa:
            _sincronizza_luci()
        todas = luci_obj.tutte()
    var luci_nl: PackedStringArray = p2d["luci_nl"]
    var luci_pid: PackedInt32Array = p2d["luci_pid"]
    var luci_base: PackedFloat64Array = p2d["luci_base"]
    var luci_xy: PackedFloat64Array = p2d["luci_xy"]
    var luci_state: PackedFloat64Array = p2d["luci_state"]
    var luci_id: PackedInt32Array = p2d["luci_id"]
    var luci_mia: PackedByteArray = p2d["luci_mia"]
    if not p2d.has("luci_forza"):
        var vuote := PackedFloat64Array()
        vuote.resize(n_luci)
        vuote.fill(NAN)
        p2d["luci_forza"] = vuote
    var luci_forza: PackedFloat64Array = p2d["luci_forza"]
    var con_forza: bool = luci_obj != null and luci_obj.has_method("imposta_forza")   # le librerie vecchie non ce l'hanno
    var luci_f := PackedFloat64Array()
    luci_f.resize(n_luci * 7)
    var n_todas := todas.size()
    var chiavi_l: Dictionary = _p2d_chiavi_luce
    # i valori scritti dallo script si rileggono solo quando il pezzo e' cambiato (_versione_parte di ScriptTavoloVPX);
    # uno script finto di prova non ha le versioni: allora si rilegge sempre
    var versioni = _script.get("_versione_parte") if _script != null else null
    var con_ver: bool = versioni is Dictionary
    if not p2d.has("luci_ver"):
        var ver0 := PackedInt64Array()
        ver0.resize(n_luci)
        ver0.fill(-1)
        p2d["luci_ver"] = ver0
        var let0 := PackedFloat64Array()
        let0.resize(n_luci * 7)
        p2d["luci_lette"] = let0
        var verf := PackedInt64Array()
        verf.resize(n_fla)
        verf.fill(-1)
        p2d["fla_ver"] = verf
        var letf: Array = []
        letf.resize(n_fla)
        p2d["fla_letti"] = letf
        # i vettori dei flasher restano da un fotogramma all'altro: chi non e' cambiato non si riscrive
        var ff0 := PackedFloat64Array()
        ff0.resize(n_fla * 16)
        p2d["fla_f"] = ff0
        var fb0 := PackedByteArray()
        fb0.resize(n_fla * 2)
        p2d["fla_b"] = fb0
        var fs0: Array = []
        fs0.resize(n_fla)
        p2d["fla_s"] = fs0
    var luci_ver: PackedInt64Array = p2d["luci_ver"]
    var luci_lette: PackedFloat64Array = p2d["luci_lette"]
    for u in n_luci:
        var o6 := u * 6
        var col := int(luci_base[o6])
        var inte := luci_base[o6 + 1]
        var scal := luci_base[o6 + 2]
        var halo := luci_base[o6 + 3]
        var cx := luci_base[o6 + 4]
        var cy := luci_base[o6 + 5]
        var stv := luci_state[u]
        var pid_l: int = luci_pid[u]
        var ver_l: int = int(versioni.get(pid_l, 0)) if con_ver and pid_l >= 0 else -2
        var letta: bool = ver_l == luci_ver[u]
        var md_l = mem.get(pid_l) if pid_l >= 0 and not letta else null
        if letta:
            var ol := u * 7
            col = int(luci_lette[ol])
            inte = luci_lette[ol + 1]
            scal = luci_lette[ol + 2]
            halo = luci_lette[ol + 3]
            cx = luci_lette[ol + 4]
            cy = luci_lette[ol + 5]
            stv = luci_lette[ol + 6]
        if md_l != null:
            var xv_set := false
            var yv_set := false
            var xv := 0.0
            var yv := 0.0
            for ch in md_l:
                var slot: int = int(chiavi_l.get(str(ch), 0))
                if slot == 0:
                    continue
                var v = md_l[ch]
                if slot == 1:
                    col = _conv_colore_live(v, 0x00FFFF)
                elif slot == 2:
                    inte = _a_float(v, 10.0)
                elif slot == 3:
                    scal = _a_float(v, 1.0)
                elif slot == 4:
                    xv_set = true
                    xv = _a_float(v, 0.0)
                elif slot == 5:
                    yv_set = true
                    yv = _a_float(v, 0.0)
                elif slot == 6:
                    halo = _a_float(v, 28.0)
                elif slot == 7:
                    stv = _a_float(v, 0.0)
            if xv_set or yv_set:
                var ox2 := u * 6
                var hx_ok := luci_xy[ox2] != 0.0
                var hx := luci_xy[ox2 + 1]
                var hy_ok := luci_xy[ox2 + 2] != 0.0
                var hy := luci_xy[ox2 + 3]
                if xv_set:
                    hx_ok = true
                    hx = xv
                if yv_set:
                    hy_ok = true
                    hy = yv
                if hx_ok and hy_ok:
                    cx = hx
                    cy = hy
                else:
                    cx = luci_xy[ox2 + 4]
                    cy = luci_xy[ox2 + 5]
        if ver_l >= 0 and not letta:
            var os := u * 7
            luci_lette[os] = float(col)
            luci_lette[os + 1] = inte
            luci_lette[os + 2] = scal
            luci_lette[os + 3] = halo
            luci_lette[os + 4] = cx
            luci_lette[os + 5] = cy
            luci_lette[os + 6] = stv
            luci_ver[u] = ver_l
        var viva := 0.0
        if luci_obj != null:
            var lid: int = luci_id[u]
            if condivisa:
                if lid < 0:
                    var nl: String = luci_nl[u]
                    _aggiungi_luce_condivisa(nl)
                    if _luci_id.has(nl):
                        lid = int(_luci_id[nl])
                        luci_id[u] = lid
                        luci_mia[u] = 1 if _luci_mie.has(nl) else 0
                if lid >= 0:
                    if luci_mia[u] != 0:
                        _sincronizza_luce(luci_nl[u])
                    viva = float(todas[lid]) if lid < n_todas else float(luci_obj.intensita(lid))
            elif lid >= 0:
                viva = float(todas[lid]) if lid < n_todas else float(luci_obj.intensita(lid))
            # Intensity / IntensityScale scritti dallo script (light.cpp put_Intensity, put_IntensityScale): prima la forza
            # si leggeva una volta sola, e una luce entrata nel motore durante un lampo restava accesa per sempre
            if lid >= 0 and con_forza and inte * scal != luci_forza[u]:
                luci_forza[u] = inte * scal
                luci_obj.imposta_forza(lid, inte * scal)
                viva = float(luci_obj.intensita(lid))
        else:
            var st_cl := stv
            if st_cl < 0.0:
                st_cl = 1.0
            elif st_cl > 1.0:
                st_cl = 1.0
            viva = inte * scal * st_cl
        if _foto_attiva:
            viva = _foto_viva(luci_nl[u], inte, scal, viva)   # G8: luci forzate (Play2D.cpp:3748-3761)
        var o7 := u * 7
        luci_f[o7] = viva
        luci_f[o7 + 1] = float(col)
        luci_f[o7 + 2] = inte
        luci_f[o7 + 3] = scal
        luci_f[o7 + 4] = cx
        luci_f[o7 + 5] = cy
        luci_f[o7 + 6] = halo
    # 6) flasher
    var fla_pid: PackedInt32Array = p2d["fla_pid"]
    var fla_base: PackedFloat64Array = p2d["fla_base"]
    var fla_pack: PackedFloat64Array = p2d["fla_pack"]
    var fla_imm_dif: PackedStringArray = p2d["fla_imm_dif"]
    var fla_ha_imm: PackedByteArray = p2d["fla_ha_imm"]
    var fla_lm_nl: PackedStringArray = p2d["fla_lm_nl"]
    var fla_lm_pid: PackedInt32Array = p2d["fla_lm_pid"]
    var fla_lm_esiste: PackedByteArray = p2d["fla_lm_esiste"]
    var fla_lm_id: PackedInt32Array = p2d["fla_lm_id"]
    var fla_lm_mia: PackedByteArray = p2d["fla_lm_mia"]
    var fla_lm_state: PackedFloat64Array = p2d["fla_lm_state"]
    var fla_f: PackedFloat64Array = p2d["fla_f"]
    var fla_b: PackedByteArray = p2d["fla_b"]
    var fla_s: Array = p2d["fla_s"]
    var immagini_pack: Dictionary = p2d["immagini_pack"]
    var chiavi_f: Dictionary = _p2d_chiavi_fla
    var fla_ver: PackedInt64Array = p2d["fla_ver"]
    var fla_letti: Array = p2d["fla_letti"]
    for kf in n_fla:
        var pid4: int = fla_pid[kf]
        var ver_f: int = int(versioni.get(pid4, 0)) if con_ver and pid4 >= 0 else -2
        var letto: bool = ver_f == fla_ver[kf]
        if letto and fla_lm_esiste[kf] == 0 and not _foto_attiva:
            continue   # niente di nuovo dallo script e nessuna luce che lo comanda: valori di prima
        var o16b := kf * 16
        var vis := fla_base[o16b] != 0.0
        var modo := int(fla_base[o16b + 1])
        var col_f := int(fla_base[o16b + 2])
        var alpha := fla_base[o16b + 3]
        var scala := fla_base[o16b + 4]
        var alt := fla_base[o16b + 5]
        var modula := fla_base[o16b + 6]
        var addb := int(fla_base[o16b + 7])
        var align := int(fla_base[o16b + 8])
        var rx := fla_base[o16b + 9]
        var ry := fla_base[o16b + 10]
        var rz := fla_base[o16b + 11]
        var qalt := fla_base[o16b + 12]
        var lm_int := fla_base[o16b + 14]
        var lm_scala := fla_base[o16b + 15]
        var imm: String = fla_imm_dif[kf]
        var ha_imm: bool = fla_ha_imm[kf] != 0
        if letto:
            var lf: Array = fla_letti[kf]
            vis = lf[0]
            modo = lf[1]
            col_f = lf[2]
            alpha = lf[3]
            scala = lf[4]
            alt = lf[5]
            qalt = lf[6]
            modula = lf[7]
            addb = lf[8]
            imm = lf[9]
            ha_imm = lf[10]
            align = lf[11]
            rx = lf[12]
            ry = lf[13]
            rz = lf[14]
        if pid4 >= 0 and not letto:
            var md4 = mem.get(pid4)
            if md4 != null:
                for ch in md4:
                    var clave := str(ch)
                    var slot2: int = int(chiavi_f.get(clave, 0))
                    if slot2 == 0:
                        continue
                    var v = md4[ch]
                    if slot2 == 1:
                        vis = _conv_bool_fla_vis(v)
                    elif slot2 == 2:
                        var b_dmd := bool(v) if v is bool else (float(v) != 0.0 if (v is int or v is float) else (modo == 1))
                        if b_dmd != (modo == 1):
                            modo = 1 if b_dmd else 0
                    elif slot2 == 3:
                        col_f = _conv_colore_live(v, 0x32C832)
                    elif slot2 == 4:
                        alpha = _a_float(v, 100.0)
                    elif slot2 == 5:
                        scala = _a_float(v, 1.0)
                    elif slot2 == 6:
                        alt = _a_float(v, 50.0)
                        qalt = _a_float(v, fla_pack[kf * 4])
                    elif slot2 == 7:
                        modula = _a_float(v, 0.9)
                    elif slot2 == 8:
                        addb = int(roundf(_a_float(v, 0.0)))
                    elif slot2 == 9:
                        if v is String:
                            imm = v
                            ha_imm = immagini_pack.has(imm.to_lower())
                    elif slot2 == 10:
                        if v is bool:
                            align = 1 if v else 0
                        elif v is int or v is float:
                            align = int(v)
                        elif v is String and (v as String).strip_edges().is_valid_int():
                            align = (v as String).strip_edges().to_int()
                    elif slot2 == 11:
                        rx = _a_float(v, fla_pack[kf * 4 + 1])
                    elif slot2 == 12:
                        ry = _a_float(v, fla_pack[kf * 4 + 2])
                    elif slot2 == 13:
                        rz = _a_float(v, fla_pack[kf * 4 + 3])
        if ver_f >= 0 and not letto:
            fla_letti[kf] = [vis, modo, col_f, alpha, scala, alt, qalt, modula, addb, imm, ha_imm, align, rx, ry, rz]
            fla_ver[kf] = ver_f
        var lm_es := fla_lm_esiste[kf] != 0
        var lm_state := fla_lm_state[kf]
        var lm_viva := 0.0
        if lm_es:
            var lm_pid: int = fla_lm_pid[kf]
            if lm_pid >= 0:
                var mdl = mem.get(lm_pid)
                if mdl != null:
                    var vv = mdl.get("intensity", sent)
                    if not is_same(vv, sent):
                        lm_int = _a_float(vv, 10.0)
                    vv = mdl.get("intensityscale", sent)
                    if not is_same(vv, sent):
                        lm_scala = _a_float(vv, 1.0)
                    vv = mdl.get("state", sent)
                    if not is_same(vv, sent):
                        lm_state = _a_float(vv, 0.0)
            if luci_obj != null:
                var lidm: int = fla_lm_id[kf]
                if condivisa:
                    if lidm < 0:
                        var nl2: String = fla_lm_nl[kf]
                        _aggiungi_luce_condivisa(nl2)
                        if _luci_id.has(nl2):
                            lidm = int(_luci_id[nl2])
                            fla_lm_id[kf] = lidm
                            fla_lm_mia[kf] = 1 if _luci_mie.has(nl2) else 0
                    if lidm >= 0:
                        if fla_lm_mia[kf] != 0:
                            _sincronizza_luce(fla_lm_nl[kf])
                        lm_viva = float(todas[lidm]) if lidm < n_todas else float(luci_obj.intensita(lidm))
                elif lidm >= 0:
                    lm_viva = float(todas[lidm]) if lidm < n_todas else float(luci_obj.intensita(lidm))
            else:
                var st_c2 := lm_state
                if st_c2 < 0.0:
                    st_c2 = 1.0
                elif st_c2 > 1.0:
                    st_c2 = 1.0
                lm_viva = lm_int * lm_scala * st_c2
        if _foto_attiva:
            lm_viva = _foto_viva(fla_lm_nl[kf], lm_int, lm_scala, lm_viva)   # G8: luce della lightmap forzata come le altre
        fla_f[o16b] = 1.0 if vis else 0.0
        fla_f[o16b + 1] = float(modo)
        fla_f[o16b + 2] = float(col_f)
        fla_f[o16b + 3] = alpha
        fla_f[o16b + 4] = scala
        fla_f[o16b + 5] = alt
        fla_f[o16b + 6] = modula
        fla_f[o16b + 7] = float(addb)
        fla_f[o16b + 8] = float(align)
        fla_f[o16b + 9] = rx
        fla_f[o16b + 10] = ry
        fla_f[o16b + 11] = rz
        fla_f[o16b + 12] = qalt
        fla_f[o16b + 13] = lm_viva
        fla_f[o16b + 14] = lm_int
        fla_f[o16b + 15] = lm_scala
        fla_b[kf * 2] = 1 if lm_es else 0
        fla_b[kf * 2 + 1] = 1 if ha_imm else 0
        fla_s[kf] = imm
    return {"ball": ball, "parti_f": pf, "parti_b": pb, "parti_i": PackedInt32Array(), "parti_s": ps, "reg": reg,
        "luci_f": luci_f, "fla_f": fla_f, "fla_b": fla_b, "fla_s": fla_s}
