# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DEL «CASO» DEI RIMBALZI (A, 20/12/2026): TPS contro VUPIICS.
##
## (a) Con lo STESSO stato del generatore (mwc64x) TPS dà la stessa traiettoria e lo stesso angolo di dispersione
##     della formula di VUPIICS `src/physics/hitball.cpp:124` (HitBall::Collide3DWall):
##       float scatter = rand_mt_m11();
##       scatter *= (1.0f - scatter*scatter)*2.59808f * scatter_angle;
##     con `scatter_angle` = dispersione del materiale (radianti) × difficoltà del tavolo (hitball.cpp:120).
##     Qui si verifica in tre modi: (1) due giri con lo stesso seme danno la stessa traiettoria bit per bit;
##     (2) l'angolo misurato in TPS coincide con quello calcolato dalla sequenza mwc64x consumata in quel ms;
##     (3) l'implementazione GDScript di mwc64x usata per il controllo riproduce lo stato che il C++ ha dopo i passi.
## (b) Col caso normale (generatore che avanza come in partita, senza rimettere il seme fra un tiro e l'altro) si
##     sparano N tiri contro un muro con dispersione e difficoltà diverse da 0 e si confronta la distribuzione degli
##     angoli con quella attesa dal codice di VUPIICS (stesso mwc64x, stessa formula): media, deviazione,
##     minimo/massimo, quantili e test di Kolmogorov-Smirnov. Si prova anche che la scala è dispersione×difficoltà
##     (due configurazioni con prodotti diversi e un controllo a difficoltà 0).
##
## Tavolo: sintetico e NOSTRO (un muro verticale con dispersione, piano senza attrito, gravità 0 di pendenza).
## In questo file non si usano tavoli di terzi.
## Avvio: godot --headless --path . res://tests/test_caso_rimbalzi.tscn
extends Node

const U := preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")

# VUPIICS src/core/def.cpp:41: uint64_t mwc64x_state = 4077358422479273989ull;
const SEME_VUPIICS := 4077358422479273989
# seme diverso per il campione di riferimento della distribuzione (stesso generatore e stessa formula)
const SEME_RIFERIMENTO := 1234567890123456789
# seme diverso che NON deve essere quello iniziale del ponte C++ attuale (vedi difetto misurato più sotto)
const SEME_INIZIALE_PONTE := 305419896            # 0x12345678, ponte_vpx.cpp:12

const M_MWC := 4294883355                         # mwc64x: m = 4294883355u
const FATTORE_SCATTER := 2.59808                  # hitball.cpp:125

const VPU_PER_MM := 50.0 / 26.9875
const MM_PER_VPU := 26.9875 / 50.0
const VEL_MM_S_PER_VPU_VPT := 53.975               # 1 VPU/VPT = 0.53975 mm / 10 ms

const RAGGIO := 25.0
const X_PARTENZA := 450.0
const X_MURO := 600.0
const Y_BERSAGLIO := 500.0
const Z_PALLINA := 25.0
const VEL_MM_S := 2000.0

const N_TIRI := 2000
const N_CAMPIONE_ATTESO := 100000

var ok := 0
var falliti := 0
var numeri := {}
var _campioni_misurati := {}


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== CASO RIMBALZI: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return

	# ------------------------------------------------------------------ generatore: implementazione di controllo
	_varie_prove_generatore()

	# ------------------------------------------------------------------ 0) seme iniziale del ponte C++
	var f0 := _mondo(10.0, 0.5)
	_prova("mondo C++ costruito (MotoreVPX, non GDScript)", f0 != null and f0.mondo != null,
		"motore GDScript: " + (f0.perche_gdscript if f0 != null else "fisica nulla"))
	if f0 == null or f0.mondo == null:
		_stampa_fine()
		return
	var seme_iniziale: int = f0.mondo.stato_seme()
	var in_hi := (seme_iniziale >> 32) & 0xffffffff
	var in_lo := seme_iniziale & 0xffffffff
	var vu_hi := (SEME_VUPIICS >> 32) & 0xffffffff
	var vu_lo := SEME_VUPIICS & 0xffffffff
	print("  SEME INIZIALE del ponte C++: 0x%08x%08x | VUPIICS def.cpp:41: 0x%08x%08x" % [in_hi, in_lo, vu_hi, vu_lo])
	# Difetto del ponte trovato in questo compito (NON corretto qui): ponte_vpx.cpp:12 inizializza mwc64x_state a
	# 0x12345678 mentre VUPIICS src/core/def.cpp:41 lo inizializza a 4077358422479273989. Il gioco parte da uno stato
	# diverso da VUPIICS; la prova (a) del banco lo azzera rimettendo lo stato di VUPIICS a ogni ms.
	var difetto_seme: bool = seme_iniziale == SEME_INIZIALE_PONTE and SEME_INIZIALE_PONTE != SEME_VUPIICS
	print("  DIFFETTO (non corretto in questo compito): il seme iniziale del ponte TPS %s quello di VUPIICS" % (
		"E' DIVERSO da" if seme_iniziale != SEME_VUPIICS else "coincide con"))
	numeri["seme_iniziale_ponte"] = "0x%08x%08x" % [in_hi, in_lo]
	numeri["seme_iniziale_vupiics"] = "0x%08x%08x" % [vu_hi, vu_lo]
	_prova("difetto seme iniziale descritto: ponte = 0x%08x%08x (atteso da ponte_vpx.cpp:12 0x%08x), VUPIICS = 0x%08x%08x" % [
		in_hi, in_lo, SEME_INIZIALE_PONTE, vu_hi, vu_lo], difetto_seme)

	# ------------------------------------------------------------------ (a) stesso seme: stessa traiettoria e formula
	_prova_a()

	# ------------------------------------------------------------------ (b) distribuzione su molti tiri
	_prova_b(10.0, 0.5, N_TIRI, "conf1_disp10_diff0.5", SEME_VUPIICS)
	_prova_b(8.0, 1.0, N_TIRI, "conf2_disp8_diff1.0", 987654321012345678)
	_prova_controllo_difficolta_zero()

	# confronto diretto con una misura di VUPIICS sullo stesso tavolo sintetico, se il file e' indicato
	# (variabile d'ambiente CASO_MISURA_VUPIICS=percorso/misura.json; senza, questa parte non gira)
	if OS.has_environment("CASO_MISURA_VUPIICS") and OS.get_environment("CASO_MISURA_VUPIICS") != "":
		_prova_vupiics_misura(OS.get_environment("CASO_MISURA_VUPIICS"))

	# la scala: deviazione standard in proporzione a dispersione×difficoltà
	var c1: Dictionary = numeri.get("conf1_disp10_diff0.5", {})
	var c2: Dictionary = numeri.get("conf2_disp8_diff1.0", {})
	if not c1.is_empty() and not c2.is_empty():
		var a1 := _ampiezza_rad(10.0, 0.5)
		var a2 := _ampiezza_rad(8.0, 1.0)
		var sig1 := float(c1.get("dev_std_gradi", 0.0))
		var sig2 := float(c2.get("dev_std_gradi", 0.0))
		var rapporto_atteso := a2 / a1
		var rapporto_misurato := sig2 / maxf(sig1, 1e-12)
		print("  SCALA: dev.std %.4f° / %.4f° = %.4f, atteso A2/A1 = %.4f" % [sig2, sig1, rapporto_misurato, rapporto_atteso])
		numeri["scala_rapporto_misurato"] = snappedf(rapporto_misurato, 0.0001)
		numeri["scala_rapporto_atteso"] = snappedf(rapporto_atteso, 0.0001)
		_prova("la dispersione cresce con dispersione×difficoltà: dev.std misurata %.4f°, attesa dal rapporto %.4f° (±12%%)" % [
			rapporto_misurato, rapporto_atteso], absf(rapporto_misurato / rapporto_atteso - 1.0) < 0.12)

	_stampa_fine()


func _stampa_fine() -> void:
	print("RISULTATI_CASO_RIMBALZI %s" % JSON.stringify(numeri))
	print("==== CASO RIMBALZI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


# ================================================================================================================
# mwc64x (VUPIICS src/core/def.h:641-651) in GDScript, stato tenuto in due parole da 32 bit (hi, lo).
static func _mwc_passo(hi: int, lo: int) -> Array:
	var x := lo & 0xffffffff
	var c := hi & 0xffffffff
	var a0 := x & 0xffff
	var a1 := (x >> 16) & 0xffff
	var b0 := M_MWC & 0xffff
	var b1 := (M_MWC >> 16) & 0xffff
	var t0 := a0 * b0
	var t1 := a0 * b1 + a1 * b0
	var t2 := a1 * b1
	var basso := t0 + ((t1 & 0xffff) << 16)
	var w0 := basso & 0xffffffff
	var riporto := basso >> 32
	var w1 := ((t1 >> 16) + t2 + riporto) & 0xffffffff
	var somma := w0 + c
	var nuovo_lo := somma & 0xffffffff
	var nuovo_hi := (w1 + (somma >> 32)) & 0xffffffff
	var uscita := (x ^ c) & 0xffffffff
	return [nuovo_hi, nuovo_lo, uscita]


static func _rand_mt_m11(u: int) -> float:
	# def.h:651: (float)((int)mwc64x(...) >> (32-25)) * 0.000000059604644775390625f
	var s: int = u if u < 0x80000000 else u - 0x100000000
	var q: int
	if s >= 0:
		q = s >> 7
	else:
		q = -(((-s) + 127) >> 7)    # >> aritmetico (pavimento verso -infinito) come in C++
	return float(q) / 16777216.0    # 2^-24 (diviso: il letterale decimale di Godot perde cifre)


static func _seme_in_parole(seme: int) -> Array:
	return [(seme >> 32) & 0xffffffff, seme & 0xffffffff]


static func _stato_corrente(f: FisicaVPX) -> Array:
	return _seme_in_parole(f.mondo.stato_seme())


static func _stato_uguale(a: Array, b: Array) -> bool:
	return int(a[0]) == int(b[0]) and int(a[1]) == int(b[1])


## I numeri rand_mt_m11 consumati fra due stati del generatore; [] se lo stato finale non si raggiunge (max 4096 passi).
static func _numeri_fra(stato_prima: Array, stato_dopo: Array, massimo := 4096) -> Array:
	var hi := int(stato_prima[0])
	var lo := int(stato_prima[1])
	var out: Array = []
	for _k in massimo:
		var r := _mwc_passo(hi, lo)
		hi = int(r[0])
		lo = int(r[1])
		out.append(_rand_mt_m11(int(r[2])))
		if hi == int(stato_dopo[0]) and lo == int(stato_dopo[1]):
			return out
		if hi == int(stato_prima[0]) and lo == int(stato_prima[1]):
			break
	return []


func _varie_prove_generatore() -> void:
	# primi valori di mwc64x dal seme di VUPIICS, calcolati con Python dalla definizione (def.h:641), non da Godot
	# [hi, lo dello stato dopo il passo, (int)uscita >> 7] — interi esatti, calcolati con Python dalla def.h:641
	var attesi := [
		[0xe9d1d487, 0x89d04868, -6124193],
		[0x89cf97e4, 0x9604377f, 12583737],
		[0x96037759, 0xf526ba49, 4167489],
		[0xf5258049, 0xd26b950c, 12995482],
	]
	var hi := (SEME_VUPIICS >> 32) & 0xffffffff
	var lo := SEME_VUPIICS & 0xffffffff
	var uguali := true
	var dettaglio := ""
	for i in attesi.size():
		var r := _mwc_passo(hi, lo)
		hi = int(r[0]); lo = int(r[1])
		var u := _rand_mt_m11(int(r[2]))
		var atteso: Array = attesi[i]
		if hi != int(atteso[0]) or lo != int(atteso[1]) or u != float(int(atteso[2])) / 16777216.0:
			uguali = false
			dettaglio += " passo %d: (0x%08x,0x%08x,%.17f) atteso (0x%08x,0x%08x,%.17f)" % [
				i + 1, hi, lo, u, int(atteso[0]), int(atteso[1]), float(int(atteso[2])) / 16777216.0]
	_prova("mwc64x in GDScript = definizione di VUPIICS: primi 4 stati e rand_mt_m11 dal seme def.cpp:41", uguali, dettaglio)
	# l'uscita 1 dal seme 0x12345678 è 0x12345678 (x ^ c con c = 0): controllo semplice del generatore
	var r0 := _mwc_passo(0, SEME_INIZIALE_PONTE)
	_prova("mwc64x: dal seme 0x12345678 l'uscita 1 è 0x12345678", int(r0[2]) == SEME_INIZIALE_PONTE, str(r0[2]))


## Tavolo sintetico nostro: un muro verticale a x=600 VPU, y da -200 a 1200, z 0..100, con dispersione e difficoltà.
## Piano: attrito 0, pendenza 0 (gravità perpendicolare al piano), cosi' la pallina arriva dritta sul muro.
func _mondo(disp_gradi: float, difficolta: float) -> FisicaVPX:
	var js := {
		"formato_editor": 3,
		"tavolo": {"bordi": [0.0, 0.0, 952.0, 2162.0]},
		"pallina": {"raggio": RAGGIO, "massa": 1.0},
		"materiali": [],
		"elementi": [],
		"fisica": {
			"profilo_fisico": "10.8",
			"difficolta": difficolta,
			"dispersione_dura_gradi": 5.0,
			"piano_implicito": true,
			"pendenza_gradi": 0.0,
			"gravita_forza": 1.81751,
			"gravita": [0.0, 0.0, -1.81751],
			"gravita_terra": 1.81751,
			"unita": {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": VPU_PER_MM},
			"piano": {"attrito": 0.0, "elasticita": 0.25, "caduta_elasticita": 0.0, "dispersione_gradi": 0.0},
			"vetro": [500.0, 500.0],
			"bumper": [], "fionde": [], "palette": [], "molle": []
		},
		"urti_tutti": [
			{"tipo": "linea", "parte": "Muro", "box": [X_MURO, -200.0, 0.0, X_MURO, 1200.0, 100.0],
				"p": [X_MURO, -200.0, X_MURO, 1200.0],
				"elasticita": 0.8, "caduta_elasticita": 0.0, "attrito": 0.0,
				"dispersione_gradi": disp_gradi, "soglia": 0.0, "eventi": true, "attivo": true},
		],
	}
	var r := CaricaVPX.da_info(js, 0, false)
	var f: FisicaVPX = r.get("fisica")
	return f


## Ampiezza massima dello scatter in radianti: hitball.cpp:120 `scatter_angle *= m_globalDifficulty` (float32 × float32)
## sopra il valore del materiale `ANGTORAD(dispersione_gradi)` (carica_vpx.gd 308, surface.cpp:240).
static func _ampiezza_rad(disp_gradi: float, difficolta: float) -> float:
	return U.f32(U.angtorad(disp_gradi) * U.f32(difficolta))


## Formula di hitball.cpp:124-126: scatter = rand_mt_m11(); scatter *= (1 - scatter^2)*2.59808*scatter_angle.
static func _theta_formula(u: float, ampiezza_rad: float) -> float:
	return u * (1.0 - u * u) * FATTORE_SCATTER * ampiezza_rad


## Un tiro: pallina da (450, 500, 25) VPU a 2000 mm/s verso +x; si ferma al primo ms in cui la velocità x è negativa
## (il rimbalzo) e restituisce angolo d'uscita (rad), traiettoria e stati del generatore prima/dopo il ms d'urto.
func _sparo(f: FisicaVPX, con_seme := true) -> Dictionary:
	var v0 := VEL_MM_S / VEL_MM_S_PER_VPU_VPT
	var b: PallaVPX = f.nuova_pallina(Vector3(X_PARTENZA, Y_BERSAGLIO, Z_PALLINA), Vector3(v0, 0.0, 0.0), RAGGIO, 1.0)
	var traccia: Array = []
	var theta := NAN
	var v_uscita := Vector3.ZERO
	var stato_prima: Array = [0, 0]
	var stato_dopo: Array = [0, 0]
	var ms_urto := -1
	for t in 200:
		var s0: Array = _stato_corrente(f) if con_seme else [0, 0]
		f.avanza_ms(1)
		if con_seme:
			traccia.append([b.pos, b.vel])
		if b.vel.x < 0.0:
			ms_urto = t + 1
			v_uscita = b.vel
			theta = atan2(-b.vel.y, -b.vel.x)
			stato_prima = s0
			stato_dopo = _stato_corrente(f) if con_seme else [0, 0]
			break
	f.togli_pallina(b)
	return {"theta": theta, "vel": v_uscita, "ms": ms_urto, "traccia": traccia, "stato_prima": stato_prima,
		"stato_dopo": stato_dopo}


# ------------------------------------------------------------------------------------------------- (a) stesso seme
func _prova_a() -> void:
	# 1) stessa traiettoria bit per bit con lo stesso seme, in due mondi nuovi
	var f1 := _mondo(10.0, 0.5)
	var f2 := _mondo(10.0, 0.5)
	_prova("(a) due mondi C++ per la prova del seme", f1 != null and f1.mondo != null and f2 != null and f2.mondo != null)
	if f1 == null or f1.mondo == null or f2 == null or f2.mondo == null:
		return
	f1.mondo.imposta_seme(SEME_VUPIICS)
	var r1 := _sparo(f1, true)
	f2.mondo.imposta_seme(SEME_VUPIICS)
	var r2 := _sparo(f2, true)
	var t1: Array = r1["traccia"]
	var t2: Array = r2["traccia"]
	var uguali: bool = t1.size() == t2.size() and t1.size() > 0
	var scarto_max := 0.0
	if uguali:
		for i in t1.size():
			var p1: Vector3 = t1[i][0]; var v1: Vector3 = t1[i][1]
			var p2: Vector3 = t2[i][0]; var v2: Vector3 = t2[i][1]
			var d := maxf(maxf(absf(p1.x - p2.x), absf(p1.y - p2.y)), maxf(absf(v1.x - v2.x), absf(v1.y - v2.y)))
			scarto_max = maxf(scarto_max, d)
			if p1 != p2 or v1 != v2:
				uguali = false
				break
	print("  (a) stesso seme: %d ms di traiettoria, %d punti, scarto max %.12f" % [t1.size(), t1.size(), scarto_max])
	print("      angolo d'uscita: giro 1 %.9f rad (%.6f°), giro 2 %.9f rad (%.6f°)" % [
		float(r1["theta"]), rad_to_deg(float(r1["theta"])), float(r2["theta"]), rad_to_deg(float(r2["theta"]))])
	numeri["a_ms"] = int(r1["ms"])
	numeri["a_theta_gradi"] = snappedf(rad_to_deg(float(r1["theta"])), 0.000001)
	numeri["a_scarto_max"] = scarto_max
	_prova("(a) stesso seme: due giri danno la STESSA traiettoria bit per bit (posizione e velocità a ogni ms)",
		uguali and scarto_max == 0.0, "scarto max %.12f su %d ms" % [scarto_max, t1.size()])
	_prova("(a) stesso seme: stesso angolo d'uscita nei due giri", absf(float(r1["theta"]) - float(r2["theta"])) < 1.0e-12)

	# 2) l'angolo misurato è quello della formula di VUPIICS con uno dei numeri mwc64x consumati in quel ms
	var ampiezza := _ampiezza_rad(10.0, 0.5)
	var sp: Array = r1["stato_prima"]
	var sd: Array = r1["stato_dopo"]
	var numeri_ms := _numeri_fra(sp, sd)
	var misurato := float(r1["theta"])
	var trovato := -1
	var migliore := 1.0e9
	var atteso_match := 0.0
	for i in numeri_ms.size():
		var th := _theta_formula(float(numeri_ms[i]), ampiezza)
		var d := absf(th - misurato)
		if d < migliore:
			migliore = d
			atteso_match = th
			trovato = i
	print("  (a) ms d'urto %d: il generatore ha consumato %d numeri (mwc64x), angolo misurato %.9f rad" % [
		int(r1["ms"]), numeri_ms.size(), misurato])
	print("      disegno n.%d: valore m11 %.9f -> formula %.9f rad (%.6f°), differenza %.12f rad" % [
		trovato + 1, float(numeri_ms[trovato]) if trovato >= 0 and trovato < numeri_ms.size() else 0.0,
		atteso_match, rad_to_deg(atteso_match), migliore])
	numeri["a_numeri_ms_urto"] = numeri_ms.size()
	numeri["a_disegno"] = trovato + 1
	numeri["a_diff_formula"] = migliore
	_prova("(a) l'angolo di TPS coincide (<= 1e-5 rad) con la formula di VUPIICS applicata a un numero mwc64x del ms d'urto",
		trovato >= 0 and migliore <= 1.0e-5, "migliore %.12f rad su %d numeri" % [migliore, numeri_ms.size()])

	# 3) l'implementazione GDScript di mwc64x riproduce lo stato del C++: dallo stato prima a quello dopo
	_prova("(a) mwc64x in GDScript riproduce lo stato del generatore C++ nello stesso ms (sequenza di %d numeri)" % numeri_ms.size(),
		numeri_ms.size() > 0)

	# 4) il seme si legge/scrive: imposta_seme + stato_seme
	f1.mondo.imposta_seme(SEME_VUPIICS)
	var letto := _stato_corrente(f1)
	_prova("(a) imposta_seme(4077358422479273989) -> stato_seme uguale (VUPIICS src/core/def.cpp:41)",
		_stato_uguale(letto, _seme_in_parole(SEME_VUPIICS)), str(letto))


# ------------------------------------------------------------------------------------------------- (b) distribuzione
func _prova_b(disp_gradi: float, difficolta: float, n_tiri: int, etichetta: String, seme: int) -> void:
	var f := _mondo(disp_gradi, difficolta)
	if f == null or f.mondo == null:
		_prova("(b) %s: mondo C++ costruito" % etichetta, false)
		return
	f.mondo.imposta_seme(seme)
	var ampiezza := _ampiezza_rad(disp_gradi, difficolta)
	var misurati: Array = []
	var tutti_da_mwc := true
	var disegni := 0
	var t0 := Time.get_ticks_msec()
	for k in n_tiri:
		var r := _sparo(f, true)
		var th := float(r["theta"])
		if is_nan(th):
			_prova("(b) %s tiro %d: rimbalzo trovato" % [etichetta, k + 1], false)
			return
		misurati.append(th)
		# ogni angolo misurato deve corrispondere alla formula di VUPIICS con uno dei numeri mwc64x consumati nel ms
		var numeri_ms := _numeri_fra(r["stato_prima"], r["stato_dopo"])
		var trovato := false
		for u in numeri_ms:
			if absf(_theta_formula(float(u), ampiezza) - th) <= 1.0e-5:
				trovato = true
				break
		if not trovato:
			tutti_da_mwc = false
		disegni += numeri_ms.size()
	var durata_ms := Time.get_ticks_msec() - t0

	# campione atteso: stesso mwc64x e stessa formula di VUPIICS, seme di riferimento fisso
	_campioni_misurati[etichetta] = misurati
	var attesi := _campione_atteso(ampiezza, N_CAMPIONE_ATTESO)
	var st_m := _statistiche(misurati)
	var st_a := _statistiche(attesi)
	var ks := _ks_due_campioni(misurati, attesi)
	print("\n  (b) %s: dispersione %.1f°, difficoltà %.3f -> ampiezza %.6f rad (%.4f°); %d tiri in %d ms" % [
		etichetta, disp_gradi, difficolta, ampiezza, rad_to_deg(ampiezza), n_tiri, durata_ms])
	var qm: Array = st_m["quantili"]
	var qa: Array = st_a["quantili"]
	print("      MISURATI TPS: media %.4f°, dev.std %.4f°, min %.4f°, max %.4f°, quantili 5/25/50/75/95 = [%s]" % [
		float(st_m["media_deg"]), float(st_m["dev_deg"]), float(st_m["min_deg"]), float(st_m["max_deg"]),
		", ".join(qm.map(func(x): return "%.4f" % x))])
	print("      ATTESI VUPIICS: media %.4f°, dev.std %.4f°, min %.4f°, max %.4f°, quantili 5/25/50/75/95 = [%s]" % [
		float(st_a["media_deg"]), float(st_a["dev_deg"]), float(st_a["min_deg"]), float(st_a["max_deg"]),
		", ".join(qa.map(func(x): return "%.4f" % x))])
	print("      KS: D = %.4f, valore critico 5%% = %.4f, p = %.4f | numeri mwc64x consumati %d in %d ms di fisica" % [
		float(ks["D"]), float(ks["critico5"]), float(ks["p"]), disegni, int(f.tempo_ms)])

	var q_diff_max := 0.0
	for i in qm.size():
		q_diff_max = maxf(q_diff_max, absf(float(qm[i]) - float(qa[i])))
	var media_attesa := float(st_a["media_deg"])
	var dev_attesa := float(st_a["dev_deg"])
	var errore_media := absf(float(st_m["media_deg"]) - media_attesa)
	var err_media_ammesso := maxf(3.0 * dev_attesa / sqrt(float(n_tiri)), 0.01)

	var d: Dictionary = {
		"n_tiri": n_tiri,
		"ampiezza_rad": snappedf(ampiezza, 0.000001),
		"ampiezza_gradi": snappedf(rad_to_deg(ampiezza), 0.0001),
		"media_gradi": snappedf(float(st_m["media_deg"]), 0.0001),
		"dev_std_gradi": snappedf(float(st_m["dev_deg"]), 0.0001),
		"min_gradi": snappedf(float(st_m["min_deg"]), 0.0001),
		"max_gradi": snappedf(float(st_m["max_deg"]), 0.0001),
		"media_attesa_gradi": snappedf(media_attesa, 0.0001),
		"dev_std_attesa_gradi": snappedf(dev_attesa, 0.0001),
		"ks_D": snappedf(float(ks["D"]), 0.0001),
		"ks_critico5": snappedf(float(ks["critico5"]), 0.0001),
		"ks_p": snappedf(float(ks["p"]), 0.0001),
		"quantili_misurati_gradi": qm.map(func(x): return snappedf(float(x), 0.0001)),
		"quantili_attesi_gradi": qa.map(func(x): return snappedf(float(x), 0.0001)),
		"numeri_mwc": disegni,
		"durata_ms": durata_ms,
	}
	numeri[etichetta] = d

	_prova("(b) %s: ogni angolo dei %d tiri viene da mwc64x e dalla formula di hitball.cpp (<= 1e-5 rad)" % [etichetta, n_tiri],
		tutti_da_mwc)
	_prova("(b) %s: media TPS %.4f° vicina all'attesa %.4f° (scarto %.4f°, ammesso 3 sigma = %.4f°)" % [
		etichetta, float(st_m["media_deg"]), media_attesa, errore_media, err_media_ammesso],
		errore_media <= err_media_ammesso)
	_prova("(b) %s: dev.std TPS %.4f° vicina all'attesa %.4f° (±12%%)" % [
		etichetta, float(st_m["dev_deg"]), dev_attesa], absf(float(st_m["dev_deg"]) / dev_attesa - 1.0) < 0.12)
	_prova("(b) %s: minimo/massimo TPS [%.4f°, %.4f°] dentro l'ampiezza attesa ±%.4f° e vicini a quelli attesi [%.4f°, %.4f°]" % [
		etichetta, float(st_m["min_deg"]), float(st_m["max_deg"]), rad_to_deg(ampiezza), float(st_a["min_deg"]), float(st_a["max_deg"])],
		absf(float(st_m["min_deg"])) <= rad_to_deg(ampiezza) + 0.01 and absf(float(st_m["max_deg"])) <= rad_to_deg(ampiezza) + 0.01
		and absf(float(st_m["min_deg"]) - float(st_a["min_deg"])) < 0.08 * rad_to_deg(ampiezza) + 0.02
		and absf(float(st_m["max_deg"]) - float(st_a["max_deg"])) < 0.08 * rad_to_deg(ampiezza) + 0.02)
	_prova("(b) %s: quantili 5/25/50/75/95 di TPS e attesi entro %.4f° (scarto max %.4f°)" % [
		etichetta, 0.20 * rad_to_deg(ampiezza), q_diff_max], q_diff_max <= 0.20 * rad_to_deg(ampiezza))
	_prova("(b) %s: Kolmogorov-Smirnov D = %.4f <= critico 5%% %.4f (p = %.4f): stessa distribuzione" % [
		etichetta, float(ks["D"]), float(ks["critico5"]), float(ks["p"])],
		float(ks["D"]) <= float(ks["critico5"]) and float(ks["p"]) >= 0.05)
	_prova("(b) %s: il generatore avanza come in partita (seme cambiato, %d numeri mwc64x consumati in %d ms)" % [
		etichetta, disegni, int(f.tempo_ms)], disegni > n_tiri and f.mondo.stato_seme() != seme)


func _prova_controllo_difficolta_zero() -> void:
	var f := _mondo(8.0, 0.0)
	if f == null or f.mondo == null:
		_prova("(b) controllo difficoltà 0: mondo C++ costruito", false)
		return
	f.mondo.imposta_seme(SEME_VUPIICS)
	var max_ang := 0.0
	var n := 40
	for k in n:
		var r := _sparo(f, false)
		var th := absf(rad_to_deg(float(r["theta"])))
		max_ang = maxf(max_ang, th)
	print("\n  (b) controllo difficoltà 0 (dispersione 8°): %d tiri, |angolo| massimo %.8f°" % [n, max_ang])
	numeri["diff0_max_gradi"] = snappedf(max_ang, 0.000001)
	_prova("(b) difficoltà 0: scatter_angle = dispersione × 0 = 0 -> nessun caso, angoli tutti 0 (max %.8f°)" % max_ang,
		max_ang <= 1.0e-5)


# ------------------------------------------------------------------------------------------------- confronto con VUPIICS
## Rigio in TPS una misura fatta da VUPIICS con VPX_MISURA2D sullo stesso tavolo sintetico (stessa geometria,
## dispersione 10°, difficoltà 0.5, profilo 10.8, velocità 2000 mm/s): per ogni ms si rimette lo stato del
## generatore registrato da VUPIICS (`caso`, come il banco delle prove 0,0 mm) e si confrontano posizione e velocità
## della pallina a ogni ms. `caso` = [el, hi32, lo32].
func _prova_vupiics_misura(percorso: String) -> void:
	var testo := FileAccess.get_file_as_string(percorso)
	var js = JSON.parse_string(testo)
	if not js is Dictionary or not js.has("prove"):
		_prova("confronto VUPIICS: file di misura leggibile (%s)" % percorso, false)
		return
	var prove: Array = js["prove"]
	var f := _mondo(10.0, 0.5)
	if f == null or f.mondo == null:
		_prova("confronto VUPIICS: mondo C++ costruito", false)
		return
	var v0 := VEL_MM_S / VEL_MM_S_PER_VPU_VPT
	var n_tiri := 0
	var n_ms := 0
	var max_pos := 0.0
	var max_pos_xy := 0.0
	var max_pos_z := 0.0
	var max_vel := 0.0
	var max_pos_ms := -1
	var ang_tps: Array = []
	var ang_vpx: Array = []
	var t0 := Time.get_ticks_msec()
	var angoli_vpx: Array = []
	var angoli_tps_rigiocati: Array = []
	for pr in prove:
		if not pr is Dictionary:
			continue
		var caso: Dictionary = {}
		for q in pr.get("caso", []):
			caso[int(q[0])] = q
		var cam: Array = pr.get("campioni", [])
		if cam.is_empty():
			continue
		# stato di partenza: posizione/velocità del campione 0 (in TPS la posizione è il CENTRO della pallina)
		var c0: Array = cam[0]
		var b: PallaVPX = f.nuova_pallina(Vector3(float(c0[1]), float(c0[2]), float(c0[3])),
			Vector3(float(c0[4]), float(c0[5]), 0.0), RAGGIO, 1.0)
		n_tiri += 1
		var ang_v := NAN
		var ang_t := NAN
		for i in range(1, cam.size()):
			var c: Array = cam[i]
			var el := int(c[0])
			if caso.has(el):
				var q: Array = caso[el]
				var hi := int(q[1])
				var lo := int(q[2])
				var seme: int = (hi << 32) | lo
				f.mondo.imposta_seme(seme)
			f.avanza_ms(1)
			n_ms += 1
			var dx := absf(float(c[1]) - b.pos.x)
			var dy := absf(float(c[2]) - b.pos.y)
			var dz := absf(float(c[3]) - b.pos.z)
			var dp := Vector3(float(c[1]), float(c[2]), float(c[3])).distance_to(b.pos)
			max_pos_xy = maxf(max_pos_xy, maxf(dx, dy))
			max_pos_z = maxf(max_pos_z, dz)
			var dv := Vector3(float(c[4]), float(c[5]), 0.0).distance_to(Vector3(b.vel.x, b.vel.y, 0.0))
			if dp > max_pos:
				max_pos = dp
				max_pos_ms = n_ms
			max_vel = maxf(max_vel, dv)
			if is_nan(ang_t) and b.vel.x < 0.0:
				ang_t = rad_to_deg(atan2(-b.vel.y, -b.vel.x))
			if is_nan(ang_v) and float(c[4]) < 0.0:
				ang_v = rad_to_deg(atan2(-float(c[5]), -float(c[4])))
		if not is_nan(ang_t):
			angoli_tps_rigiocati.append(ang_t)
		if not is_nan(ang_v):
			angoli_vpx.append(ang_v)
		if ang_tps.is_empty() and not is_nan(ang_t) and not is_nan(ang_v):
			ang_tps.append(ang_t)
			ang_vpx.append(ang_v)
		f.togli_pallina(b)
	var durata := Time.get_ticks_msec() - t0
	print("\n  CONFRONTO VUPIICS (misura %s): %d tiri, %d ms rigiocati in %d ms" % [percorso, n_tiri, n_ms, durata])
	print("      TPS contro VUPIICS a ogni ms (seme di VUPIICS rimesso a ogni ms): scarto max posizione %.9f VPU (%.9f mm) al ms %d, in x/y %.9f VPU, in z %.9f VPU, scarto max velocità %.9f VPU/VPT" % [
		max_pos, max_pos / VPU_PER_MM, max_pos_ms, max_pos_xy, max_pos_z, max_vel])
	if not ang_tps.is_empty():
		print("      primo rimbalzo: angolo TPS %.6f°, VUPIICS %.6f°" % [float(ang_tps[0]), float(ang_vpx[0])])
	# confronto delle distribuzioni misurate: VUPIICS vero contro i tiri di TPS (conf1, 10°/0.5)
	var tps_conf1: Array = _campioni_misurati.get("conf1_disp10_diff0.5", [])
	if angoli_vpx.size() >= 2 and tps_conf1.size() >= 2:
		var rad_v: Array = angoli_vpx.map(func(x): return deg_to_rad(float(x)))
		var st_v := _statistiche(rad_v)
		var st_t := _statistiche(tps_conf1)
		var ks_vt := _ks_due_campioni(tps_conf1, rad_v)
		print("      VUPIICS vero, %d tiri: media %.4f°, dev.std %.4f°, min %.4f°, max %.4f°" % [
			rad_v.size(), float(st_v["media_deg"]), float(st_v["dev_deg"]), float(st_v["min_deg"]), float(st_v["max_deg"])])
		print("      TPS conf1, %d tiri: media %.4f°, dev.std %.4f° | KS TPS/VUPIICS D = %.4f, critico 5%% = %.4f, p = %.4f" % [
			tps_conf1.size(), float(st_t["media_deg"]), float(st_t["dev_deg"]), float(ks_vt["D"]), float(ks_vt["critico5"]), float(ks_vt["p"])])
		numeri["vupiics_media_gradi"] = snappedf(float(st_v["media_deg"]), 0.0001)
		numeri["vupiics_dev_std_gradi"] = snappedf(float(st_v["dev_deg"]), 0.0001)
		numeri["vupiics_min_gradi"] = snappedf(float(st_v["min_deg"]), 0.0001)
		numeri["vupiics_max_gradi"] = snappedf(float(st_v["max_deg"]), 0.0001)
		numeri["ks_tps_vupiics_D"] = snappedf(float(ks_vt["D"]), 0.0001)
		numeri["ks_tps_vupiics_p"] = snappedf(float(ks_vt["p"]), 0.0001)
		_prova("confronto VUPIICS: distribuzione TPS (conf1) e VUPIICS vero hanno lo stesso aspetto: KS D = %.4f <= critico %.4f, p = %.4f; dev.std %.4f° contro %.4f°" % [
			float(ks_vt["D"]), float(ks_vt["critico5"]), float(ks_vt["p"]), float(st_t["dev_deg"]), float(st_v["dev_deg"])],
			float(ks_vt["D"]) <= float(ks_vt["critico5"]) and float(ks_vt["p"]) >= 0.05
			and absf(float(st_t["dev_deg"]) / maxf(float(st_v["dev_deg"]), 1e-9) - 1.0)
				< maxf(0.12, 3.0 / sqrt(2.0 * float(rad_v.size()))))
		# ogni angolo rigiocato in TPS coincide con quello di VUPIICS
		var max_ang_diff := 0.0
		for i in mini(angoli_tps_rigiocati.size(), angoli_vpx.size()):
			max_ang_diff = maxf(max_ang_diff, absf(float(angoli_tps_rigiocati[i]) - float(angoli_vpx[i])))
		print("      angolo d'uscita rigiocato in TPS contro VUPIICS: scarto max %.9f° su %d tiri" % [max_ang_diff, mini(angoli_tps_rigiocati.size(), angoli_vpx.size())])
		numeri["vupiics_angolo_scarto_max_gradi"] = snappedf(max_ang_diff, 0.000001)
	numeri["vupiics_tiri"] = n_tiri
	numeri["vupiics_ms"] = n_ms
	numeri["vupiics_scarto_pos_vpu"] = snappedf(max_pos, 0.000001)
	numeri["vupiics_scarto_xy_vpu"] = snappedf(max_pos_xy, 0.000001)
	numeri["vupiics_scarto_z_vpu"] = snappedf(max_pos_z, 0.000001)
	numeri["vupiics_scarto_pos_mm"] = snappedf(max_pos / VPU_PER_MM, 0.000001)
	numeri["vupiics_scarto_vel"] = snappedf(max_vel, 0.000001)
	_prova("confronto VUPIICS: stessa traiettoria su %d tiri / %d ms con lo stesso stato del generatore (x/y entro 0.001 VPU, velocità entro 0.001 VPU/VPT): scarto x/y %.9f VPU (%.9f mm), z %.9f, velocità %.9f" % [
		n_tiri, n_ms, max_pos_xy, max_pos_xy / VPU_PER_MM, max_pos_z, max_vel],
		n_tiri > 0 and n_ms > 0 and max_pos_xy <= 0.001 and max_vel <= 0.001)

# ------------------------------------------------------------------------------------------------- strumenti statistici
static func _campione_atteso(ampiezza_rad: float, n: int) -> Array:
	var hi := (SEME_RIFERIMENTO >> 32) & 0xffffffff
	var lo := SEME_RIFERIMENTO & 0xffffffff
	var out: Array = []
	out.resize(n)
	for i in n:
		var r := _mwc_passo(hi, lo)
		hi = int(r[0]); lo = int(r[1])
		out[i] = _theta_formula(_rand_mt_m11(int(r[2])), ampiezza_rad)
	return out


static func _statistiche(campione: Array) -> Dictionary:
	var n := campione.size()
	var somma := 0.0
	var minimo := INF
	var massimo := -INF
	for x in campione:
		var v := float(x)
		somma += v
		minimo = minf(minimo, v)
		massimo = maxf(massimo, v)
	var media := somma / float(n)
	var sq := 0.0
	for x in campione:
		var d := float(x) - media
		sq += d * d
	var dev := sqrt(sq / float(n))
	var ord: Array = campione.duplicate()
	ord.sort()
	# quantili 5, 25, 50, 75, 95 per interpolazione lineare (tipo 7)
	var quantili: Array = []
	for q in [0.05, 0.25, 0.5, 0.75, 0.95]:
		var pos := float(q) * float(n - 1)
		var i0 := int(floor(pos))
		var i1 := mini(i0 + 1, n - 1)
		var f := pos - float(i0)
		quantili.append(rad_to_deg(lerpf(float(ord[i0]), float(ord[i1]), f)))
	return {
		"media": media, "dev": dev, "min": minimo, "max": massimo, "quantili": quantili,
		"media_deg": rad_to_deg(media), "dev_deg": rad_to_deg(dev),
		"min_deg": rad_to_deg(minimo), "max_deg": rad_to_deg(massimo),
	}


static func _ks_due_campioni(a: Array, b: Array) -> Dictionary:
	var aa: Array = a.duplicate()
	var bb: Array = b.duplicate()
	aa.sort()
	bb.sort()
	var n := aa.size()
	var m := bb.size()
	var i := 0
	var j := 0
	var d := 0.0
	while i < n and j < m:
		var x := minf(float(aa[i]), float(bb[j]))
		while i < n and float(aa[i]) <= x:
			i += 1
		while j < m and float(bb[j]) <= x:
			j += 1
		d = maxf(d, absf(float(i) / float(n) - float(j) / float(m)))
	while i < n:
		i += 1
		d = maxf(d, absf(float(i) / float(n) - 1.0))
	while j < m:
		j += 1
		d = maxf(d, absf(1.0 - float(j) / float(m)))
	var ne := float(n * m) / float(n + m)
	var radice := sqrt(ne)
	var lam := (radice + 0.12 + 0.11 / radice) * d
	var p := 0.0
	if lam < 0.2:
		p = 1.0
	else:
		for k in range(1, 101):
			var segno := 1.0 if (k % 2) == 1 else -1.0
			p += segno * exp(-2.0 * float(k * k) * lam * lam)
		p = clampf(2.0 * p, 0.0, 1.0)
	return {"D": d, "p": p, "critico5": 1.36 * sqrt(float(n + m) / float(n * m))}
