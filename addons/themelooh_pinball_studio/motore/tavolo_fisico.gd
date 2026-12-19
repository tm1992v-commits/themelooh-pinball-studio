# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Tavolo fisico 2D GENERICO: costruisce sponde, palette, bumper, fionde, bersagli, buche, passaggi sotterranei,
## Nessuna grafica e nessuna regola: segnala gli eventi con `evento` e obbedisce ai comandi delle regole.
class_name TavoloFisico
extends Node2D

## tipo: "bumper", "fionda", "bersaglio", "buca", "passaggio_entrata", "passaggio_uscita", "rampa_entrata",
## "rampa", "rampa_fallita", "sensore", "kickback", "lancio", "ricaduta", "spinner", "porta", "captive", "prigione",
## "deviatore"; id = nome del pezzo nel disegno.
signal evento(tipo: String, id: String, posizione: Vector2)
signal pallina_creata(p: Pallina)
signal pallina_persa(p: Pallina, rimaste: int)

var d: Dictionary                     # descrizione del tavolo
## E2 (19/12/2026): cartella del file .tavolo da cui il tavolo è stato letto (per risolvere i percorsi relativi di
## `vpx_cottura`, `vpx_pack`, `vpx_immagini`, `vpx_fisica`); "" = non nota, si usa `PercorsiVPX.cartella_tavolo`.
var cartella_tavolo := ""
var r_pallina := 13.5

# --- stato impostato dalle regole
var tilt := false
var kickback_accesi := {}           # id kicker di recupero -> true se acceso (più kicker: Flipper Spazio, 22/11)
var autoplay := false
var _palline_senza_collisioni := false   # le palline le muove un motore esterno (TavoloVPX): niente corpi dei muri di Godot
var buche_aperte := {}               # id buca -> false per disattivarla (di base tutte attive)
## R11A (08/12): una buca che lo script del tavolo ABILITA e SPEGNE (`.Enabled = 1/0`, es. quando i bersagli di una
## condizione sono stati colpiti). Spenta, la pallina le PASSA SOPRA come in VPX: `_prova_buca` non la prende. Lo stato è
## quello del codice di caricamento dello script (campo «enabled» del pack), poi lo cambiano le regole.
var palline_multiball_attese := 0    # palline in più chieste da una buca che fa riapparire la pallina altrove (AddMultiball n)

# --- stato letto da grafica e test
var palline: Array[Pallina] = []
var pallina_in_corsia: Pallina = null
var carica := 0.0
var caricando := false
var palette := {}                    # id -> AnimatableBody2D
var bersagli_giu := {}               # id -> true se abbattuto
var rampe := {}                      # id -> Binario
var passaggi := {}                   # id -> descrizione
var in_passaggio := {}               # Pallina -> [id passaggio, tempo trascorso, durata]
var in_portale := {}                 # Pallina -> [id portale d'ingresso, secondi rimasti]
## R6 (04/12/2026): RITORNI fra buche (teletrasporto). Una buca che nello script del tavolo DISTRUGGE la pallina
## («NOME.destroyball») e, dopo i suoi timer, un'altra buca che ne CREA una nuova («ALTRO.createball» + «ALTRO.Kick
## angolo, forza») diventa un ritorno: la pallina entra qui, sparisce (NON è una pallina persa) e dopo il tempo dei timer
## riappare là, calciata con l'angolo e la forza di VPX. I dati sono in desc["ritorni"] (leggibili e modificabili anche
## senza script) oppure riconosciuti dallo script (ScriptVPX.ritorni): gli script non si eseguono, si riconoscono.
var ritorni := {}                    # id buca d'ingresso → {"a": id uscita, "tempo": s, "angolo": °, "forza": mm/s, "inclinazione": °}
var in_ritorno := {}                 # Pallina → [secondi rimasti, ritorno]
var portale_dest := {}               # id portale -> id portale da cui esce la pallina (lo decidono le regole)
var _buche := {}                     # id buca -> descrizione
var _ultimo_elastico := {}
var collisioni := 0
var incastri := 0                    # interventi delle sicurezze (obiettivo: 0)
var registro_incastri: Array = []    # posizioni degli interventi (per correggere la geometria)
var deviatori := {}                  # id -> true se aperto (la pallina prende il ramo "aperto")
var porte_aperte := {}               # id -> true se aperta
## 29/11 (punto C): pezzi che lo script del tavolo VPX mostra/nasconde o abbassa/alza (desc["pezzi_script"], cottura):
## nome minuscolo -> true se mostrato (visibile e alzato). Il disegno lo legge; le regole lo cambiano con mostra_pezzo()
var pezzi_mostrati := {}
signal pezzo_script(nome: String, mostrato: bool)
var lame_in_b := {}                  # deviatori sul piano: id -> true se nella posizione «b»
## G6 (a-3, 03/12/2026): SOLIDITÀ comandabile durante la partita (muri, rampe, porte). Una regola dello script, una
## missione o il progettista accendono/s spengono la collisione di un pezzo SENZA muoverlo, e mai addosso a una pallina:
## la richiesta resta in attesa finché la pallina non si è allontanata (`_solidi_vogliono`), e una durata («per_ms») fa
## tornare il pezzo com'era contando sul tempo del gioco (`_solidi_ritorno`).
var solidi := {}                     # id → true se la collisione è ACCESA adesso (stato vero, non la richiesta)
var _solidi_parti := {}              # id → [nodo] i corpi da accendere/spegnere
var _solidi_geo := {}                # id → {"tipo": "muro"|"rampa"|"porta", "punti": PackedVector2Array, "livello": int}
var _solidi_vogliono := {}           # id → accesso richiesto e non ancora applicato
var _solidi_ritorno := {}            # id → [istante in cui rimettere com'era, accesso da rimettere]
var _solidi_spenti := {}             # id → true se all'avvio deve stare spento (solido_iniziale = false)
var _rami_imbocchi := {}             # nome rampa → [Area2D degli imbocchi]: si spengono con la rampa (imposta_solido)
var spinner_giri := {}               # id -> giri dell'ultimo passaggio
var spinner_vel := {}                # id -> velocità di rotazione attuale (giri/s, per la grafica)
var spinner_verso := {}              # id -> +1 / -1: verso di rotazione (dipende da dove arriva la pallina, 22/11)
var spinner_angolo := {}             # id -> angolo vero della lamina (rad, 0 = appesa) quando lo dà il motore (VPX); vuoto = la grafica lo ricava da spinner_vel
var prigionieri := {}                # id prigione -> Array[Pallina] tenute nei posti
var captive := {}                    # id -> RigidBody2D della pallina prigioniera
var mobili := {}                     # id -> AnimatableBody2D dei bersagli mobili
var mobili_via := {}                 # id -> tempo di ritorno dei bersagli mobili spariti dopo un colpo (19/11)
var t_gioco := 0.0
var _scatola_nera := Parametri.argomenti.has("scatola_nera")   # prova (sviluppo): storia delle palline negli incastri
var cancelli_t := {}                   # id cancelletto -> istante dell'ultimo passaggio (per la lamina che si apre)
var cancello_apertura := {}           # id cancelletto -> apertura 0..1 vera data dal motore (VPX); vuoto = la grafica la ricava da cancelli_t
var sensori_dentro := {}              # id sensore (rollover) -> quante palline ci stanno sopra adesso (motore VPX: entra/esce); la grafica abbassa il filo
## R10D (07/12/2026): SENSORI IN QUOTA. Un sensore che sta SOPRA una superficie (una rampa, un piano rialzato: campi
## «quota» = altezza in mm sopra il piano del tavolo, «quota_alta» = altezza del suo volume, «rampa» = rampa su cui è
## appoggiato) non può usare l'Area2D: la pallina che percorre un binario ha collision_layer = 0 (Pallina.sali_su),
## quindi l'area non la vede MAI e il sensore contava zero passaggi col motore dell'editor. Questi sensori si guardano a
## ogni fotogramma (_sensori_in_quota_passo), con lo stesso schema dello spinner sulle rampe (_spinner_su_rampa).
var _sensori_quota: Array = []        # descrizioni pronte: {"id", "pos", "quota", "quota1", "rett_in", "rett_fuori"}
var _sensori_quota_dentro := {}       # id sensore -> {Pallina: true}: le palline che ci stanno dentro ADESSO (un evento all'ingresso)

var _coda: Array = []
var _auto_lancio := -1.0
var _cancello: StaticBody2D
var _forme_bersagli := {}
var _tenute := {}                    # Pallina -> [secondi, buca]
var _auto := {}
var _contatti := 0
var _t_contatti := 0.0
var _materiali := {}
var _info_rampe := {}
var pareti_rampe: Array = []          # [nome rampa, livello, linee] dei tratti bassi solidi (per test e disegno dall'alto)
var _lancio_pos := Vector2.ZERO
var _corsia_x := 0.0
var _angoli := Vector2(0.5, -0.5)
var _porte := {}                     # id -> StaticBody2D
var _info_porte := {}
var _mat_paletta: PhysicsMaterial      # gomma della paletta (in movimento / ferma in alto)
var _mat_paletta_ferma: PhysicsMaterial
var _ultimo_colpo := {}              # id bersaglio mobile/captive -> tempo dell'ultimo colpo
var _in_rilascio := {}               # id prigione -> true mentre libera le palline
## CAMPI (23/11, studio: Space Cadet «FieldEffect» + magneti MPF): zone che spingono la pallina verso un centro.
## tipo "pozzo" = pozzo di gravità (curva le traiettorie); tipo "magnete" = prende, trattiene, lancia (Magna-Save).
var campi := {}                      # id -> descrizione
var campi_accesi := {}               # id -> true se acceso (lo decidono le regole)
var _campi_da_sensore := {}          # v0.35: id sensore -> campi che accende
var _campi_timer := {}               # v0.35: id campo -> secondi prima di spegnersi da solo
## E11a (19/12/2026): id dei campi che nel motore VPX fa lo SCRIPT VBScript con le classi di core.vbs
## (cvpmMagnet/cvpmTurntable su un Trigger di VUPIICS): _campi_passo e l'accensione da sensore li saltano.
var campi_nativi := {}
var _magnete_stato := {}             # id magnete -> [fase, secondi rimasti, corpi del campo]  fase: "prendi" | "lascia"
## PIATTO ROTANTE (R11B, 09/12/2026): tipo di campo «gira». Lo stato di ogni piatto è la velocità di rotazione che ha
## ADESSO (nella scala dello script del tavolo: es. 10 = la velocità massima che lo script chiede).
var _gira := {}                      # id campo -> velocità di rotazione attuale
var _canale := {}                    # canale di lancio curvo (centro, raggi, angoli): la pallina lì dentro è «in corsia»

## v0.35: fisica PROPRIA DEL TAVOLO (desc["fisica"], es. misurata in VPX con la cottura): solo i valori che ci sono
## cambiano, il resto viene da config/gioco.cfg. Tavoli senza «fisica»: tutto come prima.
## Quale motore muove la pallina (TavoloVPX la ridefinisce): per il pannello di debug e le prove.
func descrizione_motore() -> String:
	return "motore dell'editor"

func fis(chiave: String, predefinito: float) -> float:
	var f = d.get("fisica", {})
	if f is Dictionary and f.has(chiave):
		return float(f[chiave])
	return float(Parametri.valore("fisica", chiave, predefinito))

func gravita() -> float:
	return fis("gravita", 950.0)

## Prove (banco di misura): id paletta → true/false forza la paletta alzata/abbassata, come un tasto tenuto.
var palette_forzate := {}

func _init(descrizione: Dictionary) -> void:
	d = descrizione

## Prova (sviluppo, --memoria_dettagli): memoria di Godot a ogni gruppo di pezzi costruito
func _mem_pezzo(tag: String) -> void:
	if Parametri.argomenti.has("memoria_dettagli"):
		print("MEMORIA_PEZZI %-34s %.1f MB" % [tag, OS.get_static_memory_usage() / 1048576.0])

func _ready() -> void:
	_mem_pezzo("inizio")
	_prepara_pezzi_script()
	_carica_ritorni()
	# G6 (a-3): ogni muro/rampa/porta è comandabile fin da subito (i corpi, quando ci sono, si aggiungono dopo; col
	# motore VPX i corpi di Godot non si creano affatto: la collisione vera la tiene il motore)
	_registra_solidi_dal_tavolo()
	r_pallina = d["raggio_pallina"]
	Parametri.fisica_tavolo = d.get("fisica", {}) if d.get("fisica") is Dictionary else {}
	_lancio_pos = d["lancio"]["pos"]
	_corsia_x = d["lancio"]["corsia_x"]
	_angoli = d["paletta_angoli"]
	# gravità lungo il piano inclinato, dal file dei parametri; v0.35: un tavolo può avere la sua (misurata, es. da VPX)
	PhysicsServer2D.area_set_param(get_world_2d().space, PhysicsServer2D.AREA_PARAM_GRAVITY, gravita())
	_materiali = {
		"legno": _materiale(Parametri.f("rimbalzo_legno", 0.35), 0.1),
		"metallo": _materiale(Parametri.f("rimbalzo_metallo", 0.22), 0.05),
		"gomma": _materiale(Parametri.f("rimbalzo_gomma", 0.62), Parametri.f("attrito_gomma", 0.5), Parametri.f("calo_gomma", 0.3)),
		"elastico": _materiale(Parametri.f("rimbalzo_elastico", 0.88), Parametri.f("attrito_gomma", 0.5), Parametri.f("calo_gomma", 0.3)),
	}
	# 02/12 (MEM-002): se le palline le muove un motore esterno (VPX) i corpi dei muri di Godot non servono a niente (le palline
	# non li toccano: ≈ 12 MB sul tavolo pilota); il disegno e le regole usano i dati del tavolo, non questi corpi
	if not _palline_senza_collisioni:
		for m in d["muri"]:
			_crea_muro(m)
	_mem_pezzo("dopo i muri")
	_cancello = StaticBody2D.new()
	_cancello.physics_material_override = _materiali["metallo"]
	var sc := SegmentShape2D.new()
	sc.a = d["cancello"][0]
	sc.b = d["cancello"][1]
	var csc := CollisionShape2D.new()
	csc.shape = sc
	_cancello.add_child(csc)
	add_child(_cancello)
	for b in d["bumper"]:
		_crea_bumper(b)
	for f in d["fionde"]:
		_crea_fionda(f)
	for e in d.get("elastici", []):
		_crea_elastico(e)
	# v0.31: torrette spara-vernice (la pallina tocca solo il piede tondo)
	for to in d.get("torrette", []):
		_crea_torretta(to)
	# v0.31: territori che si colorano quando la pallina ci passa sopra (solo sensore: nessuna collisione)
	for te in d.get("territori", []):
		if bool(te.get("pallina_sopra", false)):
			_crea_sensore_territorio(te)
	_mem_pezzo("dopo bumper fionde elastici")
	for t in d["bersagli"]:
		_crea_bersaglio(t)
	for p in d["passaggi"]:
		passaggi[p["id"]] = p
	_mem_pezzo("dopo i bersagli")
	for b in d["buche"]:
		# R8B: le buche importate SOLO perché sono un ritorno (prima erano scartate: su una rampa o release/trough)
		# restano pezzi del tavolo e il ritorno resta salvato, ma il motore dell'editor non crea la loro area di cattura:
		# in partita valgono esattamente come prima (il motore VPX le usa comunque, perché ha le sue buche vere).
		if bool(b.get("solo_ritorno", false)):
			continue
		_crea_buca(b)
	_mem_pezzo("dopo le buche")
	for r in d["rampe"]:
		# Pinball Editor 2D v0.30: «punti_gioco» = la rampa con le salite e discese degli incroci (se ci sono)
		var bin := Binario.new(r["id"], r["punti_gioco"] if r.get("punti_gioco") is Array and not r["punti_gioco"].is_empty() else r["punti"])
		bin.livello = _liv(r)
		# G6 (a-3): ogni rampa è comandabile (anche quella che non ha sponde solide: si spengono gli imbocchi)
		_registra_solido(str(r["id"]), "rampa", null, r)
		# v0.35: attrito di Coulomb della rampa come in VPX (dal pezzo VPX o dal suo materiale); 0,3 = predefinito di VPX
		var fv = r.get("fisica_vpx")
		bin.attrito_vpx = float(fv.get("attrito", 0.3)) if fv is Dictionary else float(r.get("attrito_vpx", 0.3))
		bin.quota_inizio = quota_livello(bin.livello)
		bin.livello_fine = int(r.get("livello_fine", 0))
		bin.quota_fine = quota_livello(bin.livello_fine)
		if r.get("mezze") is Array:
			bin.imposta_mezze(r["mezze"])
		elif float(r.get("larghezza", 0.0)) > 0.0:
			# v0.19: rampa da immagine: pareti larghe come il disegno
			bin.imposta_mezze([[0.0, float(r["larghezza"]) * 0.5], [1.0, float(r["larghezza"]) * 0.5]])
		rampe[r["id"]] = bin
		_info_rampe[r["id"]] = r
		# Imbocco solo dove la rampa parte DAL PIANO del suo livello (come in Visual Pinball / VPE: la pallina sale su
		# una rampa solo rotolando sul suo pavimento, che comincia a quota zero). Le rampe che proseguono da una cima
		# precedente: prima avevano un imbocco anche sul piano e una pallina che passava SOTTO il tetto del Castello o
		if absf(float(r["punti"][0].z) - bin.quota_inizio) < 1.0:
			_crea_ingresso_rampa(bin)
		# segnata "due_sensi" si può prendere anche dall'uscita, e la pallina la percorre al contrario. Prima entrava a
		# terra nel corridoio aperto dell'uscita e restava sul piano, sotto il disegno della rampa.
		if bool(r.get("due_sensi", false)) and absf(float(r["punti"][r["punti"].size() - 1].z) - bin.quota_fine) < 1.0:
			_crea_ingresso_rampa(bin, true)
		_crea_solido_rampa(bin, r)
	_mem_pezzo("dopo le rampe")
	# chi torna indietro da un binario concatenato risale nel binario da cui arrivava
	for r in d["rampe"]:
		if r.get("prosegue_in", "") != "" and rampe.has(r["prosegue_in"]):
			rampe[r["prosegue_in"]].precedente = rampe[r["id"]]
	for s in d["sensori"]:
		_crea_sensore(s)
	for dv in d.get("deviatori", []):
		deviatori[dv["id"]] = bool(dv.get("aperto", false))
	# Pinball Editor 2D v0.30: incroci COMUNICANTI (innesti a metà binario) con il loro deviatore
	for inn in d.get("innesti", []):
		if rampe.has(inn["a"]) and rampe.has(inn["b"]):
			rampe[inn["a"]].innesti.append({"s": float(inn["sa"]), "verso": inn["b"], "s_dest": float(inn["sb"]), "id": inn["id"], "devia": str(inn.get("devia", "alterna"))})
			rampe[inn["b"]].innesti.append({"s": float(inn["sb"]), "verso": inn["a"], "s_dest": float(inn["sa"]), "id": inn["id"], "devia": str(inn.get("devia", "alterna"))})
			deviatori[inn["id"]] = str(inn.get("devia", "alterna")) == "sempre"
	_mem_pezzo("dopo i sensori")
	for po in d.get("porte", []):
		_crea_porta(po)
	for la in d.get("lame", []):
		_crea_lama(la)
	for sp in d.get("spinner", []):
		_crea_spinner(sp)
	for cg in d.get("cancelli", []):
		_crea_cancello(cg)
	for cb in d.get("captive", []):
		_crea_captive(cb)
	for bm in d.get("bersagli_mobili", []):
		_crea_bersaglio_mobile(bm)
	var kb = d.get("kickback", [])
	for k in (kb if kb is Array else [kb]):
		_crea_kickback(k)
	_mem_pezzo("dopo porte spinner cancelli captive")
	for p in d["palette"]:
		palette[p["id"]] = _crea_paletta(p)
		_auto[p["id"]] = 0.0
	for cp in d.get("campi", []):
		campi[cp["id"]] = cp
		campi_accesi[cp["id"]] = bool(cp.get("acceso", false))
		# v0.35: campo acceso da un sensore (es. magnete di un tavolo VPX: si accende quando la pallina passa sul sensore)
		for sid in cp.get("accendi_con", []):
			if not _campi_da_sensore.has(str(sid)):
				_campi_da_sensore[str(sid)] = []
			_campi_da_sensore[str(sid)].append(cp["id"])
	_canale = d["lancio"].get("canale", {})
	# G6 (a-5): i pezzi che all'avvio devono stare spenti (solido_iniziale = false) si spengono ADESSO, prima che esista
	# una pallina: nessuna collisione nuova rispetto a prima, nessun cambio addosso a qualcuno
	_applica_solidi_spenti()
	var dim: Vector2 = d["dimensioni"]
	var scarico := _area(Vector2(_corsia_x * 0.5, dim.y + 45), _rett(Vector2(_corsia_x + 40, 40)))
	scarico.body_entered.connect(func(b):
		if _e_pallina(b):
			_scarica(b))

# ================================================================ costruzione
static func _liv(info: Dictionary) -> int:
	return int(info.get("livello", 0))

## Altezza grafica (mm) del piano di un livello: 0 = piano principale.
func quota_livello(l: int) -> float:
	if l == 0:
		return 0.0
	return float(d.get("livelli", {}).get(l, {}).get("altezza", 0.0))

func _crea_muro(m: Dictionary) -> void:
	# v0.35: muro che la pallina NON tocca (es. da VPX: più basso del centro della pallina, o tutto sopra di lei):
	# resta nel disegno, senza collisione
	if bool(m.get("passa_pallina", false)):
		return
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(_liv(m))
	corpo.physics_material_override = _materiali[m["tipo"]]
	corpo.set_meta("id", m.get("id", ""))
	_registra_solido(str(m.get("id", "")), "muro", corpo, m)
	var linea: PackedVector2Array = m["punti"]
	# Pinball Editor 2D v0.17: muro PIENO = tutta la forma è un blocco (fianco di un piano rialzato visto dal tavolo)
	if m.get("pieno", false) and linea.size() >= 3:
		if not Geometry2D.decompose_polygon_in_convex(linea).is_empty():
			var cp := CollisionPolygon2D.new()
			cp.polygon = linea
			corpo.add_child(cp)
		else:
			# v0.34 (tavolo pilota «Ombra» da VPX): forme curve con molti punti che Godot non sa dividere in pezzi convessi
			# («Convex decomposing failed»): prima il muro restava SENZA collisione e la pallina ci passava attraverso.
			# Ora si divide in triangoli; se nemmeno questo riesce, resta almeno il contorno.
			var tri := Geometry2D.triangulate_polygon(linea)
			if not tri.is_empty():
				for k in range(0, tri.size(), 3):
					var sh := ConvexPolygonShape2D.new()
					sh.points = PackedVector2Array([linea[tri[k]], linea[tri[k + 1]], linea[tri[k + 2]]])
					var cs_t := CollisionShape2D.new()
					cs_t.shape = sh
					corpo.add_child(cs_t)
			else:
				var cp_s := CollisionPolygon2D.new()
				cp_s.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
				var chiusa := PackedVector2Array(linea)
				chiusa.append(linea[0])
				cp_s.polygon = chiusa
				corpo.add_child(cp_s)
		add_child(corpo)
		# v0.34 (28/11, fionde del tavolo pilota «Ombra»): anche il muro PIENO ha i suoi tratti-fionda. Prima si usciva qui e le
		# fionde di VPX (blocchi pieni con un lato «slingshot») non spingevano: la pallina rimbalzava come su un muro.
		_crea_tratti_fionda(m)
		return
	for i in range(linea.size() - 1):
		if m["tipo"] == "legno":
			# sponda esterna: blocco pieno spesso 80 mm verso l'esterno, 6 mm DIETRO la linea di contatto (lezione dei
			# pirati: con la sola linea una pallina velocissima poteva finire oltre). La pallina tocca la linea liscia;
			# il blocco serve solo se la sfonda (se fosse a filo, i suoi spigoli rimandavano indietro la pallina).
			corpo.add_child(_spessore(linea[i], linea[i + 1]))
		elif m.has("centro"):
			# muro "pieno" (es. bordo di un piano rialzato): blocco spesso verso l'esterno, dietro la linea di contatto
			corpo.add_child(_spessore(linea[i], linea[i + 1], m["centro"]))
		# 23/11 (studio, difetto D4): le guide sottili isolate (metallo, gomma) hanno uno SPESSORE di 3 mm invece della
		# sola linea: alla velocità massima una pallina attraversava una guida corta colpita di testa.
		if m["tipo"] in ["metallo", "gomma"] and not m.get("senso_unico", false) and not m.has("centro"):
			_lamina(corpo, linea[i], linea[i + 1], clampf(float(m.get("lamina", 1.5)), 0.1, 3.0))
			continue
		var seg := SegmentShape2D.new()
		seg.a = linea[i]
		seg.b = linea[i + 1]
		var cs := CollisionShape2D.new()
		cs.shape = seg
		# senso unico: ferma solo la pallina che scende (verso il giocatore), lascia passare chi sale
		cs.one_way_collision = m.get("senso_unico", false)
		corpo.add_child(cs)
	add_child(corpo)
	_crea_tratti_fionda(m)

## Pinball Editor 2D (24/11): tratti-FIONDA su qualunque muro (come lo «slingshot» per tratto di VPX)
func _crea_tratti_fionda(m: Dictionary) -> void:
	var tratti: Array = m.get("fionde_tratti", [])
	for k in tratti.size():
		_crea_tratto_fionda(m, k, tratti[k][0], tratti[k][1])

## Tratto-fionda di un muro: la pallina che lo tocca riceve una spinta lungo la normale (verso l'esterno del muro),
## più forte al CENTRO del tratto e debole agli estremi (profilo a parabola, come lo slingshot di VPX:
## forza × (1 − d²), d = −1…+1 lungo il tratto; qui con un minimo del 20 % perché la gomma spinge comunque un po').
## Evento: tipo "fionda", id "<id muro>#<n>" (per punti, luci e la gomma che si muove nella grafica).
func _crea_tratto_fionda(m: Dictionary, k: int, a: Vector2, b: Vector2) -> void:
	var lungo := a.distance_to(b)
	if lungo < 20.0:
		return
	var n := (b - a).orthogonal().normalized()
	var pts: PackedVector2Array = m["punti"]
	var centro := Vector2.ZERO
	for q in pts:
		centro += q
	centro /= maxf(1.0, float(pts.size()))
	if n.dot((a + b) * 0.5 - centro) < 0.0:
		n = -n
	var id := "%s#%d" % [m.get("id", "muro"), k]
	var forza_base := float(m.get("forza_fionda", fis("spinta_fionda", 680.0)))
	var area := _area((a + b) * 0.5 + n * (r_pallina + 1.0), _rett(Vector2(maxf(10.0, lungo - 12.0), 6.0)), (b - a).angle(), _liv(m))
	area.body_entered.connect(func(bb):
		if _e_pallina(bb) and not tilt:
			bb.fionde_fila = bb.fionde_fila + 1 if bb.dal_lancio - bb.ultima_fionda < 1.2 else 1
			bb.ultima_fionda = bb.dal_lancio
			var t := clampf((bb.global_position - a).dot(b - a) / (lungo * lungo), 0.0, 1.0)
			var dd := t * 2.0 - 1.0
			var forza := forza_base * maxf(0.2, 1.0 - dd * dd) * randf_range(0.92, 1.04)
			if bb.fionde_fila >= 4:
				forza *= 0.5
			bb.respingi(n.rotated(randf_range(-0.08, 0.08)), forza)
			_segnala("fionda", id, a.lerp(b, t)))

## Lamina: rettangolo sottile attorno al segmento a-b (mezzo spessore `m` mm), con le punte arrotondate da due cerchi.
## Le forme vanno direttamente nel corpo (Godot non vede le forme dentro un nodo intermedio).
func _lamina(nodo: CollisionObject2D, a: Vector2, b: Vector2, m: float) -> void:
	var n := (b - a).orthogonal().normalized() * m
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array([a + n, b + n, b - n, a - n])
	nodo.add_child(poly)
	for p in [a, b]:
		var cs := CollisionShape2D.new()
		cs.shape = _cerchio(m)
		cs.position = p
		nodo.add_child(cs)

func _spessore(a: Vector2, b: Vector2, centro := Vector2(-1, -1)) -> CollisionPolygon2D:
	var n := (b - a).orthogonal().normalized()
	if centro.x < 0.0:
		centro = Vector2(d["centro_x"], 600.0)
	if n.dot((a + b) * 0.5 - centro) < 0.0:
		n = -n
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array([a + n * 6.0, b + n * 6.0, b + n * 80.0, a + n * 80.0])
	return poly

## calo = «falloff» del rimbalzo come VPX (Pinball Editor 2D, 24/11): più forte è il colpo, meno la gomma restituisce
## in proporzione. Lo applica la pallina (Pallina._calo_rimbalzo) leggendo il valore dal materiale; 0 = rimbalzo fisso.
func _materiale(rimbalzo: float, attrito: float, calo := 0.0) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.bounce = rimbalzo
	m.friction = attrito
	if calo > 0.0:
		m.set_meta("calo", calo)
	return m

func _area(pos: Vector2, forma: Shape2D, rot := 0.0, liv := 0) -> Area2D:
	var a := Area2D.new()
	a.collision_layer = 0
	a.collision_mask = Pallina.bit(liv)
	a.position = pos
	a.rotation = rot
	var cs := CollisionShape2D.new()
	cs.shape = forma
	a.add_child(cs)
	add_child(a)
	return a

func _rett(dim: Vector2) -> RectangleShape2D:
	var r := RectangleShape2D.new()
	r.size = dim
	return r

func _cerchio(r: float) -> CircleShape2D:
	var c := CircleShape2D.new()
	c.radius = r
	return c

func _statico(pos: Vector2, forma: Shape2D, mat: PhysicsMaterial, rot := 0.0, liv := 0) -> CollisionShape2D:
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(liv)
	corpo.position = pos
	corpo.rotation = rot
	corpo.physics_material_override = mat
	var cs := CollisionShape2D.new()
	cs.shape = forma
	corpo.add_child(cs)
	add_child(corpo)
	return cs

func _e_pallina(b) -> bool:
	return b is Pallina

func _segnala(tipo: String, id: String, pos: Vector2) -> void:
	evento.emit(tipo, id, pos)
	if tipo == "sensore" and _campi_da_sensore.has(id):
		for cid in _campi_da_sensore[id]:
			if campi_nativi.has(cid):
				continue        # E11a: il campo nativo lo accende lo script (core.vbs), non il gioco
			accendi_campo(cid, true)
			var per := float(campi[cid].get("acceso_per", 0.0))
			if per > 0.0:
				_campi_timer[cid] = per
	if not _porte_auto.is_empty() and tipo != "porta":
		_porte_su_evento(tipo, id)

## CANCELLETTO (Pinball Editor 2D v0.7, 24/11): lamina a senso unico, come il «gate» dei flipper veri e di VPX.
## La pallina passa solo nel verso della freccia (con rotazione 0: verso l'alto del tavolo), dall'altra parte trova un
## muro. Una zona sottile sulla lamina segnala il passaggio (evento "cancello") e la grafica fa alzare la lamina.
## Fisica: segmento a collisione «a senso unico» di Godot (blocca chi si muove lungo +y locale), margine largo perché
## alla velocità massima (3200 mm/s a 240 passi) la pallina fa 13 mm per passo.
func _crea_cancello(info: Dictionary) -> void:
	var id: String = info["id"]
	var mezza := float(info.get("larghezza", 40.0)) * 0.5
	var ang := float(info.get("angolo", 0.0))
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(_liv(info))
	corpo.physics_material_override = _materiale(0.3, 0.1)
	corpo.set_meta("id", id)
	var seg := SegmentShape2D.new()
	seg.a = Vector2(-mezza, 0)
	seg.b = Vector2(mezza, 0)
	var cs := CollisionShape2D.new()
	cs.shape = seg
	cs.one_way_collision = true
	cs.one_way_collision_margin = 16.0
	cs.position = info["pos"]
	cs.rotation = ang
	corpo.add_child(cs)
	add_child(corpo)
	cancelli_t[id] = -9.0
	var zona := _area(info["pos"], _rett(Vector2(mezza * 2.0, 10.0)), ang, _liv(info))
	zona.body_entered.connect(func(b):
		if _e_pallina(b) and not b.sul_binario():
			if t_gioco - float(cancelli_t[id]) > 0.25:
				_segnala("cancello", id, info["pos"])
			cancelli_t[id] = t_gioco)

## Pinball Editor 2D v0.19 (elementi da immagine): un bumper può essere OVALE ("raggio" = mezzo asse x, "raggio_y" =
## mezzo asse y, "angolo_coll" = rotazione) e avere la sua FORZA e il suo RIMBALZO; senza questi campi è il bumper di
## sempre (cerchio, forza del tavolo).
static func _ovale(rx: float, ry: float, n := 28) -> ConvexPolygonShape2D:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	var f := ConvexPolygonShape2D.new()
	f.points = pts
	return f

func _crea_bumper(info: Dictionary) -> void:
	var c: Vector2 = info["pos"]
	var r: float = info["raggio"]
	var ry := float(info.get("raggio_y", r))
	var ovale := absf(ry - r) > 0.5
	var rot := float(info.get("angolo_coll", 0.0)) if ovale else 0.0
	var mat := _materiale(float(info.get("rimbalzo", 0.85)), 0.1)     # 23/11: valore vero (prima 0,6 + 0,25 della pallina)
	_statico(c, _ovale(r, ry) if ovale else _cerchio(r), mat, rot, _liv(info))
	# zona che «sente» la pallina: la forma della pallina si somma già, quindi r + margine = distanza dal bordo del bumper.
	# Storico: margine = raggio pallina + 3 mm (la spinta partiva ~16 mm prima del contatto). v0.35: i tavoli misurati
	# in VPX hanno «bumper_margine» = 1 mm (spinta al contatto, come misurato); gli altri restano come prima (D-009).
	var mg := fis("bumper_margine", r_pallina + 3.0)
	var area := _area(c, _ovale(r + mg, ry + mg) if ovale else _cerchio(r + mg), rot, _liv(info))
	area.body_entered.connect(func(b):
		if _e_pallina(b) and not tilt and not b.sul_binario():
			# anti giro infinito (lezione del Molo dei pirati): dal 8° colpo di fila la spinta cala e va verso il basso
			b.barili_fila = b.barili_fila + 1 if b.dal_lancio - b.ultimo_barile < 1.0 else 1
			b.ultimo_barile = b.dal_lancio
			var dir: Vector2 = (b.global_position - c).normalized()
			if ovale:
				# normale dell'ovale nel punto più vicino alla pallina (spinge «fuori dalla superficie»)
				var q: Vector2 = (b.global_position - c).rotated(-rot)
				dir = Vector2(q.x / (r * r), q.y / (ry * ry)).normalized().rotated(rot)
			var forza := float(info.get("forza", fis("spinta_bumper", 760.0)))
			if b.barili_fila >= 8:
				dir = dir.lerp(Vector2(0, 1), 0.6).normalized()
				forza *= 0.5
			b.respingi(dir, forza)
			_segnala("bumper", info["id"], c))

func _crea_fionda(info: Dictionary) -> void:
	var fi: Array = info["punti"]
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(_liv(info))
	corpo.physics_material_override = _materiale(Parametri.f("rimbalzo_fionda", 0.2), Parametri.f("attrito_gomma", 0.5))
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array(fi)
	corpo.add_child(poly)
	add_child(corpo)
	var n := normale_fionda(fi)
	var a: Vector2 = fi[0]
	var b2: Vector2 = fi[2]
	var area := _area((a + b2) * 0.5 + n * (r_pallina + 1.0), _rett(Vector2(a.distance_to(b2) - 30.0, 6.0)), (b2 - a).angle(), _liv(info))
	var meta := (a + b2) * 0.5
	area.body_entered.connect(func(b):
		if _e_pallina(b) and not tilt:
			# piccola variazione e, dal 4° colpo di fila, spinta dimezzata (niente ping-pong infinito tra le fionde)
			b.fionde_fila = b.fionde_fila + 1 if b.dal_lancio - b.ultima_fionda < 1.2 else 1
			b.ultima_fionda = b.dal_lancio
			var forza := float(info.get("forza", fis("spinta_fionda", 680.0))) * randf_range(0.88, 1.05)
			if b.fionde_fila >= 4:
				forza *= 0.5
			b.respingi(n.rotated(randf_range(-0.12, 0.12)), forza)
			_segnala("fionda", info["id"], meta))

static func normale_fionda(fi: Array) -> Vector2:
	var dd: Vector2 = fi[2] - fi[0]
	var n := Vector2(dd.y, -dd.x).normalized()
	var centro: Vector2 = (fi[0] + fi[1] + fi[2]) / 3.0
	if n.dot((fi[0] + fi[2]) * 0.5 - centro) < 0:
		n = -n
	return n

## Normale di un bersaglio: la faccia che guarda verso le palette (asse +y ruotato dell'angolo).
static func normale_bersaglio(info: Dictionary) -> Vector2:
	return Vector2(0, 1).rotated(info["angolo"])

func _crea_bersaglio(info: Dictionary) -> void:
	var id: String = info["id"]
	var cs := _statico(info["pos"], _rett(info["dim"]), _materiale(float(info.get("rimbalzo", 0.5)), 0.2), info["angolo"], _liv(info))
	_forme_bersagli[id] = cs
	bersagli_giu[id] = false
	_ultimo_colpo[id] = -9.0
	# 23/11 (studio, difetto D2): il colpo si legge dal CONTATTO della pallina con il bersaglio (come l'interruttore
	# vero), con una finestra di 0,1 s per non contarlo due volte. Prima si leggeva entrando in un'area e guardando la
	# velocità DOPO il rimbalzo: i colpi lenti (150 mm/s) e alcuni veloci (2000 mm/s) non contavano.
	var corpo: StaticBody2D = cs.get_parent()
	corpo.set_meta("bersaglio", id)
	corpo.set_meta("info", info)

## Colpo della pallina su un bersaglio fisso o abbattibile (chiamata dal contatto della pallina).
func _colpo_bersaglio(b: Pallina, corpo: Node) -> void:
	var id: String = corpo.get_meta("bersaglio")
	var info: Dictionary = corpo.get_meta("info")
	if b.sul_binario() or bersagli_giu[id] or t_gioco - float(_ultimo_colpo[id]) < 0.1:
		return
	# conta solo sulla faccia (la pallina sta davanti), non da dietro
	if (b.global_position - Vector2(info["pos"])).dot(normale_bersaglio(info)) <= 0.0:
		return
	_ultimo_colpo[id] = t_gioco
	if info["abbattibile"]:
		bersagli_giu[id] = true
		_forme_bersagli[id].set_deferred("disabled", true)
	# una fionda piccola, spinge la pallina lungo la faccia (meno di un bumper)
	if bool(info.get("molla", false)) and not tilt:
		# spinta punta a quel punto, ma mai dentro il bersaglio (resta sempre dal lato della faccia)
		var n := normale_bersaglio(info)
		var dir := n
		if info.has("molla_verso"):
			var v: Vector2 = (Vector2(info["molla_verso"]) - b.global_position).normalized()
			dir = v if v.dot(n) > 0.25 else (v + n).normalized()
		b.respingi(dir.rotated(randf_range(-0.1, 0.1)), Parametri.f("spinta_molla", 760.0))
	_segnala("bersaglio", id, info["pos"])

## Rialza i bersagli abbattibili di un gruppo (appena nessuna pallina ci sta sopra).
func rialza(gruppo: String) -> void:
	for info in d["bersagli"]:
		if info["gruppo"] == gruppo and info["abbattibile"]:
			_rialza_quando_libero(info)

func _rialza_quando_libero(info: Dictionary) -> void:
	for i in 240:
		var libero := true
		for b in palline:
			if is_instance_valid(b) and b.global_position.distance_to(info["pos"]) < 30.0:
				libero = false
		if libero:
			break
		await get_tree().physics_frame
	bersagli_giu[info["id"]] = false
	_forme_bersagli[info["id"]].set_deferred("disabled", false)

func _crea_buca(info: Dictionary) -> void:
	_buche[info["id"]] = info
	var pos: Vector2 = info["pos"]
	var area := _area(pos, _cerchio(info["raggio"]), 0.0, _liv(info))
	if info["tipo"] == "prigione":
		prigionieri[info["id"]] = []
	area.body_entered.connect(func(b):
		if _e_pallina(b):
			_prova_buca(b, info))

## R11A: accende o spegne una buca comandata dallo script del tavolo. Spenta, la pallina non ci cade: le passa sopra,
## come in VPX (`HitCircle::HitTestBasicRadius` non prova nemmeno l'urto quando l'oggetto è spento).
func abilita_buca(id: String, acceso: bool) -> void:
	if id == "":
		return
	buche_aperte[id] = acceso

## La pallina sopra una buca ci cade (se la buca è aperta, la pallina è sul suo livello e non va troppo veloce).
## Chiamata all'ingresso nell'area e, per le palline lente, a ogni passo (una pallina entrata quando la buca
## la ignorava restava ferma sopra la buca senza cadere: collaudo del Palco, 18/11).
func _prova_buca(b: Pallina, info: Dictionary) -> void:
	if b.tenuta or b.nascosta or b.ignora_buche > 0.0 or b.sul_binario() or b.livello != _liv(info):
		return
	if not buche_aperte.get(info["id"], true):
		return
	# (21/11) la prigione è un cortile chiuso con una sola porta: la pallina che entra resta dentro a qualunque velocità
	# (prima oltre 1800 mm/s rimbalzava sul fondo e tornava fuori: la porta del castello sembrava non funzionare)
	if b.linear_velocity.length() > 1800.0 and not info["tipo"] in ["prigione", "scarico"]:
		return
	if info["tipo"] == "scarico":
		# v0.33: SCARICO come il «Drain» di VPX: la pallina entra ed è persa (tavoli con il fondo chiuso)
		_scarica.call_deferred(b)
	elif info["tipo"] == "passaggio":
		_entra_passaggio(b, passaggi[info["passaggio"]], info["id"])
	elif info["tipo"] == "prigione":
		_entra_prigione(b, info)
	elif ritorni.has(str(info["id"])):
		_entra_ritorno(b, ritorni[str(info["id"])], info)
	elif info["tipo"] == "portale":
		# PORTALE (Flipper Spazio): la pallina sparisce nel portale e dopo un attimo esce da questo o da un altro
		b.nascondi(info["pos"])
		in_portale[b] = [info["id"], float(info.get("tempo", 0.9))]
		_segnala("portale", info["id"], info["pos"])
	else:
		b.metti(info["pos"], Vector2.ZERO)
		b.tieni(info["pos"])
		_tenute[b] = [info["tempo"], info]
		_segnala("buca", info["id"], info["pos"])

## R6 (04/12/2026): I RITORNI FRA BUCHE. Prima quelli scritti nel tavolo (desc["ritorni"]: leggibili e modificabili
## anche da chi progetta un tavolo senza script), poi quelli riconosciuti dallo script del tavolo VPX.
## Nello script i pezzi hanno il nome di VPX: qui si traducono negli id delle buche dell'editor (campo «vpx»).
func _carica_ritorni() -> void:
	ritorni = {}
	for r in d.get("ritorni", []):
		if r is Dictionary and str(r.get("da", "")) != "":
			ritorni[str(r["da"])] = r
	if not ritorni.is_empty():
		return
	var sv: Dictionary = d["vpx_script"] if d.get("vpx_script") is Dictionary else {}
	var da_script: Dictionary = sv.get("ritorni", {})
	if da_script.is_empty():
		# tavoli importati prima del 04/12/2026: i ritorni non erano salvati nel tavolo → si rileggono dallo script del pack
		var pack := PercorsiVPX.percorso_vpx(d, "vpx_pack", cartella_tavolo)
		if pack == "" or not FileAccess.file_exists(pack.path_join("script.vbs")):
			return
		da_script = ScriptVPX.analizza(pack).get("ritorni", {})
	if da_script.is_empty():
		return
	var buca_di_vpx := {}
	for bu in d.get("buche", []):
		if str(bu.get("vpx", "")) != "":
			buca_di_vpx[str(bu["vpx"]).to_lower()] = bu
	for chi in da_script:
		var r: Dictionary = da_script[chi]
		var entrata: Dictionary = buca_di_vpx.get(str(chi), {})
		var uscita: Dictionary = buca_di_vpx.get(str(r.get("a", "")), {})
		if entrata.is_empty() or uscita.is_empty():
			continue
		var k: Array = r.get("kick", [0.0, 0.0, 0.0])
		ritorni[str(entrata["id"])] = {
			"da": str(entrata["id"]), "a": str(uscita["id"]),
			"tempo": float(r.get("tempo_ms", 0)) / 1000.0,
			"angolo": float(k[0]) if k.size() > 0 else 0.0,
			"forza": _forza_vpx_mm(float(k[1]) if k.size() > 1 else 0.0),
			"inclinazione": float(k[2]) if k.size() > 2 else 0.0,
			"multiball": int(r.get("multiball", 0)),
			"vpx": [chi, str(r.get("a", ""))],
		}

## La forza di un calcio: in VPX è in unità VPX per 10 ms; qui si gioca in mm/s (1 unità = 0,53975 mm, 100 passi/s).
func _forza_vpx_mm(forza: float) -> float:
	return forza * 0.53975 * 100.0

## R6: la pallina entra nella buca di un ritorno: sparisce e ricomparirà dall'altra parte dopo il tempo dei timer.
func _entra_ritorno(b: Pallina, r: Dictionary, info: Dictionary) -> void:
	b.nascondi(info["pos"])
	in_ritorno[b] = [float(r.get("tempo", 0.0)), r]
	_segnala("buca", str(info["id"]), info["pos"])

## R6: la velocità del calcio di ritorno, in mm/s, con la formula di VPX (VPC_VPCommunity/VPC_COMUNE_sorgente_privato/src/parts/kicker.cpp,
## Kicker::KickXYZ: «anglerad = ANGTORAD(angle)», angolo 0 = verso −Y, vel = (sin a · v, −cos a · v, sin(inclinazione) · v)).
func _vel_ritorno(r: Dictionary) -> Vector2:
	var a := deg_to_rad(float(r.get("angolo", 0.0)))
	return Vector2(sin(a), -cos(a)) * float(r.get("forza", 0.0))

## R6: la pallina riappare dalla buca d'uscita, calciata. Con il motore dell'editor è la STESSA pallina; il motore VPX la
## distrugge e la ricrea (DestroyBall/CreateBall come VPX): lo fa TavoloVPX._esci_ritorno.
func _esci_ritorno(b: Pallina, r: Dictionary) -> void:
	var dest: Dictionary = _buche.get(str(r.get("a", "")), {})
	if dest.is_empty():
		_scarica(b)                     # dati incompleti: la pallina non si perde nel nulla
		return
	b.riappari(Vector2(dest["pos"]), _vel_ritorno(r))
	b.ignora_buche = 0.8
	_segnala("buca", str(dest["id"]), Vector2(dest["pos"]))
	# R11A: il corpo del timer che fa riapparire la pallina chiede anche altre palline (`AddMultiball n`): le regole le
	# mettono in gioco con il loro multiball (RegoleBase.avvia_multiball, la stessa cosa di R10B)
	if int(r.get("multiball", 0)) > 0:
		palline_multiball_attese += int(r["multiball"])

## Passaggio sotterraneo: la pallina sparisce, viaggia sotto il piano lungo un percorso (a velocità costante,
## così la grafica e le luci possono seguirla) e riappare dall'uscita con direzione e velocità coerenti.
func _entra_passaggio(b: Pallina, p: Dictionary, buca: String) -> void:
	b.nascondi(b.global_position)
	var lung := 0.0
	var perc: PackedVector2Array = p["percorso"]
	for i in range(1, perc.size()):
		lung += perc[i].distance_to(perc[i - 1])
	in_passaggio[b] = [p["id"], 0.0, lung / float(p["vel_interna"])]
	_segnala("passaggio_entrata", buca, b.global_position)

## Posizione della pallina lungo il percorso sotterraneo (0..1) per la grafica.
func posizione_sotterranea(b: Pallina) -> Vector2:
	if not in_passaggio.has(b):
		return b.global_position
	var v: Array = in_passaggio[b]
	var perc: PackedVector2Array = passaggi[v[0]]["percorso"]
	var t: float = clampf(v[1] / v[2], 0.0, 1.0)
	var tot := 0.0
	for i in range(1, perc.size()):
		tot += perc[i].distance_to(perc[i - 1])
	var s := t * tot
	for i in range(1, perc.size()):
		var l := perc[i].distance_to(perc[i - 1])
		if s <= l:
			return perc[i - 1].lerp(perc[i], s / maxf(l, 0.001))
		s -= l
	return perc[perc.size() - 1]

# ================================================================ rampe solide (21/11/2026, regole VPE)
## Dove la rampa è più bassa di LIBERO_SOTTO_RAMPA mm sopra un piano, la pallina che corre su quel piano non può
## passarci sotto: lì la rampa è un SOLIDO (come in Visual Pinball / VPE), con due pareti larghe come la rampa disegnata
## (MEZZA_RAMPA = 19 mm, vista_3d.gd) e una chiusura dove la rampa diventa abbastanza alta. Restano aperti solo l'imbocco
## (con un invito svasato, come le lamiere all'ingresso delle rampe vere) e l'uscita a terra.
## Prima (fino al 21/11) le rampe non avevano nessuna collisione sul piano: una pallina che le colpiva di lato le
const LIBERO_SOTTO_RAMPA := 32.0     # pallina 27 mm + spessore del fondo della rampa e margine
const MEZZA_RAMPA := 19.0
const INVITO_RAMPA := 25.0           # mezza larghezza all'imbocco (si stringe a MEZZA_RAMPA in INVITO_LUNGO mm)
const INVITO_LUNGO := 30.0

func _crea_solido_rampa(bin: Binario, info: Dictionary) -> void:
	# v0.17.1: "solida" della rampa (editor) vale più dell'impostazione di tutto il tavolo
	if bool(info.get("senza_solido", false)) or not bool(info.get("solida", d.get("rampe_solide", true))):
		return
	var livelli := {}
	for lv in [bin.livello, bin.livello_fine, 0]:
		livelli[lv] = true
	for lv in livelli:
		# v0.31 (Color Domination Pinball, caccia agli incastri 26/11): sul PIANO D'ARRIVO di una rampa che sale da un
		# altro livello niente pareti: l'ultimo tratto che scende sul piano diventava una «scatola» solida aperta da
		# un lato sola, dove la pallina del piano entrava e restava chiusa.
		if lv != 0 and lv == bin.livello_fine and lv != bin.livello:
			continue
		var q := quota_livello(lv)
		var basso := PackedByteArray()
		# v0.34: il tavolo può dire quanto spazio serve sotto una rampa (tavoli da VPX: rampe sottili, basta la pallina)
		var libero := clampf(float(d.get("libero_sotto_rampa", LIBERO_SOTTO_RAMPA)), 27.0, 60.0)
		for i in bin.punti.size():
			var h := bin.altezze[i] - q
			basso.append(1 if h > -1.0 and h < libero else 0)
		var i := 0
		while i < bin.punti.size():
			if basso[i] == 0:
				i += 1
				continue
			var j := i
			while j + 1 < bin.punti.size() and basso[j + 1] == 1:
				j += 1
			if j > i:
				# imbocco a terra (inizio della rampa) e uscita a terra (fine) restano aperti
				var aperto_inizio := i == 0 and absf(bin.altezze[0] - q) < 1.0
				var aperto_fine := j == bin.punti.size() - 1 and absf(bin.altezze[j] - q) < 1.0
				_pareti_rampa(bin, i, j, lv, aperto_inizio, aperto_fine)
			i = j + 1

func _pareti_rampa(bin: Binario, i0: int, i1: int, lv: int, aperto_inizio: bool, aperto_fine: bool) -> void:
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(lv)
	corpo.physics_material_override = _materiali["metallo"]
	corpo.set_meta("rampa_solida", bin.nome)
	_registra_solido(bin.nome, "rampa", corpo, _info_rampe[bin.nome])
	var invito: float = float(_info_rampe[bin.nome].get("invito", INVITO_RAMPA))
	var lati := {1.0: PackedVector2Array(), -1.0: PackedVector2Array()}
	for k in range(i0, i1 + 1):
		var s := bin.lunghezze[k]
		var n := bin.direzione(minf(s, bin.lunghezza - 0.5)).orthogonal()
		var mezza := MEZZA_RAMPA
		if bin.larga():
			mezza = bin.mezza(s)        # nastro alzato: pareti larghe come il nastro disegnato
		elif aperto_inizio and s - bin.lunghezze[i0] < INVITO_LUNGO:
			mezza = lerpf(invito, MEZZA_RAMPA, (s - bin.lunghezze[i0]) / INVITO_LUNGO)
		for lato in [1.0, -1.0]:
			lati[lato].append(bin.punti[k] + n * mezza * lato)
	var linee: Array = [lati[1.0], lati[-1.0]]
	if not aperto_inizio:
		linee.append_array(_chiusura_rampa(lati[1.0][0], lati[-1.0][0], -bin.direzione(bin.lunghezze[i0]), bin.nome))
	if not aperto_fine:
		linee.append_array(_chiusura_rampa(lati[1.0][lati[1.0].size() - 1], lati[-1.0][lati[-1.0].size() - 1], bin.direzione(minf(bin.lunghezze[i1], bin.lunghezza - 0.5)), bin.nome))
	for linea in linee:
		for k in range(linea.size() - 1):
			var seg := SegmentShape2D.new()
			seg.a = linea[k]
			seg.b = linea[k + 1]
			var cs := CollisionShape2D.new()
			cs.shape = seg
			corpo.add_child(cs)
	add_child(corpo)
	pareti_rampe.append([bin.nome, lv, linee])

## Chiusura del tratto solido dove la rampa diventa alta: INCLINATA verso il centro del tavolo, così la pallina che
## scende sotto la parte alta della rampa scivola via invece di fermarsi sopra (caccia agli incastri, 21/11).
## fuori = direzione verso la parte alta della rampa (da dove arriva la pallina che passa sotto).
## Con "chiusura": "fuori" nel disegno della rampa scende invece verso il bordo (quando verso il centro c'è un altro pezzo).
func _chiusura_rampa(a: Vector2, b: Vector2, fuori: Vector2, nome := "") -> Array:
	var cx: float = d["centro_x"]
	var vicino := a if absf(a.x - cx) < absf(b.x - cx) else b
	if str(_info_rampe.get(nome, {}).get("chiusura", "centro")) == "fuori":
		vicino = b if vicino == a else a
	var lontano := b if vicino == a else a
	var punta := lontano + fuori * 30.0
	return [PackedVector2Array([vicino, punta]), PackedVector2Array([lontano, punta])]

func _crea_ingresso_rampa(r: Binario, dall_uscita := false) -> void:
	var dir := r.direzione(0.0)
	var bocca := r.punti[0]
	if dall_uscita:
		dir = -r.direzione(r.lunghezza - 1.0)
		bocca = r.punti[r.punti.size() - 1]
	# bocca della rampa: entra solo la pallina che passa davvero nell'imbocco e sale (non quella che lo sfiora)
	var largo_bocca: float = d["bocca_rampa"]
	if r.larga():
		largo_bocca = maxf(largo_bocca, 2.0 * r.mezza(r.lunghezza if dall_uscita else 0.0) - 6.0)   # nastro: tutta la bocca
	var area := _area(bocca + dir * 4.0, _rett(Vector2(largo_bocca, 10)), dir.angle() + PI / 2.0, r.livello_fine if dall_uscita else r.livello)
	# G6 (a-3): l'imbocco fa parte della collisione della rampa: spegnendo la rampa la pallina non ci sale più
	if not _rami_imbocchi.has(r.nome):
		_rami_imbocchi[r.nome] = []
	_rami_imbocchi[r.nome].append(area)
	area.body_entered.connect(func(b):
		if not _e_pallina(b):
			return
		var lungo: float = b.linear_velocity.dot(dir)
		# "imbocco_min" (Flipper Spazio, 22/11): velocità minima per salire; 0 per gli imbocchi in discesa (uscita della
		# piattaforma), dove anche una pallina lenta deve prendere il filo invece di fermarsi sul bordo
		var minimo := float(_info_rampe[r.nome].get("imbocco_min", 150.0))
		if not b.tenuta and not b.nascosta and lungo > minimo:
			# niente «risucchio» (19/11): la pallina sale da dove è entrata (spostamento laterale conservato, poi le
			# sponde la portano al centro) e con la sola velocità nella direzione della rampa, non con quella totale
			var rel: Vector2 = b.global_position - bocca
			b.catena.clear()
			if dall_uscita:
				b.sali_su(r, -lungo * 0.95, -rel.dot(dir.orthogonal()), r.lunghezza - maxf(rel.dot(dir), 0.0), true)
			else:
				b.sali_su(r, maxf(lungo * 0.95, 80.0), rel.dot(dir.orthogonal()), maxf(rel.dot(dir), 0.0))
			_segnala("rampa_entrata", r.nome, bocca))

## Il sensore è IN QUOTA? (sta sopra una superficie: altezza > 0 mm, o appoggiato a una rampa che parte dal piano).
## Un sensore senza quota resta il sensore di sempre (Area2D): il gioco non cambia.
static func sensore_in_quota(info: Dictionary) -> bool:
	return float(info.get("quota", 0.0)) > 0.0 or str(info.get("rampa", "")) != ""

## Larghezza del volume di un sensore in quota quando il tavolo non la dichiara: 27 mm, il volume predefinito con cui
## l'importazione salva un trigger che appoggia su una superficie (50 unità di quel formato).
const SENSORE_QUOTA_ALTA := 27.0
## Di quanto la pallina deve allontanarsi (mm, in pianta e in altezza) perché il sensore la consideri USCITA: senza
## isteresi una pallina ferma sul bordo faceva entrare e uscire decine di eventi.
const SENSORE_QUOTA_ISTERESI := 6.0

func _crea_sensore(info: Dictionary) -> void:
	# R10D: sensore IN QUOTA (sopra una rampa o un piano rialzato): niente Area2D, il passaggio si guarda a ogni
	# fotogramma con l'altezza della pallina (vedi _sensori_in_quota_passo). Con il motore VPX l'evento arriva dal
	# motore vero, che la quota ce l'ha già: qui non si registra niente (come per gli altri sensori, che l'Area2D non
	# la vedrebbe comunque, la pallina del motore VPX non ha collisioni).
	if sensore_in_quota(info):
		if _palline_senza_collisioni:
			return
		var dim: Vector2 = info["dim"]
		var pos: Vector2 = info["pos"]
		var q0 := float(info.get("quota", 0.0))
		var q1 := q0 + maxf(float(info.get("quota_alta", SENSORE_QUOTA_ALTA)), 1.0)
		var rett := Rect2(pos - dim * 0.5, dim).abs()
		_sensori_quota.append({"id": info["id"], "pos": pos, "quota": q0, "quota1": q1,
			"rett_in": rett.grow(r_pallina), "rett_fuori": rett.grow(r_pallina + SENSORE_QUOTA_ISTERESI)})
		_sensori_quota_dentro[info["id"]] = {}
		return
	var a := _area(info["pos"], _rett(info["dim"]), 0.0, _liv(info))
	# G6-E (03/12): «dir» = il verso che conta (tavoli dell'editor). Un sensore SENZA verso (i trigger importati da VPX,
	# che non hanno verso: l'evento arriva quando la pallina entra, da qualunque parte) conta ogni passaggio. Prima qui
	# `info["dir"]` era obbligatorio e con il (0,1) scritto dall'importazione l'evento arrivava solo in discesa: la
	# pallina che saliva nella corsia di lancio non faceva aprire il passaggio e restava chiusa dentro la corsia.
	var dir: Vector2 = Vector2(info.get("dir", Vector2.ZERO))
	a.body_entered.connect(func(b):
		if _e_pallina(b) and not b.sul_binario() and not b.nascosta and (dir == Vector2.ZERO or b.linear_velocity.dot(dir) > 0.0):
			_segnala("sensore", info["id"], info["pos"]))

## Altezza (mm sopra il piano del tavolo) della pallina: è la grandezza con cui si confronta la «quota» di un pezzo.
## È il FONDO della pallina, cioè la superficie su cui poggia: sulla rampa è l'altezza del binario nel punto in cui la
## pallina si trova (Binario.altezza, la stessa che usa per salire e scendere); sul piano è la quota del suo livello più
## l'eventuale caduta da un'uscita sospesa. Stesso metro in tutti e due i casi: millimetri sopra il piano principale.
func altezza_pallina(b: Pallina) -> float:
	return b.altezza

## Altezza (mm) del CENTRO della pallina: il fondo più il raggio. È il riferimento con cui si confrontano i volumi dei
## sensori in quota (il volume di un trigger parte dalla superficie e si misura sul centro della pallina), quindi il
## confronto è fra grandezze dello stesso tipo e non dipende da come è fatta la pallina.
func altezza_centro_pallina(b: Pallina) -> float:
	return b.altezza + r_pallina

## Sensori in quota: per ogni pallina, dentro la forma del sensore (rettangolo allargato del raggio, come fa l'Area2D
## degli altri sensori) E con l'altezza del CENTRO della pallina nel volume [quota, quota + quota_alta] (la quota è la
## superficie sotto il centro del sensore, quota_alta l'altezza del volume: stesso riferimento del centro della pallina,
## come il volume di un trigger). Un evento solo all'INGRESSO: la pallina che esce (con l'isteresi) azzera lo stato e può
## contare di nuovo al passaggio dopo. La pallina che passa SOTTO la rampa, sul piano, ha il centro a 13,5 mm e non fa
## scattare un sensore la cui quota è più alta.
func _sensori_in_quota_passo() -> void:
	for sq in _sensori_quota:
		var id: String = sq["id"]
		var dentro: Dictionary = _sensori_quota_dentro[id]
		for b in dentro.keys():                   # palline sparite (buca, scarico): non contano più
			if not is_instance_valid(b):
				dentro.erase(b)
		var q0: float = sq["quota"]
		var q1: float = sq["quota1"]
		var rett_in: Rect2 = sq["rett_in"]
		var rett_fuori: Rect2 = sq["rett_fuori"]
		for b in palline:
			if not is_instance_valid(b):
				continue
			var c := b.global_position
			var h := altezza_centro_pallina(b)
			if dentro.has(b):
				if b.nascosta or not rett_fuori.has_point(c) or h < q0 - SENSORE_QUOTA_ISTERESI or h > q1 + SENSORE_QUOTA_ISTERESI:
					dentro.erase(b)
				continue
			if b.nascosta:
				continue
			if rett_in.has_point(c) and h >= q0 and h <= q1:
				dentro[b] = true
				_segnala("sensore", id, sq["pos"])

## Kicker di recupero nella corsia esterna: di base rimanda su la pallina; con "passaggio" la pallina passa sotto il
## piano lungo quel percorso (Flipper Spazio: kicker destro → di nuovo nella corsia di lancio). Si spegne dopo l'uso.
func _crea_kickback(info: Dictionary) -> void:
	var id: String = info.get("id", "kickback")
	kickback_accesi[id] = true
	var a := _area(info["pos"], _rett(info["dim"]))
	a.body_entered.connect(func(b):
		if _e_pallina(b) and kickback_accesi[id] and not tilt and not b.nascosta and b.linear_velocity.y > 0.0:
			kickback_accesi[id] = false
			if info.has("passaggio"):
				_entra_passaggio(b, passaggi[info["passaggio"]], id)
			else:
				b.metti(b.global_position, Vector2(0, -Parametri.f("kickback", 1500.0)))
			_segnala("kickback", id, info["pos"]))

## Accende i kicker di recupero ("" = tutti).
func accendi_kickback(id := "") -> void:
	for k in kickback_accesi:
		if id == "" or k == id:
			kickback_accesi[k] = true

## Elastico: paletto di gomma che restituisce molta energia (non spinge come un bumper). Segnala il colpo.
func _crea_elastico(info: Dictionary) -> void:
	var c: Vector2 = info["pos"]
	var r: float = info["raggio"]
	_statico(c, _cerchio(r), _materiali["elastico"], 0.0, _liv(info))
	_ultimo_elastico[info["id"]] = -9.0
	var area := _area(c, _cerchio(r + r_pallina + 2.0), 0.0, _liv(info))
	area.body_entered.connect(func(b):
		if _e_pallina(b) and not b.sul_binario() and t_gioco - _ultimo_elastico[info["id"]] > 0.15:
			_ultimo_elastico[info["id"]] = t_gioco
			_segnala("elastico", info["id"], c))

## TORRETTA spara-vernice (v0.31, Color Domination Pinball, generica): l'UNICA collisione è il piede tondo (raggio);
## canna e vernice sono solo disegno e non cambiano mai la fisica, neanche quando la canna ruota (brief §8).
## Il piede respinge con «forza» (0 = paletto passivo) ed emette l'evento "torretta" (le regole la catturano).
var _ultima_torretta := {}

func _crea_torretta(info: Dictionary) -> void:
	var c: Vector2 = info["pos"]
	var r := float(info.get("raggio", 13.0))
	_statico(c, _cerchio(r), _materiali["metallo"], 0.0, _liv(info))
	_ultima_torretta[info["id"]] = -9.0
	var area := _area(c, _cerchio(r + r_pallina + 2.0), 0.0, _liv(info))
	area.body_entered.connect(func(b):
		if _e_pallina(b) and not tilt and not b.sul_binario() and t_gioco - _ultima_torretta[info["id"]] > 0.2:
			_ultima_torretta[info["id"]] = t_gioco
			var forza := float(info.get("forza", 420.0))
			if forza > 0.0:
				b.respingi((b.global_position - c).normalized(), forza)
			_segnala("torretta", info["id"], c))

## Sensore ovale del territorio (v0.31): segnala "territorio" quando la pallina del suo livello ci entra (al massimo
## una volta ogni 0,6 s). Area2D senza corpo: la pallina non si accorge di niente.
var _ultimo_territorio := {}

func _crea_sensore_territorio(te: Dictionary) -> void:
	var dim: Vector2 = te.get("dim", Vector2(130, 90))
	var forma := ConvexPolygonShape2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * dim.x * 0.5, sin(a) * dim.y * 0.5))
	forma.points = pts
	_ultimo_territorio[te["id"]] = -9.0
	var area := _area(te["pos"], forma, float(te.get("angolo", 0.0)), _liv(te))
	area.body_entered.connect(func(b):
		if _e_pallina(b) and not tilt and not b.sul_binario() and not b.nascosta and t_gioco - _ultimo_territorio[te["id"]] > 0.6:
			_ultimo_territorio[te["id"]] = t_gioco
			_segnala("territorio", te["id"], b.global_position))

## Angolo della canna di una torretta o di un cannone all'istante t (va e viene tra angolo_a e angolo_b).
static func angolo_oscillante(info: Dictionary, t: float) -> float:
	var a := float(info.get("angolo_a", -2.4))
	var b := float(info.get("angolo_b", -0.7))
	var per := maxf(0.5, float(info.get("periodo", 5.0)))
	return lerpf(a, b, 0.5 - 0.5 * cos(TAU * t / per))

## CANNONE spara-pallina (v0.31): buca di tipo «cannone». Trattiene la pallina, la canna ruota tra angolo_a e
## angolo_b; il tasto di LANCIO la spara nella direzione puntata (o parte da sola dopo «tempo» secondi).
## La pallina tenuta è ferma nella buca: nessuna collisione cambia mentre la canna gira.
func cannone_carico() -> bool:
	for b: Pallina in _tenute.keys():
		if is_instance_valid(b) and str(_tenute[b][1].get("tipo", "")) == "cannone":
			return true
	return false

func angolo_cannone(id: String) -> float:
	var info: Dictionary = _buche.get(id, {})
	return angolo_oscillante(info, t_gioco)

func spara_cannoni() -> bool:
	var fatto := false
	for b: Pallina in _tenute.keys():
		if is_instance_valid(b) and str(_tenute[b][1].get("tipo", "")) == "cannone":
			_tenute[b][0] = 0.0
			fatto = true
	return fatto

func _crea_paletta(info: Dictionary) -> AnimatableBody2D:
	var verso: float = info["verso"]
	var lung: float = info["lunghezza"]
	var p := AnimatableBody2D.new()
	p.collision_layer = Pallina.bit(_liv(info))
	p.sync_to_physics = true
	p.position = info["perno"]
	p.rotation = rot_paletta(info, 0.0)
	p.set_meta("frazione", 0.0)
	if _mat_paletta == null:
		_mat_paletta = _materiale(fis("paletta_rimbalzo", 0.15), fis("paletta_attrito", 0.6))
		_mat_paletta_ferma = _materiale(fis("paletta_rimbalzo_ferma", 0.0), fis("paletta_attrito", 0.6))
	p.physics_material_override = _mat_paletta
	var L := lung * verso
	var sp := float(info.get("spessore", 12.0))
	var cs := CollisionPolygon2D.new()
	cs.polygon = PackedVector2Array([Vector2(0, -sp), Vector2(L, -sp * 0.5), Vector2(L, sp * 0.5), Vector2(0, sp)])
	p.add_child(cs)
	var cs2 := CollisionShape2D.new()
	cs2.shape = _cerchio(sp)
	p.add_child(cs2)
	var cs3 := CollisionShape2D.new()
	cs3.shape = _cerchio(sp * 0.5)
	cs3.position = Vector2(L, 0)
	p.add_child(cs3)
	p.set_meta("info", info)
	add_child(p)
	return p

# ================================================================ palline
func aggiungi_palline(n: int, automatico: bool) -> void:
	for k in n:
		_coda.append(automatico)

func _nuova_pallina(pos: Vector2) -> Pallina:
	var b := Pallina.new()
	b.mass = 1.0
	b.physics_material_override = _materiale(Parametri.f("rimbalzo_pallina", 0.25), Parametri.f("attrito_pallina", 0.12))
	var cs := CollisionShape2D.new()
	cs.shape = _cerchio(r_pallina)
	b.add_child(cs)
	b.position = pos
	b.imposta_livello(0)
	add_child(b)
	b.add_collision_exception_with(_cancello)
	b.set_meta("eccezione", true)
	b.body_entered.connect(func(c):
		_contatti += 1
		if c.has_meta("mobile"):
			_contatto_mobile(b, c)
		elif c.has_meta("bersaglio"):
			_colpo_bersaglio(b, c)
		elif c.has_meta("lama"):
			_colpo_lama(c))
	b.binario_finito.connect(_su_binario_finito)
	b.innesto_passato.connect(_su_innesto)
	palline.append(b)
	pallina_creata.emit(b)
	return b

## Pallina di debug o di test in un punto qualsiasi.
func genera_pallina(pos: Vector2, vel: Vector2) -> Pallina:
	var b := _nuova_pallina(pos)
	b.metti(pos, vel)
	b.dal_lancio = 5.0
	if pos.x < _corsia_x:
		b.remove_collision_exception_with(_cancello)
		b.set_meta("eccezione", false)
	return b

## Prove (R6, 04/12/2026): quota del CENTRO della pallina in mm sopra il piano di gioco, e velocità in mm/s.
## R13B (09/12/2026): qui si restituiva sempre 0 (con la scusa che «il motore dell'editor i muri li fa solidi a ogni
## altezza»), così ogni prova col motore dell'editor misurava quota 0 anche con la pallina in cima a una rampa: il valore
## c'era già, in millimetri, in `Pallina.altezza` (la quota del FONDO della pallina: altezza del binario mentre percorre
## una rampa, quota del livello su un piano rialzato, altezza della caduta da un'uscita sospesa — le stesse grandezze con
## cui i sensori in quota decidono se la pallina passa). Il centro sta un raggio più su: stessa formula di
## altezza_centro_pallina, che è il riferimento dei volumi dei sensori. Nessuna fisica cambiata: è solo una lettura.
## (La mappa delle altezze del disegno — «quota_mappa» — serve a nascondere la pallina dietro i pezzi, non a muoverla: sul
## piano la quota del motore dell'editor è 0 per definizione, perché un muro ferma la pallina a ogni altezza.)
func quota_pallina(b: Pallina) -> float:
	return altezza_centro_pallina(b)

func velocita_pallina(b: Pallina) -> Vector2:
	return b.linear_velocity

## Prove (R6): mette una pallina già creata alla quota voluta (mm sopra il piano), come se fosse lì dall'inizio
## (col motore dell'editor non c'è niente da fare: la quota non esiste).
func imposta_quota_pallina(_b: Pallina, _quota_mm: float) -> void:
	pass

func _su_binario_finito(b: Pallina, bin: Binario, completato: bool) -> void:
	if completato:
		# binari concatenati: in fondo la pallina passa sul binario seguente (scelto dal deviatore, se c'è).
		# 22/11: la prima rampa si conta solo quando la pallina finisce tutto il percorso (dal tetto del Castello
		# può ancora tornare indietro, ora che non c'è più la spinta finta in cima)
		var dopo := prossimo_binario(bin.nome)
		if dopo != "":
			b.catena.append(bin.nome)
			# 22/11: con la stessa velocità, senza più il minimo di 260 mm/s (era una spinta finta in cima)
			b.sali_su(rampe[dopo], b.vel_uscita_binario)
			return
		# v0.34: nei tavoli importati da VPX una rampa sola è fatta di più pezzi collegati: lì il giro conta UNA rampa
		# (l'ultimo pezzo), altrimenti «fai 2 rampe» si completava con un giro solo
		if not bool(d.get("rampe_catena_una", false)):
			for n in b.catena:
				_segnala("rampa", n, rampe[n].punti[rampe[n].punti.size() - 1])
		b.catena.clear()
		# 22/11: il punto vero in cui la pallina lascia la rampa (anche se l'ha percorsa al contrario)
		_segnala("rampa", bin.nome, b._teletrasporto[0] if b.in_spostamento() else bin.punti[bin.punti.size() - 1])
		# rampa che finisce dentro una buca (es. Giro del Vulcano → Bocca del Cratere): la buca la prende subito
		var dentro: String = _info_rampe[bin.nome].get("finisce_in", "")
		for info in d["buche"]:
			if info["id"] == dentro and info["tipo"] == "prigione":
				_entra_prigione(b, info)
				if not b.tenuta:
					# prigione piena: la pallina esce dalla porta della prigione
					b.metti(info["uscita"], Vector2(info["uscita_dir"]).normalized() * float(info["uscita_vel"]))
			if info["id"] == dentro and info["tipo"] == "tiene":
				b.metti(info["pos"], Vector2.ZERO)
				b.tieni(info["pos"])
				_tenute[b] = [info["tempo"], info]
				_segnala("buca", info["id"], info["pos"])
	else:
		b.catena.clear()
		_segnala("rampa_fallita", bin.nome, b._teletrasporto[0] if b.in_spostamento() else bin.punti[0])

## v0.30: la pallina passa su un incrocio comunicante. Deviatore «aperto» = cambia strada. «alterna»: una pallina
## per strada; «sempre» / «mai»: fisso; «comandato»: lo aprono e chiudono le missioni (imposta_deviatore).
func _su_innesto(b: Pallina, bin: Binario, k: int) -> void:
	var inn: Dictionary = bin.innesti[k]
	var id := str(inn["id"])
	var cambia := bool(deviatori.get(id, false))
	match str(inn.get("devia", "alterna")):
		"sempre":
			cambia = true
		"mai":
			cambia = false
		"alterna":
			imposta_deviatore(id, not cambia)
	if cambia and rampe.has(inn["verso"]):
		b.cambia_binario(rampe[inn["verso"]], float(inn["s_dest"]))
		_segnala("incrocio", id, bin.posizione(float(inn["s"])))

## Binario che segue `nome` (deviatore o "prosegue_in"); "" se la pallina scende sul piano.
## Pinball Editor 2D v0.9.2: un deviatore con "alterna" cambia strada dopo ogni pallina (una a destra, una a sinistra).
func prossimo_binario(nome: String) -> String:
	for dv in d.get("deviatori", []):
		if dv["rampa"] == nome:
			var verso: String = dv["aperto_verso"] if deviatori[dv["id"]] else dv["chiuso_verso"]
			if bool(dv.get("alterna", false)):
				imposta_deviatore(dv["id"], not deviatori[dv["id"]])
			return verso
	return _info_rampe[nome].get("prosegue_in", "")

func imposta_deviatore(id: String, aperto: bool) -> void:
	if deviatori.get(id, not aperto) != aperto:
		deviatori[id] = aperto
		_segnala("deviatore", id, Vector2.ZERO)

# ================================================================ porte mobili
## Porta: un muro che si apre (sparisce) e si chiude (ricompare appena nessuna pallina ci sta sopra).
func _crea_porta(info: Dictionary) -> void:
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(_liv(info))
	corpo.physics_material_override = _materiali[info.get("tipo", "metallo")]
	var linea: PackedVector2Array = info["punti"]
	for i in range(linea.size() - 1):
		var seg := SegmentShape2D.new()
		seg.a = linea[i]
		seg.b = linea[i + 1]
		var cs := CollisionShape2D.new()
		cs.shape = seg
		cs.disabled = bool(info.get("aperta", false))
		corpo.add_child(cs)
	add_child(corpo)
	_porte[info["id"]] = corpo
	_info_porte[info["id"]] = info
	porte_aperte[info["id"]] = bool(info.get("aperta", false))
	# G6 (a-3): anche le porte rispondono a imposta_solido(id, …) (acceso = chiusa). Lo stato iniziale è «aperta».
	_registra_solido(str(info["id"]), "porta", corpo, {"punti": linea, "livello": _liv(info),
		"solido_iniziale": not bool(info.get("aperta", false))})
	# G6-F: una porta è «automatica» se si apre da sola O se si richiude con un sensore (chiude_con): la seconda serve
	# anche alle porte che si aprono solo con le missioni.
	if str(info.get("apre_con", "missioni")) != "missioni" or not _chiude_con(info).is_empty():
		_porte_auto[info["id"]] = info

## G6-F: i sensori che RICHIUDONO una porta, dalla riga «chiude_con» del tavolo (uno o più; accetta anche un nome solo).
static func _chiude_con(info: Dictionary) -> Array:
	var v = info.get("chiude_con", [])
	if v is String:
		return [v] if v != "" else []
	var out: Array = []
	if v is Array or v is PackedStringArray:
		for x in v:
			if str(x) != "":
				out.append(str(x))
	return out

## Apre (aperta = true) o chiude una porta passando dalla stessa strada di `imposta_solido`, così il motore in uso riceve
## il comando (Godot: le forme della porta; motore VPX: la collisione del suo mondo). Aprire è immediato, come
## «Muro.Collidable = 0» dello script di VPX (la pallina che arriva non deve trovare il muro); chiudere passa da
## `imposta_solido` e quindi aspetta che nessuna pallina sia sulla linea (mai chiudere addosso a una pallina).
func _porta_stato(id: String, aperta: bool) -> void:
	if not solidi.has(id) or bool(porte_aperte.get(id, false)) == aperta:
		return
	if aperta:
		solidi[id] = false
		_solidi_vogliono.erase(id)
		_applica_solido(id, false)
		apri_porta(id, true)
	else:
		imposta_solido(id, true)

# ---------------------------------------------------------------- v0.32 BARRA MOBILE / PORTA AUTOMATICA
## cerniera e si apre SOLO quando lo decide il progettista ("apre_con"):
##   "missioni" = solo con le azioni delle missioni (come prima) · "lancio" = quando parte la pallina dalla molla
##   "pallina"  = quando una pallina arriva dal lato scelto ("lato_pallina": sinistra / destra / tutti, rispetto al
##                verso inizio→fine della barra): è un passaggio che si apre da un lato solo
##   "colpo"    = quando la pallina colpisce il pezzo "pezzo" (nome) · e resta aperta "tempo_aperta" secondi.
## Si richiude da sola quando il tempo è finito (chiude_con: oppure quando la pallina passa sul sensore di chiusura).
## G6-F: apertura e chiusura passano da `_porta_stato` (e quindi da `imposta_solido`), così valgono in TUTTI i motori:
## prima l'apertura toccava solo le forme di Godot e col motore VPX la porta restava chiusa davvero.
var _porte_auto := {}                # id -> info delle porte che si aprono da sole
var porte_fino := {}                 # id -> istante (t_gioco) in cui si richiude

func _apri_per(id: String, secondi: float) -> void:
	porte_fino[id] = maxf(float(porte_fino.get(id, 0.0)), t_gioco + secondi)
	if not porte_aperte[id]:
		_porta_stato(id, true)

func _porte_su_evento(tipo: String, id: String) -> void:
	if id == "":
		return
	for pid in _porte_auto:
		var info: Dictionary = _porte_auto[pid]
		# G6-F: il sensore di chiusura (chiude_con) richiude la porta, come il «Muro.Collidable = 1» dello script
		if _chiude_con(info).has(id):
			porte_fino.erase(pid)
			_porta_stato(pid, false)
			continue
		match str(info.get("apre_con", "")):
			"lancio":
				if tipo == "lancio":
					_apri_per(pid, float(info.get("tempo_aperta", 2.5)))
			"colpo":
				if id == str(info.get("pezzo", "")):
					_apri_per(pid, float(info.get("tempo_aperta", 5.0)))

## Ogni passo: apre per la pallina che arriva dal lato giusto; richiude quando il tempo è finito (o quando passa sul
## sensore di chiusura, vedi `_porte_su_evento`).
func _porte_passo() -> void:
	for pid in _porte_auto:
		var info: Dictionary = _porte_auto[pid]
		if str(info.get("apre_con", "")) == "pallina":
			var a: Vector2 = info["punti"][0]
			var b: Vector2 = info["punti"][info["punti"].size() - 1]
			var sx := (b - a).normalized().orthogonal()       # «sinistra» guardando da inizio a fine
			var lato := str(info.get("lato_pallina", "tutti"))
			for pa in palline:
				if not is_instance_valid(pa) or pa.sul_binario() or pa.nascosta or pa.livello != _liv(info):
					continue
				var q: Vector2 = pa.global_position
				var c := Geometry2D.get_closest_point_to_segment(q, a, b)
				if c.distance_to(q) > r_pallina + 30.0:
					continue
				var da_sx := (q - c).dot(sx) > 0.0
				var verso_barra := pa.linear_velocity.dot(c - q) > 0.0
				if (lato == "tutti" or (lato == "sinistra") == da_sx) and verso_barra:
					_apri_per(pid, float(info.get("tempo_aperta", 0.8)))
		if porte_aperte[pid] and t_gioco > float(porte_fino.get(pid, 0.0)) and porte_fino.has(pid):
			porte_fino.erase(pid)
			_porta_stato(str(pid), false)

## DEVIATORE SUL PIANO («lama», Pinball Editor 2D v0.15, 24/11): lamina di metallo che ruota sul suo perno tra due
## posizioni (angolo_a, angolo_b) e manda la pallina da una parte o dall'altra. "cambia" = "colpo" (cambia lato ogni
## volta che la pallina la tocca, come il flip-flop dei flipper veri) oppure "missioni" (solo con l'azione delle
## regole). Non si sposta mai addosso a una pallina: aspetta che la zona sia libera (come le porte).
var _lame := {}                      # id -> StaticBody2D
var _lame_occupate := {}             # id -> cambio già in attesa

func _crea_lama(info: Dictionary) -> void:
	var corpo := StaticBody2D.new()
	corpo.collision_layer = Pallina.bit(_liv(info))
	corpo.physics_material_override = _materiali["metallo"]
	corpo.position = info["perno"]
	_lamina(corpo, Vector2.ZERO, Vector2(float(info.get("lunghezza", 60.0)), 0.0), 2.0)
	corpo.set_meta("lama", info["id"])
	corpo.set_meta("info", info)
	lame_in_b[info["id"]] = str(info.get("posizione", "a")) == "b"
	corpo.rotation = float(info.get("angolo_b" if lame_in_b[info["id"]] else "angolo_a", 0.0))
	add_child(corpo)
	_lame[info["id"]] = corpo

func _colpo_lama(corpo: Node) -> void:
	var info: Dictionary = corpo.get_meta("info")
	_segnala("lama", info["id"], info["perno"])
	if str(info.get("cambia", "colpo")) == "colpo":
		muovi_lama(info["id"], "alterna")

## verso: "a", "b" oppure "alterna".
func muovi_lama(id: String, verso: String) -> void:
	if not _lame.has(id) or _lame_occupate.has(id):
		return
	var in_b: bool = not lame_in_b[id] if verso == "alterna" else verso == "b"
	if in_b == lame_in_b[id]:
		return
	_lame_occupate[id] = true
	var corpo: StaticBody2D = _lame[id]
	var info: Dictionary = corpo.get_meta("info")
	# zona spazzata dalla lama: le due posizioni e la corda tra le punte
	var pa: Vector2 = Vector2(info["perno"]) + Vector2(float(info.get("lunghezza", 60.0)), 0).rotated(float(info.get("angolo_a", 0.0)))
	var pb: Vector2 = Vector2(info["perno"]) + Vector2(float(info.get("lunghezza", 60.0)), 0).rotated(float(info.get("angolo_b", 0.0)))
	var giro := PackedVector2Array([pa, info["perno"], pb, pa])
	# la pallina che l'ha appena toccata si allontana; se resta lì vicino si aspetta (max 2 s)
	for i in 480:
		await get_tree().physics_frame
		if i > 24 and not _pallina_vicino_a(giro, r_pallina + 4.0, _liv(info)):
			break
	lame_in_b[id] = in_b
	corpo.rotation = float(info.get("angolo_b" if in_b else "angolo_a", 0.0))
	_lame_occupate.erase(id)
	_segnala("lama_mossa", id, info["perno"])

func apri_porta(id: String, aperta: bool) -> void:
	if porte_aperte[id] == aperta:
		return
	porte_aperte[id] = aperta
	_segnala("porta", id, _info_porte[id]["punti"][0])
	if not aperta:
		# chiude solo quando nessuna pallina è sulla linea della porta (mai una pallina dentro un muro)
		for i in 480:
			if not _pallina_vicino_a(_info_porte[id]["punti"], r_pallina + 3.0, _liv(_info_porte[id])):
				break
			await get_tree().physics_frame
		if porte_aperte[id]:
			return
	for cs in _porte[id].get_children():
		cs.set_deferred("disabled", aperta)

func _pallina_vicino_a(linea: PackedVector2Array, dist: float, liv: int) -> bool:
	for b in palline:
		if not is_instance_valid(b) or b.sul_binario() or b.nascosta or b.livello != liv:
			continue
		for i in range(linea.size() - 1):
			if Geometry2D.get_closest_point_to_segment(b.global_position, linea[i], linea[i + 1]).distance_to(b.global_position) < dist:
				return true
	return false

# ================================================================ G6 (a-3): solidità comandabile durante la partita
## Registra tutti i pezzi con collisione comandabile leggendoli dal tavolo (prima che i corpi di Godot esistano, e anche
## quando non si creano: motore VPX). I muri che la pallina attraversa per altezza (`passa_pallina`) NON si registrano:
## non hanno collisione da accendere.
func _registra_solidi_dal_tavolo() -> void:
	for m in d.get("muri", []):
		if m is Dictionary and not bool(m.get("passa_pallina", false)):
			_registra_solido(str(m.get("id", "")), "muro", null, m)
	for r in d.get("rampe", []):
		if r is Dictionary:
			_registra_solido(str(r.get("id", "")), "rampa", null, r)
	for po in d.get("porte", []):
		if po is Dictionary:
			_registra_solido(str(po.get("id", "")), "porta", null, {"punti": po.get("punti", PackedVector2Array()),
				"solido_iniziale": not bool(po.get("aperta", false)), "livello": int(po.get("livello", 0))})

## Registra un pezzo la cui collisione si può accendere/spegnere (muro, rampa, porta). `info` = il dizionario del pezzo:
## `solido_iniziale` (assente = acceso, così i tavoli già salvati non cambiano).
func _registra_solido(id: String, tipo: String, nodo: Node, info: Dictionary) -> void:
	if id == "":
		return
	if not _solidi_parti.has(id):
		_solidi_parti[id] = []
	if nodo != null:
		_solidi_parti[id].append(nodo)
	var punti := PackedVector2Array()
	if info.get("punti") is PackedVector2Array:
		punti = info["punti"]
	elif info.get("controllo") is PackedVector2Array:
		punti = info["controllo"]
	_solidi_geo[id] = {"tipo": tipo, "punti": punti, "livello": int(info.get("livello", 0))}
	var iniziale := bool(info.get("solido_iniziale", true))
	solidi[id] = iniziale
	if not iniziale:
		_solidi_spenti[id] = true

## Spegne subito i pezzi che all'avvio devono stare spenti (chiamata alla fine di _ready, prima che esistano palline).
func _applica_solidi_spenti() -> void:
	for id in _solidi_spenti:
		solidi[id] = false
		_applica_solido(id, false)
	_solidi_spenti.clear()

## Accende (true) o spegne (false) la collisione di un pezzo, come «PEZZO.Collidable = 1/0» dello script.
## per_ms > 0: il pezzo torna com'era dopo quel tempo (contato sul tempo del gioco).
## Restituisce false se l'id non è un pezzo con collisione comandabile.
## REGOLA: mai addosso a una pallina — se una pallina è sul pezzo il cambio resta in attesa e lo fa `_solidi_passo`.
func imposta_solido(id: String, acceso: bool, per_ms := 0) -> bool:
	if not solidi.has(id):
		return false
	if per_ms > 0:
		_solidi_ritorno[id] = [t_gioco + float(per_ms) / 1000.0, not acceso]
	_solidi_vogliono[id] = acceso
	_prova_solido(id)
	return true

## Stato vero della collisione del pezzo (false = attraversabile, o id sconosciuto).
func solido_acceso(id: String) -> bool:
	return bool(solidi.get(id, false))

## Ci sono cambi di collisione in attesa per colpa di una pallina addosso? (prove e pannello di debug)
func solidi_in_attesa() -> Array:
	return _solidi_vogliono.keys()

func _prova_solido(id: String) -> void:
	if not _solidi_vogliono.has(id):
		return
	var acceso := bool(_solidi_vogliono[id])
	if bool(solidi.get(id, not acceso)) == acceso:
		_solidi_vogliono.erase(id)
		return
	if _pallina_addosso(id):
		return                     # aspetta: mai cambiare la collisione sotto una pallina
	_solidi_vogliono.erase(id)
	solidi[id] = acceso
	_applica_solido(id, acceso)
	if str(_solidi_geo.get(id, {}).get("tipo", "")) == "porta":
		apri_porta(id, not acceso)  # le porte hanno la loro strada (aspetta da sola e il disegno mostra il varco)

## Accende/spegne le forme SENZA muovere il corpo (il pezzo resta dov'è: cambia solo se la pallina lo attraversa).
## Nel motore VPX questa funzione è sovrascritta: la collisione vera la tiene il motore, non Godot.
func _applica_solido(id: String, acceso: bool) -> void:
	if str(_solidi_geo.get(id, {}).get("tipo", "")) == "porta":
		return                     # le porte: le gestisce apri_porta (attende e aggiorna il disegno)
	for n in _solidi_parti.get(id, []):
		if not is_instance_valid(n):
			continue
		for c in n.get_children():
			if c is CollisionShape2D or c is CollisionPolygon2D:
				c.set_deferred("disabled", not acceso)
	# una rampa spenta non prende più la pallina: si spengono anche i suoi imbocchi (in VPX è la collisione che manca)
	for area in _rami_imbocchi.get(id, []):
		if is_instance_valid(area):
			area.set_deferred("monitoring", acceso)

## Ogni passo: cambi in attesa che ora si possono fare, e ritorni a tempo scaduti.
func _solidi_passo() -> void:
	if _solidi_ritorno.is_empty() and _solidi_vogliono.is_empty():
		return
	for id in _solidi_ritorno.keys():
		if t_gioco >= float(_solidi_ritorno[id][0]):
			var v := bool(_solidi_ritorno[id][1])
			_solidi_ritorno.erase(id)
			imposta_solido(str(id), v)
	for id in _solidi_vogliono.keys():
		_prova_solido(str(id))

## C'è una pallina addosso al pezzo? Per un muro/porta: vicino alla sua linea. Per una rampa: una pallina sul suo
## binario (o sul binario che la precede), perché sono le sue sponde che si spengono.
func _pallina_addosso(id: String) -> bool:
	var g: Dictionary = _solidi_geo.get(id, {})
	if str(g.get("tipo", "")) == "rampa":
		for b in palline:
			if not is_instance_valid(b) or b.nascosta or b.binario == null:
				continue
			if b.binario.nome == id or (b.binario.precedente != null and b.binario.precedente.nome == id):
				return true
		return false
	var punti: PackedVector2Array = g.get("punti", PackedVector2Array())
	if punti.size() < 2:
		return false
	return _pallina_vicino_a(punti, r_pallina + 3.0, int(g.get("livello", 0)))

# ================================================================ spinner
## Spinner: lamina che gira quando la pallina passa; più veloce passa, più giri (e punti).
func _crea_spinner(info: Dictionary) -> void:
	var id: String = info["id"]
	spinner_giri[id] = 0
	spinner_vel[id] = 0.0
	spinner_verso[id] = 1.0
	if info.has("rampa"):
		# _spinner_su_rampa, quando una pallina che percorre la rampa passa il punto dello spinner (in salita o in discesa)
		_spinner_rampa[id] = rampe[info["rampa"]].s_vicino(info["pos"])
		return
	var dir := Vector2(0, -1).rotated(float(info.get("angolo", 0.0)))
	var a := _area(info["pos"], _rett(Vector2(info["larghezza"], 8)), float(info.get("angolo", 0.0)), _liv(info))
	a.body_entered.connect(func(b):
		if not _e_pallina(b) or b.sul_binario() or b.nascosta:
			return
		var vd: float = b.linear_velocity.dot(dir)
		var v := absf(vd)
		if v < 60.0:
			return
		spinner_verso[id] = signf(vd)
		# come uno spinner vero: al massimo ~12 giri al secondo, poi rallenta e si ferma in 2-3 secondi
		spinner_giri[id] = clampi(int(v / 140.0), 1, 16)
		spinner_vel[id] = minf(v / 90.0, 12.0)
		_segnala("spinner", id, info["pos"]))

var _spinner_rampa := {}             # id spinner montato su una rampa -> distanza lungo la rampa (mm)
var _s_prec := {}                    # Pallina -> [nome rampa, ultima distanza lungo la rampa]

## Spinner montati sulle rampe: un giro di conti per ogni pallina che passa il punto dello spinner sulla sua rampa.
func _spinner_su_rampa(delta: float) -> void:
	for b in palline:
		if not is_instance_valid(b) or not b.sul_binario():
			_s_prec.erase(b)
			continue
		var nome: String = b.binario.nome
		var s := b.posizione_binario()
		var prec: Array = _s_prec.get(b, [nome, s])
		_s_prec[b] = [nome, s]
		if prec[0] != nome:
			continue
		for sp in d.get("spinner", []):
			if sp.get("rampa", "") != nome:
				continue
			var punto: float = _spinner_rampa[sp["id"]]
			if (prec[1] - punto) * (s - punto) <= 0.0 and prec[1] != s:
				var v := absf(s - float(prec[1])) / maxf(delta, 0.0001)
				if v < 60.0:
					continue
				# 22/11: gira nel verso in cui passa la pallina (in salita o in discesa)
				spinner_verso[sp["id"]] = signf(s - float(prec[1]))
				spinner_giri[sp["id"]] = clampi(int(v / 140.0), 1, 16)
				spinner_vel[sp["id"]] = minf(v / 90.0, 12.0)
				_segnala("spinner", sp["id"], sp["pos"])

# ================================================================ captive ball
## Pallina prigioniera in un canale: la pallina di gioco la colpisce, lei corre verso il bersaglio in fondo al canale.
## Un fermo (strato 128, che la pallina di gioco non vede) le impedisce di uscire dall'imbocco.
func _crea_captive(info: Dictionary) -> void:
	var id: String = info["id"]
	var cb := RigidBody2D.new()
	cb.mass = 1.0
	cb.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	cb.can_sleep = false
	cb.collision_layer = 1
	cb.collision_mask = 1 | 128
	cb.physics_material_override = _materiale(0.3, 0.1)
	var cs := CollisionShape2D.new()
	cs.shape = _cerchio(r_pallina)
	cb.add_child(cs)
	cb.position = info["casa"]
	add_child(cb)
	captive[id] = cb
	var fermo := StaticBody2D.new()
	fermo.collision_layer = 128
	fermo.collision_mask = 0
	var seg := SegmentShape2D.new()
	seg.a = info["fermo"][0]
	seg.b = info["fermo"][1]
	var csf := CollisionShape2D.new()
	csf.shape = seg
	fermo.add_child(csf)
	add_child(fermo)
	_ultimo_colpo[id] = -9.0
	var a := Area2D.new()
	a.collision_layer = 0
	a.collision_mask = 1
	a.position = info["bersaglio"]
	var csa := CollisionShape2D.new()
	csa.shape = _cerchio(r_pallina + 4.0)
	a.add_child(csa)
	add_child(a)
	a.body_entered.connect(func(b):
		if b == cb and t_gioco - _ultimo_colpo[id] > 0.4:
			_ultimo_colpo[id] = t_gioco
			_segnala("captive", id, info["bersaglio"]))

# ================================================================ bersagli mobili
## Bersaglio che scorre avanti e indietro tra "da" e "a" (periodo in secondi). Conta il colpo sulla faccia.
func _crea_bersaglio_mobile(info: Dictionary) -> void:
	var id: String = info["id"]
	var corpo := AnimatableBody2D.new()
	corpo.sync_to_physics = true
	corpo.collision_layer = Pallina.bit(_liv(info))
	corpo.physics_material_override = _materiale(0.6, 0.2)
	corpo.position = info["da"]
	corpo.rotation = float(info.get("angolo", 0.0))
	var cs := CollisionShape2D.new()
	cs.shape = _rett(info["dim"])
	corpo.add_child(cs)
	corpo.set_meta("info", info)
	corpo.set_meta("mobile", id)
	add_child(corpo)
	mobili[id] = corpo
	_ultimo_colpo[id] = -9.0

## Colpo su un bersaglio mobile: si legge dal contatto della pallina (un'area che si muove perdeva i colpi veloci).
## Conta solo se la pallina sta davanti alla faccia.
func _contatto_mobile(b: Pallina, corpo: Node) -> void:
	var id: String = corpo.get_meta("mobile")
	var n := Vector2(0, 1).rotated(corpo.rotation)
	var info0: Dictionary = corpo.get_meta("info")
	var davanti: bool = bool(info0.get("due_facce", false)) or (b.global_position - corpo.position).dot(n) > 0.0
	if not davanti or t_gioco - _ultimo_colpo[id] < 0.3:
		return
	_ultimo_colpo[id] = t_gioco
	_segnala("bersaglio", id, corpo.position)
	# "sparisce" secondi (solo se il disegno del tavolo lo chiede)
	var info: Dictionary = corpo.get_meta("info")
	if float(info.get("sparisce", 0.0)) > 0.0:
		mobili_via[id] = t_gioco + float(info["sparisce"])
		corpo.set_deferred("collision_layer", 0)

## Il bersaglio mobile è in campo (false = colpito, sparito per qualche secondo).
## Pezzo dello script: mostrato (Visible = 1 / IsDropped = 0) o nascosto. Il motore VPX toglie anche le sue collisioni
## se lo script lo abbassa (TavoloVPX); qui solo lo stato per il disegno
func mostra_pezzo(nome: String, v: bool) -> void:
	var k := nome.to_lower()
	if pezzi_mostrati.get(k, null) == v:
		return
	pezzi_mostrati[k] = v
	pezzo_script.emit(k, v)

func pezzo_mostrato(nome: String) -> bool:
	if pezzi_mostrati.is_empty() and not d.get("pezzi_script", []).is_empty():
		_prepara_pezzi_script()          # il disegno può chiederlo prima che il tavolo sia pronto
	return bool(pezzi_mostrati.get(nome.to_lower(), false))

func _prepara_pezzi_script() -> void:
	pezzi_mostrati.clear()
	for e in d.get("pezzi_script", []):
		pezzi_mostrati[str(e.get("nome", "")).to_lower()] = bool(e.get("visibile", true)) and not bool(e.get("abbassato", false))

func mobile_visibile(id: String) -> bool:
	return not mobili_via.has(id)

## Torna in campo solo quando nessuna pallina è sulla sua strada (non ricompare addosso a una pallina).
func _ritorno_mobili() -> void:
	for id in mobili_via.keys():
		if t_gioco < float(mobili_via[id]):
			continue
		var info: Dictionary = mobili[id].get_meta("info")
		var a: Vector2 = info["da"]
		var b: Vector2 = info["a"]
		var libero := true
		for p in palline:
			if is_instance_valid(p) and Geometry2D.get_closest_point_to_segment(p.global_position, a, b).distance_to(p.global_position) < 30.0:
				libero = false
		if libero:
			mobili_via.erase(id)
			mobili[id].collision_layer = Pallina.bit(_liv(info))

# ================================================================ prigione (ball lock con palline visibili)
func _entra_prigione(b: Pallina, info: Dictionary) -> void:
	var id: String = info["id"]
	var posti: Array = info["posti"]
	if _in_rilascio.get(id, false) or prigionieri[id].size() >= posti.size():
		return
	var p: Vector2 = posti[prigionieri[id].size()]
	prigionieri[id].append(b)
	b.metti(p, Vector2.ZERO)
	b.tieni(p)
	# nel cortile la pallina non urta niente (i posti possono stare dentro i muri del castello)
	b.collision_layer = 0
	b.collision_mask = 0
	_segnala("prigione", id, p)

## Libera le palline della prigione, una ogni `intervallo` secondi, dall'uscita indicata nel disegno.
func libera_prigione(id: String, intervallo := 0.5) -> void:
	var info: Dictionary = {}
	for x in d["buche"]:
		if x["id"] == id:
			info = x
	_in_rilascio[id] = true
	while not prigionieri[id].is_empty():
		var b: Pallina = prigionieri[id].pop_back()
		if is_instance_valid(b):
			var dir: Vector2 = Vector2(info["uscita_dir"]).normalized().rotated(randf_range(-0.1, 0.1))
			b.punto_tenuta = info["uscita"]
			b.imposta_livello(b.livello, b.quota)
			b.rilascia(dir * float(info["uscita_vel"]))
			b.ignora_buche = 1.0
		await get_tree().create_timer(intervallo, false).timeout
	_in_rilascio[id] = false

func _scarica(b: Pallina) -> void:
	palline.erase(b)
	_tenute.erase(b)
	in_passaggio.erase(b)
	in_portale.erase(b)
	in_ritorno.erase(b)
	for id in prigionieri:
		prigionieri[id].erase(b)
	if pallina_in_corsia == b:
		pallina_in_corsia = null
	b.queue_free()
	pallina_persa.emit(b, palline.size() + _coda.size())

func togli_tutte() -> void:
	for b: Pallina in palline.duplicate():
		b.queue_free()
	palline.clear()
	_coda.clear()
	_tenute.clear()
	in_passaggio.clear()
	in_portale.clear()
	in_ritorno.clear()
	for id in prigionieri:
		prigionieri[id].clear()
	pallina_in_corsia = null
	caricando = false
	carica = 0.0

## v0.34: palline ferme nelle prigioni (lock vero): sul tavolo ma non in gioco.
func palline_in_prigione() -> int:
	var n := 0
	for id in prigionieri:
		n += (prigionieri[id] as Array).size()
	return n

func palline_totali() -> int:
	return palline.size() + _coda.size()

func lancia(forza: float) -> void:
	if pallina_in_corsia == null:
		return
	var b := pallina_in_corsia
	pallina_in_corsia = null
	caricando = false
	carica = 0.0
	# 23/11: carica progressiva (più fine all'inizio, dove ci sono bumper e skill shot)
	var c := pow(clampf(forza, 0.0, 1.0), Parametri.f("lancio_curva", 1.0))
	var v := lerpf(Parametri.f("lancio_min", 1450.0), Parametri.f("lancio_max", 2300.0), c)
	b.metti(_lancio_pos, Vector2(0, -v))
	b.dal_lancio = 0.0
	_segnala("lancio", "lancio", _lancio_pos)

func spingi(direzione: Vector2) -> void:
	for b in palline:
		if not b.tenuta and not b.sul_binario():
			b.aggiungi_vel(direzione * Parametri.f("spinta_nudge", 160.0))

## C'è una pallina nella corsia di lancio che aspetta la molla del GIOCATORE? (21/11: nel multiball le palline
## partono da sole: in quel momento il tocco in basso a destra deve restare la paletta destra, non la molla.)
func aspetta_molla() -> bool:
	return pallina_in_corsia != null and _auto_lancio <= 0.0

func inizia_carica() -> void:
	# v0.31: con una pallina nel cannone il tasto di lancio spara il cannone
	if spara_cannoni():
		return
	if pallina_in_corsia != null:
		caricando = true

func rilascia_carica() -> void:
	if caricando:
		lancia(carica)

func _corsia_libera() -> bool:
	for b in palline:
		if b.global_position.x > _corsia_x and b.global_position.y > 850:
			return false
	return true

func _intervento(b: Pallina, tipo: String) -> void:
	incastri += 1
	registro_incastri.append([tipo, b.global_position.round(), "palline:%d" % palline.size()])
	if Parametri.argomenti.has("traccia"):
		print(tipo, " ", b.global_position.round())
	if _scatola_nera:
		print("SCATOLA_NERA ", tipo, " ", b.global_position.round(), " <- ", " ".join((b.get_meta("storia", []) as Array).map(func(x): return "%s%s%s" % [str(x[1]), "L%d" % x[2] if int(x[2]) > 0 else "", "[%s]" % x[4] if x[3] else ""])))

# ================================================================ passo fisico
func _physics_process(delta: float) -> void:
	t_gioco += delta
	if not _porte_auto.is_empty():
		_porte_passo()
	_solidi_passo()          # G6 (a-3): richieste di collisione in attesa o scadute
	for id in mobili:
		var info: Dictionary = mobili[id].get_meta("info")
		var fase := 0.5 - 0.5 * cos(TAU * t_gioco / float(info["periodo"]))
		mobili[id].position = Vector2(info["da"]).lerp(info["a"], fase)
	_ritorno_mobili()
	for id in spinner_vel:
		spinner_vel[id] = move_toward(spinner_vel[id] * exp(-1.2 * delta), 0.0, delta * 1.5)
	if not _spinner_rampa.is_empty():
		_spinner_su_rampa(delta)
	if not _sensori_quota.is_empty():
		_sensori_in_quota_passo()       # R10D: sensori sopra una rampa o un piano rialzato (l'Area2D non vede la pallina sul binario)
	for cinfo in d.get("captive", []):
		var cb: RigidBody2D = captive[cinfo["id"]]
		# rete di sicurezza: se mai uscisse dal canale torna a casa
		if cb.global_position.distance_to(cinfo["casa"]) > float(cinfo.get("corsa", 120.0)) + 30.0:
			cb.linear_velocity = Vector2.ZERO
			cb.global_position = cinfo["casa"]
			incastri += 1
			registro_incastri.append(["CAPTIVE", cinfo["casa"], ""])
	_t_contatti += delta
	if _t_contatti >= 1.0:
		collisioni = _contatti
		_contatti = 0
		_t_contatti = 0.0
	if pallina_in_corsia == null and not _coda.is_empty() and _corsia_libera():
		var auto: bool = _coda.pop_front()
		pallina_in_corsia = _nuova_pallina(_lancio_pos)
		_auto_lancio = 0.6 if (auto or autoplay) else -1.0
	if pallina_in_corsia != null:
		if autoplay and _auto_lancio < 0.0:
			_auto_lancio = 0.8
		if _auto_lancio > 0.0:
			_auto_lancio -= delta
			if _auto_lancio <= 0.0:
				_auto_lancio = -1.0
				lancia(randf_range(0.4, 1.0) if autoplay else 0.9)
		elif caricando:
			carica = minf(1.0, carica + delta / Parametri.f("lancio_tempo_carica", 0.9))
	_campi_passo(delta)
	# buche che tengono la pallina: espulsione
	for b: Pallina in _tenute.keys():
		# la pallina non è più tenuta (tolta, salita su una rampa...): la buca la dimentica, non la richiama (18/11)
		if not is_instance_valid(b) or not b.tenuta:
			_tenute.erase(b)
			continue
		_tenute[b][0] -= delta
		if _tenute[b][0] <= 0.0:
			var info: Dictionary = _tenute[b][1]
			_tenute.erase(b)
			var dir: Vector2 = Vector2(info["uscita_dir"]).normalized()
			var vel := float(info["uscita_vel"])
			# R11C: il calcio che lo script scrive nella buca (`PEZZO.Kick angolo, forza`): stessa formula di VPX dei
			# ritorni fra buche (Kicker::KickXYZ: angolo 0 = verso −Y, forza in unità VPX per 10 ms → mm/s)
			if info.get("calcio_script") is Array and (info["calcio_script"] as Array).size() >= 2:
				var cs: Array = info["calcio_script"]
				var a := deg_to_rad(float(cs[0]))
				dir = Vector2(sin(a), -cos(a))
				vel = _forza_vpx_mm(float(cs[1]))
			dir = dir.rotated(randf_range(-0.12, 0.12))
			if str(info.get("tipo", "")) == "cannone":
				# v0.31: il cannone spara esattamente dove punta la canna (niente dispersione: è un tiro di mira)
				dir = Vector2.RIGHT.rotated(angolo_oscillante(info, t_gioco))
				_segnala("cannone", info["id"], info["pos"])
			b.rilascia(dir * vel)
			# R11C: il corpo del timer che ricalcia la pallina chiede anche altre palline (`AddMultiball n`)
			if int(info.get("multiball_al_ritorno", 0)) > 0:
				palline_multiball_attese += int(info["multiball_al_ritorno"])
	# portali: dopo il tempo la pallina esce dal portale scelto dalle regole (di base lo stesso)
	for b: Pallina in in_portale.keys():
		if not is_instance_valid(b):
			in_portale.erase(b)
			continue
		in_portale[b][1] -= delta
		if in_portale[b][1] <= 0.0:
			var da: String = in_portale[b][0]
			in_portale.erase(b)
			var info_p: Dictionary = _buche.get(str(portale_dest.get(da, da)), _buche[da])
			var dir_p: Vector2 = Vector2(info_p["uscita_dir"]).normalized().rotated(randf_range(-0.1, 0.1))
			b.riappari(info_p["pos"], dir_p * float(info_p["uscita_vel"]))
			b.ignora_buche = 1.0
			_segnala("portale_uscita", info_p["id"], info_p["pos"])
	# R6: ritorni fra buche: allo scadere del tempo la pallina esce dalla buca d'uscita, calciata
	for b: Pallina in in_ritorno.keys():
		if not is_instance_valid(b):
			in_ritorno.erase(b)
			continue
		in_ritorno[b][0] -= delta
		if in_ritorno[b][0] <= 0.0:
			var r_rit: Dictionary = in_ritorno[b][1]
			in_ritorno.erase(b)
			_esci_ritorno(b, r_rit)
	# passaggi sotterranei: avanzamento e uscita
	for b: Pallina in in_passaggio.keys():
		if not is_instance_valid(b):
			in_passaggio.erase(b)
			continue
		in_passaggio[b][1] += delta
		if in_passaggio[b][1] >= in_passaggio[b][2]:
			var p: Dictionary = passaggi[in_passaggio[b][0]]
			in_passaggio.erase(b)
			var var_ang: float = p["variazione"]
			var dir: Vector2 = Vector2(p["uscita_dir"]).normalized().rotated(randf_range(-var_ang, var_ang))
			var lu := int(p.get("uscita_livello", 0))
			b.riappari(p["uscita"], dir * float(p["uscita_vel"]) * randf_range(0.92, 1.08), lu, quota_livello(lu))
			b.ignora_buche = 0.8
			_segnala("passaggio_uscita", p["id"], p["uscita"])
	# palette tenute alzate (dal giocatore o dal pilota automatico): le palline ferme SU QUELLE palette non sono
	# incastrate. Solo vicino alla paletta: prima bastava tenere premuto per spegnere le sicurezze su tutto il tavolo
	var alzate: Array = []
	for id in palette:
		var inf: Dictionary = palette[id].get_meta("info")
		if Comandi.premuto(inf["comando"]) or palette[id].get_meta("su", false):
			alzate.append([Vector2(inf["perno"]), float(inf["lunghezza"]) + 25.0, int(inf.get("livello", 0))])
	var dim: Vector2 = d["dimensioni"]
	for b in palline.duplicate():
		if not is_instance_valid(b):
			palline.erase(b)
			continue
		var pp: Vector2 = b.global_position
		var tiene := false
		for al in alzate:
			tiene = tiene or (pp.distance_to(al[0]) < al[1] and b.livello == al[2])
		b.dal_lancio += delta
		if _scatola_nera:
			# prova (sviluppo, 28/11): ultimi 10 s della pallina (un punto ogni 0,1 s) per capire da dove arriva un incastro
			var st: Array = b.get_meta("storia", [])
			if st.is_empty() or t_gioco - float(st[st.size() - 1][0]) >= 0.1:
				st.append([t_gioco, pp.round(), b.livello, b.sul_binario(), str(b.binario.nome) if b.sul_binario() and b.binario else ""])
				if st.size() > 100:
					st.pop_front()
				b.set_meta("storia", st)
		if b.ignora_buche > 0.0:
			b.ignora_buche -= delta
		if b.sul_binario() or b.tenuta or b.nascosta:
			b.ferma_da = 0.0
			b.ancora_t = 0.0
			continue
		# 23/11: la pallina può attraversare il cancelletto solo se arriva dalla corsia di lancio (lo attraversa nel
		# senso del lancio); con il canale curvo lo perde solo dopo essere uscita del tutto (margine nel_canale).
		var in_corsia := pp.x > _corsia_x or nel_canale(pp, 0.14)
		var ecc: bool = b.get_meta("eccezione")
		if pp.x > _corsia_x and not ecc:
			b.add_collision_exception_with(_cancello)
			b.set_meta("eccezione", true)
		elif not in_corsia and ecc and (pp.x < _corsia_x - 20.0 or not _canale.is_empty()):
			b.remove_collision_exception_with(_cancello)
			b.set_meta("eccezione", false)
		if b != pallina_in_corsia and pp.x > _corsia_x and pp.y > 980 and b.dal_lancio > 0.6 \
				and b.linear_velocity.length() < 40 and pallina_in_corsia == null:
			pallina_in_corsia = b
			_auto_lancio = 0.5 if autoplay else -1.0
			_segnala("ricaduta", "lancio", pp)
		# sicurezza 1: pallina ferma (non sulle palette tenute alzate)
		if b != pallina_in_corsia and not tiene and b.linear_velocity.length() < 8.0:
			b.ferma_da += delta
			if b.ferma_da > 2.5:
				b.ferma_da = 0.0
				_intervento(b, "FERMA")
				b.aggiungi_vel(Vector2(randf_range(-250, 250), -320))
		else:
			b.ferma_da = 0.0
		# sicurezza 2: ping-pong (resta 3,5 s in un cerchio di 35 mm pur muovendosi)
		if pp.distance_to(b.ancora) > 35.0 or tiene or in_corsia:
			b.ancora = pp
			b.ancora_t = 0.0
		else:
			b.ancora_t += delta
			if b.ancora_t > 3.5:
				b.ancora_t = 0.0
				_intervento(b, "PING-PONG")
				b.aggiungi_vel(Vector2(signf(float(d["centro_x"]) - pp.x) * 220.0, -320))
		# palline lente sopra una buca: ci cadono
		if b.ignora_buche <= 0.0 and b.linear_velocity.length() < 300.0:
			for info in d["buche"]:
				if pp.distance_to(info["pos"]) < float(info["raggio"]) + r_pallina * 0.5:
					_prova_buca(b, info)
					break
		# sicurezza 4: pallina di un piano rialzato uscita dalla sua zona → rimessa dentro, verso il centro del piano
		if b.livello > 0 and not b.in_spostamento():
			var zona = d.get("livelli", {}).get(b.livello, {}).get("zona", null)
			if zona != null and not Geometry2D.is_point_in_polygon(pp, zona) and (bool(d["livelli"][b.livello].get("bordo_aperto", false)) or _da_un_varco(pp, d["livelli"][b.livello])):
				# Pinball Editor 2D v0.9: piano col BORDO APERTO: la pallina che ne esce cade giù sul tavolo
				var nome_piano := str(d["livelli"][b.livello].get("nome", ""))
				b.imposta_livello(0)
				_segnala("caduta_piano", nome_piano, pp)
			elif zona != null and not Geometry2D.is_point_in_polygon(pp, zona):
				_intervento(b, "LIVELLO")
				var centro := Vector2.ZERO
				for q in zona:
					centro += q
				centro /= float(zona.size())
				b.metti(pp.lerp(centro, 0.35), Vector2.ZERO)
		# sicurezza 3: pallina fuori dal tavolo → rimessa nella bocca del cratere (prima buca "tiene")
		if pp.y > dim.y + 200 or pp.x < -50 or pp.x > dim.x + 50 or pp.y < -150:
			_intervento(b, "FUORI")
			b.imposta_livello(0)
			for info in d["buche"]:
				if info["tipo"] == "tiene":
					b.metti(info["pos"], Vector2.ZERO)
					b.tieni(info["pos"])
					_tenute[b] = [0.8, info]
					break
	# palette
	for id in palette:
		var p: AnimatableBody2D = palette[id]
		var info: Dictionary = p.get_meta("info")
		var su := Comandi.premuto(info["comando"])
		if autoplay:
			su = _decidi(id, info, delta)
		if palette_forzate.has(id):
			su = bool(palette_forzate[id])
		if tilt:
			su = false
		p.set_meta("su", su)
		_muovi(p, su, delta)

func paletta_alzata(id: String) -> bool:
	return palette[id].get_meta("su", false)

## E3 (19/12/2026): apertura del cancelletto (0 = chiuso, 1 = aperto) di SOLA LETTURA per la grafica. Col motore VPX
## è l'apertura vera che il motore scrive in cancello_apertura; con TavoloFisico è la stessa formula della vista di
## sempre (la lamina si alza per 0,4 s dopo il passaggio). Stesso valore per il vecchio disegno e per Play2DFonteTPS.
func apertura_cancello(id: String) -> float:
	if cancello_apertura.has(id):
		return float(cancello_apertura[id])
	return clampf(1.0 - (t_gioco - float(cancelli_t.get(id, -9.0))) / 0.4, 0.0, 1.0)

## Giocatore automatico (prove e partite di collaudo): alza la paletta quando la pallina arriva sulla sua parte utile.
func _decidi(id: String, info: Dictionary, delta: float) -> bool:
	_auto[id] -= delta
	if _auto[id] > 0.0:
		return _auto[id] > 0.15
	var verso: float = info["verso"]
	var lung: float = info["lunghezza"]
	var punta: Vector2 = info["perno"] + Vector2(lung * 0.6 * verso, minf(22.0, lung * 0.3))   # (mini paletta: più vicino)
	for b in palline:
		if not b.sul_binario() and not b.nascosta and b.livello == _liv(info) and b.global_position.distance_to(punta) < lung * 0.7 and b.linear_velocity.y > -50:
			_auto[id] = 0.45 + randf_range(-0.12, 0.12)
			return true
	return false

## Rotazione della paletta per una frazione della corsa (0 = a riposo, 1 = alzata). v0.35: angoli propri della paletta
## (rot_riposo/rot_alto, radianti) se il tavolo li ha (es. da VPX), altrimenti gli angoli comuni del tavolo.
func rot_paletta(info: Dictionary, f: float) -> float:
	var verso: float = info["verso"]
	var a := float(info.get("rot_riposo", _angoli.x * verso))
	var b := float(info.get("rot_alto", _angoli.y * verso))
	return lerpf(a, b, f)

## v0.35: posizione (in passi) nella curva misurata in cui la frazione vale f, con l'interpolazione tra due campioni
## (così la paletta non «salta avanti» di un campione a ogni fotogramma).
static func tempo_in_curva(curva: Array, f: float, salita: bool) -> float:
	for i in range(1, curva.size()):
		var a := float(curva[i - 1])
		var b := float(curva[i])
		if (b >= f) if salita else (b <= f):
			return float(i - 1) + (clampf((f - a) / (b - a), 0.0, 1.0) if absf(b - a) > 0.000001 else 1.0)
	return float(curva.size() - 1)

## Una pallina tocca la paletta (distanza dal suo asse minore di pallina + spessore + 2 mm, stesso piano)?
func _pallina_sulla_paletta(p: Node2D, info: Dictionary) -> bool:
	var a: Vector2 = p.global_position
	var punta := a + Vector2(float(info["lunghezza"]) * float(info["verso"]), 0).rotated(p.rotation)
	var sp := float(info.get("spessore", 12.0))
	for b in palline:
		if is_instance_valid(b) and not b.sul_binario() and b.livello == _liv(info):
			var q := Geometry2D.get_closest_point_to_segment(b.global_position, a, punta)
			if b.global_position.distance_to(q) < r_pallina + sp + 2.0:
				return true
	return false

func _muovi(p: AnimatableBody2D, su: bool, delta: float) -> void:
	var info: Dictionary = p.get_meta("info")
	var verso: float = info["verso"]
	var curva = info.get("curva_su" if su else "curva_giu", null)
	if not curva is Array:
		curva = Parametri.valore("fisica", "paletta_curva_su" if su else "paletta_curva_giu", null)   # v0.35: curva comune (VPX)
	if curva is Array and curva.size() > 1:
		# v0.35: MOVIMENTO MISURATO (es. in VPX con la cottura): la paletta segue la curva frazione/tempo misurata,
		# ripartendo dal punto in cui si trova (anche a metà corsa). Solo dati: niente formule di altri motori.
		var passo := float(info.get("curva_passo", 0.001))
		var f0 := float(p.get_meta("frazione", 0.0))
		# posizione nella curva: si tiene finché la paletta va nello stesso verso; al cambio si ricava dalla frazione
		var t := float(p.get_meta("t_curva", 0.0)) if p.get_meta("su_curva", not su) == su else tempo_in_curva(curva, f0, su)
		# la pallina appoggiata «pesa»: mentre la paletta la spinge va più piano (paletta_carico, regolato misurando;
		# 1 = nessun effetto)
		var carico := fis("paletta_carico", 1.0)
		if carico < 1.0 and su and _pallina_sulla_paletta(p, info):
			t += delta / passo * carico
		else:
			t += delta / passo
		p.set_meta("t_curva", t)
		p.set_meta("su_curva", su)
		var i := int(t)
		var f := float(curva[-1]) if i >= curva.size() - 1 else lerpf(float(curva[i]), float(curva[i + 1]), t - i)
		f = clampf(f, 0.0, 1.0)
		p.set_meta("frazione", f)
		p.rotation = rot_paletta(info, f)
	else:
		var vel := fis("paletta_vel_su", 26.0) if su else fis("paletta_vel_giu", 13.0)
		p.rotation = move_toward(p.rotation, rot_paletta(info, 1.0 if su else 0.0), vel * delta)
	var obiettivo := rot_paletta(info, 1.0 if su else 0.0) if info.has("rot_riposo") else (_angoli.y if su else _angoli.x) * verso
	# paletta ferma in alto e tenuta (la bobina la blocca): la gomma rimbalza meno, così la pallina che arriva dalle
	# corsie non salta via (18/11). Mentre si muove resta la gomma normale: i tiri non cambiano.
	var ferma: bool = su and is_equal_approx(p.rotation, obiettivo)
	if ferma != p.get_meta("ferma", false):
		p.set_meta("ferma", ferma)
		p.physics_material_override = _mat_paletta_ferma if ferma else _mat_paletta


# ================================================================ canale di lancio curvo (23/11)
## La pallina è dentro il canale curvo che porta la corsia di lancio lungo l'arco (fino all'uscita col cancelletto)?
func nel_canale(p: Vector2, margine := 0.0) -> bool:
	if _canale.is_empty():
		return false
	var v: Vector2 = p - Vector2(_canale["centro"])
	var r := v.length()
	var a := v.angle()
	return r > float(_canale["r_dentro"]) - 2.0 and r < float(_canale["r_fuori"]) + 2.0 \
		and a >= float(_canale["angolo_uscita"]) - 0.02 - margine and a <= 0.02

# ================================================================ campi: pozzo di gravità, magnete e piatto rotante
## R11B (09/12/2026): i campi parlano con la pallina SOLO attraverso le funzioni «_campo_…» qui sotto. Col motore
## dell'editor il «corpo del campo» è la Pallina di Godot; col motore VPX (TavoloVPX) è la pallina del motore, letta e
## scritta per posizione e velocità (quelle funzioni sono ridefinite là). Così la fisica dei campi è UNA sola: stessi
## numeri, stesso comportamento visibile nei due motori, e nessun caso speciale per un tavolo.
func _campo_corpi() -> Array:
	var out: Array = []
	for b in palline:
		if is_instance_valid(b):
			out.append(b)
	return out

## La pallina può essere mossa dai campi? (viva, non tenuta da una buca, non nascosta, non su un binario, sul piano del campo)
func _campo_muovibile(c, cp: Dictionary) -> bool:
	return is_instance_valid(c) and not c.tenuta and not c.nascosta and not c.sul_binario() and c.livello == _liv(cp)

func _campo_pos(c) -> Vector2:
	return c.global_position

func _campo_vel(c) -> Vector2:
	return c.linear_velocity

## Spinta: somma una velocità (mm/s). Il motore dell'editor la applica al passo fisico successivo.
func _campo_spingi(c, dv: Vector2) -> void:
	c.aggiungi_vel(dv)

## Porta la pallina in un punto con una velocità (mm/s).
func _campo_metti(c, pos: Vector2, vel: Vector2) -> void:
	c.metti(pos, vel)

## Tiene la pallina ferma sul campo (una volta sola: la Pallina di Godot sa stare «tenuta»).
func _campo_tieni(c, pos: Vector2) -> void:
	if not c.tenuta:
		c.metti(pos, Vector2.ZERO)
		c.tieni(pos)

## Lascia andare la pallina con una velocità (mm/s).
func _campo_rilascia(c, vel: Vector2) -> void:
	if c.tenuta:
		c.rilascia(vel)
	else:
		c.aggiungi_vel(vel)

func accendi_campo(id: String, acceso: bool) -> void:
	if campi_accesi.get(id, not acceso) != acceso:
		campi_accesi[id] = acceso
		_segnala("campo_acceso" if acceso else "campo_spento", id, campi[id]["pos"])

## Magnete (pulsante «speciale», Magna-Save): prende la pallina vicina e LENTA, la tiene, poi la rilancia.
## Tempi da MPF (studio 3b): presa 1,5 s, rilascio 0,5 s. Restituisce false se non c'è una pallina da prendere.
func attiva_magnete(id: String) -> bool:
	var cp: Dictionary = campi[id]
	for b in _campo_corpi():
		if _campo_muovibile(b, cp) and _campo_pos(b).distance_to(cp["pos"]) < float(cp["raggio"]) \
				and _campo_vel(b).length() < float(cp.get("vel_max_presa", 900.0)):
			_magnete_stato[id] = ["prendi", float(cp.get("tempo_presa", 1.5)), b]
			_segnala("magnete_presa", id, cp["pos"])
			return true
	_segnala("magnete_vuoto", id, cp["pos"])
	return false

## R11B: un giro del piatto rotante. Velocità di rotazione come la chiede lo script del tavolo (velocità massima,
## accelerazione, senso): il piatto prende velocità fino al massimo e la perde con la stessa accelerazione quando si
## spegne. La spinta sulla pallina è quella di un piatto che gira: la trascina alla velocità del piatto a quella
## distanza (proporzionale alla distanza dal centro), mai oltre, con l'accelerazione letta dallo script.
## «GIRO_VEL» traduce la velocità dello script (numero del tavolo, es. 10) in una velocità del piatto in mm/s per mm di
## distanza dal centro. STIMA DICHIARATA, NON MISURATA: 0,67469 = (0,53975 mm di 1 unità × 100 passi/s) / 80, ricavato
## dai numeri dello script e non da una misura sul banco. Con questo numero una pallina a 40 mm dal centro, col piatto al
## massimo (velocità 10), viene trascinata a ~270 mm/s e l'accelerazione iniziale è di ~270 mm/s². Da misurare: sostituire
## il numero, la fisica non cambia.
const GIRO_VEL := 0.67469

func _campo_gira(id: String, cp: Dictionary, delta: float) -> void:
	var acceso: bool = campi_accesi[id] and not tilt
	# accelerazione con cui il piatto prende velocità (accel) e con cui la perde (accel_giu): numeri dello script del tavolo
	var accel := maxf(0.01, float(cp.get("accel", 10.0) if acceso else float(cp.get("accel_giu", cp.get("accel", 10.0))))) * delta
	var obiettivo := float(cp.get("velocita", 10.0)) if acceso else 0.0
	var v: float = move_toward(float(_gira.get(id, 0.0)), obiettivo, accel)
	_gira[id] = v
	if absf(v) < 0.001:
		return
	var c: Vector2 = cp["pos"]
	var r: float = float(cp["raggio"])
	var senso := -1.0 if float(cp.get("senso", 1.0)) < 0.0 else 1.0
	for b in _campo_corpi():
		if not _campo_muovibile(b, cp):
			continue
		var d: Vector2 = _campo_pos(b) - c
		var dist := d.length()
		if dist < 1.0 or dist > r:
			continue
		var tang := Vector2(-d.y, d.x) / dist * senso          # verso di rotazione del piatto
		var v_piatto := dist * GIRO_VEL * v                    # velocità con cui il piatto si muove lì (mm/s)
		var v_ora := _campo_vel(b).dot(tang)
		# trascinamento: al massimo la velocità del piatto in un secondo (l'accelerazione dello script)
		_campo_spingi(b, tang * clampf(v_piatto - v_ora, -absf(v_piatto), absf(v_piatto)) * minf(1.0, delta))

func _campi_passo(delta: float) -> void:
	for id in campi:
		if campi_nativi.has(id):
			continue        # E11a: campo fatto da core.vbs nel motore VPX (niente fisica nostra)
		var cp: Dictionary = campi[id]
		var c: Vector2 = cp["pos"]
		var r: float = cp["raggio"]
		if _campi_timer.has(id):
			_campi_timer[id] = float(_campi_timer[id]) - delta
			if float(_campi_timer[id]) <= 0.0:
				_campi_timer.erase(id)
				accendi_campo(id, false)
		if cp["tipo"] == "gira":
			_campo_gira(id, cp, delta)
		elif cp["tipo"] == "attira" and campi_accesi[id] and not tilt:
			# v0.35 (28/11) MAGNETE CHE ATTIRA, come i magneti dei tavoli VPX (comportamento osservato e misurato in VPX:
			# il loro codice, core.vbs, non è GPL e non è usato). Legge NOSTRA: dentro il raggio, accelerazione verso il
			# centro proporzionale alla forza del magnete, più forte vicino al centro, e uno smorzamento della velocità
			# (la pallina perde velocità mentre il magnete la tira). Costanti uguali per tutti i tavoli, tarate misurando.
			var k := Parametri.f("magnete_k", 600.0) * float(cp.get("forza_vpx", 3.0))
			var smorza := Parametri.f("magnete_smorza", 1.5)
			for b in _campo_corpi():
				if not _campo_muovibile(b, cp):
					continue
				var v: Vector2 = c - _campo_pos(b)
				var dist := v.length()
				if dist < r and dist > 0.5:
					if bool(cp.get("presa_centro", false)) and dist < 10.0:
						_campo_metti(b, c, Vector2.ZERO)
						continue
					var x := dist / r
					_campo_spingi(b, v / dist * k * (1.0 - x * x) * delta - _campo_vel(b) * (1.0 - exp(-smorza * delta)))
		elif cp["tipo"] == "pozzo" and campi_accesi[id] and not tilt:
			# pozzo di gravità: accelerazione verso il centro, più forte vicino (limite per non «sparare» la pallina)
			for b in _campo_corpi():
				if not _campo_muovibile(b, cp):
					continue
				var v: Vector2 = c - _campo_pos(b)
				var dist := v.length()
				if dist < r and dist > 2.0:
					var forza := float(cp.get("forza", 2400.0)) * clampf(r / maxf(dist, 1.0), 1.0, 3.0) * (1.0 - dist / r * 0.5)
					_campo_spingi(b, v / dist * forza * delta)
		elif cp["tipo"] == "magnete" and _magnete_stato.has(id):
			var st: Array = _magnete_stato[id]
			var b = st[2]
			if not is_instance_valid(b) or b.nascosta or b.sul_binario():
				_magnete_stato.erase(id)
				continue
			st[1] -= delta
			if st[0] == "prendi":
				# attira e frena: la pallina si ferma sul magnete
				var v: Vector2 = c - _campo_pos(b)
				if v.length() < 4.0 and _campo_vel(b).length() < 80.0:
					_campo_tieni(b, c)
				else:
					_campo_spingi(b, v.normalized() * float(cp.get("forza", 6000.0)) * delta - _campo_vel(b) * minf(1.0, 8.0 * delta))
				if st[1] <= 0.0:
					st[0] = "lascia"
					st[1] = float(cp.get("tempo_rilascio", 0.5))
			elif st[1] <= 0.0:
				_magnete_stato.erase(id)
				var dir := Vector2(cp.get("lancio_dir", Vector2(0, -1))).normalized()
				_campo_rilascia(b, dir * float(cp.get("lancio_vel", 900.0)))
				_segnala("magnete_lancio", id, c)

## Pinball Editor 2D v0.29: la pallina uscita dal piano è passata da un VARCO del bordo? (entro 30 mm dal varco)
static func _da_un_varco(pp: Vector2, livello: Dictionary) -> bool:
	for v in livello.get("varchi", []):
		if Geometry2D.get_closest_point_to_segment(pp, v[0], v[1]).distance_to(pp) < 30.0:
			return true
	return false
