# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): il DISEGNO di Play2D in Godot (passo G2b del piano
## PIANO_GRAFICA_COME_PLAY2D.md). Due parti:
##  1) comandi(): l'ELENCO ORDINATO dei comandi del fotogramma, nello stesso ordine di Render (4034-4198):
##     fondo (copia piena, 4087) -> DrawRestLayer (2685-2693) -> DrawPezziOrdinati (2640-2677: DrawMovedSprite
##     2288-2337 se modo != 0, DrawMovedFrame 2719-2743 se mobile con camera, altrimenti DrawFrame 2523-2528) ->
##     DrawLights (G1b, DrawLightsPass 2821-3065) -> DrawFlashers(false) (3165-3320, cotti con DrawBakedSprite
##     3139-3163; vivi con le uv di RenderSetup e la copia velata, G4) -> palette (DrawParts flippers = 2, 2369-2475,
##     disegno 2462-2471) -> palline
##     (con distanza.bin 4100-4121: DrawBallMasked 1580-2031 per mezzo di Play2DPalla (G5: pallina intera col
##     comando «palla» oppure toppa RGBA sul riquadro col comando «palla_toppa»); senza il ramo vecchio 4122-4132
##     con DrawBall 1530-1544, sopra.png e soglia_sopra) -> DrawParts(true) (sopra le palline, 4109; solo con
##     distanza.bin) -> DrawFlashers(true) (4134). FitVerts (4048-4059, 92-99) NON e' nei comandi: e' la
##     trasformazione del nodo (adatta_a, la stessa formula di 4052-4061).
##     Ogni comando: {passo, tipo, pagina, angoli, uv, colore, fusione}.
##      - passo: "fondo", "riposo", "pezzi", "luci", "flasher_bassi", "palette", "palline", "sopra",
##        "sopra_palline", "flasher_alti".
##      - tipo: "quad" (quadro texturato di una pagina), "palla" (pallina intera: DrawBall 1530-1544),
##        "palla_toppa" (toppa RGBA8 della pallina mascherata, G5: ha in piu' indice, x0, y0, w, h, pixel e
##        pagina = -1: la texture PATCH x PATCH e' di Play2DVista, una per pallina come s_covers),
##        "flasher_vivo" (flasher vivo, G4: ha in piu' nome, immagine, modula, add_blend, punti = i 4 punti del flasher
##        in unita' del tavolo (GetPlay2DQuad) e pagina = -1; il velo si applica al disegno, solo nel passo
##        flasher_bassi, come DrawFlashers 3271-3278).
##      - pagina: indice dell'atlante (int) oppure "fondo" / "sopra" / "palla".
##      - angoli: 4 Vector2 in PIXEL DELLA COTTURA, ordine TR, TL, BR, BL come DrawQuad/DrawMovedSprite (per
##        "flasher_vivo" restano nell'ordine dei 4 punti di Play2D.cpp 3217-3245).
##      - uv: 4 Vector2 nello stesso ordine degli angoli (per "flasher_vivo" sono le tu/tv di RenderSetup,
##        parts/flasher.cpp 906-926: fonte.flasher_uv).
##      - colore: Color (vColor_Intensity del C++: l'alfa scala l'rgb, l'alfa del texel resta quello; per
##        "flasher_vivo" l'alfa e' alphaPiena di FlasherAlphaFull).
##      - fusione: "mix" (SRC_ALPHA/INVSRC_ALPHA) | "add" (SRC_ALPHA/ONE) | "copia" (senza fusione) |
##        "add_dst_alpha" (DST_ALPHA/ONE, bagliore premoltiplicato) | "flasher_vivo".
##     Le coordinate di Play2D sono in spazio clip: qui si convertono in pixel della cottura con l'inverso di
##     quello che fa il C++ (x_px = (x+1)/2*larghezza, y_px = (1-y)/2*altezza, larghezza/altezza = s_bakedW/H).
##  2) _draw(): l'esecutore. Carica UNA volta le pagine da Play2DDati (Texture2D), disegna i comandi in ordine con
##     canvas item di RenderingServer (uno per gruppo di comandi con la stessa fusione, z_index crescente per
##     conservare l'ordine) e uno shader per fusione (play2d_quad*.gdshader); il flasher vivo usa lo shader di F1b
##     grafica/flasher_vivo.gdshader con l'immagine velata se il flasher e' basso (G4, Play2D.cpp 3271-3281).
##     LIMITE dichiarato: "add_dst_alpha" moltiplica il bagliore per l'alfa di fondo.png nello stesso punto (Godot
##     non ha DST_ALPHA); vedi G2b_rapporto.md.
class_name Play2DVista
extends Node2D

## G5c (18/12/2026): il disegno in C++ (Play2DDisegnoCpp, copiato da VUPIICS Play2D.cpp): costruisce l'elenco dei
## comandi (fondo, riposo, pezzi ordinati, luci, flasher, palette, sopra le palline) dagli array di stato vivo che
## Play2DFonteTPS.istantanea_play2d() prepara una volta per fotogramma. Se la classe non c'e' o la fonte non la sa
## dare (fonte finta delle prove), resta il GDScript di sempre (comandi_gdscript).
var _cpp = null
var _cpp_pronto := false
# F6: --senza_accesi spegne in C++ il taglio dei quad add* alle celle accese (usa_accesi(false))
var _senza_accesi := false
## F15 (01/01/2027): le coperture delle palline visibili si calcolano tutte insieme su piu' core
## (Play2DPallaCpp.maschere). Sono pronte nello stesso fotogramma, quindi nessun ritardo nel disegno.
## Interruttore: --senza_piu_core la riporta a una pallina alla volta (palline_piu_core = false).
## Prova: con l'interruttore acceso e spento i pixel del disegno sono uguali.
## Problemi e rimedi: se una pallina viene disegnata sbagliata, spegnere con --senza_piu_core.
var palline_piu_core := true
## F17 (01/01/2027): l'elenco dei comandi si prepara sul secondo core mentre il primo calcola la fisica dopo, come il
## RenderThread di VUPIICS. Al fotogramma N si disegna l'elenco preparato durante il fotogramma prima, poi si fotografa
## lo stato N e lo si affida a WorkerThreadPool: il disegno ha un fotogramma di ritardo.
## Interruttore: --senza_secondo_core riporta tutto sul filo principale, senza ritardo (secondo_core = false).
## Prova: comandi() chiamata da fuori da' sempre lo stato di adesso, uguale con l'interruttore acceso e spento.
## Problemi e rimedi: blocchi o disegno sbagliato -> --senza_secondo_core. Mentre il lavoro e' in corso il filo
## principale non deve toccare _cpp ne' Play2DPalla: prima si chiama _finisci_secondo() (o _ferma_padrone()).
var secondo_core := true
var _sc_task := -1            # lavoro in corso sul secondo core (-1 = nessuno)
var _sc_foto := {}            # palline, viste, pose dello stato fotografato
var _sc_scatola: Array = []   # [comandi del C++, coperture], li scrive il secondo core
var _sc_fotogramma := -1      # fotogramma in cui e' partito il lavoro: un elenco piu' vecchio di uno si butta
static var _sc_padrone := 0   # una sola vista alla volta: Play2DPalla._cpp e' in comune
# G5d: i quad del fotogramma li prepara e disegna il C++ se la libreria ha disegna_quad
var _quad_cpp := ClassDB.class_exists("Play2DDisegnoCpp") and ClassDB.class_has_method("Play2DDisegnoCpp", "disegna_quad")

# Caricati per percorso: il file compila anche senza la cache delle classi globali (stessa scelta di G0/G1).
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DFonte := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd")
const Play2DScelte := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_scelte.gd")
const Play2DLuci := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_luci.gd")
const Play2DPalla := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_palla.gd")
const Play2DVelo := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_velo.gd")

const SHADER_QUAD := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_quad.gdshader")
const SHADER_ADD := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_quad_add.gdshader")
const SHADER_COPIA := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_quad_copia.gdshader")
const SHADER_DST_ALPHA := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_quad_add_dst_alpha.gdshader")
## Q1: shader dell'alfa finale (Play2D.cpp 4177-4196): rilegge i colori dello schermo e scrive gli stessi con alfa 1
const SHADER_ALFA := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_alfa.gdshader")
## G8 (19/12/2026): shader del flasher vivo, uno per fusione di VUPIICS (Play2D.cpp:3285-3310): AB_NONE (mix) e
## AB_ABSORB (premul_alpha) sono formule chiuse che non leggono lo schermo; AB_ADD legge lo schermo e vuole una copia
## fresca prima di ogni flasher (vedi _copia_schermo). Prima un solo shader (grafica/flasher_vivo.gdshader) leggeva
## lo schermo per tutti: la copia resta la stessa fra un canvas item e l'altro, cosi' i flasher si sovrascrivevano a
## vicenda e il passaggio finale dell'alfa (Q1) li cancellava tutti.
const SHADER_FLASHER_MIX := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_flasher_mix.gdshader")
const SHADER_FLASHER_ADD := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_flasher_add.gdshader")
const SHADER_FLASHER_ABS := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_flasher_abs.gdshader")

## Play2D.cpp:2727 (constexpr float DZ = 10.f, misura dei pixel per unita' alle due altezze di DrawMovedFrame)
const DZ_MOBILE := 10.0
## Estensioni delle immagini del tavolo per il flasher vivo (come vista_2d.gd _fla_texture)
const EST_IMMAGINI := ["png", "webp", "jpg", "jpeg", "bmp"]

## Cache delle texture per percorso: le pagine si caricano una volta sola (anche fra piu' Play2DVista).
static var _cache_texture := {}
## F6: griglie delle celle accese per le pagine atlas (percorso -> [griglia, w, h])
static var _cache_griglie := {}

## La cottura (Play2DDati, G0)
var dati: Play2DDati
## Lo stato vivo (Play2DFonte, G1a/G1b/G2a)
var fonte: Play2DFonte
## Le decisioni dei pezzi (G1a)
var scelte: Play2DScelte
## Le decisioni di luci e flasher (G1b)
var luci: Play2DLuci
## Cartella delle immagini del tavolo per i flasher vivi (desc["vpx_immagini"] in TPS); "" = non disponibile
var cartella_immagini := ""
## Fornitore alternativo delle immagini dei flasher vivi: Callable(nome: String) -> Texture2D (facoltativo)
var fornitore_immagine: Callable = Callable()
## Aspetto dello schermo di uscita (larghezza/altezza) per il raggio verticale della pallina senza camera della
## cottura (Play2D.cpp:1538/1591); 0 = usa l'aspetto della cottura. Lo imposta adatta_a().
var aspetto_uscita := 0.0
## s_fitX / s_fitY (Play2D.cpp:88, 4048-4059)
var fit_x := 1.0
var fit_y := 1.0
## true: il nodo si adatta da solo alla dimensione del viewport (adatta_a in _ready e quando cambia)
var adatta_da_sola := true
## G7: nel gioco il nodo ridisegna a ogni fotogramma (comandi() + _draw dopo la fisica, dallo stato vivo della fonte)
var ridisegna_ogni_fotogramma := false
## E1 (19/12/2026): il passaggio dell'alfa finale (Play2D.cpp:4177-4196, _disegna_alfa) copre TUTTA la finestra e serve
## al gioco a schermo intero: quando Play2DVista è dentro un'altra vista (l'EDITOR) coprirebbe tutto, quindi lì si spegne.
## Predefinito true = come sempre nel gioco.
var alfa_finale := true

var _pagine := {}             # chiave (int pagina o "fondo"/"sopra"/"palla") -> Texture2D
var _s_parti: Array = []      # s_parts (Play2D.cpp:1257): parti di dati.parti con almeno un fotogramma
var _parti_per_voce := {}     # "nome\tipo" -> Dictionary della parte (luce/luce_alone e script/script_rot hanno lo stesso nome!)
var _img_cache := {}          # nome immagine tavolo -> Texture2D (flasher vivi)
var _materiali := {}          # "mix"/"add"/"copia"/"add_dst_alpha" -> ShaderMaterial
var _voci: Array = []         # canvas item di RenderingServer (pool): {rid: RID, mats: {mix, add, abs} di SHADER_FLASHER_*}
var _alfa_rid := RID()        # Q1: canvas item dell'alfa finale (a tutto schermo, sopra tutti i comandi)
var _alfa_mat: ShaderMaterial = null
## G8 (19/12/2026): nodi BackBufferCopy del pool per la copia fresca dello schermo (una per flasher AB_ADD e una per
## l'alfa finale). _bb_usate conta quelle di questo fotogramma; _inizia_copie/_fine_copie le preparano e nascondono.
var _copie_bb: Array = []
var _bb_usate := 0
var _covers := {}             # indice pallina visibile -> {img: Image PATCH x PATCH, tex: Array[ImageTexture]} (s_covers, 628-632)
var _cover_frame := 0         # s_coverFrame (Play2D.cpp:626): fotogramma del giro COVER_RING
var _velo_imgs := {}          # "flasher|immagine" -> Texture2D della copia velata (s_veloImgs, Play2D.cpp:82)
var _velo_no := {}            # "flasher|immagine" -> true: copia velata impossibile, non si ritenta (s_veloNo, 83)
var _velo_imgs_bytes := 0     # s_veloImgsBytes (Play2D.cpp:86): byte delle copie velate calcolate
var _velo_in_corso := {}      # "flasher|immagine" -> {"task": int, "esito": Array} copia velata in calcolo in un altro thread
var velo_subito := false      # prove: calcola la copia subito, senza thread
var _ultima_dim := Vector2.ZERO
## Quante volte _draw ha eseguito il disegno (per le prove)
var disegni_eseguiti := 0
## G5c (18/12/2026): MISURA per fotogramma, accesa solo da --misura_play2d (o da Play2DVista.misura = true nelle
## prove). Tempi in ms totali per nome (misura_tempi) e numero di chiamate (misura_conta): la media per fotogramma
## si ottiene dividendo per «misura_fotogrammi». A misura spenta non costa niente.
static var misura := false
static var _misura_controllata := false
static var misura_fotogrammi := 0
static var misura_tempi := {}
static var misura_conta := {}

static func misura_aggiungi(nome: String, ms: float, n := 1) -> void:
	misura_tempi[nome] = float(misura_tempi.get(nome, 0.0)) + ms
	misura_conta[nome] = int(misura_conta.get(nome, 0)) + n

static func _t_inizio() -> int:
	return Time.get_ticks_usec() if misura else 0

static func _t_fine(nome: String, t0: int) -> void:
	if misura:
		misura_aggiungi(nome, float(Time.get_ticks_usec() - t0) / 1000.0)

static func misura_azzera() -> void:
	misura_tempi.clear()
	misura_conta.clear()
	misura_fotogrammi = 0

## G5c: righe del riepilogo della misura (stampate da _exit_tree quando la misura e' accesa).
func _righe_misura() -> PackedStringArray:
	var righe := PackedStringArray()
	var n := maxf(float(misura_fotogrammi), 1.0)
	righe.append("MISURA_PLAY2D fotogrammi %d (media per fotogramma in ms)" % misura_fotogrammi)
	for chiave in misura_tempi:
		var conteggio: int = int(misura_conta.get(chiave, 0))
		if str(chiave).begins_with("create.") or str(chiave).begins_with("update."):
			continue
		righe.append("  %-24s %7.3f ms  (chiamate %d, per chiamata %.3f ms)" % [str(chiave), float(misura_tempi[chiave]) / n,
			conteggio, float(misura_tempi[chiave]) / maxf(float(conteggio), 1.0)])
	for chiave in misura_conta:
		var c: String = str(chiave)
		if c.begins_with("create.") or c.begins_with("update."):
			righe.append("  %-24s %7.3f per fotogramma (totali %d)" % [c, float(misura_conta[c]) / n, int(misura_conta[c])])
	return righe


func _init(dati_: Play2DDati, fonte_: Play2DFonte) -> void:
	if not _misura_controllata:
		_misura_controllata = true
		for a in OS.get_cmdline_user_args():
			if str(a) == "--misura_play2d":
				misura = true
	for a in OS.get_cmdline_user_args():
		if str(a) == "--senza_accesi":
			_senza_accesi = true
		if str(a) == "--senza_piu_core":
			palline_piu_core = false
		if str(a) == "--senza_secondo_core":
			secondo_core = false
	dati = dati_
	fonte = fonte_
	scelte = Play2DScelte.new(dati, fonte)
	luci = Play2DLuci.new(dati, fonte)
	_carica_pagine()
	_prepara_parti()
	_crea_materiali()
	_prepara_cpp()
	_ferma_padrone()   # un'altra vista potrebbe usare Play2DPalla sul secondo core
	Play2DPalla.prepara_cpp(dati)


func _ready() -> void:
	if adatta_da_sola:
		adatta_a(get_viewport_rect().size)
	if misura:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	set_process(true)


func _process(_delta: float) -> void:
	if adatta_da_sola:
		var dim := get_viewport_rect().size
		if dim != _ultima_dim:
			adatta_a(dim)
	if ridisegna_ogni_fotogramma:
		queue_redraw()


func _exit_tree() -> void:
	_finisci_secondo()
	_chiudi_velo_in_corso()
	_libera_voci()
	if misura and misura_fotogrammi > 0:
		for riga in _righe_misura():
			print(riga)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_finisci_secondo()
		_libera_voci()


func _chiudi_velo_in_corso() -> void:
	# Aspetta le copie velate in calcolo in altri thread prima di lasciarle andare.
	for k in _velo_in_corso:
		var vc: Dictionary = _velo_in_corso[k]
		WorkerThreadPool.wait_for_task_completion(int(vc["task"]))
	_velo_in_corso.clear()


func _libera_voci() -> void:
	_finisci_secondo()
	if _cpp != null and _cpp.has_method("dimentica_voci"):
		_cpp.call("dimentica_voci")
	for v in _voci:
		var rid: RID = v["rid"]
		if rid.is_valid():
			RenderingServer.free_rid(rid)
	_voci.clear()
	_covers.clear()
	if _alfa_rid.is_valid():
		RenderingServer.free_rid(_alfa_rid)
		_alfa_rid = RID()
		_alfa_mat = null


# ---------------------------------------------------------------------------------------------------------------------
# Pagine e materiali

static func _texture_file(percorso: String) -> Texture2D:
	# Play2D.cpp:644-652 (LoadLayer) e 1015-1025 (fondo, sopra, palla, pagine di atlante): TPS carica l'immagine come
	# Texture2D; la cache statica evita di ricaricare 4 pagine da 2048 x 2048 per ogni nodo.
	if percorso == "" or not FileAccess.file_exists(percorso):
		return null
	if _cache_texture.has(percorso):
		return _cache_texture[percorso]
	var img := Image.load_from_file(percorso)
	var tex: Texture2D = null
	if img != null:
		if percorso.get_file().begins_with("atlas") and ClassDB.class_has_method("Play2DDisegnoCpp", "griglia_accesa"):
			var gimg := img
			if img.get_format() != Image.FORMAT_RGBA8:
				gimg = Image.new()
				gimg.copy_from(img)
				gimg.convert(Image.FORMAT_RGBA8)
			var griglia: PackedByteArray = ClassDB.class_call_static("Play2DDisegnoCpp", "griglia_accesa",
				gimg.get_data(), gimg.get_width(), gimg.get_height())
			_cache_griglie[percorso] = [griglia, gimg.get_width(), gimg.get_height()]
		tex = ImageTexture.create_from_image(img)
		Barra.passo("foglio")
		if misura:
			misura_aggiungi("create.pagina", 0.0)
	_cache_texture[percorso] = tex
	return tex


func _carica_pagine() -> void:
	# Play2D.cpp:1015-1017: LoadLayer(s_fondo), LoadLayer(s_sopra), LoadLayer(s_palla)
	_pagine.clear()
	var t_fondo := _texture_file(dati.fondo)
	if t_fondo != null:
		_pagine["fondo"] = t_fondo
	var t_sopra := _texture_file(dati.sopra)
	if t_sopra != null:
		_pagine["sopra"] = t_sopra
	var t_palla := _texture_file(dati.palla)
	if t_palla != null:
		_pagine["palla"] = t_palla
	# Play2D.cpp:1018-1025: pagine di atlante atlas.png, atlas_1.png, ...
	for i in dati.atlas.size():
		var t := _texture_file(dati.atlas[i])
		if t != null:
			_pagine[i] = t


func _prepara_parti() -> void:
	# Play2D.cpp:1257: if (!sp.frames.empty()) s_parts.push_back(...)
	_s_parti.clear()
	_parti_per_voce.clear()
	for p in dati.parti:
		var sp: Dictionary = p
		var chiave := _chiave_voce(str(sp["nome"]), str(sp["tipo"]))
		if not _parti_per_voce.has(chiave):
			_parti_per_voce[chiave] = sp
		var frames = sp.get("fotogrammi", null)
		if frames is Array and (frames as Array).size() > 0:
			_s_parti.append(sp)


static func _chiave_voce(nome: String, tipo: String) -> String:
	# Un pezzo del tavolo ha piu' parti nella cottura con lo stesso nome (luce e luce_alone, script e script_rot,
	# flasher e flasher_alone): le voci di G1a/G1b portano nome E tipo, quindi si cerca per tutti e due.
	return nome + "\t" + tipo


func _parte_divoce(nome: String, tipo: String):
	var sp = _parti_per_voce.get(_chiave_voce(nome, tipo))
	if sp is Dictionary:
		return sp
	return null


func _crea_materiali() -> void:
	_materiali.clear()
	_materiali["mix"] = _nuovo_materiale(SHADER_QUAD)
	_materiali["add"] = _nuovo_materiale(SHADER_ADD)
	_materiali["copia"] = _nuovo_materiale(SHADER_COPIA)
	var dst := _nuovo_materiale(SHADER_DST_ALPHA)
	dst.set_shader_parameter("fondo", _pagine.get("fondo", null))
	dst.set_shader_parameter("cotto", Vector2(dati.baked_w, dati.baked_h))
	_materiali["add_dst_alpha"] = dst


## Materiale del solo fondo: lo usa stati_fondo.gd per cambiare la luce del tavolo.
func materiale_fondo() -> ShaderMaterial:
	return _materiali.get("copia", null)


static func _nuovo_materiale(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


func texture_pagina(pagina) -> Texture2D:
	return _pagina_texture(pagina)


func _pagina_texture(pagina) -> Texture2D:
	if pagina is int:
		return _pagine.get(int(pagina), null)
	if pagina is String:
		return _pagine.get(str(pagina), null)
	return null


func _pagina_esiste(pagina) -> bool:
	# Play2D.cpp:146-150 Page(fr).sampler != nullptr: in TPS la pagina esiste se la texture e' stata caricata
	return _pagina_texture(pagina) != null


# ---------------------------------------------------------------------------------------------------------------------
# Trasformazione del nodo: i pixel della cottura sullo schermo mantenendo le proporzioni (Play2D.cpp:4048-4061)

func adatta_a(dim_uscita: Vector2) -> void:
	# F17: il gioco la chiama a ogni fotogramma; il lavoro in corso si butta solo se la misura cambia davvero
	if dim_uscita != _ultima_dim:
		_finisci_secondo()
	_ultima_dim = dim_uscita
	var w_out := maxf(1.0, dim_uscita.x)
	var h_out := maxf(1.0, dim_uscita.y)
	aspetto_uscita = w_out / h_out
	# Play2D.cpp:4051-4061
	var out_aspect := w_out / h_out
	var baked_aspect := dati.baked_w / maxf(1.0, dati.baked_h)
	fit_x = 1.0
	fit_y = 1.0
	if dati.baked_w > 1.0 and absf(out_aspect / baked_aspect - 1.0) > 0.005:
		if out_aspect > baked_aspect:
			fit_x = baked_aspect / out_aspect
		else:
			fit_y = out_aspect / baked_aspect
	# Un punto (px, py) della cottura va in clip con FitVerts (v.x *= fit_x, v.y *= fit_y) e poi sullo schermo:
	#  x_schermo = px * (fit_x * w_out / baked_w) + (1 - fit_x) * 0.5 * w_out
	#  y_schermo = py * (fit_y * h_out / baked_h) + (1 - fit_y) * 0.5 * h_out
	var sx := fit_x * w_out / dati.baked_w
	var sy := fit_y * h_out / dati.baked_h
	var off := Vector2((1.0 - fit_x) * 0.5 * w_out, (1.0 - fit_y) * 0.5 * h_out)
	transform = Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), off)


# ---------------------------------------------------------------------------------------------------------------------
# ELENCO DEI COMANDI (puro: nessun disegno, si prova senza finestra)

func comandi() -> Array:
	# F17: chi la chiama vuole lo stato di adesso; prima si aspetta ogni lavoro sul secondo core
	_finisci_secondo()
	_ferma_padrone()
	var t0 := _t_inizio()
	if _cpp != null:
		var out_cpp: Array = _comandi_cpp()
		_t_fine("comandi() totale", t0)
		return out_cpp
	var out: Array = comandi_gdscript()
	_t_fine("comandi() totale", t0)
	return out


## G5c: prepara Play2DDisegnoCpp con i dati fissi della cottura e del tavolo (una volta per Play2DVista). Falso se
## la classe C++ manca o la fonte non prepara l'istantanea: in quel caso comandi() resta il GDScript.
func _prepara_cpp() -> bool:
	_finisci_secondo()
	_cpp = null
	_cpp_pronto = false
	if not ClassDB.class_exists("Play2DDisegnoCpp"):
		return false
	if not fonte.has_method("prepara_istantanea_play2d"):
		return false
	var cfg = fonte.prepara_istantanea_play2d(dati, scelte, luci, _s_parti, _pagine)
	if not (cfg is Dictionary) or (cfg as Dictionary).is_empty():
		return false
	var c = ClassDB.instantiate("Play2DDisegnoCpp")
	if c == null or not bool(c.call("configura", cfg)):
		return false
	_cpp = c
	_cpp_pronto = true
	# F6: passa al C++ le griglie delle celle accese delle pagine atlas (indice = indice in dati.atlas)
	if ClassDB.class_has_method("Play2DDisegnoCpp", "imposta_griglia"):
		for i in dati.atlas.size():
			var pth := str(dati.atlas[i])
			if _cache_griglie.has(pth):
				var gr: Array = _cache_griglie[pth]
				_cpp.call("imposta_griglia", i, gr[0], int(gr[1]), int(gr[2]))
	if _senza_accesi and ClassDB.class_has_method("Play2DDisegnoCpp", "usa_accesi"):
		_cpp.call("usa_accesi", false)
	return true


## G5c: comandi() per mezzo di Play2DDisegnoCpp: una chiamata con lo stato vivo in blocco (istantanea), poi si
## aggiungono le palline (Play2DPalla, G5b) al loro posto fra «prima» e «dopo».
func _comandi_cpp() -> Array:
	var t0 := _t_inizio()
	var foto := _fotografa()
	_t_fine("istantanea", t0)
	t0 = _t_inizio()
	var scatola: Array = [null, null]
	_calcola(_cpp, dati, foto, false, palline_piu_core, scatola)
	_t_fine("cpp.comandi", t0)
	t0 = _t_inizio()
	var out := _assembla(scatola[0], foto, scatola[1])
	_t_fine("assemblaggio+palline", t0)
	return out


## F17: lo stato vivo di adesso, tutto quello che serve a _calcola e _assembla. Solo sul filo principale e solo quando
## nessun lavoro e' in corso: pose_attive scrive in scelte._posa_disegnata, che e' in comune col C++.
func _fotografa() -> Dictionary:
	var palline: Array = fonte.palline()
	var stato = fonte.istantanea_play2d(palline)
	# Play2D.cpp:4104-4108: DrawBallMasked per ogni pallina visibile; idx = n++ (solo le visibili)
	var viste: Array = []
	for b in palline:
		if bool((b as Dictionary).get("visibile", true)):
			viste.append(b)
	var pose = null
	if not dati.distanza.is_empty() and not viste.is_empty() and dati.ha_vp and Play2DPalla._cpp_esiste():
		pose = Play2DPalla.pose_attive(dati, scelte)
	return {"stato": stato, "palline": palline, "viste": viste, "pose": pose}


## F17: il calcolo, sul filo principale o sul secondo core. Usa solo i suoi argomenti: niente nodi, fonte o scelte.
## Scrive in scatola[0] i comandi del C++ e in scatola[1] le coperture delle palline (null = una alla volta, dopo).
static func _calcola(cpp, dati_: Play2DDati, foto: Dictionary, con_lotti: bool, piu_core: bool, scatola: Array) -> void:
	if con_lotti:
		cpp.call("usa_lotti", true)
	scatola[0] = cpp.call("comandi", foto["stato"])
	if con_lotti:
		cpp.call("usa_lotti", false)
	scatola[1] = null
	# F15: tutte le palline insieme con Play2DPallaCpp.maschere (piu' core)
	var viste: Array = foto["viste"]
	if piu_core and foto["pose"] != null and not dati_.distanza.is_empty() and viste.size() >= 2:
		scatola[1] = Play2DPalla.maschere(dati_, viste, null, foto["pose"], true)


## F17: mette insieme i comandi del C++ e le palline, nell'ordine di Play2D. Solo sul filo principale.
func _assembla(r, foto: Dictionary, fatte) -> Array:
	var palline: Array = foto["palline"]
	var out: Array = []
	if r is Dictionary:
		var rd: Dictionary = r
		out.append_array(rd.get("prima", []))
		if not dati.distanza.is_empty():
			# Play2D.cpp:4104-4108: DrawBallMasked per ogni pallina visibile; idx = n++ (solo le visibili)
			var pose = foto["pose"]
			var n_vis := 0
			for b in foto["viste"]:
				var gia = null
				if fatte is Array and n_vis < (fatte as Array).size():
					gia = fatte[n_vis]
				_aggiungi_palla(out, "palline", b, n_vis, true, pose, gia)
				n_vis += 1
			# Play2D.cpp:4109: DrawParts(rd, mvp, true)
			out.append_array(rd.get("sopra_palline", []))
		else:
			# Play2D.cpp:4122-4132: cartelle vecchie senza distanza.bin
			for b in palline:
				var ba: Dictionary = b
				if bool(ba.get("visibile", true)) and (ba["pos"] as Vector3).z < dati.soglia_sopra:
					_aggiungi_palla(out, "palline", ba)
			out.append_array(rd.get("sopra_palline", []))
			for b in palline:
				var ba2: Dictionary = b
				if bool(ba2.get("visibile", true)) and (ba2["pos"] as Vector3).z >= dati.soglia_sopra:
					_aggiungi_palla(out, "palline", ba2)
		# Play2D.cpp:4134: DrawFlashers(rd, mvp, true)
		out.append_array(rd.get("dopo", []))
	return out


# ---------------------------------------------------------------------------------------------------------------------
# F17: il secondo core

## Vero se il fotogramma si puo' preparare sul secondo core. Senza camera della cottura o senza Play2DPallaCpp la
## pallina leggerebbe lo stato vivo e non quello fotografato: in quel caso resta tutto sul filo principale.
func _puo_secondo() -> bool:
	return secondo_core and _cpp != null and not misura and not dati.distanza.is_empty() and ridisegna_ogni_fotogramma \
		and dati.ha_vp and Play2DPalla._cpp_esiste() \
		and not OS.has_feature("web") and OS.get_processor_count() >= 2 and (_sc_padrone == 0 or _sc_padrone == get_instance_id())


## Fotografa lo stato di adesso e lo affida al secondo core. Da qui a _raccogli_secondo/_finisci_secondo il filo
## principale non tocca _cpp ne' Play2DPalla.
func _lancia_secondo(con_lotti: bool) -> void:
	_finisci_secondo()
	_sc_foto = _fotografa()
	_sc_scatola = [null, null]
	_sc_fotogramma = Engine.get_process_frames()
	_sc_padrone = get_instance_id()
	# le palline su altri core da dentro un lavoro occupano un core in attesa: con meno di 4 core si fanno dopo, una
	# alla volta, sul filo principale (stessi pixel), cosi' il lavoro non puo' restare senza core liberi
	var piu_core := palline_piu_core and OS.get_processor_count() >= 4
	var lavoro := _calcola.bind(_cpp, dati, _sc_foto, con_lotti, piu_core, _sc_scatola)
	_sc_task = WorkerThreadPool.add_task(lavoro, true, "disegno TPS")


## L'elenco preparato durante il fotogramma prima; null se non c'e' o se e' piu' vecchio di un fotogramma (vista
## rimasta nascosta): allora chi chiama lo calcola subito.
func _raccogli_secondo():
	if _sc_task < 0:
		return null
	if Engine.get_process_frames() - _sc_fotogramma > 1:
		_finisci_secondo()
		return null
	WorkerThreadPool.wait_for_task_completion(_sc_task)
	_sc_task = -1
	var out := _assembla(_sc_scatola[0], _sc_foto, _sc_scatola[1])
	_sc_foto = {}
	_sc_scatola = []
	return out


## Aspetta il lavoro in corso, se c'e', e lo butta. Dopo, _cpp e Play2DPalla sono di nuovo del filo principale.
func _finisci_secondo() -> void:
	if _sc_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_sc_task)
		_sc_task = -1
	_sc_foto = {}
	_sc_scatola = []
	if _sc_padrone == get_instance_id():
		_sc_padrone = 0


## Ferma il lavoro di un'altra vista prima di usare Play2DPalla da questa (la classe C++ e' una sola per tutte).
static func _ferma_padrone() -> void:
	if _sc_padrone == 0:
		return
	var vista = instance_from_id(_sc_padrone)
	if vista != null:
		vista._finisci_secondo()
	_sc_padrone = 0


## Il disegno di sempre in GDScript (riferimento e ripiego quando Play2DDisegnoCpp non c'e').
func comandi_gdscript() -> Array:
	_finisci_secondo()
	_ferma_padrone()
	var out: Array = []
	var t0 := _t_inizio()
	# Play2D.cpp:4087: fondo, copia piena (R21E): DrawQuad(rd, s_fondo, -1, -1, 1, 1, 0, 0, 1, 1, MT_FONDO, true)
	if _pagina_esiste("fondo"):
		_aggiungi_drawquad(out, "fondo", "quad", "fondo", -1.0, -1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0, Color(1, 1, 1, 1), "copia")
	_t_fine("passo.fondo", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4088: DrawRestLayer(rd)
	_aggiungi_rest_layer(out)
	_t_fine("passo.riposo", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4092: DrawPezziOrdinati(rd, mvp)
	_aggiungi_pezzi_ordinati(out)
	_t_fine("passo.pezzi", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4093: DrawLights(rd)
	_aggiungi_luci(out)
	_t_fine("passo.luci", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4096: DrawFlashers(rd, mvp, false)
	_aggiungi_flasher(out, "flasher_bassi", false)
	_t_fine("passo.flasher_bassi", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4097: DrawParts(rd, mvp, false, 2) — palette
	var ts := _t_inizio()
	var voci_palette: Array = scelte.palette()
	_t_fine("decisione.palette", ts)
	ts = _t_inizio()
	for voce in voci_palette:
		_aggiungi_voce_drawparts(out, "palette", voce)
	_t_fine("costruzione.palette", ts)
	_t_fine("passo.palette", t0)
	# Play2D.cpp:4100-4132: palline e strato sopra
	if not dati.distanza.is_empty():
		# Play2D.cpp:4104-4108: DrawBallMasked per ogni pallina visibile; idx = n++ (solo le visibili, come 4105-4108)
		t0 = _t_inizio()
		var n_vis := 0
		for b in fonte.palline():
			if bool((b as Dictionary).get("visibile", true)):
				_aggiungi_palla(out, "palline", b, n_vis, true)
				n_vis += 1
		_t_fine("passo.palline", t0)
		t0 = _t_inizio()
		var voci_sopra: Array = scelte.sopra_palline()
		_t_fine("decisione.sopra_palline", t0)
		t0 = _t_inizio()
		# Play2D.cpp:4109: DrawParts(rd, mvp, true)
		for voce in voci_sopra:
			_aggiungi_voce_drawparts(out, "sopra_palline", voce)
		_t_fine("costruzione.sopra_palline", t0)
	else:
		# Play2D.cpp:4122-4132: cartelle vecchie senza distanza.bin: palline basse, sopra.png, palline alte
		t0 = _t_inizio()
		var palline: Array = fonte.palline()
		for b in palline:
			var ba: Dictionary = b
			if bool(ba.get("visibile", true)) and (ba["pos"] as Vector3).z < dati.soglia_sopra:
				_aggiungi_palla(out, "palline", ba)
		# Play2D.cpp:4128: DrawQuad(rd, s_sopra, -1, -1, 1, 1, 0, 0, 1, 1, MT_SOPRA)
		if _pagina_esiste("sopra"):
			_aggiungi_drawquad(out, "sopra", "quad", "sopra", -1.0, -1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0, Color(1, 1, 1, 1), "mix")
		for b in palline:
			var ba: Dictionary = b
			if bool(ba.get("visibile", true)) and (ba["pos"] as Vector3).z >= dati.soglia_sopra:
				_aggiungi_palla(out, "palline", ba)
		_t_fine("passo.palline", t0)
	t0 = _t_inizio()
	# Play2D.cpp:4134: DrawFlashers(rd, mvp, true)
	_aggiungi_flasher(out, "flasher_alti", true)
	_t_fine("passo.flasher_alti", t0)
	return out


func _clip_a_pixel(p: Vector2) -> Vector2:
	# Inverso delle conversioni del C++ (x = px/s_bakedW*2 - 1, y = 1 - py/s_bakedH*2): pixel della cottura
	return Vector2((p.x + 1.0) * 0.5 * dati.baked_w, (1.0 - p.y) * 0.5 * dati.baked_h)


func _comando(passo: String, tipo: String, pagina, angoli: Array, uv: Array, colore: Color, fusione: String, extra := {}) -> Dictionary:
	var c := {
		"passo": passo,
		"tipo": tipo,
		"pagina": pagina,
		"angoli": angoli,
		"uv": uv,
		"colore": colore,
		"fusione": fusione,
	}
	for k in extra:
		c[k] = extra[k]
	return c


func _aggiungi_drawquad(out: Array, passo: String, tipo: String, pagina, x0: float, y0: float, x1: float, y1: float,
		u0: float, v0: float, u1: float, v1: float, colore: Color, fusione: String) -> void:
	# Play2D.cpp:1449-1477 DrawQuad: (x0,y0) basso-sinistra, (x1,y1) alto-destra; vertici TR, TL, BR, BL; v0 = riga
	# in alto dell'immagine. Page(l).sampler null -> niente (1452-1453).
	if not _pagina_esiste(pagina):
		return
	var angoli: Array = [
		_clip_a_pixel(Vector2(x1, y1)),  # TR (1456)
		_clip_a_pixel(Vector2(x0, y1)),  # TL (1457)
		_clip_a_pixel(Vector2(x1, y0)),  # BR (1458)
		_clip_a_pixel(Vector2(x0, y0)),  # BL (1459)
	]
	var uv: Array = [
		Vector2(u1, v0),  # TR (1456)
		Vector2(u0, v0),  # TL (1457)
		Vector2(u1, v1),  # BR (1458)
		Vector2(u0, v1),  # BL (1459)
	]
	out.append(_comando(passo, tipo, pagina, angoli, uv, colore, fusione))


func _aggiungi_frame(out: Array, passo: String, tipo: String, pagina, fr: Dictionary, colore: Color, fusione: String) -> void:
	# DrawQuad/ DrawFrame (2523-2528) / DrawRestLayer (2691) / DrawBakedSprite (3144-3150): rettangolo del fotogramma
	# in pixel cotti -> clip (x / s_bakedW * 2 - 1, 1 - y / s_bakedH * 2), lati x0 = fr.x, x1 = fr.x + fr.w,
	# yTop = 1 - fr.y / s_bakedH * 2, yBot = 1 - (fr.y + fr.h) / s_bakedH * 2.
	var bw := dati.baked_w
	var bh := dati.baked_h
	var fx := float(fr["x"])
	var fy := float(fr["y"])
	var fw := float(fr["w"])
	var fh := float(fr["h"])
	var x0 := fx / bw * 2.0 - 1.0
	var x1 := (fx + fw) / bw * 2.0 - 1.0
	var y_top := 1.0 - fy / bh * 2.0
	var y_bot := 1.0 - (fy + fh) / bh * 2.0
	_aggiungi_drawquad(out, passo, tipo, pagina, x0, y_bot, x1, y_top,
		float(fr["u0"]), float(fr["v0"]), float(fr["u1"]), float(fr["v1"]), colore, fusione)


func _aggiungi_rest_layer(out: Array) -> void:
	# Play2D.cpp:2685-2693 DrawRestLayer: per ogni parte «riposo» (ordine di s_parts) il fotogramma 0
	for sp in _s_parti:
		if str((sp as Dictionary)["tipo"]) == "riposo":
			_aggiungi_frame(out, "riposo", "quad", int((sp as Dictionary)["fotogrammi"][0]["pagina"]), (sp as Dictionary)["fotogrammi"][0], Color(1, 1, 1, 1), "mix")


func _aggiungi_pezzi_ordinati(out: Array) -> void:
	# Play2D.cpp:2640-2677 DrawPezziOrdinati
	var td := _t_inizio()
	var voci := scelte.pezzi_ordinati()
	_t_fine("decisione.pezzi", td)
	var tc := _t_inizio()
	for voce in voci:
		var v: Dictionary = voce
		var sp = _parte_divoce(str(v["parte"]), str(v["tipo"]))
		if sp == null:
			continue
		var frames: Array = (sp as Dictionary)["fotogrammi"]
		var fi := int(v["fotogramma"])
		if fi < 0 or fi >= frames.size():
			continue
		var fr: Dictionary = frames[fi]
		if int(fr["modo"]) != 0:
			# Play2D.cpp:2667-2670 (poi 2462-2464 e DrawMovedSprite 2288-2337): sprite mosso
			_aggiungi_mosso(out, "pezzi", "quad", str((sp as Dictionary)["nome"]), fr, float(v["valore"]))
			continue
		# Play2D.cpp:2672-2674: parte mobile disegnata dove e' (DrawMovedFrame 2719-2743); se la proiezione non c'e'
		# (o manca la camera della cottura) si disegna dove fu cotta
		if bool(v["mobile"]) and dati.ha_vp:
			var cm := _comando_mobile((sp as Dictionary), fr, "pezzi")
			if not cm.is_empty():
				out.append(cm)
				continue
		# Play2D.cpp:2675: DrawFrame(rd, *p.f) (2523-2528: w <= 0 non disegna)
		if float(fr["w"]) <= 0.0:
			continue
		_aggiungi_frame(out, "pezzi", "quad", int(fr["pagina"]), fr, Color(1, 1, 1, 1), "mix")
	_t_fine("costruzione.pezzi", tc)


func _aggiungi_mosso(out: Array, passo: String, tipo: String, _nome: String, fr: Dictionary, valore: float) -> void:
	# Play2D.cpp:2288-2337 DrawMovedSprite
	var pagina := int(fr["pagina"])
	if not _pagina_esiste(pagina):
		return  # 2290-2292: Page(f) senza sampler -> return
	var fx := float(fr["x"])
	var fy := float(fr["y"])
	var fw := float(fr["w"])
	var fh := float(fr["h"])
	# 2293-2294: TR, TL, BR, BL come DrawQuad
	var cx: Array = [fx + fw, fx, fx + fw, fx]
	var cy: Array = [fy, fy, fy + fh, fy + fh]
	var uu: Array = [float(fr["u1"]), float(fr["u0"]), float(fr["u1"]), float(fr["u0"])]
	var vv: Array = [float(fr["v0"]), float(fr["v0"]), float(fr["v1"]), float(fr["v1"])]
	var modo := int(fr["modo"])
	var s := 1.0
	var c := 1.0
	var k := 1.0
	if modo == 1:
		# 2297-2302: rotazione attorno al perno
		var d := (valore - float(fr["valore"])) * float(fr["verso"])
		s = sin(d)
		c = cos(d)
	else:
		# 2303-2309: schiacciamento sull'asse (spinner, cancello), con il minimo scala_min
		var base := sin(float(fr["valore"]))
		k = sin(valore) / base if absf(base) > 1e-3 else 1.0
		var smin := float(fr["scala_min"])
		if absf(k) < smin:
			k = -smin if k < 0.0 else smin
	var perno: Array = fr["perno"]
	var px := float(perno[0])
	var py := float(perno[1])
	var asse: Array = fr["asse"]
	var ax := float(asse[0])
	var ay := float(asse[1])
	var angoli: Array = []
	var uv: Array = []
	for i in 4:
		var dx := float(cx[i]) - px
		var dy := float(cy[i]) - py
		var x := 0.0
		var y := 0.0
		if modo == 1:
			# 2314-2318
			x = px + dx * c - dy * s
			y = py + dx * s + dy * c
		else:
			# 2320-2324: lungo / attraverso l'asse
			var t := dx * ax + dy * ay
			var n := -dx * ay + dy * ax
			x = px + ax * t - ay * n * k
			y = py + ay * t + ax * n * k
		# 2325: clip = (x / s_bakedW * 2 - 1, 1 - y / s_bakedH * 2) -> pixel della cottura
		var clip := Vector2(x / dati.baked_w * 2.0 - 1.0, 1.0 - y / dati.baked_h * 2.0)
		angoli.append(_clip_a_pixel(clip))
		uv.append(Vector2(float(uu[i]), float(vv[i])))
	# 2328-2336: vColor_Intensity bianco, basic_noDMD, fusione normale
	out.append(_comando(passo, tipo, pagina, angoli, uv, Color(1, 1, 1, 1), "mix"))


func _proietta_bake_pixel(x: float, y: float, z: float) -> Array:
	# Play2D.cpp:2698-2710 ProiettaBakePixel (doppia precisione)
	if not dati.ha_vp:
		return [false, 0.0, 0.0]
	var vp := dati.vp
	var q0 := x * vp[0] + y * vp[4] + z * vp[8] + vp[12]
	var q1 := x * vp[1] + y * vp[5] + z * vp[9] + vp[13]
	var q3 := x * vp[3] + y * vp[7] + z * vp[11] + vp[15]
	if absf(q3) < 1e-12:
		return [false, 0.0, 0.0]
	var px := (q0 / q3 + 1.0) * 0.5 * dati.baked_w
	var py := (1.0 - q1 / q3) * 0.5 * dati.baked_h
	return [true, px, py]


func _comando_mobile(sp: Dictionary, fr: Dictionary, passo: String) -> Dictionary:
	# Play2D.cpp:2719-2743 DrawMovedFrame
	var nome := str(sp["nome"])
	var rif: Array = sp["rif"]
	var rxw := float(rif[0])
	var ryw := float(rif[1])
	var rzw := float(rif[2])
	# 2721: X, Y, Z letti dallo script con il riferimento di cottura come predefinito
	var x := fonte.leggi_float(nome, "X", rxw)
	var y := fonte.leggi_float(nome, "Y", ryw)
	var z := fonte.leggi_float(nome, "Z", rzw)
	# 2722-2724
	var lp := _proietta_bake_pixel(x, y, z)
	var rp := _proietta_bake_pixel(rxw, ryw, rzw)
	if not bool(lp[0]) or not bool(rp[0]):
		return {}
	var lx := float(lp[1])
	var ly := float(lp[2])
	var rx := float(rp[1])
	var ry := float(rp[2])
	# 2725-2736: la scala e' il rapporto dei pixel per unita' misurato a due altezze (DZ = 10)
	var scala := 1.0
	var lz1 := _proietta_bake_pixel(x, y, z + DZ_MOBILE)
	var rz1 := _proietta_bake_pixel(rxw, ryw, rzw + DZ_MOBILE)
	if bool(lz1[0]) and bool(rz1[0]):
		var dl := sqrt((float(lz1[1]) - lx) * (float(lz1[1]) - lx) + (float(lz1[2]) - ly) * (float(lz1[2]) - ly))
		var dr := sqrt((float(rz1[1]) - rx) * (float(rz1[1]) - rx) + (float(rz1[2]) - ry) * (float(rz1[2]) - ry))
		if dl > 1e-6 and dr > 1e-6:
			scala = dl / dr
	# 2737-2741: traslazione + scala del fotogramma
	var fx := float(fr["x"])
	var fy := float(fr["y"])
	var fw := float(fr["w"])
	var fh := float(fr["h"])
	var px0 := lx + (fx - rx) * scala
	var px1 := lx + (fx + fw - rx) * scala
	var py0 := ly + (fy - ry) * scala
	var py1 := ly + (fy + fh - ry) * scala
	var x0 := px0 / dati.baked_w * 2.0 - 1.0
	var x1 := px1 / dati.baked_w * 2.0 - 1.0
	var y_top := 1.0 - py0 / dati.baked_h * 2.0
	var y_bot := 1.0 - py1 / dati.baked_h * 2.0
	if not _pagina_esiste(int(fr["pagina"])):
		return {}
	var angoli: Array = [
		_clip_a_pixel(Vector2(x1, y_top)),
		_clip_a_pixel(Vector2(x0, y_top)),
		_clip_a_pixel(Vector2(x1, y_bot)),
		_clip_a_pixel(Vector2(x0, y_bot)),
	]
	var uv: Array = [
		Vector2(float(fr["u1"]), float(fr["v0"])),
		Vector2(float(fr["u0"]), float(fr["v0"])),
		Vector2(float(fr["u1"]), float(fr["v1"])),
		Vector2(float(fr["u0"]), float(fr["v1"])),
	]
	return _comando(passo, "quad", int(fr["pagina"]), angoli, uv, Color(1, 1, 1, 1), "mix")


func _aggiungi_voce_drawparts(out: Array, passo: String, voce: Dictionary) -> void:
	# DrawParts 2462-2471 (palette e sopra le palline): modo != 0 -> DrawMovedSprite, altrimenti DrawQuad del
	# fotogramma scelto (w > 0 gia' controllato in 2439-2440)
	var sp = _parte_divoce(str(voce["parte"]), str(voce["tipo"]))
	if sp == null:
		return
	var frames: Array = (sp as Dictionary)["fotogrammi"]
	var fi := int(voce["fotogramma"])
	if fi < 0 or fi >= frames.size():
		return
	var fr: Dictionary = frames[fi]
	if int(voce["modo"]) != 0:
		_aggiungi_mosso(out, passo, "quad", str((sp as Dictionary)["nome"]), fr, float(voce["valore"]))
		return
	_aggiungi_frame(out, passo, "quad", int(fr["pagina"]), fr, Color(1, 1, 1, 1), "mix")


func _aggiungi_luci(out: Array) -> void:
	# Play2D.cpp:2821-3065 DrawLightsPass, per mezzo delle decisioni di G1b (Play2DLuci.luci)
	var td := _t_inizio()
	var voci := luci.luci()
	_t_fine("decisione.luci", td)
	var tc := _t_inizio()
	for voce in voci:
		var v: Dictionary = voce
		# G1b: tipo "bagliore" viene da una parte di tipo "luce" che tinge; altrimenti il tipo e' quello della parte
		var tipo_parte := "luce" if str(v["tipo"]) == "bagliore" else str(v["tipo"])
		var sp = _parte_divoce(str(v["parte"]), tipo_parte)
		if sp == null:
			continue
		var frames: Array = (sp as Dictionary)["fotogrammi"]
		var fi := int(v["fotogramma"])
		if fi < 0 or fi >= frames.size():
			continue
		var fr: Dictionary = frames[fi]
		var f := float(v["f"])
		if str(v["tipo"]) == "bagliore":
			# Play2D.cpp:2980-3024: quad del bagliore centrato in (cx, cy) in pixel cotti, misura bagW x bagH
			var bg = fr["bagliore"]
			if not bg is Dictionary:
				continue
			var b: Dictionary = bg
			var pagina := int(b["pagina"])
			if not _pagina_esiste(pagina):
				continue
			var cx := float(v["bagliore"]["cx"])
			var cy := float(v["bagliore"]["cy"])
			var hw := float(b["w"]) * 0.5
			var hh2 := float(b["h"]) * 0.5
			var bw := dati.baked_w
			var bh := dati.baked_h
			# 2999-3003: TR, TL, BR, BL
			var angoli: Array = [
				_clip_a_pixel(Vector2((cx + hw) / bw * 2.0 - 1.0, 1.0 - (cy - hh2) / bh * 2.0)),
				_clip_a_pixel(Vector2((cx - hw) / bw * 2.0 - 1.0, 1.0 - (cy - hh2) / bh * 2.0)),
				_clip_a_pixel(Vector2((cx + hw) / bw * 2.0 - 1.0, 1.0 - (cy + hh2) / bh * 2.0)),
				_clip_a_pixel(Vector2((cx - hw) / bw * 2.0 - 1.0, 1.0 - (cy + hh2) / bh * 2.0)),
			]
			var uv: Array = [
				Vector2(float(b["u1"]), float(b["v0"])),
				Vector2(float(b["u0"]), float(b["v0"])),
				Vector2(float(b["u1"]), float(b["v1"])),
				Vector2(float(b["u0"]), float(b["v1"])),
			]
			# 3004-3014: premoltiplicato -> SRCBLEND DST_ALPHA / DESTBLEND ONE, altrimenti SRC_ALPHA / ONE
			var fus := "add_dst_alpha" if bool(b["premoltiplicato"]) else "add"
			out.append(_comando("luci", "quad", pagina, angoli, uv, Color(1, 1, 1, f), fus))
			continue
		# 3027-3039: luce normale, spostata di (dx, dy) se mobile
		var pagina_l := int(fr["pagina"])
		if not _pagina_esiste(pagina_l):
			continue
		var dxp := float(v["dx"])
		var dyp := float(v["dy"])
		var fx := float(fr["x"]) + dxp
		var fy := float(fr["y"]) + dyp
		var fw := float(fr["w"])
		var fh := float(fr["h"])
		var bw2 := dati.baked_w
		var bh2 := dati.baked_h
		var x0 := fx / bw2 * 2.0 - 1.0
		var x1 := (fx + fw) / bw2 * 2.0 - 1.0
		var y_top := 1.0 - fy / bh2 * 2.0
		var y_bot := 1.0 - (fy + fh) / bh2 * 2.0
		# 3046-3058: colore (1,1,1,f), SRC_ALPHA / ONE
		_aggiungi_drawquad(out, "luci", "quad", pagina_l, x0, y_bot, x1, y_top,
			float(fr["u0"]), float(fr["v0"]), float(fr["u1"]), float(fr["v1"]), Color(1, 1, 1, f), "add")
	_t_fine("costruzione.luci", tc)


func _aggiungi_flasher(out: Array, passo: String, sopra_palline: bool) -> void:
	# Play2D.cpp:3165-3320 DrawFlashers, per mezzo delle decisioni di G1b (Play2DLuci.flasher)
	var nome_passo := "flasher_bassi" if passo == "flasher_bassi" else "flasher_alti"
	var td := _t_inizio()
	var voci := luci.flasher(sopra_palline)
	_t_fine("decisione." + nome_passo, td)
	var tc := _t_inizio()
	for voce in voci:
		var v: Dictionary = voce
		if str(v["tipo"]) == "cotto":
			# Play2D.cpp:3195-3209: nucleo «sopra» (INVSRC_ALPHA) e alone (ONE), alpha = f
			var f := float(v["f"])
			if f <= 0.0:
				continue
			for chiave in ["sopra", "alone"]:
				var indice := int(v[chiave])
				if indice < 0 or indice >= dati.parti.size():
					continue
				var sp: Dictionary = dati.parti[indice]
				var frames: Array = sp.get("fotogrammi", [])
				if frames.is_empty():
					continue
				var fr: Dictionary = frames[0]
				var pagina := int(fr["pagina"])
				if not _pagina_esiste(pagina):
					continue  # DrawBakedSprite 3142
				var fus := "mix" if chiave == "sopra" else "add"  # 3159-3160 (INVSRC_ALPHA / ONE)
				_aggiungi_frame(out, passo, "quad", pagina, fr, Color(1, 1, 1, f), fus)
			continue
		if str(v["tipo"]) != "vivo":
			continue
		# Play2D.cpp:3210-3245: flasher vivo. I 4 angoli sono i punti proiettati di G1b; le uv sono le tu/tv di
		# RenderSetup (parts/flasher.cpp 906-926) chieste alla fonte: la stessa forma del quadro (flasher_quadro, che
		# G1b ha gia' verificato) serve a FlasherCornersBaked (Play2D.cpp 691-711) per il velo (G4).
		var quad: Array = v["quad"]
		if quad.size() != 4:
			continue
		var nome_fl := str(v["nome"])
		var uv: Array = fonte.flasher_uv(nome_fl)
		var punti: Array = fonte.flasher_quadro(nome_fl)
		if uv.size() != 4 or punti.size() != 4:
			continue  # senza i 4 punti o le loro uv (RenderSetup) il flasher vivo non si disegna
		var angoli: Array = []
		for q in quad:
			angoli.append(_clip_a_pixel(q))
		var c: Vector3 = v["colore"]
		var col := Color(c.x, c.y, c.z, float(v["alphaPiena"]))
		out.append(_comando(passo, "flasher_vivo", -1, angoli, uv, col, "flasher_vivo", {
			"nome": nome_fl,
			"immagine": str(v["immagine"]),
			"modula": float(v["modula"]),
			"add_blend": int(v["addBlend"]),
			"punti": punti,
		}))
	_t_fine("costruzione." + nome_passo, tc)


func _project_ball(p: Vector3, raggio: float) -> Vector3:
	# Play2D.cpp:594-630 ProjectBall: centro e raggio orizzontale in spazio clip (camera della cottura se c'e',
	# altrimenti la vista viva della fonte)
	if dati.ha_vp:
		var vp := dati.vp
		var c := _proietta_vp(p, vp)
		var e := _proietta_vp(Vector3(p.x + raggio, p.y, p.z), vp)
		return Vector3(c.x, c.y, absf(e.x - c.x))
	return fonte.proietta_viva(p, raggio)


func _proietta_vp(p: Vector3, vp: PackedFloat64Array) -> Vector2:
	var q0 := p.x * vp[0] + p.y * vp[4] + p.z * vp[8] + vp[12]
	var q1 := p.x * vp[1] + p.y * vp[5] + p.z * vp[9] + vp[13]
	var q3 := p.x * vp[3] + p.y * vp[7] + p.z * vp[11] + vp[15]
	return Vector2(q0 / q3, q1 / q3)


func _aspetto_ball() -> float:
	# Play2D.cpp:1538/1591: s_haveVP ? s_bakedW / s_bakedH : out->GetWidth() / out->GetHeight()
	if dati.ha_vp:
		return dati.baked_w / dati.baked_h
	if aspetto_uscita > 0.0:
		return aspetto_uscita
	return dati.baked_w / maxf(1.0, dati.baked_h)


func _ball_best_frame(ball: Dictionary):
	# Play2D.cpp:1479-1528 BallBestFrame (tradotto in Play2DPalla.ball_best_frame, G5)
	return Play2DPalla.ball_best_frame(dati, ball)


func _drawball(out: Array, passo: String, best, cx: float, cy: float, rx: float, ry: float) -> void:
	# Play2D.cpp:1530-1544 DrawBall: centro e raggio (ProjectBall), poi DrawQuad del fotogramma scelto da
	# BallBestFrame (o di palla.png, uv 0..1)
	if best != null:
		var bf: Dictionary = best
		var pagina := int(bf["pagina"])
		if not _pagina_esiste(pagina):
			return  # DrawQuad 1452-1453: Page(l).sampler null
		_aggiungi_drawquad(out, passo, "palla", pagina, cx - rx, cy - ry, cx + rx, cy + ry,
			float(bf["u0"]), float(bf["v0"]), float(bf["u1"]), float(bf["v1"]), Color(1, 1, 1, 1), "mix")
		return
	# 1542-1543: palla.png (s_palla), uv 0..1
	if not _pagina_esiste("palla"):
		return
	_aggiungi_drawquad(out, passo, "palla", "palla", cx - rx, cy - ry, cx + rx, cy + ry,
		0.0, 0.0, 1.0, 1.0, Color(1, 1, 1, 1), "mix")


func _aggiungi_toppa(out: Array, passo: String, m: Dictionary, indice: int) -> void:
	# Play2D.cpp:2022-2029: DrawQuad(rd, l, x0/W*2-1, 1-(y0+h)/H*2, (x0+w)/W*2-1, 1-y0/H*2, 0, 0,
	# w/PATCH, h/PATCH, MT_PALLE): il riquadro della toppa in pixel della cottura, uv 0..w/PATCH, 0..h/PATCH.
	var x0 := int(m["x0"])
	var y0 := int(m["y0"])
	var w := int(m["w"])
	var h := int(m["h"])
	var bw := dati.baked_w
	var bh := dati.baked_h
	var xl := float(x0) / bw * 2.0 - 1.0
	var xr := float(x0 + w) / bw * 2.0 - 1.0
	var y_bot := 1.0 - float(y0 + h) / bh * 2.0
	var y_top := 1.0 - float(y0) / bh * 2.0
	var u1 := float(w) / float(Play2DPalla.PATCH)
	var v1 := float(h) / float(Play2DPalla.PATCH)
	# ordine di DrawQuad (1456-1459): TR, TL, BR, BL
	var angoli: Array = [
		_clip_a_pixel(Vector2(xr, y_top)),
		_clip_a_pixel(Vector2(xl, y_top)),
		_clip_a_pixel(Vector2(xr, y_bot)),
		_clip_a_pixel(Vector2(xl, y_bot)),
	]
	var uv: Array = [
		Vector2(u1, 0.0),
		Vector2(0.0, 0.0),
		Vector2(u1, v1),
		Vector2(0.0, v1),
	]
	out.append(_comando(passo, "palla_toppa", -1, angoli, uv, Color(1, 1, 1, 1), "mix", {
		"indice": indice,
		"x0": x0,
		"y0": y0,
		"w": w,
		"h": h,
		"pixel": m["pixel"],
	}))


func _aggiungi_palla(out: Array, passo: String, ball: Dictionary, indice := -1, con_maschera := false, pose = null, gia = null) -> void:
	# con_maschera = true: DrawBallMasked (1580-2031, G5, il calcolo e' in Play2DPalla); false: DrawBall (1530-1544),
	# il ramo vecchio senza distanza.bin (4122-4132).
	var p: Vector3 = ball["pos"]
	var raggio := float(ball["raggio"])
	if con_maschera:
		var m: Dictionary = gia if gia != null else Play2DPalla.maschera(dati, ball, scelte, fonte, aspetto_uscita, pose)
		if not bool(m.get("disegna", false)):
			return
		if bool(m.get("intera", false)):
			_drawball(out, passo, m.get("fotogramma", null), float(m["cx"]), float(m["cy"]), float(m["rx"]), float(m["ry"]))
			return
		_aggiungi_toppa(out, passo, m, indice)
		return
	var pr := _project_ball(p, raggio)
	var cx := pr.x
	var cy := pr.y
	var rx := pr.z
	# 1538: ry = s_haveVP ? rx * bakedW / bakedH : rx * outW / outH
	var ry := rx * _aspetto_ball()
	# 1540-1541: fotogramma cotto piu' vicino (con l'aspetto della pallina)
	_drawball(out, passo, _ball_best_frame(ball), cx, cy, rx, ry)


# ---------------------------------------------------------------------------------------------------------------------
# ESEGUITORE: _draw con canvas item di RenderingServer, uno per gruppo di comandi della stessa fusione

func _draw() -> void:
	_aggiorna_disegno()


func _aggiorna_disegno() -> void:
	if not is_inside_tree():
		return
	# F17: prima di tutto si chiude il lavoro sul secondo core; da qui _cpp e' libero fino al lancio in fondo
	var con_secondo := _puo_secondo()
	var pronti = null
	if con_secondo:
		pronti = _raccogli_secondo()
	else:
		_finisci_secondo()
	# F4: dentro il disegno i quad arrivano gia' riuniti in lotti; chi chiama comandi() da fuori riceve l'elenco di prima
	var con_lotti: bool = _cpp != null and _quad_cpp and _cpp.has_method("usa_lotti")
	var cmds: Array
	if pronti != null:
		cmds = pronti
	else:
		# comandi() ferma da sola i lavori delle altre viste, ma usa_lotti tocca solo il C++ di questa
		if con_lotti:
			_cpp.call("usa_lotti", true)
		cmds = comandi()
		if con_lotti:
			_cpp.call("usa_lotti", false)
	var t1 := _t_inizio()
	_inizia_copie()
	_disegna_comandi(cmds)
	_t_fine("_disegna_comandi", t1)
	var t2 := _t_inizio()
	_disegna_alfa()
	_t_fine("_disegna_alfa", t2)
	_fine_copie()
	if misura:
		misura_fotogrammi += 1
	disegni_eseguiti += 1
	# F17: ULTIMA riga: dopo il lancio il filo principale non tocca piu' _cpp ne' Play2DPalla
	if con_secondo:
		_lancia_secondo(con_lotti)


## true solo nella finestra opaca: lì l'alfa del bersaglio non si vede, quindi il passaggio finale non serve.
## Nei SubViewport e nelle foto trasparenti l'alfa resta come prima.
func _finestra_opaca() -> bool:
	if not is_inside_tree():
		return false
	return get_viewport() == get_tree().root and not get_viewport().transparent_bg


## Q1 (18/12/2026): alfa finale come VUPIICS Play2D.cpp 4177-4196 (R21I): dopo tutti i comandi del fotogramma un
## rettangolo che copre TUTTA la finestra (bande del fit comprese) riscrive gli stessi colori con alfa 1. In Godot la
## fusione dei canvas item non tocca l'alfa del bersaglio: serve blend_disabled (sostituisce RGBA) + la lettura dello
## schermo dello stesso fotogramma (play2d_alfa.gdshader). Il rettangolo e' in coordinate dello schermo: lo si riporta
## nelle coordinate locali del nodo (che adatta_a scala e trasla sui pixel della cottura).
func _disegna_alfa() -> void:
	if not alfa_finale:
		return
	# finestra opaca: l'alfa del bersaglio si ignora, il passaggio a tutto schermo e' inutile
	if not alfa_sempre and _finestra_opaca():
		if _alfa_rid.is_valid():
			RenderingServer.canvas_item_clear(_alfa_rid)
		return
	if not _alfa_rid.is_valid():
		_alfa_rid = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_alfa_rid, get_canvas_item())
		RenderingServer.canvas_item_set_z_as_relative_to_parent(_alfa_rid, true)
		# sopra tutti i gruppi di comandi (z_index 0..N); 4096 = RenderingServerEnums::CANVAS_ITEM_Z_MAX
		RenderingServer.canvas_item_set_z_index(_alfa_rid, 4096)
		_alfa_mat = ShaderMaterial.new()
		_alfa_mat.shader = SHADER_ALFA
		RenderingServer.canvas_item_set_material(_alfa_rid, _alfa_mat.get_rid())
	RenderingServer.canvas_item_clear(_alfa_rid)
	var dim := _ultima_dim
	if is_inside_tree():
		dim = get_viewport().get_visible_rect().size
	if dim.x <= 0.0 or dim.y <= 0.0:
		return
	var inv := transform.affine_inverse()
	var punti := PackedVector2Array([
		inv * Vector2(0.0, 0.0), inv * Vector2(dim.x, 0.0),
		inv * Vector2(0.0, dim.y), inv * Vector2(dim.x, dim.y)])
	var colori := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	# G8: copia fresca dello schermo subito prima dell'alfa finale (dopo tutti i flasher), z 4095 sotto l'alfa (4096)
	_copia_schermo(4095)
	RenderingServer.canvas_item_add_triangle_array(_alfa_rid, PackedInt32Array([0, 1, 2, 2, 1, 3]), punti, colori,
		uvs, PackedInt32Array(), PackedFloat32Array(), RID())


func _crea_voce(indice: int) -> void:
	while _voci.size() <= indice:
		var rid := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(rid, get_canvas_item())
		RenderingServer.canvas_item_set_z_as_relative_to_parent(rid, true)
		# SF_BILINEAR, SA_CLAMP (Play2D.cpp:1466, 3050, 3156)
		RenderingServer.canvas_item_set_default_texture_filter(rid, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
		RenderingServer.canvas_item_set_default_texture_repeat(rid, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_DISABLED)
		# G8: un materiale per fusione, tutti di questa voce (i parametri non si mescolano fra flasher dello stesso giro)
		_voci.append({"rid": rid, "mats": {
			"mix": _nuovo_materiale(SHADER_FLASHER_MIX),
			"add": _nuovo_materiale(SHADER_FLASHER_ADD),
			"abs": _nuovo_materiale(SHADER_FLASHER_ABS),
		}})


func _voce_libera(indice: int) -> Dictionary:
	_crea_voce(indice)
	var v: Dictionary = _voci[indice]
	RenderingServer.canvas_item_clear(v["rid"])
	return v


## G8 (19/12/2026): copia fresca dello schermo per il prossimo canvas item che legge hint_screen_texture. In Godot 4.7
## (2D) la copia dello schermo resta quella del primo item che la chiede finche' non si incontra un BackBufferCopy:
## senza, ogni flasher AB_ADD leggeva lo schermo di prima dei flasher e scriveva sopra quello del precedente, e il
## passaggio finale dell'alfa riscriveva lo schermo di prima dei flasher cancellandoli (provato: due flasher additivi
## davano 0.5 invece di 1.0). I nodi del pool hanno z_index proprio, crescente con l'ordine dei comandi.
func _copia_schermo(z: int) -> void:
	while _copie_bb.size() <= _bb_usate:
		var b := BackBufferCopy.new()
		b.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		b.z_as_relative = false
		b.visible = false
		add_child(b)
		_copie_bb.append(b)
	var n: BackBufferCopy = _copie_bb[_bb_usate]
	n.z_as_relative = false
	n.z_index = z
	n.visible = true
	_bb_usate += 1


## Rettangolo che contiene i 4 angoli del comando (coordinate locali del nodo), allargato di 4 pixel
## (margine per l'arrotondamento al pixel).
func _rett_flasher(cmd: Dictionary) -> Rect2:
	var ang: Array = cmd.get("angoli", [])
	if ang.size() != 4:
		return Rect2()
	var p: Vector2 = ang[0]
	var r := Rect2(p, Vector2.ZERO)
	for k in range(1, 4):
		r = r.expand(ang[k])
	return r.grow(4.0)


## Rettangolo dello schermo in coordinate locali del nodo (per sapere cosa si vede).
func _schermo_locale() -> Rect2:
	if not is_inside_tree():
		return Rect2()
	return get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()


func _inizia_copie() -> void:
	_bb_usate = 0


func _fine_copie() -> void:
	while _bb_usate < _copie_bb.size():
		(_copie_bb[_bb_usate] as BackBufferCopy).visible = false
		_bb_usate += 1


## Un flasher AB_ADD aggiunge al massimo L * (m * dst + (1 - m) * alfa), con L = colore * alfa_piena
## Gli script lasciano i bagliori spenti «visibili» a forza quasi zero, e ognuno faceva copiare lo schermo intero.
const BAGLIORE_NULLO := 0.0015
var salta_invisibili := true   # le prove lo spengono per confrontare i due disegni
var copie_ridotte := true      # salta i bagliori fuori schermo e riusa la copia quando nessuno ci ha disegnato sopra; false = una copia per bagliore, come prima
## F13 (01/01/2027): il giro dei gruppi di _disegna_comandi lo fa il C++ (disegna_gruppi), con z, materiale e
## parametri mandati solo se cambiati; false = il giro in GDScript di prima (rimedio se un bagliore resta del colore
## sbagliato).
var gruppi_cpp := true
var _ultimo_cpp := false       # true = l'ultimo fotogramma e' passato dal C++ (lo stato ricordato e' valido)
var alfa_sempre := false       # true = alfa finale anche nella finestra opaca, come prima

func _bagliore_nullo(cmd: Dictionary) -> bool:
	var c: Color = cmd["colore"]
	var m := absf(float(cmd.get("modula", 0.9)))
	return maxf(c.r, maxf(c.g, c.b)) * absf(c.a) * maxf(1.0, m + absf(1.0 - m)) < BAGLIORE_NULLO


func _disegna_comandi(cmds: Array) -> void:
	# Play2D.cpp:4104: s_coverFrame++ una volta per fotogramma (giro delle texture della toppa)
	_cover_frame += 1
	if gruppi_cpp and _cpp != null and _cpp.has_method("disegna_gruppi"):
		if not _ultimo_cpp:
			_cpp.call("dimentica_voci")
		_cpp.call("disegna_gruppi", cmds, _voci, _materiali, _pagine,
			_schermo_locale() if copie_ridotte else Rect2(), salta_invisibili, copie_ridotte,
			_crea_voce, _copia_schermo, _texture_flasher_comando, _texture_toppa)
		_ultimo_cpp = true
		return
	_ultimo_cpp = false
	var indice_voce := 0
	## G8: z_index dei canvas item in ordine di disegno; i BackBufferCopy prendono lo z successivo (distinto dal canvas
	## item che precede e da quello che segue). I gruppi restano nell'ordine di prima, solo con z distanziati.
	var z_voce := 0
	var visibile := _schermo_locale() if copie_ridotte else Rect2()
	var copia_buona := false        # la copia dello schermo e' ancora fresca
	var disegnati: Array[Rect2] = [] # aree toccate dai flasher dopo l'ultima copia
	var i := 0
	while i < cmds.size():
		var fus := str((cmds[i] as Dictionary)["fusione"])
		var j := i + 1
		if fus != "flasher_vivo":
			while j < cmds.size() and str((cmds[j] as Dictionary)["fusione"]) == fus:
				j += 1
		# G8: il flasher vivo AB_ADD legge lo schermo (Play2D.cpp:3306): copia fresca subito prima, nello stesso punto
		# della sequenza in cui il C++ legge il dst.
		var modo_fl := int((cmds[i] as Dictionary).get("add_blend", 0)) if fus == "flasher_vivo" else 0
		if modo_fl == 1 and salta_invisibili and _bagliore_nullo(cmds[i]):
			i = j
			continue
		var rf := Rect2()
		if modo_fl == 1:
			rf = _rett_flasher(cmds[i])
			# fuori schermo: non si vede, si salta
			if copie_ridotte and visibile.has_area() and rf.has_area() and not visibile.intersects(rf):
				i = j
				continue
			# copia fresca solo se serve davvero
			var serve := not copie_ridotte or not copia_buona or not rf.has_area()
			if not serve:
				for d in disegnati:
					if d.intersects(rf):
						serve = true
						break
			if serve:
				_copia_schermo(z_voce)
				z_voce += 1
				copia_buona = true
				disegnati.clear()
		var voce := _voce_libera(indice_voce)
		var rid: RID = voce["rid"]
		RenderingServer.canvas_item_set_z_index(rid, z_voce)
		z_voce += 1
		var mat: ShaderMaterial = _materiali.get(fus, null)
		if fus == "flasher_vivo":
			var mats: Dictionary = voce["mats"]
			mat = mats["add"] if modo_fl == 1 else (mats["abs"] if modo_fl == 2 else mats["mix"])
		if mat != null:
			RenderingServer.canvas_item_set_material(rid, mat.get_rid())
		else:
			RenderingServer.canvas_item_set_material(rid, RID())
		var tp := _t_inizio()
		# G5c: i quad consecutivi con la stessa texture vanno in UNA chiamata (stesso materiale e fusione del gruppo,
		# stesso ordine dei comandi); flasher vivi e toppe restano ognuno la propria chiamata
		var k := i
		while k < j:
			var cmd: Dictionary = cmds[k]
			var tipo := str(cmd["tipo"])
			if tipo == "flasher_vivo" or tipo == "palla_toppa":
				_aggiungi_poligono(rid, cmd, mat)
				k += 1
				continue
			if _quad_cpp:
				k = ClassDB.class_call_static("Play2DDisegnoCpp", "disegna_quad", rid, cmds, k, j, _pagine)
				continue
			var tex := _pagina_texture(cmd["pagina"])
			if tex == null:
				k += 1
				continue
			var trid := tex.get_rid()
			var k2 := k + 1
			while k2 < j:
				var c2: Dictionary = cmds[k2]
				var t2 := str(c2["tipo"])
				if t2 == "flasher_vivo" or t2 == "palla_toppa":
					break
				var tex2 := _pagina_texture(c2["pagina"])
				if tex2 == null or tex2.get_rid() != trid:
					break
				k2 += 1
			var n := k2 - k
			if n == 1:
				_aggiungi_poligono(rid, cmd, mat)
			else:
				var punti := PackedVector2Array()
				punti.resize(4 * n)
				var uvs := PackedVector2Array()
				uvs.resize(4 * n)
				var colori := PackedColorArray()
				colori.resize(4 * n)
				var indici := PackedInt32Array()
				indici.resize(6 * n)
				var q := 0
				for kk in range(k, k2):
					var cc: Dictionary = cmds[kk]
					var an: Array = cc["angoli"]
					var uu: Array = cc["uv"]
					if an.size() != 4 or uu.size() != 4:
						continue
					var b := q * 4
					var col: Color = cc["colore"]
					punti[b] = an[0]
					punti[b + 1] = an[1]
					punti[b + 2] = an[2]
					punti[b + 3] = an[3]
					uvs[b] = uu[0]
					uvs[b + 1] = uu[1]
					uvs[b + 2] = uu[2]
					uvs[b + 3] = uu[3]
					colori[b] = col
					colori[b + 1] = col
					colori[b + 2] = col
					colori[b + 3] = col
					var ib := q * 6
					indici[ib] = b
					indici[ib + 1] = b + 1
					indici[ib + 2] = b + 2
					indici[ib + 3] = b + 2
					indici[ib + 4] = b + 1
					indici[ib + 5] = b + 3
					q += 1
				if q > 0:
					RenderingServer.canvas_item_add_triangle_array(rid, indici, punti, colori, uvs,
						PackedInt32Array(), PackedFloat32Array(), trid)
			k = k2
		_t_fine("disegna.poligoni", tp)
		# cose disegnate sopra la copia: chiunque non sia un flasher la sporca, i flasher solo nella loro area
		if fus == "flasher_vivo":
			for kk in range(i, j):
				var rk := _rett_flasher(cmds[kk] as Dictionary)
				if rk.has_area():
					disegnati.append(rk)
				else:
					copia_buona = false
		else:
			copia_buona = false
		indice_voce += 1
		i = j
	# le voci del pool non usate restano vuote (gia' pulite in _voce_libera le prossime volte)
	while indice_voce < _voci.size():
		RenderingServer.canvas_item_clear(_voci[indice_voce]["rid"])
		indice_voce += 1


func _aggiungi_poligono(rid: RID, cmd: Dictionary, mat: ShaderMaterial) -> void:
	var tipo := str(cmd["tipo"])
	var tex: Texture2D = null
	if tipo == "flasher_vivo":
		tex = _texture_flasher_comando(cmd)
		if tex == null or mat == null:
			return
		var c: Color = cmd["colore"]
		mat.set_shader_parameter("colore", Color(c.r, c.g, c.b, 1.0))
		mat.set_shader_parameter("alfa_piena", c.a)
		if int(cmd.get("add_blend", 0)) == 1:
			mat.set_shader_parameter("m", float(cmd.get("modula", 0.9)))
	elif tipo == "palla_toppa":
		# G5: la texture della toppa e' quella di _texture_toppa (una per pallina, giro COVER_RING)
		tex = _texture_toppa(int(cmd.get("indice", 0)), cmd["pixel"], int(cmd["w"]), int(cmd["h"]))
		if tex == null:
			return
	else:
		tex = _pagina_texture(cmd["pagina"])
		if tex == null:
			return
	var angoli: Array = cmd["angoli"]
	var uv: Array = cmd["uv"]
	if angoli.size() != 4 or uv.size() != 4:
		return
	var punti := PackedVector2Array()
	var uvs := PackedVector2Array()
	if tipo == "flasher_vivo":
		# Play2D.cpp:3245: ordine p0 p1 p2 p3 -> strip p0 p1 p3 p2
		punti = PackedVector2Array([angoli[0], angoli[1], angoli[3], angoli[2]])
		uvs = PackedVector2Array([uv[0], uv[1], uv[3], uv[2]])
	else:
		# ordine DrawQuad/DrawMovedSprite: TR, TL, BR, BL (strip)
		punti = PackedVector2Array([angoli[0], angoli[1], angoli[2], angoli[3]])
		uvs = PackedVector2Array([uv[0], uv[1], uv[2], uv[3]])
	# strip di 4 vertici: triangoli (0, 1, 2) e (2, 1, 3)
	var indici := PackedInt32Array([0, 1, 2, 2, 1, 3])
	var col: Color = cmd["colore"]
	var colori := PackedColorArray([col, col, col, col])
	RenderingServer.canvas_item_add_triangle_array(rid, indici, punti, colori, uvs,
		PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


func _texture_toppa(indice: int, pixel: PackedByteArray, w: int, h: int) -> Texture2D:
	# Play2D.cpp:1952-1960, 2022-2025: una texture PATCH x PATCH RGBA8 per pallina (s_covers[idx]), con un giro di
	# COVER_RING copie (cv.tex[s_coverFrame % COVER_RING]) per non riscrivere la stessa memoria mentre la GPU la legge.
	# I pixel della toppa (w x h, RGBA8) vanno in alto a sinistra; il resto della texture resta com'e' (cv.pixels, 1957).
	var t0 := _t_inizio()
	var cv = _covers.get(indice, null)
	if cv == null:
		var img0 := Image.create_empty(Play2DPalla.PATCH, Play2DPalla.PATCH, false, Image.FORMAT_RGBA8)
		img0.fill(Color(0, 0, 0, 0))
		cv = {"img": img0, "tex": []}
		_covers[indice] = cv
	if w <= 0 or h <= 0 or pixel.size() < w * h * 4:
		_t_fine("tex.toppa", t0)
		return null
	var slot := _cover_frame % Play2DPalla.COVER_RING
	var tex_arr: Array = cv["tex"]
	var img: Image = cv["img"]
	var regione := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, pixel)
	img.blit_rect(regione, Rect2i(0, 0, w, h), Vector2i.ZERO)
	while tex_arr.size() <= slot:
		tex_arr.append(ImageTexture.create_from_image(img))
		if misura:
			misura_aggiungi("create.toppa", 0.0)
	var tex: ImageTexture = tex_arr[slot]
	tex.update(img)
	if misura:
		misura_aggiungi("update.toppa", 0.0)
	_t_fine("tex.toppa", t0)
	return tex


func _texture_flasher(nome: String) -> Texture2D:
	# Immagine del tavolo per il flasher vivo, come vista_2d.gd _fla_texture (F1b): prima il fornitore, poi la
	# cartella desc["vpx_immagini"]. Qui non c'e' il tavolo: G7 colleghera' fornitore_immagine o cartella_immagini.
	if nome == "":
		return null
	if _img_cache.has(nome):
		return _img_cache[nome]
	var t0 := _t_inizio()
	var tex: Texture2D = null
	if fornitore_immagine.is_valid():
		var r = fornitore_immagine.call(nome)
		if r is Texture2D:
			tex = r
	if tex == null and cartella_immagini != "":
		for est in EST_IMMAGINI:
			var fp := cartella_immagini.path_join(nome + "." + est)
			if FileAccess.file_exists(fp):
				tex = _texture_file(fp)
				break
	_img_cache[nome] = tex
	_t_fine("tex.flasher", t0)
	return tex


func _texture_flasher_comando(cmd: Dictionary) -> Texture2D:
	# Play2D.cpp:3267-3281 (DrawFlashers): immagine del flasher vivo; la copia velata SOLO nel passo dei flasher bassi
	# (!overBalls, 3274-3278), e se la copia non si puo' fare si disegna l'immagine originale (3280-3281).
	var nome_img := str(cmd.get("immagine", ""))
	var tex := _texture_flasher(nome_img)
	if tex == null:
		return null
	if str(cmd.get("passo", "")) != "flasher_bassi":
		return tex
	var velata := _texture_flasher_velata(cmd, tex)
	return velata if velata != null else tex


func _texture_flasher_velata(cmd: Dictionary, tex: Texture2D) -> Texture2D:
	# Play2D.cpp:762-881 VeloFlasherImage: la copia velata dell'immagine del flasher, fatta una volta e tenuta in
	# memoria per «nome flasher | nome immagine» (765-768); null = non si puo' fare, si disegna l'originale.
	var nome_fl := str(cmd.get("nome", ""))
	var nome_img := str(cmd.get("immagine", ""))
	var key := nome_fl + "|" + nome_img
	if _velo_imgs.has(key):
		return _velo_imgs[key]
	if _velo_no.has(key):
		return null
	if _velo_in_corso.has(key):
		var vc: Dictionary = _velo_in_corso[key]
		if not WorkerThreadPool.is_task_completed(int(vc["task"])):
			return null                       # non pronta: per qualche fotogramma si disegna l'originale
		WorkerThreadPool.wait_for_task_completion(int(vc["task"]))
		_velo_in_corso.erase(key)
		return _registra_velata(key, (vc["esito"] as Array)[0], int(vc["bytes"]))
	var t0 := _t_inizio()
	# Play2D.cpp:773-802: la copia gia' cotta dalla cottura (s_veloBake: nome immagine -> velati/<immagine>.png),
	# caricata col caricatore delle immagini del tavolo; se non si carica si calcola qui, come il C++ (799-802).
	var percorso := str(dati.velati.get(nome_img, ""))
	if percorso != "":
		var t_bake := _texture_file(percorso)
		if t_bake != null and t_bake.get_width() > 0 and t_bake.get_height() > 0:
			_velo_imgs[key] = t_bake
			_t_fine("tex.velo", t0)
			return t_bake
	# Play2D.cpp:804-810: FlasherCornersBaked + FitAffineUV (angoli in pixel cotti e uv del flasher)
	var ang := Play2DVelo.flasher_corners_baked(dati, cmd.get("punti", []), cmd.get("uv", []))
	if ang.is_empty():
		_velo_no[key] = true
		_t_fine("tex.velo", t0)
		return null
	# Play2D.cpp:811-817: immagine leggibile in memoria (RGBA8)
	var img := tex.get_image()
	if img == null:
		_velo_no[key] = true
		_t_fine("tex.velo", t0)
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var bytes := w * h * 4
	# Play2D.cpp:819-826: w, h validi e tetto di memoria delle copie velate (VELO_MAX_BYTES)
	if w <= 0 or h <= 0 or _velo_imgs_bytes + bytes > Play2DVelo.VELO_MAX_BYTES:
		_velo_no[key] = true
		_t_fine("tex.velo", t0)
		return null
	# Play2D.cpp:827-881: il calcolo della copia (Play2DVelo.vela_immagine); addBlend = add_blend != AB_NONE (3276)
	if velo_subito:
		# prove: calcolo sincrono, come prima
		_velo_imgs_bytes += bytes
		var out := Play2DVelo.vela_immagine(dati, ang["px"], ang["py"], ang["tu"], ang["tv"], img,
			int(cmd.get("add_blend", 0)) != 0)
		return _registra_velata(key, out, bytes, t0)
	# il calcolo in un altro thread: il disegno non si ferma
	var esito := [{}]
	var dt := dati
	var add := int(cmd.get("add_blend", 0)) != 0
	_velo_imgs_bytes += bytes                 # prenotati subito: il tetto vale anche per le copie in corso
	var task := WorkerThreadPool.add_task(func() -> void:
		esito[0] = Play2DVelo.vela_immagine(dt, ang["px"], ang["py"], ang["tu"], ang["tv"], img, add))
	_velo_in_corso[key] = {"task": task, "esito": esito, "bytes": bytes}
	_t_fine("tex.velo", t0)
	return null


func _registra_velata(key: String, out: Dictionary, bytes := 0, t0 := 0) -> Texture2D:
	# Parte finale della copia velata: texture registrata e byte (solo le copie calcolate, Play2D.cpp:855-877);
	# se il calcolo non ha dato niente, la chiave si segna impossibile e i byte prenotati si tolgono.
	if out.is_empty():
		_velo_no[key] = true
		_velo_imgs_bytes -= bytes
		if t0 > 0:
			_t_fine("tex.velo", t0)
		return null
	var tex_v := ImageTexture.create_from_image(out["immagine"])
	if misura:
		misura_aggiungi("create.velo", 0.0)
	_velo_imgs[key] = tex_v
	if t0 > 0:
		_t_fine("tex.velo", t0)
	return tex_v
