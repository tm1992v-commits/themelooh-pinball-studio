# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Schede dei pezzi del Pinball Editor 2D (v0.1, 23/11/2026): per ogni tipo di pezzo del motore dice in quale lista
## nasce un pezzo nuovo. L'editor costruisce libreria e pannello delle proprietà SOLO da qui: un pezzo nuovo del motore
## si aggiunge con una scheda, senza toccare l'editor.
class_name SchedeEditor

## Tipi di campo: "num" (decimale), "int", "bool", "testo", "scelta" (opzioni), "vec" (x, y in mm), "angolo" (gradi a
## video, radianti nel file), "colore".
const TIPI := {
	"bumper": {"nome": "Bumper", "categoria": "Base", "colore": Color(1.0, 0.45, 0.35),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "raggio", "nome": "Raggio", "tipo": "num", "unita": "mm", "min": 8.0, "max": 80.0},
			# v0.19: collisione ovale e fisica per pezzo (elementi da immagine: zucca, astronave…)
			{"k": "raggio_y", "nome": "Collisione ovale: raggio in altezza (solo motore dell'editor; in VUPIICS il bumper è un cerchio)", "tipo": "num", "unita": "mm", "min": 8.0, "max": 80.0, "pred_da": "raggio"},
			{"k": "angolo_coll", "nome": "Collisione ovale: rotazione (solo motore dell'editor)", "tipo": "angolo", "unita": "°", "pro": true, "pred": 0.0},
			{"k": "forza", "nome": "Forza con cui respinge (mm/s; se manca vale Force 15 di VUPIICS)", "tipo": "num", "unita": "mm/s", "min": 200.0, "max": 1600.0, "pred": 760.0},
			# E12 (Passo 5, difetto 6): il Bumper di VUPIICS non ha elasticita': questo campo vale SOLO per il motore
			# dell'editor (tavolo_fisico.gd). Il motore VPX usa i campi qui sotto (Settings_properties.inl 945-962).
			{"k": "rimbalzo", "nome": "Rimbalzo (solo motore dell'editor; in VUPIICS il bumper non ha elasticità)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.85},
			{"k": "threshold", "nome": "Soglia del colpo (VUPIICS Threshold 1)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 1.0},
			{"k": "scatter", "nome": "Dispersione (VUPIICS Scatter 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "height_scale", "nome": "Altezza del cilindro d'urto (VUPIICS HeightScale)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 90.0},
			{"k": "collidable", "nome": "Solido (Collidable)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "hit_event", "nome": "Manda l'evento d'urto (HasHitEvent)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "zona", "nome": "Zona (per le regole)", "tipo": "testo", "pro": true},
		],
		"nuovo": {"raggio": 26.0, "zona": "bumper"}},
	"bersagli": {"nome": "Bersaglio", "categoria": "Bersagli", "colore": Color(1.0, 0.85, 0.3),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Rotazione", "tipo": "angolo", "unita": "°"},
			{"k": "dim", "nome": "Larghezza e spessore", "tipo": "vec", "unita": "mm"},
			{"k": "abbattibile", "nome": "Si abbatte (cade quando colpito)", "tipo": "bool"},
			# E12 (difetto 5): il predefinito di VUPIICS del bersaglio è Elasticity 0,35 (Settings_properties.inl 1091)
			{"k": "rimbalzo", "nome": "Rimbalzo (0-1)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.35},
			# E12 (Passo 5): gli altri campi dell'HitTarget di VUPIICS (Settings_properties.inl 1072-1097)
			{"k": "elasticity_falloff", "nome": "Calo elasticità (VUPIICS 0,5)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.5},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,2)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.2},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 5)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 5.0},
			{"k": "threshold", "nome": "Soglia del colpo (VUPIICS HitThreshold 2)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 2.0},
			{"k": "drop_speed", "nome": "Velocità di caduta (DropSpeed 0,2)", "tipo": "num", "min": 0.01, "max": 5.0, "pro": true, "pred": 0.2},
			{"k": "raise_delay", "nome": "Attesa prima di risalire (RaiseDelay, ms)", "tipo": "int", "min": 0, "max": 10000, "pro": true, "pred": 100},
			{"k": "legacy_mode", "nome": "Modo legacy (LegacyMode)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "hitEvent", "nome": "Manda l'evento d'urto (HitEvent)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "collidable", "nome": "Solido (Collidable)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "is_dropped", "nome": "Abbattuto all'inizio (IsDropped)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "visible", "nome": "Visibile (se invisibile NON cade)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "size_y", "nome": "Spessore d'urto Y (VUPIICS ScaleY)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 200.0, "pro": true, "pred": 32.0},
			{"k": "size_z", "nome": "Altezza d'urto Z (VUPIICS ScaleZ)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 200.0, "pro": true, "pred": 32.0},
			{"k": "position_z", "nome": "Quota del pezzo (VUPIICS Position_Z)", "tipo": "num", "unita": "VPU", "pro": true, "pred": 0.0},
			{"k": "target_type", "nome": "Tipo di bersaglio (TargetType)", "tipo": "scelta",
				"opzioni": ["come «Si abbatte» (sopra)", "DropTargetBeveled", "DropTargetSimple", "HitTargetRound", "HitTargetRectangle",
					"HitFatTargetRectangle", "HitFatTargetSquare", "DropTargetFlatSimple", "HitFatTargetSlim", "HitTargetSlim"],
				"valori": [-1, 1, 2, 3, 4, 5, 6, 7, 8, 9], "pro": true, "pred": -1},
			{"k": "physics_material", "nome": "Materiale fisico (vuoto = nessuno)", "tipo": "testo", "pro": true, "pred": ""},
			{"k": "overwrite_physics", "nome": "Usa i valori fisici del pezzo (non il materiale)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "molla", "nome": "A molla (rilancia la pallina)", "tipo": "bool"},
			{"k": "molla_verso", "nome": "Molla: punto verso cui rilancia", "tipo": "vec", "unita": "mm", "pro": true},
			{"k": "gruppo", "nome": "Gruppo", "tipo": "testo"},
		],
		"nuovo": {"angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": false, "molla": false, "molla_verso": Vector2(317, 300), "gruppo": "gruppo_1"}},
	"buche": {"nome": "Buca", "categoria": "Buche", "colore": Color(0.5, 0.5, 0.6),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "raggio", "nome": "Raggio", "tipo": "num", "unita": "mm", "min": 10.0, "max": 25.0},
			{"k": "tipo", "nome": "Cosa fa", "tipo": "scelta", "opzioni": ["la tiene e la rimanda fuori", "la manda in un altro punto (anche su un piano rialzato)", "CANNONE: la tiene, la canna ruota, il tasto di lancio la spara", "SCARICO: la pallina è persa (fondo chiuso, come VPX)"], "valori": ["tiene", "passaggio", "cannone", "scarico"], "ricostruisci": true},
			# v0.31: cannone spara-pallina
			{"k": "angolo_a", "nome": "Cannone: la canna ruota da (angolo)", "tipo": "angolo", "unita": "°", "solo_se_valore": ["tipo", "cannone"]},
			{"k": "angolo_b", "nome": "Cannone: fino a (angolo)", "tipo": "angolo", "unita": "°", "solo_se_valore": ["tipo", "cannone"]},
			{"k": "periodo", "nome": "Cannone: secondi per un giro avanti e indietro", "tipo": "num", "unita": "s", "min": 1.0, "max": 20.0, "solo_se_valore": ["tipo", "cannone"]},
			{"k": "canna", "nome": "Cannone: lunghezza della canna (solo disegno)", "tipo": "num", "unita": "mm", "min": 15.0, "max": 80.0, "solo_se_valore": ["tipo", "cannone"]},
			{"k": "uscita", "nome": "Dove riappare la pallina", "tipo": "vec", "unita": "mm", "solo_se_valore": ["tipo", "passaggio"]},
			{"k": "tempo", "nome": "Tempo di attesa (cannone: spara da solo dopo questo tempo)", "tipo": "num", "unita": "s", "min": 0.2, "max": 12.0},
			{"k": "uscita_dir", "nome": "Direzione d'uscita", "tipo": "vec", "pro": true},
			{"k": "uscita_vel", "nome": "Velocità d'uscita", "tipo": "num", "unita": "mm/s", "min": 200.0, "max": 2000.0},
			# E12 (Passo 5): campi del Kicker di VUPIICS (Settings_properties.inl 1099-1112)
			{"k": "hit_height", "nome": "Altezza d'urto (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 35.0},
			{"k": "hit_accuracy", "nome": "Precisione di cattura (HitAccuracy 0,5)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.5},
			{"k": "legacy", "nome": "Modo legacy (Legacy)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "enabled", "nome": "Accesa (Enabled)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "scatter", "nome": "Dispersione del calcio (VUPIICS Scatter 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "kicker_type", "nome": "Tipo (KickerType, solo disegno)", "tipo": "scelta",
				"opzioni": ["KickerInvisible", "KickerHole", "KickerCup", "KickerHoleSimple", "KickerWilliams", "KickerGottlieb", "KickerCup2"],
				"valori": [0, 1, 2, 3, 4, 5, 6], "pro": true, "pred": 1},
		],
		"nuovo": {"raggio": 14.0, "tipo": "tiene", "tempo": 1.0, "uscita_dir": Vector2(0, 1), "uscita_vel": 650.0, "uscita": Vector2(317, 300)}},
	"spinner": {"nome": "Spinner", "categoria": "Base", "colore": Color(0.6, 0.9, 1.0),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Rotazione", "tipo": "angolo", "unita": "°"},
			{"k": "larghezza", "nome": "Larghezza", "tipo": "num", "unita": "mm", "min": 20.0, "max": 60.0},
			# E12 (Passo 5): campi dello Spinner di VUPIICS (Settings_properties.inl 1279-1293)
			{"k": "height", "nome": "Altezza dell'asse (VUPIICS Height 60)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 60.0},
			{"k": "angle_min", "nome": "Angolo minimo (gradi; = massimo: libero)", "tipo": "num", "unita": "°", "min": -180.0, "max": 180.0, "pro": true, "pred": 0.0},
			{"k": "angle_max", "nome": "Angolo massimo (gradi; = minimo: libero)", "tipo": "num", "unita": "°", "min": -180.0, "max": 180.0, "pro": true, "pred": 0.0},
			{"k": "damping", "nome": "Smorzamento (VUPIICS AntiFriction 0,9879)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.9879},
			{"k": "elasticity", "nome": "Elasticità ai fine corsa (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3},
			{"k": "show_bracket", "nome": "Mostra le staffe (fisica: due cerchi)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "visible", "nome": "Visibile", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"angolo": 0.0, "larghezza": 38.0}},
	# v0.7: cancelletto a senso unico (la freccia nell'editor dice il verso in cui la pallina passa)
	"cancelli": {"nome": "Cancelletto (la pallina passa in un verso solo)", "breve": "Cancello", "categoria": "Base", "colore": Color(0.85, 0.85, 0.95),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Rotazione (la freccia = verso in cui passa)", "tipo": "angolo", "unita": "°"},
			{"k": "larghezza", "nome": "Larghezza", "tipo": "num", "unita": "mm", "min": 30.0, "max": 90.0},
			# E12 (20/12/2026, Passo 3): campi del Gate di VUPIICS (predefiniti Settings_properties.inl 1052-1069).
			# angle_min/angle_max stanno in RADIANTI nel file (tipo «angolo»: a video gradi).
			{"k": "height", "nome": "Altezza del perno (VUPIICS Height)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 50.0},
			{"k": "type", "nome": "Tipo di cancello (GateType)", "tipo": "scelta", "opzioni": ["filo (GateWireW)", "filo rettangolare (GateWireRectangle)", "lastra (GatePlate)", "lastra lunga (GateLongPlate)"], "valori": [1, 2, 3, 4], "pro": true, "pred": 1},
			{"k": "angle_min", "nome": "Angolo di chiusura (VUPIICS AngleMin)", "tipo": "angolo", "pro": true, "pred": 0.0},
			{"k": "angle_max", "nome": "Angolo di apertura (VUPIICS AngleMax)", "tipo": "angolo", "pro": true, "pred": 1.5707963705062866},
			{"k": "two_way", "nome": "A due sensi (TwoWay)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "damping", "nome": "Smorzamento (VUPIICS AntiFriction 0,985)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.985},
			{"k": "gravity_factor", "nome": "Gravità (VUPIICS GravityFactor 0,25)", "tipo": "num", "min": 0.0, "max": 2.0, "pro": true, "pred": 0.25},
			{"k": "elasticity", "nome": "Elasticità (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,02)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.02},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "show_bracket", "nome": "Mostra le staffe (solo profilo 10.8)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "collidable", "nome": "Solido (Collidable)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"angolo": 0.0, "larghezza": 46.0}},
	"sensori": {"nome": "Sensore (conta la pallina che passa)", "breve": "Sensore", "categoria": "Base", "colore": Color(0.4, 1.0, 0.5),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "dim", "nome": "Larghezza e spessore", "tipo": "vec", "unita": "mm"},
			{"k": "dir", "nome": "Verso che conta", "tipo": "vec", "pro": true},
			{"k": "gruppo", "nome": "Gruppo (corsie dello stesso gruppo = cambio corsia)", "tipo": "testo"},
			# E12 (Passo 5): campi del Trigger di VUPIICS (Settings_properties.inl 1375-1390)
			{"k": "shape", "nome": "Forma (TriggerShape)", "tipo": "scelta",
				"opzioni": ["nessuno (TriggerNone)", "filo A (TriggerWireA)", "stella: cerchio (TriggerStar)", "filo B (TriggerWireB)",
					"cerchio (TriggerButton)", "filo C (TriggerWireC)", "filo D (TriggerWireD)", "Inder (TriggerInder)"],
				"valori": [0, 1, 2, 3, 4, 5, 6, 7], "pro": true, "pred": 1},
			{"k": "radius", "nome": "Raggio (solo forme a cerchio: Star/Button)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 25.0},
			{"k": "hit_height", "nome": "Altezza d'urto (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 50.0},
			{"k": "rotation", "nome": "Rotazione (gradi, solo disegno)", "tipo": "num", "unita": "°", "min": -360.0, "max": 360.0, "pro": true, "pred": 0.0},
			{"k": "enabled", "nome": "Acceso (Enabled)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"dim": Vector2(36, 8), "dir": Vector2(0, 1), "gruppo": ""}},
	"elastici": {"nome": "Paletto di gomma", "breve": "Paletto", "categoria": "Base", "colore": Color(0.85, 0.85, 0.85),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "raggio", "nome": "Raggio", "tipo": "num", "unita": "mm", "min": 3.0, "max": 20.0},
			# E12 (Passo 2): campi fisici del Rubber di VUPIICS (predefiniti 0,8 / 0,3 / 0,6 / 5° / 25 / 8 VPU)
			{"k": "elasticity", "nome": "Elasticità (VUPIICS 0,8)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.8},
			{"k": "elasticity_falloff", "nome": "Calo elasticità (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,6)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.6},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 5)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 5.0},
			{"k": "hit_height", "nome": "Altezza d'urto sopra il livello (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 200.0, "pro": true, "pred": 25.0},
			{"k": "thickness", "nome": "Spessore del tubo (VUPIICS Thickness)", "tipo": "int", "unita": "VPU", "min": 1, "max": 100, "pro": true, "pred": 8},
			{"k": "rot_x", "nome": "Rotazione X (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0},
			{"k": "rot_y", "nome": "Rotazione Y (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0},
			{"k": "rot_z", "nome": "Rotazione Z (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0},
			{"k": "hitEvent", "nome": "Manda l'evento d'urto (l'editor manda «elastico»)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "physics_material", "nome": "Materiale fisico (vuoto = nessuno)", "tipo": "testo", "pro": true, "pred": ""},
			{"k": "overwrite_physics", "nome": "Usa i valori fisici del pezzo (non il materiale)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"raggio": 6.0}},
	"kickback": {"nome": "Kickback", "categoria": "Speciali", "colore": Color(1.0, 0.5, 0.2),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "dim", "nome": "Larghezza e spessore", "tipo": "vec", "unita": "mm"},
			# E12 (Passo 5): il kickback e' un Kicker di VUPIICS (Settings_properties.inl 1099-1112)
			{"k": "hit_height", "nome": "Altezza d'urto (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 35.0},
			{"k": "hit_accuracy", "nome": "Precisione di cattura (HitAccuracy 0,5)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.5},
			{"k": "legacy", "nome": "Modo legacy (Legacy)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "enabled", "nome": "Acceso (Enabled)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "scatter", "nome": "Dispersione del calcio (VUPIICS Scatter 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "kicker_type", "nome": "Tipo (KickerType, solo disegno)", "tipo": "scelta",
				"opzioni": ["KickerInvisible", "KickerHole", "KickerCup", "KickerHoleSimple", "KickerWilliams", "KickerGottlieb", "KickerCup2"],
				"valori": [0, 1, 2, 3, 4, 5, 6], "pro": true, "pred": 1},
		],
		"nuovo": {"dim": Vector2(40, 12)}},
	"campi": {"nome": "Pozzo / magnete", "breve": "Pozzo", "categoria": "Speciali", "colore": Color(0.75, 0.4, 1.0),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "tipo", "nome": "Tipo", "tipo": "scelta", "opzioni": ["pozzo", "magnete", "attira", "gira"]},
			{"k": "raggio", "nome": "Raggio d'azione", "tipo": "num", "unita": "mm", "min": 20.0, "max": 150.0},
			{"k": "forza", "nome": "Forza", "tipo": "num", "min": 500.0, "max": 8000.0, "pro": true},
			{"k": "acceso", "nome": "Acceso dall'inizio", "tipo": "bool"},
			# v0.35: «attira» = magnete come quelli dei tavoli VPX (forza come in VPX, acceso da un sensore per qualche secondo)
			{"k": "forza_vpx", "nome": "Attira: forza (come in VPX, es. 3-5)", "tipo": "num", "min": 0.0, "max": 30.0, "pro": true, "pred": 3.0},
			{"k": "acceso_per", "nome": "Attira: resta acceso dopo il sensore (s, 0 = finché non lo spegne una regola)", "tipo": "num", "unita": "s", "min": 0.0, "max": 30.0, "pro": true, "pred": 0.0},
			{"k": "hit_height", "nome": "Altezza del Trigger cerchio (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 50.0},
		],
		"nuovo": {"tipo": "pozzo", "raggio": 60.0, "forza": 2400.0, "acceso": true}},
	# v0.31 (Color Domination Pinball, generici): TERRITORIO da conquistare (solo grafica e regole, NESSUNA collisione)
	"territori": {"nome": "Territorio da conquistare (zona del piano che si colora: nessuna collisione)", "breve": "Territorio", "categoria": "Conquista", "colore": Color(1.0, 0.3, 0.6),
		"campi": [
			{"k": "pos", "nome": "Centro", "tipo": "vec", "unita": "mm"},
			{"k": "dim", "nome": "Larghezza e altezza della zona", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Rotazione", "tipo": "angolo", "unita": "°"},
			{"k": "nome", "nome": "Nome (tabellone)", "tipo": "testo"},
			{"k": "luci", "nome": "Luci da accendere per conquistarlo", "tipo": "int", "min": 1, "max": 8},
			{"k": "tiri", "nome": "Tiri che lo dipingono (nomi dei pezzi, separati da virgole)", "tipo": "testo"},
			{"k": "pallina_sopra", "nome": "Si colora quando la pallina ci passa sopra", "tipo": "bool"},
		],
		"nuovo": {"dim": Vector2(90, 70), "angolo": 0.0, "nome": "Territorio", "luci": 3, "tiri": "", "pallina_sopra": true}},
	# v0.31: TORRETTA spara-vernice: ruota e spara la vernice sui territori; la pallina tocca SOLO il piede tondo
	"torrette": {"nome": "Torretta spara-vernice (ruota e spara sui territori; colpita, spara il tuo colore)", "breve": "Torretta", "categoria": "Conquista", "colore": Color(0.4, 0.85, 1.0),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "raggio", "nome": "Raggio del piede (l'unica parte che la pallina tocca)", "tipo": "num", "unita": "mm", "min": 6.0, "max": 30.0},
			{"k": "canna", "nome": "Lunghezza della canna (solo disegno)", "tipo": "num", "unita": "mm", "min": 10.0, "max": 60.0},
			{"k": "angolo_a", "nome": "Ruota da (angolo)", "tipo": "angolo", "unita": "°"},
			{"k": "angolo_b", "nome": "Ruota fino a (angolo)", "tipo": "angolo", "unita": "°"},
			{"k": "periodo", "nome": "Secondi per un giro avanti e indietro", "tipo": "num", "unita": "s", "min": 1.0, "max": 20.0},
			{"k": "cattura", "nome": "Secondi in cui spara il tuo colore dopo un colpo", "tipo": "num", "unita": "s", "min": 1.0, "max": 30.0},
			{"k": "forza", "nome": "Forza con cui respinge la pallina", "tipo": "num", "unita": "mm/s", "min": 0.0, "max": 1200.0, "pro": true},
			{"k": "aspetto_torretta", "nome": "Aspetto", "tipo": "scelta", "opzioni": ["torretta di metallo", "navetta (personaggio, come in Color Domination)"], "valori": ["torretta", "navetta"]},
			{"k": "dimensione", "nome": "Misura della navetta (solo disegno; l'immagine del pezzo ha la canna verso destra)", "tipo": "num", "unita": "mm", "min": 20.0, "max": 140.0},
			{"k": "territorio", "nome": "RAFFICA: territorio che colora tutto (nome del territorio)", "tipo": "testo"},
			{"k": "attiva_con", "nome": "RAFFICA: parte quando… (fila / missione_completa / corsie_complete / nome di un pezzo)", "tipo": "testo"},
			{"k": "durata_raffica", "nome": "RAFFICA: secondi in cui gira e spara", "tipo": "num", "unita": "s", "min": 1.0, "max": 10.0},
		],
		"nuovo": {"raggio": 13.0, "canna": 34.0, "angolo_a": -2.4, "angolo_b": -0.7, "periodo": 5.0, "cattura": 8.0, "forza": 420.0, "aspetto_torretta": "torretta", "dimensione": 44.0, "territorio": "", "attiva_con": "", "durata_raffica": 3.5}},
	"inserti": {"nome": "Luce sul piano", "breve": "Luce", "categoria": "Luci", "colore": Color(1.0, 1.0, 0.6),
		"campi": [
			{"k": "pos", "nome": "Posizione", "tipo": "vec", "unita": "mm"},
			{"k": "forma", "nome": "Forma", "tipo": "scelta", "opzioni": ["tondo", "freccia", "rettangolo", "rombo", "triangolo", "stella", "esagono"]},
			{"k": "dim", "nome": "Larghezza e lunghezza", "tipo": "vec", "unita": "mm"},
			{"k": "angolo_luce", "nome": "Verso (dove punta)", "tipo": "angolo", "unita": "°"},
			{"k": "colore", "nome": "Colore", "tipo": "colore"},
		],
		"nuovo": {"forma": "tondo", "dim": Vector2(20, 20), "angolo_luce": 0.0, "colore": Color(1.0, 0.8, 0.3)}},
	# pezzi fatti di punti (si spostano interi o punto per punto con le maniglie)
	"muri": {"nome": "Muro / guida", "breve": "Muro", "categoria": "Muri", "colore": Color(0.8, 0.82, 0.88), "punti": "controllo",
		"campi": [
			{"k": "tipo", "nome": "Materiale", "tipo": "scelta", "opzioni": ["metallo", "legno", "gomma"]},
			{"k": "chiuso", "nome": "Forma chiusa (blocco, isola, fionda)", "tipo": "bool"},
			{"k": "forza_fionda", "nome": "Forza dei tratti-fionda (mm/s, convenzione dell'editor: VUPIICS SlingshotForce è in VPU/VPT)", "tipo": "num", "unita": "mm/s", "min": 200.0, "max": 1500.0, "pro": true},
			{"k": "altezza", "nome": "Altezza (disegno)", "tipo": "num", "unita": "mm", "min": 5.0, "max": 60.0, "pro": true},
			{"k": "senso_unico", "nome": "Senso unico", "tipo": "bool", "pro": true},
			# E12 (20/12/2026, Passo 2): fisica del MURO (Surface) e della GOMMA (Rubber) di VUPIICS. Un muro di tipo
			# «gomma» diventa un Rubber: i campi con lo stesso nome hanno il predefinito del loro tipo (0,3/0,8 ecc.).
			{"k": "elasticity", "nome": "Elasticità (VUPIICS 0,3 muro / 0,8 gomma)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "elasticity_falloff", "nome": "Calo elasticità (VUPIICS 0 / 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.0, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,3 / 0,6)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.3, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 0 / 5)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "threshold", "nome": "Soglia dell'evento d'urto (VUPIICS 2)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 2.0, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "slingshot_threshold", "nome": "Soglia della fionda (VUPIICS 0)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 0.0, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "droppable", "nome": "Può essere abbassato (Droppable)", "tipo": "bool", "pro": true, "pred": false, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "is_bottom_solid", "nome": "Solido anche sotto (IsBottomSolid)", "tipo": "bool", "pro": true, "pred": false, "solo_se_non_valore": ["tipo", "gomma"]},
			{"k": "elasticity", "nome": "Elasticità della gomma (VUPIICS 0,8)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.8, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "elasticity_falloff", "nome": "Calo elasticità della gomma (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "friction", "nome": "Attrito della gomma (VUPIICS 0,6)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.6, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "scatter", "nome": "Dispersione della gomma (VUPIICS 5)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 5.0, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "hit_height", "nome": "Altezza d'urto sopra il livello (VUPIICS HitHeight)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 200.0, "pro": true, "pred": 25.0, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "thickness", "nome": "Spessore del tubo (VUPIICS Thickness)", "tipo": "int", "unita": "VPU", "min": 1, "max": 100, "pro": true, "pred": 8, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "rot_x", "nome": "Rotazione X (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "rot_y", "nome": "Rotazione Y (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "rot_z", "nome": "Rotazione Z (solo disegno)", "tipo": "angolo", "pro": true, "pred": 0.0, "solo_se_valore": ["tipo", "gomma"]},
			{"k": "hitEvent", "nome": "Manda l'evento d'urto (VUPIICS HitEvent)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "physics_material", "nome": "Materiale fisico (vuoto = nessuno)", "tipo": "testo", "pro": true, "pred": ""},
			{"k": "overwrite_physics", "nome": "Usa i valori fisici del pezzo (non il materiale)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"tipo": "metallo", "altezza": 25.0, "senso_unico": false, "chiuso": false, "forza_fionda": 680.0}},
	"fionde": {"nome": "Fionda (molla)", "breve": "Fionda", "categoria": "Base", "colore": Color(1.0, 0.6, 0.8), "punti": "punti",
		"campi": [],
		# triangolo come la fionda sinistra di Space, intorno al punto cliccato (lato attivo = dal 1° al 3° punto)
		"nuovo": {"punti_rel": [Vector2(-16, -78), Vector2(-21, 23), Vector2(36, 55)]}},
	"palette": {"nome": "Paletta", "breve": "Paletta", "categoria": "Base", "colore": Color(1.0, 1.0, 1.0), "punto": "perno",
		"campi": [
			{"k": "perno", "nome": "Perno", "tipo": "vec", "unita": "mm"},
			{"k": "lunghezza", "nome": "Lunghezza (mm; vince «Lunghezza VPU» se scritta)", "tipo": "num", "unita": "mm", "min": 40.0, "max": 100.0},
			{"k": "verso", "nome": "Lato", "tipo": "scelta", "opzioni": ["sinistra (punta a destra)", "destra (punta a sinistra)"], "valori": [1.0, -1.0]},
			{"k": "comando", "nome": "Si muove col tasto", "tipo": "scelta", "opzioni": ["paletta sinistra", "paletta destra"], "valori": ["paletta_sx", "paletta_dx"]},
			# E12 (Passo 4): tutti i campi fisici del Flipper di VUPIICS (Settings_properties.inl 1022-1046). Angoli in
			# GRADI come nel JSON di VUPIICS (121 / 70; per la paletta di destra negativi: -121 / -70). Predefiniti di VUPIICS.
			{"k": "start_angle", "nome": "Angolo di riposo (VUPIICS StartAngle; destra: negativo)", "tipo": "num", "unita": "°", "min": -180.0, "max": 180.0, "pro": true, "pred": 121.0},
			{"k": "end_angle", "nome": "Angolo di alzata (VUPIICS EndAngle; destra: negativo)", "tipo": "num", "unita": "°", "min": -180.0, "max": 180.0, "pro": true, "pred": 70.0},
			{"k": "base_radius", "nome": "Raggio del perno (VUPIICS BaseRadius)", "tipo": "num", "unita": "VPU", "min": 0.5, "max": 200.0, "pro": true, "pred": 21.5},
			{"k": "end_radius", "nome": "Raggio della punta (VUPIICS EndRadius)", "tipo": "num", "unita": "VPU", "min": 0.5, "max": 200.0, "pro": true, "pred": 13.0},
			{"k": "flipper_radius_max", "nome": "Lunghezza VPU (FlipperRadiusMax; vince su «Lunghezza»)", "tipo": "num", "unita": "VPU", "min": 5.0, "max": 500.0, "pro": true, "pred": 130.0},
			{"k": "flipper_radius_min", "nome": "Lunghezza minima a difficoltà 1 (FlipperRadiusMin)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 0.0},
			{"k": "mass", "nome": "Massa (VUPIICS Mass 1)", "tipo": "num", "min": 0.05, "max": 10.0, "pro": true, "pred": 1.0},
			{"k": "strength", "nome": "Forza della bobina (Strength 2200)", "tipo": "num", "min": 0.0, "max": 10000.0, "pro": true, "pred": 2200.0},
			{"k": "return", "nome": "Ritorno a riposo (ReturnStrength 0,058)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.058},
			{"k": "ramp_up", "nome": "Salita della bobina (RampUp 3)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 3.0},
			{"k": "torque_damping", "nome": "Smorzamento a fine corsa (EOSTorque 0,75)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.75},
			{"k": "torque_damping_angle", "nome": "Angolo di fine corsa (EOSTorqueAngle 6)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 6.0},
			{"k": "elasticity", "nome": "Elasticità (VUPIICS 0,8)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.8},
			{"k": "elasticity_falloff", "nome": "Calo elasticità (VUPIICS 0,43)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.43},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,6)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.6},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "height", "nome": "Altezza (VUPIICS Height 50)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 50.0},
			{"k": "enabled", "nome": "Accesa (Enabled)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "override_physics", "nome": "Usa insieme fisica globale (0..8)", "tipo": "int", "min": 0, "max": 8, "pro": true, "pred": 0},
		],
		"nuovo": {"verso": 1.0, "lunghezza": 60.0, "comando": "paletta_sx"}},
	"porte": {"nome": "Porta o barra mobile (si apre quando decidi tu: missioni, lancio, pallina da un lato, colpo)", "breve": "Porta/barra", "categoria": "Speciali", "colore": Color(0.9, 0.5, 0.5), "punti": "punti",
		"campi": [
			{"k": "stile", "nome": "Aspetto", "tipo": "scelta", "opzioni": ["porta (sparisce quando è aperta)", "barra mobile (ruota sulla cerniera)"], "valori": ["porta", "barra"]},
			{"k": "apre_con", "nome": "QUANDO si apre", "tipo": "scelta",
				"opzioni": ["solo con le missioni (azioni apri/chiudi porta)", "al LANCIO della pallina", "quando la PALLINA arriva dal lato scelto", "quando colpisci un PEZZO (nome sotto)"],
				"valori": ["missioni", "lancio", "pallina", "colpo"]},
			{"k": "lato_pallina", "nome": "Si apre per la pallina che arriva da (guardando dal pallino verde al rosso)", "tipo": "scelta", "opzioni": ["sinistra", "destra", "tutti e due i lati"], "valori": ["sinistra", "destra", "tutti"]},
			{"k": "pezzo", "nome": "Pezzo da colpire per aprirla (nome)", "tipo": "testo"},
			{"k": "tempo_aperta", "nome": "Secondi in cui resta aperta (poi si richiude da sola)", "tipo": "num", "unita": "s", "min": 0.3, "max": 30.0},
			{"k": "cerniera", "nome": "Cerniera (barra): da che parte è fissata", "tipo": "scelta", "opzioni": ["al primo punto (verde)", "all'ultimo punto (rosso)"], "valori": ["inizio", "fine"]},
			{"k": "verso_apertura", "nome": "Verso in cui si apre (barra; guardando dal verde al rosso)", "tipo": "scelta", "opzioni": ["verso sinistra", "verso destra"], "valori": ["sinistra", "destra"]},
			{"k": "angolo_apertura", "nome": "Quanto si apre (barra)", "tipo": "num", "unita": "°", "min": 20.0, "max": 120.0},
			{"k": "aperta", "nome": "Aperta all'inizio", "tipo": "bool"},
		],
		"nuovo": {"punti_rel": [Vector2(-25, 0), Vector2(25, 0)], "aperta": false, "stile": "porta", "apre_con": "missioni", "lato_pallina": "sinistra",
			"pezzo": "", "tempo_aperta": 1.5, "cerniera": "inizio", "verso_apertura": "sinistra", "angolo_apertura": 75.0}},
	# v0.17.2: PALLINA PRIGIONIERA (captive): canale, fermo e bersaglio in fondo li costruisce l'editor
	"captive": {"nome": "Pallina prigioniera (captive): la colpisci e lei colpisce il bersaglio in fondo al canale", "breve": "Prigioniera", "categoria": "Speciali", "colore": Color(0.85, 0.72, 0.4), "punto": "casa",
		"campi": [
			{"k": "casa", "nome": "Posizione della pallina", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Verso del canale", "tipo": "angolo", "unita": "°"},
			{"k": "corsa", "nome": "Lunghezza del canale", "tipo": "num", "unita": "mm", "min": 40.0, "max": 200.0},
			{"k": "nome", "nome": "Nome", "tipo": "testo"},
		],
		"nuovo": {"angolo": 0.0, "corsa": 90.0, "nome": ""}},
	# v0.15: DEVIATORE SUL PIANO (lama che ruota sul perno tra due posizioni)
	"lame": {"nome": "Deviatore sul piano (lama)", "breve": "Deviatore", "categoria": "Speciali", "colore": Color(0.8, 0.82, 0.9), "punto": "perno",
		"campi": [
			{"k": "perno", "nome": "Perno", "tipo": "vec", "unita": "mm"},
			{"k": "lunghezza", "nome": "Lunghezza", "tipo": "num", "unita": "mm", "min": 25.0, "max": 120.0},
			{"k": "angolo_a", "nome": "Posizione A (verso)", "tipo": "angolo", "unita": "°"},
			{"k": "angolo_b", "nome": "Posizione B (verso)", "tipo": "angolo", "unita": "°"},
			{"k": "posizione", "nome": "All'inizio è in", "tipo": "scelta", "opzioni": ["posizione A", "posizione B"], "valori": ["a", "b"]},
			{"k": "cambia", "nome": "Cambia lato", "tipo": "scelta", "opzioni": ["a ogni colpo della pallina", "solo con le missioni"], "valori": ["colpo", "missioni"]},
		],
		"nuovo": {"lunghezza": 55.0, "angolo_a": 1.0472, "angolo_b": 2.0944, "posizione": "a", "cambia": "colpo"}},
	"nastri": {"nome": "Nastro (corsia o rampa larga, personalizzabile)", "breve": "Nastro", "categoria": "Rampe", "colore": Color(0.25, 0.55, 1.0), "punti": "controllo",
		"campi": [
			{"k": "nome", "nome": "Nome", "tipo": "testo"},
			{"k": "colore", "nome": "Colore", "tipo": "colore"},
			{"k": "aspetto", "nome": "Aspetto", "tipo": "scelta", "opzioni": ["effetto 3D (ombre e fianchi)", "piatto"], "valori": ["3d", "piatto"]},
			{"k": "pareti_sx", "nome": "Parete a sinistra", "tipo": "bool"},
			{"k": "pareti_dx", "nome": "Parete a destra", "tipo": "bool"},
			{"k": "altezza_pareti", "nome": "Altezza delle pareti (disegno)", "tipo": "num", "unita": "mm", "min": 5.0, "max": 60.0},
			{"k": "frecce", "nome": "Frecce sul fondo", "tipo": "bool"},
			{"k": "materiale", "nome": "Materiale delle pareti", "tipo": "scelta", "opzioni": ["metallo", "gomma", "legno"], "pro": true},
			{"k": "stile", "nome": "Se sollevato: tipo", "tipo": "scelta", "opzioni": ["rampa di plastica", "binario a fili"], "valori": ["", "filo"], "pro": true},
			# E12 (Passo 3): se il nastro è sollevato diventa un Ramp di VUPIICS con questi campi (predefiniti 1229-1256)
			{"k": "type", "nome": "Se sollevato: tipo di rampa (VUPIICS RampType)", "tipo": "scelta", "opzioni": ["come «Se sollevato: tipo»", "4 fili (RampType4Wire)", "2 fili (RampType2Wire)", "3 fili sinistro (RampType3WireLeft)", "3 fili destro (RampType3WireRight)", "1 filo (RampType1Wire)"], "valori": [-1, 1, 2, 3, 4, 5], "pro": true, "pred": -1},
			{"k": "elasticity", "nome": "Elasticità della rampa (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3},
			{"k": "friction", "nome": "Attrito della rampa (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.3},
			{"k": "scatter", "nome": "Dispersione della rampa (VUPIICS 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "threshold", "nome": "Soglia dell'evento d'urto (VUPIICS 2)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 2.0},
			{"k": "radius", "nome": "Diametro del filo (VUPIICS WireDiameter)", "tipo": "num", "unita": "VPU", "min": 0.1, "max": 100.0, "pro": true, "pred": 8.0},
			{"k": "wire_distance_x", "nome": "Distanza dei fili X (VUPIICS 38)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 38.0},
			{"k": "wire_distance_y", "nome": "Distanza dei fili Y (VUPIICS 88)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 88.0},
			{"k": "collidable", "nome": "Solido (Collidable)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "hitEvent", "nome": "Manda l'evento d'urto (HitEvent)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "physics_material", "nome": "Materiale fisico (vuoto = nessuno)", "tipo": "testo", "pro": true, "pred": ""},
			{"k": "overwrite_physics", "nome": "Usa i valori fisici del pezzo (non il materiale)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"nome": "Nastro", "colore": Color(0.1, 0.45, 1.0), "aspetto": "3d", "pareti_sx": true, "pareti_dx": true, "altezza_pareti": 25.0, "frecce": false, "materiale": "metallo", "stile": ""}},
	# v0.6: immagine libera sul piano (pianeti, scritte, loghi, frecce dipinte…): si sposta, ruota e ridimensiona come
	# gli altri pezzi; la pallina ci passa sopra (non tocca la fisica)
	"decorazioni": {"nome": "Immagine sul piano", "breve": "Immagine", "categoria": "Grafica", "colore": Color(0.6, 0.9, 0.6),
		"campi": [
			{"k": "pos", "nome": "Posizione (centro)", "tipo": "vec", "unita": "mm"},
			{"k": "dim", "nome": "Larghezza e altezza", "tipo": "vec", "unita": "mm"},
			{"k": "angolo", "nome": "Rotazione", "tipo": "angolo", "unita": "°"},
			{"k": "opacita", "nome": "Trasparenza (1 = piena)", "tipo": "num", "min": 0.05, "max": 1.0},
			{"k": "specchiata", "nome": "A specchio", "tipo": "bool"},
			{"k": "sopra", "nome": "Sopra i pezzi (altrimenti dipinta sul piano)", "tipo": "bool", "pro": true},
			# v0.18.1: GIOCATTOLO (immagine che si muove nel gioco)
			{"k": "sempre", "nome": "Giocattolo: movimento continuo", "tipo": "scelta", "opzioni": ["ferma", "gira piano", "ondeggia", "pulsa"], "valori": ["", "gira", "ondeggia", "pulsa"]},
			{"k": "reagisce", "nome": "Giocattolo: si muove quando…", "tipo": "scelta",
				"opzioni": ["(mai)", "bumper colpito", "fionda", "bersaglio", "imbocco della rampa", "rampa completata", "spinner", "buca", "pallina prigioniera", "corsia (sensore)", "missione: inizio", "missione completata", "multiball", "cattura (collezione)", "evoluzione", "pallina extra"],
				"valori": ["", "bumper", "fionda", "bersaglio", "rampa_entrata", "rampa", "spinner", "buca", "captive", "sensore", "missione_inizio", "missione_completa", "multiball", "cattura", "evoluzione", "pallina_extra"]},
			{"k": "reagisce_id", "nome": "…solo per il pezzo (nome, o più nomi separati da virgola; vuoto = tutti)", "tipo": "testo", "pro": true},
			{"k": "anim", "nome": "Giocattolo: come si muove", "tipo": "scelta", "opzioni": ["gira", "salta", "trema", "pulsa", "lampeggia", "ruota di un angolo", "si sposta", "appare per un momento"], "valori": ["gira", "salta", "trema", "pulsa", "lampeggia", "ruota", "sposta", "appare"]},
			# 0.37 (01/12, catalogo B3): GIRA/SPOSTA QUANDO… (es. un braccio che si alza, un globo che si gira)
			{"k": "muovi_angolo", "nome": "Ruota di un angolo: di quanto", "tipo": "angolo", "unita": "°"},
			{"k": "muovi_spost", "nome": "Si sposta: di quanto (destra, giù)", "tipo": "vec", "unita": "mm"},
			{"k": "muovi_perno", "nome": "Ruota di un angolo: perno (rispetto al centro)", "tipo": "vec", "unita": "mm", "pro": true},
			{"k": "muovi_tempo", "nome": "Tempo del movimento", "tipo": "num", "unita": "s", "min": 0.05, "max": 5.0},
			{"k": "muovi_ritardo", "nome": "Appare per un momento: dopo quanto (dal colpo)", "tipo": "num", "unita": "s", "min": 0.0, "max": 5.0, "pro": true},
			{"k": "gira_vel", "nome": "«Gira piano»: velocità (giri al secondo × 6,28)", "tipo": "num", "unita": "rad/s", "min": -20.0, "max": 20.0, "pro": true},
			{"k": "segue_paletta", "nome": "Segue la paletta (nome della paletta; vuoto = no)", "tipo": "testo", "pro": true},
			{"k": "muovi_resta", "nome": "Torna indietro dopo (0 = resta; il colpo dopo lo riporta)", "tipo": "num", "unita": "s", "min": 0.0, "max": 60.0},
		],
		"nuovo": {"dim": Vector2(100, 100), "angolo": 0.0, "opacita": 1.0, "specchiata": false, "sopra": false, "sempre": "", "reagisce": "", "anim": "salta", "muovi_angolo": 0.0, "muovi_spost": Vector2.ZERO, "muovi_perno": Vector2.ZERO, "muovi_tempo": 0.3, "muovi_resta": 0.0}},
	# v0.9: PIANO RIALZATO (mini-tavolo sopra il tavolo): si disegna la forma come un muro chiuso (o un clic = forma
	# pronta). I pezzi messi dentro vanno sul piano; rampe che finiscono dentro e buche che «mandano la pallina» dentro
	# lo raggiungono.
	"piani": {"nome": "Piano rialzato", "breve": "Piano", "categoria": "Rampe", "colore": Color(0.55, 0.35, 0.85), "punti": "controllo",
		"campi": [
			{"k": "nome", "nome": "Nome", "tipo": "testo"},
			{"k": "altezza", "nome": "Altezza dal tavolo", "tipo": "num", "unita": "mm", "min": 15.0, "max": 90.0},
			{"k": "bordo_aperto", "nome": "Bordo aperto (la pallina può cadere giù dal bordo)", "tipo": "bool"},
			{"k": "passa_sotto", "nome": "Sui pilastri (la pallina del tavolo ci passa sotto; di solito NO: ci sbatte contro)", "tipo": "bool"},
		],
		"nuovo": {"nome": "Piano", "altezza": 40.0, "bordo_aperto": false, "colore": Color(0.42, 0.22, 0.62), "chiuso": true}},
	"rampe": {"nome": "Rampa o binario (con altezza)", "breve": "Rampa", "categoria": "Rampe", "colore": Color(0.5, 0.7, 1.0), "punti": "punti",
		"campi": [
			{"k": "nome", "nome": "Nome", "tipo": "testo"},
			{"k": "stile", "nome": "Tipo", "tipo": "scelta", "opzioni": ["rampa di plastica", "binario a fili"], "valori": ["", "filo"]},
			{"k": "larghezza", "nome": "Larghezza delle pareti (mm; rampa da immagine: come il disegno)", "tipo": "num", "unita": "mm", "min": 34.0, "max": 160.0, "pred": 38.0},
			{"k": "solida", "nome": "Solida dove è bassa (la pallina del tavolo ci sbatte; spenta = ci passa sotto)", "tipo": "bool"},
			{"k": "colore", "nome": "Colore", "tipo": "colore", "sempre": true, "togli": true},
			{"k": "frecce", "nome": "Frecce sul fondo", "tipo": "bool"},
			{"k": "due_sensi", "nome": "Si prende anche dall'uscita (a terra)", "tipo": "bool", "pro": true},
			# E12 (20/12/2026, Passo 3): campi del Ramp di VUPIICS (predefiniti Settings_properties.inl 1229-1256)
			{"k": "type", "nome": "Tipo di rampa (VUPIICS RampType)", "tipo": "scelta", "opzioni": ["come il tipo semplice (sopra)", "4 fili (RampType4Wire)", "2 fili (RampType2Wire)", "3 fili sinistro (RampType3WireLeft)", "3 fili destro (RampType3WireRight)", "1 filo (RampType1Wire)"], "valori": [-1, 1, 2, 3, 4, 5], "pro": true, "pred": -1},
			{"k": "left_wall_height", "nome": "Altezza parete sinistra (VUPIICS)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 62.0},
			{"k": "right_wall_height", "nome": "Altezza parete destra (VUPIICS)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 62.0},
			{"k": "elasticity", "nome": "Elasticità (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 1.0, "pro": true, "pred": 0.3},
			{"k": "friction", "nome": "Attrito (VUPIICS 0,3)", "tipo": "num", "min": 0.0, "max": 10.0, "pro": true, "pred": 0.3},
			{"k": "scatter", "nome": "Dispersione (VUPIICS 0)", "tipo": "num", "unita": "°", "min": 0.0, "max": 90.0, "pro": true, "pred": 0.0},
			{"k": "threshold", "nome": "Soglia dell'evento d'urto (VUPIICS 2)", "tipo": "num", "min": 0.0, "max": 100.0, "pro": true, "pred": 2.0},
			{"k": "radius", "nome": "Diametro del filo (VUPIICS WireDiameter)", "tipo": "num", "unita": "VPU", "min": 0.1, "max": 100.0, "pro": true, "pred": 8.0},
			{"k": "wire_distance_x", "nome": "Distanza dei fili X (VUPIICS 38)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 300.0, "pro": true, "pred": 38.0},
			{"k": "wire_distance_y", "nome": "Distanza dei fili Y (VUPIICS 88)", "tipo": "num", "unita": "VPU", "min": 0.0, "max": 500.0, "pro": true, "pred": 88.0},
			{"k": "collidable", "nome": "Solido (Collidable)", "tipo": "bool", "pro": true, "pred": true},
			{"k": "hitEvent", "nome": "Manda l'evento d'urto (HitEvent)", "tipo": "bool", "pro": true, "pred": false},
			{"k": "physics_material", "nome": "Materiale fisico (vuoto = nessuno)", "tipo": "testo", "pro": true, "pred": ""},
			{"k": "overwrite_physics", "nome": "Usa i valori fisici del pezzo (non il materiale)", "tipo": "bool", "pro": true, "pred": true},
		],
		"nuovo": {"nome": "Rampa", "stile": "", "frecce": false}},
}

## (aggiunto sotto in TIPI con `TIPI_NASTRO`)
## Ordine della libreria (i tipi «senza_nuovo» si modificano ma non si aggiungono ancora: v0.1).
const ORDINE := ["bumper", "fionde", "palette", "spinner", "cancelli", "sensori", "elastici", "bersagli", "buche", "kickback", "campi", "inserti", "muri", "rampe", "nastri", "piani", "lame", "porte", "captive", "decorazioni", "territori", "torrette"]

static func scheda(chiave: String) -> Dictionary:
	return TIPI.get(chiave, {})

## v0.5 (24/11): campi dell'ASPETTO comuni a tutti i pezzi che il PittorePezzi disegna: piatto / effetto 3D / come il
## tavolo, e colore proprio. «sempre» = si mostrano anche se il pezzo non li ha ancora (valore: quello del tavolo).
const CAMPI_ASPETTO := [
	{"k": "aspetto", "nome": "Aspetto", "tipo": "scelta", "opzioni": ["come il tavolo", "effetto 3D (ombre e fianchi)", "piatto"], "valori": ["", "3d", "piatto"], "sempre": true},
	{"k": "colore", "nome": "Colore", "tipo": "colore", "sempre": true, "togli": true},
	{"k": "altezza_3d", "nome": "Altezza nel disegno 3D", "tipo": "num", "unita": "mm", "min": 2.0, "max": 120.0, "sempre": true, "non_muri": true},
	# v0.8: bordo / illuminazione del pezzo (colore e intensità compaiono solo se c'è un bordo)
	{"k": "bordo", "nome": "Bordo / luce", "tipo": "scelta", "opzioni": ["nessuno", "semplice (linea)", "rilievo 3D", "neon luminoso"], "valori": ["", "semplice", "rilievo", "neon"], "sempre": true, "ricostruisci": true},
	{"k": "colore_bordo", "nome": "Colore del bordo", "tipo": "colore", "sempre": true, "togli": true, "solo_se": "bordo"},
	{"k": "intensita_bordo", "nome": "Intensità del bordo (1 = normale)", "tipo": "num", "min": 0.2, "max": 3.0, "sempre": true, "solo_se": "bordo"},
]
const CAMPO_INTERNO := {"k": "colore_2", "nome": "Colore della plastica dentro", "tipo": "colore", "sempre": true, "togli": true}

## Tutti i campi del pezzo (quelli della scheda + aspetto e colore).
static func campi(chiave: String) -> Array:
	var c: Array = scheda(chiave).get("campi", []).duplicate()
	if chiave in PittorePezzi.TIPI:
		for f in CAMPI_ASPETTO:
			if not (chiave in ["muri", "piani"] and f.get("non_muri", false)):
				c.append(f)
		if chiave == "fionde":
			c.append(CAMPO_INTERNO)
		elif chiave == "bumper":
			var cs: Dictionary = CAMPO_INTERNO.duplicate()
			cs["nome"] = "Colore delle strisce"
			c.append(cs)
	return c

## Nome del campo «posizione» del pezzo ("" = pezzo fatto di punti).
static func campo_pos(chiave: String) -> String:
	var s := scheda(chiave)
	if s.has("punti"):
		return ""
	return str(s.get("punto", "pos"))

static func campo_punti(chiave: String) -> String:
	return str(scheda(chiave).get("punti", ""))
