# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MOTORE FISICO DI VISUAL PINBALL X riscritto in GDScript (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/physics/PhysicsEngine.cpp —
## license: GPLv3+. Copyright (C) The Visual Pinball X developers (vedi CREDITS.md).
## Stesso ciclo di VPX: passi fissi da 1 ms; in ogni passo le velocità (gravità, pezzi che si muovono), poi
## PhysicsSimulateCycle: si cerca il primo urto nel tempo, si sposta tutto fino a lì, si risolve l'urto, poi i
## contatti a riposo, e si ripete fino alla fine del passo. Lavora con gli oggetti d'urto che la cottura di VPX
## esporta (editor2d.json → «urti_tutti»), in unità VPX: VPU (0,53975 mm) e VPT (10 ms).
## Al posto del quadtree di VPX c'è una griglia (stesso risultato: trova solo gli oggetti vicini alla pallina).
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name FisicaVPX
extends RefCounted

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
const CELLA := 32.0

var profilo := U.Profilo.V10_8
var gravita := Vector3(0, 0, -U.GRAVITYCONST)
## F3 (16/12/2026): pendenza del piano di gioco in gradi e forza della gravità (VPU/VPT²) come le scrive la cottura di
## VUPIICS in editor2d.json → fisica («pendenza_gradi», «gravita_forza»). Con quelle due il motore C++ chiama
## PhysicsEngine::SetGravity come VUPIICS (gravità identica bit a bit). Vuote (ha_pendenza_forza = false) solo per i
## dati vecchi, scritti prima di F3: lì pendenza e forza si ricavano dal vettore gravità, a 1 ulp da VUPIICS.
var pendenza_gradi := NAN
var gravita_forza := NAN
var ha_pendenza_forza := false
var accel_mobile := Vector3.ZERO        # spinte del mobile (nudge): per ora zero
var difficolta := 0.5
var hard_scatter := 0.0                 # radianti (DefaultScatter del tavolo)
## C2 (17/12/2026): massa della pallina dalla cottura (editor2d.json → pallina.massa, da VPX HitBallData::m_mass).
## Prima era sempre 1.0 nel codice; le cotture vecchie senza il campo restano a 1.0 con un avviso (carica_vpx.gd).
var massa_pallina := 1.0
## E12 (20/12/2026, difetto 7): raggio della pallina nel mondo C++ letto da pallina.raggio (VPU; predefinito di VUPIICS
## DEFAULT_BALL_SIZE = 25, physconst.h 58). Prima il mondo riceveva r_pallina/MM (13,5 mm del modello Base = 25,0125 VPU;
## per i tavoli importati 24,8147 VPU), non il dato della cottura.
var raggio_pallina := 25.0
## E12 (20/12/2026, Passo 1): campi del tavolo di VUPIICS (fisica: nudge_time, physics_max_loops). Vanno al motore
## C++ in imposta_tavolo (PhysicsEngine legge m_PhysicsMaxLoops alla creazione; nudge_time sta sul tavolo).
var nudge_time := 5.0
var physics_max_loops := -1
var override_physics_flipper := false
## C5 (17/12/2026): unità dichiarate dalla cottura (editor2d.json → fisica.unita), solo per controllo: il motore lavora
## già in VPU e VPT = 10 ms; se non coincidono con le costanti, carica_vpx.gd lo scrive negli avvisi.
var unita := {}
## C6 (17/12/2026): GRAVITYCONST della cottura (editor2d.json → fisica.gravita_terra), controllata contro la nostra
## costante U.GRAVITYCONST; serve anche come gravità predefinita se una cottura vecchia non ha il vettore «gravita».
var gravita_terra := U.GRAVITYCONST
## C7 (17/12/2026): materiali del tavolo (editor2d.json → «materiali», Export2D.cpp 6036-6044 `DumpMaterials`):
## nome → {nome, colore, attrito, elasticita, caduta_elasticita, dispersione_gradi, opacity, opacity_attiva}, come
## li esporta VUPIICS. Servono quando lo script cambia il materiale di un pezzo (`put_Material`/`put_PhysicsMaterial`):
## in VPX il pezzo prende attrito/elasticità/calo/dispersione del suo materiale fisico (`src/parts/*.cpp`
## `SetupHitObject`; `PinTable::GetMaterial` non distingue maiuscole/minuscole). La tabella si legge con `materiale()`.
var materiali: Dictionary = {}
## Avvisi del caricamento (campi mancanti nelle cotture vecchie, valori che non coincidono con le costanti): il gioco
## e le prove li leggono qui (e CaricaVPX li rimette anche nel risultato di da_info/da_motore).
var avvisi: Array = []
var scambia_palline := false
var tempo_ms := 0

var urti: Array = []                    # oggetti d'urto statici
var mobili: Array = []                  # pezzi che si muovono (palette, spinner…): update_velocities/displacements
var palette: Array = []                 # per il tempo d'arrivo al fermo
var spinner: Array = []                 # PezziVPX.SpinnerVPX
var cancelli: Array = []                # PezziVPX.CancelloVPX
var molle: Array = []                   # PezziVPX.MollaVPX
var buche: Array = []                   # BucaVPX (kicker)
var bersagli := {}                      # nome del pezzo (minuscolo) → BersagliVPX.Bersaglio
var palline: Array = []
var piano: U.HitPlane
var vetro: U.HitPlane
var piano_implicito := true             # VPX: piano di gioco come piano infinito se il tavolo non ha una sua mesh
## 17/12/2026: cottura con «ordine_urti» = «costruzione» (VUPIICS dal 17/12): le forme sono nell'ordine in cui VPX costruisce
## l'albero degli urti (pezzi nell'ordine del tavolo, poi i bordi del mobile). Il mondo C++ le crea nello stesso ordine, una
## parte per pezzo, con i bordi veri del tavolo: stesso albero, quindi stesso ordine delle prove e dei contatti di VPX.
var ordine_costruzione := false
var bordi_tavolo := PackedFloat32Array()    # [sinistra, alto, destra, basso, vetro in alto, vetro in basso] del tavolo VPX
var bordi_mobile: Array = []                # i 4 muri del mobile fatti dal caricatore (servono solo al motore GDScript)
var ordine_corrente := -1                   # posto della forma che il caricatore sta creando (vedi U.Urto.ordine)
var eventi: Array = []                  # [tipo, parte, pallina] per il gioco
## S2c1a: chi ascolta gli eventi appena accaduti (PonteScriptFisica): riceve (tipo, parte, palla) come evento().
var ascolta_eventi := Callable()
var altra_palla = null                  # seconda pallina dell'urto in corso (evento «palline»)
var _contatti: Array = []
var _registra_contatti := false
var _rng := RandomNumberGenerator.new()
# griglia
var _min := Vector2.ZERO
var _nx := 1
var _ny := 1
var _celle: Array = []
var _timbro: PackedInt32Array
var _giro := 0
var _prossimo_id := 1
var conta_test := 0
var _traccia_urti := OS.has_environment("TRACCIA_URTI")   # prove: stampa ogni urto (nome del pezzo, normale)
var conta_giri := 0                     # statistica: giri del ciclo degli urti
## Parte C++ (GDExtension «StaticiVPX», motore_cpp/): fa i test d'urto delle forme fisse con lo stesso codice,
## più veloce. Se la libreria non c'è (o MOTORE_VPX_SOLO_GDSCRIPT=1) tutto resta in GDScript: stessa fisica.
var nativo = null
var _nat_urti: Array = []               # forme fisse provate in C++ (indice = posto in StaticiVPX)
var _nat_conta := 0
var regole_pezzi := {}                  # "hit:sensore" → regole dello script (ScriptVPX)
## G6-F: stati che le REGOLE dello script hanno scritto nel motore (nome VPX minuscolo → collisione accesa). Le regole
## girano dentro il passo fisico e cambiano la collisione vera (anche nel mondo C++), quindi il gioco non lo sa: chi ci sta
## sopra (TavoloVPX) legge questo elenco a ogni fotogramma e allinea il proprio stato (solidi, porte) senza riscrivere.
var scritture := {}
## G6 (a-2, 03/12/2026): ritorni delle regole a tempo («per_ms»): [ms di scadenza, pezzo, valore da rimettere]. Si contano
## sul tempo della FISICA (tempo_ms), non con timer di Godot: il passo è 1 ms e il mondo C++ viene avanzato a pezzi fino
## alla prima scadenza, così il ritorno arriva al millisecondo giusto anche con il motore nativo.
var _ritorni: Array = []
var oggetti_statici := 0               # 0.37: quante forme fisse aveva il tavolo (anche dopo averle liberate)
var _per_parte := {}                    # nome del pezzo (minuscolo) → oggetti d'urto statici
var limiti_velocita: Array = []         # regole dello script del tavolo (ScriptVPX): {"max", "ogni_ms"}
var _bb := PackedFloat32Array()         # riquadri degli oggetti, 6 numeri ciascuno (più veloce da controllare)
var _nc := U.Coll.new()                 # evento di prova riusato (VPX ne crea uno nuovo: stesso risultato)
## MOTORE C++ COMPLETO (29/11, piano «MONDO C++»): classe «MotoreVPX» (motore_cpp/src/motore_vpx.cpp) = tutto il ciclo
## da 1 ms con le classi ORIGINALI di VPX (pallina, palette, urti, kd-tree). Si usa SOLO se TUTTI i pezzi del tavolo
## sono in C++ (mai metà e metà); altrimenti tutto resta qui in GDScript. MOTORE_VPX_MONDO=0 lo spegne.
## Le palline e le palette di GDScript restano come «specchi»: il gioco legge e scrive quelle, il mondo si allinea.
var mondo = null
var perche_gdscript := ""               # primo pezzo non ancora in C++ (vuoto = mondo C++ in uso)
var _parti_mondo := {}                  # "nome|genere" → id della parte nel mondo
var _genere_di := {}                    # nome del pezzo (minuscolo) → genere della sua parte (ordine di costruzione)
var _info_parte: Array = []             # id → [nome, genere]
var _parti_per_nome := {}               # nome (minuscolo) → [id]
var _dati_bumper := {}                  # id della parte nel mondo → [forza, soglia, evento] che il mondo ha adesso
## G2c (18/12/2026): proprietà dei pezzi bumper/sensore dalla cottura (elementi[].proprieta): servono ai dati delle
## animazioni di VUPIICS (Bumper::UpdateAnimation/UpdateSkirt, Trigger::UpdateAnimation) del mondo C++.
var proprieta_anim := {}
var _id_mondo := {}                     # PallaVPX → id nel mondo
var _palla_mondo := {}                  # id nel mondo → PallaVPX
var _letto := {}                        # PallaVPX → [pos, vel, angmom, presa] letti dal mondo (per vedere cosa cambia il gioco)
var _letto_pal: Array = []              # palette: [angolo, velocità, momento] letti
var _limiti_inviati := false
## Specchi del mondo C++: _da_spingere = il mondo è indietro (lo script o il gioco hanno cambiato gli specchi);
## _specchi_vecchi = dopo l'ultimo passo gli specchi non sono stati riletti; _evento_nel_passo = il mondo C++ ha
## chiamato _evento_mondo in questo passo (lo script può aver reagito).
var _da_spingere := true
var _specchi_vecchi := false
## F14: messo da script_tavolo_vpx: durante un urto con il giro che continua gli specchi si copiano solo se GDScript li chiede.
var specchi_a_richiesta := false
var _evento_nel_passo := false
static var solo_gdscript := false        # prove: costruisce il prossimo motore senza mondo C++ (confronto)

var _chiusa := false

## F22 (20/12/2026): registro debole delle FisicaVPX vive. All'uscita del processo (root.tree_exiting) si chiama
## chiudi() su quelle rimaste: rompe i cicli di riferimenti (FisicaVPX ↔ palline/urti/pezzi) anche per chi usa il
## motore senza un TavoloVPX (banco, prove). I WeakRef non tengono in vita nessuno.
static var _vive: Array = []
static var _agganciato := false

static func _chiudi_rimaste() -> void:
	for w in _vive:
		var f = w.get_ref() if w != null else null
		if f != null:
			f.chiudi()
	_vive.clear()

static func _registra_viva(f) -> void:
	if _vive.size() > 256:
		_vive = _vive.filter(func(w): return w != null and w.get_ref() != null)
	_vive.append(weakref(f))
	if not _agganciato:
		var sc := Engine.get_main_loop() as SceneTree
		if sc != null and sc.root != null:
			_agganciato = true
			sc.root.tree_exited.connect(func(): _chiudi_rimaste())

func _init(seme := 0) -> void:
	_rng.seed = seme
	_registra_viva(self)

func rand_01() -> float:
	return _rng.randf()

func rand_m11() -> float:
	return _rng.randf() * 2.0 - 1.0

## C7: i dati del materiale `nome` della cottura ({} se non c'è). Come `PinTable::GetMaterial` di VPX
## (parts/pintable.cpp 5173-5197, utils/hash.h 49-56) il nome si cerca senza distinzione maiuscole/minuscole: lo
## script può scrivere il nome in minuscolo. Qui, a differenza di VPX (che per un nome vuoto o mancante dà il
## materiale «dummy» con tutti 0), si restituisce {} e chi lo applica decide (vedi il rapporto C7-C9).
func materiale(nome: String) -> Dictionary:
	if materiali.has(nome):
		return materiali[nome]
	var n := nome.to_lower()
	for k in materiali:
		if str(k).to_lower() == n:
			return materiali[k]
	return {}

## valore: la velocità di FireVoidEventParm (Collide, LimitEOS, LimitBOS); 0 per gli eventi senza parametro
func evento(tipo: String, parte: String, palla, valore := 0.0) -> void:
	eventi.append([tipo, parte, palla])
	if not regole_pezzi.is_empty():
		var q := ("unhit:" if tipo == "esce" else "hit:") + parte.to_lower()
		if tipo in ["entra", "esce", "colpito"] and regole_pezzi.has(q):
			# lo script del tavolo gira subito, dentro il passo fisico (come gli eventi di VPX)
			for r in regole_pezzi[q]:
				match str(r["cosa"]):
					"solido":
						_solido_regola(str(r["pezzo"]), bool(r["valore"]))
						_ritorna(r, not bool(r["valore"]))
					"bersaglio":
						# «IsDropped» di un bersaglio: si abbassa come in VPX (HitTarget::put_IsDropped): non è solo la
						# collisione spenta, il bersaglio scende e smette di fermare la pallina (BersagliVPX)
						var bz = bersaglio(r["pezzo"])
						if bz:
							bz.imposta_giu(bool(r["valore"]))
							_ritorna(r, not bool(r["valore"]))
					_:
						var g = pezzo(r["pezzo"])
						if g and g.has_method("apri"):
							g.apri(r["valore"])
	if ascolta_eventi.is_valid():
		ascolta_eventi.call(tipo, parte, palla, valore)

## G6 (a-2): programma il ritorno di una regola a tempo («per_ms») sul tempo della FISICA, senza timer di Godot.
func _ritorna(r: Dictionary, valore: bool) -> void:
	var d := int(r.get("per_ms", 0))
	if d > 0:
		_ritorni.append([tempo_ms + d, str(r["cosa"]), str(r["pezzo"]), valore])

## G6 (a-2): regole dello script con una DURATA, ricavate da ScriptVPX.analizza → «stati_pezzi» (solo quelle che partono da
## un colpo: NOME_Hit/_UnHit). Stessa forma di «regole_pezzi», più «per_ms». Da chiamare dopo prepara(), come
## imposta_regole_pezzi. Le regole già presenti (le 3 di sempre) non si toccano: si aggiunge solo ciò che manca.
func imposta_stati_pezzi(lista: Array) -> void:
	for e in lista:
		if not e is Dictionary or str(e.get("aggancio", "")) != "colpo":
			continue
		var cosa := str(e.get("cosa", ""))
		if not cosa in ["solido", "abbassato"] or str(e.get("da_pezzo", "")) == "":
			continue
		if cosa == "abbassato" and int(e.get("per_ms", 0)) <= 0:
			continue        # «IsDropped» senza il rialzo riconosciuto: mezza regola, non si aggancia (B4)
		if bool(e.get("condizione", false)):
			continue        # cambio dentro un If/Select/For: il «se» non si legge, non si aggancia
		var v := bool(e.get("valore", true))
		# un bersaglio che si abbassa usa la sua discesa vera (BersagliVPX); un muro o una rampa accende/spegne la collisione
		var come := "solido"
		if cosa == "abbassato" and bersaglio(str(e.get("vpx", ""))) != null:
			come = "bersaglio"
		var r := {"quando": str(e.get("quando", "hit")), "da": str(e["da_pezzo"]), "pezzo": str(e.get("vpx", "")),
			"cosa": come, "valore": (v if come == "bersaglio" or cosa == "solido" else not v), "per_ms": int(e.get("per_ms", 0))}
		var k: String = str(r["quando"]) + ":" + str(r["da"]).to_lower()
		var c_e := false
		for x in regole_pezzi.get(k, []):
			if str(x.get("pezzo", "")).to_lower() == str(r["pezzo"]).to_lower() and str(x.get("cosa", "")) == "solido" \
					and bool(x.get("valore", false)) == bool(r["valore"]):
				c_e = true
				# se la regola di sempre non aveva la durata e questa la porta, la durata si aggiunge (non si tocca il resto)
				if int(x.get("per_ms", 0)) == 0 and int(r["per_ms"]) > 0:
					x["per_ms"] = int(r["per_ms"])
				break
		if c_e:
			continue
		if not regole_pezzi.has(k):
			regole_pezzi[k] = []
		regole_pezzi[k].append(r)

## Ritorni delle regole a tempo scaduti (chiamata a ogni millisecondo di fisica).
func _ritorni_passo() -> void:
	var i := _ritorni.size() - 1
	while i >= 0:
		if tempo_ms >= int(_ritorni[i][0]):
			if str(_ritorni[i][1]) == "bersaglio":
				var bz = bersaglio(str(_ritorni[i][2]))
				if bz:
					bz.imposta_giu(bool(_ritorni[i][3]))
			else:
				_solido_regola(str(_ritorni[i][2]), bool(_ritorni[i][3]))
			_ritorni.remove_at(i)
		i -= 1

## G6-F: la collisione cambiata da una REGOLA dello script. È la stessa `solido` di «PEZZO.Collidable = v», ma qui si
## annota anche cosa è cambiato: le regole girano dentro la fisica, e il gioco (TavoloVPX) deve poter sapere lo stato
## vero del pezzo senza riscriverlo nel motore. L'elenco si svuota quando il gioco l'ha letto.
func _solido_regola(nome: String, v: bool) -> void:
	solido(nome, v)
	scritture[nome.to_lower()] = v

## Millisecondi al prossimo ritorno (grande se non ce ne sono): serve al mondo C++ per avanzare a pezzi.
func _prossimo_ritorno() -> int:
	var m := 1 << 30
	for r in _ritorni:
		m = mini(m, int(r[0]))
	return m

## Regole dello script (ScriptVPX.analizza → «regole_pezzi»): da chiamare dopo prepara()
func imposta_regole_pezzi(lista: Array) -> void:
	regole_pezzi = {}
	for r in lista:
		var k: String = str(r["quando"]) + ":" + str(r["da"]).to_lower()
		if not regole_pezzi.has(k):
			regole_pezzi[k] = []
		regole_pezzi[k].append(r)

## Script: Force, Threshold, HasHitEvent di un bumper a partita in corso (VUPIICS Bumper::put_*, parts/bumper.cpp 763-945:
## m_d letto a ogni urto da BumperHitCircle::Collide). `quale` = 0 forza, 1 soglia, 2 evento. Falso se il bumper non c'è.
func imposta_bumper(nome: String, quale: int, valore) -> bool:
	var trovato := false
	if mondo != null:
		for pid in _parti_per_nome.get(nome.to_lower(), []):
			if _dati_bumper.has(pid):
				var d: Array = _dati_bumper[pid]
				d[quale] = valore
				mondo.dati_bumper(pid, d[0], d[1], d[2])
				trovato = true
	for u in _per_parte.get(nome.to_lower(), []):
		if u is U.BumperHitCircle:
			match quale:
				0: u.forza = float(valore)
				1: u.soglia = float(valore)
				2: u.con_evento = bool(valore)
			trovato = true
	return trovato

## Script: PEZZO.Collidable = v (tutti gli oggetti d'urto del pezzo, anche quelli mobili)
func solido(nome: String, v: bool) -> void:
	if mondo != null:
		for pid in _parti_per_nome.get(nome.to_lower(), []):
			mondo.solido(pid, v)
	for u in _per_parte.get(nome.to_lower(), []):
		u.enabled = v
		sincronizza(u)
	for m in mobili:
		if m.parte.to_lower() == nome.to_lower():
			m.enabled = v

## Stato «attivo» di una forma nella parte C++ (acceso e non bersaglio abbattuto): da chiamare quando cambia
func sincronizza(u) -> void:
	if nativo != null and u.indice_nativo >= 0:
		nativo.imposta_attivo(u.indice_nativo, u.enabled and not (u.bersaglio != null and u.bersaglio.is_dropped))

func sincronizza_parte(nome: String) -> void:
	for u in _per_parte.get(nome.to_lower(), []):
		sincronizza(u)

## Forma che la parte C++ sa provare (stesse funzioni di urti_vpx.gd), -1 = resta in GDScript (sensori, buche…)
static func forma_nativa(u) -> int:
	if u is U.TriggerLineSeg or u is U.TriggerHitCircle or u is BucaVPX or u.tipo_obj >= U.Tipo.TRIGGER:
		return -1
	if u is U.HitLine3D:
		return 3
	if u is U.HitLineZ:
		return 2
	if u is U.LineSeg:
		return 0
	if u is U.HitCircle:
		return 1
	if u is U.HitPoint:
		return 4
	if u is U.HitTriangle:
		return 5
	if u is U.Hit3DPoly:
		return 6
	return -1

func _prepara_nativo() -> void:
	nativo = null
	_nat_urti = []
	if OS.has_environment("MOTORE_VPX_SOLO_GDSCRIPT") or not ClassDB.class_exists("StaticiVPX"):
		return
	nativo = ClassDB.instantiate("StaticiVPX")
	nativo.imposta_profilo109(profilo == U.Profilo.V10_9)
	var resto: Array = []
	for u in urti:
		var fm := forma_nativa(u)
		var i := -1
		match fm:
			0: i = nativo.aggiungi_linea(u.v1, u.v2, u.bb_min.z, u.bb_max.z, u.tipo_obj, u.ball_radius_end_tolerance)
			1: i = nativo.aggiungi_cerchio(u.center, u.radius, u.bb_min.z, u.bb_max.z, u.tipo_obj)
			2: i = nativo.aggiungi_linea_z(u.xy, u.zlow, u.zhigh, u.tipo_obj)
			3:
				i = nativo.aggiungi_linea_3d(u.m, u.xy, u.zlow, u.zhigh, u.bb_min, u.bb_max, u.tipo_obj)
				if nativo.has_method("estremi_linea_3d"):
					nativo.estremi_linea_3d(i, u.a3, u.b3)
			4: i = nativo.aggiungi_punto(u.p, u.tipo_obj)
			5: i = nativo.aggiungi_triangolo(u.v[0], u.v[1], u.v[2], u.normal, u.tipo_obj)
			6: i = nativo.aggiungi_poligono(u.pts, u.normal, u.tipo_obj)
		if i < 0:
			resto.append(u)
			continue
		u.indice_nativo = i
		_nat_urti.append(u)
	urti = resto
	nativo.prepara(CELLA)
	for u in _nat_urti:
		sincronizza(u)

# ------------------------------------------------------------------------------------------------- costruzione
func aggiungi(u: U.Urto) -> void:
	u.fisica = self
	u.ordine = ordine_corrente
	urti.append(u)

func aggiungi_mobile(m) -> void:
	m.fisica = self
	m.ordine = ordine_corrente
	if "base" in m and m.base:
		m.base.fisica = self
	mobili.append(m)

## Spinner o cancelletto per nome del pezzo VPX (null se non c'è)
func pezzo(nome: String):
	for p in spinner + cancelli:
		if p.parte == nome:
			return p
	return null

## Paletta per nome del pezzo VPX (null se non c'è)
## bersaglio per nome (IsDropped dello script: bersaglio(n).imposta_giu(true/false)), null se non c'è
func bersaglio(nome: String):
	return bersagli.get(nome.to_lower())

## buca (kicker) per nome, null se non c'è
func buca(nome: String):
	for k in buche:
		if k.parte.to_lower() == nome.to_lower():
			return k
	return null

func paletta(nome: String):
	for p in palette:
		if p.parte == nome:
			return p
	return null

## S2c2b1: vero se il pezzo ha forme d'urto nel motore (GDScript o mondo C++). Serve allo script per accorgersi di un
## pezzo senza fisica invece di comandare a vuoto.
func ha_parte(nome: String) -> bool:
	var k := nome.to_lower()
	return _per_parte.has(k) or _parti_per_nome.has(k)

## S2c2b1: RotateToEnd/RotateToStart dello script (Flipper::RotateToEnd/Start: SetSolenoidState del FlipperMover).
## Come `azione_mondo` per cancelli e molla: oltre allo stato della PalettaVPX lo scrive subito nel mondo C++.
func premi_paletta(p, su: bool) -> void:
	if p == null:
		return
	p.premi(su)
	if mondo != null:
		var i := palette.find(p)
		if i >= 0:
			mondo.premi(i, su)

## P1f: scrittura di una proprietà fisica di una paletta dallo script (Flipper::put_* di VUPIICS). Aggiorna la
## PalettaVPX (motore GDScript) e, se c'è il mondo C++, la paletta del mondo con la stessa put_, poi riallinea la
## PalettaVPX al valore che il mondo ha davvero (es. Friction negativa clampata, Return saturato, OverridePhysics).
func imposta_paletta(p, chiave: String, valore: float) -> void:
	if p == null:
		return
	if mondo != null:
		var i := palette.find(p)
		if i >= 0:
			if mondo.imposta_paletta(i, chiave, valore):
				var vero: float = mondo.leggi_paletta_proprieta(i, chiave)
				if not is_nan(vero):
					p.imposta_proprieta(chiave, vero)
				return
	p.imposta_proprieta(chiave, valore)

## P1f: lettura di una proprietà fisica di una paletta (Flipper::get_* di VUPIICS): dal mondo C++ se c'è, altrimenti
## dalla PalettaVPX. null se la chiave non è una proprietà fisica della paletta.
func leggi_paletta_proprieta(p, chiave: String) -> Variant:
	if p == null:
		return null
	if mondo != null:
		var i := palette.find(p)
		if i >= 0:
			var v: float = mondo.leggi_paletta_proprieta(i, chiave)
			if not is_nan(v):
				return bool(v != 0.0) if chiave == "enabled" else v
	return p.leggi_proprieta(chiave)

## Prepara la griglia: va chiamata dopo aver aggiunto gli oggetti statici
func prepara() -> void:
	if _prepara_mondo():
		return
	_prepara_nativo()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for u in urti:
		lo = lo.min(Vector2(u.bb_min.x, u.bb_min.y))
		hi = hi.max(Vector2(u.bb_max.x, u.bb_max.y))
	if lo.x == INF:
		lo = Vector2.ZERO
		hi = Vector2(1000, 2000)
	_min = lo - Vector2(CELLA, CELLA)
	_nx = int((hi.x - _min.x) / CELLA) + 2
	_ny = int((hi.y - _min.y) / CELLA) + 2
	_celle = []
	_celle.resize(_nx * _ny)
	for i in _celle.size():
		_celle[i] = []
	_per_parte = {}
	_bb = PackedFloat32Array()
	_bb.resize(urti.size() * 6)
	for k in urti.size():
		var u = urti[k]
		_bb[k * 6] = u.bb_min.x; _bb[k * 6 + 1] = u.bb_min.y; _bb[k * 6 + 2] = u.bb_min.z
		_bb[k * 6 + 3] = u.bb_max.x; _bb[k * 6 + 4] = u.bb_max.y; _bb[k * 6 + 5] = u.bb_max.z
		if u.parte != "":
			var kp: String = u.parte.to_lower()
			if not _per_parte.has(kp):
				_per_parte[kp] = []
			_per_parte[kp].append(u)
		# anche i pezzi spenti stanno nella griglia: lo script li può riaccendere (Collidable = 1)
		var x0 := clampi(int((u.bb_min.x - _min.x) / CELLA), 0, _nx - 1)
		var x1 := clampi(int((u.bb_max.x - _min.x) / CELLA), 0, _nx - 1)
		var y0 := clampi(int((u.bb_min.y - _min.y) / CELLA), 0, _ny - 1)
		var y1 := clampi(int((u.bb_max.y - _min.y) / CELLA), 0, _ny - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				_celle[y * _nx + x].append(k)
	for u in _nat_urti:
		if u.parte != "":
			var kn: String = u.parte.to_lower()
			if not _per_parte.has(kn):
				_per_parte[kn] = []
			_per_parte[kn].append(u)
	for i in _celle.size():
		_celle[i] = PackedInt32Array(_celle[i])
	_timbro = PackedInt32Array()
	_timbro.resize(urti.size())

## massa < 0: usa la massa della pallina letta dalla cottura (massa_pallina, 1.0 se la cottura non ce l'ha).
func nuova_pallina(p: Vector3, v := Vector3.ZERO, raggio := 25.0, massa := -1.0) -> PallaVPX:
	var b := PallaVPX.new()
	b.fisica = self
	b.pos = p
	b.vel = v
	b.radius = raggio
	b.mass = massa if massa >= 0.0 else massa_pallina
	b.id = _prossimo_id
	_prossimo_id += 1
	palline.append(b)
	return b

func togli_pallina(b) -> void:
	palline.erase(b)
	# Riferimenti circolari (memoria): la pallina tiene `fisica` e `coll.palla = self`. Se restano, Godot non libera
	# più la pallina (i RefCounted in ciclo non vengono liberati). La fisica la toglie dalle sue parti qui; le
	# mappe del mondo C++ (_id_mondo/_palla_mondo/_letto) le pulisce _allinea_palline al passo dopo (deve ancora
	# chiamare mondo.togli_palla).
	if b != null:
		b.coll.palla = null
		b.coll.obj = null
		b.vol_objs.clear()
		b.fisica = null

## S2c2a: porta subito nel mondo C++ le palline scritte dallo script (stesso allineamento dell'inizio del passo fisico).
func allinea_palline() -> void:
	if mondo != null:
		_allinea_palline()

# ------------------------------------------------------------------------------------------------- passo
## Avanza di n millisecondi (passi fissi di VPX)
func avanza_ms(n := 1) -> void:
	if mondo != null:
		_avanza_mondo(n)
		return
	for _i in n:
		_ritorni_passo()          # G6 (a-2): regole a tempo scadute (tempo della fisica, non di Godot)
		# timer del tavolo: in VPX scattano all'inizio del passo, prima di velocità e urti (FireTimers)
		for lv in limiti_velocita:
			if (tempo_ms + 1) % int(lv["ogni_ms"]) == 0:
				_limita(float(lv["max"]))
		for m in mobili:
			m.update_velocities()
		for b in palline:
			b.update_velocities()
		simula_ciclo(U.PHYS_FACTOR)
		tempo_ms += 1
		for bz in bersagli.values():
			bz.aggiorna(1.0)
		for b in palline:
			b.on_physic_step(tempo_ms)

## Limitatore di velocità dello script (codice nostro, stesso effetto): se |vx| o |vy| supera il massimo la velocità
## si riduce in proporzione; vale solo se vx (arrotondata) e vy non sono zero, come la condizione dello script
func _limita(mx: float) -> void:
	for b in palline:
		if roundi(b.vel.x) != 0 and b.vel.y != 0.0:
			var fx := absf(mx / b.vel.x)
			var fy := absf(mx / b.vel.y)
			if fx < 1.0:
				b.vel.x *= fx
				b.vel.y *= fx
			if fy < 1.0:
				b.vel.x *= fy
				b.vel.y *= fy

func _do_hit_test(b, u, c: U.Coll) -> void:
	if u.bersaglio != null and u.bersaglio.is_dropped:
		return                     # DoHitTest di VPX: i pezzi di un bersaglio abbattuto non si provano
	var nc := _nc
	nc.is_contact = false
	nc.hitflag = false
	nc.hitdistance = 0.0
	nc.hit_org_normalvelocity = 0.0
	nc.hitvel = Vector2.ZERO
	var t: float = u.hit_test(b, c.hittime, nc)
	if _traccia_urti and t >= 0.0 and t <= c.hittime and tempo_ms == int(OS.get_environment("TRACCIA_URTI")):
		print("    candidato t %.6f %s n %s contatto %s" % [t, str(u.get("parte")), nc.hitnormal, nc.is_contact])
	if t >= 0.0 and t <= c.hittime:
		nc.palla = b
		nc.obj = u
		nc.hittime = t
		if not nc.is_contact or not _registra(nc.copia()):
			c.palla = b; c.obj = u; c.hittime = t; c.hitdistance = nc.hitdistance; c.hitnormal = nc.hitnormal
			c.hit_org_normalvelocity = nc.hit_org_normalvelocity; c.is_contact = nc.is_contact; c.hitflag = nc.hitflag
			c.hitvel = nc.hitvel

func _registra(nc: U.Coll) -> bool:
	if _registra_contatti:
		_contatti.append(nc)
		return true
	return false

func _prova_statici(b) -> void:
	if nativo != null:
		_prova_nativi(b)
	_giro += 1
	var bmin: Vector3 = b.bb_min
	var bmax: Vector3 = b.bb_max
	var x0 := clampi(int((bmin.x - _min.x) / CELLA), 0, _nx - 1)
	var x1 := clampi(int((bmax.x - _min.x) / CELLA), 0, _nx - 1)
	var y0 := clampi(int((bmin.y - _min.y) / CELLA), 0, _ny - 1)
	var y1 := clampi(int((bmax.y - _min.y) / CELLA), 0, _ny - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			for k in _celle[y * _nx + x]:
				if _timbro[k] == _giro:
					continue
				_timbro[k] = _giro
				var o: int = k * 6
				if _bb[o + 3] < bmin.x or _bb[o] > bmax.x or _bb[o + 4] < bmin.y or _bb[o + 1] > bmax.y or _bb[o + 5] < bmin.z or _bb[o + 2] > bmax.z:
					continue
				var uk = urti[k]
				if not uk.enabled:
					continue
				conta_test += 1
				_do_hit_test(b, uk, b.coll)

## Forme fisse nella parte C++: stesso ordine e stesse regole di _do_hit_test (contatti registrati, urto più vicino)
func _prova_nativi(b) -> void:
	var r: PackedFloat64Array = nativo.prova(b.pos, b.vel, b.radius, b.bb_min, b.bb_max, b.coll.hittime, _registra_contatti)
	var cn: int = nativo.conta_test()
	conta_test += cn - _nat_conta
	_nat_conta = cn
	var n := int(r[0])
	for j in n:
		var o := 1 + j * 9
		var u = _nat_urti[int(r[o])]
		if r[o + 8] > 0.5:
			var nc := U.Coll.new()
			nc.palla = b; nc.obj = u; nc.hittime = r[o + 1]; nc.hitdistance = r[o + 2]
			nc.hitnormal = Vector3(r[o + 3], r[o + 4], r[o + 5]); nc.hit_org_normalvelocity = r[o + 6]; nc.is_contact = true
			_contatti.append(nc)
		else:
			var c: U.Coll = b.coll
			c.palla = b; c.obj = u; c.hittime = r[o + 1]; c.hitdistance = r[o + 2]
			c.hitnormal = Vector3(r[o + 3], r[o + 4], r[o + 5]); c.hit_org_normalvelocity = r[o + 6]
			c.is_contact = r[o + 7] > 0.5; c.hitflag = false; c.hitvel = Vector2.ZERO

func _prova_dinamici(b) -> void:
	for m in mobili:
		if m.has_method("hit_test"):
			if m.tipo_obj != U.Tipo.FLIPPER and (m.bb_max.x < b.bb_min.x or m.bb_min.x > b.bb_max.x or m.bb_max.y < b.bb_min.y or m.bb_min.y > b.bb_max.y or m.bb_max.z < b.bb_min.z or m.bb_min.z > b.bb_max.z):
				continue    # come il quadtree di VPX: solo i pezzi il cui riquadro tocca quello della pallina
			_do_hit_test(b, m, b.coll)
	for o in palline:
		if o != b and not (o.bb_max.x < b.bb_min.x or o.bb_min.x > b.bb_max.x or o.bb_max.y < b.bb_min.y or o.bb_min.y > b.bb_max.y):
			_do_hit_test(b, o, b.coll)

## PhysicsSimulateCycle
func simula_ciclo(dtime: float) -> void:
	var static_cnts := U.STATICCNTS
	for b in palline:
		b.calc_bbox()
	var giri := 0
	while dtime > 0.0:
		giri += 1
		conta_giri += 1
		if giri > 30 and OS.has_environment("BANCO_TRACCIA"):
			for bb in palline:
				print("  giro ", giri, " dt ", dtime, " obj ", (bb.coll.obj.get_script().get_global_name() if bb.coll.obj else "-"), " ", (bb.coll.obj.parte if bb.coll.obj else ""), " t ", bb.coll.hittime, " d ", bb.coll.hitdistance, " pos ", bb.pos, " vel ", bb.vel)
		if giri > 1000:
			# sicurezza (non in VPX, che fa lo stesso con il limite di tempo per fotogramma): mai bloccare il gioco
			push_warning("FisicaVPX: ciclo senza fine a %d ms" % tempo_ms)
			break
		var hittime := dtime
		for f in palette:
			var fh: float = f.tempo_al_fermo()
			if fh > 0.0 and fh <= hittime:
				hittime = fh
		_registra_contatti = true
		_contatti.clear()
		for b in palline:
			if b.locked_in_kicker:
				continue
			b.coll.hittime = hittime
			b.coll.obj = null
			if piano_implicito:
				_do_hit_test(b, piano, b.coll)
			_do_hit_test(b, vetro, b.coll)
			if rand_01() < 0.5:
				_prova_dinamici(b)
				_prova_statici(b)
			else:
				_prova_statici(b)
				_prova_dinamici(b)
			var htz: float = b.coll.hittime
			if htz < 0.0:
				b.coll.obj = null
			if b.coll.obj and htz <= hittime:
				hittime = htz
				if hittime < U.STATICTIME:
					static_cnts -= 1
					if static_cnts < 0:
						static_cnts = 0
						hittime = U.STATICTIME
		_registra_contatti = false
		if hittime > U.STATICTIME:
			static_cnts = U.STATICCNTS
		for m in mobili:
			m.update_displacements(hittime)
		for b in palline:
			b.update_displacements(hittime)
		var i := 0
		while i < palline.size():
			var b = palline[i]
			if b.coll.obj and b.coll.hittime <= hittime:
				var o = b.coll.obj
				if _traccia_urti:
					print("  URTO ms %d t %.4f %s %s n %s d %.4f vel prima %s" % [tempo_ms, b.coll.hittime, o.get_script().get_global_name() if o.get_script() else "", str(o.get("parte")) if o.get("parte") != null else "", b.coll.hitnormal, b.coll.hitdistance, b.vel])
				o.collide(b.coll)
				b.coll.obj = null
				if i >= palline.size() or palline[i] != b:
					continue
			i += 1
		# contatti
		if profilo == U.Profilo.V10_9:
			for b in palline:
				b.contact_delta_v = Vector3.ZERO
			var avanti := rand_01() < 0.5
			for passo in 2:
				for k in _contatti.size():
					var ct: U.Coll = _contatti[k if avanti else _contatti.size() - 1 - k]
					if (ct.obj.tipo_obj == U.Tipo.BALL) == (passo == 0):
						ct.obj.contact(ct, hittime)
		else:
			if rand_01() < 0.5:
				for ct in _contatti:
					ct.obj.contact(ct, hittime)
			else:
				for k in range(_contatti.size() - 1, -1, -1):
					_contatti[k].obj.contact(_contatti[k], hittime)
		_contatti.clear()
		_spin_hack()
		dtime -= hittime
		scambia_palline = not scambia_palline

## C_BALL_SPIN_HACK di VPX: frena la rotazione delle palline quasi ferme
func _spin_hack() -> void:
	for b in palline:
		if b.coll.hitdistance >= U.PHYS_TOUCH:
			continue
		var o0 = b.old_position(tempo_ms - 90)
		if o0 == null:
			continue
		var o1 = b.old_position(tempo_ms - 80)
		if o1 == null:
			continue
		var d0: Vector3 = o0 - b.pos
		var d1: Vector3 = o1 - b.pos
		var mag := d0.x * d0.x + d0.y * d0.y
		var mag2 := d1.x * d1.x + d1.y * d1.y
		var th: float = (b.angmom.x * b.angmom.x + b.angmom.y * b.angmom.y) / maxf(mag, mag2)
		if not U.non_valido(th) and th > 666.0:
			b.angmom *= clampf(1.0 - (th - 666.0) / 10000.0, 0.23, 1.0)

# ------------------------------------------------------------------------------------------------- mondo C++
const G_GENERICO := 0
const G_BUMPER := 1
const G_SENSORE := 2
const G_BERSAGLIO := 3
const G_PALETTA := 4
const G_MURO := 7
const G_SPINNER := 5
const G_CANCELLO := 6
const G_MOLLA := 8
const G_BUCA := 9
var _buche_mondo := {}                  # BucaVPX → id nel mondo
var _bersagli_mondo: Array = []         # [Bersaglio, id nel mondo]
var _letto_bz := {}
var _id_statico := {}                   # forma fissa GDScript → id nel mondo (muro del senso unico dei cancelletti)
var _mobili_mondo: Array = []           # [pezzo GDScript, id nel mondo] di spinner, cancelletti, molle
var _letto_mob := {}                    # pezzo → stato letto dal mondo
var _crudo_mob := {}                    # id → ultimi numeri letti dal mondo: se uguali non si ricopia
var _crudo_bz := {}
## F12 (01/01/2027): il motore C++ dice con una chiamata sola quali pezzi mobili, bersagli e buche sono cambiati;
## GDScript rilegge solo quelli. Interruttore: --senza_specchi_cpp riporta alla rilettura di tutti.
## Rimedio se un bersaglio o una buca sembra «indietro»: avviare con --senza_specchi_cpp (o richiamare _prepara_specchi_veloci).
var specchi_veloci := not Parametri.argomenti.has("senza_specchi_cpp")
var _sv_mobili := PackedInt32Array()
var _sv_bersagli := PackedInt32Array()
var _sv_buche := PackedInt32Array()
var _sv_buche_k: Array = []
var _sv_pronti := false

## Perché il tavolo non può andare tutto in C++ ("" = può). Codice nostro.
func _mondo_impossibile() -> String:
	if solo_gdscript or OS.has_environment("MOTORE_VPX_SOLO_GDSCRIPT") or OS.get_environment("MOTORE_VPX_MONDO") == "0":
		return "spento (variabile d'ambiente)"
	if not ClassDB.class_exists("MotoreVPX"):
		return "libreria C++ assente"
	for m in mobili:
		if not (m is PalettaVPX or m is PezziVPX.SpinnerVPX or m is PezziVPX.CancelloVPX or m is PezziVPX.MollaVPX):
			return "pezzo mobile " + str(m.get_script().get_global_name())
	for u in urti:
		if u.tipo_obj == U.Tipo.KICKER and not u is BucaVPX:
			return "forma di una buca non rotonda"
		if _forma_mondo(u) < 0:
			return "forma " + str(u.get_script().get_global_name() if u.get_script() else "?")
	return ""

static func _forma_mondo(u) -> int:
	if u is BucaVPX: return 14
	if u is U.TriggerLineSeg: return 10
	if u is U.TriggerHitCircle: return 11
	if u is U.LineSegSlingshot: return 12
	if u is U.BumperHitCircle: return 13
	if u is U.Hit3DPoly and u.tipo_obj == U.Tipo.TRIGGER: return 6   # sensore a poligono (Hit3DPoly di VPX con eTrigger)
	return forma_nativa(u)

static func _mat(u) -> PackedFloat32Array:
	return PackedFloat32Array([u.elasticity, u.elasticity_falloff, u.friction, u.scatter, u.threshold,
		1.0 if u.fe else 0.0, 1.0 if u.enabled else 0.0])

func _parte_mondo(nome: String, genere: int) -> int:
	if nome == "":
		return -1
	if ordine_costruzione and _genere_di.has(nome.to_lower()):
		genere = _genere_di[nome.to_lower()]   # una parte per pezzo, come VPX (vedi _generi_dei_pezzi)
	var k := nome.to_lower() + "|" + str(genere)
	if _parti_mondo.has(k):
		return _parti_mondo[k]
	var pid: int = mondo.parte(genere)
	_parti_mondo[k] = pid
	_info_parte.append([nome, genere])
	if not _parti_per_nome.has(nome.to_lower()):
		_parti_per_nome[nome.to_lower()] = []
	_parti_per_nome[nome.to_lower()].append(pid)
	return pid

func _prepara_mondo() -> bool:
	mondo = null
	perche_gdscript = _mondo_impossibile()
	if perche_gdscript != "":
		return false
	mondo = ClassDB.instantiate("MotoreVPX")
	mondo.inizia(profilo == U.Profilo.V10_9)
	mondo.imposta_tavolo(gravita, pendenza_gradi, gravita_forza, ha_pendenza_forza, difficolta, hard_scatter, piano_implicito,
		nudge_time, physics_max_loops, override_physics_flipper)
	mondo.piano(piano.normal, piano.d, _mat(piano))
	mondo.vetro(vetro.normal, vetro.d, _mat(vetro))
	_id_statico = {}
	_letto_pal = []
	_mobili_mondo = []
	_sv_pronti = false
	_letto_mob = {}
	_crudo_mob = {}
	_genere_di = {}
	_dati_bumper = {}
	if ordine_costruzione:
		# 17/12/2026: stesso ordine di costruzione di VPX (forme e pezzi mobili mescolati come nella cottura), una parte
		# per pezzo, bordi veri del tavolo: il motore fa da sé i bordi del mobile, in fondo alla lista, come VPX.
		if bordi_tavolo.size() == 6:
			mondo.bordi_tavolo(bordi_tavolo)
		_genere_di = _generi_dei_pezzi()
		var sono_mobili := {}
		for mv in mobili:
			sono_mobili[mv] = true
		var coppie: Array = []
		for u in urti:
			if not u in bordi_mobile:
				coppie.append([u.ordine, coppie.size(), u])
		for mv in mobili:
			coppie.append([mv.ordine, coppie.size(), mv])
		coppie.sort()   # confronta [ordine, posto]: il posto è unico, quindi l'oggetto non si confronta mai (25/12: 5 volte più veloce)
		for c in coppie:
			if sono_mobili.has(c[2]):
				_mondo_mobile(c[2])
			else:
				_mondo_statico(c[2])
		# il muro del senso unico del cancello nasce DOPO il cancello (Gate::PhysicSetup): si collega adesso
		for mm in _mobili_mondo:
			if mm[0] is PezziVPX.CancelloVPX and mm[0].blockseg != null:
				mondo.muro_cancello(mm[1], _id_statico.get(mm[0].blockseg, -1))
		# bersagli: stato del pezzo (le forme sono già nel mondo, con la parte «bersaglio»)
		_bersagli_mondo = []
		_sv_pronti = false
		_letto_bz = {}
		_crudo_bz = {}
		for bz in bersagli.values():
			var bid: int = mondo.bersaglio(_parte_mondo(bz.parte, G_BERSAGLIO), PackedFloat32Array([bz.tipo,
				1.0 if bz.visibile else 0.0, 1.0 if bz.is_dropped else 0.0, bz.drop_speed, bz.raise_delay, 1.0 if bz.con_eventi else 0.0]))
			if bid >= 0:
				_bersagli_mondo.append([bz, bid])
				_leggi_bersaglio(bz, bid)
	else:
		for u in urti:
			_mondo_statico(u)
		# bersagli: stato del pezzo (le forme sono già nel mondo, con la parte «bersaglio»)
		_bersagli_mondo = []
		_sv_pronti = false
		_letto_bz = {}
		_crudo_bz = {}
		for bz in bersagli.values():
			var bid: int = mondo.bersaglio(_parte_mondo(bz.parte, G_BERSAGLIO), PackedFloat32Array([bz.tipo,
				1.0 if bz.visibile else 0.0, 1.0 if bz.is_dropped else 0.0, bz.drop_speed, bz.raise_delay, 1.0 if bz.con_eventi else 0.0]))
			if bid >= 0:
				_bersagli_mondo.append([bz, bid])
				_leggi_bersaglio(bz, bid)
		for mv in mobili:
			_mondo_mobile(mv)
	mondo.prepara()
	mondo.imposta_eventi(_evento_mondo)
	# le forme fisse ora sono nel mondo: nessuna prova in GDScript né in StaticiVPX.
	# 0.37 (02/12, MEM-001): le copie GDScript delle forme fisse (decine di migliaia di oggetti: ~100 MB sul tavolo pilota)
	# non servono più: il mondo C++ ha le sue, «solido()» usa le parti del mondo. Restano bersagli, buche e pezzi mobili.
	oggetti_statici = urti.size()
	urti = []
	_per_parte = {}
	_id_statico = {}
	return true

## Una forma fissa nel mondo C++ (vedi _prepara_mondo).
func _mondo_statico(u) -> void:
	var m := _mat(u)
	var sid := -1
	var gp := G_BERSAGLIO if u.tipo_obj == U.Tipo.HIT_TARGET else (G_SENSORE if u.tipo_obj == U.Tipo.TRIGGER else G_GENERICO)
	# G2c (18/12/2026): dati delle animazioni di VUPIICS per i sensori (m_radius, m_shape, m_animSpeed): la parte si
	# crea prima della sua forma, come i dati del bumper qui sotto.
	if u.tipo_obj == U.Tipo.TRIGGER and u.parte != "":
		var pt := _parte_mondo(u.parte, G_SENSORE)
		var ptp: Dictionary = proprieta_anim.get(u.parte.to_lower(), {})
		var tr_ra: float = float(ptp.get("Radius", float(u.radius) if u is U.HitCircle else 25.0))
		mondo.dati_trigger(pt, tr_ra, int(roundf(float(ptp.get("TriggerShape", 1)))), float(ptp.get("AnimSpeed", 1.0)))
	match _forma_mondo(u):
		0: sid = mondo.linea(_parte_mondo(u.parte, gp), u.tipo_obj, u.v1, u.v2, u.bb_min.z, u.bb_max.z, u.ball_radius_end_tolerance, m)
		1: sid = mondo.cerchio(_parte_mondo(u.parte, gp), u.tipo_obj, u.center, u.radius, u.bb_min.z, u.bb_max.z, m)
		2: sid = mondo.linea_z(_parte_mondo(u.parte, gp), u.tipo_obj, u.xy, u.zlow, u.zhigh, m)
		3: sid = mondo.linea_3d(_parte_mondo(u.parte, gp), u.tipo_obj, u.a3, u.b3, m)
		4: sid = mondo.punto(_parte_mondo(u.parte, gp), u.tipo_obj, u.p, m)
		5: sid = mondo.triangolo(_parte_mondo(u.parte, gp), u.tipo_obj, u.v[0], u.v[1], u.v[2], u.normal, m)
		6: sid = mondo.poligono(_parte_mondo(u.parte, gp), u.tipo_obj, u.pts, u.normal, m)
		10: sid = mondo.sensore_linea(_parte_mondo(u.parte, G_SENSORE), u.v1, u.v2, u.bb_min.z, u.bb_max.z, m)
		11: sid = mondo.sensore_cerchio(_parte_mondo(u.parte, G_SENSORE), u.center, u.radius, u.bb_min.z, u.bb_max.z, m)
		12:
			var pf := _parte_mondo(u.parte if u.parte != "" else "#fionda", G_MURO)
			mondo.dati_fionda(pf, u.soglia_fionda)
			sid = mondo.fionda(pf, u.v1, u.v2, u.bb_min.z, u.bb_max.z, u.forza, m)
		13:
			var nome_b: String = u.parte if u.parte != "" else "#bumper"
			var pb := _parte_mondo(nome_b, G_BUMPER)
			mondo.dati_bumper(pb, u.forza, u.soglia, u.con_evento)
			_dati_bumper[pb] = [u.forza, u.soglia, u.con_evento]
			# G2c (18/12/2026): m_vCenter, m_heightScale, m_ringSpeed, m_ringDropOffset, EnableSkirtAnimation
			# (elementi[].proprieta della cottura; se mancano i predefiniti di VPX, centro = quello dell'urto)
			var pbp: Dictionary = proprieta_anim.get(nome_b.to_lower(), {})
			mondo.dati_bumper_anim(pb, float(pbp.get("X", u.center.x)), float(pbp.get("Y", u.center.y)),
				float(pbp.get("HeightScale", 90.0)), float(pbp.get("RingSpeed", 0.5)),
				float(pbp.get("RingDropOffset", 0.0)), bool(pbp.get("EnableSkirtAnimation", true)))
			sid = mondo.bumper(pb, u.center, u.radius, u.bb_min.z, u.bb_max.z, m)
		14:
			var pk := _parte_mondo(u.parte if u.parte != "" else "#buca", G_BUCA)
			var kid: int = mondo.buca(pk, PackedFloat32Array([u.center.x, u.center.y, u.radius, u.bb_min.z, u.bb_max.z,
				u.hit_accuracy, u.scatter_gradi, 1.0 if u.fall_through else 0.0, 1.0 if u.legacy else 0.0,
				1.0 if u.enabled else 0.0]), m)
			if kid >= 0:
				_buche_mondo[u] = kid
				_sv_pronti = false
	if sid >= 0:
		_id_statico[u] = sid

## Un pezzo mobile nel mondo C++ (vedi _prepara_mondo): palette, spinner, cancelli e molle.
func _mondo_mobile(mv) -> void:
	if mv is PalettaVPX:
		var pv: PalettaVPX = mv
		var pp := _parte_mondo(pv.parte if pv.parte != "" else "#paletta", G_PALETTA)
		mondo.paletta(pp, PackedFloat32Array([pv.base.center.x, pv.base.center.y, pv.base.radius, pv.end_radius,
			pv.flipper_radius, pv.angle_start, pv.angle_end, pv.mass, pv.strength, pv.return_ratio, pv.ramp_up,
			pv.torque_damping, pv.torque_damping_angle, pv.elasticity, pv.elasticity_falloff, pv.friction,
			pv.scatter_gradi, pv.base.bb_min.z, pv.base.bb_max.z,
			pv.angle_start_gradi, pv.angle_end_gradi, float(pv.dati.get("raggio_min", 0.0)),
			float(pv.dati.get("altezza", 50.0)), float(int(pv.dati.get("override_physics", 0)))]), pv.enabled)
		_letto_pal.append([pv.angle_cur, pv.angle_speed, pv.angular_momentum])
		return
	var d: Dictionary = mv.dati
	var id := -1
	if mv is PezziVPX.SpinnerVPX:
		id = mondo.spinner(_parte_mondo(mv.parte if mv.parte != "" else "#spinner", G_SPINNER), PackedFloat32Array([
			float(d.get("X", 0.0)), float(d.get("Y", 0.0)), float(d.get("Length", 80.0)), float(d.get("Height", 60.0)),
			float(d.get("Rotation", 0.0)), float(d.get("AngleMin", 0.0)), float(d.get("AngleMax", 0.0)),
			float(d.get("Damping", 0.9879)), float(d.get("Elasticity", 0.3)), mv.base_z, 1.0]), _mat(mv))
	elif mv is PezziVPX.CancelloVPX:
		id = mondo.cancello(_parte_mondo(mv.parte if mv.parte != "" else "#cancello", G_CANCELLO), PackedFloat32Array([
			float(d.get("X", 0.0)), float(d.get("Y", 0.0)), float(d.get("Length", 100.0)), float(d.get("Height", 50.0)),
			float(d.get("Rotation", 0.0)), U.angtorad(float(d.get("CloseAngle", 0.0))), U.angtorad(float(d.get("OpenAngle", 90.0))),
			float(d.get("Damping", 0.985)), float(d.get("GravityFactor", 1.0)), mv.base_z,
			1.0 if bool(d.get("TwoWay", false)) else 0.0, 1.0 if mv.collidable else 0.0,
			float(int(d.get("DrawStyle", d.get("GateType", 1))))]), _id_statico.get(mv.blockseg, -1), _mat(mv))
	elif mv is PezziVPX.MollaVPX:
		var vx := float(d.get("X", 0.0))
		var vy := float(d.get("Y", 0.0))
		var w := float(d.get("Width", 25.0))
		var bx: Array = mv.box_urto
		# E12 Passo 7: tutti i campi del Plunger di VUPIICS (DatiMolla): fisica, geometria (larghezza/altezza/corsa),
		# tipo (disegno) e z_adjust (disegno); i predefiniti sono quelli di DefaultPropsPlunger.
		id = mondo.molla(_parte_mondo(mv.parte if mv.parte != "" else "#molla", G_MOLLA), PackedFloat32Array([
			vx - w, float(bx[4]) - 0.1, vx + w, float(bx[2]), vy - float(d.get("Stroke", 80.0)), vy,
			float(d.get("ScatterVelocity", 0.0)), float(d.get("ParkPosition", 0.5 / 3.0)), float(d.get("FireSpeed", 80.0)),
			float(d.get("MechStrength", 85.0)), float(d.get("MomentumXfer", 1.0)),
			1.0 if bool(d.get("AutoPlunger", false)) else 0.0, 1.0 if bool(d.get("MechPlunger", false)) else 0.0,
			float(d.get("PullSpeed", 5.0)),
			w, float(d.get("Height", 20.0)), float(d.get("Stroke", 80.0)), float(int(d.get("Type", d.get("DrawStyle", 1)))),
			float(d.get("ZAdjust", 0.0))]), _mat(mv))
	if id < 0:
		push_warning("FisicaVPX: pezzo mobile non creato nel motore C++: " + str(mv.parte))
		return
	_mobili_mondo.append([mv, id])
	_sv_pronti = false
	_leggi_mobile(mv, id)

## 17/12/2026 (ordine di costruzione): il genere della parte C++ di ogni pezzo, uno solo per nome come in VPX (una parte
## con tutte le sue forme): vince il pezzo mobile, poi buca, bumper, bersaglio, sensore, fionda; altrimenti generico.
func _generi_dei_pezzi() -> Dictionary:
	var forza := {G_GENERICO: 0, G_MURO: 1, G_SENSORE: 2, G_BERSAGLIO: 3, G_BUMPER: 4, G_BUCA: 5,
		G_PALETTA: 6, G_SPINNER: 6, G_CANCELLO: 6, G_MOLLA: 6}
	var g := {}
	var metti := func(nome: String, ge: int) -> void:
		if nome == "":
			return
		var k := nome.to_lower()
		if not g.has(k) or int(forza[ge]) > int(forza[g[k]]):
			g[k] = ge
	for u in urti:
		if u in bordi_mobile:
			continue
		match _forma_mondo(u):
			10, 11: metti.call(u.parte, G_SENSORE)
			12: metti.call(u.parte if u.parte != "" else "#fionda", G_MURO)
			13: metti.call(u.parte if u.parte != "" else "#bumper", G_BUMPER)
			14: metti.call(u.parte if u.parte != "" else "#buca", G_BUCA)
			_: metti.call(u.parte, G_BERSAGLIO if u.tipo_obj == U.Tipo.HIT_TARGET else (G_SENSORE if u.tipo_obj == U.Tipo.TRIGGER else G_GENERICO))
	for mv in mobili:
		if mv is PalettaVPX:
			metti.call(mv.parte if mv.parte != "" else "#paletta", G_PALETTA)
		elif mv is PezziVPX.SpinnerVPX:
			metti.call(mv.parte if mv.parte != "" else "#spinner", G_SPINNER)
		elif mv is PezziVPX.CancelloVPX:
			metti.call(mv.parte if mv.parte != "" else "#cancello", G_CANCELLO)
		elif mv is PezziVPX.MollaVPX:
			metti.call(mv.parte if mv.parte != "" else "#molla", G_MOLLA)
	return g

## evento dal codice VPX (dentro il passo, come in VPX): diventa l'evento del gioco con il nome del pezzo
func _evento_mondo(pid: int, dispid: int, palla_id: int, valore: float) -> void:
	_evento_nel_passo = true
	if _specchi_vecchi and not specchi_a_richiesta:
		_leggi_specchi()              # l'evento legge lo stato vivo, come in VUPIICS (se non a richiesta)
	var b = _palla_mondo.get(palla_id)
	if b != null:
		_leggi_palla(b, palla_id)
	if dispid == 100:
		altra_palla = _palla_mondo.get(pid)      # qui «pid» è la seconda pallina (mondo_vpx.cpp palline_urto)
		if altra_palla != null:
			_leggi_palla(altra_palla, pid)
		evento("palline", "", b, valore)
		altra_palla = null
		return
	if pid < 0 or pid >= _info_parte.size():
		return
	var nome: String = _info_parte[pid][0]
	var genere: int = _info_parte[pid][1]
	if nome.begins_with("#"):
		nome = ""
	match dispid:
		3:  # LimitEvents_EOS (spinner, cancelletto, molla)
			if genere != G_PALETTA:
				evento("fine_corsa", nome, null, valore)
		4:  # LimitEvents_BOS
			if genere != G_PALETTA:
				evento("a_riposo", nome, null, valore)
		5:  # SpinnerEvents_Spin
			evento("giro", nome, null)
		6:  # TargetEvents_Dropped
			_aggiorna_bersagli()
			evento("abbattuto", nome, null)
		7:  # TargetEvents_Raised
			_aggiorna_bersagli()
			evento("rialzato", nome, null)
		1:
			if genere == G_SENSORE or genere == G_BUCA:
				if genere == G_BUCA:
					_aggiorna_buche()
				evento("entra", nome, b)
			elif genere == G_PALETTA:
				evento("paletta", nome, b)
			else:
				evento("colpito", nome, b)
		2:
			if genere == G_BUCA:
				_aggiorna_buche()
			evento("esce", nome, b)
		8:
			evento("fionda", nome, b)
		9:  # VPX: urto con la paletta in movimento (FlipperEvents_Collide, con la velocità) = per noi «paletta» come Hit
			evento("paletta", nome, b, valore)
		1404:  # G2c: AnimateEvents_Animate (VUPIICS dispid.h 103): Bumper::UpdateAnimation, Trigger::UpdateAnimation
			evento("anima", nome, null)

func _leggi_palla(b, id: int) -> void:
	var r: PackedFloat32Array = mondo.leggi_palla(id)
	if r.size() < 10:
		return
	b.pos = Vector3(r[0], r[1], r[2])
	b.vel = Vector3(r[3], r[4], r[5])
	b.angmom = Vector3(r[6], r[7], r[8])
	b.locked_in_kicker = r[9] > 0.5
	_letto[b] = [b.pos, b.vel, b.angmom, b.locked_in_kicker]

## buche: pallina presa (id del mondo → specchio GDScript)
func _aggiorna_buca(k, id: int) -> void:
	var st: PackedInt32Array = mondo.buca_stato(id)
	k.palla_presa = _palla_mondo.get(st[0])
	k.ultima_presa = _palla_mondo.get(st[1])

func _aggiorna_buche() -> void:
	for k in _buche_mondo:
		_aggiorna_buca(k, _buche_mondo[k])

## azioni dello script su una buca col motore C++ (Kick, CreateBall, DestroyBall)
func buca_mondo(k, cosa: String, a: Array):
	var kid: int = _buche_mondo.get(k, -1)
	if kid < 0:
		return null if cosa == "crea" else 0
	_allinea_palline()
	var r = null
	match cosa:
		"calcia":
			mondo.buca_calcia(kid, float(a[0]), float(a[1]), float(a[2]), a[3])
		"crea":
			var id: int = mondo.buca_crea_palla(kid, float(a[0]), float(a[1]))
			if id >= 0:
				var b := PallaVPX.new()
				b.fisica = self
				b.radius = float(a[0])
				b.mass = float(a[1])
				b.id = _prossimo_id
				_prossimo_id += 1
				palline.append(b)
				_id_mondo[b] = id
				_palla_mondo[id] = b
				r = b
		"distruggi":
			var id: int = mondo.buca_distruggi_palla(kid)
			r = 0
			if id >= 0:
				var b = _palla_mondo.get(id)
				_palla_mondo.erase(id)
				if b != null:
					_id_mondo.erase(b)
					_letto.erase(b)
					palline.erase(b)
					_sgancia_palla(b, {})      # F22: rompe il ciclo pallina ↔ coll/fisica (DestroyBall)
				r = 1
	for b in palline:
		if _id_mondo.has(b):
			_leggi_palla(b, _id_mondo[b])
	_aggiorna_buche()
	return r

func _leggi_bersaglio(bz, id: int, tutto := true) -> void:
	var r: PackedFloat32Array = mondo.stato_bersaglio(id)
	if r.size() < 6:
		return
	if not tutto and _crudo_bz.get(id) == r:
		return
	_crudo_bz[id] = r
	bz.is_dropped = r[0] > 0.5; bz.offset = r[1]; bz.move_animation = r[2] > 0.5; bz.move_down = r[3] > 0.5
	bz.time_stamp = int(r[4]); bz.hit_event = r[5] > 0.5
	_letto_bz[bz] = _stato_bz(bz)

static func _stato_bz(bz) -> Array:
	return [bz.is_dropped, bz.offset, bz.move_animation, bz.move_down, bz.time_stamp, bz.hit_event]

func _aggiorna_bersagli(tutto := true) -> void:
	for e in _bersagli_mondo:
		_leggi_bersaglio(e[0], e[1], tutto)

## script: IsDropped col motore C++
func bersaglio_mondo(bz, v: bool) -> void:
	for e in _bersagli_mondo:
		if e[0] == bz:
			_spingi_bersaglio(bz, e[1])
			mondo.bersaglio_giu(e[1], v)
			_leggi_bersaglio(bz, e[1])
			return

func _spingi_bersaglio(bz, id: int) -> void:
	var l = _letto_bz.get(bz)
	if l != null and l[0] == bz.is_dropped and l[1] == bz.offset and l[2] == bz.move_animation and l[3] == bz.move_down and l[4] == bz.time_stamp and l[5] == bz.hit_event:
		return
	var st := _stato_bz(bz)
	if st != _letto_bz.get(bz, []):
		mondo.scrivi_bersaglio(id, PackedFloat32Array([1.0 if st[0] else 0.0, st[1], 1.0 if st[2] else 0.0, 1.0 if st[3] else 0.0, float(st[4]), 1.0 if st[5] else 0.0]))
		_crudo_bz.erase(id)

## palline: nuove, tolte, cambiate dal gioco (lancio, spinta…) → nel mondo
func _allinea_palline() -> void:
	for b in _id_mondo.keys():
		if not palline.has(b):
			mondo.togli_palla(_id_mondo[b])
			_palla_mondo.erase(_id_mondo[b])
			_id_mondo.erase(b)
			_letto.erase(b)
			_sgancia_palla(b, {})          # F22: pallina tolta da fuori (palline.clear): rompe il ciclo
	for b in palline:
		if not _id_mondo.has(b):
			var id: int = mondo.nuova_palla(b.pos, b.vel, b.radius, b.mass)
			_id_mondo[b] = id
			_palla_mondo[id] = b
			if b.angmom != Vector3.ZERO or b.locked_in_kicker:
				mondo.scrivi_palla(id, b.pos, b.vel, b.angmom, b.locked_in_kicker)
			_letto[b] = [b.pos, b.vel, b.angmom, b.locked_in_kicker]
		else:
			var l: Array = _letto[b]
			if l[0] != b.pos or l[1] != b.vel or l[2] != b.angmom or l[3] != b.locked_in_kicker:
				mondo.scrivi_palla(_id_mondo[b], b.pos, b.vel, b.angmom, b.locked_in_kicker)
				# F22b (01/01/2027): senza questa riga una pallina scritta dallo script tornava indietro di una frazione
				# di ms quando nello stesso ms una buca ne calciava un'altra; prova: tests/test_pallina_indietro.
				_letto[b] = [b.pos, b.vel, b.angmom, b.locked_in_kicker]

## stato di spinner, cancelletto, molla: lista di numeri (mondo_vpx.cpp, stato_mobile)
func _leggi_mobile(mv, id: int, tutto := true) -> void:
	var r: PackedFloat32Array = mondo.stato_mobile(id)
	if not tutto and _crudo_mob.get(id) == r:
		return
	_crudo_mob[id] = r
	if mv is PezziVPX.SpinnerVPX and r.size() >= 2:
		mv.angle = r[0]; mv.anglespeed = r[1]
		_letto_mob[mv] = [mv.angle, mv.anglespeed]
	elif mv is PezziVPX.CancelloVPX and r.size() >= 8:
		mv.angle = r[0]; mv.anglespeed = r[1]; mv.open = r[2] > 0.5; mv.forced_move = r[3] > 0.5
		mv.hit_direction = r[4] > 0.5; mv.angle_min = r[5]; mv.angle_max = r[6]; mv.enabled = r[7] > 0.5
		_letto_mob[mv] = [mv.angle, mv.anglespeed]
	elif mv is PezziVPX.MollaVPX and r.size() >= 7:
		mv.pos = r[0]; mv.speed = r[1]; mv.pull_force = r[2]; mv.fire_timer = int(r[3]); mv.fire_speed = r[4]
		mv.fire_bounce = r[5]; mv.travel_limit = r[6]
		mv.set_objects(mv.pos)
		_letto_mob[mv] = [mv.pos, mv.speed, mv.pull_force, mv.fire_timer, mv.fire_speed, mv.fire_bounce, mv.travel_limit]

func _stato_scritto(mv) -> Array:
	if mv is PezziVPX.MollaVPX:
		return [mv.pos, mv.speed, mv.pull_force, mv.fire_timer, mv.fire_speed, mv.fire_bounce, mv.travel_limit]
	return [mv.angle, mv.anglespeed]

## Proprietà della molla cambiata dallo script a partita in corso (Plunger::put_*): fisica GDScript e mondo C++.
func imposta_molla(mv, chiave: String, valore: float) -> void:
	mv.imposta_proprieta(chiave, valore)
	if mondo == null or not mondo.has_method("imposta_molla"):      # librerie di altri sistemi non ancora ricompilate
		return
	for e in _mobili_mondo:
		if e[0] == mv:
			mondo.imposta_molla(e[1], chiave, valore)
			return

## azione dello script su un pezzo quando il motore C++ è in uso (Gate.Open, Plunger.PullBack, Plunger.Fire)
func azione_mondo(mv, cosa: String, v: bool) -> void:
	for e in _mobili_mondo:
		if e[0] == mv:
			_spingi_mobile(e[0], e[1])
			match cosa:
				"apri": mondo.apri_cancello(e[1], v)
				"tira": mondo.tira_molla(e[1])
				"lascia": mondo.lascia_molla(e[1])
			_leggi_mobile(e[0], e[1])
			return

func _spingi_mobile(mv, id: int) -> void:
	var l = _letto_mob.get(mv)
	if l != null:
		if mv is PezziVPX.MollaVPX:
			if mv.pos == l[0] and mv.speed == l[1] and mv.pull_force == l[2] and mv.fire_timer == l[3] and mv.fire_speed == l[4] and mv.fire_bounce == l[5] and mv.travel_limit == l[6]:
				return
		elif l[0] == mv.angle and l[1] == mv.anglespeed:
			return
	var st := _stato_scritto(mv)
	if st != _letto_mob.get(mv, []):
		mondo.scrivi_mobile(id, PackedFloat32Array(st))
		_crudo_mob.erase(id)

func _avanza_mondo(n: int) -> void:
	# G6 (a-2): il mondo C++ avanza a blocchi; se c'è una regola a tempo in attesa si spezza il blocco alla scadenza,
	# così il ritorno arriva al millisecondo giusto (come nel motore GDScript)
	var fatto := 0
	while fatto < n:
		var quanti := n - fatto
		if not _ritorni.is_empty():
			quanti = mini(quanti, maxi(1, _prossimo_ritorno() - tempo_ms))
		_avanza_mondo_ms(quanti)
		fatto += quanti
		_ritorni_passo()

## Rompe i riferimenti circolari della fisica (F22, 20/12/2026): ogni oggetto d'urto/pallina/pezzo/bersaglio tiene un
## riferimento forte a questa FisicaVPX (campo `fisica`) e questa li tiene nelle sue liste: Godot non libera i RefCounted
## che formano un ciclo, quindi alla chiusura restavano in memoria («ObjectDB instances were leaked at exit», «resources
## still in use at exit»). Va chiamata quando il tavolo si chiude (TavoloVPX._exit_tree): da quel momento la fisica non
## si usa più. Non cambia niente nella simulazione.
func _sgancia_palla(b, visti: Dictionary) -> void:
	if b == null or visti.has(b):
		return
	visti[b] = true
	if b.coll != null:
		b.coll.palla = null
		b.coll.obj = null
	b.vol_objs.clear()
	b.fisica = null

func _sgancia_urto(u, visti: Dictionary) -> void:
	if u == null or visti.has(u):
		return
	visti[u] = true
	if "fisica" in u:
		u.fisica = null
	if "bersaglio" in u and u.bersaglio != null:
		var bz = u.bersaglio
		u.bersaglio = null
		if not visti.has(bz):
			visti[bz] = true
			if "fisica" in bz:
				bz.fisica = null
	if "base" in u and u.base != null:
		_sgancia_urto(u.base, visti)
	if "lineseg" in u and u.lineseg is Array:
		for l in u.lineseg:
			_sgancia_urto(l, visti)
	if "blockseg" in u and u.blockseg != null:
		_sgancia_urto(u.blockseg, visti)
	if "seg_base" in u:
		for o in [u.seg_base, u.seg_end] + u.seg_side + u.joint_base + u.joint_end:
			_sgancia_urto(o, visti)
	if u is PezziVPX.CancelloVPX:
		var cn := u as PezziVPX.CancelloVPX
		for b in cn._balls:
			_sgancia_palla(b, visti)
		cn._balls.clear()
		cn._ball_s.clear()
	if u is BucaVPX:
		var bk := u as BucaVPX
		_sgancia_palla(bk.palla_presa, visti)
		_sgancia_palla(bk.ultima_presa, visti)
		bk.palla_presa = null
		bk.ultima_presa = null

func chiudi() -> void:
	if _chiusa:
		return
	_chiusa = true
	var visti := {}
	for b in palline: _sgancia_palla(b, visti)
	for b in _id_mondo.keys(): _sgancia_palla(b, visti)
	for b in _palla_mondo.values(): _sgancia_palla(b, visti)
	for b in _letto.keys(): _sgancia_palla(b, visti)
	for k in _letto_mob.keys(): _sgancia_urto(k, visti)
	for k in _letto_bz.keys(): _sgancia_urto(k, visti)
	for c in _contatti:
		if c != null:
			c.palla = null
			c.obj = null
	for e in eventi:
		if e is Array and e.size() > 2:
			_sgancia_palla(e[2], visti)
	for u in urti: _sgancia_urto(u, visti)
	for u in bordi_mobile: _sgancia_urto(u, visti)
	for u in _nat_urti: _sgancia_urto(u, visti)
	for m in mobili: _sgancia_urto(m, visti)
	for arr in [palette, spinner, cancelli, molle, buche]:
		for o in arr: _sgancia_urto(o, visti)
	for bz in bersagli.values(): _sgancia_urto(bz, visti)
	for arr in _per_parte.values():
		if arr is Array:
			for o in arr: _sgancia_urto(o, visti)
	for k in _id_statico.keys(): _sgancia_urto(k, visti)
	for k in _buche_mondo.keys(): _sgancia_urto(k, visti)
	for e in _bersagli_mondo: _sgancia_urto(e[0], visti)
	for e in _mobili_mondo: _sgancia_urto(e[0], visti)
	_sgancia_urto(piano, visti)
	_sgancia_urto(vetro, visti)
	_nc.palla = null
	_nc.obj = null
	ascolta_eventi = Callable()
	altra_palla = null
	nativo = null
	mondo = null
	urti.clear(); mobili.clear(); palette.clear(); spinner.clear(); cancelli.clear(); molle.clear()
	buche.clear(); bersagli.clear(); palline.clear(); bordi_mobile.clear(); eventi.clear(); _contatti.clear()
	_per_parte.clear(); _nat_urti.clear(); _celle.clear()
	_dati_bumper.clear()
	_letto.clear(); _letto_pal.clear(); _letto_mob.clear(); _letto_bz.clear()
	_crudo_mob.clear(); _crudo_bz.clear()
	_id_mondo.clear(); _palla_mondo.clear(); _buche_mondo.clear(); _bersagli_mondo.clear()
	_mobili_mondo.clear(); _id_statico.clear()
	_sv_pronti = false

## Tutto ciò che prima di mondo.avanza_ms(n) porta nel mondo gli specchi scritti dal gioco o dallo script.
func _spingi_specchi() -> void:
	if not _limiti_inviati:
		_limiti_inviati = true
		for lv in limiti_velocita:
			mondo.limite_velocita(float(lv["max"]), int(lv["ogni_ms"]))
	_allinea_palline()
	for i in palette.size():
		var pv = palette[i]
		mondo.premi(i, pv.sol_state)
		var lp: Array = _letto_pal[i]
		if lp[0] != pv.angle_cur or lp[1] != pv.angle_speed or lp[2] != pv.angular_momentum:
			mondo.scrivi_paletta(i, pv.angle_cur, pv.angle_speed, pv.angular_momentum)
	for e in _mobili_mondo:
		_spingi_mobile(e[0], e[1])
	for e in _bersagli_mondo:
		_spingi_bersaglio(e[0], e[1])
	_da_spingere = false

## F12 (01/01/2027): elenchi degli id nel mondo (stesso ordine delle liste GDScript) per la chiamata unica specchi_cambiati().
func _prepara_specchi_veloci() -> void:
	_sv_mobili = PackedInt32Array()
	_sv_bersagli = PackedInt32Array()
	_sv_buche = PackedInt32Array()
	_sv_buche_k = []
	for e in _mobili_mondo:
		_sv_mobili.append(e[1])
	for e in _bersagli_mondo:
		_sv_bersagli.append(e[1])
	for k in _buche_mondo:
		_sv_buche_k.append(k)
		_sv_buche.append(_buche_mondo[k])
	mondo.specchi_dimentica()
	_sv_pronti = true

## Tutto ciò che prima si faceva dopo mondo.avanza_ms(n): riporta gli specchi allo stato vero del mondo.
func _leggi_specchi(tutto := true) -> void:
	if specchi_veloci and mondo.has_method("specchi_cambiati"):
		if not _sv_pronti:
			_prepara_specchi_veloci()
		var c: PackedInt32Array = mondo.specchi_cambiati(_sv_mobili, _sv_bersagli, _sv_buche)
		var ci := 0
		while ci + 1 < c.size():
			if c[ci] == 0 and c[ci + 1] < _mobili_mondo.size():
				var em = _mobili_mondo[c[ci + 1]]
				_leggi_mobile(em[0], em[1], true)
			elif c[ci] == 1 and c[ci + 1] < _bersagli_mondo.size():
				var eb = _bersagli_mondo[c[ci + 1]]
				_leggi_bersaglio(eb[0], eb[1], true)
			ci += 2
		tempo_ms = mondo.tempo_ms()
		conta_giri = mondo.giri()
		for b in palline:
			if _id_mondo.has(b):
				_leggi_palla(b, _id_mondo[b])
		ci = 0
		while ci + 1 < c.size():
			if c[ci] == 2 and c[ci + 1] < _sv_buche_k.size():
				_aggiorna_buca(_sv_buche_k[c[ci + 1]], _sv_buche[c[ci + 1]])
			ci += 2
		for k in _buche_mondo:
			if k.palla_presa != null:
				_aggiorna_buca(k, _buche_mondo[k])
	else:
		for e in _mobili_mondo:
			_leggi_mobile(e[0], e[1], tutto)
		_aggiorna_bersagli(tutto)
		tempo_ms = mondo.tempo_ms()
		conta_giri = mondo.giri()
		for b in palline:
			if _id_mondo.has(b):
				_leggi_palla(b, _id_mondo[b])
		_aggiorna_buche()
	for i in palette.size():
		var st: PackedFloat32Array = mondo.stato_paletta(i)
		var pv = palette[i]
		pv.angle_cur = st[0]
		pv.angle_speed = st[1]
		pv.angular_momentum = st[2]
		_letto_pal[i] = [pv.angle_cur, pv.angle_speed, pv.angular_momentum]
	_specchi_vecchi = false

func _avanza_mondo_ms(n: int) -> void:
	_spingi_specchi()
	mondo.avanza_ms(n)
	_leggi_specchi()
	_da_spingere = true

## Lo script o il gioco possono aver cambiato gli specchi: al prossimo passo si rispingono nel mondo.
func specchi_toccati() -> void:
	_da_spingere = true

## Specchi aggiornati allo stato vero del mondo (solo se sono rimasti indietro).
func aggiorna_specchi() -> void:
	if mondo != null and _specchi_vecchi:
		_leggi_specchi(false)

## V2: id del mondo C++ delle palline vive, nell'ordine di «palline», SOLO se gli specchi GDScript di palline e palette sono uguali al mondo; altrimenti null.
func id_palline_se_allineate():
	if mondo == null or _specchi_vecchi or _id_mondo.size() != palline.size() or _letto_pal.size() != palette.size():
		return null
	var r := PackedInt32Array()
	for b in palline:
		var id = _id_mondo.get(b)
		var l = _letto.get(b)
		if id == null or l == null or l[0] != b.pos or l[1] != b.vel:
			return null
		r.append(int(id))
	for i in palette.size():
		if _letto_pal[i][0] != palette[i].angle_cur:
			return null
	return r

## V3 (25/12/2026): come sopra, ma senza copiare gli specchi: gli id valgono perché non c'è niente da spingere nel mondo (la verità è già lì).
func id_palline_dal_mondo():
	if mondo == null or _da_spingere or _id_mondo.size() != palline.size() or _letto_pal.size() != palette.size():
		return null
	var r := PackedInt32Array()
	for b in palline:
		var id = _id_mondo.get(b)
		if id == null:
			return null
		r.append(int(id))
	return r

## 1 ms di fisica senza ricopiare gli specchi se nessuno li ha toccati: stessi passi e stesso ordine di avanza_ms(1).
func avanza_ms_leggero() -> void:
	if mondo == null or not _ritorni.is_empty() or not _limiti_inviati:
		aggiorna_specchi()
		avanza_ms(1)
		return
	if _da_spingere:
		_spingi_specchi()
	_evento_nel_passo = false
	_specchi_vecchi = true
	mondo.avanza_ms(1)
	tempo_ms = mondo.tempo_ms()
	if _evento_nel_passo:
		_leggi_specchi()          # lo script ha reagito a un urto: come nel passo intero
		_da_spingere = true
		_ritorni_passo()


## F9: il giro dei ms nel C++ (script_tavolo_vpx.gd giro_cpp). Vero se il passo adesso sarebbe quello leggero, senza niente da spingere.
func pronta_al_giro() -> bool:
	return mondo != null and _ritorni.is_empty() and _limiti_inviati and not _da_spingere

## F16: il passo sarebbe leggero, ma ci sono specchi da rispingere: si spingono subito e il giro parte dal primo ms.
func da_spingere_soltanto() -> bool:
	return mondo != null and _ritorni.is_empty() and _limiti_inviati and _da_spingere and not _specchi_vecchi

func giro_passato(ms: int, passi: bool) -> void:
	tempo_ms = ms
	if passi:
		_specchi_vecchi = true

func fine_ms_con_eventi() -> void:
	tempo_ms = mondo.tempo_ms()
	_leggi_specchi()
	_da_spingere = true
	_ritorni_passo()
