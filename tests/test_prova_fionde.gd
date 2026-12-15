# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DELLE FIONDE (R14E/R14E2, 11-12/12/2026): le regole che servono alla prova dentro il gioco.
## 1) LE POSE «appare» si contano in FOTOGRAMMI DISEGNATI: almeno 3 per posa, coi ritardi relativi dello script, così una
##    posa da 20 ms non sparisce più quando il telefono salta o allunga un fotogramma (la molla della fionda destra).
## 2) I BERSAGLI delle fionde (FiondeProva): lati-fionda dei muri, lato sinistra/destra, zona da fotografare.
## 3) Gli ARGOMENTI: --prova_fionde arriva anche da user://argomenti.txt (sul telefono files/argomenti.txt) e SENZA
##    l'argomento il gioco non crea nessun nodo di prova (nessun costo per fotogramma).
## Avvio: godot --headless --path . res://tests/test_prova_fionde.tscn
extends Node

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

## Tavolo finto: a FiondeProva serve solo la descrizione (t.d).
class TavoloFinto extends Node:
	var d := {}

func _ready() -> void:
	_regola_tre_fotogrammi()
	_bersagli()
	_argomenti_dal_file()
	await _gioco_senza_argomento()
	print("==== FIONDE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

# ---------------------------------------------------------------- 1) la regola dei 3 fotogrammi disegnati
func _regola_tre_fotogrammi() -> void:
	# una posa come quelle delle fionde: muovi_tempo 20 ms, ritardo 0 → almeno 3 fotogrammi DISEGNATI (1, 2, 3)
	var posa := {"anim": "appare", "muovi_tempo": 0.02, "muovi_ritardo": 0.0}
	_prova("posa breve: almeno 3 fotogrammi disegnati", Vista2D.fotogrammi_posa(posa) >= Vista2D.FOTOGRAMMI_POSA, str(Vista2D.fotogrammi_posa(posa)))
	_prova("posa breve: visibile ai fotogrammi disegnati 1,2,3", Vista2D.posa_visibile(posa, 1) and Vista2D.posa_visibile(posa, 2) and Vista2D.posa_visibile(posa, 3),
		"%s %s %s" % [str(Vista2D.posa_visibile(posa, 1)), str(Vista2D.posa_visibile(posa, 2)), str(Vista2D.posa_visibile(posa, 3))])
	_prova("posa breve: NON visibile prima né subito dopo (fotogrammi 0 e 5)", not Vista2D.posa_visibile(posa, 0) and not Vista2D.posa_visibile(posa, Vista2D.fotogrammi_posa(posa) + 1))
	# ritardo 0,04 s = 2,4 fotogrammi → arrotondato a 2: comincia 2 fotogrammi dopo la prima posa (ordine dello script)
	var ritardata := {"anim": "appare", "muovi_tempo": 0.02, "muovi_ritardo": 0.04}
	_prova("posa ritardata: parte al fotogramma 3", not Vista2D.posa_visibile(ritardata, 2) and Vista2D.posa_visibile(ritardata, 3))
	_prova("posa ritardata: resta almeno 3 fotogrammi (3,4,5)",
		Vista2D.posa_visibile(ritardata, 4) and Vista2D.posa_visibile(ritardata, 5) and not Vista2D.posa_visibile(ritardata, 7))
	# le pose lunghe (> 3 fotogrammi) restano lunghe: 0,3 s = 18 fotogrammi
	var lunga := {"anim": "appare", "muovi_tempo": 0.3, "muovi_ritardo": 0.0}
	_prova("posa lunga (0,3 s): resta 18 fotogrammi", Vista2D.fotogrammi_posa(lunga) == 18, str(Vista2D.fotogrammi_posa(lunga)))
	_prova("posa lunga: visibile ancora al fotogramma 18", Vista2D.posa_visibile(lunga, 18) and not Vista2D.posa_visibile(lunga, 19))

# ---------------------------------------------------------------- 2) bersagli, lati e zona da fotografare
func _bersagli() -> void:
	var t := TavoloFinto.new()
	t.d = {
		"dimensioni": Vector2(600, 1000),
		"muri": [
			# fionda sinistra: triangolo con il lato attivo (140,700)-(110,800)
			{"id": "sx", "punti": PackedVector2Array([Vector2(100, 800), Vector2(140, 700), Vector2(160, 800)]),
				"fionde_tratti": [[Vector2(140, 700), Vector2(110, 800)]]},
			# fionda destra: il tratto sta in mezzo al muro, la normale deve puntare al centro del tavolo
			{"id": "dx", "punti": PackedVector2Array([Vector2(460, 800), Vector2(440, 700), Vector2(500, 800)]),
				"fionde_tratti": [[Vector2(460, 800), Vector2(490, 700)]]},
		],
		"decorazioni": [
			{"nome": "posa_sx", "reagisce": "fionda", "reagisce_id": "sx", "pos": Vector2(130, 750), "dim": Vector2(40, 90)},
			{"nome": "posa_dx", "reagisce": "fionda", "reagisce_id": "dx#0", "pos": Vector2(470, 750), "dim": Vector2(40, 90)},
			# immagine che reagisce agli stessi colpi ma sta LONTANA: non fa parte della fionda e non entra nel ritaglio
			{"nome": "lontana", "reagisce": "fionda", "reagisce_id": "sx", "pos": Vector2(20, 100), "dim": Vector2(20, 20)},
		],
	}
	var b := FiondeProva.bersagli(t)
	_prova("bersagli: una fionda per ogni tratto (2)", b.size() == 2, str(b.size()))
	_prova("bersagli: gli id sono quelli dei muri", str(b[0].get("id", "")) == "sx" and str(b[1].get("id", "")) == "dx")
	_prova("bersagli: centro del lato = metà del tratto", Vector2(b[0]["p"]).is_equal_approx(Vector2(125, 750)), str(b[0]["p"]))
	# la normale punta al CAMPO (verso il centro del muro), non dentro il muro
	var n: Vector2 = b[0]["n"]
	_prova("bersagli: normale verso il campo", n.dot(Vector2(125, 750) - Vector2(133.3, 766.7)) > 0.0, str(n))
	var zona: Rect2 = b[0]["zona"]
	_prova("zona: comprende il muro e la posa vicina", zona.has_point(Vector2(130, 750)) and zona.has_point(Vector2(140, 700)), str(zona))
	_prova("zona: NON comprende l'immagine lontana", not zona.has_point(Vector2(20, 100)), str(zona))
	var lati := FiondeProva.per_lato(b)
	_prova("per_lato: sinistra = la più a sinistra, destra = la più a destra",
		str(lati["sinistra"].get("id", "")) == "sx" and str(lati["destra"].get("id", "")) == "dx")
	var solo := FiondeProva.per_lato([b[0]])
	_prova("per_lato con una fionda sola: i due lati sono la stessa", solo["sinistra"] == solo["destra"])
	_prova("lato: metà sinistra del tavolo", FiondeProva.lato(Vector2(600, 1000), Vector2(100, 500)) == "sinistra")
	_prova("lato: metà destra del tavolo", FiondeProva.lato(Vector2(600, 1000), Vector2(500, 500)) == "destra")
	_prova("lato: senza larghezza il colpo è «sinistra»", FiondeProva.lato(Vector2.ZERO, Vector2(500, 500)) == "sinistra")

# ---------------------------------------------------------------- 3) gli argomenti, anche dal file del telefono
func _argomenti_dal_file() -> void:
	# sul telefono il gioco esportato di sviluppo legge user://argomenti.txt (= files/argomenti.txt), una riga per argomento
	var f := FileAccess.open("user://argomenti.txt", FileAccess.WRITE)
	f.store_string("--prova_fionde=7\n--qualita=bassa\n")
	f.close()
	var p = load("res://addons/themelooh_pinball_studio/motore/parametri.gd").new()
	add_child(p)
	await get_tree().process_frame
	if OS.is_debug_build():
		_prova("argomenti: --prova_fionde=7 letto da user://argomenti.txt", p.arg("prova_fionde") == "7", p.arg("prova_fionde"))
		_prova("argomenti: anche gli altri argomenti del file (-–qualita)", p.arg("qualita") == "bassa", p.arg("qualita"))
	else:
		_prova("argomenti: in una build NON di sviluppo il file non si legge (come prima)", p.arg("prova_fionde") == "")
	p.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://argomenti.txt"))

# ---------------------------------------------------------------- 4) senza argomento il gioco non cambia
func _gioco_senza_argomento() -> void:
	Parametri.argomenti.erase("prova_fionde")
	var m = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("gioco senza --prova_fionde: nessun nodo di prova", m.get_node_or_null("prova_fionde") == null)
	_prova("gioco senza --prova_fionde: la partita parte lo stesso", m.tavolo != null and m.regole != null)
	var figli: Array = m.get_children().filter(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("prova_fionde_gioco.gd"))
	_prova("gioco senza --prova_fionde: nessun nodo ProvaFiondeGioco", figli.is_empty(), str(figli.size()))
	m.queue_free()
	await get_tree().process_frame
	# con l'argomento ma SENZA finestra (headless) non c'è niente da fotografare: nessun nodo e nessun errore
	Parametri.argomenti["prova_fionde"] = "4"
	var m2 = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m2)
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("gioco con --prova_fionde ma senza finestra: nessun nodo, nessun errore", m2.get_node_or_null("prova_fionde") == null and m2.tavolo != null)
	m2.queue_free()
	Parametri.argomenti.erase("prova_fionde")
	await get_tree().process_frame
