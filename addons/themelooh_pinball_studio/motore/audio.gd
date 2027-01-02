# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Audio Manager centralizzato (autoload "Audio").
## - 4 canali con volume indipendente: Musica, Effetti, Voci, Ambiente.
## - Ogni effetto ha priorità, numero massimo di copie contemporanee e intervallo minimo: niente valanghe di suoni.
## - File veri: res://addons/themelooh_pinball_studio/audio/<cartella>/<nome>.(ogg|wav|mp3). Se un file manca si usa un SEGNAPOSTO generato
##   dal codice (dichiarato in docs/AUDIO.md). Per sostituirlo basta mettere il file con lo stesso nome.
extends Node

const CANALI := {"Musica": "music", "Effetti": "effects", "Voci": "voices", "Ambiente": "ambience"}
const RATE := 22050
const VOCI_MAX := 18

## nome: [canale, priorità 1-5, copie max, intervallo minimo s, volume dB]
const SUONI := {
	"bumper": ["Effetti", 2, 2, 0.04, -3.0], "fionda": ["Effetti", 2, 2, 0.05, -5.0],
	"paletta": ["Effetti", 3, 2, 0.03, -8.0], "bersaglio": ["Effetti", 2, 2, 0.04, -4.0],
	"ciurma": ["Effetti", 3, 2, 0.05, -3.0], "campana": ["Effetti", 3, 2, 0.08, -6.0],
	"moneta": ["Effetti", 2, 3, 0.04, -6.0], "monete": ["Effetti", 3, 1, 0.3, -3.0],
	"forziere": ["Effetti", 3, 1, 0.2, -2.0], "cannone": ["Effetti", 4, 2, 0.15, -1.0],
	"lancio": ["Effetti", 3, 1, 0.1, -4.0], "spinner": ["Effetti", 1, 2, 0.025, -10.0],
	"rampa": ["Effetti", 3, 2, 0.1, -4.0], "rampa_fine": ["Effetti", 3, 2, 0.1, -5.0],
	"jackpot": ["Effetti", 5, 1, 0.2, 0.0], "super_jackpot": ["Effetti", 5, 1, 0.5, 0.0],
	"multiball": ["Effetti", 5, 1, 1.0, -1.0], "missione_inizio": ["Effetti", 5, 1, 0.5, -2.0],
	"missione_completa": ["Effetti", 5, 1, 0.5, -1.0], "missione_fallita": ["Effetti", 4, 1, 0.5, -3.0],
	"tuono": ["Ambiente", 4, 1, 0.8, -2.0], "tilt": ["Effetti", 5, 1, 0.5, -3.0],
	"avviso": ["Effetti", 4, 1, 0.3, -4.0], "scarico": ["Effetti", 4, 1, 0.3, -3.0],
	"segreto": ["Effetti", 5, 1, 0.5, -2.0], "lock": ["Effetti", 4, 1, 0.3, -2.0],
	"passaggio": ["Effetti", 4, 1, 0.5, -2.0], "skill": ["Effetti", 4, 1, 0.3, -2.0],
	"combo": ["Effetti", 3, 1, 0.1, -4.0], "pallina_extra": ["Effetti", 5, 1, 0.5, -2.0],
	"risata": ["Voci", 3, 1, 1.5, -2.0], "voce_capitano": ["Voci", 4, 1, 1.2, -1.0],
	"colpo_capitano": ["Voci", 4, 1, 0.3, -2.0], "menu": ["Effetti", 2, 1, 0.05, -8.0], "accensione": ["Effetti", 5, 1, 2.0, -1.0],
	# suoni SPAZIALI del tavolo v2 (23/11): generati dal codice (nostri, nessuna licenza di terzi), provvisori
	"jackpot_spazio": ["Effetti", 5, 1, 0.2, -1.0], "multiball_spazio": ["Effetti", 5, 1, 1.0, -1.0],
	"corsia_spazio": ["Effetti", 3, 2, 0.08, -8.0], "portale": ["Effetti", 4, 1, 0.3, -3.0],
	"portale_uscita": ["Effetti", 4, 1, 0.3, -4.0], "pozzo": ["Effetti", 4, 1, 0.5, -3.0],
	"magnete": ["Effetti", 4, 1, 0.3, -3.0],
	"gettone": ["Effetti", 4, 3, 0.05, -3.0],
}
const MUSICHE := ["main", "main_instrumental", "multiball", "jackpot", "attract"]
const AMBIENTI := ["mare", "tempesta"]

var _suoni := {}                    # nome -> AudioStream
var _segnaposto := {}               # nome -> true se generato dal codice
var _voci: Array[AudioStreamPlayer] = []
var _info := {}                     # player -> [nome, priorità]
var _ultimo := {}                   # nome -> tempo
var _musica: AudioStreamPlayer
var _musica_b: AudioStreamPlayer
var _ambiente: AudioStreamPlayer
var _brano := ""
var _tw_musica: Tween                # dissolvenza in corso tra due brani
var _tw_stacco: Tween                # abbassamento breve (jackpot)
var _tono := 1.0
var _pronti := false
var _compito_segnaposto := -1       # id del compito in WorkerThreadPool (-1 = nessuno in corso)
var _mutex := Mutex.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.is_editor_hint():
		return                  # plugin: dentro l'editor di Godot niente canali audio né suoni del gioco
	if Parametri.argomenti.has("musica_negli_effetti"):
		brani_in_musica = false
	for c in CANALI:
		if AudioServer.get_bus_index(c) < 0:
			_nuovo_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, c)
			AudioServer.set_bus_send(i, "Master")
		_applica_volume(c)
	for i in VOCI_MAX:
		var g := AudioStreamPlayer.new()
		add_child(g)
		_voci.append(g)
	_musica = AudioStreamPlayer.new()
	_musica.bus = "Musica"
	add_child(_musica)
	_musica_b = AudioStreamPlayer.new()
	_musica_b.bus = "Musica"
	add_child(_musica_b)
	_ambiente = AudioStreamPlayer.new()
	_ambiente.bus = "Ambiente"
	add_child(_ambiente)
	Parametri.cambiati.connect(func():
		for c in CANALI:
			_applica_volume(c))
	# file veri subito; segnaposto generati in un thread per non rallentare l'avvio
	for nome in SUONI:
		var s := _carica_file(CANALI[SUONI[nome][0]], nome)
		if s:
			_suoni[nome] = s
	if DisplayServer.get_name() == "headless":
		_genera_segnaposto()
	else:
		_compito_segnaposto = WorkerThreadPool.add_task(_genera_segnaposto)

## I segnaposto si generano in un thread del WorkerThreadPool: quel compito chiama _wav/_note su questo nodo.
## Se il nodo viene liberato prima che il compito finisca (uscita del gioco), il thread lavora su un oggetto
## «previously freed» (SCRIPT ERROR su _wav e, a volte, crash). Qui si aspetta che finisca PRIMA di uscire
## dall'albero: _exit_tree() arriva quando il nodo lascia la scena ed è ancora interamente valido (invece
## NOTIFICATION_PREDELETE arriva a distruzione già iniziata), così il thread può completare in sicurezza.
## wait_for_task_completion(id) va chiamato SEMPRE una volta, anche se il compito è già finito (libera le
## risorse del compito); il -1 subito prima garantisce di non chiamarlo due volte sullo stesso id.
func _exit_tree() -> void:
	# F22 (20/12/2026): ferma i lettori prima di uscire: un AudioStreamPlayer ancora acceso tiene il flusso e il
	# playback fino alla distruzione dell'albero e alla chiusura Godot segnalava «ObjectDB instances were leaked at
	# exit» / «resources still in use at exit» (OggPacketSequence, AudioStreamOggVorbis, AudioStreamPlayback).
	var qualcuno := false
	for g in _voci:
		if g != null:
			if g.playing or g.stream != null:
				qualcuno = true
			g.stop()
			g.stream = null
	for v in _script_voci:
		var p = v.get("player")
		if p != null:
			if (p as AudioStreamPlayer).playing or (p as AudioStreamPlayer).stream != null:
				qualcuno = true
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	if _voce != null:
		if _voce.playing or _voce.stream != null:
			qualcuno = true
		_voce.stop()
		_voce.stream = null
	for m in [_musica, _musica_b, _ambiente]:
		if m != null:
			if (m as AudioStreamPlayer).playing or (m as AudioStreamPlayer).stream != null:
				qualcuno = true
			(m as AudioStreamPlayer).stop()
			(m as AudioStreamPlayer).stream = null
	_suoni.clear()
	_script_suoni.clear()
	_file_cache.clear()
	# Il mixer lavora su un thread suo: `stop()` toglie il playback al giro dopo. Se il processo esce prima di quel giro,
	# Godot segnala gli oggetti audio come «leaked» (misurato con --fixed-fps: nessun tempo vero fra stop e uscita).
	# Si aspettano due giri del mixer (al più 300 ms) solo se qualcosa stava suonando.
	if qualcuno:
		var inizio := Time.get_ticks_msec()
		var ultimo := AudioServer.get_time_since_last_mix()
		var giri := 0
		while Time.get_ticks_msec() - inizio < 300:
			OS.delay_msec(2)
			var ora := AudioServer.get_time_since_last_mix()
			if ora < ultimo:
				giri += 1
				if giri >= 2:
					break
			ultimo = ora
	if _compito_segnaposto == -1:
		return
	var id := _compito_segnaposto
	_compito_segnaposto = -1
	WorkerThreadPool.wait_for_task_completion(id)

func _applica_volume(canale: String) -> void:
	var i := AudioServer.get_bus_index(canale)
	var v := float(Parametri.valore("audio", canale, 0.8))
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
	if canale == "Musica" and _brani_web != null:
		_brani_web.volume(v if v > 0.001 else 0.0)

## v0.12 (Pinball Editor 2D): musica presa da un file del progetto ("file:" + percorso completo), es. le canzoni di
var _file_cache := {}

func _carica_esterno(percorso: String) -> AudioStream:
	if _file_cache.has(percorso):
		return _file_cache[percorso]
	# R8F: dentro il gioco esportato il file è una RISORSA importata (vedi `esiste`/_apri_audio), non un file leggibile
	var s := _apri_audio(percorso)
	if s == null:
		return null
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		# R8E: anche una musica in WAV (alcuni pack VPX usano musica come suono) si ripete, come il ciclo -1 di VPX
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_file_cache[percorso] = s
	return s

func _carica_file(cartella: String, nome: String) -> AudioStream:
	if nome.begins_with("file:"):
		return _carica_esterno(nome.trim_prefix("file:"))
	if nome.begins_with("res://"):
		# 0.36: brano dentro il plugin (importato da Godot: funziona anche nei giochi esportati)
		if not ResourceLoader.exists(nome):
			return null
		var r: AudioStream = load(nome)
		if (r is AudioStreamMP3 or r is AudioStreamOggVorbis) and not r.loop:
			r.loop = true
		return r
	for est in ["ogg", "wav", "mp3"]:
		var p := "res://addons/themelooh_pinball_studio/audio/%s/%s.%s" % [cartella, nome, est]
		if ResourceLoader.exists(p):
			var s: AudioStream = load(p)
			# musica e ambiente si ripetono: si imposta SUBITO, al caricamento, mai mentre il brano suona
			# (i colpi singoli nella cartella ambience, come il tuono, NON si ripetono)
			# (18/11: cambiarlo durante la riproduzione faceva chiudere il gioco su Android, nel thread audio)
			if (cartella == "music" or nome in AMBIENTI) and (s is AudioStreamMP3 or s is AudioStreamOggVorbis):
				if not s.loop:
					s.loop = true
			return s
	return null

func e_segnaposto(nome: String) -> bool:
	return _segnaposto.has(nome)

func pronto() -> bool:
	return _pronti

# ================================================================ suoni dei tavoli importati (R8C, 05/12/2026)
## I suoni che uno script di VPX fa partire ai pezzi non sono nel nostro catalogo (`SUONI`): sono file del tavolo
## (copiati accanto al tavolo, in `suoni/`, da motore/suoni_pezzi.gd). Qui si caricano dal disco una volta sola e si
## suonano sulle voci degli effetti, con le stesse sicurezze del catalogo: numero massimo di copie per file e intervallo
## minimo, così un pezzo colpito cento volte non fa una valanga. Il file NON va in loop (è un effetto, non una musica).
## `guadagno` è lineare, come lo calcola VPX (vedi motore/suoni_pezzi.gd): qui diventa dB.
const FILE_MAX_COPIE := 4
const FILE_INTERVALLO := 0.02
var _suoni_file := {}                 # percorso -> AudioStream (o null se non si legge)
var _file_ultimo := {}                # percorso -> ultimo istante in cui è partito
var _file_info := {}                  # AudioStreamPlayer -> percorso

## R8F (05/12/2026): un file audio del tavolo si legge in DUE modi, e vanno bene tutti e due:
##  1) dal DISCO (`FileAccess`): gioco avviato dalla cartella del tavolo, o file accanto al gioco (byte identici a quelli
##     del tavolo: nessuna conversione);
##  2) come RISORSA dentro il PACCHETTO esportato (`res://…`): lì Godot ha IMPORTATO i file audio
##     (`.godot/imported/<nome>-<hash>.sample` + `<nome>.import`) e il file originale non c'è più, quindi
##     `FileAccess.file_exists` dice di no mentre `load()` lo trova. Prima (R8C/R8E) il gioco esportato non sentiva
##     niente: `file_mancanti` li contava tutti.
## Vale per ogni tavolo e ogni piattaforma (D-029): non c'è un caso speciale per un file.
func esiste(percorso: String) -> bool:
	if percorso == "":
		return false
	return FileAccess.file_exists(percorso) or ResourceLoader.exists(percorso)

## Apre un file audio comunque sia raggiungibile (`esiste`): prima come file, poi come risorsa importata. null = niente.
static func _apri_audio(percorso: String) -> AudioStream:
	if FileAccess.file_exists(percorso):
		match percorso.get_extension().to_lower():
			"wav":
				return AudioStreamWAV.load_from_file(percorso)
			"mp3":
				var m := AudioStreamMP3.new()
				m.data = FileAccess.get_file_as_bytes(percorso)
				return m
			"ogg":
				return AudioStreamOggVorbis.load_from_file(percorso)
		return null
	if ResourceLoader.exists(percorso):
		var r = load(percorso)
		return r if r is AudioStream else null
	return null

func _carica_suono(percorso: String) -> AudioStream:
	if _suoni_file.has(percorso):
		return _suoni_file[percorso]
	var s := _apri_audio(percorso)
	# un EFFETTO non va in ciclo: se la risorsa importata è in ciclo la si copia, così non si tocca quella che
	# eventualmente suona come musica (le risorse importate sono condivise)
	if s is AudioStreamMP3 and (s as AudioStreamMP3).loop:
		s = (s as AudioStreamMP3).duplicate()
	elif s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop:
		s = (s as AudioStreamOggVorbis).duplicate()
	elif s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
		s = (s as AudioStreamWAV).duplicate()
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = false
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	elif s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	_suoni_file[percorso] = s
	return s

## Fa partire il suono di un tavolo importato. `guadagno` lineare (0…4). true se è partito davvero.
func suona_file(percorso: String, guadagno := 1.0, tono := 1.0) -> bool:
	if Engine.is_editor_hint() or Parametri.senza("audio"):
		return false
	if percorso == "" or _voci.is_empty():
		return false
	var s := _carica_suono(percorso)
	if s == null:
		return false
	var ora := Time.get_ticks_msec() / 1000.0
	if ora - float(_file_ultimo.get(percorso, -10.0)) < FILE_INTERVALLO:
		return false
	var copie := 0
	for g in _voci:
		if g.playing and str(_file_info.get(g, "")) == percorso:
			copie += 1
	if copie >= FILE_MAX_COPIE:
		return false
	var scelto: AudioStreamPlayer = null
	for g in _voci:
		if not g.playing:
			scelto = g
			break
	if scelto == null:
		scelto = _voci[0]                    # tutte occupate: si prende la prima (gli effetti dei pezzi contano più)
	_file_ultimo[percorso] = ora
	_file_info[scelto] = percorso
	_info[scelto] = ["file:" + percorso.get_file(), 2]
	scelto.bus = "Effetti"
	scelto.stream = s
	scelto.volume_db = linear_to_db(clampf(guadagno, 0.0001, 4.0))
	scelto.pitch_scale = tono
	scelto.play()
	return true

## R13F (12/12/2026): UNA VOCE DELLE REGOLE DEL TAVOLO (le voci del blocco, del multiball, del jackpot: suoni che lo
## script fa partire DENTRO le Sub, vedi motore/suoni_regole.gd). Le voci vanno sul canale «Voci» e una alla volta: la
## nuova TAGLIA quella ancora in corso (lo script di VPX non ha coda: `PlaySound` non la prevede, quindi non si
## sovrappongono due voci). `guadagno` è lineare come per i suoni dei pezzi. true se è partita davvero.
var _voce: AudioStreamPlayer
var _voce_file := ""

func suona_voce(percorso: String, guadagno := 1.0) -> bool:
	if Engine.is_editor_hint() or Parametri.senza("audio"):
		return false
	var s := _carica_suono(percorso)
	if s == null:
		return false
	if _voce == null:
		_voce = AudioStreamPlayer.new()
		add_child(_voce)
	_voce.stop()                     # la voce precedente si taglia qui: una voce non copre l'altra
	_voce_file = percorso
	_voce.bus = "Voci"
	_voce.stream = s
	_voce.volume_db = linear_to_db(clampf(guadagno, 0.0001, 4.0))
	_voce.pitch_scale = 1.0
	_voce.play()
	return true

## Che voce sta suonando adesso (per le prove): "" se nessuna.
func voce_in_corso() -> String:
	if _voce == null or not _voce.playing:
		return ""
	return _voce_file


# ================================================================ suoni comandati dallo script del tavolo (A1b, 18/12/2026)
## I SUONI CHE LO SCRIPT VERO DI VPX FA PARTIRE (PlaySound/PlaySoundAt/StopSound, vedi motore_vpx/script_tavolo_vpx.gd).
## `dati` = {"nome", "file", "guadagno" lineare, "pan" -1..1, "ripetizioni" -1|1|n, "tono", "restart", "usesame",
## "output_target"}. Le voci sono SEPARATE da quelle di `suona_file`/`suona` (gli altri suoni restano come sono) e
## escono sul canale «Effetti» (in VUPIICS playfield e backglass hanno lo stesso volume 1.0 di default, AudioPlayer.h
## 197-198).
## Il pan va su un BUS PER VOCE con AudioEffectPanner: indipendente dalla telecamera (a differenza di
## AudioStreamPlayer2D) e in headless il bus e il panner esistono e si leggono.
## - ripetizioni: -1 = ciclo infinito (flusso in loop; se il flusso non lo fa, riparte a `finished`), n = n volte
##   (SoundPlayer.cpp 374-376);
## - restart: ferma tutte le voci di quel suono, poi parte (AudioPlayer.cpp 726-733);
## - usesame: riusa la voce di quel suono anche se sta suonando e, se sta suonando, NON riparte da capo: aggiorna solo
##   volume/pan/tono (AudioPlayer.cpp 734-741; SoundPlayer.cpp 397-398); altrimenti voce nuova;
## - `ferma_script(nome)`: ferma tutte le voci di quel suono (StopSound, AudioPlayer.cpp 752-759).
const SCRIPT_VOCI_MAX := 32
const BRANO_DA := 15.0                # secondi: da qui in su un suono dello script è un brano
## S1 (01/01/2027): i suoni dello script lunghi almeno BRANO_DA secondi vanno nel canale «Musica» (seguono il volume
## «Musica» del menu) e i corti in «Effetti», su PC come nel browser; prima su PC restavano tutti in «Effetti».
## Interruttore `--musica_negli_effetti` (torna come prima: tutto in «Effetti»). Prova: tests/test_suoni_script.gd.
## Problema noto: un effetto lungo più di 15 s seguirebbe «Musica» (si vede spegnendo l'interruttore).
var brani_in_musica := true
var _script_voci: Array = []          # [{player, bus, panner, nome, file, restanti, attiva, inizio}]
## F11: il MotoreVPX che aggiorna da solo le voci in corso (PlaySound usesame=1, restart=0); null = tutto in GDScript.
var motore_voci: Object = null
var _script_suoni := {}               # chiave ("E:"/"C:" + percorso) -> AudioStream (o null)
var _script_bus_fatti := 0
var _brani_web = null                 # solo nel browser: motore/musica_web.gd, che fa suonare i brani al browser

## Carica (una volta per file e per modo) il suono dello script. Copia la risorsa: ciclo/no ciclo non tocca quella
## condivisa (stessa regola di `_carica_suono` per i file importati).
func _carica_suono_script(percorso: String, ciclo: bool) -> AudioStream:
	var chiave := ("C:" if ciclo else "E:") + percorso
	if _script_suoni.has(chiave):
		return _script_suoni[chiave]
	var base := _apri_audio(percorso)
	if base == null:
		_script_suoni[chiave] = null
		return null
	var s: AudioStream = base.duplicate()
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if ciclo:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = maxi(1, int(round(w.get_length() * float(w.mix_rate))))
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = ciclo
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = ciclo
	_script_suoni[chiave] = s
	return s

## Prepara all'avvio i suoni dello script (file_dei_suoni di ScriptGioco): così il primo uso in partita non legge dal
## disco. Si ferma dopo tetto_ms: gli altri suoni si caricano al primo uso come prima. Restituisce quanti ne ha preparati.
func prepara_script(percorsi: Array, tetto_ms := 1500) -> int:
	if Engine.is_editor_hint() or Parametri.senza("audio"):
		return 0
	if OS.has_feature("web"):
		_da_preparare = percorsi.duplicate()      # nel browser un po' per fotogramma (_prepara_un_poco)
		return 0
	var inizio := Time.get_ticks_msec()
	var fatti := 0
	for p in percorsi:
		if Time.get_ticks_msec() - inizio >= tetto_ms:
			break
		var percorso := str(p)
		_carica_suono_script(percorso, false)
		var ext := percorso.get_extension().to_lower()
		if ext == "ogg" or ext == "mp3":
			_carica_suono_script(percorso, true)
		fatti += 1
	return fatti

## Browser (26/12/2026): il primo uso di un suono in partita faceva saltare dei fotogrammi (decodifica e consegna al browser).
## Appena il tavolo si apre si preparano tutti, al massimo PREPARA_US microsecondi per fotogramma.
const PREPARA_US := 6000
var _da_preparare: Array = []
var _brani_noti := {}                 # file -> true se è un brano (lo suona il browser), false se è un effetto

func _prepara_un_poco() -> void:
	var inizio := Time.get_ticks_usec()
	while not _da_preparare.is_empty() and Time.get_ticks_usec() - inizio < PREPARA_US:
		var file := str(_da_preparare.pop_front())
		if _e_un_brano_web(file):
			_brani_web.prepara(file)
			continue
		var s := _carica_suono_script(file, false)
		if s != null and not AudioServer.is_stream_registered_as_sample(s):
			AudioServer.register_stream_as_sample(s)

## Vero se il file è un brano e il browser è pronto a suonarlo. La durata si legge una volta sola e il brano non resta in memoria due volte.
func _e_un_brano_web(file: String) -> bool:
	if not _brani_noti.has(file):
		var lungo := false
		if file.get_extension().to_lower() in ["ogg", "mp3"]:
			var s := _apri_audio(file)
			lungo = s != null and s.get_length() >= BRANO_DA
		_brani_noti[file] = lungo
	if not bool(_brani_noti[file]):
		return false
	if _brani_web == null:
		_brani_web = load("res://addons/themelooh_pinball_studio/motore/musica_web.gd").new()
		_applica_volume("Musica")
	return _brani_web.pronta()

## Canale in fondo all'elenco. Nel browser (Godot 4.7.2) add_bus() lo mette prima di Master e il gioco resta muto.
func _nuovo_bus() -> void:
	if Parametri.nel_browser():
		AudioServer.bus_count += 1
	else:
		AudioServer.add_bus()

## Un bus nuovo per una voce dello script, con il suo AudioEffectPanner, che manda al canale «Effetti».
func _crea_bus_script() -> int:
	var nome := ""
	while true:
		_script_bus_fatti += 1
		nome = "ScriptVoce%d" % _script_bus_fatti
		if AudioServer.get_bus_index(nome) < 0:
			break
	_nuovo_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nome)
	AudioServer.set_bus_send(i, "Effetti" if AudioServer.get_bus_index("Effetti") >= 0 else "Master")
	return i

## Una voce libera per lo script: prima una voce ferma (di qualunque suono: non sta suonando), altrimenti una nuova.
## Oltre SCRIPT_VOCI_MAX si ruba la voce accesa da più tempo tra quelle NON in ciclo (nessuna valanga di bus e lettori);
## se sono tutte in ciclo (es. la musica) si crea una voce in più (26/12/2026: VUPIICS non ha limite di voci).
func _nuova_voce_script() -> Dictionary:
	for v in _script_voci:
		if not bool(v["attiva"]):
			return v
	if _script_voci.size() >= SCRIPT_VOCI_MAX:
		var vecchia: Dictionary = {}
		for v in _script_voci:
			if int(v["restanti"]) < 0:     # 26/12/2026: VUPIICS non ha limite di voci; i suoni in ciclo non si toccano
				continue
			if vecchia.is_empty() or int(v["inizio"]) < int(vecchia["inizio"]):
				vecchia = v
		if not vecchia.is_empty():
			_ferma_voce_script(vecchia)
			return vecchia
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	var bus_idx := _crea_bus_script()
	p.bus = AudioServer.get_bus_name(bus_idx)
	var panner := AudioEffectPanner.new()
	AudioServer.add_bus_effect(bus_idx, panner, 0)
	var v := {"player": p, "bus": bus_idx, "panner": panner, "nome": "", "file": "", "restanti": 0,
		"attiva": false, "inizio": 0}
	p.finished.connect(func(): _script_finita(v))
	_script_voci.append(v)
	return v

## Fa partire un suono chiesto dallo script del tavolo (vedi il commento del blocco). true se è partito (o se la voce
## useSame stava già suonando ed è stata aggiornata).
func suona_script(dati: Dictionary) -> bool:
	if Engine.is_editor_hint() or Parametri.senza("audio"):
		return false
	var nome := str(dati.get("nome", "")).to_lower()
	var file := str(dati.get("file", ""))
	if nome == "" or file == "":
		return false
	var rip := int(dati.get("ripetizioni", 1))
	var usesame := bool(dati.get("usesame", false))
	var restart := bool(dati.get("restart", true))
	# AudioPlayer.cpp 726-733: con restart si fermano TUTTE le copie di quel suono prima di far partire la nuova
	if restart:
		ferma_script(nome)
	if OS.has_feature("web") and _e_un_brano_web(file):
		return _brani_web.suona(nome, file, float(dati.get("guadagno", 1.0)), rip, not usesame)
	# AudioPlayer.cpp 734-741: si riusa la prima voce del suono con useSame || restart || !IsPlaying(); altrimenti nuova
	var voce: Variant = null
	for v in _script_voci:
		if str(v["nome"]) != nome:
			continue
		if usesame or restart or not bool(v["attiva"]):
			voce = v
			break
	if voce == null:
		voce = _nuova_voce_script()
	var p: AudioStreamPlayer = voce["player"]
	# SoundPlayer.cpp 397-398: se la voce scelta sta GIÀ suonando (useSame) NON riparte da capo: volume/pan/tono e basta
	var in_corso := bool(voce["attiva"]) and p.playing
	if str(voce["nome"]) != nome:
		_voce_persa(str(voce["nome"]))
	voce["nome"] = nome
	voce["file"] = file
	p.volume_db = linear_to_db(clampf(float(dati.get("guadagno", 1.0)), 0.0001, 4.0))
	p.pitch_scale = maxf(float(dati.get("tono", 1.0)), 0.001)
	(voce["panner"] as AudioEffectPanner).pan = clampf(float(dati.get("pan", 0.0)), -1.0, 1.0)
	if in_corso:
		return true
	var s := _carica_suono_script(file, rip < 0)
	if s == null:
		voce["attiva"] = false
		voce["restanti"] = 0
		return false
	# 26/12/2026: i brani (lunghi) seguono il volume «Musica» del menu, gli effetti «Effetti»
	# S1 (01/01/2027): vale su PC come nel browser; `brani_in_musica = false` (--musica_negli_effetti) torna come prima
	if brani_in_musica:
		AudioServer.set_bus_send(int(voce["bus"]), "Musica" if s.get_length() >= BRANO_DA else "Effetti")
	p.stream = s
	voce["restanti"] = rip
	voce["attiva"] = true
	voce["inizio"] = Time.get_ticks_msec()
	p.play()
	return true

## Fine naturale di una voce dello script: -1 = ciclo (di solito il flusso in loop non finisce; se finisce riparte),
## n = altre ripetizioni. A zero la voce si ferma.
func _script_finita(voce: Dictionary) -> void:
	if not bool(voce["attiva"]):
		return
	var r := int(voce["restanti"])
	if r > 0:
		r -= 1
		voce["restanti"] = r
	if r == 0:
		voce["attiva"] = false
		_voce_persa(str(voce["nome"]))
		return
	var p: AudioStreamPlayer = voce["player"]
	p.play()

func _ferma_voce_script(voce: Dictionary) -> void:
	voce["attiva"] = false
	voce["restanti"] = 0
	var p: AudioStreamPlayer = voce["player"]
	if p.playing:
		p.stop()
	_voce_persa(str(voce["nome"]))

## F11: una voce non è più viva (ferma, finita o cambiata): il C++ smette di aggiornarla.
func _voce_persa(nome: String) -> void:
	if motore_voci != null and is_instance_valid(motore_voci) and nome != "":
		motore_voci.script_voce_persa(nome)

## F11: la PRIMA voce dello script con quel nome (senza maiuscole) se è attiva, in ciclo e sta suonando; altrimenti {}.
func voce_di(nome: String) -> Dictionary:
	var nl := nome.to_lower()
	for v in _script_voci:
		if str(v["nome"]) != nl:
			continue
		if bool(v["attiva"]) and int(v["restanti"]) < 0 and (v["player"] as AudioStreamPlayer).playing:
			return v
		return {}
	return {}

## StopSound: ferma tutte le voci di quel suono (per nome, senza maiuscole).
func ferma_script(nome: String) -> void:
	var nl := nome.to_lower()
	if _brani_web != null:
		_brani_web.ferma(nl)
	for v in _script_voci:
		if str(v["nome"]) == nl and bool(v["attiva"]):
			_ferma_voce_script(v)

## menu3: zittisce tutte le voci dello script (NUOVA PARTITA riapre il tavolo da capo).
func ferma_tutto_script() -> void:
	for v in _script_voci:
		if bool(v["attiva"]):
			_ferma_voce_script(v)
	if _brani_web != null:
		_brani_web.ferma_tutto()

## Prove (A1b): le voci dello script ACCESE per quel nome (nome vuoto = tutte). Ogni voce è un dizionario con player,
## bus, panner, nome, file, restanti: serve a controllare pan (panner del bus), tono (pitch_scale) e identità della voce.
func voci_script(nome := "") -> Array:
	var nl := nome.to_lower()
	var out: Array = []
	for v in _script_voci:
		if bool(v["attiva"]) and (nl == "" or str(v["nome"]) == nl):
			out.append(v)
	return out


# ================================================================ effetti
func suona(nome: String, volume_extra := 0.0, tono := 1.0) -> void:
	if Engine.is_editor_hint():
		return
	if Parametri.senza("audio"):
		return
	_mutex.lock()
	var s: AudioStream = _suoni.get(nome)
	_mutex.unlock()
	if s == null or not SUONI.has(nome):
		return
	var d: Array = SUONI[nome]
	var ora := Time.get_ticks_msec() / 1000.0
	if ora - float(_ultimo.get(nome, -10.0)) < d[3]:
		return
	var copie := 0
	for g in _voci:
		if g.playing and _info.get(g, ["", 0])[0] == nome:
			copie += 1
	if copie >= d[2]:
		return
	var scelto: AudioStreamPlayer = null
	for g in _voci:
		if not g.playing:
			scelto = g
			break
	if scelto == null:   # tutte occupate: ruba la voce con priorità più bassa
		var minima := 99
		for g in _voci:
			var pr: int = _info.get(g, ["", 0])[1]
			if pr < minima:
				minima = pr
				scelto = g
		if minima > d[1]:
			return
	_ultimo[nome] = ora
	_info[scelto] = [nome, d[1]]
	scelto.bus = d[0]
	scelto.stream = s
	scelto.volume_db = d[4] + volume_extra
	scelto.pitch_scale = tono
	scelto.play()

# ================================================================ musica e ambiente
## Canzoni tra cui scegliere (22/11): [[file, titolo], ...] da config/gioco.cfg [musica] brani. Senza la sezione:
## solo "main" (gli altri flipper restano come prima).
func brani() -> Array:
	var b = Parametri.valore("musica", "brani", [])
	var out: Array = []
	for x in b:
		if _carica_file("music", str(x[0])) != null:
			out.append(x)
	return out

var _casuale := ""                   # canzone estratta per questa partita (modalità «casuale»)

## File della canzone del gioco adesso: quella scelta nel menu, oppure quella estratta per la partita.
func brano_scelto() -> String:
	var lista := brani()
	if lista.is_empty():
		return "main"
	var scelta := str(Parametri.valore("musica", "scelta", "casuale"))
	if scelta != "casuale":
		for x in lista:
			if str(x[0]) == scelta:
				return scelta
		return str(lista[0][0])
	if _casuale == "":
		_estrai()
	return _casuale

## R8E: il brano che l'audio sta suonando adesso ("" = nessuno). Serve alle prove per dire se è partito davvero.
func in_corso() -> String:
	return _brano

## Modalità casuale: una canzone a caso, diversa dall'ultima (se ce n'è più di una).
func _estrai() -> void:
	var lista := brani()
	if lista.is_empty():
		return
	var scelte: Array = []
	for x in lista:
		if str(x[0]) != _casuale or lista.size() == 1:
			scelte.append(str(x[0]))
	_casuale = scelte[randi() % scelte.size()]

## Chiamata dal menu quando si cambia la scelta: la musica cambia subito (con dissolvenza).
func applica_scelta() -> void:
	if str(Parametri.valore("musica", "scelta", "casuale")) == "casuale":
		_estrai()
	var nome := _brano
	_brano = ""
	if nome != "":
		musica(nome)

## `volume_db` = correzione del brano (R8E: il guadagno delle musiche del tavolo importato). Il volume del canale
## «Musica» del menu resta quello che vale sempre (bus Musica): la correzione si somma a quello.
var _musica_volume_db := 0.0

func musica(nome: String, dissolvenza := 1.2, volume_db := 0.0) -> void:
	if Engine.is_editor_hint():
		return
	if Parametri.senza("audio"):
		return
	if nome == _brano:
		return
	# nuova partita (dall'attesa alla partita): in modalità casuale si estrae un'altra canzone
	if nome == "main" and _brano == "attract" and str(Parametri.valore("musica", "scelta", "casuale")) == "casuale":
		_estrai()
	_brano = nome
	_musica_volume_db = float(volume_db)
	var s := _carica_file("music", brano_scelto() if nome == "main" else nome)
	var tono := 1.0
	if s == null:
		# mancano le versioni dedicate: si usa la canzone del gioco, più veloce per il multiball
		s = _carica_file("music", brano_scelto())
		if nome == "multiball":
			tono = 1.08
		elif nome == "attract":
			tono = 0.94
	if s == null:
		_musica.stop()
		_musica.stream = null          # nessun brano: il controllo di sicurezza non deve farlo ripartire
		return
	# Stesso file già in riproduzione (es. il multiball usa il brano principale più veloce): niente secondo
	# lettore con lo stesso file. Si cambia solo la velocità di quello che suona. (18/11: due lettori sullo stesso
	# file durante la dissolvenza facevano chiudere il gioco su Android.)
	if s == _musica.stream and _musica.playing:
		if _tw_musica and _tw_musica.is_valid():
			_tw_musica.kill()
		_tono = tono
		_tw_musica = create_tween()
		_tw_musica.tween_property(_musica, "pitch_scale", tono, 0.6)
		_musica.volume_db = float(_musica_volume_db)
		_musica_b.stop()
		return
	# Una dissolvenza ancora in corso va fermata: altrimenti, a fine corsa, spegnerebbe il lettore che nel
	# frattempo è tornato a suonare il brano nuovo (la musica si fermava e non ripartiva più).
	if _tw_musica and _tw_musica.is_valid():
		_tw_musica.kill()
	if _tw_stacco and _tw_stacco.is_valid():
		_tw_stacco.kill()
	var vecchio := _musica
	_musica = _musica_b
	_musica_b = vecchio
	_musica.stream = s
	_musica.pitch_scale = tono
	_tono = tono
	_musica.volume_db = float(_musica_volume_db) - 40.0
	_musica.play()
	_tw_musica = create_tween().set_parallel()
	_tw_musica.tween_property(_musica, "volume_db", float(_musica_volume_db), dissolvenza)
	_tw_musica.tween_property(vecchio, "volume_db", -40.0, dissolvenza)
	_tw_musica.chain().tween_callback(func():
		if vecchio != _musica:
			vecchio.stop())

## Breve stacco musicale (jackpot): abbassa la musica e suona l'effetto.
func stacco(nome: String) -> void:
	if Engine.is_editor_hint():
		return
	if _tw_stacco and _tw_stacco.is_valid():
		_tw_stacco.kill()
	_tw_stacco = create_tween()
	_tw_stacco.tween_property(_musica, "volume_db", float(_musica_volume_db) - 12.0, 0.1)
	_tw_stacco.tween_interval(1.4)
	_tw_stacco.tween_property(_musica, "volume_db", float(_musica_volume_db), 0.6)
	suona(nome)

## Controllo di sicurezza: se il brano richiesto non sta suonando (per qualsiasi motivo), riparte.
var _t_controllo := 0.0
func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _da_preparare.is_empty():
		_prepara_un_poco()
	_t_controllo += delta
	if _t_controllo < 1.0:
		return
	_t_controllo = 0.0
	if _brano != "" and _musica.stream != null and not _musica.playing and not (_tw_musica and _tw_musica.is_running()):
		_musica.volume_db = float(_musica_volume_db)
		_musica.pitch_scale = _tono
		_musica.play()

func ambiente(nome: String) -> void:
	if Engine.is_editor_hint():
		return
	var s: AudioStream = _carica_file("ambience", nome)
	if s == null:
		_mutex.lock()
		s = _suoni.get("amb_" + nome)
		_mutex.unlock()
	if s == null:
		_ambiente.stop()
		return
	if _ambiente.stream == s and _ambiente.playing:
		return
	_ambiente.stream = s
	_ambiente.volume_db = -10.0
	_ambiente.play()

func stato_musica() -> String:
	return _brano

# ================================================================ segnaposto generati dal codice
## Suono generato dal codice. In coda c'è un pezzetto di silenzio (CODA_SICUREZZA campioni): il motore audio,
## quella lettura faceva chiudere il gioco all'Assalto dei Fantasmi (18/11, registro del crash: thread AudioTrack).
const CODA_SICUREZZA := 256

func _wav(durata: float, f: Callable, ciclo := false) -> AudioStreamWAV:
	var n := int(durata * RATE)
	var dati := PackedByteArray()
	dati.resize((n + CODA_SICUREZZA) * 2)
	dati.fill(0)
	for i in n:
		var t := float(i) / RATE
		dati.encode_s16(i * 2, int(clampf(f.call(t), -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = dati
	if ciclo:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s

func _note(note: Array, dn: float, timbro := 1.0, coda := 0.3) -> AudioStreamWAV:
	return _wav(dn * note.size() + coda, func(t: float) -> float:
		var k := mini(int(t / dn), note.size() - 1)
		var tl := t - k * dn
		var fr: float = note[k]
		return (sin(TAU * fr * tl) * 0.55 + sin(TAU * fr * 2.0 * tl) * 0.22 * timbro + sin(TAU * fr * 3.0 * tl) * 0.08 * timbro) * exp(-tl * 5.0) * 0.8)

func _rumore() -> float:
	return randf() * 2.0 - 1.0

func _genera_segnaposto() -> void:
	var g := {}
	g["jackpot_spazio"] = _wav(1.4, func(t):
		var k := int(t / 0.09)
		var f := 520.0 * pow(1.26, float(k % 8))
		return sin(TAU * f * t) * 0.35 * exp(-fmod(t, 0.09) * 18.0) + sin(TAU * (900.0 + 600.0 * sin(t * 7.0)) * t) * 0.12 * exp(-t * 1.5))
	g["multiball_spazio"] = _wav(2.2, func(t): return (sin(TAU * (60.0 + 180.0 * t) * t) * 0.45 + sin(TAU * (240.0 + 520.0 * t) * t) * 0.2) * (0.6 + 0.4 * sin(TAU * 8.0 * t)) * minf(t * 4.0, 1.0) * minf((2.2 - t) * 3.0, 1.0))
	g["corsia_spazio"] = _wav(0.14, func(t): return sin(TAU * (1200.0 + 2400.0 * t) * t) * 0.4 * exp(-t * 22.0))
	g["portale"] = _wav(0.7, func(t): return (_rumore() * 0.25 + sin(TAU * (900.0 - 1100.0 * t) * t) * 0.35) * sin(PI * t / 0.7))
	g["portale_uscita"] = _wav(0.5, func(t): return (_rumore() * 0.2 + sin(TAU * (200.0 + 1500.0 * t) * t) * 0.35) * sin(PI * t / 0.5))
	g["pozzo"] = _wav(1.0, func(t): return sin(TAU * (140.0 - 60.0 * t) * t) * 0.5 * (0.7 + 0.3 * sin(TAU * 12.0 * t)) * exp(-t * 2.0))
	g["magnete"] = _wav(0.45, func(t): return signf(sin(TAU * 120.0 * t)) * 0.22 * (0.6 + 0.4 * sin(TAU * 30.0 * t)) * exp(-t * 3.0))
	g["bumper"] = _wav(0.22, func(t): return (sin(TAU * (170.0 - t * 300.0) * t) * 0.8 + _rumore() * exp(-t * 70.0) * 0.6) * exp(-t * 15.0))
	g["fionda"] = _wav(0.09, func(t): return (_rumore() * 0.6 + sin(TAU * 820.0 * t) * 0.4) * exp(-t * 55.0))
	g["paletta"] = _wav(0.07, func(t): return (_rumore() * 0.5 + sin(TAU * 140.0 * t) * 0.6) * exp(-t * 70.0))
	g["bersaglio"] = _wav(0.12, func(t): return (sin(TAU * 600.0 * t) * 0.5 + _rumore() * 0.3) * exp(-t * 40.0))
	g["ciurma"] = _wav(0.25, func(t): return (sin(TAU * (300.0 - t * 600.0) * t) * 0.6 + _rumore() * exp(-t * 50.0) * 0.5) * exp(-t * 12.0))
	g["campana"] = _wav(0.8, func(t): return (sin(TAU * 1320.0 * t) * 0.5 + sin(TAU * 1980.0 * t) * 0.25 + sin(TAU * 2640.0 * t) * 0.1) * exp(-t * 5.0))
	g["moneta"] = _note([988.0, 1319.0], 0.07, 0.3, 0.2)
	g["monete"] = _wav(1.0, func(t): return sin(TAU * (1200.0 + 600.0 * sin(t * 60.0)) * t) * (0.5 + 0.5 * signf(sin(t * 90.0))) * exp(-t * 2.5) * 0.4)
	g["forziere"] = _wav(0.6, func(t): return (sin(TAU * 70.0 * t) * 0.8 * exp(-t * 8.0) + sin(TAU * (220.0 + 40.0 * sin(t * 30.0)) * t) * 0.25 * exp(-t * 3.0)))
	g["cannone"] = _wav(1.1, func(t): return (_rumore() * 0.9 * exp(-t * 4.5) + sin(TAU * 48.0 * t) * 0.7 * exp(-t * 3.0)))
	g["lancio"] = _wav(0.3, func(t): return (sin(TAU * (260.0 + t * 1000.0) * t) * 0.4 + _rumore() * 0.3) * exp(-t * 10.0))
	g["spinner"] = _wav(0.03, func(t): return sin(TAU * 2300.0 * t) * exp(-t * 150.0))
	g["rampa"] = _wav(0.7, func(t): return _rumore() * sin(PI * t / 0.7) * 0.35 * (0.6 + 0.4 * sin(TAU * (10.0 + t * 40.0) * t)))
	g["rampa_fine"] = _wav(0.35, func(t): return (sin(TAU * 900.0 * t) * 0.3 + _rumore() * 0.3) * absf(sin(t * 80.0)) * exp(-t * 6.0))
	g["jackpot"] = _note([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.1)
	g["super_jackpot"] = _note([392.0, 523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0], 0.11, 1.0, 0.6)
	g["multiball"] = _wav(2.0, func(t): return (sin(TAU * (380.0 + 260.0 * sin(TAU * 2.0 * t)) * t) * 0.35 + sin(TAU * 880.0 * t) * 0.15 * absf(sin(t * 12.0))) * minf(t * 5.0, 1.0) * minf((2.0 - t) * 4.0, 1.0))
	g["missione_inizio"] = _wav(1.2, func(t): return (sin(TAU * 147.0 * t) + 0.5 * sin(TAU * 294.0 * t) + 0.3 * sin(TAU * 441.0 * t)) * 0.35 * minf(t * 6.0, 1.0) * exp(-t * 1.5))
	g["missione_completa"] = _note([523.0, 523.0, 784.0, 1047.0], 0.13, 1.0, 0.6)
	g["missione_fallita"] = _note([440.0, 392.0, 330.0, 262.0], 0.16, 0.6, 0.5)
	g["tuono"] = _wav(2.2, func(t): return _rumore() * (exp(-t * 2.0) * 0.8 + 0.3 * exp(-absf(t - 0.4) * 8.0)) * (0.5 + 0.5 * sin(TAU * 30.0 * t)))
	g["tilt"] = _wav(0.6, func(t): return signf(sin(TAU * 110.0 * t)) * 0.3 * exp(-t * 2.5))
	g["avviso"] = _wav(0.3, func(t): return signf(sin(TAU * 220.0 * t)) * 0.25 * exp(-t * 6.0))
	g["scarico"] = _wav(0.6, func(t): return sin(TAU * (120.0 - t * 80.0) * t) * 0.7 * exp(-t * 5.0))
	g["segreto"] = _wav(1.2, func(t): return sin(TAU * (800.0 + 1200.0 * t) * t) * 0.25 * sin(PI * t / 1.2) + sin(TAU * 2000.0 * t) * 0.1 * absf(sin(t * 40.0)) * exp(-t * 2.0))
	g["lock"] = _wav(0.5, func(t): return (sin(TAU * 520.0 * t) * 0.3 + _rumore() * 0.3) * absf(sin(t * 50.0)) * exp(-t * 5.0))
	g["passaggio"] = _wav(1.4, func(t): return sin(TAU * (90.0 + 20.0 * sin(t * 9.0)) * t) * 0.4 * exp(-t * 1.5) + _rumore() * 0.15 * sin(PI * t / 1.4))
	g["skill"] = _note([784.0, 988.0, 1175.0, 1568.0], 0.07)
	g["combo"] = _note([659.0, 880.0], 0.06)
	g["pallina_extra"] = _note([523.0, 659.0, 784.0, 659.0, 784.0, 1047.0], 0.09)
	g["accensione"] = _note([392.0, 523.0, 659.0, 784.0, 659.0, 784.0, 1047.0, 784.0, 1047.0, 1319.0], 0.14, 1.0, 0.8)
	g["menu"] = _wav(0.05, func(t): return sin(TAU * 1500.0 * t) * exp(-t * 80.0) * 0.5)
	# voci: risata del fantasma (ha-ha-ha con vibrato) e borbottio del capitano (sintetici)
	g["risata"] = _wav(1.4, func(t): return sin(TAU * (330.0 + 40.0 * sin(TAU * 6.0 * t) - t * 80.0) * t) * maxf(sin(TAU * 4.5 * t), 0.0) * 0.45 * exp(-t * 0.8))
	g["voce_capitano"] = _wav(1.0, func(t): return (fmod(t * 95.0, 1.0) * 2.0 - 1.0) * (0.5 + 0.5 * sin(TAU * 5.0 * t)) * 0.3 * minf(t * 8.0, 1.0) * exp(-t * 1.8))
	g["colpo_capitano"] = _wav(0.4, func(t): return (fmod(t * 70.0, 1.0) * 2.0 - 1.0) * 0.4 * exp(-t * 7.0))
	# ambienti in loop
	g["amb_mare"] = _wav(6.0, func(t): return _rumore() * (0.12 + 0.1 * (0.5 + 0.5 * sin(TAU * t / 6.0))), true)
	g["amb_tempesta"] = _wav(4.0, func(t): return _rumore() * (0.22 + 0.08 * sin(TAU * t / 4.0)), true)
	_mutex.lock()
	for nome in g:
		if not _suoni.has(nome):
			_suoni[nome] = g[nome]
			_segnaposto[nome] = true
	_pronti = true
	_mutex.unlock()
