# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## FPS fissi: se il PC non regge il limite di FPS per più finestre di fila, il limite scende
## al valore che regge e RESTA fermo lì (non risale mai da solo, altrimenti ballerebbe di nuovo).

const MINIMO := 30
const FINESTRA := 2.0     # secondi per ogni misura
const FINESTRE := 3       # finestre basse di fila per scendere
const TOLLERANZA := 0.96  # sotto il 96% del limite la finestra è bassa
const ATTESA_INIZIALE := 5.0  # secondi iniziali (caricamento) non misurati
const SALTO := 0.25       # un fotogramma più lungo è un caricamento/spostamento: si ricomincia

var limite := 60
var _attesa := 0.0
var _tempo := 0.0
var _fotogrammi := 0
var _basse: Array = []
var _precedente := 0

func _init(p_limite := 60) -> void:
	limite = p_limite
	_attesa = ATTESA_INIZIALE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_precedente = Time.get_ticks_usec()

func _process(_delta: float) -> void:
	# tempo VERO dal fotogramma prima (non delta, che è già filtrato/addomesticato)
	var adesso := Time.get_ticks_usec()
	var dt := float(adesso - _precedente) / 1000000.0
	_precedente = adesso
	if Engine.max_fps != limite or not DisplayServer.window_is_focused():
		_ricomincia()
		return
	var nuovo := passo(dt)
	if nuovo > 0:
		Engine.max_fps = nuovo
		print("FPS_FISSI limite ", nuovo)

func _ricomincia() -> void:
	_tempo = 0.0
	_fotogrammi = 0
	_basse.clear()

func passo(dt: float) -> int:
	if _attesa > 0.0:
		_attesa -= dt
		return 0
	if dt > SALTO:
		_ricomincia()
		return 0
	_tempo += dt
	_fotogrammi += 1
	if _tempo < FINESTRA:
		return 0
	var fps := float(_fotogrammi) / _tempo
	_tempo = 0.0
	_fotogrammi = 0
	if fps >= limite * TOLLERANZA or limite <= MINIMO:
		_basse.clear()
		return 0
	_basse.append(fps)
	if _basse.size() < FINESTRE:
		return 0
	limite = clampi(int(floor(_basse.min())), MINIMO, limite - 1)
	_basse.clear()
	return limite
