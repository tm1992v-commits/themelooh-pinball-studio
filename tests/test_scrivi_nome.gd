# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA CL2/CL5: finestra «scrivi il tuo nome» (ScriviNome) sopra il gioco.
##   A) scrive TPS con FINE (paletta sinistra + START): pausa, spia senza eventi, nome in classifica, chiusura;
##   B) con START tenuto premuto la pausa resta finché non si lascia;
##   C) con secondi_attesa breve il nome si registra da solo («GIOCATORE»);
##   D) la ruota non si sposta cambiando lettera, e nell'elenco si evidenzia solo la riga del posto giusto.
extends Node

var ok := 0
var falliti := 0


class RegoleFinte extends RegoleBase:
	func _init() -> void:
		salva_record = false
		classifica = ClassificaTavolo.new("prova_scrivi_nome", false)


class Spia extends Node:
	var visti := 0
	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _unhandled_input(_e: InputEvent) -> void:
		visti += 1


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _azione(nome: String, premuto: bool) -> void:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = premuto
	Input.parse_input_event(e)
	await get_tree().process_frame


func _colpo(nome: String) -> void:
	await _azione(nome, true)
	await _azione(nome, false)


func _premi(nome: String, n: int) -> void:
	for i in n:
		await _colpo(nome)


func _attendi(secondi: float) -> void:
	await get_tree().create_timer(secondi, true).timeout


func _evidenziate(finestra: ScriviNome) -> Array:
	var out: Array = []
	for i in finestra._righe.size():
		var pc: PanelContainer = finestra._righe[i]["panel"]
		var sb := pc.get_theme_stylebox("panel")
		if sb is StyleBoxFlat and sb.bg_color.a > 0.0:
			out.append(i)
	return out


func _ready() -> void:
	var regole := RegoleFinte.new()
	var finestra := ScriviNome.new()
	finestra.regole = regole
	finestra.secondi_elenco = 0.2
	add_child(finestra)
	regole.nome_da_scrivere.connect(finestra.apri)
	var spia := Spia.new()
	add_child(spia)
	var chiusure := [0]
	finestra.chiusa.connect(func(): chiusure[0] += 1)
	# come main.gd: chiusa la finestra si passa al punteggio in coda (se no _nome_in_corso resta vero)
	finestra.chiusa.connect(regole.prossimo_nome)

	# ---- A) scrittura di TPS e conferma con FINE
	var pausa_prima := get_tree().paused
	regole.chiedi_nome(123450)
	await get_tree().process_frame
	_prova("A1 finestra aperta e gioco in pausa", finestra.aperta and get_tree().paused and finestra.fase == "nome",
		"aperta=%s pausa=%s fase=%s" % [str(finestra.aperta), str(get_tree().paused), finestra.fase])
	# guardia: START premuto subito non conferma nulla
	await _colpo("start")
	_prova("A1b START subito non conferma nulla",
		finestra.aperta and finestra.fase == "nome" and regole.classifica.voci[0][0] == ClassificaTavolo.VUOTO and int(regole.classifica.voci[0][1]) == 0,
		"aperta=%s fase=%s voci=%s" % [str(finestra.aperta), finestra.fase, str(regole.classifica.voci[0])])
	await _attendi(0.8)                       # aspetto la guardia
	await _premi("paletta_dx", 19)
	await _colpo("start")
	_prova("A2 pausa durante la scrittura", get_tree().paused and finestra.aperta)
	await _premi("paletta_dx", 15)
	await _colpo("start")
	await _premi("paletta_dx", 18)
	await _colpo("start")
	_prova("A3 la spia non ha ricevuto eventi", spia.visti == 0, "visti=%d" % spia.visti)
	# da «A» un colpo di paletta sinistra va su FINE (circolare), poi START
	await _colpo("paletta_sx")
	await _colpo("start")
	_prova("A4 classifica: TPS al primo posto", regole.classifica.voci[0][0] == "TPS", str(regole.classifica.voci[0]))
	var tempo := 0.0
	while chiusure[0] == 0 and tempo < 2.0:
		await _attendi(0.05)
		tempo += 0.05
	_prova("A5 chiusa emessa e pausa com'era", chiusure[0] == 1 and not finestra.aperta and get_tree().paused == pausa_prima,
		"chiusure=%d aperta=%s pausa=%s" % [chiusure[0], str(finestra.aperta), str(get_tree().paused)])

	# ---- B) START tenuto premuto: la pausa resta finche' non si lascia
	regole.chiedi_nome(500)
	await get_tree().process_frame
	await _attendi(0.8)                       # aspetto la guardia
	await _colpo("start")                     # A
	await _colpo("paletta_sx")                # FINE
	await _azione("start", true)              # conferma FINE, START resta giu'
	_prova("B1 nome breve in classifica", regole.classifica.voci[1][0] == "A", str(regole.classifica.voci[1]))
	await _attendi(0.4)
	_prova("B2 con START giu' la pausa resta", get_tree().paused and chiusure[0] == 1 and finestra.aperta,
		"pausa=%s chiusure=%d aperta=%s" % [str(get_tree().paused), chiusure[0], str(finestra.aperta)])
	await _azione("start", false)
	tempo = 0.0
	while chiusure[0] < 2 and tempo < 2.0:
		await _attendi(0.05)
		tempo += 0.05
	_prova("B3 lasciato START si chiude e toglie la pausa", chiusure[0] == 2 and not get_tree().paused and not finestra.aperta,
		"chiusure=%d pausa=%s" % [chiusure[0], str(get_tree().paused)])

	# ---- C) secondi_attesa breve: il nome si registra da solo
	finestra.secondi_attesa = 0.3
	regole.classifica = ClassificaTavolo.new("prova_scrivi_nome", false)
	regole.chiedi_nome(777)
	await get_tree().process_frame
	_prova("C1 finestra aperta per l'attesa", finestra.aperta and get_tree().paused)
	await _attendi(0.5)
	_prova("C2 scaduta l'attesa si registra GIOCATORE", regole.classifica.voci[0][0] == "GIOCATORE", str(regole.classifica.voci[0]))
	tempo = 0.0
	while chiusure[0] < 3 and tempo < 2.0:
		await _attendi(0.05)
		tempo += 0.05
	_prova("C3 chiusa dopo l'elenco", chiusure[0] == 3 and not finestra.aperta and not get_tree().paused,
		"chiusure=%d pausa=%s" % [chiusure[0], str(get_tree().paused)])

	# ---- D) ruota ferma cambiando lettera; nell'elenco una sola riga evidenziata, quella giusta
	finestra.secondi_attesa = 60.0
	regole.classifica = ClassificaTavolo.new("prova_scrivi_nome", false)
	regole.chiedi_nome(200)
	await get_tree().process_frame
	await _attendi(0.8)
	await get_tree().process_frame
	var x_a: float = finestra._ruota[3].global_position.x
	var t_a: String = finestra._ruota[3].text
	await _colpo("paletta_sx")                 # da «A» va su FINE (circolare)
	await get_tree().process_frame
	var x_f: float = finestra._ruota[3].global_position.x
	_prova("D1 la Label centrale non si sposta (A -> FINE)",
		t_a == "A" and finestra._ruota[3].text == "FINE" and absf(x_a - x_f) <= 1.0,
		"prima=%s dopo=%s x_A=%.2f x_FINE=%.2f" % [t_a, finestra._ruota[3].text, x_a, x_f])
	await _colpo("paletta_dx")                 # torna su «A»
	await _colpo("start")                      # scrive «A»
	await _colpo("paletta_sx")                 # FINE
	await _colpo("start")                      # conferma
	var ev := _evidenziate(finestra)
	_prova("D2 una sola riga evidenziata ed e' il posto 0", ev == [0], str(ev) + " fase=" + finestra.fase + " voci=" + str(regole.classifica.voci))
	tempo = 0.0
	while finestra.aperta and tempo < 3.0:
		await _attendi(0.05)
		tempo += 0.05
	# secondo nome (100 punti): va al posto 1, quindi si evidenzia la riga 1
	regole.chiedi_nome(100)
	await get_tree().process_frame
	await _attendi(0.8)
	await _colpo("paletta_dx")                 # «B»
	await _colpo("start")                      # scrive «B»
	await _colpo("paletta_sx")                 # FINE
	await _colpo("start")                      # conferma
	var ev2 := _evidenziate(finestra)
	_prova("D3 evidenziata la riga del posto 1", ev2 == [1] and regole.classifica.voci[0][0] == "A" and regole.classifica.voci[1][0] == "B",
		str(ev2) + " fase=" + finestra.fase + " voci=" + str(regole.classifica.voci))

	print("==== SCRIVI NOME: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
