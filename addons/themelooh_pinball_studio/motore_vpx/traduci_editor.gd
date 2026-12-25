# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## TRADUZIONE DEI MURI DISEGNATI NELL'EDITOR IN PEZZI DI VUPIICS (compito F4a, 17/12/2026).
##
## Un tavolo disegnato in TPS descrive i muri in millimetri (`desc["muri"]`: `punti`, `chiuso`, `pieno`, `tipo`
## legno/metallo/gomma, `altezza`, `fionde_tratti`, `passa_pallina`, `lamina`, `livello`). Qui ogni muro diventa il
## pezzo equivalente di VUPIICS (stessi campi del formato JSON di `tavolo/parts/*.json`: `$type` «surface» o
## «rubber», `dragpoints` con center/smooth/slingshot, altezze, valori fisici, `collidable`, `overwrite_physics`…),
## nelle unità di VUPIICS (VPU = 0,53975 mm, cioè mm × 50/26.9875; assi uguali all'editor: y verso il basso).
## Poi `forme(tavolo)` chiede le forme d'urto al codice ORIGINALE di VUPIICS (`MotoreVPX.forme_muro` /
## `MotoreVPX.forme_gomma`, F2) e le restituisce nel formato «urti_tutti» della cottura.
##
## Regole di traduzione (analisi F4, approccio A: tradurre, non inventare):
##  - muro chiuso o `pieno` → pezzo «surface» con il poligono dei suoi punti;
##  - muro aperto `metallo` → pezzo «surface» SOTTILE chiuso attorno alla linea: ±`lamina` (mezzo spessore
##    dell'editor, predefinito 1,5 mm) con le punte arrotondate, come la lamina del motore vecchio;
##  - muro aperto `legno` → pezzo «surface» col blocco verso l'esterno (80 mm come l'editor). Il blocco PARTE DALLA
##    LINEA: la faccia che la pallina tocca è la linea stessa. Il motore vecchio teneva la linea come collisione e il
##    blocco (6→80 mm dietro) come rete di sicurezza contro i tunnelling di Godot; in VUPIICS la collisione è continua
##    (§ LineSeg::HitTest, `bnd / -bnv`), quindi la faccia del blocco DEVE stare sulla linea: se partisse 6 mm dietro,
##    la pallina affonderebbe di 6 mm prima di toccare qualcosa e il muro effettivo sarebbe 6 mm più esterno;
##  - tratti `fionda` (`fionde_tratti`, o `fionda` per punto di controllo) → `slingshot` sui punti del pezzo
##    «surface»: solo la Surface di VUPIICS sa essere fionda (`LineSegSlingshot`, `Surface::AddLine`); una `gomma`
##    con tratti-fionda diventa quindi una Surface (una gomma di VUPIICS non spinge);
##  - `gomma` → pezzo «rubber» di VUPIICS. La gomma di VUPIICS è sempre un anello chiuso (`Rubber::GetSplineVertex`:
##    «prev and next wrap around as rubbers always loop», `GetRgVertex(vv, true, …)`): una gomma chiusa dell'editor
##    diventa un rubber con i suoi punti; una gomma APERTA diventa un anello sottile chiuso attorno alla linea (due
##    tratte parallele a ±0,1 mm): il tubo del rubber (spessore 8 VPU) la ricopre e la pallina trova la stessa gomma;
##  - `passa_pallina` = vero → nessun pezzo (come oggi);
##  - predefiniti fisici = quelli di VUPIICS (`core/Settings_properties.inl`, DefaultPropsWall e DefaultPropsRubber):
##    muro 0.3 / 0.0 / 0.3 / 0°, soglia 2, alto 50 VPU; gomma 0.8 / 0.3 / 0.6 / 5°, spessore 8, alta e colpita a 25 VPU.
## F4b (18/12/2026, 19/12/2026): anche i PEZZI CHE SI MUOVONO diventano pezzi di VUPIICS (palette → flipper, bumper,
## fionde → surface con «slingshot», lancio → plunger, buche e kickback → kicker, spinner, cancelli e muri
## `senso_unico` → gate a senso unico, porte → surface spegnibile o gate a due sensi, bersagli → hittarget, sensori →
## trigger), con gli stessi campi del JSON dei pezzi di VUPIICS e i suoi predefiniti; `dati_motore(tavolo)` mette insieme i dati di una cottura (`urti_tutti`, `fisica` con palette,
## bumper, fionde e molle, `tavolo.bordi`, `elementi`) così che `CaricaVPX` costruisca il mondo come per un tavolo cotto.
## F4c (19/12/2026): anche le RAMPE diventano pezzi «ramp» di VUPIICS (dragpoints con position_z, height_bottom/top,
## width_bottom/top, type piatta/fili, pareti, filo: stessi campi del JSON dei pezzi e predefiniti di
## core/Settings_properties.inl 1230-1256; le forme le dà `MotoreVPX.forme_rampa`, codice originale di VUPIICS), i NASTRI
## danno i loro muri/rampa (CurveEditor.genera_nastri), e la CORSIA DI LANCIO aggiunge il cancelletto a senso unico del
## canale curvo (`tavolo["cancello"]` → gate) e la forza giusta della molla (l'editor lancia a `lancio_max` mm/s, non ai
## 1036 mm/s dei predefiniti del pistone di VUPIICS; E12 Passo 7: se `lancio["speed_fire"]` è scritta, vince lei).
## Nessun nome di tavolo o di pezzo qui dentro: vale per qualunque tavolo disegnato in TPS.
class_name TraduciEditor

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
## E12 (20/12/2026): predefiniti di VUPIICS copiati per script (motore_vpx/predefiniti_vpx.gd).
const P = preload("res://addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd")

## mm → unità di VPX (VUPIICS renderer/Export2D.cpp: `vpu_per_mm = 50.0 / 26.9875`; 1 VPU = 0,53975 mm)
const VPU_PER_MM := 50.0 / 26.9875

# --- E12 (20/12/2026, Passi 2-7): i predefiniti dei PEZZI di VUPIICS stanno tutti in predefiniti_vpx.gd (P.*),
# copiati per script da core/Settings_properties.inl e dagli enum di vpinball_standalone_i.h: un solo posto (regola 16/12).
# Qui restano solo le costanti che NON vengono da lì:
#  - bumper: elasticità e attrito sono i predefiniti di HitObject (physics/collide.h 141-144: 0.3 / 0.0 / 0.3 / 0)
#    perché Bumper::PhysicSetup non li cambia;
#  - punte d'urto del kicker (parts/kicker.cpp 100: 0,6 e 0,75);
#  - unità e pallina (physconst.h: 1 VPU = 0,53975 mm, 1 VPT = 10 ms, DEFAULT_BALL_SIZE, massa 1);
#  - la «pelle» di VPX (physconst.h 57: PHYS_SKIN = 25). ---
const BUMPER_ELASTICITA := 0.3
const BUMPER_ATTRITO := 0.3
const BUCA_RIDUZIONE_LEGACY := 0.6
const BUCA_RIDUZIONE_SCARICO := 0.75
const MM := 26.9875 / 50.0              # 1 unità di VPX in mm (physconst.h; = 1 / VPU_PER_MM)
const VPT := 0.01                       # 1 VPT = 10 ms (forze: VPU per VPT → mm/s = × MM / VPT)
const PALLINA_RAGGIO := 25.0            # DEFAULT_BALL_SIZE (physconst.h 58; in predefiniti_vpx.gd PALLINA_RAGGIO)
const PALLINA_MASSA := 1.0
## E11b fase 3 (19/12/2026): BANCA DI HitTarget PER UN BERSAGLIO MOBILE (`tavolo["bersagli_mobili"]`). VUPIICS non
## sposta la collisione di un HitTarget (put_X/put_Y scrivono solo il disegno: HitTarget::PhysicSetup si fa una volta),
## quindi il bersaglio mobile diventa N HitTarget fissi `<id>@k` lungo da→a, uno solo su alla volta (IsDropped): TPS li
## commuta con la formula dell'editor (tavolo_fisico.gd:1903-1906). Regola del numero N (vale per tutti i tavoli):
##  - passo (distanza fra due posizioni) <= META' della larghezza della faccia del bersaglio (dim.x × 0,5) e comunque
##    mai oltre 7 mm (la pallina è 27 mm: fra una posizione e l'altra non ci sta); minimo 0,5 mm per non esplodere con
##    bersagli microscopici;
##  - N = ceil(lunghezza da→a / passo) + 1, con N minimo 2 (anche se da == a) e massimo 64 dichiarato: oltre
##    63 × 7 = 441 mm di corsa il passo cresce oltre i 7 mm (resta il minimo N = 64).
const BERSAGLIO_MOBILE_PASSO_MAX := 7.0
const BERSAGLIO_MOBILE_PASSO_MIN := 0.5
const BERSAGLIO_MOBILE_N_MIN := 2
const BERSAGLIO_MOBILE_N_MAX := 64
# E11a (19/12/2026): CAMPI dell'editor con un equivalente NATIVO in VUPIICS. Il campo va su un pezzo Trigger CERCHIO
# (TriggerShape 4 = TriggerButton, core/vpinball.idl 83-95: in VUPIICS parts/trigger.cpp 152-166 crea un
# TriggerHitCircle dal centro al raggio, in z dal piano fino a piano + hit_height) e la fisica la fa la classe di
# core.vbs: «attira»/«pozzo»/«magnete» -> cvpmMagnet (core.vbs 1361-1434), «gira» -> cvpmTurntable (1439-1534).
# E11b: anche «pozzo» (cvpmMagnet senza GrabCenter) e «magnete» (cvpmMagnet con GrabCenter) sono Trigger + core.vbs.
# TurnTable: TriggerShape 4, hit_height 50, Visible false; parts/magna1.json: timer_enabled false, timer_interval 100;
# il timer vero lo accende core.vbs con InitTimer: 40 \ 4 = 10 ms, core.vbs 198).
const CAMPO_TIPI_NATIVI := ["attira", "gira", "pozzo", "magnete"]
const CAMPO_TRIGGER_PREFISSO := "tps_campo_"
const CAMPO_TRIGGER_FORMA := 4            # TriggerShape::TriggerButton (core/vpinball.idl 83-95)
const CAMPO_TRIGGER_ALTEZZA := 50.0
const CAMPO_TRIGGER_INTERVALLO := 100
const CAMPO_RAGGIO_PREDEFINITO := 60.0    # editor/schede.gd 98: predefinito del campo
# E11a: il timer lento che serve a vpmTimer.AddTimer (accensione «acceso_per» di un campo da un sensore). In ogni tavolo
# VPX c'è un pezzo Timer chiamato «PulseTimer»: core.vbs 2546 ha già `Sub PulseTimer_Init : vpmTimer.InitTimer Me, False`,
# cioè 40 ms (conTimerPulse, core.vbs 84) e la Sub PulseTimer_Timer → vpmTimer.Update che fa scattare gli AddTimer. Come
const CAMPO_TIMER_PULSE := "PulseTimer"
const CAMPO_TIMER_PULSE_INTERVALLO := 100
# spessore della "pelle" di VPX (physics/physconst.h riga 57: PHYS_SKIN = 25, il raggio della pallina)
const PELLE := 25.0

# --- F4c (19/12/2026): predefiniti della RAMPA (core/Settings_properties.inl 1230-1256, DefaultPropsRamp) ---
# Valori copiati dal testo di VUPIICS con uno script (nessun numero scritto a mano).
# tipi di rampa di VPX (core/generated/vpinball_standalone_i.h righe 671-676, enum RampType), copiati con script
# E8 (19/12/2026): la rampa dell'editor è SOLIDA dove è bassa (`motore/tavolo_fisico.gd` 815-907: `_crea_solido_rampa` /
# `_pareti_rampa`): sotto `libero_sotto_rampa` mm dal piano del livello due pareti laterali a ±mezza larghezza dal piano
# fino a oltre la pallina, con invito svasato all'imbocco a terra e chiusure inclinate ai capi del tratto basso. Il pezzo
# «ramp» di VUPIICS è invece un guscio sottile: fra il diametro della pallina (27 mm) e i 32 mm del margine la pallina
# entra di lato sotto la rampa e resta incastrata dove il varco si stringe. Questi predefiniti sono quelli dell'editor
# (`tavolo_fisico.gd` 822-825, 843, 900-907).
const RAMPA_LIBERO_SOTTO := 32.0   # `tavolo_fisico.gd` 822 LIBERO_SOTTO_RAMPA
const RAMPA_MEZZA := 19.0          # `tavolo_fisico.gd` 823 MEZZA_RAMPA (rampa disegnata: 38 mm di larghezza)
const RAMPA_INVITO := 25.0         # `tavolo_fisico.gd` 824 INVITO_RAMPA
const RAMPA_INVITO_LUNGO := 30.0   # `tavolo_fisico.gd` 825 INVITO_LUNGO
const RAMPA_CHIUSURA_LUNGO := 30.0 # `tavolo_fisico.gd` 906: punta della chiusura 30 mm verso la parte alta
const RAMPA_PARETE_SPESSORE := 2.0 # mm: spessore della fascia-parete (Surface chiusa) tradotta
const RAMPA_PARETE_MARGINE := 0.5  # mm fuori dal bordo: non tocca la pallina che corre SULLA rampa (che arriva al bordo)
const RAMPA_PARETE_SEMPLIFICA := 0.25 # mm: tolleranza per togliere i punti inutili delle pareti diritte
# E9 (19/12/2026): EVENTI DI RAMPA. Nei tavoli VPX nascono da pezzi Trigger messi all'imbocco e in cima alla rampa
# (lo script riceve Trigger_Hit). Qui ogni rampa dell'editor produce gli stessi due Trigger di VUPIICS, alla quota
# della rampa in quei punti; TavoloVPX trasforma i loro urti in `rampa_entrata` / `rampa` / `rampa_fallita` con le
# regole dell'editor (motore/tavolo_fisico.gd 909-940 e 1215-1249):
#  - rettangolo di 10 mm di profondità come l'area d'imbocco dell'editor (tavolo_fisico.gd 919 `_rett(Vector2(largo_bocca, 10))`);
#  - bocca larga `bocca_rampa` del tavolo (predefinito 40 mm); per un nastro largo (mezze) almeno la larghezza del
#    nastro meno 6 mm (tavolo_fisico.gd 916-918);
#  - velocità minima per salire `imbocco_min` del pezzo, predefinito 150 mm/s (tavolo_fisico.gd 930).
const RAMPA_TRIGGER_IMBOCCO := "@rampa_imbocco"
const RAMPA_TRIGGER_FINE := "@rampa_fine"
const RAMPA_TRIGGER_PROFONDITA := 10.0
const RAMPA_BOCCA_PREDEFINITA := 40.0
const RAMPA_IMBOCCO_MIN := 150.0


# --- F16 (21/12/2026): la gravità/pendenza PROPRIA del tavolo disegnato arriva al motore VPX ---
# In VUPIICS la gravità del tavolo nasce da pendenza e forza (core/player.cpp:654-657: la pendenza è
# lerp(minSlope, maxSlope, difficulty), poi PhysicsEngine::SetGravity la trasforma in un vettore
# (0, sin(pendenza)·forza, −cos(pendenza)·forza)); la forza predefinita di un tavolo nuovo è
# DEFAULT_TABLE_GRAVITY × GRAVITYCONST = 0,97 × 1,81751 (physics/physconst.h righe 16 e 45,
# ponte/mondo_vpx.h riga 276). Nel motore dell'editor `fisica.gravita` è l'accelerazione in mm/s² della
# pallina CHE ROTOLA sul piano (motore/binario.gd 97-100; editor/fisica_vpx.gd 191-199: per una sfera piena
# I = 2/5 m r² è 5/7 della gravità piena, come in VUPIICS physics/hitball.cpp). Qui si inverte tenendo la
# forza predefinita di VUPIICS: la pendenza è quella che dà la stessa accelerazione di rotolamento
#   gravita (mm/s²) = 5/7 · sin(pendenza) · forza (VPU/VPT²) · MM / VPT².
const GRAVITA_TERRA := 1.81751             # physics/physconst.h 45: GRAVITYCONST (fisica.gravita_terra della cottura)
const GRAVITA_VPX := 0.97 * 1.81751        # physics/physconst.h 16 e 45: DEFAULT_TABLE_GRAVITY × GRAVITYCONST
const ROTOLAMENTO_SFERA := 5.0 / 7.0       # hitball.cpp / fisica_vpx.gd 193 (sfera piena)

# --- F4c (19/12/2026): rampa, nastri e corsia di lancio ---
# larghezza predefinita di una rampa disegnata senza `larghezza`: 38 mm = 2 x MEZZA_RAMPA (motore/tavolo_fisico.gd
# riga 820 `MEZZA_RAMPA := 19.0`; editor/schede.gd riga 253 `larghezza`, pred 38)
const RAMPA_LARGHEZZA_PREDEFINITA := 38.0
# vecchiaia del nastro sollevato: `pareti_sx`/`pareti_dx` dicono se le pareti ci sono, `altezza_pareti` quanto sono alte
# (editor/schede.gd righe 199-207; un nastro senza questi campi usa 25 mm)
const NASTRO_ALTEZZA_PARETI := 25.0
# il cancelletto della corsia di lancio (tavolo["cancello"]: i due capi del varco fra i due archi del canale) diventa un
# gate a senso unico con questo nome
const CANCELLO_CORSIA := "cancello_corsia"

# --- quote del disegno dell'editor (mm) ---
const LAMINA_PREDEFINITA := 1.5       # mezzo spessore della lamina metallo (tavolo_fisico.gd: clamp 0,1..3 mm)
const LAMINA_MIN := 0.1
const LAMINA_MAX := 3.0
# E11b (19/12/2026): pezzi ESCLUSIVI di TPS fatti con pezzi nativi di VUPIICS (+ core.vbs dallo script generato).
const LAMINA_LAME := 2.0              # mezzo spessore della lama (tavolo_fisico.gd:1416 `_lamina(..., 2.0)`)
const CAPTIVE_PASSI_COLLARE := 12     # passi del semicerchio del collare (mWall di cvpmCaptiveBall)
const CAPTIVE_TRIGGER_RAGGIO := 30.0  # mm dal centro di casa: il Trigger (mTrig) vede la pallina prima del collare
const CAPTIVE_BERSAGLIO_EXTRA := 4.0  # mm oltre il raggio della pallina (tavolo_fisico.gd:1692 `r_pallina + 4.0`)
# E11b: il collare (mWall di cvpmCaptiveBall) sta 2 mm FUORI dalla pallina prigioniera: la pallina prigioniera e' una
# pallina vera del motore VPX (raggio r_pallina) e non deve toccare la pallina di gioco prima del collare; la pallina
# di gioco tocca cosi' il collare a r_pallina + 2 mm + r_pallina (differenza dichiarata di 2 mm rispetto all'editor).
const CAPTIVE_GIOCO_COLLARE := 2.0
const LEGNO_SPESSORE := 80.0          # blocco di legno dietro la linea (come l'editor: 80 mm)
const GOMMA_APERTA_SEPARAZIONE := 0.1 # metà distanza fra le due tratte del giro sottile di una gomma aperta (mm)
const PASSI_RACCORDO := 8             # suddivisioni del semicerchio alle punte della lamina metallica
const EPS_PUNTI := 0.01               # mm: punti consecutivi più vicini di così sono lo stesso punto

# --- E11d (20/12/2026): INNESTI (incroci comunicanti a metà rampa) col motore VPX ---
# In VPX non esiste il «cambio binario»: un autore devia la pallina con un pezzo nativo commutabile (Surface/Wall
# sottile con Collidable, come le lame di E11b) messo di sbieco nell'incrocio. Qui ogni innesto produce DUE Surface
# (una per senso di arrivo: A→B e B→A) + un Trigger d'incrocio (come i Trigger delle rampe di E9).
# Perché due muri e non uno solo: lo specchio che manda la direzione d'arrivo t_in su quella d'uscita t_out ha la
# normale lungo la bisettrice; siccome la pallina è un cerchio di raggio r, il CENTRO deve riflettersi sulla bisettrice
# passante per il punto d'incrocio X, quindi la faccia del muro (che la pallina tocca col suo bordo) sta a r dalla
# bisettrice, DAL LATO opposto alla pallina che arriva. Per i due sensi il lato è opposto: un solo muro centrato sulla
# bisettrice sposta il centro di r·√2 (19,1 mm con r = 13,5) verso il bordo del corridoio d'uscita (misurato: con la
# pallina a 5 mm dal centro il muro centrato la fa uscire di lato e cadere dalla rampa; vedi E11d_rapporto).
# Perché la riflessione sia esattamente geometrica (t_in → t_out): Elasticity 1.0, Friction 0, Scatter 0 (nessun
# numero a occhio: è la condizione di uno specchio piano; i predefiniti 0.3/0.3 perderebbero 28° di direzione).
const INNESTO_PREFISSO := "tps_inn_"
const INNESTO_MURO_SPESSORE := 0.5     # mm: spessore del pezzo Surface-deviatore (la faccia utile è quella verso la pallina)
const INNESTO_MURO_MARGINE := 2.0      # mm oltre il corridoio d'arrivo per lato (copre l'endTolerance della linea)
const INNESTO_ELASTICITA := 1.0
const INNESTO_ATTRITO := 0.0
const INNESTO_TRIGGER_EXTRA := 2.0     # mm: raggio del Trigger d'incrocio oltre mezza larghezza della rampa
const INNESTO_ZONA_MARGINE := 2.0      # mm: margine della «zona d'incrocio» (nessun cambio di Collidable mentre è occupata)


## E14 (20/12/2026): ORDINE DEI PEZZI DI UN TAVOLO DISEGNATO NEL PACK VPX (lo stesso che usa l'esportatore): un pezzo
## per gruppo, senza doppioni, più i Trigger di rampa (trigger_rampe) in fondo. È anche l'ordine in cui il motore C++
## costruisce l'albero degli urti quando gioca il pack in VUPIICS (`ordine_urti` = «costruzione»): per giocare identici
## i due motori vedono le stesse forme nello stesso ordine.
const GRUPPI_PARTI := ["muri", "muri_rampe_solide", "rampe", "nastri", "palette", "bumper", "torrette", "elastici",
	"fionde", "lanciatore", "buche", "kickback", "spinner", "cancelli", "porte_surface", "bersagli", "sensori",
	"territori", "campi", "timer_pulse", "captive", "lame", "innesti"]

static func gruppo_parti(g: String, tavolo: Dictionary) -> Array:
	match g:
		"muri": return muri(tavolo)
		"muri_rampe_solide": return muri_rampe_solide(tavolo)
		"rampe": return rampe(tavolo)
		"nastri": return nastri(tavolo)
		"palette": return palette(tavolo)
		"bumper": return bumper(tavolo)
		"torrette": return torrette(tavolo)
		"elastici": return elastici(tavolo)
		"fionde": return fionde(tavolo)
		"lanciatore": return lanciatore(tavolo)
		"buche": return buche(tavolo)
		"kickback": return kickback(tavolo)
		"spinner": return spinner(tavolo)
		"cancelli": return cancelli(tavolo)
		"porte_surface": return porte_surface(tavolo)
		"bersagli": return bersagli(tavolo)
		"sensori": return sensori(tavolo)
		"territori": return territori(tavolo)
		"campi": return campi(tavolo)
		"timer_pulse": return timer_pulse(tavolo)
		"captive": return captive(tavolo)
		"lame": return lame(tavolo)
		"innesti": return innesti(tavolo)
	return []


## Tutti i pezzi del tavolo tradotti (dizionari col formato JSON dei pezzi di VUPIICS), in un unico elenco ordinato e
## senza doppioni (vince il primo con quel nome, maiuscole/minuscole uguali). Comprende i Trigger di rampa.
static func parti_ordinate(tavolo: Dictionary) -> Array:
	var out: Array = []
	var visti := {}
	for g in GRUPPI_PARTI:
		for p in gruppo_parti(g, tavolo):
			if not p is Dictionary or (p as Dictionary).is_empty():
				continue
			var n := str((p as Dictionary).get("name", ""))
			if n == "" or visti.has(n.to_lower()):
				continue
			visti[n.to_lower()] = true
			out.append(p)
	for e in trigger_rampe(tavolo):
		if not e is Dictionary:
			continue
		var tp = e.get("pezzo", {})
		if not tp is Dictionary:
			continue
		var n2 := str((tp as Dictionary).get("name", ""))
		if n2 == "" or visti.has(n2.to_lower()):
			continue
		visti[n2.to_lower()] = true
		out.append(tp)
	return _rampe_con_forme_esatte(tavolo, out)


## E14 (20/12/2026): PER LE RAMPE CHE SI INCROCIANO il pack porta le forme d'urto esatte (`shape_override` nel pezzo:
## le stesse che il nostro motore costruisce con `_forme_rampa_tagliate`, con le pareti tagliate dove l'altra rampa
## passa). VUPIICS, caricando il pack, le usa al posto di quelle che rigenererebbe dalla rampa (che avrebbero le pareti
## intere e fermerebbero la pallina dell'altra rampa): così il tavolo disegnato giocato in VUPIICS ha le stesse identiche
## forme del nostro motore, nello stesso ordine. Per le rampe senza incroci il campo non c'è (niente cambia).
static func _rampe_con_forme_esatte(tavolo: Dictionary, parti: Array) -> Array:
	if not ClassDB.class_exists("MotoreVPX"):
		return parti
	var zone: Dictionary = _zone_pareti_rampe(tavolo)
	if zone.is_empty():
		return parti
	var prof := profilo_109(tavolo)
	var mat := materiali_motore(tavolo)
	var out: Array = []
	for p in parti:
		if not p is Dictionary or str((p as Dictionary).get("$type", "")) != "ramp":
			out.append(p)
			continue
		var nome := str((p as Dictionary).get("name", ""))
		var z: Array = zone.get(nome, [])
		if z.is_empty():
			out.append(p)
			continue
		var forme: Array = _forme_rampa_tagliate(MotoreVPX.forme_rampa(_dati_rampa(p, prof, mat)), z)
		var testo := ""
		var ok := true
		for f in forme:
			if not f is Dictionary:
				ok = false
				break
			var t := str((f as Dictionary).get("tipo", ""))
			var pt: Array = (f as Dictionary).get("p", []) if (f as Dictionary).get("p") is Array else []
			var bx: Array = (f as Dictionary).get("box", []) if (f as Dictionary).get("box") is Array else []
			var riga := ""
			match t:
				"linea":
					if pt.size() < 4 or bx.size() < 6:
						ok = false
						break
					riga = "l,%s,%s,%s,%s,%s,%s" % [_num_testo(pt[0]), _num_testo(pt[1]), _num_testo(pt[2]), _num_testo(pt[3]),
						_num_testo(bx[2]), _num_testo(bx[5])]
				"punto":
					if pt.size() < 2 or bx.size() < 6:
						ok = false
						break
					riga = "p,%s,%s,%s,%s" % [_num_testo(pt[0]), _num_testo(pt[1]), _num_testo(bx[2]), _num_testo(bx[5])]
				"filo":
					if pt.size() < 6:
						ok = false
						break
					riga = "f,%s,%s,%s,%s,%s,%s" % [_num_testo(pt[0]), _num_testo(pt[1]), _num_testo(pt[2]),
						_num_testo(pt[3]), _num_testo(pt[4]), _num_testo(pt[5])]
				"triangolo":
					if pt.size() < 9:
						ok = false
						break
					riga = "t,%s,%s,%s,%s,%s,%s,%s,%s,%s" % [_num_testo(pt[0]), _num_testo(pt[1]), _num_testo(pt[2]),
						_num_testo(pt[3]), _num_testo(pt[4]), _num_testo(pt[5]),
						_num_testo(pt[6]), _num_testo(pt[7]), _num_testo(pt[8])]
				_:
					ok = false
			if not ok:
				break
			if testo != "":
				testo += ";"
			testo += riga
		if not ok or testo == "":
			out.append(p)
			continue
		var copia: Dictionary = (p as Dictionary).duplicate()
		copia["shape_override"] = testo
		out.append(copia)
	return out


## Un numero come testo a precisione piena (stessa rappresentazione di EsportaVPX.testo_json/VUPIICS strtof).
static func _num_testo(v) -> String:
	var t := String.num_scientific(float(v))
	if not t.contains(".") and not t.contains("e") and not t.contains("E"):
		t += ".0"
	return t


## I muri del tavolo tradotti in pezzi di VUPIICS (Dizionari col formato JSON dei pezzi di VUPIICS, in VPU).
## Un muro può dare un solo pezzo (surface o rubber); i muri `passa_pallina` e quelli senza punti non danno niente.
## F4c: se un nastro piatto non ha ancora i suoi muri generati nel tavolo (`<id>@sx` / `<id>@dx`, che l'editor crea con
## CurveEditor.genera_nastri), si generano qui con le stesse formule (leggendo il solo `tavolo["nastri"]`).
static func muri(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("muri", [])
	if not elenco is Array:
		return out
	var da_nastro_gia := {}
	for i in elenco.size():
		var m = elenco[i]
		if not m is Dictionary:
			continue
		if m.has("da_nastro"):
			da_nastro_gia[str(m["da_nastro"])] = true
		if bool(m.get("passa_pallina", false)):
			continue
		# F12: un muro `senso_unico` non è un muro solido con un verso: nell'editor è il SegmentShape2D a senso unico
		# (una sola collisione, `one_way_collision`), che ferma la pallina che scende. In VUPIICS l'unico pezzo a senso
		# unico è il Gate (cancello che si apre e `blockseg` rigido dal lato chiuso): qui NON si crea anche la surface
		# (altrimenti il muro fermerebbe la pallina da tutti e due i lati), solo i Gate di `cancelli()`.
		if bool(m.get("senso_unico", false)):
			continue
		var pezzo := _pezzo(tavolo, m, i)
		if not pezzo.is_empty():
			out.append(pezzo)
	var gen: Array = _nastri_generati(tavolo)["muri"]
	for k in gen.size():
		var mn: Dictionary = gen[k]
		if da_nastro_gia.has(str(mn.get("da_nastro", ""))):
			continue
		var pezzo_n := _pezzo(tavolo, mn, elenco.size() + k)
		if not pezzo_n.is_empty():
			out.append(pezzo_n)
	return out


## Le forme d'urto dei SOLI MURI del tavolo, generate col codice ORIGINALE di VUPIICS (F2) a partire dai pezzi di
## `muri(tavolo)`, nel formato «urti_tutti» della cottura (stessi campi: parte, tipo, ruolo, p, box, elasticita…).
static func forme_muri(tavolo: Dictionary) -> Array:
	var out: Array = []
	if not ClassDB.class_exists("MotoreVPX"):
		return out
	var prof := profilo_109(tavolo)
	var mat := materiali_motore(tavolo)
	for pezzo in muri(tavolo):
		if not pezzo is Dictionary:
			continue
		match str(pezzo.get("$type", "")):
			"surface":
				out.append_array(MotoreVPX.forme_muro(_dati_muro(pezzo, prof, mat)))
			"rubber":
				out.append_array(MotoreVPX.forme_gomma(_dati_gomma(pezzo, prof, mat)))
	return out


## TUTTE le forme d'urto del tavolo nel formato «urti_tutti» della cottura: i muri (F4a, col codice originale di
## VUPIICS), poi le fionde (surface con slingshot, sempre col codice originale), i bumper, le palette e la molla
## (F4b), con le formule e i riquadri che la cottura di VUPIICS scrive (`Export2D.cpp` 6140-6250).
static func forme(tavolo: Dictionary) -> Array:
	var out := forme_muri(tavolo)
	if ClassDB.class_exists("MotoreVPX"):
		var prof := profilo_109(tavolo)
		var mat := materiali_motore(tavolo)
		for p in fionde(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
		for p in elastici(tavolo):
			out.append_array(MotoreVPX.forme_gomma(_dati_gomma(p, prof, mat)))
		for p in porte_surface(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
		# E11c (20/12/2026): dove due rampe si incrociano e le pareti dell'una fermerebbero la pallina dell'altra,
		# quelle pareti si tolgono nella zona dell'incrocio (vedi `_zone_pareti_rampe`)
		var zone_incroci: Dictionary = _zone_pareti_rampe(tavolo)
		for p in rampe(tavolo):
			var forme_rampa: Array = MotoreVPX.forme_rampa(_dati_rampa(p, prof, mat))
			var zone_p: Array = zone_incroci.get(str(p.get("name", "")), [])
			if not zone_p.is_empty():
				forme_rampa = _forme_rampa_tagliate(forme_rampa, zone_p)
			out.append_array(forme_rampa)
		# E8: le pareti solide dove la rampa è bassa (regola dell'editor, tradotta in Surface di VUPIICS)
		for p in muri_rampe_solide(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
		# E11b: le lame (due surface per posizione) e il collare della pallina prigioniera
		for p in lame(tavolo):
			out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
		for p in captive(tavolo):
			if str(p.get("$type", "")) == "surface":
				out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
		# E11d: i muri-deviatori degli innesti (due Surface per incrocio) e i loro Trigger
		for p in innesti(tavolo):
			match str(p.get("$type", "")):
				"surface":
					out.append_array(MotoreVPX.forme_muro(_dati_muro(p, prof, mat)))
				"trigger":
					out.append_array(_urti_sensore(tavolo, p))
	for p in bumper(tavolo):
		out.append(_urto_bumper(tavolo, p))
	for p in palette(tavolo):
		out.append(_urto_paletta(tavolo, p))
	for p in lanciatore(tavolo):
		out.append(_urto_molla(tavolo, p))
	for p in buche(tavolo):
		out.append(_urti_kicker(tavolo, p))
	for p in kickback(tavolo):
		out.append(_urti_kicker(tavolo, p))
	for p in spinner(tavolo):
		out.append_array(_urti_spinner(tavolo, p))
	for p in cancelli(tavolo):
		out.append_array(_urti_gate(tavolo, p))
	for p in bersagli(tavolo):
		out.append_array(_urti_bersaglio(tavolo, p))
	for p in sensori(tavolo):
		out.append_array(_urti_sensore(tavolo, p))
	# E9: i Trigger degli eventi di rampa (imbocco e fine di ogni rampa)
	for e in trigger_rampe(tavolo):
		out.append_array(_urti_sensore(tavolo, e["pezzo"]))
	# E11a: i Trigger cerchio dei campi nativi (magnete, piatto rotante)
	for p in campi(tavolo):
		out.append_array(_urti_sensore(tavolo, p))
	# E11b: territori (Trigger), torrette (Bumper), pallina prigioniera (kicker + Trigger; il collare e' sopra)
	for p in territori(tavolo):
		out.append_array(_urti_sensore(tavolo, p))
	for p in torrette(tavolo):
		out.append(_urto_bumper(tavolo, p))
	for p in captive(tavolo):
		match str(p.get("$type", "")):
			"kicker":
				out.append(_urti_kicker(tavolo, p))
			"trigger":
				out.append_array(_urti_sensore(tavolo, p))
	# E14 (20/12/2026): le forme vanno al motore NELLO STESSO ORDINE in cui VUPIICS le costruisce dal pack esportato
	# (pezzi nell'ordine di `parti_ordinate`, e dentro ogni pezzo l'ordine di PhysicSetup): il mondo C++ costruisce
	# l'albero degli urti nello stesso ordine, quindi le stesse prove e gli stessi contatti. Senza questo una pallina
	# che rotola su una rampa si stacca da VUPIICS per il diverso ordine di due contatti.
	return ordina_per_parti(out, parti_ordinate(tavolo))


## EA4 (20/12/2026, decisione del direttore): i campi del pezzo dell'editor che il motore di VUPIICS NON sa fare, con
## la spiegazione in italiano semplice. Oggi solo il BUMPER: in VUPIICS è un CERCHIO col solo `raggio`
## (`Bumper::PhysicSetup`, parts/bumper.cpp 124-128: HitCircle col Radius; Settings_properties.inl 946-962); l'ovale
## dell'editor (`raggio_y`, `angolo_coll`) e il `rimbalzo` (elasticità propria del vecchio motore) restano solo nel
## motore dell'editor (l'elasticità del bumper di VUPIICS è quella fissa di HitObject, 0,3: collide.h 141-144).
## NESSUNA fisica inventata: qui si dice soltanto cosa si perde col motore di VUPIICS.
const NON_NATIVI := {
	"bumper": {"campi": ["raggio_y", "angolo_coll", "rimbalzo"],
		"testo": "Col motore VUPIICS il bumper è ROTONDO (un cerchio col raggio): l'ovale e il rimbalzo valgono solo nel motore dell'editor."},
}

## Elenco dei pezzi del tavolo con campi che il motore di VUPIICS non può fare:
## [{chiave, id, campi: [...], testo}]. `raggio_y` uguale al `raggio` non è un avviso (il bumper è già rotondo).
static func non_nativi(tavolo: Dictionary) -> Array:
	var out: Array = []
	for k in NON_NATIVI:
		var reg: Dictionary = NON_NATIVI[k]
		var elenco = tavolo.get(k, [])
		if not elenco is Array:
			continue
		for e in elenco:
			if not e is Dictionary:
				continue
			var presenti: Array = []
			for c in reg["campi"]:
				if not e.has(c) or e[c] == null:
					continue
				if c == "raggio_y" and absf(float(e[c]) - float(e.get("raggio", 0.0))) < 0.01:
					continue                    # ovale quanto il cerchio: è già rotondo
				presenti.append(str(c))
			if not presenti.is_empty():
				out.append({"chiave": str(k), "id": str(e.get("id", "")), "campi": presenti, "testo": str(reg["testo"])})
	return out


## Forme nell'ordine dei pezzi di `parti` (stabile dentro ogni pezzo; un nome che non è in `parti` va in fondo).
static func ordina_per_parti(forme: Array, parti: Array) -> Array:
	var rango := {}
	for i in parti.size():
		if parti[i] is Dictionary:
			rango[str((parti[i] as Dictionary).get("name", "")).to_lower()] = i
	var coppie: Array = []
	for i in forme.size():
		var u = forme[i]
		var k := str((u as Dictionary).get("parte", "")).to_lower() if u is Dictionary else ""
		coppie.append([int(rango.get(k, 1000000 + i)), i, u])
	coppie.sort_custom(func(a, b):
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[1]) < int(b[1]))
	var out: Array = []
	for c in coppie:
		out.append(c[2])
	return out


# ================================================================================================================
# F4b (18/12/2026): I PEZZI CHE SI MUOVONO dell'editor diventano pezzi di VUPIICS.
# Stessi campi del JSON dei pezzi di VUPIICS (tavolo/parts/*.json) e stessi predefiniti di core/Settings_properties.inl.
# Le unità sono sempre le VPU (mm × VPU_PER_MM, assi uguali all'editor: y verso il basso); gli angoli sono in GRADI
# come in VUPIICS (0° = in su, senso orario: `vp = (0, -R)` ruotato di m_angleCur, physics/hitflipper.cpp).

## Le palette del tavolo → pezzi «flipper» di VUPIICS (un pezzo per voce di `tavolo["palette"]`).
static func palette(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("palette", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		out.append(_pezzo_paletta(tavolo, e, i))
	return out


## I bumper del tavolo → pezzi «bumper» di VUPIICS.
static func bumper(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("bumper", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		out.append(_pezzo_bumper(tavolo, e, i))
	return out


## Gli elastici del tavolo (paletti di gomma: cerchio `pos` + `raggio`) → pezzi «rubber» di VUPIICS (un Rubber è
## sempre un anello chiuso: `Rubber::GetSplineVertex`). È l'inverso di importa_vpx.gd 612-616, che da un rubber piccolo
## (riquadro dei punti < 20 mm) ricava `raggio = max(size.x, size.y)/2 + thickness × MM / 2`: qui il raggio della
## circonferenza dei dragpoint (la linea media del tubo) è `raggio − thickness/2`, così il bordo esterno del tubo che
## la pallina tocca cade sul raggio del paletto. Predefiniti di VUPIICS per il resto (gomma 0.8 / 0.3 / 0.6 / 5°,
## spessore 8, colpita a 25 VPU); `hitEvent` vero perché l'editor manda l'evento «elastico» al contatto.
static func elastici(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("elastici", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "elastico%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var r_mm := maxf(float(e.get("raggio", 6.0)) - P.GOMMA_THICKNESS * MM * 0.5, 0.5)
		var giri: Array = []
		var quanti := 16
		for k in quanti:
			var a := TAU * float(k) / float(quanti)
			giri.append(pos + Vector2(cos(a), sin(a)) * r_mm)
		var flag: Array = []
		flag.resize(quanti)
		flag.fill(false)
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		# E12: il paletto predefinito manda l'evento «elastico» (hitEvent vero) come prima; il campo del pezzo, se
		# c'è, decide (la scheda «elastici» ha hitEvent con predefinito vero)
		var fonte_el: Dictionary = e.duplicate()
		if not fonte_el.has("hitEvent"):
			fonte_el["hitEvent"] = true
		var pez := _pezzo_gomma(nome, giri, flag, hb, hb + P.GOMMA_HEIGHT_TOP, bool(e.get("solido_iniziale", true)), fonte_el)
		pez["livello"] = int(e.get("livello", 0))
		# cerchio liscio (Catmull, come i dragpoint smooth di VUPIICS): il paletto resta tondo
		for d in pez.get("dragpoints", []):
			if d is Dictionary:
				d["smooth"] = true
		out.append(pez)
	return out


## Le fionde del tavolo (gruppo `fionde`: terne di punti, lato attivo dal 1° al 3° punto come in
## `tavolo_fisico._crea_fionda`) → pezzi «surface» di VUPIICS con il tratto 3°→1° marcato `slingshot` (solo la Surface
## di VUPIICS sa essere fionda: `LineSurface::AddLine` → `LineSegSlingshot`).
static func fionde(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("fionde", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var punti: Array = []
		for q in e.get("punti", []):
			punti.append(_v2(q))
		if punti.size() < 3:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "fionda%d" % i
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var ht := hb + P.MURO_HEIGHT_TOP
		# la fionda dell'editor è un poligono chiuso di 3 punti: il lato attivo è quello che CHIUDE (da punti[2] a
		# punti[0]), che è il tratto che parte dal punto d'indice 2 (`slingshot` dei dragpoint di VUPIICS)
		var fio: Array = []
		fio.resize(punti.size())
		fio.fill(false)
		fio[punti.size() - 1] = true
		var pez := _pezzo_surface(nome, {"punti": punti, "fionda": fio}, hb, ht, _forza_fionda(e), true, e)
		pez["livello"] = int(e.get("livello", 0))
		out.append(pez)
	return out


## E12 (Passo 7): i campi del Plunger (lanciatore/molla) di VUPIICS che stanno in `tavolo["lancio"]`: nomi del pezzo
## JSON di VUPIICS (tavolo/parts/Plunger.json) e predefiniti di DefaultPropsPlunger (Settings_properties.inl 1152-1183,
## copiati per script in predefiniti_vpx.gd, P.MOLLA_*). Valori in vigore (VPU, VPU/VPT, booleani, testo per la superficie).
## Due convenzioni dell'editor, come prima di E12:
##  - `width` (VPU) non scritta: si ricava da `corsia_x` (inverso di importa_vpx.gd 891-898: corsia_x = center.x − width·MM − 6),
##    altrimenti il predefinito di VUPIICS 25 VPU;
##  - `speed_fire` (ReleaseSpeed) non scritta: è quella che a carica piena dà alla pallina `lancio_max` mm/s (l'editor non ha
##    un pistone fisico: F4c; formula di VUPIICS in `_speed_fire_per_velocita`). Se scritta nel tavolo, vince.
static func lancio_vpx(tavolo: Dictionary) -> Dictionary:
	var l = tavolo.get("lancio", {})
	if not l is Dictionary:
		l = {}
	var corsa := float(l.get("stroke", P.MOLLA_STROKE))
	var riposo := float(l.get("park_position", P.MOLLA_PARK_POSITION))
	var w := float(P.MOLLA_WIDTH)
	if l.has("width"):
		w = float(l["width"])
	elif l.has("corsia_x") and l.has("pos"):
		var pos := _v2(l["pos"])
		w = maxf(pos.x - float(l["corsia_x"]) - 6.0, 1.0) * VPU_PER_MM
	var speed_fire := float(l["speed_fire"]) if l.has("speed_fire") \
		else _speed_fire_per_velocita(Parametri.f("lancio_max", 2300.0), corsa, riposo)
	return {
		"width": w,
		"height": float(l.get("height", P.MOLLA_HEIGHT)),
		"stroke": corsa,
		"park_position": riposo,
		"speed_fire": speed_fire,
		"speed_pull": float(l.get("speed_pull", P.MOLLA_PULL_SPEED)),
		"mech_strength": float(l.get("mech_strength", P.MOLLA_MECH_STRENGTH)),
		"momentum_transfer": float(l.get("momentum_transfer", P.MOLLA_MOMENTUM_XFER)),
		"scatter_velocity": float(l.get("scatter_velocity", P.MOLLA_SCATTER_VELOCITY)),
		"auto_plunger": bool(l.get("auto_plunger", P.MOLLA_AUTO_PLUNGER)),
		"mech_plunger": bool(l.get("mech_plunger", P.MOLLA_MECH_PLUNGER)),
		"type": int(l.get("type", P.MOLLA_TIPO)),
		"z_adjust": float(l.get("z_adjust", P.MOLLA_Z_ADJUST)),
		"visible": bool(l.get("visible", P.MOLLA_VISIBLE)),
		"surface": str(l.get("surface", "")),
	}


## Il lanciatore del tavolo (`tavolo["lancio"]`: `pos` = dove sta la pallina ferma sulla punta, `corsia_x` = dove
## comincia la corsia) → pezzo «plunger» di VUPIICS. È l'inverso esatto di `importa_vpx.gd` righe 891-898:
##   VPX → editor: punta = center.y − stroke × MM × (1 − park); pos = (center.x, punta − 14,5); corsia_x = center.x − width × MM − 6
## I campi sono quelli di `lancio_vpx` (tutti i campi del Plunger di VUPIICS, predefiniti compresi).
static func lanciatore(tavolo: Dictionary) -> Array:
	var out: Array = []
	var l = tavolo.get("lancio", {})
	if not l is Dictionary or not l.has("pos"):
		return out
	var pos := _v2(l.get("pos", Vector2.ZERO))
	var x := pos.x * VPU_PER_MM
	var c := lancio_vpx(tavolo)
	var punta := (pos.y + 14.5) * VPU_PER_MM
	var y := punta + float(c["stroke"]) * (1.0 - float(c["park_position"]))
	out.append({
		"$type": "plunger",
		"name": "molla",
		"center": {"x": x, "y": y},
		"width": float(c["width"]),
		"stroke": float(c["stroke"]),
		"height": float(c["height"]),
		"park_position": float(c["park_position"]),
		"speed_fire": float(c["speed_fire"]),
		"speed_pull": float(c["speed_pull"]),
		"mech_strength": float(c["mech_strength"]),
		"momentum_transfer": float(c["momentum_transfer"]),
		"scatter_velocity": float(c["scatter_velocity"]),
		"auto_plunger": bool(c["auto_plunger"]),
		"mech_plunger": bool(c["mech_plunger"]),
		"type": int(c["type"]),
		"z_adjust": float(c["z_adjust"]),
		"visible": bool(c["visible"]),
		"surface": str(c["surface"]),
		"livello": 0,
	})
	return out


## Velocità (mm/s) con cui la pallina esce da un pistone di VUPIICS a carica piena, con l'unità di VUPIICS (VPU per VPT
## = 10 ms): è il conto di physics/hitplunger.cpp:
##  - riga 258 `PlungerMoverObject::Fire`: m_fireSpeed = −(speedFire/100) · corsa · (dx·100/13) / massa con
##    dx = partenza − riposo (carica piena: 1 − riposo) e massa 30 (riga 13, P.MOLLA_MASSA);
##  - riga 800 `HitPlunger::Collide`: impulso = dot · −1.45 / (1 + 1/massa) (P.MOLLA_IMPULSO); quando il pistone
##    colpisce la pallina ferma, la pallina riceve la velocità del pistone × 1.45/(1+1/massa).
static func _velocita_molla_mm_s(speed_fire: float, corsa: float, riposo: float) -> float:
	var dx := 1.0 - riposo
	var v_pistone := (speed_fire / 100.0) * corsa * (dx * (100.0 / 13.0)) / P.MOLLA_MASSA
	var v_pallina := v_pistone * P.MOLLA_IMPULSO / (1.0 + 1.0 / P.MOLLA_MASSA)
	return v_pallina * 100.0 * MM


## speed_fire del pistone di VUPIICS perché, a carica piena, la pallina parta alla velocità `vel_mm_s` (mm/s).
static func _speed_fire_per_velocita(vel_mm_s: float, corsa: float, riposo: float) -> float:
	var unitario := _velocita_molla_mm_s(1.0, corsa, riposo)
	if unitario <= 0.0:
		return P.MOLLA_RELEASE_SPEED
	return vel_mm_s / unitario


# ================================================================================================================
# F4c (19/12/2026): RAMPE, NASTRI e CORSIA DI LANCIO.
# La rampa dell'editor è un percorso a punti (x, y in mm, z = altezza in mm dal piano del tavolo, con dentro anche la
# quota del livello: PianiRialzati.gd 91-122): diventa il pezzo «ramp» di VUPIICS (stessi campi del JSON dei pezzi, es.
# Ramp003 di un pack) e le sue forme d'urto le costruisce il codice ORIGINALE di VUPIICS (`MotoreVPX.forme_rampa`, F2b).
# I nastri li disegna l'editor come corsie a due pareti: CurveEditor.genera_nastri ne ricava 2 muri (nastro piatto) o
# una rampa (nastro sollevato); qui si usano quei pezzi, o si generano con le stesse formule se il tavolo non li ha.

## Le rampe del tavolo → pezzi «ramp» di VUPIICS. Comprende quelle generate dai nastri sollevati (`<id>@rampa`).
static func rampe(tavolo: Dictionary) -> Array:
	var out: Array = []
	for e in _elenco_rampe(tavolo):
		out.append(e["pezzo"])
	return out


## Le rampe del tavolo con il pezzo «ramp» corrispondente e la voce dell'editor da cui nasce:
## [{"nome", "r" (voce del tavolo), "pezzo" (pezzo ramp di VUPIICS)}]. Stesso elenco e stesso ordine di `rampe()`.
static func _elenco_rampe(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("rampe", [])
	var da_nastro_gia := {}
	var base := 0
	if elenco is Array:
		base = elenco.size()
		for i in elenco.size():
			var r = elenco[i]
			if not r is Dictionary:
				continue
			if r.has("da_nastro"):
				da_nastro_gia[str(r["da_nastro"])] = true
			var pezzo := _pezzo_rampa(tavolo, r, i)
			if not pezzo.is_empty():
				out.append({"nome": str(pezzo["name"]), "r": r, "pezzo": pezzo})
	var gen: Array = _nastri_generati(tavolo)["rampe"]
	for k in gen.size():
		var rn: Dictionary = gen[k]
		if da_nastro_gia.has(str(rn.get("da_nastro", ""))):
			continue
		var pezzo_n := _pezzo_rampa(tavolo, rn, base + k)
		if not pezzo_n.is_empty():
			out.append({"nome": str(pezzo_n["name"]), "r": rn, "pezzo": pezzo_n})
	return out


## E9 (19/12/2026): i Trigger di VUPIICS che fanno nascere gli eventi di rampa dell'editor. Uno per capo di ogni rampa:
## «@rampa_imbocco» all'inizio e «@rampa_fine» alla fine, alla quota della rampa in quel punto (i punti della rampa
## portano l'altezza del livello, quindi il Trigger sta a livello 0 con `quota` = quella altezza in mm). Ognuno è un
## rettangolo di 10 mm di profondità per la larghezza della rampa, come l'area d'imbocco dell'editor; il verso
## `verso` è quello che porta DENTRO la rampa (per filtrare la velocità con `imbocco_min`, come `_crea_ingresso_rampa`).
## `entrata` dice se da quel capo la pallina può ENTRARE nella rampa con le regole dell'editor: l'inizio solo se parte
## DAL PIANO del suo livello (tavolo_fisico.gd 241-242), la fine solo se la rampa è `due_sensi` e finisce a terra
## (tavolo_fisico.gd 246-247). I due Trigger esistono anche quando non sono un imbocco: servono da arrivo (fine corsa).
## Ogni voce: {"pezzo" (formato JSON pezzi di VUPIICS), "rampa" (id del pezzo nell'editor), "lato" ("inizio"|"fine"),
## "entrata", "verso", "imbocco_min"}. Nessun nome di tavolo o di pezzo, nessuna coordinata fissa.
static func trigger_rampe(tavolo: Dictionary) -> Array:
	var out: Array = []
	var bocca := float(tavolo.get("bocca_rampa", RAMPA_BOCCA_PREDEFINITA))
	for e in _elenco_rampe(tavolo):
		var r: Dictionary = e["r"]
		var nome_rampa := str(e["nome"])
		var id := str(r.get("id", ""))
		if id == "":
			id = nome_rampa
		var mm: Array = _punti_rampa_mm(r)
		if mm.size() < 2:
			continue
		var bin := Binario.new(nome_rampa, mm)
		if bin.punti.size() < 2 or bin.lunghezza <= 0.0:
			continue
		var larg: Array = _larghezze_rampa_mm(r)
		var larga := r.get("mezze") is Array and (r["mezze"] as Array).size() >= 2
		var z0 := float((mm[0] as Vector3).z)
		var z1 := float((mm[mm.size() - 1] as Vector3).z)
		var q_inizio := _quota_livello_mm(tavolo, r)
		var q_fine := _quota_livello_mm(tavolo, {"livello": int(r.get("livello_fine", 0))})
		var entra_inizio := absf(z0 - q_inizio) < 1.0
		var entra_fine := bool(r.get("due_sensi", false)) and absf(z1 - q_fine) < 1.0
		var imbocco_min := float(r.get("imbocco_min", RAMPA_IMBOCCO_MIN))
		var dir_inizio := bin.direzione(0.0)
		var dir_fine := bin.direzione(maxf(bin.lunghezza - 0.001, 0.0))
		var w_inizio := maxf(bocca, float(larg[0]) - 6.0) if larga else bocca
		var w_fine := float(larg[1])
		out.append(_trigger_rampa(nome_rampa + RAMPA_TRIGGER_IMBOCCO, id, "inizio",
			bin.punti[0], z0, dir_inizio, w_inizio, entra_inizio, imbocco_min))
		out.append(_trigger_rampa(nome_rampa + RAMPA_TRIGGER_FINE, id, "fine",
			bin.punti[bin.punti.size() - 1], z1, -dir_fine, w_fine, entra_fine, imbocco_min))
	return out


## Un Trigger di VUPIICS per un capo di rampa (vedi `trigger_rampe`). `verso` = direzione che porta DENTRO la rampa;
## il rettangolo (10 mm × `larghezza_mm`) comincia dal capo e va verso l'interno, alla quota `quota_mm` in mm.
static func _trigger_rampa(nome: String, rampa_id: String, lato: String, punto: Vector2, quota_mm: float,
		verso: Vector2, larghezza_mm: float, entra: bool, imbocco_min: float) -> Dictionary:
	var dir := verso.normalized() if verso != Vector2.ZERO else Vector2(0.0, -1.0)
	var perp := dir.orthogonal()
	var centro := punto + dir * (RAMPA_TRIGGER_PROFONDITA * 0.5)
	var lungo := dir * (RAMPA_TRIGGER_PROFONDITA * 0.5)
	var largo := perp * (maxf(larghezza_mm, 2.0) * 0.5)
	var punti: Array = [centro - lungo - largo, centro - lungo + largo, centro + lungo + largo, centro + lungo - largo]
	var canon := _canonico(punti, [false, false, false, false])
	var drag: Array = []
	for q in canon["punti"]:
		drag.append({"center": {"x": (q as Vector2).x * VPU_PER_MM, "y": (q as Vector2).y * VPU_PER_MM},
			"position_z": 0.0, "smooth": false, "slingshot": false})
	var pezzo := {
		"$type": "trigger",
		"name": nome,
		"center": {"x": centro.x * VPU_PER_MM, "y": centro.y * VPU_PER_MM},
		"radius": 0.0,
		"hit_height": P.SENSORE_HIT_HEIGHT,
		"rotation": 0.0,
		"shape": P.SENSORE_TIPO,
		"dragpoints": drag,
		"enabled": true,
		"visible": false,
		"wire_thickness": 0.0,
		"surface": _superficie_z(quota_mm * VPU_PER_MM),
		"livello": 0,
		"quota": quota_mm,
	}
	return {"pezzo": pezzo, "rampa": rampa_id, "lato": lato, "entrata": entra, "verso": dir, "imbocco_min": imbocco_min}


## I pezzi di VUPIICS che nascono dai nastri del tavolo: 2 surface (pareti `<id>@sx` e `<id>@dx`) per un nastro
## piatto, 1 ramp (`<id>@rampa`) per un nastro sollevato. Stesse formule di CurveEditor.genera_nastri (righe 193-233).
static func nastri(tavolo: Dictionary) -> Array:
	var out: Array = []
	var gen := _nastri_generati(tavolo)
	var gm: Array = gen["muri"]
	for i in gm.size():
		var pez := _pezzo(tavolo, gm[i], i)
		if not pez.is_empty():
			out.append(pez)
	var gr: Array = gen["rampe"]
	for i in gr.size():
		var pez := _pezzo_rampa(tavolo, gr[i], i)
		if not pez.is_empty():
			out.append(pez)
	return out


## I muri/rampe che CurveEditor.genera_nastri ricava da `tavolo["nastri"]` (le stesse voci che l'editor salva nel
## tavolo con il segno «da_nastro»). Non tocca il dizionario del tavolo: lavora su copie dei nastri.
static func _nastri_generati(tavolo: Dictionary) -> Dictionary:
	var muri_out: Array = []
	var rampe_out: Array = []
	var elenco = tavolo.get("nastri", [])
	if not elenco is Array:
		return {"muri": muri_out, "rampe": rampe_out}
	for n in elenco:
		if not n is Dictionary:
			continue
		var copia: Dictionary = (n as Dictionary).duplicate(true)
		if copia.has("controllo") and not copia["controllo"] is PackedVector2Array:
			var cp := PackedVector2Array()
			for q in copia["controllo"]:
				cp.append(_v2(q))
			copia["controllo"] = cp
		if copia.get("controllo", PackedVector2Array()).size() < 2:
			continue
		var e: Array = CurveEditor.espandi_nastro(copia)
		var centri: PackedVector2Array = e[0]
		var larg: PackedFloat32Array = e[1]
		var alt: PackedFloat32Array = e[2]
		var alto := false
		for z in alt:
			if z > 0.5:
				alto = true
		if alto:
			var pr: Array = []
			for i in centri.size():
				pr.append(Vector3(centri[i].x, centri[i].y, alt[i]))
			pr[0] = Vector3(pr[0].x, pr[0].y, 0.0)
			var tot := 0.0
			for i in range(1, centri.size()):
				tot += centri[i].distance_to(centri[i - 1])
			var mezze: Array = []
			var acc := 0.0
			for i in centri.size():
				if i > 0:
					acc += centri[i].distance_to(centri[i - 1])
				mezze.append([acc / maxf(tot, 0.001), maxf(float(larg[i]) * 0.5, 15.0)])
			rampe_out.append({"id": str(n["id"]) + "@rampa", "nome": str(n.get("nome", n["id"])), "punti": pr,
				"stile": str(n.get("stile", "")), "da_nastro": n["id"], "mezze": mezze,
				"solida": bool(n.get("solida", true))})
		else:
			var b: Array = CurveEditor.bordi_nastro(centri, larg)
			for lato in [["sx", b[0], "pareti_sx"], ["dx", b[1], "pareti_dx"]]:
				if bool(copia.get(lato[2], true)):
					muri_out.append({"id": "%s@%s" % [n["id"], lato[0]], "punti": lato[1],
						"tipo": str(copia.get("materiale", "metallo")),
						"altezza": float(copia.get("altezza_pareti", NASTRO_ALTEZZA_PARETI)), "da_nastro": n["id"]})
	return {"muri": muri_out, "rampe": rampe_out}


static func _nastro_da_id(tavolo: Dictionary, id: String) -> Dictionary:
	for n in tavolo.get("nastri", []):
		if n is Dictionary and str(n.get("id", "")) == id:
			return n
	return {}


## Una rampa dell'editor → pezzo «ramp» di VUPIICS (stessi campi del JSON dei pezzi di VUPIICS, VPU; es. Ramp003 di
## un pack: dragpoints con center/position_z/smooth, height_bottom/top, width_bottom/top, type, pareti, filo…).
## Conversioni (inverso di editor/importa_vpx.gd righe 747-796, dove le rampe di VPX entrano nell'editor):
##  - punti: `punti` = (x, y, altezza in mm) [importa_vpx.gd 773-781: z = lerpf(height_bottom × MM, height_top × MM,
##    frazione lungo la spezzata), arrotondato a 1 mm]. Inversa: height_bottom = z[0] × VPU_PER_MM e height_top =
##    z[ultimo] × VPU_PER_MM (righe 771-772), e ogni dragpoint porta in `position_z` lo scostamento dal profilo lineare
##    (z_i × VPU_PER_MM − lerp(height_bottom, height_top, f_i), con la stessa frazione f_i a distanza in pianta delle
##    righe 773-781). Per una rampa diritta `position_z` è 0 e l'altezza sta in height_bottom/top, come in VPX; per un
##    profilo disegnato (salita e discesa) position_z porta la differenza punto per punto.
##    `smooth` = vero su tutti i punti: l'editor percorre le rampe con CurveEditor/Binario.levigato (Catmull su tutti i
##    punti) e importa_vpx non conserva i `smooth` di VPX (righe 783-787); VUPIICS con smooth vero usa lo stesso Catmull.
##    Se la rampa ha `punti_gioco` (profilo di gioco degli incroci, Incroci.gd 224-249, quello che il motore dell'editor
##    usa: tavolo_fisico.gd 215) si usano quei punti.
##  - larghezza: `mezze` (importa_vpx.gd 469-472: [[0, width_bottom × MM / 2], [1, width_top × MM / 2]] in mm) →
##    width_bottom/top = 2 × mezza × VPU_PER_MM; altrimenti `larghezza` (riga 784: width_bottom × MM clampato 34..160)
##    ai due capi; altrimenti il predefinito del disegno, 38 mm (tavolo_fisico.gd 820 MEZZA_RAMPA 19 × 2; schede.gd
##    253 pred 38).
##  - tipo: `stile` = "filo" ← type != 0 (importa_vpx.gd 782) → RampType2Wire (2: i due fili laterali, le due sponde
##    del disegno in grafica/vista_2d.gd 1557). L'importatore perde QUALE dei 5 tipi di VPX fosse (1, 2, 3, 4 o 5 fili).
##  - pareti: per un nastro sollevato (`da_nastro`) `pareti_sx/dx` e `altezza_pareti` dell'editor (schede.gd 199-207)
##    → left/right_wall_height in VPU (zero = nessuna parete: Ramp::PhysicSetup riga 303); per una rampa disegnata i
##    predefiniti di VUPIICS (62/62, Settings_properties.inl 1240-1241).
##  - fisica: se c'è `fisica_vpx` (importa_vpx.gd 383-403 `fisica_pezzo`: elasticita, calo, attrito, dispersione_gradi,
##    soglia) si rimettono `elasticity` / `friction` / `scatter` / `threshold` (il calo `elasticity_falloff` non esiste
##    nel pezzo rampa di VUPIICS). Senza `fisica_vpx`: predefiniti di VUPIICS (0.3 / 0.3 / 0° / 2, righe 1251-1253) e
##    `attrito_vpx` se c'è (tavolo_fisico.gd 221-222).
##  - `collidable` ← `solido_iniziale` (importa_vpx.gd 785); `livello` non serve: le quote dei punti sono già assolute
##    (PianiRialzati.gd 91-122 scrive la quota del piano nel primo/ultimo punto della rampa).
static func _pezzo_rampa(tavolo: Dictionary, r: Dictionary, indice: int) -> Dictionary:
	var nome := str(r.get("id", ""))
	if nome == "":
		nome = "rampa%d" % indice
	var grezzi = r.get("punti_gioco", null)
	if not grezzi is Array or (grezzi as Array).is_empty():
		grezzi = r.get("punti", [])
	var mm: Array = []
	for q in grezzi:
		var v := Vector3.ZERO
		if q is Vector3:
			v = q
		elif q is Dictionary:
			v = Vector3(float(q.get("x", 0.0)), float(q.get("y", 0.0)), float(q.get("z", 0.0)))
		elif q is Array and (q as Array).size() >= 3:
			v = Vector3(float(q[0]), float(q[1]), float(q[2]))
		else:
			continue
		if not mm.is_empty():
			var ult: Vector3 = mm[mm.size() - 1]
			if Vector2(ult.x, ult.y).distance_to(Vector2(v.x, v.y)) < EPS_PUNTI and absf(ult.z - v.z) < EPS_PUNTI:
				continue
		mm.append(v)
	if mm.size() < 2:
		return {}
	var tot := 0.0
	for i in range(1, mm.size()):
		tot += Vector2(mm[i].x, mm[i].y).distance_to(Vector2(mm[i - 1].x, mm[i - 1].y))
	var frazioni: Array = []
	var acc := 0.0
	for i in mm.size():
		if i > 0:
			acc += Vector2(mm[i].x, mm[i].y).distance_to(Vector2(mm[i - 1].x, mm[i - 1].y))
		frazioni.append(acc / maxf(tot, 1.0))
	var hb := float((mm[0] as Vector3).z) * VPU_PER_MM
	var ht := float((mm[mm.size() - 1] as Vector3).z) * VPU_PER_MM
	var drag: Array = []
	for i in mm.size():
		var q: Vector3 = mm[i]
		var z_assoluta := float(q.z) * VPU_PER_MM
		drag.append({
			"center": {"x": q.x * VPU_PER_MM, "y": q.y * VPU_PER_MM},
			"ui_locked": false,
			"ui_visible": true,
			"position_z": z_assoluta - lerpf(hb, ht, float(frazioni[i])),
			"smooth": true,
			"slingshot": false,
			"auto_texture": true,
			"texture_coordinate": 0.0,
		})
	# larghezza
	var larg: Array = _larghezze_rampa_mm(r)
	var wb: float = float(larg[0]) * VPU_PER_MM
	var wt: float = float(larg[1]) * VPU_PER_MM
	# tipo: E12 (Passo 3) `type` 0..5 di VUPIICS (RampType) se c'è; altrimenti lo `stile` dell'editor ("" o "filo")
	var tipo := P.RAMPA_TIPO_2FILI if str(r.get("stile", "")) == "filo" else P.RAMPA_TIPO_PIATTA
	# il tipo VUPIICS esplicito può stare sulla rampa o (per una rampa generata) sul nastro che l'ha fatta
	var da_fonte := r.get("da_nastro", null) != null
	if da_fonte:
		var n0 := _nastro_da_id(tavolo, str(r.get("da_nastro", "")))
		var tv = r.get("type", n0.get("type", -1))
		if int(tv) >= 0 and int(tv) <= 5:
			tipo = int(tv)
	elif r.has("type") and int(r["type"]) >= 0 and int(r["type"]) <= 5:
		tipo = int(r["type"])
	# pareti: da nastro (pareti_sx/dx, altezza_pareti), poi i campi VUPIICS left/right_wall_height se scritti;
	# altrimenti i predefiniti di VUPIICS (62/62)
	var parete_sx := P.RAMPA_LEFT_WALL_HEIGHT
	var parete_dx := P.RAMPA_RIGHT_WALL_HEIGHT
	var da_nastro := str(r.get("da_nastro", ""))
	var nastro := {}
	if da_nastro != "":
		nastro = _nastro_da_id(tavolo, da_nastro)
		if not nastro.is_empty():
			var alta_p := float(nastro.get("altezza_pareti", NASTRO_ALTEZZA_PARETI)) * VPU_PER_MM
			parete_sx = alta_p if bool(nastro.get("pareti_sx", true)) else 0.0
			parete_dx = alta_p if bool(nastro.get("pareti_dx", true)) else 0.0
	var fonte_r: Dictionary = r if not r.has("da_nastro") else nastro
	if r.has("left_wall_height"):
		parete_sx = float(r["left_wall_height"])
	elif fonte_r.has("left_wall_height"):
		parete_sx = float(fonte_r["left_wall_height"])
	if r.has("right_wall_height"):
		parete_dx = float(r["right_wall_height"])
	elif fonte_r.has("right_wall_height"):
		parete_dx = float(fonte_r["right_wall_height"])
	# fisica: E12 (Passo 3) i campi VUPIICS del pezzo (elasticity, friction, scatter, threshold); `fisica_vpx` dei
	# muri importati vince; `attrito_vpx` (vecchio campo TPS) resta come ripiego
	var el := float(r.get("elasticity", P.RAMPA_ELASTICITY))
	var fr := float(r.get("friction", P.RAMPA_FRICTION))
	var sc := float(r.get("scatter", P.RAMPA_SCATTER))
	var soglia := float(r.get("threshold", P.RAMPA_THRESHOLD))
	if fonte_r != r:
		el = float(r.get("elasticity", fonte_r.get("elasticity", el)))
		fr = float(r.get("friction", fonte_r.get("friction", fr)))
		sc = float(r.get("scatter", fonte_r.get("scatter", sc)))
		soglia = float(r.get("threshold", fonte_r.get("threshold", soglia)))
	var fv = r.get("fisica_vpx", null)
	if fv is Dictionary:
		el = float(fv.get("elasticita", el))
		fr = float(fv.get("attrito", fr))
		sc = float(fv.get("dispersione_gradi", sc))
		soglia = float(fv.get("soglia", soglia))
	elif r.has("attrito_vpx"):
		fr = float(r["attrito_vpx"])
	# filo: diametro (nel JSON VUPIICS si chiama `radius`), distanze dei fili; hitEvent, materiale, overwrite
	var raggio_filo := float(r.get("radius", fonte_r.get("radius", P.RAMPA_WIRE_DIAMETER)))
	var filo_dx := float(r.get("wire_distance_x", fonte_r.get("wire_distance_x", P.RAMPA_WIRE_DISTANCE_X)))
	var filo_dy := float(r.get("wire_distance_y", fonte_r.get("wire_distance_y", P.RAMPA_WIRE_DISTANCE_Y)))
	var coll := bool(r.get("collidable", r.get("solido_iniziale", fonte_r.get("collidable", true))))
	var evento := bool(r.get("hitEvent", fonte_r.get("hitEvent", false)))
	var mat_fis := str(r.get("physics_material", fonte_r.get("physics_material", "")))
	var sovrascrivi := bool(r.get("overwrite_physics", fonte_r.get("overwrite_physics", true)))
	return {
		"$type": "ramp",
		"name": nome,
		"timer_enabled": false,
		"timer_interval": 100,
		"ui_locked": false,
		"ui_visible": true,
		"legacy_layer": 1,
		"named_layer": "Ramp",
		"part_group": "Ramp",
		"dragpoints": drag,
		"alignment": 0,
		"collidable": coll,
		"elasticity": el,
		"height_bottom": hb,
		"hitEvent": evento,
		"height_top": ht,
		"image": "",
		"image_walls": true,
		"physics_material": mat_fis,
		"material": "",
		"overwrite_physics": sovrascrivi,
		"depth_bias": 0.0,
		"radius": raggio_filo,
		"wire_distance_x": filo_dx,
		"wire_distance_y": filo_dy,
		"reflection_enabled": true,
		"friction": fr,
		"scatter": sc,
		"visible": true,
		"threshold": soglia,
		"type": tipo,
		"width_bottom": wb,
		"width_top": wt,
		"left_wall_height": parete_sx,
		"right_wall_height": parete_dx,
		"left_wall_height_visible": float(r.get("left_wall_height_visible", P.RAMPA_LEFT_WALL_HEIGHT_VISIBLE)),
		"right_wall_height_visible": float(r.get("right_wall_height_visible", P.RAMPA_RIGHT_WALL_HEIGHT_VISIBLE)),
	}


## Larghezza della rampa in mm: [inizio, fine]. Stesse regole di `_pezzo_rampa`: `mezze`, poi `larghezza`, poi il
## predefinito del disegno (38 mm).
static func _larghezze_rampa_mm(r: Dictionary) -> Array:
	var wb := RAMPA_LARGHEZZA_PREDEFINITA
	var wt := wb
	var mezze = r.get("mezze", null)
	if mezze is Array and (mezze as Array).size() >= 2:
		var primo = mezze[0]
		var ultimo = mezze[mezze.size() - 1]
		if primo is Array and ultimo is Array and (primo as Array).size() >= 2 and (ultimo as Array).size() >= 2:
			wb = 2.0 * float(primo[1])
			wt = 2.0 * float(ultimo[1])
	elif r.has("larghezza") and float(r["larghezza"]) > 0.0:
		wb = float(r["larghezza"])
		wt = wb
	return [wb, wt]


## I punti (mm) di una rampa dell'editor come li legge `_pezzo_rampa`: `punti_gioco` se c'è, altrimenti `punti`.
static func _punti_rampa_mm(r: Dictionary) -> Array:
	var grezzi = r.get("punti_gioco", null)
	if not grezzi is Array or (grezzi as Array).is_empty():
		grezzi = r.get("punti", [])
	var mm: Array = []
	for q in grezzi:
		var v := Vector3.ZERO
		if q is Vector3:
			v = q
		elif q is Dictionary:
			v = Vector3(float(q.get("x", 0.0)), float(q.get("y", 0.0)), float(q.get("z", 0.0)))
		elif q is Array and (q as Array).size() >= 3:
			v = Vector3(float(q[0]), float(q[1]), float(q[2]))
		else:
			continue
		if not mm.is_empty():
			var ult: Vector3 = mm[mm.size() - 1]
			if Vector2(ult.x, ult.y).distance_to(Vector2(v.x, v.y)) < EPS_PUNTI and absf(ult.z - v.z) < EPS_PUNTI:
				continue
		mm.append(v)
	return mm


# ================================================================================================================
# E11c (20/12/2026): RAMPE CHE SI INCROCIANO — LE PARETI CHE FERMANO LA PALLINA DELL'ALTRA SI TAGLIANO NELL'INCROCIO.
# In VUPIICS una rampa ha UNA coppia di pareti per tutta la sua lunghezza (`Ramp::PhysicSetup`,
# vpx/parts/ramp_fisica.cpp 253-345: `left/right_wall_height` per la rampa piatta, valori fissi per i tipi a filo) e
# niente le taglia dove l'altro corridoio attraversa: la pallina che corre su una rampa urta la parete dell'altra
# (misurato in tests/test_incroci_vpx, casi 1 e 5). Come farebbe un autore VPX, nella zona dove l'altro corridoio
# attraversa le pareti NON ci sono: si tolgono dalle forme che VUPIICS stesso costruisce (`MotoreVPX.forme_rampa`),
# lasciando intatto tutto il resto — pavimento e pareti fuori dall'incrocio restano gli stessi segmenti, sulla stessa
# retta, con gli stessi valori: nessuna curva rifatta e nessun tronco nuovo (la rampa è sempre quella di prima).
#
# QUANDO una parete ferma la pallina dell'altra rampa lo dice il test d'urto di VUPIICS (`LineSeg::HitTestBasic`,
# vpx/physics/collide.cpp 169-174): la parete è provata solo se
#     hitz + raggio/2 >= zlow   e   hitz - raggio/2 <= zhigh
# con hitz = quota del CENTRO della pallina = pavimento dell'altra rampa + raggio della pallina (25 VPU), zlow =
# pavimento della rampa della parete, zhigh = zlow + altezza della parete. Sono le stesse grandezze del motore:
# nessun numero a occhio (per una parete di 62 VPU il dislivello limite è 62 - 25/2 = 49,5 VPU = 26,71 mm, il numero
# misurato nel caso 5 di tests/test_incroci_vpx).
# DOVE si taglia: la pallina che corre sull'altra rampa ha il centro dentro il corridoio dell'altra (fino a mezza
# larghezza dal suo asse) e tocca ciò che dista meno del suo raggio: si toglie la parete fin dove dista
# mezza_larghezza_altra + raggio_della_pallina dall'asse dell'altra rampa.
# Altezze delle pareti dei tipi a FILO: Ramp::PhysicSetup, vpx/parts/ramp_fisica.cpp 258-285 (VUPIICS non le prende
# dal pezzo: 31 VPU per 1 e 2 fili, 62 per 4 fili e per il lato alto dei 3 fili, 6 + 12,5 per il lato basso).
const RAMPA_FILO_12_PARETI := 31.0       # ramp_fisica.cpp 260-268 (RampType1Wire, RampType2Wire)
const RAMPA_FILO_4_PARETI := 62.0        # ramp_fisica.cpp 270-274 (RampType4Wire)
const RAMPA_FILO_3_BASSA := 18.5         # ramp_fisica.cpp 276-284 (RampType3WireRight/Left: 6 + 12.5)
## Raggio della pallina in mm (25 VPU: physics/physconst.h, PHYS_SKIN = 25, il raggio della pallina).
const PALLINA_RAGGIO_MM := PALLINA_RAGGIO * MM

## E11c: le zone d'incrocio in cui le pareti di una rampa vanno tolte. Ritorna {nome rampa: [{"pos" (mm), "altro"
## (polilinea in mm dell'asse dell'altra rampa), "raggio" (mm)}]}; vuoto se nessuna rampa ne ha (una rampa sola, o
## rampe che non si incrociano: niente cambia).
static func _zone_pareti_rampe(tavolo: Dictionary) -> Dictionary:
	var out := {}
	var elenco: Array = _elenco_rampe(tavolo)
	if elenco.size() < 2:
		return out
	var geo: Array = []
	for e in elenco:
		geo.append(_geo_rampa_incroci(e))
	for i in geo.size():
		var ga: Dictionary = geo[i]
		if ga.is_empty():
			continue
		for j in range(i + 1, geo.size()):
			var gb: Dictionary = geo[j]
			if gb.is_empty() or not _box_si_toccano(ga["box"], gb["box"]):
				continue
			# stesse regole di `Incroci.trova` (editor/incroci.gd 72 e 91): due rampe che si proseguono
			# (`prosegue_in`) non sono un incrocio, e un incontro vicino alle punte di tutte e due è un collegamento
			if str(ga["prosegue"]) != "" and str(ga["prosegue"]) == str(gb["id"]):
				continue
			if str(gb["prosegue"]) != "" and str(gb["prosegue"]) == str(ga["id"]):
				continue
			var pa: PackedVector2Array = ga["pl"]
			var pb: PackedVector2Array = gb["pl"]
			var pos: Array = []
			for u in pa.size() - 1:
				for v in pb.size() - 1:
					var x = Geometry2D.segment_intersects_segment(pa[u], pa[u + 1], pb[v], pb[v + 1])
					if x == null or not _incrocio_vero(x, pa, pb):
						continue
					var doppio := false
					for q in pos:
						if (q as Vector2).distance_to(x) < 2.0:
							doppio = true
							break
					if not doppio:
						pos.append(x)
			for x in pos:
				var sa: Array = _su_polilinea(ga, x)
				var sb: Array = _su_polilinea(gb, x)
				var mezza_a := lerpf(float(ga["mezze"][0]), float(ga["mezze"][1]), clampf(float(sa[1]), 0.0, 1.0))
				var mezza_b := lerpf(float(gb["mezze"][0]), float(gb["mezze"][1]), clampf(float(sb[1]), 0.0, 1.0))
				if _parete_blocca(float(sa[0]) * VPU_PER_MM, float(ga["parete"]), float(sb[0]) * VPU_PER_MM):
					_aggiungi_zona_incrocio(out, str(ga["nome"]), x, pb, mezza_b + PALLINA_RAGGIO_MM, mezza_b)
				if _parete_blocca(float(sb[0]) * VPU_PER_MM, float(gb["parete"]), float(sa[0]) * VPU_PER_MM):
					_aggiungi_zona_incrocio(out, str(gb["nome"]), x, pa, mezza_a + PALLINA_RAGGIO_MM, mezza_a)
	return out


## E11c: un incontro è un incrocio vero e non un collegamento vicino alle punte di tutte e due le rampe (regola di
## `Incroci.trova`, editor/incroci.gd 91 e 21: `VICINO_ESTREMO` = 30 mm).
static func _incrocio_vero(x: Vector2, pa: PackedVector2Array, pb: PackedVector2Array) -> bool:
	var vicino_a := x.distance_to(pa[0]) < Incroci.VICINO_ESTREMO or x.distance_to(pa[pa.size() - 1]) < Incroci.VICINO_ESTREMO
	if not vicino_a:
		return true
	return not (x.distance_to(pb[0]) < Incroci.VICINO_ESTREMO or x.distance_to(pb[pb.size() - 1]) < Incroci.VICINO_ESTREMO)


## E11c: l'asse di una rampa per gli incroci (stessa polilinea morbida con cui si traducono i punti, `Binario.levigato`)
## con la sua quota, l'altezza della sua parete (VPU) e la mezza larghezza ai due capi.
static func _geo_rampa_incroci(e: Dictionary) -> Dictionary:
	var r: Dictionary = e["r"]
	var punti: Array = _punti_rampa_mm(r)
	if punti.size() < 2:
		return {}
	var lev: Array = Binario.levigato(punti)
	var pl := PackedVector2Array()
	var zz := PackedFloat32Array()
	var ss := PackedFloat32Array()
	var acc := 0.0
	for i in lev.size():
		var v: Vector3 = lev[i]
		pl.append(Vector2(v.x, v.y))
		zz.append(v.z)
		if i > 0:
			acc += pl[i].distance_to(pl[i - 1])
		ss.append(acc)
	if pl.size() < 2 or acc <= 0.001:
		return {}
	var box := [1.0e30, 1.0e30, -1.0e30, -1.0e30]
	for q in pl:
		box[0] = minf(float(box[0]), q.x)
		box[1] = minf(float(box[1]), q.y)
		box[2] = maxf(float(box[2]), q.x)
		box[3] = maxf(float(box[3]), q.y)
	var larg: Array = _larghezze_rampa_mm(r)
	var pareti: Array = _altezze_pareti_rampa(e["pezzo"])
	return {"nome": str(e["nome"]), "id": str(r.get("id", "")), "prosegue": str(r.get("prosegue_in", "")),
		"pl": pl, "z": zz, "s": ss, "tot": acc, "box": box,
		"mezze": [float(larg[0]) * 0.5, float(larg[1]) * 0.5],
		"parete": maxf(float(pareti[0]), float(pareti[1]))}


## E11c: [quota in mm, frazione lungo la rampa 0..1] del punto dell'asse più vicino a `x` (piano, mm).
static func _su_polilinea(geo: Dictionary, x: Vector2) -> Array:
	var pl: PackedVector2Array = geo["pl"]
	var zz: PackedFloat32Array = geo["z"]
	var ss: PackedFloat32Array = geo["s"]
	var dmin := INF
	var z_out := 0.0
	var s_out := 0.0
	for i in pl.size() - 1:
		var a := pl[i]
		var ab := pl[i + 1] - a
		var l2 := ab.length_squared()
		var t := 0.0 if l2 < 1.0e-9 else clampf((x - a).dot(ab) / l2, 0.0, 1.0)
		var dd := (a + ab * t).distance_squared_to(x)
		if dd < dmin:
			dmin = dd
			z_out = lerpf(float(zz[i]), float(zz[i + 1]), t)
			s_out = lerpf(float(ss[i]), float(ss[i + 1]), t)
	return [z_out, s_out / maxf(float(geo["tot"]), 0.001)]


## E11c: le altezze (VPU) delle due pareti che VUPIICS costruisce per un pezzo rampa: [sinistra, destra].
static func _altezze_pareti_rampa(pezzo: Dictionary) -> Array:
	match int(pezzo.get("type", P.RAMPA_TIPO_PIATTA)):
		P.RAMPA_TIPO_1FILO, P.RAMPA_TIPO_2FILI:
			return [RAMPA_FILO_12_PARETI, RAMPA_FILO_12_PARETI]
		P.RAMPA_TIPO_4FILI:
			return [RAMPA_FILO_4_PARETI, RAMPA_FILO_4_PARETI]
		P.RAMPA_TIPO_3FILI_DX:
			return [RAMPA_FILO_3_BASSA, RAMPA_FILO_4_PARETI]
		P.RAMPA_TIPO_3FILI_SX:
			return [RAMPA_FILO_4_PARETI, RAMPA_FILO_3_BASSA]
	return [float(pezzo.get("left_wall_height", P.RAMPA_LEFT_WALL_HEIGHT)), float(pezzo.get("right_wall_height", P.RAMPA_RIGHT_WALL_HEIGHT))]


## E11c: la parete di una rampa ferma la pallina che corre sull'altra? È lo stesso controllo di `LineSeg::HitTestBasic`
## (vpx/physics/collide.cpp 169-174): la parete (da z_parete a z_parete + h, in VPU) è provata se la fascia
## hitz ± raggio/2 del centro della pallina la tocca. Quote in VPU.
static func _parete_blocca(z_parete_vpu: float, h_parete_vpu: float, z_altra_vpu: float) -> bool:
	if h_parete_vpu <= 0.0:
		return false
	var hitz := z_altra_vpu + PALLINA_RAGGIO
	return not (hitz + PALLINA_RAGGIO * 0.5 < z_parete_vpu or hitz - PALLINA_RAGGIO * 0.5 > z_parete_vpu + h_parete_vpu)


static func _aggiungi_zona_incrocio(out: Dictionary, nome: String, pos: Vector2, altro: PackedVector2Array, raggio: float, mezza := -1.0) -> void:
	if not out.has(nome):
		out[nome] = []
	for z in out[nome]:
		if Vector2(z["pos"]).distance_to(pos) < 2.0 and absf(float(z["raggio"]) - raggio) < 0.01:
			return
	out[nome].append({"pos": pos, "altro": altro, "raggio": raggio,
		"mezza": mezza if mezza >= 0.0 else maxf(raggio - PALLINA_RAGGIO_MM, 0.0)})


static func _box_si_toccano(a: Array, b: Array) -> bool:
	return not (float(a[2]) < float(b[0]) or float(b[2]) < float(a[0]) or float(a[3]) < float(b[1]) or float(b[3]) < float(a[1]))


## E11c: le forme di una rampa senza le PARETI che cadono nelle zone d'incrocio `zone` (di `_zone_pareti_rampe`).
## Le pareti di VUPIICS sono i segmenti (`linea`: `AddWallLineSeg`, ramp_fisica.cpp 516-540) e i giunti in piedi ai
## capi delle pareti (`punto`: `AddJoint2D`, HitLineZ); il PAVIMENTO sono i triangoli (`triangolo`), che restano
## sempre, e i giunti del bordo del pavimento (`filo`: `AddJoint`, HitLine3D): E11d li toglie solo dove c'è il
## pavimento dell'altra rampa (capsula di raggio = mezza larghezza dell'altra), perché con quote diverse fino a 8 mm
## il giunto della rampa più alta scalcia la pallina che corre su quella più bassa (vedi il ramo «filo» sotto).
## Un segmento che attraversa la zona si SPEZZA: si tengono i pezzi fuori dalla zona, con i capi sulla stessa retta,
## gli stessi valori e la stessa finestra in quota (box) del segmento di VUPIICS; se la zona lo copre tutto,
## sparisce. Nessun'altra forma cambia: fuori dall'incrocio la rampa ha esattamente le forme di VUPIICS.
static func _forme_rampa_tagliate(forme: Array, zone: Array) -> Array:
	var out: Array = []
	# E11d: i giunti del BORDO del pavimento (`filo`, HitLine3D di Ramp::AddJoint sulle due sponde e ai capi) si
	# tolgono solo dove c'è il pavimento dell'altra rampa (capsula di raggio = mezza larghezza dell'altra): se le due
	# rampe hanno quote diverse (l'editor permette fino a 8 mm), il giunto della rampa più alta che attraversa il
	# corridoio di quella più bassa tocca la pallina (è una linea a quota del pavimento alto, a meno del raggio dalla
	# pallina che corre più in basso) e la scalcia via. I TRIANGOLI del pavimento non si toccano.
	var zone_pav: Array = []
	for z in zone:
		zone_pav.append({"pos": z["pos"], "altro": z["altro"],
			"raggio": float(z.get("mezza", maxf(float(z["raggio"]) - PALLINA_RAGGIO_MM, 0.0))) + 1.0})
	for f in forme:
		if not f is Dictionary:
			out.append(f)
			continue
		var tipo := str(f.get("tipo", ""))
		var p: Array = f.get("p", []) if f.get("p") is Array else []
		if tipo == "linea" and p.size() >= 4:
			var a := Vector2(float(p[0]), float(p[1])) * MM
			var b := Vector2(float(p[2]), float(p[3])) * MM
			for t in _fuori_dalle_zone(a, b, zone):
				if float(t[0]) <= 0.0 and float(t[1]) >= 1.0:
					out.append(f)
				else:
					out.append(_linea_tagliata(f, a.lerp(b, float(t[0])), a.lerp(b, float(t[1]))))
		elif tipo == "punto" and p.size() >= 2:
			if not _in_zone(Vector2(float(p[0]), float(p[1])) * MM, zone):
				out.append(f)
		elif tipo == "filo" and p.size() >= 6:
			var a := Vector2(float(p[0]), float(p[1])) * MM
			var b := Vector2(float(p[3]), float(p[4])) * MM
			var z1 := float(p[2])
			var z2 := float(p[5])
			var pezzi: Array = _fuori_dalle_zone(a, b, zone_pav)
			if pezzi.size() == 1 and float(pezzi[0][0]) <= 0.0 and float(pezzi[0][1]) >= 1.0:
				out.append(f)
			else:
				for t in pezzi:
					var t0 := float(t[0])
					var t1 := float(t[1])
					if (t1 - t0) * a.distance_to(b) < 0.01:
						continue
					out.append(_filo_tagliato(f, a, b, z1, z2, t0, t1))
		else:
			out.append(f)
	return out


## E11d: pezzo di un giunto del pavimento (`filo`, HitLine3D) fra i parametri t0..t1 del segmento a-b (mm), con la
## quota interpolata (stessi valori e stessa finestra in quota di VUPIICS).
static func _filo_tagliato(f: Dictionary, a: Vector2, b: Vector2, z1: float, z2: float, t0: float, t1: float) -> Dictionary:
	var qa := a.lerp(b, t0)
	var qb := a.lerp(b, t1)
	var za := lerpf(z1, z2, t0)
	var zb := lerpf(z1, z2, t1)
	var n: Dictionary = f.duplicate()
	n["p"] = [qa.x * VPU_PER_MM, qa.y * VPU_PER_MM, za, qb.x * VPU_PER_MM, qb.y * VPU_PER_MM, zb]
	var box: Array = (f.get("box", []) as Array).duplicate()
	if box.size() >= 6:
		box[0] = minf(qa.x, qb.x) * VPU_PER_MM
		box[1] = minf(qa.y, qb.y) * VPU_PER_MM
		box[2] = minf(za, zb)
		box[3] = maxf(qa.x, qb.x) * VPU_PER_MM
		box[4] = maxf(qa.y, qb.y) * VPU_PER_MM
		box[5] = maxf(za, zb)
		n["box"] = box
	return n


## E11c: pezzo di un segmento-parete di VUPIICS (stessi valori, stessa finestra in quota) fra `qa` e `qb` (mm).
static func _linea_tagliata(f: Dictionary, qa: Vector2, qb: Vector2) -> Dictionary:
	var n: Dictionary = f.duplicate()
	n["p"] = [qa.x * VPU_PER_MM, qa.y * VPU_PER_MM, qb.x * VPU_PER_MM, qb.y * VPU_PER_MM]
	var box: Array = (f.get("box", []) as Array).duplicate()
	if box.size() >= 6:
		box[0] = minf(qa.x, qb.x) * VPU_PER_MM
		box[1] = minf(qa.y, qb.y) * VPU_PER_MM
		box[3] = maxf(qa.x, qb.x) * VPU_PER_MM
		box[4] = maxf(qa.y, qb.y) * VPU_PER_MM
		n["box"] = box
	return n


## E11c: i tratti (intervalli di t, P = a + t·(b−a)) del segmento a-b che stanno FUORI dalle zone d'incrocio.
static func _fuori_dalle_zone(a: Vector2, b: Vector2, zone: Array) -> Array:
	var d := b - a
	var dentro: Array = []
	for z in zone:
		var pl: PackedVector2Array = z["altro"]
		var rg := float(z["raggio"])
		for i in pl.size() - 1:
			var iv: Array = _intervallo_capsula(a, d, pl[i], pl[i + 1], rg)
			if iv.is_empty():
				continue
			var t0 := maxf(float(iv[0]), 0.0)
			var t1 := minf(float(iv[1]), 1.0)
			if t1 > t0:
				dentro.append([t0, t1])
	if dentro.is_empty():
		return [[0.0, 1.0]]
	dentro.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	var uniti: Array = []
	for iv in dentro:
		if uniti.is_empty() or float(iv[0]) > float(uniti[uniti.size() - 1][1]):
			uniti.append([float(iv[0]), float(iv[1])])
		else:
			uniti[uniti.size() - 1][1] = maxf(float(uniti[uniti.size() - 1][1]), float(iv[1]))
	# pezzi di ricambio: si scartano quelli più corti di 0,01 mm (un segmento degenere non è una parete)
	var minimo := 0.01 / maxf(d.length(), 0.0001)
	var fuori: Array = []
	var t := 0.0
	for iv in uniti:
		if float(iv[0]) > t + minimo:
			fuori.append([t, float(iv[0])])
		t = maxf(t, float(iv[1]))
	if t < 1.0 - minimo:
		fuori.append([t, 1.0])
	return fuori


## E11c: intervallo di t per cui il punto a + t·d sta dentro la capsula attorno al segmento q1-q2 (raggio rg):
## il rettangolo attorno al segmento più i due cerchi ai capi. [] se non la tocca.
static func _intervallo_capsula(a: Vector2, d: Vector2, q1: Vector2, q2: Vector2, rg: float) -> Array:
	var tmin := INF
	var tmax := -INF
	var aa := d.length_squared()
	for qi in 2:
		var q: Vector2 = q1 if qi == 0 else q2
		var f: Vector2 = a - q
		var bb: float = 2.0 * f.dot(d)
		var cc: float = f.length_squared() - rg * rg
		if aa < 1.0e-12:
			if cc <= 0.0:
				tmin = -INF
				tmax = INF
			continue
		var disc := bb * bb - 4.0 * aa * cc
		if disc < 0.0:
			continue
		var sq := sqrt(disc)
		tmin = minf(tmin, (-bb - sq) / (2.0 * aa))
		tmax = maxf(tmax, (-bb + sq) / (2.0 * aa))
	var u := q2 - q1
	var lung := u.length()
	if lung > 1.0e-9:
		u = u / lung
		var n := u.orthogonal()
		var perp: Array = _intervallo_lineare((a - q1).dot(n), d.dot(n), -rg, rg)
		var proj: Array = _intervallo_lineare((a - q1).dot(u), d.dot(u), 0.0, lung)
		if not perp.is_empty() and not proj.is_empty():
			var r0 := maxf(float(perp[0]), float(proj[0]))
			var r1 := minf(float(perp[1]), float(proj[1]))
			if r1 >= r0:
				tmin = minf(tmin, r0)
				tmax = maxf(tmax, r1)
	if tmin > tmax:
		return []
	return [tmin, tmax]


static func _intervallo_lineare(c: float, k: float, lo: float, hi: float) -> Array:
	if absf(k) < 1.0e-12:
		return [-INF, INF] if c >= lo and c <= hi else []
	var t0 := (lo - c) / k
	var t1 := (hi - c) / k
	return [minf(t0, t1), maxf(t0, t1)]


static func _in_zone(q: Vector2, zone: Array) -> bool:
	for z in zone:
		var pl: PackedVector2Array = z["altro"]
		var rg := float(z["raggio"])
		for i in pl.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, pl[i], pl[i + 1]).distance_to(q) <= rg:
				return true
	return false


## E8: le PARETI SOLIDE delle rampe dell'editor, dove la rampa è bassa, tradotte in pezzi «surface» di VUPIICS.
## È la regola dell'editor (`motore/tavolo_fisico.gd` 815-907: `_crea_solido_rampa`, `_pareti_rampa`,
## `_chiusura_rampa`), la stessa per ogni tavolo disegnato:
##  - si accende per ogni rampa con `solida` vero (predefinito: `tavolo["rampe_solide"]`, come l'editor) e non
##    `senza_solido`; per i livelli della rampa (`livello`, `livello_fine`, 0), saltando il piano d'arrivo di una rampa
##    che sale da un altro livello (tavolo_fisico.gd 835-839);
##  - la rampa è bassa dove l'altezza sul piano del livello sta fra -1 e `libero_sotto_rampa` (27..60 mm, predefinito
##    32 = pallina 27 + margine; tavolo_fisico.gd 842-846);
##  - per ogni tratto basso: due pareti laterali (a ±mezza larghezza dalla linea, con l'invito svasato all'imbocco a
##    terra: `invito`, 30 mm; tavolo_fisico.gd 868-879) dal piano fino a `libero_sotto_rampa` sopra il piano del livello,
##    e le due chiusure inclinate ai capi (aperte solo dove la rampa tocca terra; tavolo_fisico.gd 881-884, 896-907);
##  - in VUPIICS le pareti sono Surface: una fascia chiusa spessa `RAMPA_PARETE_SPESSORE` con la faccia interna
##    `RAMPA_PARETE_MARGINE` FUORI dal bordo della rampa (la pallina che corre SULLA rampa arriva al bordo, non oltre;
##    così le pareti non la toccano, mentre fermano quella che arriva di lato sul piano). Le chiusure stanno sotto il
##    pavimento della rampa (altezza = quota del capo del tratto basso) e non toccano chi è sulla rampa.
## Le quote dei punti sono assolute (come `Binario`: PianiRialzati scrive la quota del livello nei punti).
static func muri_rampe_solide(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco: Array = []
	var elenco_t = tavolo.get("rampe", [])
	var da_nastro_gia := {}
	if elenco_t is Array:
		for r in elenco_t:
			if not r is Dictionary:
				continue
			if r.has("da_nastro"):
				da_nastro_gia[str(r["da_nastro"])] = true
			elenco.append(r)
	for rn in _nastri_generati(tavolo)["rampe"]:
		if not da_nastro_gia.has(str(rn.get("da_nastro", ""))):
			elenco.append(rn)
	# G (20/12/2026): le pareti solide E8 si TAGLIANO nella zona d'incrocio come le pareti della rampa (E11c): dove
	# un'altra rampa attraversa il corridoio, la sua pallina non deve trovare la parete solida (32 mm da terra) di
	# questa rampa. Le stesse zone di `_zone_pareti_rampe` (solo incroci fra rampe: per un nastro piatto la rampa bassa
	# resta solida, regola dell'editor: `test_collaudo` «incroci gioco test 1»). Senza incroci: nessuna zona, niente cambia.
	var zone_incroci: Dictionary = _zone_pareti_rampe(tavolo)
	for r in elenco:
		out.append_array(_pareti_solide_rampa(tavolo, r, zone_incroci.get(str(r.get("id", "")), [])))
	return out


static func _pareti_solide_rampa(tavolo: Dictionary, r: Dictionary, zone: Array = []) -> Array:
	var out: Array = []
	var id := str(r.get("id", ""))
	if id == "":
		return out
	if bool(r.get("senza_solido", false)) or not bool(r.get("solida", tavolo.get("rampe_solide", true))):
		return out
	var punti := _punti_rampa_mm(r)
	if punti.size() < 2:
		return out
	var bin := Binario.new(id, punti)
	if r.get("mezze") is Array:
		bin.imposta_mezze(r["mezze"])
	var collidable := bool(r.get("solido_iniziale", true))
	var lv_in := int(r.get("livello", 0))
	var lv_fin := int(r.get("livello_fine", 0))
	var livelli := {}
	for lv in [lv_in, lv_fin, 0]:
		livelli[lv] = true
	var libero := clampf(float(tavolo.get("libero_sotto_rampa", RAMPA_LIBERO_SOTTO)), 27.0, 60.0)
	var larg := _larghezze_rampa_mm(r)
	var run := 0
	for lv in livelli:
		if lv != 0 and lv == lv_fin and lv != lv_in:
			continue
		var q := _quota_livello_mm(tavolo, {"livello": lv})
		var basso := PackedByteArray()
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
				var aperto_inizio := i == 0 and absf(bin.altezze[0] - q) < 1.0
				var aperto_fine := j == bin.punti.size() - 1 and absf(bin.altezze[j] - q) < 1.0
				out.append_array(_pezzi_pareti_rampa(tavolo, r, bin, larg, collidable, i, j, q, libero, aperto_inizio, aperto_fine, run, zone))
				run += 1
			i = j + 1
	return out


static func _pezzi_pareti_rampa(tavolo: Dictionary, r: Dictionary, bin: Binario, larg: Array, collidable: bool,
		i0: int, i1: int, q: float, libero: float, aperto_inizio: bool, aperto_fine: bool, run: int, zone: Array = []) -> Array:
	var out: Array = []
	var nome := str(r.get("id", ""))
	var invito := float(r.get("invito", RAMPA_INVITO))
	var spess := RAMPA_PARETE_SPESSORE
	var marg := RAMPA_PARETE_MARGINE
	var tot := maxf(bin.lunghezza, 0.001)
	# le due linee laterali come `_pareti_rampa` dell'editor (868-879), più il margine fuori dal bordo della rampa
	var lati := {1.0: PackedVector2Array(), -1.0: PackedVector2Array()}
	for k in range(i0, i1 + 1):
		var s := float(bin.lunghezze[k])
		var n := bin.direzione(minf(s, bin.lunghezza - 0.5)).orthogonal()
		var mezza := RAMPA_MEZZA
		if bin.larga():
			mezza = bin.mezza(s)
		elif aperto_inizio and s - float(bin.lunghezze[i0]) < RAMPA_INVITO_LUNGO:
			mezza = lerpf(invito, RAMPA_MEZZA, (s - float(bin.lunghezze[i0])) / RAMPA_INVITO_LUNGO)
		# il bordo vero della rampa in VUPIICS: la parete deve stare almeno fuori da quello
		var mezza_vpx := 0.5 * lerpf(float(larg[0]), float(larg[1]), clampf(s / tot, 0.0, 1.0))
		var d := maxf(mezza, mezza_vpx) + marg
		for lato in [1.0, -1.0]:
			lati[lato].append(bin.punti[k] + n * (d * float(lato)))
	var ht_parete := (q + libero) * VPU_PER_MM
	var hb := q * VPU_PER_MM
	for lato in [1.0, -1.0]:
		var linea: PackedVector2Array = lati[lato]
		var nrms: Array = []
		for k in range(i0, i1 + 1):
			var s := float(bin.lunghezze[k])
			nrms.append(bin.direzione(minf(s, bin.lunghezza - 0.5)).orthogonal() * float(lato))
		var tenere := _semplifica_polilinea(linea, RAMPA_PARETE_SEMPLIFICA)
		# G: la fascia (interna a `marg` dal bordo, spessa `spess` verso l'esterno) si spezza nelle zone d'incrocio:
		# ogni pezzo fuori dalle zone è una Surface chiusa (dentro avanti, fuori indietro) come prima.
		var fasce: Array = _fasce_parete(linea, nrms, tenere, spess, zone)
		var suff: String = "sx" if float(lato) > 0.0 else "dx"
		for nf in fasce.size():
			var inner: PackedVector2Array = fasce[nf][0]
			var outer: PackedVector2Array = fasce[nf][1]
			var poly: Array = []
			for q_in in inner:
				poly.append(q_in)
			var i := outer.size() - 1
			while i >= 0:
				poly.append(outer[i])
				i -= 1
			var nome_f := "%s@solido%d_%s" % [nome, run, suff]
			if fasce.size() > 1:
				nome_f += "_%d" % nf
			out.append(_pezzo_surface(nome_f, {"punti": poly, "fionda": []}, hb, ht_parete, 0.0, collidable))
	# chiusure ai capi del tratto basso che non toccano terra (`_chiusura_rampa`, tavolo_fisico.gd 881-884, 896-907)
	var fuori := Vector2.ZERO
	var h_capo := 0.0
	if not aperto_inizio:
		fuori = -bin.direzione(float(bin.lunghezze[i0]))
		h_capo = float(bin.altezze[i0])
		_chiusure_solide(out, nome, run, "in", _chiusura_rampa(tavolo, r, lati[1.0][0], lati[-1.0][0], fuori),
			hb, h_capo * VPU_PER_MM, collidable, zone)
	if not aperto_fine:
		fuori = bin.direzione(minf(float(bin.lunghezze[i1]), bin.lunghezza - 0.5))
		h_capo = float(bin.altezze[i1])
		_chiusure_solide(out, nome, run, "fine", _chiusura_rampa(tavolo, r, lati[1.0][lati[1.0].size() - 1], lati[-1.0][lati[-1.0].size() - 1], fuori),
			hb, h_capo * VPU_PER_MM, collidable, zone)
	return out


## G: le fasce (interna, esterna) di una parete solida E8 fuori dalle zone d'incrocio `zone`: stessi punti della
## polilinea semplificata (`tenere`) e stessa fascia di prima quando `zone` è vuota; un tratto dentro la zona si toglie
## e la fascia si spezza in due pezzi (la faccia interna resta a `linea`, l'esterna a `linea` + normale × spessore).
static func _fasce_parete(linea: PackedVector2Array, nrms: Array, tenere: Array, spess: float, zone: Array) -> Array:
	var fasce: Array = []
	var cur_in := PackedVector2Array()
	var cur_out := PackedVector2Array()
	for idx in tenere.size() - 1:
		var ai: int = int(tenere[idx])
		var bi: int = int(tenere[idx + 1])
		var p0 := linea[ai]
		var p1 := linea[bi]
		var pezzi: Array = [[0.0, 1.0]] if zone.is_empty() else _fuori_dalle_zone(p0, p1, zone)
		for pc in pezzi:
			var t0 := float(pc[0])
			var t1 := float(pc[1])
			if (t1 - t0) * p0.distance_to(p1) < 0.01:
				continue
			var in0 := p0.lerp(p1, t0)
			var in1 := p0.lerp(p1, t1)
			var n0: Vector2 = (nrms[ai] as Vector2).lerp(nrms[bi], t0)
			var n1: Vector2 = (nrms[ai] as Vector2).lerp(nrms[bi], t1)
			var continua := cur_in.size() > 0 and t0 <= 1.0e-9
			if not continua:
				if cur_in.size() >= 2:
					fasce.append([cur_in, cur_out])
				cur_in = PackedVector2Array()
				cur_out = PackedVector2Array()
				cur_in.append(in0)
				cur_out.append(in0 + n0 * spess)
			cur_in.append(in1)
			cur_out.append(in1 + n1 * spess)
			if t1 < 1.0 - 1.0e-9:
				if cur_in.size() >= 2:
					fasce.append([cur_in, cur_out])
				cur_in = PackedVector2Array()
				cur_out = PackedVector2Array()
	if cur_in.size() >= 2:
		fasce.append([cur_in, cur_out])
	return fasce


## G: le chiusure solide E8 (`_pezzo_parete_linea`) tagliate nelle zone d'incrocio. Senza zone: stessi pezzi e stessi
## nomi di prima (`<nome>@solido<run>_chiusa_<lato>_<out.size()>`).
static func _chiusure_solide(out: Array, nome: String, run: int, lato_ch: String, linee: Array, hb: float, ht: float,
		collidable: bool, zone: Array) -> void:
	for linea in linee:
		var pts: PackedVector2Array = linea
		var a := pts[0]
		var b := pts[pts.size() - 1]
		var pezzi: Array = [[0.0, 1.0]] if zone.is_empty() else _fuori_dalle_zone(a, b, zone)
		for pc in pezzi:
			var t0 := float(pc[0])
			var t1 := float(pc[1])
			if (t1 - t0) * a.distance_to(b) < 0.01:
				continue
			var sub := PackedVector2Array([a.lerp(b, t0), a.lerp(b, t1)])
			var pz := _pezzo_parete_linea("%s@solido%d_chiusa_%s_%d" % [nome, run, lato_ch, out.size()], sub, hb, ht, collidable)
			if not pz.is_empty():
				out.append(pz)


## Le due linee della chiusura inclinata dell'editor (`tavolo_fisico.gd` 896-907).
static func _chiusura_rampa(tavolo: Dictionary, r: Dictionary, a: Vector2, b: Vector2, fuori: Vector2) -> Array:
	var cx := float(tavolo.get("centro_x", 0.0))
	var vicino := a if absf(a.x - cx) < absf(b.x - cx) else b
	if str(r.get("chiusura", "centro")) == "fuori":
		vicino = b if vicino == a else a
	var lontano := b if vicino == a else a
	var punta := lontano + fuori * RAMPA_CHIUSURA_LUNGO
	return [PackedVector2Array([vicino, punta]), PackedVector2Array([lontano, punta])]


static func _pezzo_parete_linea(nome: String, linea: PackedVector2Array, hb: float, ht: float, collidable: bool) -> Dictionary:
	var a: Vector2 = linea[0]
	var b: Vector2 = linea[linea.size() - 1]
	var d := b - a
	if d.length() < 1e-6:
		return {}
	var n := d.normalized().orthogonal() * (RAMPA_PARETE_SPESSORE * 0.5)
	var poly: Array = [a + n, b + n, b - n, a - n]
	return _pezzo_surface(nome, {"punti": poly, "fionda": []}, hb, maxf(ht, hb + 0.01), 0.0, collidable)


## Indici dei punti da tenere di una polilinea (Ramer-Douglas-Peucker): toglie i punti inutili dei tratti dritti.
static func _semplifica_polilinea(p: PackedVector2Array, toll: float) -> Array:
	var out: Array = []
	var n := p.size()
	if n <= 2:
		for i in n:
			out.append(i)
		return out
	var tenere: Array = []
	tenere.resize(n)
	tenere.fill(false)
	tenere[0] = true
	tenere[n - 1] = true
	_rdp(p, 0, n - 1, toll, tenere)
	for i in n:
		if tenere[i]:
			out.append(i)
	return out


static func _rdp(p: PackedVector2Array, a: int, b: int, toll: float, tenere: Array) -> void:
	if b <= a + 1:
		return
	var pa := p[a]
	var pb := p[b]
	var d := pb - pa
	var l := d.length()
	var imax := -1
	var dmax := -1.0
	for i in range(a + 1, b):
		var dist := p[i].distance_to(pa) if l < 1e-9 else absf(d.cross(p[i] - pa)) / l
		if dist > dmax:
			dmax = dist
			imax = i
	if imax >= 0 and dmax > toll:
		tenere[imax] = true
		_rdp(p, a, imax, toll, tenere)
		_rdp(p, imax, b, toll, tenere)


## F16: i campi del TAVOLO di VUPIICS (`MotoreVPX.fisica_tavolo`: angle_tilt_min/max, gravity) ricavati dal
## `tavolo["fisica"]` dell'editor, con la stessa precedenza di `TavoloFisico.fis()` (valore del tavolo, poi
## config/gioco.cfg, poi il predefinito 950 mm/s²). L'inverso di `fisica_vpx.gd` 191-199 / 285 (dove la misura di VPX
## in mm/s² diventa `fisica.gravita`, l'accelerazione della pallina che rotola): si tiene la forza di gravità
## predefinita di VUPIICS e si ricava la pendenza.
## E12 (20/12/2026, Passo 1): i campi fisici del TAVOLO del tavolo disegnato, coi nomi e le unità del table.json di
## VUPIICS (utils/JSONSerializer.cpp 609-660: gravity VPU/VPT², gradi per le pendenze, VPU per il vetro).
## I predefiniti sono quelli del tavolo NUOVO di VUPIICS (src/assets/blankTable.vpz/table.json, copiati per script in
## predefiniti_vpx.gd): pendenze 5/10 → 6,0° a difficoltà 0,2, gravità 0,97·GRAVITYCONST, vetro 294,1176/117,647 VPU
## (6,25"/2,5", non i 210/210 di pintable.h). Il profilo resta 10.8 (0: SetLoadDefaults pintable.cpp 3804; il modello
## blankTable.vpz ha 1 = 10.9 ed è esposto nel pannello).
## I campi si scrivono in `tavolo["tavola_fisica_vpx"]` quando l'utente li cambia (pannello TAVOLO, sezione avanzata).
## Per i tavoli vecchi con `tavolo["fisica"]` (pendenza_gradi/gravita_forza o gravita in mm/s² misurata in VPX) si
## usano quei valori come prima: i tavoli senza `tavola_fisica_vpx` e senza `fisica` prendono i predefiniti di VUPIICS.
static func tavola_fisica_vpx(tavolo: Dictionary) -> Dictionary:
	var out := {
		"override_physics": 0,
		"physic_profile": P.PIN_TABLE_PROFILE,
		"override_physics_flipper": false,
		"gravity": P.TAVOLO_GRAVITY,
		"friction": P.TAVOLO_FRICTION,
		"elasticity": P.TAVOLO_ELASTICITY,
		"elasticity_falloff": P.TAVOLO_ELASTICITY_FALLOFF,
		"scatter": P.TAVOLO_SCATTER,
		"default_scatter": P.TAVOLO_DEFAULT_SCATTER,
		"nudge_time": P.TAVOLO_NUDGE_TIME,
		"physics_max_loops": P.TAVOLO_PHYSICS_MAX_LOOPS,
		"angle_tilt_min": P.TAVOLO_ANGLE_TILT_MIN,
		"angle_tilt_max": P.TAVOLO_ANGLE_TILT_MAX,
		"difficulty": P.TAVOLO_DIFFICULTY,
		"glass_top_height": P.TAVOLO_GLASS_TOP_HEIGHT,
		"glass_bottom_height": P.TAVOLO_GLASS_BOTTOM_HEIGHT,
	}
	var d = tavolo.get("tavola_fisica_vpx", null)
	var aveva := d is Dictionary and not (d as Dictionary).is_empty()
	if d is Dictionary:
		for k in out.keys():
			if not (d as Dictionary).has(k):
				continue
			var v = (d as Dictionary)[k]
			if k in ["override_physics", "physic_profile", "physics_max_loops"]:
				if k == "physic_profile" and v is String:
					out[k] = 1 if str(v) == "10.9" else 0
				else:
					out[k] = int(v)
			elif k == "override_physics_flipper":
				out[k] = bool(v)
			else:
				out[k] = float(v)
		# i campi dell'insieme fisica globale, se un giorno ci saranno (stessi nomi di DatiTavolo in mondo_vpx.h)
		for k in ["override_min_slope", "override_max_slope", "override_gravity_constant",
				"override_contact_friction", "override_elasticity", "override_elasticity_falloff",
				"override_scatter_angle", "override_contact_scatter_angle"]:
			if (d as Dictionary).has(k):
				out[k] = float((d as Dictionary)[k])
	if not aveva:
		var f = tavolo.get("fisica", {})
		if f is Dictionary and not (f as Dictionary).is_empty():
			if (f as Dictionary).has("pendenza_gradi") and (f as Dictionary).has("gravita_forza"):
				out["angle_tilt_min"] = float(f["pendenza_gradi"])
				out["angle_tilt_max"] = float(f["pendenza_gradi"])
				out["gravity"] = float(f["gravita_forza"])
			elif (f as Dictionary).has("gravita"):
				var g := float(f["gravita"])
				var c := MM / (VPT * VPT)                         # 1 VPU/VPT² in mm/s²
				var seno := clampf(g / (ROTOLAMENTO_SFERA * GRAVITA_VPX * c), 0.0, 1.0)
				var pendenza := rad_to_deg(asin(seno))
				out["angle_tilt_min"] = pendenza
				out["angle_tilt_max"] = pendenza
				out["gravity"] = GRAVITA_VPX
	return out


## Profilo fisico del tavolo disegnato: vero = 10.9 (PhysicProfile::V10_9 = 1), falso = 10.8.
static func profilo_109(tavolo: Dictionary) -> bool:
	return int(tavola_fisica_vpx(tavolo).get("physic_profile", 0)) == 1


static func dati_fisica_tavolo(tavolo: Dictionary) -> Dictionary:
	var tp := tavola_fisica_vpx(tavolo)
	var out := {
		"angle_tilt_min": float(tp["angle_tilt_min"]),
		"angle_tilt_max": float(tp["angle_tilt_max"]),
		"difficulty": float(tp["difficulty"]),
		"gravity": float(tp["gravity"]),
		"friction": float(tp["friction"]),
		"elasticity": float(tp["elasticity"]),
		"elasticity_falloff": float(tp["elasticity_falloff"]),
		"scatter": float(tp["scatter"]),
		"default_scatter": float(tp["default_scatter"]),
		"override_physics": int(tp["override_physics"]),
	}
	for k in tp:
		if str(k).begins_with("override_") and not str(k) in ["override_physics", "override_physics_flipper"]:
			out[k] = float(tp[k])
	return out


## E12 (20/12/2026, VETRO): altezze del vetro in VPU [alto, basso]. Se l'utente non le ha scritte si parte dal
## predefinito del tavolo nuovo di VUPIICS (blankTable.vpz) e lo si alza, mantenendo la pendenza, quanto basta perché la
## pallina non resti schiacciata contro il vetro sopra qualunque forma del tavolo: come farebbe un autore VPX che in
## Table -> Physics alza «Glass Top/Bottom Height» guardando la rampa più alta. Il controllo usa il riquadro di ogni
## forma (zlow = pavimento della forma, y minima e massima) e il vetro nel punto più basso della forma.
## Con le forme basse il vetro resta esattamente il predefinito di VUPIICS.
const VETRO_MARGINE := 5.0   # VPU (2,7 mm) oltre il diametro della pallina
static func vetro_tavolo(tavolo: Dictionary, urti: Array, tp: Dictionary) -> Array:
	var gtop := float(tp["glass_top_height"])
	var gbot := float(tp["glass_bottom_height"])
	var d = tavolo.get("tavola_fisica_vpx", null)
	if d is Dictionary and ((d as Dictionary).has("glass_top_height") or (d as Dictionary).has("glass_bottom_height")):
		return [gtop, gbot]                                   # li ha scritti l'autore: si usano come sono
	var bordi := [0.0, 0.0, 952.0, 2162.0]
	var dim = tavolo.get("dimensioni", null)
	if dim is Vector2:
		bordi = [0.0, 0.0, float(dim.x) * VPU_PER_MM, float(dim.y) * VPU_PER_MM]
	elif tavolo.has("campo"):
		bordi = [0.0, 0.0, float(tavolo["campo"]) * VPU_PER_MM, 1240.0 * VPU_PER_MM]
	var alto := float(bordi[1])
	var basso := float(bordi[3])
	var alza := 0.0
	for u in urti:
		if not u is Dictionary:
			continue
		if str(u.get("tipo", "")) in ["sensore", "kicker"]:
			continue                                           # sensori e buche non sono pavimenti
		var box = u.get("box", null)
		if not box is Array or (box as Array).size() < 6:
			continue
		var zl := float(box[2])
		var y_worst := float(box[4]) if gtop > gbot else float(box[1])
		var f := clampf((y_worst - alto) / maxf(basso - alto, 1.0e-6), 0.0, 1.0)
		var zg := lerpf(gtop, gbot, f)
		alza = maxf(alza, zl + 2.0 * PALLINA_RAGGIO + VETRO_MARGINE - zg)
	if alza > 0.0:
		gtop += alza
		gbot += alza
	return [gtop, gbot]


## E14 (20/12/2026): QUOTA DI UN PEZZO NEL PACK. VUPIICS prende la quota di base di flipper, bumper, spinner, cancello,
## kicker e Trigger dal campo `surface` (nome di un pezzo Surface/Ramp: PinTable::GetSurfaceHeight). I tavoli disegnati
## non hanno superfici con nome: quel campo porta la quota in VPU con la forma `tps_z=<numero>` (VUPIICS la legge in
## GetSurfaceHeight), la stessa che il nostro motore usa per quel pezzo: stesso z nei due motori.
static func _superficie_z(z_vpu: float) -> String:
	return "tps_z=" + _num_testo(z_vpu)


## Quota in VPU del livello `livello` (per i pezzi che in VUPIICS leggono `surface`).
static func _livello_vpu(tavolo: Dictionary, livello: int) -> float:
	return _quota_livello_mm(tavolo, {"livello": livello}) * VPU_PER_MM


## E14 (20/12/2026): I BORDI DEL TAVOLO NEL PACK VPX. Il tavolo disegnato nell'editor finisce con lo SCARICO: l'area
## sotto `dimensioni.y` (tavolo_vpx.gd `_nello_scarico`: da +25 a +65 mm sotto il bordo del tavolo). In VPX il fondo del
## tavolo è il mobile sotto lo scarico: si mette `FONDO_SCARICO_MM` sotto `dimensioni.y`, così nel motore C++ la pallina
## che scende nello scarico supera il bordo e il gioco la dà per persa; col fondo a `dimensioni.y` il muro del mobile la
## fermerebbe prima dello scarico. Lo stesso valore va nel pack (`table.json` bottom) e nel nostro motore
## (`dati_motore.tavolo.bordi`): stesse misure del tavolo, stesso albero degli urti in VUPIICS.
const FONDO_SCARICO_MM := 100.0
static func bordi_tavolo_vpx(tavolo: Dictionary) -> Array:
	var dim = tavolo.get("dimensioni", null)
	if dim is Vector2:
		return [0.0, 0.0, float(dim.x) * VPU_PER_MM, (float(dim.y) + FONDO_SCARICO_MM) * VPU_PER_MM]
	if tavolo.has("campo"):
		return [0.0, 0.0, float(tavolo["campo"]) * VPU_PER_MM, (1240.0 + FONDO_SCARICO_MM) * VPU_PER_MM]
	return [0.0, 0.0, 952.0 * 1.0, 2162.0 + FONDO_SCARICO_MM * VPU_PER_MM]


## I dati che il motore VPX di TPS già usa per costruire il mondo da una cottura (`CaricaVPX` legge `editor2d.json`:
## «urti_tutti», «fisica», «tavolo», «elementi», «pallina»), qui costruiti dai pezzi disegnati nell'editor.
## Stesso formato e stessi nomi della cottura di VUPIICS (Export2D.cpp 6036-6250).
static func dati_motore(tavolo: Dictionary) -> Dictionary:
	var tp := tavola_fisica_vpx(tavolo)
	var urti := forme(tavolo)
	var fis: Dictionary = {}
	if ClassDB.class_exists("MotoreVPX"):
		fis = MotoreVPX.fisica_tavolo(dati_fisica_tavolo(tavolo))
	# E12 (20/12/2026, difetti 3, 8, 10): i campi del tavolo che CaricaVPX legge (editor2d.json -> fisica), come li
	# scrive Export2D.cpp 6137-6147: difficoltà, profilo fisico, dispersione predefinita, vetro, nudge, max loops.
	fis["difficolta"] = float(tp["difficulty"])
	fis["profilo_fisico"] = "10.9" if int(tp["physic_profile"]) == 1 else "10.8"
	if not fis.has("dispersione_dura_gradi"):
		fis["dispersione_dura_gradi"] = float(tp["default_scatter"])
	fis["piano_implicito"] = true
	fis["vetro"] = vetro_tavolo(tavolo, urti, tp)
	fis["nudge_time"] = float(tp["nudge_time"])
	fis["physics_max_loops"] = int(tp["physics_max_loops"])
	fis["override_physics_flipper"] = bool(tp["override_physics_flipper"])
	fis["palette"] = []
	for p in palette(tavolo):
		(fis["palette"] as Array).append(_fisica_paletta(p))
	fis["bumper"] = []
	for p in bumper(tavolo) + torrette(tavolo):
		(fis["bumper"] as Array).append(_fisica_bumper(p))
	fis["fionde"] = _fisica_fionde(tavolo, urti)
	fis["molle"] = []
	for p in lanciatore(tavolo):
		(fis["molle"] as Array).append(_fisica_molla(p))
	# C5-C6 (17/12/2026): come Export2D.cpp 6066 e 6069, anche i tavoli disegnati dichiarano le unità e GRAVITYCONST
	fis["unita"] = {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": VPU_PER_MM}
	fis["gravita_terra"] = GRAVITA_TERRA
	var bordi := bordi_tavolo_vpx(tavolo)
	return {
		"formato_editor": 3,
		"pallina": {"raggio": PALLINA_RAGGIO, "massa": PALLINA_MASSA},
		"fisica": fis,
		"tavolo": {"bordi": bordi},
		# E14 (20/12/2026): forme nell'ordine di costruzione di VUPIICS (pezzi in `parti_ordinate`, forme di ogni pezzo
		# in ordine di PhysicSetup) e pezzi mobili mescolati al loro posto: stesso albero degli urti del pack.
		"ordine_urti": "costruzione",
		"urti_tutti": urti,
		"elementi": elementi(tavolo),
		# E12 (Passo 6): tabella dei materiali fisici del tavolo (desc["materiali_vpx"]) nella forma di Export2D
		"materiali": materiali_dati(tavolo),
	}


## Le proprietà dei pezzi che il motore rilegge da `elementi` (`proprieta` coi nomi delle proprietà di script di
## VUPIICS, gli stessi che Export2D.cpp scrive in `elementi`). Per ora la molla (F4b-1); spinner, cancelli, buche e
## bersagli arrivano con F4b-2.
static func elementi(tavolo: Dictionary) -> Array:
	var out: Array = []
	for p in spinner(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "spinner", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Length": float(p["length"]), "Height": float(p["height"]), "Rotation": float(p["rotation"]),
			"AngleMin": float(p["angle_min"]), "AngleMax": float(p["angle_max"]),
			"Damping": float(p["damping"]), "Elasticity": float(p["elasticity"]),
			"ShowBracket": bool(p["show_bracket"]), "Visible": bool(p["visible"]), "Surface": ""}})
	for p in cancelli(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "cancello", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Length": float(p["length"]), "Height": float(p["height"]), "Rotation": float(p["rotation"]),
			# E12 (difetto 1): nel pezzo JSON gli angoli sono RADIANTI; per lo script (Gate.CloseAngle/OpenAngle) GRADI
			"CloseAngle": rad_to_deg(float(p["angle_min"])), "OpenAngle": rad_to_deg(float(p["angle_max"])),
			"Damping": float(p["damping"]), "GravityFactor": float(p["gravity_factor"]),
			"TwoWay": bool(p["two_way"]), "Collidable": bool(p["collidable"]),
			"DrawStyle": int(p["type"]), "Elasticity": float(p["elasticity"]),
			"Friction": float(p["friction"]), "Scatter": float(p["scatter"]),
			"ShowBracket": bool(p["show_bracket"]), "Visible": bool(p["visible"]), "Surface": ""}})
	var kickers_el: Array = buche(tavolo) + kickback(tavolo)
	for p in captive(tavolo):
		if str(p.get("$type", "")) == "kicker":
			kickers_el.append(p)
	for p in kickers_el:
		out.append({"nome": str(p["name"]), "tipo": "kicker", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Radius": float(p["radius"]), "Orientation": float(p["orientation"]),
			"HitHeight": float(p["hit_height"]), "HitAccuracy": float(p["hit_accuracy"]),
			"FallThrough": bool(p["fall_through"]), "Legacy": bool(p["legacy_mode"]),
			"Enabled": bool(p["enabled"]), "Scatter": float(p["scatter"]),
			"DrawStyle": int(p["type"]), "Surface": "", "Material": ""}})
	for p in bersagli(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "bersaglio", "proprieta": {
			"Name": str(p["name"]), "X": float(p["position"]["x"]), "Y": float(p["position"]["y"]),
			"Z": float(p["position"]["z"]),
			"ScaleX": float(p["size"]["x"]), "ScaleY": float(p["size"]["y"]), "ScaleZ": float(p["size"]["z"]),
			"Orientation": float(p["rot_z"]), "DrawStyle": int(p["target_type"]),
			"DropSpeed": float(p["drop_speed"]), "RaiseDelay": int(p["raise_delay"]),
			"IsDropped": bool(p["is_dropped"]), "Visible": bool(p["visible"]),
			"HasHitEvent": bool(p["hitEvent"]), "Threshold": float(p["threshold"]),
			"HitThreshold": float(p["threshold"]), "Collidable": bool(p["collidable"]),
			"LegacyMode": bool(p["legacy_mode"]), "OverwritePhysics": bool(p["overwrite_physics"]),
			"Elasticity": float(p["elasticity"]), "ElasticityFalloff": float(p["elasticity_falloff"]),
			"Friction": float(p["friction"]), "Scatter": float(p["scatter"]),
			"PhysicsMaterial": "", "Material": "", "Surface": ""}})
	for p in bumper(tavolo) + torrette(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "bumper", "proprieta": {
			"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
			"Radius": float(p["radius"]), "Force": float(p["force"]), "Threshold": float(p["threshold"]),
			"Scatter": float(p["scatter"]), "HeightScale": float(p["height_scale"]),
			"RingSpeed": float(p["ring_speed"]), "RingDropOffset": 0.0, "Orientation": float(p["orientation"]),
			"Collidable": bool(p["collidable"]), "HasHitEvent": bool(p["hit_event"]),
			"EnableSkirtAnimation": true, "Surface": ""}})
	for p in sensori(tavolo):
		out.append(_elemento_sensore(p))
	# E11b: territori (Trigger) e Trigger/collare della pallina prigioniera
	for p in territori(tavolo):
		out.append(_elemento_sensore(p))
	for p in captive(tavolo):
		match str(p.get("$type", "")):
			"trigger":
				out.append(_elemento_sensore(p))
			"surface":
				out.append(_elemento_superficie(p))
	# E9: i Trigger degli eventi di rampa sono sensori di VUPIICS come gli altri
	for e in trigger_rampe(tavolo):
		out.append(_elemento_sensore(e["pezzo"]))
	# E11d: i muri-deviatori e il Trigger d'incrocio degli innesti
	for p in innesti(tavolo):
		if str(p.get("$type", "")) == "surface":
			out.append(_elemento_superficie(p))
		else:
			out.append(_elemento_sensore(p))
	# E11a: i Trigger cerchio dei campi nativi (magnete, piatto rotante) e, se serve, il timer PulseTimer
	for p in campi(tavolo):
		out.append(_elemento_campo(p))
	for p in timer_pulse(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "timer", "proprieta": {
			"Name": str(p["name"]), "Enabled": bool(p["timer_enabled"]), "Interval": int(p["timer_interval"])}})
	for p in lanciatore(tavolo):
		out.append({
			"nome": str(p["name"]),
			"tipo": "molla",
			"proprieta": {
				"Name": str(p["name"]),
				"X": float(p["center"]["x"]),
				"Y": float(p["center"]["y"]),
				"Width": float(p["width"]),
				"Stroke": float(p["stroke"]),
				"Height": float(p["height"]),
				"ParkPosition": float(p["park_position"]),
				"FireSpeed": float(p["speed_fire"]),
				"PullSpeed": float(p["speed_pull"]),
				"MechStrength": float(p["mech_strength"]),
				"MomentumXfer": float(p["momentum_transfer"]),
				"ScatterVelocity": float(p["scatter_velocity"]),
				"AutoPlunger": bool(p["auto_plunger"]),
				"MechPlunger": bool(p["mech_plunger"]),
				"ZAdjust": float(p["z_adjust"]),
				"Type": int(p["type"]),
				"Visible": bool(p["visible"]),
				"Surface": str(p["surface"]),
			},
		})
	# F4c: le rampe con i nomi delle proprietà di script di VUPIICS (`PROPS_Ramp`, renderer/Export2DProps.inc riga 17)
	for p in rampe(tavolo):
		out.append({"nome": str(p["name"]), "tipo": "rampa", "proprieta": {
			"Name": str(p["name"]), "HeightBottom": float(p["height_bottom"]), "HeightTop": float(p["height_top"]),
			"WidthBottom": float(p["width_bottom"]), "WidthTop": float(p["width_top"]),
			"LeftWallHeight": float(p["left_wall_height"]), "RightWallHeight": float(p["right_wall_height"]),
			"VisibleLeftWallHeight": float(p["left_wall_height_visible"]),
			"VisibleRightWallHeight": float(p["right_wall_height_visible"]),
			"Type": int(p["type"]), "Collidable": bool(p["collidable"]),
			"Elasticity": float(p["elasticity"]), "Friction": float(p["friction"]),
			"Scatter": float(p["scatter"]), "Threshold": float(p["threshold"]),
			"HasHitEvent": bool(p["hitEvent"]), "Material": str(p["material"]),
			"PhysicsMaterial": str(p["physics_material"]), "OverwritePhysics": bool(p["overwrite_physics"]),
			"WireDiameter": float(p["radius"]), "WireDistanceX": float(p["wire_distance_x"]),
			"WireDistanceY": float(p["wire_distance_y"]), "Image": str(p["image"]),
			"ImageAlignment": int(p["alignment"]), "DepthBias": float(p["depth_bias"]),
			"ReflectionEnabled": bool(p["reflection_enabled"]),
			"TimerEnabled": bool(p["timer_enabled"]), "TimerInterval": int(p["timer_interval"]),
			"Visible": bool(p["visible"])}})
	return out


## E11a (19/12/2026): LA SCENA CHE VEDE LO SCRIPT DI UN TAVOLO DISEGNATO. Come per un tavolo importato, VUPIICS
## registra il tavolo (parte 1, nome «Table1» come un tavolo nuovo), poi i pezzi nell'ordine di table.json["parts"]
## con la loro classe ($type), e i valori delle proprietà vengono da «elementi» (come editor2d.json della cottura).
## Qui i pezzi sono quelli tradotti: muri, rampe, nastri, palette, bumper, elastici, fionde, molla, buche/kickback,
## spinner, cancelli/porte, bersagli, sensori, Trigger delle rampe e Trigger dei campi nativi.
static func scena_script(tavolo: Dictionary) -> Dictionary:
	var pezzi: Array = []
	var visti := {}
	var gruppi: Array = [muri(tavolo), rampe(tavolo), nastri(tavolo), palette(tavolo), bumper(tavolo),
		elastici(tavolo), fionde(tavolo), lanciatore(tavolo), buche(tavolo), kickback(tavolo), spinner(tavolo),
		cancelli(tavolo), porte_surface(tavolo), bersagli(tavolo), sensori(tavolo), campi(tavolo), timer_pulse(tavolo),
		captive(tavolo), innesti(tavolo)]
	for g in gruppi:
		for p in g:
			if not p is Dictionary:
				continue
			var n := str(p.get("name", ""))
			if n == "" or visti.has(n.to_lower()):
				continue
			visti[n.to_lower()] = true
			pezzi.append({"nome": n, "tipo": str(p.get("$type", ""))})
	for e in trigger_rampe(tavolo):
		var tp: Dictionary = e.get("pezzo", {})
		var n2 := str(tp.get("name", ""))
		if n2 == "" or visti.has(n2.to_lower()):
			continue
		visti[n2.to_lower()] = true
		pezzi.append({"nome": n2, "tipo": str(tp.get("$type", ""))})
	return {"nome": "Table1", "pezzi": pezzi, "elementi": elementi(tavolo)}


# ================================================================================================================
# F4b-2 (19/12/2026): buche e kickback (kicker), spinner, cancelli / porte / muri a senso unico (gate), bersagli
# (hittarget), sensori (trigger).

## Le buche del tavolo → pezzi «kicker» di VUPIICS (il cilindro che prende la pallina).
static func buche(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("buche", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if e is Dictionary:
			out.append(_pezzo_kicker(tavolo, e, i, "buca"))
	return out


## I kickback del tavolo (recupero nella corsia esterna) → pezzi «kicker» con la bocca verso l'alto: in VPX il
## kickback non è un tipo di pezzo, è un kicker che lo script calcia (`Kick 0, forza`).
static func kickback(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("kickback", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if e is Dictionary:
			out.append(_pezzo_kicker(tavolo, e, i, "kickback"))
	return out


## Gli spinner del tavolo → pezzi «spinner» di VUPIICS.
static func spinner(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("spinner", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "spinner%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		# E12 (Passo 5): campi dello Spinner di VUPIICS (Settings_properties.inl 1279-1293), letti dal pezzo.
		out.append({
			"$type": "spinner",
			"name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			# larghezza ← Length: importa_vpx.gd 702 `"larghezza": clampf(length * MM, 20, 70)`
			"length": float(e.get("larghezza", 38.0)) * VPU_PER_MM,
			"height": float(e.get("height", P.SPINNER_HEIGHT)),
			# angolo ← Rotation: importa_vpx.gd 702 `"angolo": deg_to_rad(rotation)`
			"rotation": rad_to_deg(float(e.get("angolo", 0.0))),
			# AngleMin/AngleMax in GRADI nel pezzo di VUPIICS (HitSpinner fa ANGTORAD): 0 = 0 = spinner libero
			"angle_min": float(e.get("angle_min", P.SPINNER_ANGLE_MIN)),
			"angle_max": float(e.get("angle_max", P.SPINNER_ANGLE_MAX)),
			"damping": float(e.get("damping", P.SPINNER_ANTI_FRICTION)),
			"elasticity": float(e.get("elasticity", P.SPINNER_ELASTICITY)),
			"show_bracket": bool(e.get("show_bracket", P.SPINNER_SHOW_BRACKET)),
			"visible": bool(e.get("visible", P.SPINNER_VISIBLE)),
			"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM),
			"livello": int(e.get("livello", 0)),
		})
	return out


static func cancelli(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("cancelli", [])
	if elenco is Array:
		for i in elenco.size():
			var e = elenco[i]
			if not e is Dictionary:
				continue
			var nome := str(e.get("id", ""))
			if nome == "":
				nome = "cancello%d" % i
			out.append(_pezzo_gate(nome, _v2(e.get("pos", Vector2.ZERO)),
				float(e.get("larghezza", 46.0)) * VPU_PER_MM, rad_to_deg(float(e.get("angolo", 0.0))),
				false, int(e.get("livello", 0)), e, _livello_vpu(tavolo, int(e.get("livello", 0)))))
	# muri `senso_unico`: un gate per ogni tratto (in VUPIICS il senso unico si fa col gate, non col muro)
	for m in tavolo.get("muri", []):
		if not m is Dictionary or not bool(m.get("senso_unico", false)) or bool(m.get("passa_pallina", false)):
			continue
		var geo := _geometria(m)
		var punti: Array = geo["punti"]
		var chiuso: bool = geo["chiuso"]
		var quanti := punti.size() if chiuso else punti.size() - 1
		var base := str(m.get("id", "muro"))
		for k in quanti:
			var a: Vector2 = punti[k]
			var b: Vector2 = punti[(k + 1) % punti.size()]
			if a.distance_to(b) < EPS_PUNTI:
				continue
			# F12: il senso unico dell'editor (SegmentShape2D.one_way_collision) blocca la pallina che scende (+y) e
			# lascia salire quella che va su (−y), qualunque sia l'ordine dei punti del muro. Il Gate di VUPIICS blocca
			# il verso che va contro la sua normale: con il segmento orientato con x crescente (b.x > a.x) la normale
			# ha y < 0 e il `blockseg` (parts/gate.cpp 268-278) ferma proprio chi scende. Per un segmento verticale
			# (x uguale) non c'è verso «in giù»: si sceglie quello con y crescente (scelta documentata nel rapporto).
			if b.x < a.x - 1e-9 or (absf(b.x - a.x) <= 1e-9 and b.y < a.y):
				var tmp := a
				a = b
				b = tmp
			out.append(_pezzo_gate("%s#%d" % [base, k], (a + b) * 0.5, a.distance_to(b) * VPU_PER_MM,
				rad_to_deg((b - a).angle()), false, int(m.get("livello", 0)), m, _livello_vpu(tavolo, int(m.get("livello", 0)))))
	# F14 (19/12/2026): le porte a BARRA non sono Gate. Nell'editor la barra è un muro a segmenti (`_crea_porta`,
	# tavolo_fisico.gd 1286-1302) che, aperto, si spegne del tutto (`apri_porta`, disabled = aperta): la rotazione sulla
	# cerniera è solo disegno (grafica/vista_2d.gd `_barra_mobile`). Un Gate di VUPIICS invece è un filo che oscilla e
	# NON ferma la pallina (HitGate::Collide, physics/collideex.cpp 619-666): qui diventa una Surface come le porte
	# «porta» (`porte_surface`), col `collidable` acceso quando è chiusa e spento quando è aperta.
	# F4c: cancelletto della corsia di lancio (`tavolo["cancello"]`: i due capi del varco fra l'arco interno e quello
	# esterno del canale curvo, tavoli/base/forma_tavolo.gd riga 114). Nel motore dell'editor è un segmento che la
	# pallina in corsia attraversa e che poi resta solido (tavolo_fisico.gd 2035-2041: non si rientra nel canale):
	# in VUPIICS è un gate a senso unico. L'ordine dei punti è quello di forma_tavolo (capo interno → capo esterno):
	# con il verso dei gate di VUPIICS (F4b: segmento da a a b, passa la pallina che va verso (b−a) ruotato di −90°)
	# lascia uscire la pallina dal canale (in alto a sinistra) e ferma quella che vorrebbe rientrarci.
	var cc = tavolo.get("cancello", null)
	if cc is Array and (cc as Array).size() >= 2:
		var ca := _v2(cc[0])
		var cb := _v2(cc[1])
		if ca.distance_to(cb) > EPS_PUNTI:
			out.append(_pezzo_gate(CANCELLO_CORSIA, (ca + cb) * 0.5, ca.distance_to(cb) * VPU_PER_MM,
				rad_to_deg((cb - ca).angle()), false, 0))
	return out


## Le porte dell'editor (stile «porta» e stile «barra»: spariscono quando sono aperte) → pezzi «surface» di VUPIICS
## con `collidable` = not `aperta` (in VPX lo script fa `Wall.Collidable = 0/1`).
## F14: anche la barra mobile è un muro che sparisce da aperto (vedi `cancelli`): la sua `angolo_apertura`/`cerniera`
## sono solo il disegno della rotazione, che in gioco lo fa già `vista_2d` da `porte_aperte`.
static func porte_surface(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("porte", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var punti: Array = []
		for q in e.get("punti", []):
			punti.append(_v2(q))
		if punti.size() < 2:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "porta%d" % i
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var ht := hb + P.MURO_HEIGHT_TOP
		var lamina := clampf(float(e.get("lamina", LAMINA_PREDEFINITA)), LAMINA_MIN, LAMINA_MAX)
		var seg: Array = []
		seg.resize(punti.size())
		seg.fill(false)
		var pol := _banda_metallo(punti, seg, lamina)
		if (pol["punti"] as Array).size() < 3:
			continue
		var pez := _pezzo_surface(nome, pol, hb, ht, P.MURO_SLINGSHOT_FORCE, not bool(e.get("aperta", false)))
		pez["livello"] = int(e.get("livello", 0))
		out.append(pez)
	return out


## I bersagli del tavolo (fissi, abbattibili e le BANCHE dei bersagli mobili) → pezzi «hittarget» di VUPIICS.
static func bersagli(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("bersagli", [])
	if elenco is Array:
		for i in elenco.size():
			var e = elenco[i]
			if not e is Dictionary:
				continue
			out.append(_pezzo_bersaglio(tavolo, e, i))
	out.append_array(bersagli_mobili(tavolo))
	return out


## E11b fase 3: i bersagli MOBILI del tavolo (`tavolo["bersagli_mobili"]`, pezzo storico dell'editor) → N HitTarget fissi
## `<id>@k` (tipo 4, con hitEvent) lungo da→a, uno solo in piedi alla volta (IsDropped): al passo 0 quello a `da` (la
## formula dell'editor a t = 0 dà fase 0), gli altri giù. Vedi la regola di N in testa al file (BERSAGLIO_MOBILE_*).
## `bersaglio_mobile` = id della voce dell'editor, per rimappare l'evento `<id>@k` → `<id>` in TavoloVPX.
static func bersagli_mobili(tavolo: Dictionary) -> Array:
	var out: Array = []
	for voce in bersagli_mobili_voci(tavolo):
		var info: Dictionary = voce["info"]
		var nomi: Array = voce["nomi"]
		var posizioni: Array = voce["posizioni"]
		for k in nomi.size():
			var e := {"id": str(nomi[k]), "pos": posizioni[k], "dim": _v2(info.get("dim", Vector2(24, 8))),
				"angolo": float(info.get("angolo", 0.0)), "livello": int(info.get("livello", 0)),
				"invisibile": bool(info.get("invisibile", false))}
			if info.has("rimbalzo"):
				e["rimbalzo"] = info["rimbalzo"]
			var pz := _pezzo_bersaglio(tavolo, e, k)
			pz["is_dropped"] = k != 0
			pz["hitEvent"] = true
			pz["bersaglio_mobile"] = str(voce["id"])
			out.append(pz)
	return out


## E11b fase 3: le voci dei bersagli mobili con la banca calcolata. Una per voce di `tavolo["bersagli_mobili"]`:
## {"id", "info", "n", "nomi": ["<id>@0", …], "posizioni": [Vector2 mm, …], "lunghezza_mm", "passo_mm", "passo_max_mm"}.
## Stessa regola di N per tutti i tavoli (BERSAGLIO_MOBILE_* in testa al file); nessuna modifica al dizionario del tavolo.
static func bersagli_mobili_voci(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("bersagli_mobili", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var info = elenco[i]
		if not info is Dictionary:
			continue
		var id := str(info.get("id", ""))
		if id == "":
			id = "bersaglio_mobile%d" % i
		var da := _v2(info.get("da", Vector2.ZERO))
		var a := _v2(info.get("a", da))
		var dim := _v2(info.get("dim", Vector2(24, 8)))
		# passo massimo: metà della larghezza della faccia (dim.x, la stessa che diventa ScaleX del HitTarget) e 7 mm
		var passo_max := BERSAGLIO_MOBILE_PASSO_MAX
		if dim.x > 0.0:
			passo_max = minf(passo_max, dim.x * 0.5)
		passo_max = maxf(passo_max, BERSAGLIO_MOBILE_PASSO_MIN)
		var lung := da.distance_to(a)
		var n := clampi(int(ceil(lung / passo_max)) + 1, BERSAGLIO_MOBILE_N_MIN, BERSAGLIO_MOBILE_N_MAX)
		var posizioni: Array = []
		var nomi: Array = []
		for k in n:
			var f := float(k) / float(n - 1) if n > 1 else 0.0
			posizioni.append(da.lerp(a, f))
			nomi.append("%s@%d" % [id, k])
		out.append({"id": id, "info": info, "n": n, "nomi": nomi, "posizioni": posizioni,
			"lunghezza_mm": lung, "passo_mm": lung / maxf(float(n - 1), 1.0), "passo_max_mm": passo_max})
	return out


## I sensori del tavolo (rettangolo `pos` + `dim`) → pezzi «trigger» di VUPIICS a filo (TriggerWireA) col rettangolo
## come curva di 4 punti: in VPX il trigger è un poligono, e i 4 segmenti + il poligono sono le sue forme d'urto.
static func sensori(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("sensori", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "sensore%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var dim := _v2(e.get("dim", Vector2(36, 8)))
		var hx := absf(dim.x) * 0.5
		var hy := absf(dim.y) * 0.5
		# E12 (Passo 5): campi del Trigger di VUPIICS (Settings_properties.inl 1375-1390). La forma predefinita è
		# TriggerWireA (1): un poligono coi 4 punti del rettangolo; con TriggerStar (2) o TriggerButton (4) il trigger
		# e' un cerchio di raggio `radius` (VPU), come Trigger::PhysicSetup (parts/trigger.cpp 149-166).
		var forma := int(e.get("shape", P.SENSORE_TIPO))
		var raggio := float(e.get("radius", P.SENSORE_RADIUS))
		var punti: Array = [Vector2(pos.x - hx, pos.y - hy), Vector2(pos.x + hx, pos.y - hy),
			Vector2(pos.x + hx, pos.y + hy), Vector2(pos.x - hx, pos.y + hy)]
		var canon := _canonico(punti, [false, false, false, false])
		var drag: Array = []
		for q in canon["punti"]:
			drag.append({"center": {"x": (q as Vector2).x * VPU_PER_MM, "y": (q as Vector2).y * VPU_PER_MM},
				"position_z": 0.0, "smooth": false, "slingshot": false})
		out.append({
			"$type": "trigger",
			"name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			"radius": raggio if (forma == P.SENSORE_TIPO_TRIGGER_STAR or forma == P.SENSORE_TIPO_TRIGGER_BUTTON) else 0.0,
			"hit_height": float(e.get("hit_height", P.SENSORE_HIT_HEIGHT)),
			"rotation": float(e.get("rotation", P.SENSORE_ROTATION)),
			"shape": forma,
			"dragpoints": drag,
			"enabled": bool(e.get("enabled", P.SENSORE_ENABLED)),
			"visible": not bool(e.get("invisibile", false)),
			"wire_thickness": float(e.get("wire_thickness", P.SENSORE_WIRE_THICKNESS)),
			"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM + float(e.get("quota", 0.0)) * VPU_PER_MM),
			"livello": int(e.get("livello", 0)),
			"quota": float(e.get("quota", 0.0)),
			"anim_speed": float(e.get("anim_speed", P.SENSORE_ANIM_SPEED)),
		})
	return out


## E11a (19/12/2026): i CAMPI dell'editor con equivalente nativo («attira» = cvpmMagnet, «gira» = cvpmTurntable) →
## un pezzo Trigger CERCHIO di VUPIICS, come lo mette un autore VPX sotto il magnete (TriggerShape 4 = TriggerButton,
## Radius, HitHeight 50, invisible, timer spento). Nome sempre `tps_campo_<n>`: identificatore VBScript sicuro e
## riservato (serve uguale come parte d'urto, come oggetto dello script e in `elementi`). Il dizionario porta anche
## `campo` = id del campo nell'editor (per il testo dello script: motore_vpx/script_campi.gd).
static func campi(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("campi", [])
	if not elenco is Array:
		return out
	var n := 0
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		if not CAMPO_TIPI_NATIVI.has(str(e.get("tipo", ""))):
			continue
		n += 1
		var nome := "%s%d" % [CAMPO_TRIGGER_PREFISSO, n]
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var raggio_mm := float(e.get("raggio", CAMPO_RAGGIO_PREDEFINITO))
		if raggio_mm <= 0.0:
			continue
		out.append({
			"$type": "trigger",
			"name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			"radius": raggio_mm * VPU_PER_MM,
			"hit_height": float(e.get("hit_height", CAMPO_TRIGGER_ALTEZZA)),
			"rotation": 0.0,
			"shape": CAMPO_TRIGGER_FORMA,
			"dragpoints": [],
			"enabled": true,
			"visible": false,
			"wire_thickness": 0.0,
			"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM + float(e.get("quota", 0.0)) * VPU_PER_MM),
			"timer_enabled": false,
			"timer_interval": CAMPO_TRIGGER_INTERVALLO,
			"livello": int(e.get("livello", 0)),
			"quota": float(e.get("quota", 0.0)),
			"campo": str(e.get("id", "")),
		})
	return out


# ================================================================================================================
# E11b (19/12/2026): PEZZI ESCLUSIVI DI TPS come pezzi nativi di VUPIICS (territori, torrette, lame, pallina
# prigioniera). Nessun nome di tavolo qui dentro: vale per qualunque tavolo disegnato.

## I TERRITORI (solo regole, nessuna collisione) -> Trigger di VUPIICS col poligono ellittico a 24 punti come l'Area2D
## dell'editor (tavolo_fisico.gd:1087-1094). Solo i territori con `pallina_sopra` (tavolo_fisico.gd:203-205). Il nome
## e' l'id del territorio, cosi' `_id_di` di TavoloVPX lo mappa da solo alla categoria «territori».
static func territori(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("territori", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary or not bool(e.get("pallina_sopra", false)):
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "territorio%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var dim := _v2(e.get("dim", Vector2(90, 70)))
		var ang := float(e.get("angolo", 0.0))
		var hx := absf(dim.x) * 0.5
		var hy := absf(dim.y) * 0.5
		var punti: Array = []
		for k in 24:
			var a := TAU * float(k) / 24.0
			punti.append(pos + Vector2(cos(a) * hx, sin(a) * hy).rotated(ang))
		var flag: Array = []
		flag.resize(punti.size())
		flag.fill(false)
		var canon := _canonico(punti, flag)
		var drag: Array = []
		for q in canon["punti"]:
			drag.append({"center": {"x": (q as Vector2).x * VPU_PER_MM, "y": (q as Vector2).y * VPU_PER_MM},
				"position_z": 0.0, "smooth": false, "slingshot": false})
		out.append({
			"$type": "trigger", "name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			"radius": 0.0, "hit_height": P.SENSORE_HIT_HEIGHT, "rotation": P.SENSORE_ROTATION, "shape": P.SENSORE_TIPO,
			"dragpoints": drag, "enabled": true, "visible": false, "wire_thickness": 0.0,
			"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM + float(e.get("quota", 0.0)) * VPU_PER_MM),
			"livello": int(e.get("livello", 0)), "quota": float(e.get("quota", 0.0)),
		})
	return out


## Le TORRETTE -> Bumper di VUPIICS (solo fisica: piede tondo che respinge dal centro + evento «colpito»,
## BumperHitCircle::Collide physics/collideex.cpp:28-52). Stessi campi/forza dei bumper dell'editor (_forza_bumper:
## `forza` in mm/s -> VPU/VPT, tavolo_fisico.gd:1078-1081); `forza` assente = 420 mm/s come l'editor.
static func torrette(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("torrette", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "torretta%d" % i
		var pos := _v2(e.get("pos", Vector2.ZERO))
		var r := maxf(float(e.get("raggio", 13.0)), 1.0) * VPU_PER_MM
		var e2: Dictionary = e.duplicate()
		if not e2.has("forza"):
			e2["forza"] = 420.0
		out.append({
			"$type": "bumper", "name": nome,
			"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
			"radius": r, "force": _forza_bumper(tavolo, e2),
			"threshold": P.BUMPER_THRESHOLD, "scatter": P.BUMPER_SCATTER,
			"height_scale": P.BUMPER_HEIGHT_SCALE, "ring_speed": P.BUMPER_RING_SPEED, "orientation": P.BUMPER_ORIENTATION,
			"collidable": P.BUMPER_COLLIDABLE, "hit_event": P.BUMPER_HIT_EVENT,
			"cap_visible": false, "base_visible": false, "ring_visible": false, "skirt_visible": false,
			"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM), "livello": int(e.get("livello", 0)),
		})
	return out


## Le LAME (deviatore sul piano) -> due Surface di VUPIICS, una per posizione (`<id>@a` e `<id>@b`): la lamina di
## metallo di 2 mm dal perno (stessa banda con punte tonde di _banda_metallo), con HasHitEvent; TPS accende/spegne
## il `Collidable` di quella giusta (come lo script di un tavolo VPX: `Muro.Collidable = 0/1`).
static func lame(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("lame", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary:
			continue
		var nome := str(e.get("id", ""))
		if nome == "":
			nome = "lama%d" % i
		var perno := _v2(e.get("perno", Vector2.ZERO))
		var lung := maxf(float(e.get("lunghezza", 55.0)), 1.0)
		var hb := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var ht := hb + P.MURO_HEIGHT_TOP
		var in_b := str(e.get("posizione", "a")) == "b"
		for lato in ["a", "b"]:
			var ang := float(e.get("angolo_b" if lato == "b" else "angolo_a", 0.0))
			var linea: Array = [perno, perno + Vector2(lung, 0.0).rotated(ang)]
			var seg: Array = []
			seg.resize(linea.size() - 1)
			seg.fill(false)
			var pol := _banda_metallo(linea, seg, LAMINA_LAME)
			var pez := _pezzo_surface("%s@%s" % [nome, lato], pol, hb, ht, P.MURO_SLINGSHOT_FORCE, (lato == "b") == in_b)
			pez["hitEvent"] = true
			pez["livello"] = int(e.get("livello", 0))
			pez["lama"] = nome
			pez["lato"] = lato
			out.append(pez)
	return out


## E11d: gli INNESTI del tavolo → pezzi di VUPIICS: per ogni voce di `tavolo["innesti"]` due Surface-deviatore
## (`tps_inn_<n>_a2b` per l'arrivo da A verso B, `tps_inn_<n>_b2a` per l'arrivo da B verso A) e un Trigger cerchio
## d'incrocio (`tps_inn_<n>_trig`). Le Surface nascono con Collidable falso: le accende TPS solo quando serve (come le
## lame di E11b). `innesti_info` dà a TavoloVPX la geometria (punto X, direzioni, mezze larghezze, zona d'incrocio).
static func innesti(tavolo: Dictionary) -> Array:
	var out: Array = []
	for voce in _innesti_costruiti(tavolo):
		out.append_array(voce["pezzi"])
	return out


## E11d: la geometria di ogni innesto tradotto (stesso ordine di `innesti()`): voci di `_innesti_costruiti`.
static func innesti_info(tavolo: Dictionary) -> Array:
	var out: Array = []
	for voce in _innesti_costruiti(tavolo):
		out.append(voce["info"])
	return out


static func _innesti_costruiti(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("innesti", [])
	if not elenco is Array or (elenco as Array).is_empty():
		return out
	var rampe := {}
	for e in _elenco_rampe(tavolo):
		var rid := str((e["r"] as Dictionary).get("id", ""))
		if rid == "":
			rid = str(e["nome"])
		rampe[rid] = e
	for i in elenco.size():
		var inn = elenco[i]
		if not inn is Dictionary:
			continue
		var ida := str(inn.get("a", ""))
		var idb := str(inn.get("b", ""))
		if not rampe.has(ida) or not rampe.has(idb):
			continue
		var id := str(inn.get("id", ""))
		if id == "":
			id = "%s|%s#%d" % [ida, idb, i]
		var ea: Dictionary = rampe[ida]
		var eb: Dictionary = rampe[idb]
		var ma: Array = _punti_rampa_mm(ea["r"])
		var mb: Array = _punti_rampa_mm(eb["r"])
		if ma.size() < 2 or mb.size() < 2:
			continue
		var ba := Binario.new(str(ea["nome"]), ma)
		var bb := Binario.new(str(eb["nome"]), mb)
		if ba.lunghezza <= 0.001 or bb.lunghezza <= 0.001:
			continue
		var sa := clampf(float(inn.get("sa", 0.0)), 0.0, ba.lunghezza)
		var sb := clampf(float(inn.get("sb", 0.0)), 0.0, bb.lunghezza)
		var pa := ba.posizione(sa)
		var pb := bb.posizione(sb)
		var ta := ba.direzione(clampf(sa, 0.0, maxf(ba.lunghezza - 0.001, 0.0)))
		var tb := bb.direzione(clampf(sb, 0.0, maxf(bb.lunghezza - 0.001, 0.0)))
		if ta.length() < 0.5 or tb.length() < 0.5:
			continue
		ta = ta.normalized()
		tb = tb.normalized()
		var la: Array = _larghezze_rampa_mm(ea["r"])
		var lb: Array = _larghezze_rampa_mm(eb["r"])
		var mezza_a := lerpf(float(la[0]), float(la[1]), sa / ba.lunghezza) * 0.5
		var mezza_b := lerpf(float(lb[0]), float(lb[1]), sb / bb.lunghezza) * 0.5
		var za := ba.altezza(sa)
		var zb := bb.altezza(sb)
		var x := (pa + pb) * 0.5
		var zlow := minf(za, zb) * VPU_PER_MM
		var zhigh := maxf(za, zb) * VPU_PER_MM + maxf(P.RAMPA_LEFT_WALL_HEIGHT, P.RAMPA_RIGHT_WALL_HEIGHT)
		var devia := str(inn.get("devia", "alterna"))
		if not devia in ["alterna", "sempre", "mai", "comandato"]:
			devia = "alterna"
		var nome_a2b := "%s%d_a2b" % [INNESTO_PREFISSO, i]
		var nome_b2a := "%s%d_b2a" % [INNESTO_PREFISSO, i]
		var nome_trig := "%s%d_trig" % [INNESTO_PREFISSO, i]
		var wa := _pezzo_muro_innesto(nome_a2b, x, ta, tb, mezza_a, zlow, zhigh)
		var wb2 := _pezzo_muro_innesto(nome_b2a, x, tb, ta, mezza_b, zlow, zhigh)
		if wa.is_empty() or wb2.is_empty():
			continue
		var muro_a: Dictionary = wa["pezzo"]
		var muro_b: Dictionary = wb2["pezzo"]
		muro_a["innesto"] = id
		muro_a["senso"] = "a2b"
		muro_b["innesto"] = id
		muro_b["senso"] = "b2a"
		var raggio_trig := maxf(mezza_a, mezza_b) + INNESTO_TRIGGER_EXTRA
		var trig := _pezzo_trigger_innesto(nome_trig, x, raggio_trig, minf(za, zb), id)
		var meta_a := float(wa["meta"])
		var meta_b := float(wb2["meta"])
		# «zona d'incrocio»: il punto più lontano toccabile dai due muri (compresa la pallina) + margine
		var raggio_zona := maxf(sqrt(PALLINA_RAGGIO_MM * PALLINA_RAGGIO_MM + meta_a * meta_a),
			sqrt(PALLINA_RAGGIO_MM * PALLINA_RAGGIO_MM + meta_b * meta_b)) + PALLINA_RAGGIO_MM + INNESTO_ZONA_MARGINE
		var info := {"id": id, "a": ida, "b": idb, "sa": sa, "sb": sb, "devia": devia,
			"x": x, "ta": ta, "tb": tb, "mezzo_a": mezza_a, "mezzo_b": mezza_b,
			"za_mm": za, "zb_mm": zb, "zlow_mm": minf(za, zb), "zhigh_mm": maxf(za, zb),
			"muro_a2b": nome_a2b, "muro_b2a": nome_b2a, "trigger": nome_trig,
			"meta_a2b": meta_a, "meta_b2a": meta_b, "raggio_zona": raggio_zona,
			"raggio_trigger": raggio_trig}
		out.append({"info": info, "pezzi": [muro_a, muro_b, trig]})
	return out


## E11d: il muro-deviatore di un senso d'arrivo (Surface sottile). Riflette il CENTRO della pallina sulla bisettrice
## di t_in e t_out passante per x: la faccia verso la pallina sta a r dalla bisettrice, dal lato opposto a chi arriva
## (n con (-t_in)·n > 0). La faccia copre tutto il corridoio d'arrivo (mezza larghezza / sin(angolo tra muro e
## arrivo)) più un margine. Ritorna {"pezzo": pezzo Surface, "meta": mezza lunghezza della faccia} o {} se le due
## direzioni sono quasi parallele (nessuno specchio sensato: l'innesto non si traduce).
static func _pezzo_muro_innesto(nome: String, x: Vector2, t_in: Vector2, t_out: Vector2,
		mezza_in: float, zlow_vpu: float, zhigh_vpu: float) -> Dictionary:
	var a := t_in.normalized()
	var b := t_out.normalized()
	if a == Vector2.ZERO or b == Vector2.ZERO:
		return {}
	var somma := a + b
	var w: Vector2
	var seno := 1.0
	if somma.length() < 0.05:
		w = a.orthogonal().normalized()
	else:
		w = somma.normalized()
		seno = absf(a.cross(w))
	if seno < 0.05:
		return {}
	var n := w.orthogonal().normalized()
	if (-a).dot(n) <= 0.0:
		n = -n
	var meta := mezza_in / seno + INNESTO_MURO_MARGINE
	var centro_faccia := x - n * PALLINA_RAGGIO_MM
	var spess := INNESTO_MURO_SPESSORE
	var pol := {"punti": [centro_faccia - w * meta, centro_faccia + w * meta,
		centro_faccia + w * meta - n * spess, centro_faccia - w * meta - n * spess],
		"fionda": [false, false, false, false]}
	var pez := _pezzo_surface(nome, pol, zlow_vpu, zhigh_vpu, 0.0, false)
	pez["elasticity"] = INNESTO_ELASTICITA
	pez["friction"] = INNESTO_ATTRITO
	pez["scatter"] = 0.0
	return {"pezzo": pez, "meta": meta}


## E11d: il Trigger d'incrocio di un innesto: cerchio attorno al punto X che copre le due rampe (raggio = mezza
## larghezza massima + margine), dalla quota del pavimento in su (come i Trigger dei campi, forma 4 = TriggerButton).
static func _pezzo_trigger_innesto(nome: String, x: Vector2, raggio_mm: float, quota_mm: float, id: String) -> Dictionary:
	return {
		"$type": "trigger", "name": nome,
		"center": {"x": x.x * VPU_PER_MM, "y": x.y * VPU_PER_MM},
		"radius": raggio_mm * VPU_PER_MM, "hit_height": P.SENSORE_HIT_HEIGHT, "rotation": 0.0,
		"shape": CAMPO_TRIGGER_FORMA, "dragpoints": [], "enabled": true, "visible": false,
		"wire_thickness": 0.0, "surface": _superficie_z(quota_mm * VPU_PER_MM), "timer_enabled": false,
		"timer_interval": CAMPO_TRIGGER_INTERVALLO, "livello": 0, "quota": quota_mm, "innesto": id,
	}


## Un Trigger cerchio (TriggerShape 4 = TriggerButton) di un pezzo esclusivo: centro in mm, raggio in mm.
static func _trigger_cerchio(nome: String, centro: Vector2, raggio_mm: float, liv: int, zl_vpu: float,
		pezzo_id: String, parte: String) -> Dictionary:
	return {
		"$type": "trigger", "name": nome,
		"center": {"x": centro.x * VPU_PER_MM, "y": centro.y * VPU_PER_MM},
		"radius": raggio_mm * VPU_PER_MM, "hit_height": P.SENSORE_HIT_HEIGHT, "rotation": 0.0,
		"shape": CAMPO_TRIGGER_FORMA, "dragpoints": [], "enabled": true, "visible": false,
		"wire_thickness": 0.0, "surface": _superficie_z(zl_vpu), "timer_enabled": false,
		"timer_interval": CAMPO_TRIGGER_INTERVALLO,
		"livello": liv, "quota": 0.0, "captive": pezzo_id, "parte_captive": parte,
	}


## Un nome riservato ed eseguibile in VBScript per una parte della pallina prigioniera n (1, 2, ...):
## tps_prig_<n>_casa | _muro | _trig | _bers (come tps_campo_<n> di E11a).
static func nome_captive(indice: int, parte: String) -> String:
	return "tps_prig_%d_%s" % [indice + 1, parte]


## un collare di metallo con HasHitEvent attorno a casa (mWall: la pallina di gioco lo colpisce al posto della
## prigioniera), un Trigger attorno a casa (mTrig: TrigHit) e un Trigger al `bersaglio` (l'evento «captive»).
## Un solo kicker: con NailedBalls=0 cvpmCaptiveBall.Start crea la pallina sul kicker, BallHit la calcia nella
## direzione `angolo` (mBallDir) e BallReturn (sul ritorno al kicker) la riarma.
static func captive(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("captive", [])
	if not elenco is Array:
		return out
	var r_pallina := float(tavolo.get("raggio_pallina", PALLINA_RAGGIO * MM))
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary or not e.has("casa"):
			continue
		var id := str(e.get("id", ""))
		if id == "":
			id = "captive%d" % i
		var casa := _v2(e.get("casa", Vector2.ZERO))
		var ang := float(e.get("angolo", 0.0))
		var dir := Vector2(sin(ang), -cos(ang))
		var lat := dir.orthogonal()
		var corsa := maxf(float(e.get("corsa", 90.0)), 10.0)
		var bersaglio: Vector2 = _v2(e["bersaglio"]) if e.has("bersaglio") else casa + dir * corsa
		var liv := int(e.get("livello", 0))
		var zl := _quota_livello_mm(tavolo, e) * VPU_PER_MM
		var rb := r_pallina * VPU_PER_MM
		out.append({
			"$type": "kicker", "name": nome_captive(i, "casa"),
			"center": {"x": casa.x * VPU_PER_MM, "y": casa.y * VPU_PER_MM},
			"radius": rb, "radius_urto": rb * BUCA_RIDUZIONE_LEGACY,
			"orientation": rad_to_deg(atan2(dir.x, -dir.y)) if dir != Vector2.ZERO else 0.0,
			"hit_height": P.BUCA_HIT_HEIGHT, "hit_accuracy": P.BUCA_HIT_ACCURACY,
			"fall_through": false, "legacy_mode": P.BUCA_LEGACY, "enabled": true,
			"scatter": P.BUCA_SCATTER, "type": 0, "surface": _superficie_z(zl), "livello": liv, "uscita_vel": 0.0,
			"captive": id, "parte_captive": "casa",
		})
		var r_collare := maxf(r_pallina + CAPTIVE_GIOCO_COLLARE - LAMINA_PREDEFINITA, 1.0)
		var linea: Array = []
		for k in CAPTIVE_PASSI_COLLARE + 1:
			var t := -PI * 0.5 + PI * float(k) / float(CAPTIVE_PASSI_COLLARE)
			linea.append(casa + (-dir) * (cos(t) * r_collare) + lat * (sin(t) * r_collare))
		var seg: Array = []
		seg.resize(linea.size() - 1)
		seg.fill(false)
		var pol := _banda_metallo(linea, seg, LAMINA_PREDEFINITA)
		var pez_muro := _pezzo_surface(nome_captive(i, "muro"), pol, zl, zl + P.MURO_HEIGHT_TOP, P.MURO_SLINGSHOT_FORCE, true)
		pez_muro["elasticity"] = 0.3       # tavolo_fisico.gd:1669 `_materiale(0.3, 0.1)`
		pez_muro["friction"] = 0.1
		pez_muro["scatter"] = 0.0
		pez_muro["hitEvent"] = true
		pez_muro["livello"] = liv
		pez_muro["captive"] = id
		pez_muro["parte_captive"] = "muro"
		out.append(pez_muro)
		out.append(_trigger_cerchio(nome_captive(i, "trig"), casa, CAPTIVE_TRIGGER_RAGGIO, liv, zl, id, "trig"))
		out.append(_trigger_cerchio(nome_captive(i, "bers"), bersaglio, r_pallina + CAPTIVE_BERSAGLIO_EXTRA, liv, zl, id, "bers"))
	return out


## E11a: il pezzo Timer «PulseTimer» (uno per tavolo) quando un campo nativo è acceso da un sensore e ha una durata
## (`acceso_per` > 0): lo script usa `vpmTimer.AddTimer`, che ha bisogno del timer lento di core.vbs. [] se non serve.
static func timer_pulse(tavolo: Dictionary) -> Array:
	var elenco = tavolo.get("campi", [])
	if not elenco is Array:
		return []
	for e in elenco:
		if not e is Dictionary:
			continue
		if not CAMPO_TIPI_NATIVI.has(str(e.get("tipo", ""))):
			continue
		var ac = e.get("accendi_con", [])
		if float(e.get("acceso_per", 0.0)) > 0.0 and ac is Array and not (ac as Array).is_empty():
			return [{
				"$type": "timer",
				"name": CAMPO_TIMER_PULSE,
				"center": {"x": 0.0, "y": 0.0},
				"timer_enabled": false,
				"timer_interval": CAMPO_TIMER_PULSE_INTERVALLO,
			}]
	return []


## Le proprietà di un campo nativo per `elementi`: le stesse di un Trigger (sensore) più il timer (la classe di
## core.vbs scrive TimerEnabled/TimerInterval sul Trigger in InitTimer).
static func _elemento_campo(p: Dictionary) -> Dictionary:
	var el: Dictionary = _elemento_sensore(p)
	var pr: Dictionary = el["proprieta"]
	pr["TimerEnabled"] = bool(p["timer_enabled"])
	pr["TimerInterval"] = int(p["timer_interval"])
	pr["AnimSpeed"] = 1.0
	pr["Material"] = ""
	return el


## Le proprietà di un sensore (Trigger) per `elementi` di `dati_motore` (stessi nomi di VUPIICS).
static func _elemento_sensore(p: Dictionary) -> Dictionary:
	return {"nome": str(p["name"]), "tipo": "sensore", "proprieta": {
		"Name": str(p["name"]), "X": float(p["center"]["x"]), "Y": float(p["center"]["y"]),
		"Radius": float(p["radius"]), "HitHeight": float(p["hit_height"]),
		"TriggerShape": int(p["shape"]), "Rotation": float(p["rotation"]),
		"Enabled": bool(p["enabled"]), "Visible": bool(p["visible"]),
		"WireThickness": float(p["wire_thickness"]), "AnimSpeed": float(p.get("anim_speed", P.SENSORE_ANIM_SPEED)),
		"Surface": ""}}


# ================================================================================================================
## Buca o kickback → pezzo «kicker» di VUPIICS. `radius` è il raggio del pezzo (come `Radius` della cottura) e
## `radius_urto` quello del cerchio d'urto, ridotto come in `parts/kicker.cpp` righe 100-101.
static func _pezzo_kicker(tavolo: Dictionary, e: Dictionary, indice: int, prefisso: String) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "%s%d" % [prefisso, indice]
	var pos := _v2(e.get("pos", Vector2.ZERO))
	var raggio_mm := float(e.get("raggio", 14.0))
	var dir := _v2(e.get("uscita_dir", Vector2(0, -1)))
	var scarico := prefisso == "buca" and str(e.get("tipo", "tiene")) == "scarico"
	if prefisso == "kickback":
		# il kickback dell'editor è un rettangolo (`dim`): il kicker di VPX è un cerchio che lo contiene
		var dim := _v2(e.get("dim", Vector2(40, 12)))
		raggio_mm = maxf(absf(dim.x), absf(dim.y)) * 0.5
		dir = Vector2(0, -1)          # `_crea_kickback`: rimanda la pallina in su
	var r := raggio_mm * VPU_PER_MM
	# orientamento del calcio: inverso di importa_vpx.gd 669 (`uscita_dir = (sin a, −cos a)`)
	var orient := rad_to_deg(atan2(dir.x, -dir.y)) if dir != Vector2.ZERO else 0.0
	# E12 (Passo 5): campi del Kicker di VUPIICS (Settings_properties.inl 1099-1112). FallThrough lo decide il tipo
	# «scarico» dell'editor (o il campo del pezzo); il raggio d'urto si riduce come parts/kicker.cpp 100-101 solo col
	# modo legacy (0,6; 0,75 se fall_through), altrimenti resta il raggio pieno.
	var cade := bool(e.get("fall_through", scarico))
	var legacy := bool(e.get("legacy", P.BUCA_LEGACY))
	var riduzione := 1.0
	if legacy:
		riduzione = BUCA_RIDUZIONE_SCARICO if cade else BUCA_RIDUZIONE_LEGACY
	return {
		"$type": "kicker",
		"name": nome,
		"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
		"radius": r,
		"radius_urto": r * riduzione,
		"orientation": orient,
		"hit_height": float(e.get("hit_height", P.BUCA_HIT_HEIGHT)),
		"hit_accuracy": float(e.get("hit_accuracy", P.BUCA_HIT_ACCURACY)),
		"fall_through": cade,
		"legacy_mode": legacy,
		"enabled": bool(e.get("enabled", P.BUCA_ENABLED)),
		"scatter": float(e.get("scatter", P.BUCA_SCATTER)),
		"type": int(e.get("kicker_type", P.BUCA_TIPO)),
		"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM),
		"livello": int(e.get("livello", 0)),
		"uscita_vel": float(e.get("uscita_vel", 0.0)),
	}


## Un gate di VUPIICS (cancello a senso unico, muro `senso_unico`, porta a barra). `lung` in VPU, `rot_gradi` in
## gradi (0° = asse lungo +x, come `tangent = (cos rotation, sin rotation)` di parts/gate.cpp 232).
## E12 (20/12/2026, Passo 3): `e` è il pezzo dell'editor (cancelletti, muri `senso_unico`), da cui si leggono i campi
## di VUPIICS height, type (GateType 1..4), angle_min/angle_max, two_way, damping, gravity_factor, elasticity,
## friction, scatter, show_bracket, collidable. `angle_min`/`angle_max` stanno in RADIANTI come nel pezzo JSON di
## VUPIICS (difetto 1: prima ci si scrivevano 0 e 90 gradi); in `elementi` (script) vanno in GRADI.
static func _pezzo_gate(nome: String, centro: Vector2, lung: float, rot_gradi: float, due_sensi: bool, livello: int,
		e: Dictionary = {}, zbase_vpu: float = 0.0) -> Dictionary:
	return {
		"$type": "gate",
		"name": nome,
		"center": {"x": centro.x * VPU_PER_MM, "y": centro.y * VPU_PER_MM},
		"length": lung,
		"height": float(e.get("height", P.CANCELLO_HEIGHT_PIVOT)),
		"rotation": rot_gradi,
		"angle_min": float(e.get("angle_min", P.CANCELLO_ANGOLO_MIN_RAD)),
		"angle_max": float(e.get("angle_max", P.CANCELLO_ANGOLO_MAX_RAD)),
		"two_way": bool(e.get("two_way", due_sensi)),
		"damping": float(e.get("damping", P.CANCELLO_ANTI_FRICTION)),
		"gravity_factor": float(e.get("gravity_factor", P.CANCELLO_GRAVITY_FACTOR)),
		"elasticity": float(e.get("elasticity", P.CANCELLO_ELASTICITY)),
		"friction": float(e.get("friction", P.CANCELLO_FRICTION)),
		"scatter": float(e.get("scatter", P.CANCELLO_SCATTER)),
		"collidable": bool(e.get("collidable", P.CANCELLO_COLLIDABLE)),
		"show_bracket": bool(e.get("show_bracket", P.CANCELLO_SHOW_BRACKET)),
		"type": int(e.get("type", P.CANCELLO_TIPO)),
		"visible": true,
		"surface": _superficie_z(zbase_vpu),
		"livello": livello,
	}


## Un bersaglio dell'editor → pezzo «hittarget» di VUPIICS. Faccia: l'editor conta i colpi dal lato +y del rettangolo
## (`tavola_fisico.normale_bersaglio`: «la faccia che guarda verso le palette»). In VUPIICS il piano d'urto dei
## bersagli abbattibili sta a y = +0,18·ScaleY col la normale verso +y (`hittarget.cpp` 268-313, verificato su una
## cottura: Target15, rot_z −90°, i triangoli con eventi stanno a +8,18 VPU dal punto, normale +y) e la mesh sta
## intorno a y = 0: la faccia di VPX è dunque il +y locale, come quella dell'editor. Perciò `orientation` = angolo,
## senza giri aggiuntivi (è l'inverso esatto di `importa_vpx.gd` 681: `angolo = deg_to_rad(rot_z)`).
## `size.x` ← `dim.x` (`importa_vpx.gd` 681: `dim.x = clamp(size.x × MM, 12, 40)`); lo spessore `dim.y` l'importatore
## non lo rilegge (lo scrive sempre 8 mm), quindi ScaleY e ScaleZ restano i predefiniti di VUPIICS (32).
static func _pezzo_bersaglio(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "bersaglio%d" % indice
	var pos := _v2(e.get("pos", Vector2.ZERO))
	var dim := _v2(e.get("dim", Vector2(24, 8)))
	var abbattibile := bool(e.get("abbattibile", false))
	var sx := maxf(absf(dim.x), 1.0) * VPU_PER_MM
	var ang := rad_to_deg(float(e.get("angolo", 0.0)))
	# E12 (Passo 5): campi dell'HitTarget di VUPIICS (Settings_properties.inl 1072-1097), letti dal pezzo. TargetType:
	# il campo `target_type` (1..9) vince su `abbattibile` (falso = HitTargetRectangle 4, vero = DropTargetSimple 2).
	var tt := int(e.get("target_type", -1))
	if tt < 1 or tt > 9:
		tt = P.BERSAGLIO_TIPO_DROP_TARGET_SIMPLE if abbattibile else P.BERSAGLIO_TIPO_HIT_TARGET_RECTANGLE
	# valori fisici: un pezzo importato li ha già risolti in `fisica_vpx` (come i muri); uno disegnato li prende dai
	# propri campi (VUPIICS li tiene nel pezzo; il materiale si applica nella forma d'urto, vedi _urti_bersaglio)
	var el := float(e.get("elasticity", e.get("rimbalzo", P.BERSAGLIO_ELASTICITY)))
	var calo := float(e.get("elasticity_falloff", P.BERSAGLIO_ELASTICITY_FALLOFF))
	var attr := float(e.get("friction", P.BERSAGLIO_FRICTION))
	var disp := float(e.get("scatter", P.BERSAGLIO_SCATTER))
	var soglia := float(e.get("threshold", P.BERSAGLIO_THRESHOLD))
	var fv = e.get("fisica_vpx", null)
	if fv is Dictionary:
		el = float(fv.get("elasticita", el))
		calo = float(fv.get("calo", calo))
		attr = float(fv.get("attrito", attr))
		disp = float(fv.get("dispersione_gradi", disp))
		soglia = float(fv.get("soglia", soglia))
	return {
		"$type": "hittarget",
		"name": nome,
		"position": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM,
			"z": float(e.get("position_z", P.BERSAGLIO_POSITION_Z)) + _quota_livello_mm(tavolo, e) * VPU_PER_MM},
		"size": {"x": sx, "y": float(e.get("size_y", P.BERSAGLIO_SCALE_Y)), "z": float(e.get("size_z", P.BERSAGLIO_SCALE_Z))},
		# E14 (20/12/2026): nel JSON di VUPIICS i nomi sono `rot_z` (orientation) e `hitEvent` (hittarget.cpp 728, 734)
		"rot_z": ang,
		"target_type": tt,
		# `rimbalzo` dell'editor e' l'elasticita' del bersaglio; gli altri predefiniti sono quelli di VUPIICS
		"elasticity": el,
		"elasticity_falloff": calo,
		"friction": attr,
		"scatter": disp,
		"threshold": soglia,
		"hitEvent": bool(e.get("hitEvent", e.get("hit_event", P.BERSAGLIO_HIT_EVENT))),
		"legacy_mode": bool(e.get("legacy_mode", P.BERSAGLIO_LEGACY_MODE)),
		"is_dropped": bool(e.get("is_dropped", P.BERSAGLIO_IS_DROPPED)),
		"drop_speed": float(e.get("drop_speed", P.BERSAGLIO_DROP_SPEED)),
		"raise_delay": int(e.get("raise_delay", P.BERSAGLIO_RAISE_DELAY)),
		"collidable": bool(e.get("collidable", P.BERSAGLIO_COLLIDABLE)),
		"visible": bool(e.get("visible", not bool(e.get("invisibile", false)))),
		"physics_material": str(e.get("physics_material", "")),
		"overwrite_physics": bool(e.get("overwrite_physics", true)),
		"surface": "",
		"livello": int(e.get("livello", 0)),
	}


# ================================================================================================================
## Le forme d'urto (formato «urti_tutti») dei pezzi di F4b-2.
static func _urti_kicker(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["radius_urto"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	return {
		"parte": str(p["name"]),
		"tipo": "sensore",
		"ruolo": "kicker",
		"attivo": bool(p["enabled"]),
		"p": [x, y, r],
		"box": [x - r, y - r, zl, x + r, y + r, zl + float(p["hit_height"])],
		"elasticita": 0.3,
		"caduta_elasticita": 0.0,
		"attrito": 0.3,
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
	}


static func _urti_spinner(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = p["center"]
	var cx := float(c["x"])
	var cy := float(c["y"])
	var lung := float(p["length"])
	var ra := U.angtorad(float(p["rotation"]))     # collideex.cpp 919: ANGTORAD(m_d.m_rotation)
	var t := Vector2(cos(ra), sin(ra))
	# riquadro dei due segmenti d'asse estesi di PHYS_SKIN (physics/collideex.cpp 911-946), quota 0..2·PHYS_SKIN
	var half := lung * 0.5 + PELLE
	var a := Vector2(cx, cy) - t * half
	var b := Vector2(cx, cy) + t * half
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	out.append({
		"parte": str(p["name"]), "tipo": "spinner", "ruolo": "nulla", "attivo": true,
		"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zl + 2.0 * PELLE],
		"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": 0.3,
		"dispersione_gradi": 0.0, "soglia": 0.0, "eventi": false,
	})
	if bool(p["show_bracket"]):
		# le due staffe (parts/spinner.cpp 185-199): cerchi di raggio length·0,075 ai capi dell'asse
		var hs := lung * 0.5 + lung * 0.1875
		var rz := lung * 0.075
		for sgn: float in [1.0, -1.0]:
			var q := Vector2(cx, cy) + t * (hs * sgn)
			out.append({
				"parte": str(p["name"]), "tipo": "cerchio", "ruolo": "nulla", "attivo": true,
				"p": [q.x, q.y, rz],
				"box": [q.x - rz, q.y - rz, zl + float(p["height"]), q.x + rz, q.y + rz, zl + float(p["height"]) + 30.0],
				"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
				"soglia": 0.0, "eventi": false,
			})
	return out


static func _urti_gate(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = p["center"]
	var cx := float(c["x"])
	var cy := float(c["y"])
	var lung := float(p["length"])
	var ra := U.angtorad(float(p["rotation"]))     # collideex.cpp 134: ANGTORAD(pgate->m_d.m_rotation)
	var t := Vector2(cos(ra), sin(ra))
	# riquadro del segmento d'asse esteso di PHYS_SKIN (physics/collideex.cpp 181-200), quota 0..2·PHYS_SKIN
	var half := lung * 0.5
	var hs := half + PELLE
	var a := Vector2(cx, cy) - t * hs
	var b := Vector2(cx, cy) + t * hs
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + 2.0 * PELLE
	out.append({
		"parte": str(p["name"]), "tipo": "cancello", "ruolo": "nulla", "attivo": bool(p["collidable"]),
		"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
		"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]), "soglia": 0.0, "eventi": true,
	})
	var prof := profilo_109(tavolo)
	if not bool(p["two_way"]):
		# il segmento rigido del senso unico; il motore lo attacca al cancello come «blockseg» (carica_vpx.gd 229-231)
		var pp: Array = []
		if prof and ClassDB.class_exists("MotoreVPX"):
			# E12 (Passo 3, profilo 10.9): VUPIICS lo costruisce con la lamina del cancello (parts/gate.cpp 266-277):
			# centro spostato di alongMax·sin(angleMin) e mezza campata m_halfSpan; le costanti stanno in HitGate
			# (fisica/collideex.cpp 148-160), il ponte le chiede al codice originale (MotoreVPX.cancello_muro_10_9)
			var amin := minf(float(p["angle_min"]), float(p["angle_max"]))
			pp = MotoreVPX.cancello_muro_10_9(lung, float(p["rotation"]), amin, int(p["type"]))
		if pp.size() == 4:
			var p1 := Vector2(float(pp[0]), float(pp[1]))
			var p2 := Vector2(float(pp[2]), float(pp[3]))
			out.append({
				"parte": str(p["name"]), "tipo": "linea", "ruolo": "nulla", "attivo": bool(p["collidable"]),
				"p": [p1.x, p1.y, p2.x, p2.y],
				"box": [minf(p1.x, p2.x), minf(p1.y, p2.y), zl, maxf(p1.x, p2.x), maxf(p1.y, p2.y), zh],
				"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": float(p["friction"]),
				"dispersione_gradi": float(p["scatter"]), "soglia": 0.0, "eventi": false,
			})
		else:
			# profilo 10.8: da centro + (half+25)·tangente a centro − (half+25)·tangente (parts/gate.cpp 280-287)
			out.append({
				"parte": str(p["name"]), "tipo": "linea", "ruolo": "nulla", "attivo": bool(p["collidable"]),
				"p": [b.x, b.y, a.x, a.y],
				"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
				"elasticita": float(p["elasticity"]), "caduta_elasticita": 0.0, "attrito": float(p["friction"]),
				"dispersione_gradi": float(p["scatter"]), "soglia": 0.0, "eventi": false,
			})
	# E12 (Passo 3, difetto 12): le staffe esistono solo nel profilo 10.8 (parts/gate.cpp: showBracket && !profile109)
	if bool(p["show_bracket"]) and not prof:
		# staffe (parts/gate.cpp 287-297): due cerchi di raggio 0,01 ai capi, in quota 0..Height
		for sgn: float in [1.0, -1.0]:
			var q := Vector2(cx, cy) + t * (half * sgn)
			out.append({
				"parte": str(p["name"]), "tipo": "cerchio", "ruolo": "nulla", "attivo": true,
				"p": [q.x, q.y, 0.01],
				"box": [q.x - 0.01, q.y - 0.01, zl, q.x + 0.01, q.y + 0.01, zl + float(p["height"])],
				"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
				"soglia": 0.0, "eventi": false,
			})
	return out


## Le forme d'urto di un bersaglio: i triangoli, gli spigoli e i vertici della mesh del suo tipo, scalati per `size`,
## ruotati di `orientation` e spostati su `position`, come `HitTarget::PhysicSetup` (parts/hittarget.cpp 219-345).
## Per i bersagli abbattibili c'è in più il piano d'urto davanti (quello che manda l'evento e li fa cadere).
static func _urti_bersaglio(tavolo: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	var pos: Dictionary = p["position"]
	var sz: Dictionary = p["size"]
	var px := float(pos["x"])
	var py := float(pos["y"])
	var pz := float(pos["z"])          # E14: nel pezzo la quota del livello e' gia' dentro position.z (come in VUPIICS)
	var sx := float(sz["x"])
	var sy := float(sz["y"])
	var szz := float(sz["z"])
	var ra := U.angtorad(float(p["rot_z"]))     # hittarget.cpp 239: ANGTORAD(m_d.m_rotZ)
	var cs := cos(ra)
	var sn := sin(ra)
	var tt := int(p["target_type"])
	var abbattibile := tt == 1 or tt == 2 or tt == 7
	# E12 (Passo 6): regola unica di VUPIICS (overwrite_physics / physics_material / dummy 0)
	var vf := fisica_pezzo(tavolo, p, {"elasticity": P.BERSAGLIO_ELASTICITY,
		"elasticity_falloff": P.BERSAGLIO_ELASTICITY_FALLOFF, "friction": P.BERSAGLIO_FRICTION, "scatter": P.BERSAGLIO_SCATTER})
	var elast := float(vf["elasticity"])
	var calo := float(vf["elasticity_falloff"])
	var attr := float(vf["friction"])
	var disp := float(vf["scatter"])
	var soglia := float(p["threshold"])
	var con_eventi := bool(p["hitEvent"]) and bool(p["collidable"])
	var v: Array = _vertici_mesh(BersagliMeshVPX.vertici(tt), sx, sy, szz, cs, sn, px, py, pz)
	var ind: Array = BersagliMeshVPX.indici(tt)
	var spigoli := {}
	# i triangoli del corpo: eventi se il bersaglio è in modo «legacy» (hittarget.cpp 250-260, 325-343); F4d: anche un
	# bersaglio FISSO (non abbattibile) manda l'evento «colpito» coi suoi pezzi del corpo (prima restava muto: nessuna
	# forma con eventi, e nell'editor il bersaglio fisso dà punti e fa scattare le regole come gli altri)
	var eventi_corpo := con_eventi and (bool(p["legacy_mode"]) or not abbattibile)
	_aggiungi_triangoli(out, p["name"], v, ind, eventi_corpo, elast, calo, attr, disp, soglia, spigoli, bool(p["collidable"]))
	# i vertici (HitPoint di ogni vertice della mesh)
	for q in v:
		out.append({"parte": str(p["name"]), "tipo": "punto3d", "ruolo": "bersaglio",
			"attivo": bool(p["collidable"]), "box": [q.x, q.y, q.z, q.x, q.y, q.z],
			"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
			"soglia": soglia, "eventi": eventi_corpo})
	if abbattibile and not bool(p["legacy_mode"]):
		# il piano d'urto davanti (hittarget.cpp 268-313): i suoi vertici hanno y + 0,18 × ScaleY
		var pv: Array = []
		var piano := BersagliMeshVPX.PIANO_VERT
		var n: int = piano.size() / 3
		for i in n:
			var x: float = float(piano[i * 3]) * sx
			var y: float = (float(piano[i * 3 + 1]) + BersagliMeshVPX.piano_offset(tt)) * sy
			var z: float = float(piano[i * 3 + 2]) * szz
			pv.append(Vector3(x * cs - y * sn + px, x * sn + y * cs + py, z + pz))
		_aggiungi_triangoli(out, p["name"], pv, BersagliMeshVPX.PIANO_IND, con_eventi, elast, calo, attr, disp, soglia, spigoli, bool(p["collidable"]))
		for q in pv:
			out.append({"parte": str(p["name"]), "tipo": "punto3d", "ruolo": "bersaglio",
				"attivo": bool(p["collidable"]), "box": [q.x, q.y, q.z, q.x, q.y, q.z],
				"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
				"soglia": soglia, "eventi": con_eventi})
	return out


static func _vertici_bersaglio(abbattibile: bool) -> Array:
	return BersagliMeshVPX.DROP_VERT if abbattibile else BersagliMeshVPX.RETTANGOLO_VERT


static func _indici_bersaglio(abbattibile: bool) -> Array:
	return BersagliMeshVPX.DROP_IND if abbattibile else BersagliMeshVPX.RETTANGOLO_IND


## Vertici della mesh scalati per (sx, sy, sz), ruotati di ra con (cs, sn) e spostati su (px, py, pz), come
## `HitTarget::TransformVertices` (hittarget.cpp 426-445).
static func _vertici_mesh(vert: Array, sx: float, sy: float, sz: float, cs: float, sn: float, px: float, py: float, pz: float) -> Array:
	var out: Array = []
	for i in range(0, vert.size(), 3):
		var x: float = float(vert[i]) * sx
		var y: float = float(vert[i + 1]) * sy
		var z: float = float(vert[i + 2]) * sz
		out.append(Vector3(x * cs - y * sn + px, x * sn + y * cs + py, z + pz))
	return out


## I triangoli (tipo «triangolo», nel verso di VPX: i0, i2, i1) e i loro spigoli (tipo «filo», una volta sola per
## coppia di vertici, come `addedEdges` di hittarget.cpp 354-360).
static func _aggiungi_triangoli(out: Array, nome: String, v: Array, ind: Array, eventi: bool,
		elast: float, calo: float, attr: float, disp: float, soglia: float, spigoli: Dictionary, attivo: bool = true) -> void:
	var i := 0
	while i + 2 < ind.size():
		var i0: int = int(ind[i])
		var i1: int = int(ind[i + 1])
		var i2: int = int(ind[i + 2])
		i += 3
		if i0 >= v.size() or i1 >= v.size() or i2 >= v.size():
			continue
		var A: Vector3 = v[i0]
		var B: Vector3 = v[i2]
		var C: Vector3 = v[i1]
		var nrm := (C - A).cross(B - A)
		if nrm.length_squared() < 1e-12:
			continue                      # triangolo degenere (HitTriangle::IsDegenerate)
		nrm = nrm.normalized()
		out.append({"parte": nome, "tipo": "triangolo", "ruolo": "bersaglio", "attivo": attivo,
			"p": [A.x, A.y, A.z, B.x, B.y, B.z, C.x, C.y, C.z],
			"normale": [nrm.x, nrm.y, nrm.z],
			"box": [minf(A.x, minf(B.x, C.x)), minf(A.y, minf(B.y, C.y)), minf(A.z, minf(B.z, C.z)),
				maxf(A.x, maxf(B.x, C.x)), maxf(A.y, maxf(B.y, C.y)), maxf(A.z, maxf(B.z, C.z))],
			"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
			"soglia": soglia, "eventi": eventi})
		for coppia in [[i0, i1, A, B], [i1, i2, B, C], [i2, i0, C, A]]:
			var ka: int = mini(int(coppia[0]), int(coppia[1]))
			var kb: int = maxi(int(coppia[0]), int(coppia[1]))
			var k := "%d|%d" % [ka, kb]
			if spigoli.has(k):
				continue
			spigoli[k] = true
			var P: Vector3 = coppia[2]
			var Q: Vector3 = coppia[3]
			out.append({"parte": nome, "tipo": "filo", "ruolo": "bersaglio", "attivo": attivo,
				"p": [P.x, P.y, P.z, Q.x, Q.y, Q.z],
				"box": [minf(P.x, Q.x), minf(P.y, Q.y), minf(P.z, Q.z), maxf(P.x, Q.x), maxf(P.y, Q.y), maxf(P.z, Q.z)],
				"elasticita": elast, "caduta_elasticita": calo, "attrito": attr, "dispersione_gradi": disp,
				"soglia": soglia, "eventi": eventi})


## Le forme d'urto di un sensore: un segmento per lato del rettangolo (in quota 0…HitHeight−8) e il poligono in cima
## (a 2·PHYS_SKIN), come `Trigger::PhysicSetup` (parts/trigger.cpp 167-205).
static func _urti_sensore(tavolo: Dictionary, p: Dictionary) -> Array:
	# E11a: Trigger CERCHIO (TriggerShape 4 = TriggerButton, o 2 = TriggerStar): un solo TriggerHitCircle (in VUPIICS
	# Trigger::PhysicSetup 149-166 e' un cerchio per Star e Button). In quota dal piano fino a piano + hit_height.
	var forma := int(p.get("shape", P.SENSORE_TIPO))
	var attivo := bool(p.get("enabled", P.SENSORE_ENABLED))
	if (forma == P.SENSORE_TIPO_TRIGGER_STAR or forma == P.SENSORE_TIPO_TRIGGER_BUTTON) and float(p.get("radius", 0.0)) > 0.0:
		var cc: Dictionary = p.get("center", {})
		var cx := float(cc.get("x", 0.0))
		var cy := float(cc.get("y", 0.0))
		var ra := float(p.get("radius", 0.0))
		var zc := _quota_livello_mm(tavolo, p) * VPU_PER_MM + float(p.get("quota", 0.0)) * VPU_PER_MM
		var zt := zc + maxf(float(p.get("hit_height", P.SENSORE_HIT_HEIGHT)), 0.0)
		return [{"parte": str(p["name"]), "tipo": "sensore", "ruolo": "sensore", "attivo": attivo,
			"p": [cx, cy, ra],
			"box": [cx - ra, cy - ra, zc, cx + ra, cy + ra, zt],
			"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
			"soglia": 0.0, "eventi": false}]
	var out: Array = []
	var drag: Array = p.get("dragpoints", [])
	var pts: Array = []
	for d in drag:
		if d is Dictionary:
			var c: Dictionary = d.get("center", {})
			pts.append(Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))))
	if pts.size() < 3:
		return out
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM + float(p.get("quota", 0.0)) * VPU_PER_MM
	var zh := zl + maxf(float(p.get("hit_height", P.SENSORE_HIT_HEIGHT)) - 8.0, 0.0)
	var zp := zl + 2.0 * PELLE
	var n := pts.size()
	for i in n:
		# Trigger::PhysicSetup (parts/trigger.cpp 177-190): il lato i va dal vertice i+1 al vertice i+2, non da i a i+1
		var a: Vector2 = pts[(i + 1) % n]
		var b: Vector2 = pts[(i + 2) % n]
		out.append({"parte": str(p["name"]), "tipo": "sensore", "ruolo": "sensore", "attivo": attivo,
			"p": [a.x, a.y, b.x, b.y],
			"box": [minf(a.x, b.x), minf(a.y, b.y), zl, maxf(a.x, b.x), maxf(a.y, b.y), zh],
			"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
			"soglia": 0.0, "eventi": false})
	var pol: Array = []
	var bmin := Vector3(1e30, 1e30, zp)
	var bmax := Vector3(-1e30, -1e30, zp)
	for q in pts:
		pol.append([q.x, q.y, zp])
		bmin = Vector3(minf(bmin.x, q.x), minf(bmin.y, q.y), zp)
		bmax = Vector3(maxf(bmax.x, q.x), maxf(bmax.y, q.y), zp)
	out.append({"parte": str(p["name"]), "tipo": "poligono", "ruolo": "sensore", "attivo": attivo, "p": pol,
		"box": [bmin.x, bmin.y, bmin.z, bmax.x, bmax.y, bmax.z],
		"elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.3, "dispersione_gradi": 0.0,
		"soglia": 0.0, "eventi": false})
	return out


# ================================================================================================================
## Una paletta dell'editor → pezzo «flipper» di VUPIICS (campi del JSON dei pezzi: center, start_angle, end_angle,
## base_radius, end_radius, flipper_radius_max, strength, return, mass, ramp_up, torque_damping…).
static func _pezzo_paletta(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "paletta%d" % indice
	var perno := _v2(e.get("perno", Vector2.ZERO))
	var verso := float(e.get("verso", 1.0))
	# lunghezza = flipper_radius_max: campo VUPIICS in VPU, oppure `lunghezza` dell'editor in mm (importa_vpx.gd 638)
	var lung := float(e.get("flipper_radius_max", float(e.get("lunghezza", 60.0)) * VPU_PER_MM))
	# spessore del perno = base_radius: campo VUPIICS in VPU, oppure `spessore` in mm (importa_vpx.gd 639)
	var rb := float(e.get("base_radius", float(e.get("spessore", P.FLIPPER_BASE_RADIUS * MM)) * VPU_PER_MM))
	var ang := _angoli_paletta(tavolo, e, verso)
	# E12 (Passo 4): campi fisici del Flipper di VUPIICS (Settings_properties.inl 1022-1046), letti dal pezzo. Se mancano
	# restano i predefiniti di VUPIICS. Con OverridePhysics (del pezzo, oppure del tavolo con OverridePhysicsFlipper)
	# valgono i valori dell'insieme globale di VUPIICS (Settings_properties.inl 296-454: per N=1..8 uguali ai predefiniti).
	var tp := tavola_fisica_vpx(tavolo)
	var ov_p := int(e.get("override_physics", 0))
	var ov := ov_p != 0 or (bool(tp.get("override_physics_flipper", false)) and int(tp.get("override_physics", 0)) != 0)
	var fis := {
		"mass": P.FLIPPER_MASS, "strength": P.FLIPPER_STRENGTH, "return": P.FLIPPER_RETURN_STRENGTH,
		"ramp_up": P.FLIPPER_RAMP_UP, "torque_damping": P.FLIPPER_EOS_TORQUE,
		"torque_damping_angle": P.FLIPPER_EOS_TORQUE_ANGLE, "elasticity": P.FLIPPER_ELASTICITY,
		"elasticity_falloff": P.FLIPPER_ELASTICITY_FALLOFF, "friction": P.FLIPPER_FRICTION,
		"scatter": P.FLIPPER_SCATTER,
	}
	if not ov:
		for k in fis.keys():
			if e.has(k):
				fis[k] = float(e[k])
	return {
		"$type": "flipper",
		"name": nome,
		"center": {"x": perno.x * VPU_PER_MM, "y": perno.y * VPU_PER_MM},
		"start_angle": ang[0],
		"end_angle": ang[1],
		"base_radius": rb,
		"end_radius": float(e.get("end_radius", P.FLIPPER_END_RADIUS)),
		"flipper_radius_max": lung,
		"flipper_radius_min": float(e.get("flipper_radius_min", P.FLIPPER_MAX_DIF_LENGTH)),
		"mass": float(fis["mass"]),
		"strength": float(fis["strength"]),
		"return": float(fis["return"]),
		"ramp_up": float(fis["ramp_up"]),
		"torque_damping": float(fis["torque_damping"]),
		"torque_damping_angle": float(fis["torque_damping_angle"]),
		"elasticity": float(fis["elasticity"]),
		"elasticity_falloff": float(fis["elasticity_falloff"]),
		"friction": float(fis["friction"]),
		"scatter": float(fis["scatter"]),
		"height": float(e.get("height", P.FLIPPER_HEIGHT)),
		"visible": true,
		"enabled": bool(e.get("enabled", e.get("solido_iniziale", P.FLIPPER_ENABLED))),
		"override_physics": ov_p,
		"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM),
		"livello": int(e.get("livello", 0)),
		"comando": str(e.get("comando", "")),
	}


## Angoli della paletta in GRADI come li vuole VUPIICS. Inverso di MisuraFisicaVPX.rot_da_vpx (editor/fisica_vpx.gd
## righe 314-318), che fa: `rot = deg(gradi - 90)`, e per `verso < 0` (paletta di destra, lunghezza verso sinistra)
## toglie un mezzo giro. Quindi: `gradi = deg(rot) + 90 + (180 se verso < 0)`.
## La rotazione di riposo/alzata dell'editor è quella di `tavolo_fisico.rot_paletta` (righe 2131-2135): `rot_riposo`/
## `rot_alto` del pezzo se ci sono. `paletta_angoli` del tavolo NON si legge più nel percorso VPX (E12b, difetto 4).
## Se il pezzo porta già gli angoli di VUPIICS (`vpx_angoli`, scritti da importa_vpx.gd riga 642) si usano quelli.
static func _angoli_paletta(tavolo: Dictionary, e: Dictionary, verso: float) -> Array:
	if e.get("vpx_angoli") is Vector2:
		var va: Vector2 = e["vpx_angoli"]
		return [float(va.x), float(va.y)]
	# E12 (Passo 4, difetto 4): i predefiniti di VUPIICS sono 121° (riposo) e 70° (alzata) per la paletta di sinistra;
	# per quella di destra (verso < 0) gli angoli sono negativi, come in VUPIICS (RightFlipper.json: -120.5 / -70).
	# I campi start_angle/end_angle del pezzo (GRADI, come il JSON di VUPIICS) vincono su tutto.
	if e.has("start_angle") or e.has("end_angle"):
		var s0 := float(e.get("start_angle", P.FLIPPER_START_ANGLE * (1.0 if verso >= 0.0 else -1.0)))
		var s1 := float(e.get("end_angle", P.FLIPPER_END_ANGLE * (1.0 if verso >= 0.0 else -1.0)))
		return [s0, s1]
	# rot_riposo/rot_alto (radianti, nostro verso: 0 = punta in su) dei pezzi importati da una cottura VPX
	var a0 := deg_to_rad(P.FLIPPER_START_ANGLE - 90.0)
	var a1 := deg_to_rad(P.FLIPPER_END_ANGLE - 90.0)
	var riposo := float(e.get("rot_riposo", a0 * verso))
	var alto := float(e.get("rot_alto", a1 * verso))
	return [_gradi_da_rotazione(riposo, verso), _gradi_da_rotazione(alto, verso)]


static func _gradi_da_rotazione(rot: float, verso: float) -> float:
	var g := rad_to_deg(rot) + 90.0 + (180.0 if verso < 0.0 else 0.0)
	return wrapf(g, -180.0, 180.0)


## La riga di `fisica.palette` della cottura per questa paletta (Export2D.cpp 6090-6093: parte, centro, raggio_base,
## raggio_punta, lunghezza, angolo_inizio, angolo_fine, forza, ritorno, massa, elasticita, caduta_elasticita, attrito,
## dispersione_gradi, salita_bobina, smorzamento_fine, angolo_smorzamento).
static func _fisica_paletta(p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	return {
		"parte": str(p["name"]),
		"centro": [float(c["x"]), float(c["y"])],
		"raggio_base": float(p["base_radius"]),
		"raggio_punta": float(p["end_radius"]),
		"lunghezza": float(p["flipper_radius_max"]),
		"angolo_inizio": float(p["start_angle"]),
		"angolo_fine": float(p["end_angle"]),
		"forza": float(p["strength"]),
		"ritorno": float(p["return"]),
		"massa": float(p["mass"]),
		"elasticita": float(p["elasticity"]),
		"caduta_elasticita": float(p["elasticity_falloff"]),
		"attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]),
		"salita_bobina": float(p["ramp_up"]),
		"smorzamento_fine": float(p["torque_damping"]),
		"angolo_smorzamento": float(p["torque_damping_angle"]),
		"raggio_min": float(p.get("flipper_radius_min", P.FLIPPER_MAX_DIF_LENGTH)),
		"altezza": float(p.get("height", P.FLIPPER_HEIGHT)),
		"override_physics": int(p.get("override_physics", 0)),
	}


## La forma d'urto «paletta» della cottura: solo il riquadro (la geometria la sa PalettaVPX). Il riquadro è quello di
## `HitFlipper::CalcHitBBox`: centro ± (flipper_radius + end_radius + 0.1) (verificato sulla cottura: RightFlipper del
static func _urto_paletta(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["flipper_radius_max"]) + float(p["end_radius"]) + 0.1
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + float(p["height"])
	return {
		"parte": str(p["name"]),
		"tipo": "paletta",
		"ruolo": "nulla",
		"attivo": bool(p["enabled"]),
		"box": [x - r, y - r, zl, x + r, y + r, zh],
		"elasticita": float(p["elasticity"]),
		"caduta_elasticita": float(p["elasticity_falloff"]),
		"attrito": float(p["friction"]),
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
	}


## Un bumper dell'editor → pezzo «bumper» di VUPIICS (campi del JSON dei pezzi).
static func _pezzo_bumper(tavolo: Dictionary, e: Dictionary, indice: int) -> Dictionary:
	var nome := str(e.get("id", ""))
	if nome == "":
		nome = "bumper%d" % indice
	var pos := _v2(e.get("pos", Vector2.ZERO))
	# raggio: importa_vpx.gd 645 `"raggio": clampf(radius * MM, 12, 45)` → radius = raggio × VPU_PER_MM.
	# F13 (19/12/2026), scelte documentate (VPX non ha il campo, non si inventa):
	#  - bumper OVALE dell'editor (`raggio_y`, `angolo_coll`): il Bumper di VUPIICS è solo un cerchio
	#    (Bumper::PhysicSetup, parts/bumper.cpp 124-128: HitCircle col solo Radius) → resta il cerchio col `raggio`
	#    (asse x); `raggio_y` e `angolo_coll` non hanno equivalente e si perdono;
	#  - E12 (Passo 5, difetto 6): `rimbalzo` dell'editor NON è un campo di VUPIICS: il Bumper non ha elasticità propria
	#    (HitObject 0,3 di collide.h 141-144) e spinge con Force. Resta per il motore vecchio, qui non entra.
	#  - i campi del Bumper di VUPIICS (Settings_properties.inl 945-962): threshold, scatter (gradi), height_scale,
	#    collidable, hitEvent; il pezzo puo' avere la stessa chiave del JSON di VUPIICS piu' `hit_event` di TPS.
	var r := float(e.get("raggio", 26.0)) * VPU_PER_MM
	return {
		"$type": "bumper",
		"name": nome,
		"center": {"x": pos.x * VPU_PER_MM, "y": pos.y * VPU_PER_MM},
		"radius": r,
		"force": _forza_bumper(tavolo, e),
		"threshold": float(e.get("threshold", P.BUMPER_THRESHOLD)),
		"scatter": float(e.get("scatter", P.BUMPER_SCATTER)),
		"height_scale": float(e.get("height_scale", P.BUMPER_HEIGHT_SCALE)),
		"ring_speed": float(e.get("ring_speed", P.BUMPER_RING_SPEED)),
		"orientation": float(e.get("orientation", P.BUMPER_ORIENTATION)),
		"collidable": bool(e.get("collidable", P.BUMPER_COLLIDABLE)),
		"hit_event": bool(e.get("hit_event", e.get("hitEvent", P.BUMPER_HIT_EVENT))),
		"cap_visible": true,
		"base_visible": true,
		"ring_visible": true,
		"skirt_visible": true,
		"surface": _superficie_z(_quota_livello_mm(tavolo, e) * VPU_PER_MM),
		"livello": int(e.get("livello", 0)),
	}


## Forza del bumper in VPU/VPT (quella che `BumperHitCircle::Collide` aggiunge alla velocità: physics/collideex.cpp 37).
## L'editor la dà in mm/s nel campo `forza` (scheda bumper) o, se manca, col predefinito del suo motore
## (`spinta_bumper` 760 mm/s, tavolo_fisico.gd riga 549). 1 VPU/VPT = MM mm per 10 ms = 53,975 mm/s: × VPT / MM
## (è l'unità di `importa_cottura.gd` 582, `forza = k[1] * 0.53975 * 100`, al contrario).
static func _forza_bumper(tavolo: Dictionary, e: Dictionary) -> float:
	# E12 (Passo 5): se il pezzo non ha `forza` e il tavolo non ha la spinta del motore dell'editor (`spinta_bumper`),
	# vale il predefinito di VUPIICS Force = 15 VPU/VPT (Settings_properties.inl 958).
	var f = tavolo.get("fisica", {})
	if e.has("forza"):
		return maxf(float(e["forza"]), 0.0) * VPT / MM
	if f is Dictionary and f.has("spinta_bumper"):
		return maxf(float(f["spinta_bumper"]), 0.0) * VPT / MM
	return P.BUMPER_FORCE


## La riga di `fisica.bumper` (Export2D.cpp 6158: parte, forza, soglia, dispersione_gradi). F13 (19/12/2026): la
## soglia è Bumper::m_d.m_threshold (predefinito 1.0, Settings_properties.inl 950), la stessa del pezzo; prima qui
## c'era 0.0 (il vecchio Export2D esportava per sbaglio ho->m_threshold, sempre 0: Export2D.cpp 6155-6157).
static func _fisica_bumper(p: Dictionary) -> Dictionary:
	return {"parte": str(p["name"]), "forza": float(p["force"]), "soglia": float(p.get("threshold", P.BUMPER_THRESHOLD)),
		"dispersione_gradi": float(p["scatter"]), "hit_event": bool(p.get("hit_event", P.BUMPER_HIT_EVENT))}


## La forma d'urto «cerchio» del bumper, come `Bumper::PhysicSetup` (parts/bumper.cpp 124-128): cerchio del raggio del
## pezzo, in quota dalla superficie a superficie + HeightScale (nella cottura: Bumper1 raggio 40, box 110,49…190,49,
## z 0…65). Elasticità e attrito restano i predefiniti di HitObject (0.3 / 0.3): Bumper::PhysicSetup non li cambia.
static func _urto_bumper(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var r := float(p["radius"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	var zh := zl + float(p["height_scale"])
	return {
		"parte": str(p["name"]),
		"tipo": "cerchio",
		"ruolo": "nulla",
		"attivo": bool(p["collidable"]),
		"p": [x, y, r],
		"box": [x - r, y - r, zl, x + r, y + r, zh],
		"elasticita": BUMPER_ELASTICITA,
		"caduta_elasticita": 0.0,
		"attrito": BUMPER_ATTRITO,
		"dispersione_gradi": float(p["scatter"]),
		"soglia": 0.0,
		"eventi": false,
		"hit_event": bool(p.get("hit_event", P.BUMPER_HIT_EVENT)),
	}


## La forma d'urto «molla» della cottura: il riquadro di `HitPlunger::CalcHitBBox` (physics/hitplunger.cpp 66-75) col
## pezzo di `Plunger::PhysicSetup` (parts/plunger.cpp 144): da X−Width a X+Width, da Y−Stroke a Y+Height, in quota
## z … z + PLUNGERHEIGHT (50). Verificato sulla cottura: Plunger (900,73, 2090,07) width 25 stroke 180 height 20 →
## box [875,63, 1909,97, 0, 925,83, 2110,17, 50].
static func _urto_molla(tavolo: Dictionary, p: Dictionary) -> Dictionary:
	var c: Dictionary = p["center"]
	var x := float(c["x"])
	var y := float(c["y"])
	var w := float(p["width"])
	var zl := _quota_livello_mm(tavolo, p) * VPU_PER_MM
	return {
		"parte": str(p["name"]),
		"tipo": "molla",
		"ruolo": "nulla",
		"attivo": true,
		"box": [x - w - 0.1, y - float(p["stroke"]) - 0.1, zl, x + w + 0.1, y + float(p["height"]) + 0.1, zl + P.MOLLA_ALTEZZA_URTO],
		"elasticita": BUMPER_ELASTICITA,
		"caduta_elasticita": 0.0,
		"attrito": BUMPER_ATTRITO,
		"dispersione_gradi": 0.0,
		"soglia": 0.0,
		"eventi": false,
	}


## La riga di `fisica.molle` (Export2D.cpp 6110-6115: parte, velocita_lancio, forza_meccanica, corsa, riposo,
## trasferimento, dispersione_velocita, automatica).
static func _fisica_molla(p: Dictionary) -> Dictionary:
	return {
		"parte": str(p["name"]),
		"velocita_lancio": float(p["speed_fire"]),
		"forza_meccanica": float(p["mech_strength"]),
		"corsa": float(p["stroke"]),
		"riposo": float(p["park_position"]),
		"trasferimento": float(p["momentum_transfer"]),
		"dispersione_velocita": float(p["scatter_velocity"]),
		"automatica": bool(p["auto_plunger"]),
	}


## Le righe di `fisica.fionde` (Export2D.cpp 6101-6105: parte, p, forza, soglia) per ogni forma «fionda» del tavolo:
## il motore (`carica_vpx.gd` `_crea`, ramo «fionda») prende forza e soglia da qui, per nome del pezzo.
static func _fisica_fionde(tavolo: Dictionary, urti: Array) -> Array:
	var per_nome := {}
	for p in muri(tavolo):
		if p is Dictionary and str(p.get("$type", "")) == "surface":
			per_nome[str(p.get("name", ""))] = [float(p.get("slingshot_force", P.MURO_SLINGSHOT_FORCE)),
				float(p.get("slingshot_threshold", P.MURO_SLINGSHOT_THRESHOLD))]
	for p in fionde(tavolo):
		if p is Dictionary:
			per_nome[str(p.get("name", ""))] = [float(p.get("slingshot_force", P.MURO_SLINGSHOT_FORCE)),
				float(p.get("slingshot_threshold", P.MURO_SLINGSHOT_THRESHOLD))]
	var out: Array = []
	for u in urti:
		if not u is Dictionary or str(u.get("tipo", "")) != "fionda":
			continue
		var nome := str(u.get("parte", ""))
		var v = per_nome.get(nome, [P.MURO_SLINGSHOT_FORCE, P.MURO_SLINGSHOT_THRESHOLD])
		# Export2D.cpp 6105-6106: «soglia» = soglia dell'evento d'urto del segmento; «soglia_fionda» = quella sotto
		# la quale LineSegSlingshot::Collide non spinge (m_slingshot_threshold). E12 (Passo 2): prima mancava
		# «soglia_fionda» e CaricaVPX ripiegava su «soglia» con un avviso.
		out.append({"parte": nome, "p": u.get("p", []), "forza": float(v[0]), "soglia": float(u.get("soglia", P.MURO_THRESHOLD)),
			"soglia_fionda": float(v[1])})
	return out


# ================================================================================================================
## Un muro → il suo pezzo di VUPIICS ({} se non ha punti a sufficienza).
static func _pezzo(tavolo: Dictionary, m: Dictionary, indice: int) -> Dictionary:
	var geo := _geometria(m)
	var punti: Array = geo["punti"]
	var chiuso: bool = geo["chiuso"]
	var fionda: Array = geo["fionda"]
	if punti.size() < 2:
		return {}
	if chiuso and punti.size() < 3:
		# una forma chiusa con meno di 3 punti non è un poligono: si tratta come una linea aperta
		chiuso = false
		geo["chiuso"] = false
		fionda[fionda.size() - 1] = false
	var tipo := str(m.get("tipo", "metallo"))
	var nome := str(m.get("id", ""))
	if nome == "":
		nome = "muro%d" % indice
	var collidable := bool(m.get("solido_iniziale", true))
	var quote := _quote(tavolo, m)
	var hb: float = quote[0]
	var ht: float = quote[1]
	var seg_fionda := _fionde_per_segmento(fionda, punti.size(), chiuso)
	var ha_fionda := seg_fionda.any(func(v): return bool(v))

	# gomma (senza tratti-fionda): pezzo «rubber» di VUPIICS
	if tipo == "gomma" and not ha_fionda:
		var giri: Array = punti if chiuso else _anello_sottile(punti, GOMMA_APERTA_SEPARAZIONE)
		if giri.size() < 3:
			return {}
		var flag_vuoti: Array = []
		flag_vuoti.resize(giri.size())
		flag_vuoti.fill(false)
		# altezza di disegno: quella dell'editor se c'è, altrimenti il predefinito della gomma di VUPIICS (25 VPU)
		var h_display := hb + (float(m["altezza"]) * VPU_PER_MM if m.has("altezza") else P.GOMMA_HEIGHT_TOP)
		return _pezzo_gomma(nome, giri, flag_vuoti, hb, h_display, collidable, m)

	# muro chiuso o pieno (metallo/legno, o gomma con tratti-fionda): Surface col poligono dei suoi punti
	if chiuso:
		var pol := {"punti": punti, "fionda": seg_fionda}
		return _pezzo_surface(nome, pol, hb, ht, _forza_fionda(m), collidable, m)

	# muro aperto: legno = blocco verso l'esterno (la faccia toccata è la linea); metallo = lamina sottile
	var pol_aperto: Dictionary
	if tipo == "legno":
		pol_aperto = _blocco_legno(tavolo, punti, seg_fionda)
	else:
		var lamina := clampf(float(m.get("lamina", LAMINA_PREDEFINITA)), LAMINA_MIN, LAMINA_MAX)
		pol_aperto = _banda_metallo(punti, seg_fionda, lamina)
	if (pol_aperto["punti"] as Array).size() < 3:
		return {}
	return _pezzo_surface(nome, pol_aperto, hb, ht, _forza_fionda(m), collidable, m)


## Quote del pezzo in VPU: [height_bottom, height_top]. Il muro sta sul suo livello (`livello` → quota del piano);
## l'altezza è `altezza` dell'editor (mm) in VPU, oppure l'altezza del piano per i fianchi generati dai piani rialzati
## (`da_piano`), oppure il predefinito di VUPIICS (50 VPU).
static func _quote(tavolo: Dictionary, m: Dictionary) -> Array:
	var hb := _quota_livello_mm(tavolo, m) * VPU_PER_MM
	var ht := hb + P.MURO_HEIGHT_TOP
	if m.has("altezza"):
		ht = hb + float(m["altezza"]) * VPU_PER_MM
	elif m.has("da_piano"):
		var ap := _altezza_piano_mm(tavolo, str(m["da_piano"]))
		if ap > 0.0:
			ht = ap * VPU_PER_MM
	if ht <= hb:
		ht = hb + P.MURO_HEIGHT_TOP
	return [hb, ht]


static func _quota_livello_mm(tavolo: Dictionary, m: Dictionary) -> float:
	var livello := int(m.get("livello", 0))
	if livello <= 0:
		return 0.0
	var livelli = tavolo.get("livelli", {})
	if not livelli is Dictionary:
		return 0.0
	var lv = livelli.get(livello, livelli.get(str(livello), null))
	if lv is Dictionary:
		return float(lv.get("altezza", 0.0))
	return 0.0


static func _altezza_piano_mm(tavolo: Dictionary, id_piano: String) -> float:
	for p in tavolo.get("piani", []):
		if p is Dictionary and str(p.get("id", "")) == id_piano:
			return float(p.get("altezza", 0.0))
	return 0.0


## La forza dei tratti-fionda dell'editor (mm/s) → `slingshot_force` di VUPIICS (VPU/VPT), con lo stesso rapporto che
## l'importazione usa nel verso opposto (importa_vpx.gd: `slingshot_force × MM × 15` → forza_fionda in mm/s).
## Vale per i tratti-fionda dei muri (`forza_fionda`) e per il gruppo `fionde` (`forza`, misurata o del pezzo).
static func _forza_fionda(m: Dictionary) -> float:
	if m.has("forza_fionda"):
		return maxf(float(m["forza_fionda"]) * VPU_PER_MM / 15.0, 0.0)
	if m.has("forza"):
		return maxf(float(m["forza"]) * VPU_PER_MM / 15.0, 0.0)
	return P.MURO_SLINGSHOT_FORCE


# ================================================================================================================
## I punti del muro (mm) senza doppioni: ["punti": Array[Vector2], "fionda": Array[bool] per punto, "chiuso": bool].
## La "fionda" di un punto vale per il tratto che PARTE da quel punto (come `slingshot` nei dragpoint di VUPIICS).
## I tratti-fionda dell'editor (`fionde_tratti`, coppie di punti di controllo) vengono riportati sui tratti della linea.
static func _geometria(m: Dictionary) -> Dictionary:
	var raw: Array = []
	for q in m.get("punti", []):
		raw.append(_v2(q))
	if raw.size() < 2:
		return {"punti": [], "fionda": [], "chiuso": false}
	var pieno := bool(m.get("pieno", false))
	var chiuso_flag := bool(m.get("chiuso", false))
	var ripetuto: bool = raw.size() >= 4 and raw[0].distance_to(raw[raw.size() - 1]) <= EPS_PUNTI
	var chiuso: bool = pieno or ripetuto or (chiuso_flag and raw.size() >= 3)
	if chiuso and raw.size() >= 2 and raw[0].distance_to(raw[raw.size() - 1]) <= EPS_PUNTI:
		raw.remove_at(raw.size() - 1)
	var N := raw.size()
	if N < 2:
		return {"punti": [], "fionda": [], "chiuso": false}
	# tratti-fionda: quelli salvati sull'editor, o ricavati da controllo+fionda come fa CurveEditor.rigenera
	var tratti: Array = []
	if m.has("fionde_tratti") and m["fionde_tratti"] is Array:
		tratti = (m["fionde_tratti"] as Array).duplicate()
	if tratti.is_empty() and m.has("controllo") and m.has("fionda") and m["fionda"] is Array:
		var c: Array = []
		for q in m.get("controllo", []):
			c.append(_v2(q))
		var fio: Array = m["fionda"]
		var nc := c.size()
		var ch_c := chiuso_flag and nc >= 3
		for i in (nc if ch_c else nc - 1):
			if i < fio.size() and bool(fio[i]):
				tratti.append([c[i], c[(i + 1) % nc]])
	# quali tratti della linea (indici in raw) sono fionda
	var seg_raw: Array = []
	seg_raw.resize(N)
	seg_raw.fill(false)
	for tr in tratti:
		if not tr is Array or tr.size() < 2:
			continue
		var a := _v2(tr[0])
		var b := _v2(tr[1])
		var trovato := false
		for i in N:
			if raw[i].distance_to(a) > EPS_PUNTI:
				continue
			var limite := (i + N) if chiuso else N
			for j in range(i + 1, limite):
				if raw[j % N].distance_to(b) <= EPS_PUNTI:
					for k in range(i, j):
						seg_raw[k % N] = true
					trovato = true
					break
			if trovato:
				break
	# pulizia dei punti consecutivi coincidenti (l'editor ne ripete ad ogni angolo)
	var punti: Array = []
	var idx: Array = []
	for i in N:
		if punti.is_empty() or raw[i].distance_to(punti[punti.size() - 1]) > EPS_PUNTI:
			punti.append(raw[i])
			idx.append(i)
	if chiuso and punti.size() > 1 and punti[0].distance_to(punti[punti.size() - 1]) <= EPS_PUNTI:
		punti.remove_at(punti.size() - 1)
		idx.remove_at(idx.size() - 1)
	var n := punti.size()
	var fionda: Array = []
	fionda.resize(n)
	fionda.fill(false)
	if n >= 2:
		for i in n:
			if not chiuso and i == n - 1:
				break
			var da: int = idx[i]
			var fine: int = 0
			if chiuso and i + 1 >= n:
				fine = idx[0] + N
			else:
				fine = idx[i + 1]
			for k in range(da, fine):
				if seg_raw[k % N]:
					fionda[i] = true
					break
	return {"punti": punti, "fionda": fionda, "chiuso": chiuso}


## La fionda per segmento: per un poligono chiuso l'ultimo punto è il tratto che chiude (ultimo → primo); per una
## linea aperta l'ultimo punto non ha tratto (falso).
static func _fionde_per_segmento(fionda: Array, n: int, chiuso: bool) -> Array:
	var out: Array = []
	out.resize(n)
	for i in n:
		out[i] = bool(fionda[i]) if i < fionda.size() and (chiuso or i < n - 1) else false
	return out


## Anello sottile chiuso attorno a una linea aperta (gomma aperta): lato A avanti a +delta, lato B indietro a -delta.
static func _anello_sottile(punti: Array, delta: float) -> Array:
	var nrm := _normali_segmenti(punti, null)
	var nrm_v := _normali_ai_vertici(punti, false, nrm)
	var out: Array = []
	for i in punti.size():
		out.append(punti[i] + nrm_v[i] * delta)
	for i in range(punti.size() - 1, -1, -1):
		out.append(punti[i] - nrm_v[i] * delta)
	return out


## Banda sottile chiusa attorno a una linea aperta (lamina metallo): lati a ±half, punte arrotondate.
## Ritorna {"punti": Array[Vector2] mm, "fionda": Array[bool]}.
static func _banda_metallo(punti: Array, seg_fionda: Array, half: float) -> Dictionary:
	var n := punti.size()
	var nrm := _normali_segmenti(punti, null)
	var nrm_v := _normali_ai_vertici(punti, false, nrm)
	var A: Array = []
	var B: Array = []
	for i in n:
		A.append(punti[i] + nrm_v[i] * half)
		B.append(punti[i] - nrm_v[i] * half)
	var poly: Array = []
	var flags: Array = []
	# lato A avanti (i tratti-fionda valgono su entrambi i lati della lamina)
	for i in n:
		poly.append(A[i])
		flags.append(bool(seg_fionda[i]) if i < n - 1 else false)
	# punta di fine: semicerchio da A[n-1] a B[n-1] attorno a punti[n-1], passando oltre la punta
	var c_end: Vector2 = punti[n - 1]
	var ne: Vector2 = nrm_v[n - 1].normalized()
	for k in range(1, PASSI_RACCORDO):
		var ang := PI * float(k) / float(PASSI_RACCORDO)
		poly.append(c_end + ne.rotated(ang) * half)
		flags.append(false)
	# lato B indietro
	for i in range(n - 1, -1, -1):
		poly.append(B[i])
		flags.append(bool(seg_fionda[i - 1]) if i > 0 else false)
	# punta di inizio: semicerchio da B[0] a A[0] attorno a punti[0], passando dietro l'inizio
	var c_start: Vector2 = punti[0]
	var n0: Vector2 = nrm_v[0].normalized()
	for k in range(1, PASSI_RACCORDO):
		var ang := PI * float(k) / float(PASSI_RACCORDO)
		poly.append(c_start + (-n0).rotated(ang) * half)
		flags.append(false)
	return {"punti": poly, "fionda": flags}


## Blocco di legno di un muro aperto: faccia interna = la linea del muro (è quella che la pallina tocca), blocco verso
## l'esterno (via dal centro del tavolo, come l'editor) per `LEGNO_SPESSORE` mm.
## Ritorna {"punti": Array[Vector2] mm, "fionda": Array[bool]}.
static func _blocco_legno(tavolo: Dictionary, punti: Array, seg_fionda: Array) -> Dictionary:
	var n := punti.size()
	var centro := Vector2(float(tavolo.get("centro_x", 0.0)), 600.0)
	var nrm_seg: Array = []
	for i in n - 1:
		var d: Vector2 = (punti[i + 1] - punti[i]).normalized()
		var nv := Vector2(d.y, -d.x)
		var mezzo: Vector2 = (punti[i] + punti[i + 1]) * 0.5
		if nv.dot(mezzo - centro) < 0.0:
			nv = -nv
		nrm_seg.append(nv)
	var nrm_v := _normali_ai_vertici(punti, false, nrm_seg)
	var fuori: Array = []
	for i in n:
		fuori.append(punti[i] + nrm_v[i] * LEGNO_SPESSORE)
	var poly: Array = []
	var flags: Array = []
	for i in n:
		poly.append(punti[i])
		flags.append(bool(seg_fionda[i]) if i < n - 1 else false)
	for i in range(n - 1, -1, -1):
		poly.append(fuori[i])
		flags.append(false)
	return {"punti": poly, "fionda": flags}


## Normalina di ogni segmento di una polilinea. Se `verso` non è null, ognuna viene girata per allontanarsi da quel
## punto (centro del tavolo); altrimenti resta la normale sinistra della direzione del segmento.
static func _normali_segmenti(punti: Array, verso) -> Array:
	var out: Array = []
	for i in punti.size() - 1:
		var d: Vector2 = (punti[i + 1] - punti[i]).normalized()
		var nv := Vector2(d.y, -d.x)
		if verso != null:
			var mezzo: Vector2 = (punti[i] + punti[i + 1]) * 0.5
			if nv.dot(mezzo - verso) < 0.0:
				nv = -nv
		out.append(nv)
	return out


## Normale (con giunto a mitra, limitato a 2 volte l'ampiezza) a ogni vertice di una polilinea.
static func _normali_ai_vertici(punti: Array, chiuso: bool, nrm_seg: Array) -> Array:
	var n := punti.size()
	var out: Array = []
	for i in n:
		var n1 := Vector2.ZERO
		var n2 := Vector2.ZERO
		if chiuso:
			n1 = nrm_seg[(i - 1 + n) % n]
			n2 = nrm_seg[i % n]
		else:
			if i > 0:
				n1 = nrm_seg[i - 1]
			if i < n - 1:
				n2 = nrm_seg[i]
		out.append(_mitra(n1, n2))
	return out


static func _mitra(n1: Vector2, n2: Vector2) -> Vector2:
	if n1 == Vector2.ZERO:
		return n2
	if n2 == Vector2.ZERO:
		return n1
	var bis := n1 + n2
	if bis.length_squared() < 1e-8:
		return n1
	bis = bis.normalized()
	var c := clampf(bis.dot(n1), 0.5, 1.0)
	return bis / c


# ================================================================================================================
## Pezzo «surface» di VUPIICS (stessi campi del JSON dei pezzi: `$type`, `name`, `dragpoints`, altezze, fisica…).
## E12 (20/12/2026, Passo 2): i campi fisici del muro (Surface) si leggono dal pezzo dell'editor (`fonte`) coi nomi di
## VUPIICS (elasticity, elasticity_falloff, friction, scatter, threshold, slingshot_threshold, droppable, is_bottom_solid,
## hitEvent, physics_material, overwrite_physics); se mancano restano i predefiniti di VUPIICS (predefiniti_vpx.gd).
## Un eventuale `fisica_vpx` del pezzo (muri importati da VPX: importa_vpx.gd 388-403) vince, come prima.
static func _valori_superficie(fonte: Dictionary, el: float, ca: float, fr: float, sc: float, so: float) -> Dictionary:
	el = float(fonte.get("elasticity", el))
	ca = float(fonte.get("elasticity_falloff", ca))
	fr = float(fonte.get("friction", fr))
	sc = float(fonte.get("scatter", sc))
	so = float(fonte.get("threshold", so))
	var fv = fonte.get("fisica_vpx", null)
	if fv is Dictionary:
		el = float(fv.get("elasticita", el))
		ca = float(fv.get("calo", ca))
		fr = float(fv.get("attrito", fr))
		sc = float(fv.get("dispersione_gradi", sc))
		so = float(fv.get("soglia", so))
	return {"elasticity": el, "elasticity_falloff": ca, "friction": fr, "scatter": sc, "threshold": so}

static func _pezzo_surface(nome: String, poligono: Dictionary, hb: float, ht: float, forza: float, collidable: bool,
		fonte: Dictionary = {}) -> Dictionary:
	var drag: Array = []
	# giro antiorario come lo vuole VUPIICS (NormalizeWindingOrder): così non raddoppia i lati delle forme
	var canon := _canonico(poligono["punti"], poligono["fionda"])
	var punti: Array = canon["punti"]
	var fio: Array = canon["fionda"]
	for i in punti.size():
		var p: Vector2 = punti[i]
		drag.append({
			"center": {"x": p.x * VPU_PER_MM, "y": p.y * VPU_PER_MM},
			"position_z": 0.0,
			"smooth": false,
			"slingshot": bool(fio[i]) if i < fio.size() else false,
		})
	var vf := _valori_superficie(fonte, P.MURO_ELASTICITY, P.MURO_ELASTICITY_FALLOFF, P.MURO_FRICTION, P.MURO_SCATTER, P.MURO_THRESHOLD)
	return {
		"$type": "surface",
		"name": nome,
		"dragpoints": drag,
		"collidable": bool(fonte.get("collidable", collidable)),
		"droppable": bool(fonte.get("droppable", false)),
		"elasticity": float(vf["elasticity"]),
		"elasticity_falloff": float(vf["elasticity_falloff"]),
		"friction": float(vf["friction"]),
		"scatter": float(vf["scatter"]),
		"threshold": float(vf["threshold"]),
		"slingshot_force": forza,
		"slingshot_threshold": float(fonte.get("slingshot_threshold", P.MURO_SLINGSHOT_THRESHOLD)),
		"height_bottom": hb,
		"height_top": ht,
		"hitEvent": bool(fonte.get("hitEvent", false)),
		"is_bottom_solid": bool(fonte.get("is_bottom_solid", false)),
		"physics_material": str(fonte.get("physics_material", "")),
		"overwrite_physics": bool(fonte.get("overwrite_physics", true)),
		"visible": true,
	}


## Giro antiorario di VUPIICS (`math/MeshUtils.h`: `DetermineWindingOrder` + `NormalizeWindingOrder`).
## Il vertice d'angolo è quello con y minima (a parità, x minima); il determinante dei tre vertici attorno a lui
## dice se il giro è orario: in quel caso si gira al contrario e i segni di fionda si spostano con i loro tratti
## (la fionda di un punto vale per il tratto che parte da quel punto).
static func _canonico(punti: Array, fionda: Array) -> Dictionary:
	var n := punti.size()
	if n <= 2:
		return {"punti": punti, "fionda": fionda}
	var i_min := 0
	for i in n:
		var p: Vector2 = punti[i]
		var q: Vector2 = punti[i_min]
		if p.y < q.y or (p.y == q.y and p.x < q.x):
			i_min = i
	var a: Vector2 = punti[(i_min - 1 + n) % n]
	var b: Vector2 = punti[i_min]
	var c: Vector2 = punti[(i_min + 1) % n]
	var det := (b.x * c.y + a.x * b.y + a.y * c.x) - (a.y * b.x + b.y * c.x + a.x * c.y)
	if det <= 0.0:
		return {"punti": punti, "fionda": fionda}
	var rp: Array = []
	var rf: Array = []
	for j in n:
		rp.append(punti[n - 1 - j])
		rf.append(bool(fionda[(n - 2 - j + n) % n]) if (n - 2 - j + n) % n < fionda.size() else false)
	return {"punti": rp, "fionda": rf}


## Pezzo «rubber» di VUPIICS (predefiniti della gomma nuova di VPX). `hb` = quota del livello (VPU), `h_display` =
## altezza di disegno (VPU): il tubo che colpisce sta all'altezza del centro della pallina (25 VPU sopra il piano,
## predefinito di VUPIICS), non all'altezza di disegno.
## E12 (20/12/2026, Passo 2): la gomma legge dal pezzo dell'editor (`fonte`) tutti i campi di VUPIICS: elasticity,
## elasticity_falloff, friction, scatter, hit_height (VPU sopra il livello), thickness (VPU), rot_x/y/z (gradi),
## hitEvent, collidable, physics_material, overwrite_physics. `hb` = quota del livello, `h_display` = height_top (VPU).
static func _pezzo_gomma(nome: String, punti: Array, fionde: Array, hb: float, h_display: float, collidable: bool,
		fonte: Dictionary = {}) -> Dictionary:
	var drag: Array = []
	for i in punti.size():
		var p: Vector2 = punti[i]
		drag.append({
			"center": {"x": p.x * VPU_PER_MM, "y": p.y * VPU_PER_MM},
			"position_z": 0.0,
			"smooth": false,
			"slingshot": bool(fionde[i]) if i < fionde.size() else false,
		})
	if h_display <= hb:
		h_display = hb + P.GOMMA_HEIGHT_TOP
	var vf := _valori_superficie(fonte, P.GOMMA_ELASTICITY, P.GOMMA_ELASTICITY_FALLOFF, P.GOMMA_FRICTION, P.GOMMA_SCATTER, 2.0)
	return {
		"$type": "rubber",
		"name": nome,
		"dragpoints": drag,
		"collidable": bool(fonte.get("collidable", collidable)),
		"elasticity": float(vf["elasticity"]),
		"elasticity_falloff": float(vf["elasticity_falloff"]),
		"friction": float(vf["friction"]),
		"scatter": float(vf["scatter"]),
		"thickness": int(fonte.get("thickness", P.GOMMA_THICKNESS)),
		"height_top": h_display,
		"hit_height": hb + float(fonte.get("hit_height", P.GOMMA_HIT_HEIGHT)),
		"rot_x": float(fonte.get("rot_x", 0.0)),
		"rot_y": float(fonte.get("rot_y", 0.0)),
		"rot_z": float(fonte.get("rot_z", 0.0)),
		"static_rendering": bool(fonte.get("static_rendering", true)),
		"hitEvent": bool(fonte.get("hitEvent", false)),
		"visible": true,
		"material": "",
		"physics_material": str(fonte.get("physics_material", "")),
		"overwrite_physics": bool(fonte.get("overwrite_physics", true)),
	}


# ================================================================================================================
# E12 (20/12/2026, Passo 6): MATERIALI FISICI DI VUPIICS. Tabella del tavolo in desc["materiali_vpx"]: elenco di
# {nome, elasticity, elasticity_falloff, friction, scatter_angle} (nomi e unita' del materiale di VUPIICS,
# src/parts/Material.h; gradi per la dispersione). I predefiniti di un materiale nuovo sono 0 (Material.h).
## Tabella dei materiali fisici del tavolo: nome -> {elasticity, elasticity_falloff, friction, scatter_angle}.
static func materiali_vpx(tavolo: Dictionary) -> Dictionary:
	var out := {}
	var elenco = tavolo.get("materiali_vpx", [])
	if not elenco is Array:
		return out
	for m in elenco:
		if not m is Dictionary:
			continue
		var nome := str(m.get("nome", ""))
		if nome == "":
			continue
		out[nome] = {
			"elasticity": float(m.get("elasticity", P.MATERIALE_ELASTICITY)),
			"elasticity_falloff": float(m.get("elasticity_falloff", P.MATERIALE_ELASTICITY_FALLOFF)),
			"friction": float(m.get("friction", P.MATERIALE_FRICTION)),
			"scatter_angle": float(m.get("scatter_angle", P.MATERIALE_SCATTER)),
		}
	return out

## Materiale per nome come PinTable::GetMaterial di VUPIICS (parts/pintable.cpp 5173-5193): nome vuoto o mancante =
## materiale dummy (tutti 0, Material.h). Il confronto del nome non guarda le maiuscole.
static func _materiale(materiali: Dictionary, nome: String) -> Dictionary:
	if nome == "":
		return {}
	if materiali.has(nome):
		return materiali[nome]
	var n := nome.to_lower()
	for k in materiali:
		if str(k).to_lower() == n:
			return materiali[k]
	return {}

## Tabella materiali nella forma che il ponte C++ legge in MotoreVPX.forme_muro/forme_gomma/forme_rampa
## (motore_vpx.cpp: materiali = {nome: {elasticita, caduta_elasticita, attrito, dispersione_gradi}}).
static func materiali_motore(tavolo: Dictionary) -> Dictionary:
	var out := {}
	var mm := materiali_vpx(tavolo)
	for nome in mm:
		var m: Dictionary = mm[nome]
		out[nome] = {"elasticita": float(m["elasticity"]), "caduta_elasticita": float(m["elasticity_falloff"]),
			"attrito": float(m["friction"]), "dispersione_gradi": float(m["scatter_angle"])}
	return out

## Tabella materiali per «materiali» di dati_motore, nella forma di Export2D.cpp 6165-6173 (DumpMaterials) che
## CaricaVPX._legge_materiali conosce: {nome, elasticita, caduta_elasticita, attrito, dispersione_gradi, colore,
## opacity, opacity_attiva}. Colore e opacita' non sono fisici: restano i predefiniti di Material.h.
static func materiali_dati(tavolo: Dictionary) -> Array:
	var out: Array = []
	var mm := materiali_vpx(tavolo)
	for nome in mm:
		var m: Dictionary = mm[nome]
		out.append({"nome": str(nome), "elasticita": float(m["elasticity"]),
			"caduta_elasticita": float(m["elasticity_falloff"]), "attrito": float(m["friction"]),
			"dispersione_gradi": float(m["scatter_angle"]), "colore": [255, 255, 255],
			"opacity": 1.0, "opacity_attiva": false})
	return out

## REGOLA UNICA di VUPIICS per i valori fisici di un pezzo (surface.cpp 227-243, rubber.cpp 475-492, ramp.cpp
## 739-750, hittarget.cpp 366-380, primitive.cpp 331-346): con overwrite_physics vero valgono i valori del pezzo,
## altrimenti quelli del suo physics_material (nome vuoto o mancante = dummy: tutti 0; l'attrito non e' mai
## negativo, Material.h 89). Restituisce i quattro valori risolti con i nomi VUPIICS del pezzo.
static func fisica_pezzo(tavolo: Dictionary, pezzo: Dictionary, predefiniti: Dictionary = {}) -> Dictionary:
	var out := {
		"elasticity": float(pezzo.get("elasticity", predefiniti.get("elasticity", P.MURO_ELASTICITY))),
		"elasticity_falloff": float(pezzo.get("elasticity_falloff", predefiniti.get("elasticity_falloff", 0.0))),
		"friction": float(pezzo.get("friction", predefiniti.get("friction", P.MURO_FRICTION))),
		"scatter": float(pezzo.get("scatter", predefiniti.get("scatter", 0.0))),
	}
	if not bool(pezzo.get("overwrite_physics", true)):
		var mat := _materiale(materiali_vpx(tavolo), str(pezzo.get("physics_material", "")))
		out["elasticity"] = float(mat.get("elasticity", 0.0))
		out["elasticity_falloff"] = float(mat.get("elasticity_falloff", 0.0))
		out["friction"] = maxf(float(mat.get("friction", 0.0)), 0.0)
		out["scatter"] = float(mat.get("scatter_angle", 0.0))
	return out


# ================================================================================================================
## Pezzo «surface» (formato JSON dei pezzi) → dati per MotoreVPX.forme_muro (stessi campi di
## tools/confronta_forme_vupiics.gd: dragpoints x/y/z/liscio/fionda, valori fisici, altezze, playfield).
static func _dati_muro(pezzo: Dictionary, profilo := false, materiali: Dictionary = {}) -> Dictionary:
	var punti: Array = []
	for p in pezzo.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
		punti.append({
			"x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)),
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
			"fionda": bool(p.get("slingshot", false)),
		})
	return {
		"nome": str(pezzo.get("name", "")),
		"dragpoints": punti,
		"materiali": materiali,
		"physics_material": str(pezzo.get("physics_material", "")),
		"overwrite_physics": bool(pezzo.get("overwrite_physics", true)),
		"elasticita": float(pezzo.get("elasticity", P.MURO_ELASTICITY)),
		"caduta_elasticita": float(pezzo.get("elasticity_falloff", P.MURO_ELASTICITY_FALLOFF)),
		"attrito": float(pezzo.get("friction", P.MURO_FRICTION)),
		"dispersione_gradi": float(pezzo.get("scatter", P.MURO_SCATTER)),
		"threshold": float(pezzo.get("threshold", P.MURO_THRESHOLD)),
		"slingshot_force": float(pezzo.get("slingshot_force", P.MURO_SLINGSHOT_FORCE)),
		"slingshot_threshold": float(pezzo.get("slingshot_threshold", P.MURO_SLINGSHOT_THRESHOLD)),
		"height_bottom": float(pezzo.get("height_bottom", 0.0)),
		"height_top": float(pezzo.get("height_top", P.MURO_HEIGHT_TOP)),
		"is_bottom_solid": bool(pezzo.get("is_bottom_solid", false)),
		"collidable": bool(pezzo.get("collidable", true)),
		"hit_event": bool(pezzo.get("hitEvent", false)),
		"droppable": bool(pezzo.get("droppable", false)),
		"playfield": true,
	}


## Pezzo «rubber» (formato JSON dei pezzi) → dati per MotoreVPX.forme_gomma.
static func _dati_gomma(pezzo: Dictionary, profilo := false, materiali: Dictionary = {}) -> Dictionary:
	var punti: Array = []
	for p in pezzo.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
		punti.append({
			"x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)),
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
		})
	return {
		"nome": str(pezzo.get("name", "")),
		"dragpoints": punti,
		"materiali": materiali,
		"material": str(pezzo.get("material", "")),
		"physics_material": str(pezzo.get("physics_material", "")),
		"overwrite_physics": bool(pezzo.get("overwrite_physics", true)),
		"elasticita": float(pezzo.get("elasticity", P.GOMMA_ELASTICITY)),
		"caduta_elasticita": float(pezzo.get("elasticity_falloff", P.GOMMA_ELASTICITY_FALLOFF)),
		"attrito": float(pezzo.get("friction", P.GOMMA_FRICTION)),
		"dispersione_gradi": float(pezzo.get("scatter", P.GOMMA_SCATTER)),
		"height": float(pezzo.get("height_top", P.GOMMA_HEIGHT_TOP)),
		"hit_height": float(pezzo.get("hit_height", P.GOMMA_HIT_HEIGHT)),
		"thickness": int(pezzo.get("thickness", P.GOMMA_THICKNESS)),
		"rot_x": float(pezzo.get("rot_x", 0.0)),
		"rot_y": float(pezzo.get("rot_y", 0.0)),
		"rot_z": float(pezzo.get("rot_z", 0.0)),
		"static_rendering": bool(pezzo.get("static_rendering", true)),
		"collidable": bool(pezzo.get("collidable", true)),
		"hit_event": bool(pezzo.get("hitEvent", false)),
		"playfield": true,
		"profilo_109": profilo,
	}


## Pezzo «ramp» (formato JSON dei pezzi) → dati per MotoreVPX.forme_rampa (stessi campi di
## tools/confronta_forme_vupiics.gd `_dati_rampa`: dragpoints x/y/z/liscio, materiali, valori fisici, altezze e
## larghezze, tipo, pareti, filo, playfield). Nel JSON del pezzo il diametro del filo si chiama `radius`
## (VUPIICS scrive FID(RADX)/`radius` nei dati; il nostro ponte lo chiama wire_diameter).
static func _dati_rampa(pezzo: Dictionary, profilo := false, materiali: Dictionary = {}) -> Dictionary:
	var punti: Array = []
	for p in pezzo.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
		punti.append({
			"x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)),
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
		})
	return {
		"nome": str(pezzo.get("name", "")),
		"dragpoints": punti,
		"materiali": materiali,
		"material": str(pezzo.get("material", "")),
		"physics_material": str(pezzo.get("physics_material", "")),
		"overwrite_physics": bool(pezzo.get("overwrite_physics", true)),
		"elasticita": float(pezzo.get("elasticity", P.RAMPA_ELASTICITY)),
		"attrito": float(pezzo.get("friction", P.RAMPA_FRICTION)),
		"dispersione_gradi": float(pezzo.get("scatter", P.RAMPA_SCATTER)),
		"threshold": float(pezzo.get("threshold", P.RAMPA_THRESHOLD)),
		"height_bottom": float(pezzo.get("height_bottom", P.RAMPA_HEIGHT_BOTTOM)),
		"height_top": float(pezzo.get("height_top", P.RAMPA_HEIGHT_TOP)),
		"width_bottom": float(pezzo.get("width_bottom", P.RAMPA_WIDTH_BOTTOM)),
		"width_top": float(pezzo.get("width_top", P.RAMPA_WIDTH_TOP)),
		"type": int(pezzo.get("type", P.RAMPA_TIPO_PIATTA)),
		"left_wall_height": float(pezzo.get("left_wall_height", P.RAMPA_LEFT_WALL_HEIGHT)),
		"right_wall_height": float(pezzo.get("right_wall_height", P.RAMPA_RIGHT_WALL_HEIGHT)),
		"wire_diameter": float(pezzo.get("radius", P.RAMPA_WIRE_DIAMETER)),
		"wire_distance_x": float(pezzo.get("wire_distance_x", P.RAMPA_WIRE_DISTANCE_X)),
		"wire_distance_y": float(pezzo.get("wire_distance_y", P.RAMPA_WIRE_DISTANCE_Y)),
		"collidable": bool(pezzo.get("collidable", true)),
		"hit_event": bool(pezzo.get("hitEvent", false)),
		"playfield": true,
		"profilo_109": profilo,
	}


## E11b: le proprieta' di una Surface per `elementi` (stessi nomi di IWall, vpinball_script_api.inc:393-432).
static func _elemento_superficie(p: Dictionary) -> Dictionary:
	return {"nome": str(p["name"]), "tipo": "superficie", "proprieta": {
		"Name": str(p["name"]), "Collidable": bool(p.get("collidable", true)),
		"IsDropped": false, "CanDrop": bool(p.get("droppable", false)),
		"HasHitEvent": bool(p.get("hitEvent", false)), "Threshold": float(p.get("threshold", P.MURO_THRESHOLD)),
		"Elasticity": float(p.get("elasticity", P.MURO_ELASTICITY)),
		"Friction": float(p.get("friction", P.MURO_FRICTION)),
		"Scatter": float(p.get("scatter", P.MURO_SCATTER)),
		"HeightBottom": float(p.get("height_bottom", 0.0)), "HeightTop": float(p.get("height_top", P.MURO_HEIGHT_TOP))}}


static func _v2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Dictionary:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO
