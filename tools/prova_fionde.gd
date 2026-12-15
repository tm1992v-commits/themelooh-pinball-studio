# SPDX-License-Identifier: GPL-3.0-or-later
## Prova delle FIONDE (02/12/2026): partita automatica con grafica; a ogni evento «fionda» del gioco controlla che la grafica reagisca:
## immagini dello script che partono (le «gomme» che scattano), lampo di luce sul punto del colpo e lampo del pezzo.
## R13D (08/12/2026): i colpi e le animazioni si contano SEPARATI per lato (sinistra / destra) e si sparano tiri di prova
## su TUTTE le fionde del tavolo: prima la media unica nascondeva il difetto della fionda destra (32 colpi «con
## animazione» di cui nessuno a destra). Lato = metà del tavolo dove cade il colpo (nessun nome di pezzo nel codice).
## Stampa FIONDE_RIEPILOGO (totale) e FIONDE_LATO (una riga per lato). Esce con codice 1 se un lato non ha colpi o se
## qualche colpo di un lato è senza animazione o senza luce.
## Uso: godot --path . res://tools/prova_fionde.tscn -- --tavolo_file=F [--secondi=90] [--seme=N]
extends Node

var colpi := 0
var con_anim := 0
var con_luce := 0
var con_lampo := 0
## lato -> [colpi, colpi con animazione, colpi con luce]
var lati := {"sinistra": [0, 0, 0], "destra": [0, 0, 0]}

func _ready() -> void:
	# R4: --seme=N rende ripetibile la partita automatica (spinta delle fionde, mano finta). Senza --seme il seme resta
	# quello casuale di ogni avvio, come prima.
	if Parametri.arg("seme") != "":
		seed(int(Parametri.arg("seme")))
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var t: TavoloFisico = main.tavolo
	var v: Vista2D = main.vista
	main.regole.salva_record = false
	t.autoplay = true
	main.regole.nuova_partita()
	t.evento.connect(func(tipo: String, id: String, pos: Vector2):
		if tipo != "fionda":
			return
		colpi += 1
		var lato := _lato(t, pos)
		var n: Array = lati[lato]
		n[0] = int(n[0]) + 1
		if v.giocattoli_in_moto() > 0:
			con_anim += 1
			n[1] = int(n[1]) + 1
		if not v._lampi.is_empty():
			con_luce += 1
			n[2] = int(n[2]) + 1
		if v.lampo(id) > 0.0:
			con_lampo += 1
		print("FIONDA colpo %d lato=%s id=%s animazioni in moto=%d lampi=%d lampo_pezzo=%.2f" % [colpi, lato, id, v.giocattoli_in_moto(), v._lampi.size(), v.lampo(id)]))
	# R10C3 (07/12/2026): LA PARTITA AUTOMATICA A FINESTRA NON È RIPETIBILE. Misurato su /tmp/r10c/ombra.tavolo con
	# lo stesso --seme=21112026: due giri dello STESSO tavolo danno colpi_fionda=10 e 19, e le tracce divergono già a
	# t≈17,0 s (fine della prima pallina). Il seme fissa i numeri casuali, non il tempo dei fotogrammi: il motore VPX
	# avanza a passi da 1 ms accumulando il delta di fotogramma e gli ingressi finti dell'autoplay si campionano a ogni
	# fotogramma, quindi la pallina esce di quei pochi ms e TUTTO il resto della partita cambia. Perciò il numero di
	# colpi di fionda dell'autoplay va da 0 a ~20 senza che niente sia rotto: da solo non può decidere se la prova passa.
	# Oltre all'autoplay (che continua a girare) si spara una pallina DRITTA sul centro di OGNI fionda del tavolo: quei
	# colpi ci sono sempre, e la prova verifica quello che le interessa (immagini che partono, luce e lampo del pezzo).
	for k in 3:
		get_tree().create_timer(5.0 + 4.0 * k).timeout.connect(_tiro_di_prova.bind(t, k))
	var secondi := float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 90.0
	await get_tree().create_timer(secondi).timeout
	print("FIONDE_RIEPILOGO colpi=%d con_animazione=%d con_luce=%d con_lampo_pezzo=%d" % [colpi, con_anim, con_luce, con_lampo])
	var ok := true
	for l in ["sinistra", "destra"]:
		var m: Array = lati[l]
		print("FIONDE_LATO %s colpi=%d con_animazione=%d con_luce=%d" % [l, int(m[0]), int(m[1]), int(m[2])])
		if int(m[0]) <= 0 or int(m[1]) != int(m[0]) or int(m[2]) != int(m[0]):
			ok = false
	get_tree().quit(0 if ok else 1)

## R13D: i tiri di prova partono da un timer (una fionda diversa a ogni tiro).
func _tiro_di_prova(t: TavoloFisico, quale: int) -> void:
	_spara(t, quale)

## Il lato del colpo: metà sinistra o metà destra del tavolo (larghezza dai dati del tavolo). Vale per ogni tavolo.
## R14E: la stessa regola sta in motore/fionde_prova.gd (la usa anche la prova dentro il gioco, --prova_fionde).
func _lato(t: TavoloFisico, pos: Vector2) -> String:
	var dim: Vector2 = t.d.get("dimensioni", Vector2.ZERO) if t.d.get("dimensioni") is Vector2 else Vector2.ZERO
	return FiondeProva.lato(dim, pos)

## R10C3+R13D: i centri di TUTTE le fionde del tavolo (muri con i tratti-fionda: il lato attivo e la sua normale verso il campo).
## R14E: la ricerca sta in motore/fionde_prova.gd, condivisa con la prova dentro il gioco (stessa mira, stessa zona).
func _fionde_bersaglio(t: TavoloFisico) -> Array:
	return FiondeProva.bersagli(t)

## R10C3+R13D: spara una pallina dritta sul centro di una fionda (tiro di prova, sempre uguale: parte 55 mm davanti al
## lato). Con `quale` si sceglie la fionda: i tiri di prova girano su TUTTE, così i due lati hanno sempre i loro colpi.
func _spara(t: TavoloFisico, quale: int) -> void:
	var fionde := _fionde_bersaglio(t)
	if fionde.is_empty():
		print("TIRO_FIONDA nessuna fionda trovata nel tavolo: la prova resta quella dell'autoplay")
		return
	var f: Dictionary = fionde[quale % fionde.size()]
	var p: Vector2 = Vector2(f["p"]) + Vector2(f["n"]) * 55.0
	var v: Vector2 = -Vector2(f["n"]) * 900.0
	var prima := colpi
	t.genera_pallina(p, v)
	print("TIRO_FIONDA verso %s (fionda %d di %d) da %s a %.0f mm/s" % [str(f["id"]), quale % fionde.size() + 1, fionde.size(), str(p.round()), v.length()])
	get_tree().create_timer(2.5).timeout.connect(func():
		print("TIRO_FIONDA esito: colpi dopo il tiro %d (prima %d) → %s" % [colpi, prima, "PRESO" if colpi > prima else "MANCATO"]))
