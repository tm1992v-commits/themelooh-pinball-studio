# SPDX-License-Identifier: GPL-3.0-or-later
## CARICA LO SCRIPT VERO DI UN TAVOLO VPX (pack) E AVVIA GLI EVENTI Init/Animate COME VUPIICS (S2b2 + S2b3 + S2b4 + S2b5, 16/12/2026).
## Come VUPIICS (avvio dello script): registra il tavolo (parte 1, col nome di
## table.json), l'oggetto globale con GLOBALMEMBERS («GlobalTable», parte 0), le raccolte e tutti i pezzi
## nell'ordine di table.json (parts / collections), POI esegue script.vbs e, anche se ha dato errore, chiama
## <nome tavolo>_Init e per ogni pezzo <Nome>_Init (+ <Nome>_Animate per TIPI_ANIMATE), come player.cpp 1001-1013.
## I pezzi NON sono ancora collegati alla fisica (S2c): le proprietà scritte si
## ricordano, quelle mai scritte si leggono dai valori che la cottura di VUPIICS esporta in editor2d.json (S2c2a2:
## tavolo.proprieta e elementi[{nome, tipo, proprieta}]), e tutto il resto risponde in modo PERMISSIVO contando l'uso
## in «uso» (per sapere quali membri servono davvero a S2c). Con severo = true il resto risponde [false] e lo script si
## ferma con l'errore che nomina la riga. Il JSON del pack NON è più fonte di valori (S1 tolta): serve solo per
## script.vbs, ordine dei pezzi, tipi e raccolte.
class_name ScriptTavoloVPX
extends RefCounted

## W1 (25/12/2026): editor2d.json letto una volta sola, con cache leggera (qui non serve «urti_tutti»).
const LetturaCottura = preload("res://addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd")
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")
## Motore degli script scritti in GDScript (script.gd nel pack).
const MotoreScriptGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/motore_script_gd.gd")
## CL3: convenzione HighScore/HighScoreName/CheckHighscore dei tavoli con lo script (riscrittura e istruzioni record).
const ClassificaScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/classifica_script.gd")

## L1 (17/12/2026): lo script ha SCRITTO State, BlinkPattern o BlinkInterval di una parte di tipo luce
## (tipo dalla cottura / table.json, non dal nome). nome = nome del pezzo, membro = come lo scrive lo script,
## valore = il valore scritto. Il valore resta anche in _memoria (la lettura dallo script non cambia).
signal luce_scritta(nome: String, membro: String, valore)
## LightSeq.Play / StopPlay chiamati dallo script: nome del pezzo, metodo ("play"/"stopplay"), argomenti.
signal sequenza_comandata(nome: String, metodo: String, args: Array)
## CL3: fine partita di un tavolo con lo script: il punteggio va alla classifica di TPS (il nome lo chiede TPS).
signal partita_finita(punti: int)

## A1a (18/12/2026): lo script ha chiamato PlaySound/PlaySoundAt (dati già calcolati con le formule di VUPIICS:
## guadagno lineare, pan, fade, ripetizioni, tono, restart, usesame, più nome/file/output_target) e StopSound.
## Chi suona (motore/audio.gd) ascolta questi segnali. La lettura e la risposta allo script restano [true, null].
signal suono_script(dati: Dictionary)
signal suono_fermato(nome: String)

## TC1: nomi e tipi dell'API di script di VPX (costanti dell'oggetto globale, tipo COM del valore dei membri
## dei pezzi, nome della classe di ogni pezzo), composti da regole in nomi_script.gd.
const NomiScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/nomi_script.gd")

## Versione di VUPIICS letta dagli script (ScriptGlobalTable.cpp 1158-1186: 10.9.0, GIT_REVISION 9999).
const VERSIONE_VPX := {
	"version": 10900, "versionmajor": 10, "versionminor": 9, "versionrevision": 0, "vpbuildversion": 10900.9999,
}

## Membri di ITableGlobal (motore_vpx/nomi_script.gd), in minuscolo.
const GLOBALI := [
	"activeball", "activetable", "addcreditkey", "addobject", "beginmodal", "candrop", "centertiltkey", "closeserial",
	"creatpluginobject", "createpluginobject", "disablestaticprerendering", "displaytexture", "dmdcoloredpixels",
	"dmdheight", "dmdpixels", "dmdwidth", "endmodal", "endmusic", "exitgame", "fireknocker", "flushserial", "frameindex",
	"gametime", "getballs", "getcustomparam", "getelementbyname", "getelements", "getmaterial", "getmaterialphysics",
	"getplayerhwnd", "getserialdevices", "gettextfile", "joycustomkey", "leftflipperkey", "leftmagnasave", "lefttiltkey",
	"loadtexture", "loadvalue", "lockbarkey", "materialcolor", "mechanicaltilt", "musicdirectory", "musicvolume",
	"nightday", "nudge", "nudgegetcalibration", "nudgesensorstatus", "nudgesetcalibration", "nudgetiltstatus",
	"openserial", "platformbits", "platformcpu", "platformos", "playmusic", "playsound", "playsoundat", "plungerkey",
	"precisegametime", "pushnotification", "quitplayer", "readserial", "renderingmode", "rightflipperkey",
	"rightmagnasave", "righttiltkey", "savevalue", "scriptsdirectory", "setting", "setupserial", "showcursor", "showdt",
	"showfss", "startgamekey", "stopsound", "systemtime", "tablesdirectory", "updatematerial", "updatematerialphysics",
	"userdirectory", "version", "versionmajor", "versionminor", "versionrevision", "vpbuildversion", "vpxactionkey",
	"windowheight", "windowwidth", "writeserial", "stagedleftflipperkey", "stagedrightflipperkey",
]

## Tipi di pezzo che, in VUPIICS (player.cpp 1007-1013), ricevono anche <Nome>_Animate subito dopo <Nome>_Init.
## I nomi sono i $type di table.json (importa_vpx.gd usa «dispreel»; «reel» accettato come alias).
const TIPI_ANIMATE := ["bumper", "dispreel", "reel", "flipper", "gate", "hittarget", "light", "spinner", "trigger"]

## S2c3 (17/12/2026): I TASTI DI VPX. Nomi delle proprietà globali dello script → id dell'azione in VUPIICS.
## In VUPIICS ogni azione ha un id = indice in m_inputActions (InputManager::AddAction, InputManager.cpp 1183-1188),
## assegnato in CreateInputActions nell'ordine delle righe 894-920; i getter di ScriptGlobalTable (ScriptGlobalTable.cpp
## 224-357) danno `0x10000 | id`. Gli stessi numeri arrivano come argomento di <Tavolo>_KeyDown/KeyUp quando l'azione
## si preme o si lascia (InputManager.cpp 835-840 azioni, 859-862 palette, 876-878 spinte, 944-946 uscita).
const TASTI_VPX := {
	"leftflipperkey": "LeftFlipper", "rightflipperkey": "RightFlipper",
	"stagedleftflipperkey": "LeftStagedFlipper", "stagedrightflipperkey": "RightStagedFlipper",
	"leftmagnasave": "LeftMagna", "rightmagnasave": "RightMagna",
	"lefttiltkey": "LeftNudge", "righttiltkey": "RightNudge", "centertiltkey": "CenterNudge",
	"plungerkey": "LaunchBall", "startgamekey": "Start", "addcreditkey": "Credit1", "addcreditkey2": "Credit2",
	"mechanicaltilt": "Tilt", "lockbarkey": "Lockbar", "exitgame": "ExitGame",
}
## Ordine di CreateInputActions (InputManager.cpp 894-920): il nome dell'azione → indice (= actionId).
const AZIONI_VPX := [
	"LeftFlipper", "RightFlipper", "LeftStagedFlipper", "RightStagedFlipper", "LeftMagna", "RightMagna",
	"UIUp", "UIDown", "UILeft", "UIRight", "LaunchBall", "LeftNudge", "RightNudge", "CenterNudge", "Tilt",
	"Credit1", "Credit2", "Credit3", "Credit4", "Start", "ExtraBall", "Lockbar", "Pause", "PerfOverlay", "ExitGame",
]
## Il numero che VPX dà come keycode per un'azione (0x10000 | id, ScriptGlobalTable.cpp:226 e InputManager.cpp:859).
static func codice_tasto(azione_vpx: String) -> int:
	var i := AZIONI_VPX.find(azione_vpx)
	return (0x10000 | i) if i >= 0 else -1

## Classi COM registrate dai plugin di VUPIICS (minuscolo): le stesse che ApplyScriptCOMObjectOverrides riscrive
## (VPXPluginAPIImpl.cpp 480-505 + SetCOMObjectOverride dei plugin: PUP, FlexDMD, B2S, WMP). NON c'è
const CLASSI_PLUGIN := [
	"pinupplayer.pindisplay", "flexdmd.flexdmd", "ultradmd.dmdobject", "b2s.server", "wmplayer.ocx",
]

## Limite di oggetti muti dei plugin per caricamento (S2b5): oltre, CreatePluginObject e i membri a catena
## rispondono vuoto e si annota una volta sola l'errore «troppi oggetti muti dei plugin».
const MAX_OGGETTI_MUTI_PLUGIN := 10000

var severo := false:
	set(v):
		severo = v
		_aggiorna_veloci()
## S2b5: come i plugin di VUPIICS (player.cpp 210-224, «Enable» predefinito false), se false NON si riscrive
## CreateObject("classe di plugin") → CreatePluginObject("classe") (comportamento S2b3). Default true per TPS.
var plugin_attivi := true
## CL3: classifica di TPS anche nei tavoli con lo script. Si imposta PRIMA di carica(); NON si azzera in _azzera_stato:
## con false niente riscrittura, nessun partita_finita, _convenzione_record resta false (lo script scrive il nome come sempre).
var classifica_accesa := true
var _convenzione_record := false
var _classifica_da_script := false
## CL3b: vero quando il giocatore ha premuto Start: il ripiego di _salva_valore manda i record solo dopo.
var _start_premuto := false

## Nome stabile del tabellone per Table1.Filename (FlexDMD): il tabellone legge le immagini dalla cartella «images» del pack.
var _file_vpx_tavolo := ""
var _motore = null
## Vero se lo script del pack è script.gd (motore in GDScript) invece di script.vbs.
var _in_gdscript := false
var _pack := ""
var _cartelle_script: Array = []
var _nome_tavolo := ""
var _testo_script := ""
var _caricato := false
var _avvio_ok := false
var _uscito := false
## SaveValue/LoadValue: un file per tavolo, letto alla prima chiamata; mai letto/scritto se valori_su_disco e' falso.
var valori_su_disco := true
var _valori_cfg: ConfigFile = null
var _sezioni_vere := {}    # sezione minuscola -> grafia usata nel file
var _chiavi_vere := {}     # "sezione\nchiave" in minuscolo -> grafia usata nel file
var _valori_avvisato := false

var _globali_set := {}
## S2c2a2: valori delle proprietà dalla cottura di VUPIICS (editor2d.json, cartella data a carica()).
var _cottura := ""
const TabelloneComandi := preload("res://addons/themelooh_pinball_studio/motore_vpx/tabellone_comandi.gd")
var _tabellone = null
var _valori_tavolo := {}    # nome proprietà minuscolo -> valore (tavolo.proprieta)
var _valori_pezzi := {}     # nome pezzo minuscolo -> {nome proprietà minuscolo: valore}
var _nomi_elementi := {}    # nome minuscolo -> nome come scritto nella cottura
var _tipi_cottura := {}     # L1: nome minuscolo -> tipo dell'elemento nella cottura («luce», ...)
var _senza_valori: Array = []   # nomi dei pezzi/elementi senza voce corrispondente (pack ↔ cottura)
var _avvisi: Array = []
var _pezzi := {}            # parte (int) -> {"nome", "tipo", "dati", "valori"}
var _raccolte := {}         # parte (int) -> {"nome", "tipo", "parti": [parte...]}
var _plugin := {}           # parte (int) -> {"classe"} (oggetti muti dei plugin, S2b4)
var _figli_plugin := {}     # "parte:membro:argomenti" -> parte del figlio muto (17/12: stesso membro, stesso figlio)
var _oggetti_plugin: Array = []   # classi dei plugin create dallo script, in ordine di prima creazione
var _per_nome := {}         # nome minuscolo -> parte
var _memoria := {}          # "parte:membro" -> valore scritto dallo script
## G5b (prestazioni, stessi valori): lo stesso di _memoria per parte -> {membro minuscolo: valore} (per valore_pezzo,
## che si chiama a centinaia per fotogramma nel disegno Play2D), e i nomi/membri gia' in minuscolo
var _memoria_n := {}
var _versione_parte := {}   # parte -> _versione_memoria dell'ultima scrittura: chi disegna rilegge solo i pezzi cambiati
var _solo_memoria_noti := {}        # parte -> true se il pezzo è flasher/primitive (solo da disegnare)
var _tipi_minuscoli := {}            # parte -> tipo del pezzo in minuscolo
var _luci_note := {}                 # parte -> bool (risultato di _e_luce)
var _veloci := false                # V2: risposte veloci del C++ attive
var _rinvia := false                # F5: il C++ rinvia le scritture ai pezzi solo-memoria
var _letture_accese := false        # F5: letture veloci accese (timer in corso)
var _bersagli_registrati := 0       # F5: quanti bersagli del mondo il C++ conosce
var _ricorda_valori := false        # F1: il C++ ricorda valori letti, orologio e suoni accesi
var _ricorda_tab := false           # F7: il C++ ricorda le risposte del tabellone
var _struttura_tab := -1            # F7: struttura totale del tabellone all'ultimo controllo
var _dalla_memoria := false         # F1: l'ultima lettura del pezzo viene da _memoria/_memoria_n
var _ricordabili := {}              # F1: parte -> true se light/flasher/primitive
var toccato := true                 # V3: nell'ultimo scatta_timer lo script può aver cambiato la fisica
var _specchi_pigri := false         # V3: specchi non ancora copiati: li copia la prima lettura che passa da qui
var _parti_fisiche := {}            # V2: parte -> bool (il pezzo può toccare la fisica)
var _minuscole := {}
## Aumenta a ogni scrittura dello script in _memoria: chi legge le proprieta' per disegnare (Play2DFonteTPS) tiene una
## cache per (parte, proprieta') e la butta quando questo numero cambia
var _versione_memoria := 0
var _prossima_parte := 2
var _n_pezzi := 0
var _n_raccolte := 0
## S2c2a: fisica vera (passata dal ponte), palline per lo script (parte stabile finché la pallina vive),
## proprietà ricordate in memoria (grafiche, Name, UserValue) e pallina attiva (ActiveBall, come VPX).
var _fisica = null
var _palline_parte := {}    # PallaVPX -> parte (int)
var _parte_palline := {}    # parte (int) -> PallaVPX
var _ball_memoria := {}     # parte (int) -> {proprietà: valore}
var _palla_attiva = null
## S2c2b1: stato dei pezzi comandati dallo script e portati nella fisica (Collidable/IsDropped/CanDrop/Enabled), letto
## la prima volta dai valori della cottura come VUPIICS legge m_d del pezzo.
var _stati_pezzi := {}
## VPX src/physics/physconst.h 58: Kicker::CreateBall → CreateSizedBall(DEFAULT_BALL_SIZE, 1.0).
const DEFAULT_BALL_SIZE := 25.0
const PALLINA_GRAFICHE := {
	"color": 0xFFFFFF, "image": "", "frontdecal": "", "decalmode": false, "bulbintensityscale": 1.0,
	"reflectionenabled": true, "playfieldreflectionscale": 1.0, "forcereflection": false, "visible": true,
}
const SCRITTURE_SPECIALI := {"name": true, "state": true, "blinkpattern": true, "blinkinterval": true}   # scritture che non sono solo memoria
const PALLINA_FUNZIONI := "Function GetBalls()\n\tDim tpsn, tpsi, tpsa\n\ttpsn = TpsBallsCount()\n\tIf tpsn <= 0 Then\n\t\tGetBalls = Array()\n\tElse\n\t\tReDim tpsa(tpsn - 1)\n\t\tFor tpsi = 0 To tpsn - 1\n\t\t\tSet tpsa(tpsi) = TpsBallAt(tpsi)\n\t\tNext\n\t\tGetBalls = tpsa\n\tEnd If\nEnd Function\n"

## Uso dei membri: _uso_n[tipo][membro][modo] -> quante volte (niente stringa formattata a ogni chiamata).
var _uso_n := {}
var _errori: Array = []
var _uscita: Array = []
var _file_letti: Array = []
var _file_mancanti := {}
## L1: scritture di State/BlinkPattern/BlinkInterval delle luci, in ordine: [[nome, membro, valore], ...].
## Serve a chi disegna (regia_luci_2d.gd) per riprendere lo stato dopo le Init, che girano prima della grafica.
var _scritture_luci: Array = []
## 26/12/2026: limiti degli elenchi. VUPIICS tiene solo il valore di adesso di ogni luce (light.cpp 958-967) e 4000 messaggi (DebuggerUI.h).
const MAX_SCRITTURE_LUCI := 1000
const MAX_USCITA := 4000
var _ultime_luci := {}                  # oltre il limite: "luce|membro" → ultima scrittura (un posto solo, sovrascritto)
## Light.Duration di VUPIICS (src/parts/light.cpp): parte -> [fine in ms, stato finale].
var _durate_luci := {}
## Comandi delle LightSeq in ordine, per chi si collega dopo le Init (al massimo gli ultimi 200).
var _comandi_sequenze: Array = []
## A1a: suoni del pack (<pack>/sounds/*.wav|mp3|ogg + sidecar .json), letti una volta sola.
## nome minuscolo -> {"nome", "file", "volume" (intero percento), "pan", "fade", "target", "freq" (0 se non nota)}.
var _suoni_pack := {}
var _suoni_letti := false
var suoni_tps := false                  # 27/12: tavolo con desc["suoni_meccanici"] = "tps": i rumori meccanici sono quelli di TPS
var _suoni_mancanti := {}          # nome minuscolo -> true (avviso una volta sola, come m_loggedSoundErrors)

var _ordine_pezzi: Array = []   # parti (int) dei pezzi, nell'ordine di table.json["parts"]
var _init_chiamate := 0
var _errori_script := 0

## S2c1a: timer per pezzo (come VUPIICS HitTimer + IEditable, ieditable.cpp 175-197, hittimer.cpp):
## parte (int) -> {"enabled", "raw" (m_timerInterval, grezzo), "interval" (HitTimer m_interval), "nextfire"}.
var _timer := {}
## E14b (20/12/2026): il caso dei suoni (PlaySound/PlaySoundAt: posizione casuale in stereo, AudioPlayer.cpp 686-691 di
## VUPIICS, che usa il proprio generatore del tavolo e non l'orologio) usa un generatore nostro con seme fisso: il
## randf() di Godot è seminato a caso all'avvio (e non tocca niente di ciò che si misura).
var _rng_suoni := RandomNumberGenerator.new()
## 20/12 (Opus): orologio di gioco e seme fisso SOLO per le prove ripetibili (banco, partite con --seme). Nel gioco
## normale lo script resta sull'orologio del PC come in VUPIICS (Randomize davvero casuale a ogni partita).
var orologio_di_gioco := false
var _timers_attivi: Array = []      # m_vht: parti dei timer accesi, in ordine
var _tempo_ms := 0                  # g_pplayer->m_time_msec: il tempo dell'ultimo scatta_timer
var _defer_timer_changes := false   # m_deferTimerChanges
var _changed_timer: Array = []      # m_changed_vht: [[parte, abilitato], ...]
## S2c1a: eventi (come VUPIICS EventProxy::FireVoidGroupEvent + IEditable::TimerSetup):
## parte (int) -> {"raccolte": [{"nome", "indice"}], "singolo": bool}
var _eventi_pezzo := {}
var _sub_timer := {}                 # parte (int) -> [[nome_sub, args]] per l'evento Timer (F2)
var _eventi_chiamati := {}          # nome Sub -> quante volte chiamata
var _opzioni := {}                   # chiave normalizzata -> valore (Table1.Option di VUPIICS, pintable.cpp 6965-7117)
var timer_scattati := 0

const TIMER_NEXT_INF := 0xFFFFFFFF
## Eventi che in VUPIICS passano da FireGroupEvent (raccolte con fire_events, poi il pezzo se m_singleEvents).
## Gli altri (LimitEOS, LimitBOS, Collide) passano da FireVoidEventParm: solo il pezzo.
const EVENTI_GRUPPO := ["hit", "unhit", "slingshot", "spin", "dropped", "raised", "timer", "anima"]


func _init() -> void:
	for n in GLOBALI:
		_globali_set[str(n)] = true


## S2c2a: la fisica del tavolo (la passa PonteScriptFisica, non si leggono variabili globali).
func imposta_fisica(fisica) -> void:
	_fisica = fisica
	_palline_parte.clear()
	_parte_palline.clear()
	_ball_memoria.clear()
	_palla_attiva = null


## S2c2a: pallina dell'evento in corso (ActiveBall), come m_pactiveball di VPX.
func imposta_palla_attiva(palla) -> void:
	if palla != null:
		_palla_attiva = palla
		if _motore != null and _motore.has_method("script_palla_attiva"):
			_motore.script_palla_attiva(int(_palline_parte.get(palla, -1)))


func _palline_vive() -> Array:
	if _fisica != null and _fisica.palline is Array:
		return _fisica.palline
	return []


## S2c2a: allinea le parti pallina alle palline vive: una parte nuova per ogni pallina, stabile finché vive;
## la pallina distrutta libera la sua parte e, se era quella attiva, ActiveBall passa alla prima (Player::DestroyBall).
func _sincronizza_palline() -> void:
	var vive := _palline_vive()
	# niente da fare se le palline sono le stesse dell'ultima volta (caso di quasi tutte le chiamate)
	if vive.size() == _palline_parte.size() and (_palla_attiva == null or _palline_parte.has(_palla_attiva)):
		var uguali := true
		for b in vive:
			if not _palline_parte.has(b):
				uguali = false
				break
		if uguali:
			return
	for b in _palline_parte.keys():
		if not vive.has(b):
			var p := int(_palline_parte[b])
			_palline_parte.erase(b)
			_parte_palline.erase(p)
			_ball_memoria.erase(p)
			if _palla_attiva == b:
				_palla_attiva = vive[0] if vive.size() > 0 else null
	for b in vive:
		if not _palline_parte.has(b):
			var p2 := _prossima_parte
			_prossima_parte += 1
			_palline_parte[b] = p2
			_parte_palline[p2] = b
			if _motore != null:
				_motore.script_imposta_classe(p2, NomiScript.nome_classe("ball"))
	if _palla_attiva != null and not vive.has(_palla_attiva):
		_palla_attiva = vive[0] if vive.size() > 0 else null
	if _motore != null and _motore.has_method("script_palla_attiva"):
		_motore.script_palla_attiva(int(_palline_parte.get(_palla_attiva, -1)) if _palla_attiva != null else -1)


## Un Dim finisce a fine riga, ai due punti (separatore di istruzioni VBScript) o al commento «'»: la riga
## «Dim a, b : a = GetBalls» USA GetBalls, non lo dichiara (18/12: su un tavolo vero 7227 errori di script prima).
static func _script_definisce(testo: String, nome: String) -> bool:
	var re := RegEx.new()
	if re.compile("(?i)(\\b(?:sub|function)\\s+" + nome + "\\b|\\bdim\\b[^\\r\\n:']*\\b" + nome + "\\b)") != OK:
		return false
	return re.search(testo) != null


## E11a (19/12/2026): azzera tutto lo stato dello script (pezzi, valori, timer, memoria, eventi) prima di caricare un
## pack o una scena di un tavolo disegnato. Stesso blocco che prima stava in cima a carica().
func _azzera_stato(motore, pack: String, cartelle_script: Array, cottura: String) -> void:
	_motore = motore
	_pack = str(pack)
	_cartelle_script = cartelle_script.duplicate()
	_cottura = str(cottura)
	_caricato = false
	_avvio_ok = false
	_uscito = false
	_valori_cfg = null
	_sezioni_vere.clear()
	_chiavi_vere.clear()
	_valori_avvisato = false
	valori_su_disco = _valori_ammessi_da_args()
	_errori.clear()
	_uscita.clear()
	_scritture_luci.clear()
	_ultime_luci.clear()
	_uso_n.clear()
	_file_letti.clear()
	_file_mancanti.clear()
	_valori_tavolo.clear()
	_valori_pezzi.clear()
	_nomi_elementi.clear()
	_tipi_cottura.clear()
	_luci_note.clear()
	_senza_valori.clear()
	_avvisi.clear()
	_pezzi.clear()
	_raccolte.clear()
	_plugin.clear()
	_tabellone = null
	_figli_plugin.clear()
	_oggetti_plugin.clear()
	_per_nome.clear()
	_memoria.clear()
	_memoria_n.clear()
	_versione_parte.clear()
	_parti_senza_specchi.clear()
	_solo_memoria_noti.clear()
	_tipi_minuscoli.clear()
	_luci_note.clear()
	_ricordabili.clear()
	_veloci = false
	_ricorda_valori = false
	_ricorda_tab = false
	_struttura_tab = -1
	_parti_fisiche.clear()
	_versione_memoria += 1
	_minuscole.clear()
	_ordine_pezzi.clear()
	_init_chiamate = 0
	_errori_script = 0
	_globali_set.clear()
	for n in GLOBALI:
		_globali_set[str(n)] = true
	_prossima_parte = 2
	_n_pezzi = 0
	_n_raccolte = 0
	_palline_parte.clear()
	_parte_palline.clear()
	_ball_memoria.clear()
	_palla_attiva = null
	_stati_pezzi.clear()
	_timer.clear()
	_parti_timer_dette = -1
	_timers_attivi.clear()
	_tempo_ms = 0
	_defer_timer_changes = false
	_changed_timer.clear()
	_eventi_pezzo.clear()
	_sub_timer.clear()
	_eventi_chiamati.clear()
	_convenzione_record = false
	_classifica_da_script = false
	_start_premuto = false
	timer_scattati = 0


## I valori delle proprietà dei pezzi dall'elenco «elementi» della cottura (o della scena di un tavolo disegnato):
## elementi[{nome, tipo, proprieta}] -> _valori_pezzi[nome minuscolo], _nomi_elementi, _tipi_cottura. E11a: usata sia da
## carica() (editor2d.json) sia da carica_scena() (scena costruita da TraduciEditor.scena_script).
func _valori_elementi(elenco_el) -> void:
	if not elenco_el is Array:
		return
	for el in elenco_el:
		if not (el is Dictionary):
			continue
		var nome_el := str((el as Dictionary).get("nome", ""))
		if nome_el == "":
			continue
		var nl := nome_el.to_lower()
		var pr_el: Dictionary = {}
		var ap = (el as Dictionary).get("proprieta", {})
		if ap is Dictionary:
			for k in (ap as Dictionary):
				var kl2 := str(k).to_lower()
				if not pr_el.has(kl2):
					pr_el[kl2] = (ap as Dictionary)[k]
		_valori_pezzi[nl] = pr_el
		_nomi_elementi[nl] = nome_el
		_tipi_cottura[nl] = str((el as Dictionary).get("tipo", "")).to_lower()
		_luci_note.clear()


## Carica il pack: table.json, raccolte, tutti i pezzi (ordinati per nome), script.vbs. Aggiunge TUTTI gli oggetti al
## motore PRIMA che lo script venga eseguito. cottura = cartella con editor2d.json di VUPIICS: da lì vengono i valori
## iniziali delle proprietà (vuota = nessun valore iniziale, tutto permissivo e avviso nel rapporto).
## S2c3: dati_cottura = lo stesso editor2d.json già letto (il contenuto «tavolo»+«elementi» che il tavolo si porta
## dentro, CaricaVPX.PARTI_MOTORE): si usa quando la cartella della cottura non c'è (gioco esportato). Se è pieno ha la
## precedenza sulla cartella.
## GD5: vero se lo script del pack è script.gd (motore in GDScript) invece di script.vbs.
func in_gdscript() -> bool:
	return _in_gdscript

## Restituisce true se il pack è pronto.
func carica(motore, pack: String, cartelle_script: Array, cottura := "", dati_cottura: Dictionary = {}) -> bool:
	_in_gdscript = str(pack) != "" and FileAccess.file_exists(str(pack).path_join("script.gd"))
	if _in_gdscript:
		motore = MotoreScriptGD.new()
	_azzera_stato(motore, pack, cartelle_script, str(cottura))
	if _motore == null:
		_errore("motore mancante")
		return false
	# nome stabile del tabellone per Table1.Filename: il tabellone legge le immagini dalla cartella «images» del pack
	_file_vpx_tavolo = _percorso_tavolo()
	if not _motore.script_carica(""):
		_errore("libreria VBScript non disponibile")
		return false
	_motore.script_imposta_chiamata(Callable(self, "_chiamata_ponte"))
	if _pack == "" or not DirAccess.dir_exists_absolute(_pack):
		_errore("cartella del pack non trovata: %s" % _pack)
		return false
	_suoni_pack.clear()
	_suoni_mancanti.clear()
	_suoni_letti = false
	Barra.passo("plugin")
	_leggi_suoni_pack()
	# ---- cottura di VUPIICS: editor2d.json (valori delle proprietà come VPX li dà allo script)
	var jcot: Dictionary = {}
	if not dati_cottura.is_empty():
		jcot = dati_cottura
	elif _cottura != "":
		if not DirAccess.dir_exists_absolute(_cottura):
			_errore("cartella della cottura non trovata: %s" % _cottura)
			return false
		var f_cot := _cottura.path_join("editor2d.json")
		if not FileAccess.file_exists(f_cot):
			_errore("manca editor2d.json in %s" % _cottura)
			return false
		var dcot = LetturaCottura.leggera(f_cot)
		if not (dcot is Dictionary):
			_errore("editor2d.json non valido")
			return false
		jcot = dcot
		Barra.passo("valori")
	if not jcot.is_empty():
		var tav_cot = jcot.get("tavolo", {})
		if tav_cot is Dictionary:
			var tp_cot = (tav_cot as Dictionary).get("proprieta", {})
			if tp_cot is Dictionary:
				for k in (tp_cot as Dictionary):
					var kl := str(k).to_lower()
					if not _valori_tavolo.has(kl):
						_valori_tavolo[kl] = (tp_cot as Dictionary)[k]
		_valori_elementi(jcot.get("elementi", []))
	# ---- tavolo (parte 1)
	var f_tav := _pack.path_join("table.json")
	if not FileAccess.file_exists(f_tav):
		_errore("manca table.json in %s" % _pack)
		return false
	var dt = JSON.parse_string(_leggi_testo(f_tav))
	if not (dt is Dictionary):
		_errore("table.json non valido")
		return false
	var dati_tavolo: Dictionary = dt
	_nome_tavolo = str(dati_tavolo.get("name", ""))
	if _nome_tavolo == "":
		_nome_tavolo = "Table1"
	if not _motore.script_aggiungi_pezzo(_nome_tavolo, 1, NomiScript.nome_classe(str(dati_tavolo.get("$type", "table")))):
		_errore("script_aggiungi_pezzo del tavolo fallita")
		return false
	_registra_parte(1, _nome_tavolo, dati_tavolo)
	# ---- oggetto globale (parte 0), con GLOBALMEMBERS
	if not _motore.script_aggiungi_globale("GlobalTable", 0, NomiScript.nome_classe("globale")):
		_errore("script_aggiungi_globale fallita")
		return false
	# ---- raccolte (prima dei pezzi, come ScriptInterpreter::Start), nell'ordine di table.json["collections"]
	var nomi_raccolte: Array = []
	var dir_racc := _pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dir_racc):
		for f in _file_per_lista(dir_racc, dati_tavolo.get("collections", []), "raccolta"):
			var d = JSON.parse_string(_leggi_testo(dir_racc.path_join(f)))
			if not (d is Dictionary):
				_errore("raccolta non valida: %s" % f)
				continue
			var nome_r: String = str(f).get_basename()
			var tipo_r := str((d as Dictionary).get("$type", "collection"))
			var parte_r := _prossima_parte
			_prossima_parte += 1
			if not _motore.script_aggiungi_pezzo(nome_r, parte_r, NomiScript.nome_classe(tipo_r)):
				_errore("script_aggiungi_pezzo della raccolta %s fallita" % nome_r)
				continue
			var nomi_parti: Array = []
			for x in (d as Dictionary).get("parts", []):
				nomi_parti.append(str(x))
			_raccolte[parte_r] = {"nome": nome_r, "tipo": tipo_r, "parti_nomi": nomi_parti, "parti": [],
				"fire_events": _vero((d as Dictionary).get("fire_events", false)),
				"stop_single_events": _vero((d as Dictionary).get("stop_single_events", false))}
			nomi_raccolte.append(parte_r)
			_n_raccolte += 1
	# ---- pezzi, nell'ordine di table.json["parts"] (poi i file non elencati, in ordine di nome)
	var dir_parts := _pack.path_join("parts")
	if not DirAccess.dir_exists_absolute(dir_parts):
		_errore("manca la cartella parts/ in %s" % _pack)
		return false
	for f in _file_per_lista(dir_parts, dati_tavolo.get("parts", []), "pezzo"):
		var d = JSON.parse_string(_leggi_testo(dir_parts.path_join(f)))
		if not (d is Dictionary):
			_errore("pezzo non valido: %s" % f)
			continue
		if _n_pezzi % 40 == 0:
			Barra.passo("parti")
		var nome_p: String = str(f).get_basename()
		var parte_p := _prossima_parte
		_prossima_parte += 1
		if not _motore.script_aggiungi_pezzo(nome_p, parte_p, NomiScript.nome_classe(str((d as Dictionary).get("$type", "")))):
			_errore("script_aggiungi_pezzo di %s fallita" % nome_p)
			continue
		_registra_parte(parte_p, nome_p, d as Dictionary)
		_per_nome[nome_p.to_lower()] = parte_p
		_ordine_pezzi.append(parte_p)
		_n_pezzi += 1
	# ---- senza cottura: nessun valore iniziale (tutto permissivo); con cottura: pezzi/elementi senza voce uguale
	if _cottura == "":
		_avvisi.append("senza cottura: valori dei pezzi assenti")
	else:
		var nomi_pack := {}
		for parte_p in _ordine_pezzi:
			var nome_pk := str(_pezzi[parte_p]["nome"])
			var npk := nome_pk.to_lower()
			nomi_pack[npk] = true
			if not _valori_pezzi.has(npk):
				_senza_valori.append(nome_pk)
		for ne in _nomi_elementi:
			if not nomi_pack.has(ne):
				_senza_valori.append(str(_nomi_elementi[ne]))
	# ---- liste delle raccolte: nomi -> parte
	for parte_r in nomi_raccolte:
		var r: Dictionary = _raccolte[parte_r]
		for nome_m in (r["parti_nomi"] as Array):
			var lm := str(nome_m).to_lower()
			if _per_nome.has(lm):
				(r["parti"] as Array).append(int(_per_nome[lm]))
			else:
				_errore("raccolta %s: pezzo non trovato: %s" % [r["nome"], nome_m])
	# ---- IEditable::TimerSetup (ieditable.cpp 211-225): m_singleEvents = true; per ogni raccolta del pezzo:
	# con fire_events → evento di raccolta con l'indice 0-based in m_parts; con stop_single_events → niente evento
	# del pezzo (per TUTTE le raccolte del pezzo, anche senza fire_events).
	_eventi_pezzo = {}
	_sub_timer = {}
	for parte_p in _pezzi:
		_eventi_pezzo[parte_p] = {"raccolte": [], "singolo": true}
	for parte_r in nomi_raccolte:
		var rc: Dictionary = _raccolte[parte_r]
		var indice := 0
		for parte_p in (rc["parti"] as Array):
			var ip: int = int(parte_p)
			if _eventi_pezzo.has(ip):
				if bool(rc["fire_events"]):
					(_eventi_pezzo[ip]["raccolte"] as Array).append({"nome": str(rc["nome"]), "indice": indice})
				if bool(rc["stop_single_events"]):
					_eventi_pezzo[ip]["singolo"] = false
			indice += 1
	# ---- script.vbs (o script.gd: motore in GDScript, nessuna riscrittura né PALLINA_FUNZIONI)
	if _in_gdscript:
		_testo_script = _leggi_testo(_pack.path_join("script.gd"))
		if classifica_accesa:
			_classifica_da_script = ClassificaScript.chiama_da_solo(_testo_script, true)
		_caricato = true
		return true
	var f_script := _pack.path_join("script.vbs")
	if not FileAccess.file_exists(f_script):
		_errore("manca script.vbs in %s" % _pack)
		return false
	# Come VUPIICS con i plugin attivi: CreateObject("classe registrata") → CreatePluginObject("classe")
	# (VPXPluginAPIImpl::ApplyScriptCOMObjectOverrides) prima di dare lo script al motore VBScript.
	# Con plugin_attivi = false nessuna riscrittura (come VUPIICS con i plugin spenti, S2b5).
	var testo_script := _leggi_testo(f_script)
	if plugin_attivi:
		testo_script = _riscrivi_createobject(testo_script)
	# CL3: la classifica dello script (convenzione HighScore/CheckHighscore) passa a TPS: la Sub si riscrive per
	# mandare i punti a TpsClassifica invece di scrivere il nome (ClassificaScript).
	if classifica_accesa:
		_convenzione_record = ClassificaScript.usa_convenzione(testo_script) and not ClassificaScript.chiama_da_solo(testo_script)
		_classifica_da_script = ClassificaScript.chiama_da_solo(testo_script)
		testo_script = ClassificaScript.riscrivi(testo_script)
	# S2c2a: GetBalls di VUPIICS è un SAFEARRAY; il ponte C++ non passa array, quindi una funzione in coda allo
	# script costruisce l'array vero chiamando i membri interni TpsBallsCount/TpsBallAt dell'oggetto globale.
	# Se lo script definisce già un suo GetBalls non si aggiunge niente (resta quello del tavolo).
	if not _script_definisce(testo_script, "getballs"):
		testo_script += "\n" + PALLINA_FUNZIONI
	_testo_script = testo_script
	_caricato = true
	return true


## E11a (19/12/2026): CARICA UN TAVOLO DISEGNATO SENZA PACK. Stesso lavoro di carica() — tavolo parte 1, oggetto globale
## parte 0, pezzi registrati col loro nome e i valori di `elementi` (quelli che la cottura dà agli importati) — ma i pezzi
## e il testo dello script arrivano da TPS: scena = {"nome", "pezzi": [{"nome", "tipo" ($type di VUPIICS)}],
## "elementi": [...]} (TraduciEditor.scena_script), testo_script = VBScript generato (ScriptCampi.testo). Nessun pack,
## nessuna raccolta, nessun file suoni: GetTextFile cerca in cartelle_script (core.vbs è in res://scripts).
func carica_scena(motore, scena: Dictionary, testo_script: String, cartelle_script: Array) -> bool:
	_azzera_stato(motore, "", cartelle_script, "")
	if _motore == null:
		_errore("motore mancante")
		return false
	_file_vpx_tavolo = ""
	if not _motore.script_carica(""):
		_errore("libreria VBScript non disponibile")
		return false
	_motore.script_imposta_chiamata(Callable(self, "_chiamata_ponte"))
	_suoni_pack.clear()
	_suoni_mancanti.clear()
	_suoni_letti = true          # nessun pack: nessun suono da cercare (i suoni restano del gioco TPS)
	_valori_elementi(scena.get("elementi", []))
	# ---- tavolo (parte 1) e oggetto globale (parte 0), come carica()
	_nome_tavolo = str(scena.get("nome", ""))
	if _nome_tavolo == "":
		_nome_tavolo = "Table1"
	if not _motore.script_aggiungi_pezzo(_nome_tavolo, 1, NomiScript.nome_classe("table")):
		_errore("script_aggiungi_pezzo del tavolo fallita")
		return false
	_registra_parte(1, _nome_tavolo, {"$type": "table"})
	if not _motore.script_aggiungi_globale("GlobalTable", 0, NomiScript.nome_classe("globale")):
		_errore("script_aggiungi_globale fallita")
		return false
	# ---- pezzi della scena, nello stesso ordine in cui TraduciEditor li ha tradotti
	var elenco_p = scena.get("pezzi", [])
	if elenco_p is Array:
		for pz in elenco_p:
			if not pz is Dictionary:
				continue
			var nome_p := str((pz as Dictionary).get("nome", ""))
			if nome_p == "" or _per_nome.has(nome_p.to_lower()):
				continue
			if not _identificatore_vb(nome_p):
				# un nome che VBScript non può nominare (es. «salita@rampa_imbocco»): il pezzo si registra lo stesso nel
				# motore fisico ma non come oggetto dello script
				continue
			var tipo_p := str((pz as Dictionary).get("tipo", ""))
			var parte_p := _prossima_parte
			_prossima_parte += 1
			if not _motore.script_aggiungi_pezzo(nome_p, parte_p, NomiScript.nome_classe(tipo_p)):
				_errore("script_aggiungi_pezzo di %s fallita" % nome_p)
				continue
			_registra_parte(parte_p, nome_p, {"$type": tipo_p})
			_per_nome[nome_p.to_lower()] = parte_p
			_ordine_pezzi.append(parte_p)
			_n_pezzi += 1
	# IEditable::TimerSetup: nessuna raccolta, ogni pezzo ha solo i propri eventi (m_singleEvents = true)
	_sub_timer.clear()
	for parte_p in _pezzi:
		_eventi_pezzo[parte_p] = {"raccolte": [], "singolo": true}
	if testo_script.strip_edges() == "":
		_errore("script generato vuoto")
		return false
	_testo_script = testo_script
	_caricato = true
	return true


## Un nome che VBScript può usare come nome di variabile/Sub (lettera o «_», poi lettere, cifre, «_»).
static func _identificatore_vb(nome: String) -> bool:
	var re := RegEx.new()
	if re.compile("^[A-Za-z_][A-Za-z0-9_]*$") != OK:
		return false
	return re.search(nome) != null


## Stessa riscrittura di VPXPluginAPIImpl::ApplyScriptCOMObjectOverrides (VPXPluginAPIImpl.cpp 480-505): regex
## CreateObject\(\s*"(.*)"\s*\) senza distinzione di maiuscole; se la classe (in minuscolo) è in CLASSI_PLUGIN
## diventa CreatePluginObject("classe"), altrimenti il testo resta com'era.
static func _riscrivi_createobject(testo: String) -> String:
	var re := RegEx.new()
	if re.compile("(?i)CreateObject\\(\\s*\"(.*)\"\\s*\\)") != OK:
		return testo
	var out := ""
	var da := 0
	while true:
		var m := re.search(testo, da)
		if m == null:
			break
		out += testo.substr(da, m.get_start() - da)
		var classe := m.get_string(1).to_lower()
		if CLASSI_PLUGIN.has(classe):
			out += "CreatePluginObject(\"%s\")" % classe
		else:
			out += m.get_string(0)
		da = m.get_end()
	out += testo.substr(da)
	return out


func _registra_parte(parte: int, nome: String, dati: Dictionary) -> void:
	var tipo := str(dati.get("$type", "parte"))
	# S2c2a2: i valori vengono SOLO dalla cottura (tavolo.proprieta per la parte 1, elementi per i pezzi);
	# il JSON del pack non è più fonte di valori.
	var vals: Dictionary = _valori_tavolo if parte == 1 else _valori_pezzi.get(nome.to_lower(), {})
	_pezzi[parte] = {"nome": nome, "tipo": tipo, "dati": dati, "valori": vals}
	# S2c1a + S2c2a2: timer del pezzo dai valori della cottura (stessi nomi della cottura: TimerEnabled/TimerInterval;
	# i Timer di VPX espongono anche gli alias Enabled/Interval, timer.h 78-81). Predefiniti HitTimer: spento, 100 ms.
	# Un timer senza valore dalla cottura resta «non noto»: la lettura dallo script va in permissivo/severo.
	var intv := 100
	var acceso := false
	var noto_intv := false
	var noto_acc := false
	var t_timer := tipo.to_lower() == "timer"
	if vals.has("timerinterval"):
		intv = int(vals["timerinterval"])
		noto_intv = true
	elif t_timer and vals.has("interval"):
		intv = int(vals["interval"])
		noto_intv = true
	if vals.has("timerenabled"):
		acceso = _vero(vals["timerenabled"])
		noto_acc = true
	elif t_timer and vals.has("enabled"):
		acceso = _vero(vals["enabled"])
		noto_acc = true
	var eff := _interval_eff(intv)
	_timer[parte] = {"enabled": acceso, "raw": intv, "interval": eff, "nextfire": eff,
		"noto_interval": noto_intv, "noto_enabled": noto_acc}
	if acceso:
		_timers_attivi.append(parte)


func _json_ordinati(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.get_extension().to_lower() == "json":
			out.append(f)
	out.sort()
	return out


## File .json di una cartella nell'ordine dell'elenco di table.json («parts» o «collections»): i nomi elencati ma
## senza file si saltano e si annotano; i file non elencati vanno in coda, in ordine di nome. Elenco assente → tutti
## i file in ordine di nome (come prima di S2b3).
func _file_per_lista(dir: String, elenco, etichetta: String) -> Array:
	var disponibili: Array = _json_ordinati(dir)
	var per_nome_basso := {}
	for f in disponibili:
		var l := str(f).get_basename().to_lower()
		if not per_nome_basso.has(l):
			per_nome_basso[l] = f
	var out: Array = []
	var usati := {}
	if elenco is Array:
		for x in (elenco as Array):
			var nome := str(x)
			var l2 := nome.to_lower()
			if usati.has(l2):
				continue
			if per_nome_basso.has(l2):
				out.append(per_nome_basso[l2])
				usati[l2] = true
			else:
				_errore("%s elencato in table.json ma senza file: %s" % [etichetta, nome])
	for f in disponibili:
		var l3 := str(f).get_basename().to_lower()
		if not usati.has(l3):
			out.append(f)
			usati[l3] = true
	return out


## Esegue script.vbs e accende gli eventi Init come VUPIICS (player.cpp 1001-1013): anche se lo script ha dato
## errore si continua; poi <nome tavolo>_Init, poi per ogni pezzo nell'ordine di table.json["parts"] <Nome>_Init
## e, per i tipi di TIPI_ANIMATE, <Nome>_Animate subito dopo. Ogni errore si annota e si continua; una Sub che non
## esiste non è un errore. Restituisce true se non ci sono errori (come rapporto()["ok"]).
## V2 (25/12/2026): le risposte veloci stanno nel C++; si usano solo se la libreria le ha, senza traccia e non in severa.
func _aggiorna_veloci() -> void:
	if _veloci and _motore != null:
		_motore.script_consenti_veloci(not severo and not traccia.is_valid())

func _prepara_veloci() -> void:
	_rinvia = false
	_bersagli_registrati = 0
	_veloci = _motore != null and _motore.has_method("script_consenti_veloci")
	_ricorda_valori = _veloci and _motore.has_method("script_ricorda")
	_ricorda_tab = _ricorda_valori and _motore.has_method("script_ricorda_chiamata")
	if not _veloci:
		return
	_motore.script_azzera_veloci()
	giro_acceso = _motore.has_method("script_giro") and not Parametri.argomenti.has("senza_giro_cpp")
	urti_dentro = giro_acceso and _motore.has_method("script_palla_attiva") and not Parametri.argomenti.has("senza_urti_cpp")
	giro_intero = giro_acceso and not Parametri.argomenti.has("senza_giro_intero")
	palle_dirette = not Parametri.argomenti.has("senza_palle_dirette")
	timer_diretti = not Parametri.argomenti.has("senza_timer_diretti")
	luci_dirette = not Parametri.argomenti.has("senza_luci_dirette")
	if giro_acceso:
		_motore.script_giro_azzera()
	for parte in _raccolte:
		_motore.script_raccolta_veloce(int(parte), str(_raccolte[parte]["tipo"]), PackedInt32Array(_raccolte[parte]["parti"]))
	for parte in _pezzi:
		if _solo_memoria(int(parte)):
			_motore.script_solo_memoria(int(parte), str(_pezzi[parte]["tipo"]))
	if _motore.has_method("script_rinvia_scritture"):
		_rinvia = true
		_motore.script_richiamo_scritture(_porta_scritture)
		for parte in _pezzi:
			var tp_uv := str(_pezzi[parte].get("tipo", "")).to_lower()
			if tp_uv == "surface" or tp_uv == "wall" or tp_uv == "hittarget" or tp_uv == "ramp":
				_motore.script_solo_uservalue(int(parte), str(_pezzi[parte]["tipo"]))
	if _fisica != null:
		for parte in _pezzi:
			if str(_pezzi[parte].get("tipo", "")).to_lower() == "flipper":
				var pt = _paletta_di(str(_pezzi[parte].get("nome", "")))
				if pt != null:
					_motore.script_paletta_veloce(int(parte), str(_pezzi[parte]["tipo"]), _fisica.palette.find(pt))
	for nl in _suoni_mancanti:
		_motore.script_suono_mancante(str(nl))
	_aggiorna_veloci()

## Le letture veloci di palline e palette valgono solo DURANTE i timer, con gli specchi uguali al mondo C++.
func _accendi_letture(pigro := false) -> void:
	_specchi_pigri = false
	var ids = null
	if pigro and _fisica != null and _fisica.has_method("aggiorna_specchi"):
		if _veloci and not severo and not traccia.is_valid() and _fisica.has_method("id_palline_dal_mondo"):
			ids = _fisica.id_palline_dal_mondo()
		if ids != null:
			_specchi_pigri = true
		else:
			_fisica.aggiorna_specchi()
	if not _veloci or _fisica == null or not _fisica.has_method("id_palline_se_allineate"):
		return
	if ids == null:
		ids = _fisica.id_palline_se_allineate()
	if ids == null:
		return
	_sincronizza_palline()
	var vive := _palline_vive()
	var terne := PackedInt32Array()
	for i in vive.size():
		terne.append(int(_palline_parte[vive[i]]))
		terne.append(ids[i])
		terne.append(int(vive[i].id))
	_motore.script_letture_veloci(true, _fisica.mondo, terne)
	_letture_accese = true
	if _rinvia:
		_motore.script_rinvia_scritture(true)
		if _bersagli_registrati != _fisica._bersagli_mondo.size():
			for e in _fisica._bersagli_mondo:
				var bp = _per_nome.get(_minuscolo(str(e[0].parte)), -1)
				if bp == null or int(bp) < 0:
					continue
				if str(_pezzi.get(int(bp), {}).get("tipo", "")).to_lower() == "hittarget":
					_motore.script_bersaglio_veloce(int(bp), int(e[1]))
			_bersagli_registrati = _fisica._bersagli_mondo.size()

func _spegni_letture() -> void:
	if _rinvia:
		_porta_scritture()
		_motore.script_rinvia_scritture(false)
	_letture_accese = false
	_specchi_pigri = false
	if _veloci:
		_motore.script_letture_veloci(false, null, PackedInt32Array())


## D33 (29/12/2026): le palline messe nell'editor sono palline vere fin dall'inizio, prima di ogni _Init, e lo
## script le chiama per nome (VUPIICS ball.cpp, PhysicSetup). Senza pezzi «ball» non fa niente.
func posa_palline() -> int:
	if _fisica == null:
		return 0
	var n := 0
	for parte in _ordine_pezzi:
		var p: Dictionary = _pezzi.get(parte, {})
		if str(p.get("tipo", "")).to_lower() != "ball" or _parte_palline.has(parte):
			continue
		var dati: Dictionary = p["dati"]
		var c: Dictionary = dati.get("center", {}) if dati.get("center") is Dictionary else {}
		var raggio := float(dati.get("radius", 25.0))
		var b = _fisica.nuova_pallina(Vector3(float(c.get("x", 0.0)), float(c.get("y", 0.0)), float(c.get("z", raggio))),
			Vector3.ZERO, raggio, float(dati.get("mass", 1.0)))
		_palline_parte[b] = parte
		_parte_palline[parte] = b
		n += 1
	return n

func avvia() -> bool:
	_avvio_ok = false
	if not _caricato or _motore == null:
		_errore("script non caricato")
		return false
	if orologio_di_gioco:
		_rng_suoni.seed = 1
	else:
		_rng_suoni.randomize()
	posa_palline()
	_orologio_gioco()   # E14b: anche l'avvio (Randomize di Table1_Init) legge il tempo del gioco, non quello del PC
	_prepara_veloci()
	var ok_esegui: bool = _motore.script_esegui(_testo_script)
	_raccogli_uscita()
	if not ok_esegui:
		var e: String = _motore.script_errore()
		_n_errore_script()
		_errore(("script.gd: " if _in_gdscript else "script.vbs: ") + (e if e != "" else "esecuzione fallita"))
	# FireVoidEvent(Init) del tavolo, poi dei pezzi (con Animate per i tipi previsti), senza fermarsi agli errori.
	_chiama_se_esiste(_nome_tavolo + "_Init")
	for parte in _ordine_pezzi:
		if not _pezzi.has(parte):
			continue
		var p: Dictionary = _pezzi[parte]
		var nome_p: String = str(p["nome"])
		_chiama_se_esiste(nome_p + "_Init")
		if TIPI_ANIMATE.has(str(p["tipo"]).to_lower()):
			_chiama_se_esiste(nome_p + "_Animate")
	# VUPIICS player.cpp 1023 FireOptionEvent(Initialized) = 0 dopo tutti gli Init; pintable.cpp 4257-4287 chiama <Tavolo>_OptionEvent(0) e vpmOptionEvent(0).
	_chiama_evento_sub(_nome_tavolo + "_OptionEvent", [0])
	_chiama_evento_sub("vpmOptionEvent", [0])
	_avvio_ok = _errori.is_empty()
	return _avvio_ok


## VUPIICS manda DISPID_GameEvents_Exit alla chiusura; molti tavoli salvano li' la classifica.
func esci() -> void:
	if _uscito or _motore == null or not _caricato or _nome_tavolo == "":
		return
	_uscito = true
	_chiama_se_esiste(_nome_tavolo + "_Exit")


## CL3: i primi 4 posti dello script (convenzione HighScore/HighScoreName), [[nome, punti], ...] solo punti > 0.
func record_dello_script() -> Array:
	var out: Array = []
	if not _convenzione_record or _motore == null:
		return out
	for i in 4:
		var punti := int(str(_motore.script_valuta("HighScore(%d)" % i)).to_float())
		if punti <= 0:
			continue
		var nome := str(_motore.script_valuta("HighScoreName(%d)" % i))
		out.append([nome, punti])
	return out


## CL3: scrive i primi 4 posti dello script (convenzione). Savehs dello script NON si chiama (29/12): ogni tavolo lo scrive a
## modo suo (Egizio ricopia i record da un elenco vuotato) e non serve, i record li conserva TPS e li ridà a ogni avvio.
func scrivi_record(primi: Array) -> void:
	if not _convenzione_record or _motore == null or not _avvio_ok:
		return
	var testo := ClassificaScript.istruzioni_record(primi)
	if testo.strip_edges() == "":
		return
	var esito: bool = _motore.script_esegui(testo)
	_raccogli_uscita()
	if not esito:
		var e: String = _motore.script_errore()
		_n_errore_script()
		_errore("scrivi_record: %s" % (e if e != "" else "esecuzione fallita"))


## CL3: se lo script definisce Sub Tps_NomeScritto la chiama con nome e posto (se manca non e' un errore).
func nome_scritto(nome: String, posto: int) -> void:
	if _motore == null or not _script_definisce(_testo_script, "tps_nomescritto"):
		return
	_chiama_evento_sub("Tps_NomeScritto", [nome, posto])


## Vero a meno che la chiamata venga dalle prove (--script/-s, /tests/, --prova...); --salva_valori li vince.
static func _valori_ammessi_da_args() -> bool:
	var ua := OS.get_cmdline_user_args()
	if ua.has("--salva_valori"):
		return true
	for a in OS.get_cmdline_args():
		var s := str(a)
		if s == "--script" or s == "-s" or s.contains("/tests/") or s.contains("res://tests"):
			return false
	for a in ua:
		if str(a).begins_with("--prova"):
			return false
	return true


func _percorso_valori() -> String:
	var n := _pack.trim_suffix("/").get_base_dir().get_file()
	if n == "":
		n = _nome_tavolo
	return "user://valori_tavoli/%s.cfg" % n.validate_filename()


func _cfg_valori() -> ConfigFile:
	if _valori_cfg == null:
		_valori_cfg = ConfigFile.new()
		if valori_su_disco:
			_valori_cfg.load(_percorso_valori())
		for sez in _valori_cfg.get_sections():
			_sezioni_vere[str(sez).to_lower()] = str(sez)
			for k in _valori_cfg.get_section_keys(sez):
				_chiavi_vere[str(sez).to_lower() + "\n" + str(k).to_lower()] = str(k)
	return _valori_cfg


## CL3: la chiave e' un nome di record (HighScore, HiScore, BestScore, Record) per intero, maiuscole indifferenti.
static func _chiave_record(chiave: String) -> bool:
	var re := RegEx.new()
	if re.compile("(?i)^(high[ _]?score|hi[ _]?score|best[ _]?score|record)$") != OK:
		return false
	var m := re.search(chiave)
	return m != null and m.get_start() == 0 and m.get_end() == chiave.length()


## Testo del valore come VUPIICS: bool "True"/"False", float intero senza decimali, null "".
static func _testo_valore(v) -> String:
	if v == null:
		return ""
	if v is bool:
		return "True" if v else "False"
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return "%d" % int(v)
	return str(v)


func _salva_valore(args: Array) -> void:
	if args.size() < 3:
		return
	var cfg := _cfg_valori()
	var a0 := "" if args[0] == null else str(args[0])
	var a1 := "" if args[1] == null else str(args[1])
	var sl := a0.to_lower()
	var kid := sl + "\n" + a1.to_lower()
	var sez: String = str(_sezioni_vere.get(sl, a0))
	var chiave: String = str(_chiavi_vere.get(kid, a1))
	var testo := _testo_valore(args[2])
	# CL3: ripiego per gli script senza la convenzione ne' TpsClassifica: un SaveValue su una chiave di classifica
	# con un punteggio nuovo piu' alto di quello salvato (assente = 0) manda il punteggio alla classifica di TPS.
	if classifica_accesa and _start_premuto and not _convenzione_record and not _classifica_da_script and _chiave_record(a1):
		var nuovo := -1.0
		if args[2] is int or args[2] is float:
			nuovo = float(args[2])
		elif args[2] is String and (args[2] as String).is_valid_float():
			nuovo = (args[2] as String).to_float()
		if nuovo > 0.0:
			var vecchio := 0.0
			if cfg.has_section_key(sez, chiave):
				var sv := str(cfg.get_value(sez, chiave))
				if sv.is_valid_float():
					vecchio = sv.to_float()
			if nuovo > vecchio:
				partita_finita.emit.call_deferred(int(nuovo))
	if cfg.has_section_key(sez, chiave) and str(cfg.get_value(sez, chiave)) == testo:
		return
	_sezioni_vere[sl] = sez
	_chiavi_vere[kid] = chiave
	cfg.set_value(sez, chiave, testo)
	if not valori_su_disco:
		return
	DirAccess.make_dir_recursive_absolute(_percorso_valori().get_base_dir())
	var err := cfg.save(_percorso_valori())
	if err != OK and not _valori_avvisato:
		_valori_avvisato = true
		push_warning("valori del tavolo non salvati (%s): %s" % [_percorso_valori(), error_string(err)])


func _leggi_valore(args: Array):
	if args.size() < 2:
		return ""
	var cfg := _cfg_valori()
	var a0 := "" if args[0] == null else str(args[0])
	var a1 := "" if args[1] == null else str(args[1])
	var sl := a0.to_lower()
	if not _sezioni_vere.has(sl):
		return ""
	var sez: String = str(_sezioni_vere[sl])
	var kid := sl + "\n" + a1.to_lower()
	if not _chiavi_vere.has(kid):
		return ""
	return str(cfg.get_value(sez, str(_chiavi_vere[kid]), ""))


func _chiama_se_esiste(nome_sub: String) -> void:
	var ok: bool = _motore.script_chiama_args(nome_sub, [])
	_raccogli_uscita()
	if ok:
		_init_chiamate += 1
		return
	var e: String = _motore.script_errore()
	if e != "":
		_n_errore_script()
		_errore("%s: %s" % [nome_sub, e])


func _n_errore_script() -> void:
	_errori_script += 1


func _raccogli_uscita() -> void:
	for r in _motore.script_uscita():
		_uscita.append(str(r))
	if _uscita.size() > MAX_USCITA:
		_uscita = _uscita.slice(_uscita.size() - MAX_USCITA / 2)


## S2c1a: evento della fisica → Sub dello script, come VUPIICS EventProxy::FireVoidGroupEvent:
## prima le raccolte del pezzo con fire_events (Sub <Raccolta>_<Evento>(indice)), poi il pezzo
## (<Pezzo>_<Evento>(args)) solo se m_singleEvents. LimitEOS/LimitBOS/Collide vanno solo al pezzo
## (FireVoidEventParm). Una Sub che non esiste non è un errore (come VUPIICS: niente Invoke).
func chiama_evento(nome_pezzo: String, evento: String, args: Array = []) -> void:
	if _motore == null or nome_pezzo == "":
		return
	var parte: int = int(_per_nome.get(nome_pezzo.to_lower(), -1))
	if parte < 0 or not _pezzi.has(parte):
		return
	if evento.to_lower() in EVENTI_GRUPPO:
		var info: Dictionary = _eventi_pezzo.get(parte, {})
		for r in (info.get("raccolte", []) as Array):
			_chiama_evento_sub("%s_%s" % [str(r["nome"]), evento], [int(r["indice"])])
		if bool(info.get("singolo", true)):
			_chiama_evento_sub("%s_%s" % [str(_pezzi[parte]["nome"]), evento], args.duplicate())
	else:
		_chiama_evento_sub("%s_%s" % [str(_pezzi[parte]["nome"]), evento], args.duplicate())


## S2c3 (17/12/2026): un tasto del giocatore → <NomeTavolo>_KeyDown(keycode) / _KeyUp(keycode), come VUPIICS
## (InputManager.cpp 835-840/859-862/876-878 → FireDispID(DISPID_GameEvents_KeyDown/KeyUp) → <tavolo>_KeyDown/_KeyUp:
## motore_vpx/nomi_script.gd, dispid.h 54-55). Il keycode è quello di VPX: `0x10000 | id azione` per
## le azioni (codice_tasto) oppure il codice DirectInput del tasto fisico. Una Sub che il tavolo non ha non è un errore.
func tasto(chiave: int, premuto: bool) -> void:
	if _motore == null or _nome_tavolo == "":
		return
	if premuto and chiave == codice_tasto("Start"):
		_start_premuto = true
	_chiama_evento_sub(_nome_tavolo + ("_KeyDown" if premuto else "_KeyUp"), [chiave])


## Urto fra due palline → OnBallBallCollision(ball1, ball2, velocity), se il tavolo ce l'ha (pintable.cpp 7140).
func chiama_urto_palline(b1, b2, velocita: float) -> void:
	if _motore == null:
		return
	_sincronizza_palline()
	if _palline_parte.has(b1) and _palline_parte.has(b2):
		_chiama_evento_sub("OnBallBallCollision", [{"parte": int(_palline_parte[b1])}, {"parte": int(_palline_parte[b2])}, velocita])


func _chiama_evento_sub(nome_sub: String, args: Array) -> void:
	var ok: bool = _motore.script_chiama_args(nome_sub, args)
	_raccogli_uscita()
	if ok:
		_eventi_chiamati[nome_sub] = int(_eventi_chiamati.get(nome_sub, 0)) + 1
		return
	var e: String = _motore.script_errore()
	if e != "":
		_n_errore_script()
		_errore("%s: %s" % [nome_sub, e])


## Vero se a questo ms scatta un timer (o c'e' un cambio in attesa): altrimenti scatta_timer non farebbe nulla.
func timer_da_scattare(tempo_ms: int) -> bool:
	if not _changed_timer.is_empty():
		return true
	for parte in _timers_attivi:
		var st = _timer.get(parte)
		if st != null and int(st["interval"]) >= 0 and int(st["nextfire"]) <= tempo_ms:
			return true
	return false

## Solo l'ora, quando nessun timer scatta.
func segna_tempo(tempo_ms: int) -> void:
	_tempo_ms = tempo_ms
	_orologio_gioco()


## S2c1a: Player::FireTimers(0) (player.cpp 1797-1836): fa girare i timer accesi sul tempo dato (ms di gioco).
## HitTimer::Update fa scattare al massimo UNA volta per chiamata; i cambi di stato fatti dallo script durante lo
## scatto (m_deferTimerChanges) si applicano in fondo, come m_changed_vht.
func scatta_timer(tempo_ms: int) -> void:
	toccato = not _veloci or severo or traccia.is_valid()
	_tempo_ms = int(tempo_ms)
	if _ricorda_valori:
		_motore.script_ora(_tempo_ms)
	_orologio_gioco()
	_defer_timer_changes = true
	_accendi_letture(true)
	var lista := _timers_attivi.duplicate()
	for parte in lista:
		# stessa condizione di _timer_update, provata qui: a ogni ms quasi tutti i timer accesi non devono scattare
		var st = _timer.get(parte)
		if st != null and int(st["nextfire"]) <= _tempo_ms and int(st["interval"]) >= 0:
			_timer_update(int(parte))
	_spegni_letture()
	_defer_timer_changes = false
	_applica_cambi_timer()


## Light::clamp di VUPIICS (src/parts/light.cpp).
static func _stato_luce(v) -> float:
	if v == null:
		return 0.0
	if typeof(v) == TYPE_BOOL:
		if v:
			return 1.0
		return 0.0
	var f := float(v)
	if f < 0.0:
		return 1.0
	if f == 2.0:
		return 2.0
	if f > 1.0:
		return 1.0
	return f


## Ricorda una scrittura di luce per la grafica che nasce dopo. Le prime restano tutte in ordine (Init dello script); oltre il limite
## ogni luce ha un posto solo, sovrascritto (come Light::put_State di VUPIICS), nell'ordine dell'ultima scrittura.
func _annota_luce(nome_luce: String, membro: String, valore) -> void:
	if not _ultime_luci.is_empty():
		_sovrascrivi_luce([nome_luce, membro, valore])
		return
	_scritture_luci.append([nome_luce, membro, valore])
	if _scritture_luci.size() >= MAX_SCRITTURE_LUCI:
		for s in _scritture_luci:
			_sovrascrivi_luce(s)
		_scritture_luci = []


func _sovrascrivi_luce(s: Array) -> void:
	var k := "%s|%s" % [s[0], _minuscolo(s[1])]
	_ultime_luci.erase(k)
	_ultime_luci[k] = s


## Scrive lo stato di una luce come lo script (memoria + scritture_luci + segnale).
func _scrivi_stato_luce(parte: int, valore) -> void:
	_memoria_scrivi(parte, "state", valore)
	var nome_luce := str(_pezzi[parte]["nome"])
	_annota_luce(nome_luce, "State", valore)
	luce_scritta.emit(nome_luce, "State", valore)


## Stato della luce come si vede adesso: Light::GetInPlayState / GetInPlayStateBool / GetInPlayIntensity (light.cpp
## 1389-1407), sequenze e lampeggio compresi. Lo dà la regia delle luci (`luci_vive`: nome minuscolo, membro -> valore,
## null se non ha quella luce). Senza grafica si ricava da State: lampeggio sull'orologio, senza sequenze né dissolvenza.
var luci_vive := Callable()

## F8: il C++ risponde da solo a GetInPlayStateBool, leggendo la stessa LuciVPX della regia. `id_luci`: nome -> id.
func luci_vive_nel_motore(luci, id_luci: Dictionary) -> void:
	if not _veloci or not _motore.has_method("script_luci_vive"):
		return
	var coppie := PackedInt32Array()
	for parte in _pezzi:
		var id = id_luci.get(_minuscolo(str(_pezzi[parte].get("nome", ""))))
		if id != null and str(_pezzi[parte].get("tipo", "")).to_lower() == "light":
			coppie.append(int(parte))
			coppie.append(int(id))
	if _motore.has_method("script_luci_dirette"):
		_motore.script_luci_dirette(luci_dirette)
	_motore.script_luci_vive(luci, coppie)

## F11: il MotoreVPX che aggiorna da solo le voci già in corso (null = tutto in GDScript).
func motore_delle_voci():
	if _veloci and _motore != null and _motore.has_method("script_voce_viva") and not Parametri.argomenti.has("senza_suoni_cpp"):
		return _motore
	return null

## F11: registra nel C++ una voce in ciclo appena partita, con i suoi dati del pack: da qui in poi PlaySound
## (usesame=1, restart=0) la aggiorna nel C++ senza ripassare da GDScript.
func voce_viva(nome: String, voce: Dictionary) -> void:
	if motore_delle_voci() == null or voce.is_empty():
		return
	var dati: Dictionary = _suoni_pack.get(nome.to_lower(), {})
	if dati.is_empty():
		return
	_motore.script_voce_viva(nome.to_lower(), voce["player"], voce["panner"], _dequant_signed(int(dati.get("volume", 0))),
		_dequant_signed(int(dati.get("pan", 0))), float(dati.get("freq", 0)), _volume_tavolo(), _rng_suoni)


func _luce_viva(parte: int, m: String):
	if luci_vive.is_valid():
		var v = luci_vive.call(str(_pezzi[parte]["nome"]).to_lower(), m)
		if v != null:
			return v
	var stato := float(_stato_luce(_valore_luce(parte, "state", 0)))
	if m == "getinplaystate":
		return stato
	var forza := stato
	if stato == 2.0:
		var schema := str(_valore_luce(parte, "blinkpattern", "10"))
		var passo := maxi(1, int(_valore_luce(parte, "blinkinterval", 125)))
		forza = 1.0 if schema != "" and schema[int(_tempo_ms / float(passo)) % schema.length()] == "1" else 0.0
	if m == "getinplaystatebool":
		return forza != 0.0
	return forza * float(_valore_luce(parte, "intensity", 1.0)) * float(_valore_luce(parte, "intensityscale", 1.0))

func _valore_luce(parte: int, m: String, predefinito):
	var v = _memoria.get("%d:%s" % [parte, m])
	if v == null:
		v = (_pezzi[parte].get("valori", {}) as Dictionary).get(m)
	return predefinito if v == null else v


## Scadenze delle durate delle luci: fine < ora (stretto) -> stato finale e durata annullata.
func _scadi_durate_luci() -> void:
	for parte in _durate_luci.keys():
		var d = _durate_luci[parte]
		if int(d[0]) < _tempo_ms:
			_durate_luci.erase(parte)
			_scrivi_stato_luce(int(parte), d[1])


## S5 (18/12/2026): Player::FireTimers(-1) e (-2) (player.cpp 1797-1830). -1 = HitTimer::OnNewFrame, a ogni fotogramma
## nuovo (player.cpp 2781); -2 = HitTimer::OnGameSync, dopo la fisica del fotogramma (player.cpp 2483). Scattano solo
## i timer attivi con QUELL'intervallo (hittimer.h 17-18), coi cambi differiti come FireTimers(0).
func scatta_timer_fotogramma(modo: int) -> void:
	if modo == -1 and not _durate_luci.is_empty():
		_scadi_durate_luci()
	_orologio_gioco()
	_defer_timer_changes = true
	var letture := false
	for parte in _timers_attivi:
		if _timer.has(parte) and int(_timer[parte]["interval"]) == modo:
			letture = true
			break
	if letture:
		_accendi_letture()
	for parte in _timers_attivi.duplicate():
		if _timer.has(parte) and int(_timer[parte]["interval"]) == modo:
			_timer_fire(int(parte))
	if letture:
		_spegni_letture()
	_defer_timer_changes = false
	_applica_cambi_timer()


## E14b (20/12/2026): l'orologio del motore di script (libwinevbs: VBScript semina Rnd con GetTickCount dentro
## Randomize) segue il TEMPO DEL GIOCO invece di quello del PC: la sequenza di Rnd è la stessa a ogni giro (banco e
## partite ripetibili). Vale per questo script soltanto: gli altri usi del VBScript restano sull'orologio del PC.
func _orologio_gioco() -> void:
	if orologio_di_gioco and _motore != null:
		_motore.script_orologio_gioco(_tempo_ms)


## Player::FireTimers, fine (player.cpp 1820-1830): i timer accesi o spenti durante gli scatti entrano o escono adesso.
func _applica_cambi_timer() -> void:
	var cambi := _changed_timer.duplicate()
	_changed_timer.clear()
	for c in cambi:
		var p: int = int(c[0])
		if bool(c[1]):
			if not _timers_attivi.has(p):
				_timers_attivi.append(p)
		else:
			_timers_attivi.erase(p)


## HitTimer::Update (hittimer.cpp 36-49): se tocca, Fire(); se la Sub NON ha cambiato m_nextfire e l'intervallo è
## > 0, si salta in avanti fino al tempo dato (senza altri scatti in questa chiamata).
func _timer_update(parte: int) -> void:
	var st: Dictionary = _timer[parte]
	if int(st["interval"]) >= 0 and int(st["nextfire"]) <= _tempo_ms:
		var curnextfire := int(st["nextfire"])
		_timer_fire(parte)
		if curnextfire == int(st["nextfire"]) and int(st["interval"]) > 0:
			while int(st["nextfire"]) <= _tempo_ms:
				st["nextfire"] = int(st["nextfire"]) + int(st["interval"])


## HitTimer::Fire: FireGroupEvent(Timer) → raccolte _Timer(indice), poi <Pezzo>_Timer.
func _timer_fire(parte: int) -> void:
	timer_scattati += 1
	if _motore == null or not _pezzi.has(parte):
		return
	for voce in sub_del_timer(parte):
		_chiama_evento_sub(voce[0], (voce[1] as Array).duplicate())


## F2: le Sub dell'evento Timer si costruiscono una volta sola, con la stessa regola di chiama_evento.
func sub_del_timer(parte: int) -> Array:
	var subs = _sub_timer.get(parte)
	if subs == null:
		subs = []
		if not _pezzi.has(parte):
			return subs
		var parte_n: int = int(_per_nome.get(str(_pezzi[parte]["nome"]).to_lower(), -1))
		if parte_n >= 0 and _pezzi.has(parte_n):
			var info: Dictionary = _eventi_pezzo.get(parte_n, {})
			for r in (info.get("raccolte", []) as Array):
				(subs as Array).append(["%s_%s" % [str(r["nome"]), "Timer"], [int(r["indice"])]])
			if bool(info.get("singolo", true)):
				(subs as Array).append(["%s_%s" % [str(_pezzi[parte_n]["nome"]), "Timer"], []])
		_sub_timer[parte] = subs
	return subs


## F9 (01/01/2027): IL GIRO DEI MILLISECONDI NEL C++. VUPIICS fa «timer, poi 1 ms di fisica» tutto in C++; qui lo faceva
## GDScript 1000 volte al secondo. `giro_cpp` affida al C++ i prossimi n ms e rende quanti ne sono passati. Il C++ si ferma
## da solo quando serve GDScript (lo script ha toccato la fisica, acceso o spento un timer, o la fisica ha un evento): quel
## ms lo finisce questa funzione, nello stesso ordine di prima. 0 = non si può adesso: quel ms lo fa il giro di sempre.
## Interruttore: --senza_giro_cpp. Prova: partite identiche sui 5 tavoli con e senza.
## Problemi e rimedi: se un tavolo si comporta diverso, provarlo con --senza_giro_cpp; se così torna giusto, il difetto è qui.
var giro_acceso := true

## F14 (01/01/2027): un urto non ferma piu' il giro dei millisecondi nel C++: durante l'evento lo script legge il mondo
## vivo dal C++ (come in VUPIICS), gli specchi si copiano solo se GDScript li chiede, e a fine ms il giro continua.
## Interruttore: --senza_urti_cpp (e --senza_giro_cpp). Prova: partite identiche con e senza.
## Problemi e rimedi: se un tavolo si comporta diverso, provarlo con --senza_urti_cpp; se così torna giusto, il difetto è qui.
var urti_dentro := true
## F16: se ci sono solo specchi da rispingere, si spingono subito e il giro dei ms parte dal primo ms, senza il giro lento.
## Lo stesso vale nel C++ per i timer accesi o spenti dentro un timer: si applicano subito e il giro dei ms continua.
## Interruttore: --senza_giro_intero. Prova: partite identiche con e senza.
## Problemi e rimedi: se un tavolo si comporta diverso, provarlo con --senza_giro_intero; se così torna giusto, il difetto è qui.
## F19 (01/01/2027): lo script che scrive posizione e velocita' di una pallina durante il giro dei ms
## la scrive direttamente nel mondo C++ senza fermare il giro veloce.
## Interruttore: --senza_palle_dirette. Prova: partite identiche con e senza.
## Problemi e rimedi: se una pallina si comporta diversa, provarla con --senza_palle_dirette; se cosi' torna giusta, il difetto e' qui.
var palle_dirette := true
## F20 (01/01/2027): lo script che legge o scrive Enabled/Interval di un timer durante il giro dei ms
## lo fa direttamente nel C++ senza fermare il giro veloce.
## Interruttore: --senza_timer_diretti. Prova: partite identiche con e senza.
## Problemi e rimedi: se un timer si comporta diverso, provarlo con --senza_timer_diretti; se cosi' torna giusto, il difetto e' qui.
var timer_diretti := true
## F21 (01/01/2027): GetInPlayIntensity e GetInPlayState di una luce li risponde il C++ leggendo LuciVPX, senza passare da GDScript.
## Interruttore: --senza_luci_dirette.
## Prova: partite identiche con e senza.
## Problemi e rimedi: se una luce si comporta diversa, provarla con --senza_luci_dirette; se così torna giusta, il difetto è qui.
var luci_dirette := true
var giro_intero := true
var _giro_urti := false
var _parti_timer_dette := -1

func giro_cpp(n: int) -> int:
	if not giro_acceso or not _veloci or not _rinvia or severo or traccia.is_valid() or not _changed_timer.is_empty():
		return 0
	if giro_intero and _fisica != null and _fisica.da_spingere_soltanto():
		_fisica._spingi_specchi()
	if _fisica == null or not _fisica.pronta_al_giro():
		return 0
	_accendi_letture(true)
	if not _letture_accese or not _specchi_pigri:
		_spegni_letture()
		return 0
	if _motore.has_method("script_palle_scrivibili"):
		_motore.script_palle_scrivibili(palle_dirette)
	if _motore.has_method("script_timer_scrivibili"):
		_motore.script_timer_scrivibili(timer_diretti)
		if _parti_timer_dette != _timer.size():
			var pt := PackedInt32Array()
			for parte in _timer:
				if _pezzi.has(parte) and str(_pezzi[parte].get("tipo", "")).to_lower() == "timer":
					pt.append(int(parte))
			_motore.script_parti_timer(pt)
			_parti_timer_dette = _timer.size()
	toccato = false
	_defer_timer_changes = true
	_giro_urti = urti_dentro and _fisica.regole_pezzi.is_empty()
	var r: int = _motore.script_giro(_fisica.mondo, n, _timers_attivi, _timer, _changed_timer, self, orologio_di_gioco, _giro_urti, giro_intero)
	_fisica.specchi_a_richiesta = false
	_giro_urti = false
	var fatti := r >> 2
	match r & 3:
		1:      # i timer del ms dopo sono gia' scattati: il resto di quel ms lo fa GDScript
			_spegni_letture()
			_defer_timer_changes = false
			_applica_cambi_timer()
			if toccato:
				_fisica.specchi_toccati()
			_fisica.avanza_ms_leggero()
			return fatti + 1
		2:      # l'ultimo ms ha avuto eventi della fisica e non si e' potuto chiudere nel C++
			_letture_accese = false
			_specchi_pigri = false
			_defer_timer_changes = false
			_motore.script_letture_veloci(false, null, PackedInt32Array())
			_fisica.fine_ms_con_eventi()
			return fatti
	_spegni_letture()
	_defer_timer_changes = false
	if fatti > 0:
		segna_tempo(_fisica.mondo.tempo_ms() - 1)
		_fisica.giro_passato(_fisica.mondo.tempo_ms(), true)
	return fatti

## Chiamate dal C++ durante il giro. L'ora, solo quando serve a GDScript; `fatti` = ms di fisica gia' passati nel giro.
func giro_ora(ms: int, fatti: int) -> void:
	_tempo_ms = ms
	_specchi_pigri = true
	_fisica.giro_passato(ms, fatti > 0)

## Primo evento della fisica in un ms: da qui lo script lavora come nel passo di sempre, fuori dai timer.
func giro_evento(ms: int, _fatti: int) -> void:
	if _giro_urti:
		_defer_timer_changes = false
		segna_tempo(ms)
		_fisica.giro_passato(ms, true)
		_fisica._evento_nel_passo = true
		_fisica.specchi_a_richiesta = true
		_specchi_pigri = true
		return
	_letture_accese = false
	_specchi_pigri = false
	_defer_timer_changes = false
	segna_tempo(ms)
	_fisica.giro_passato(ms, true)
	_fisica._evento_nel_passo = true

## F14: il C++ ha chiuso il ms dell'urto e il giro continua: si torna al modo normale.
func giro_urto_finito() -> void:
	_fisica.specchi_a_richiesta = false
	_fisica._evento_nel_passo = false
	_specchi_pigri = true
	_defer_timer_changes = true

## F16: il C++ ha finito i timer di un ms e qualcuno si e' acceso o spento: si applica qui e il giro continua.
func giro_cambi() -> void:
	_applica_cambi_timer()

## F19: lo script ha scritto una pallina direttamente nel mondo: le copie GDScript sono vecchie e la prossima lettura le rifa'.
func giro_palla_scritta() -> void:
	_fisica._specchi_vecchi = true
	_specchi_pigri = true

func giro_uscita(nome_sub: String, errore: String) -> void:
	_raccogli_uscita()
	if errore != "":
		_n_errore_script()
		_errore("%s: %s" % [nome_sub, errore])

func giro_conta(scattati: int, volte: Dictionary) -> void:
	timer_scattati += scattati
	for s in volte:
		_eventi_chiamati[s] = int(_eventi_chiamati.get(s, 0)) + int(volte[s])


## HitTimer::SetInterval (hittimer.cpp 19-23): 0 o più → almeno 1 ms; negativo → almeno -2; m_nextfire = ora + m_interval.
static func _interval_eff(v: int) -> int:
	if v >= 0:
		return maxi(v, 1)
	return maxi(-2, v)


func _timer_set_interval(parte: int, valore: int) -> void:
	var st: Dictionary = _timer[parte]
	st["interval"] = _interval_eff(valore)
	st["nextfire"] = _tempo_ms + int(st["interval"])


## IEditable::put_TimerInterval (ieditable.cpp 187-195): si scrive il valore GREZZO e si chiama sempre SetInterval.
func _timer_interval(parte: int, nuovo: int) -> void:
	var st: Dictionary = _timer[parte]
	st["raw"] = nuovo
	st["noto_interval"] = true
	_timer_set_interval(parte, nuovo)


## IEditable::put_TimerEnabled (ieditable.cpp 175-185): TimerStateChange solo se il valore cambia.
func _timer_enabled(parte: int, abilita: bool) -> void:
	var st: Dictionary = _timer[parte]
	if abilita != bool(st["enabled"]):
		_timer_state_change(parte, abilita)
	st["enabled"] = abilita
	st["noto_enabled"] = true


## Player::TimerStateChange (player.cpp 1838-1868): durante uno scatto si differisce; accendere riazzera il prossimo
## scatto a ora + intervallo (SetInterval(GetInterval())), spegnere lo rimanda lontano (Defer).
func _timer_state_change(parte: int, abilita: bool) -> void:
	var st: Dictionary = _timer[parte]
	if _defer_timer_changes:
		if abilita:
			_timer_set_interval(parte, int(st["interval"]))
		else:
			st["nextfire"] = TIMER_NEXT_INF
		_changed_timer.append([parte, abilita])
	else:
		if _giro_urti and _motore != null:
			_motore.script_giro_ferma()      # F14: la lista dei timer accesi del C++ non vale piu'
		if abilita:
			_timer_set_interval(parte, int(st["interval"]))
			if not _timers_attivi.has(parte):
				_timers_attivi.append(parte)
		else:
			_timers_attivi.erase(parte)


## PROVE (--traccia del banco): se valida, riceve OGNI chiamata dello script con nome/parte, membro, modo, argomenti e
## risposta. Non impostata = nessun effetto.
var traccia: Callable = Callable():
	set(v):
		traccia = v
		_aggiorna_veloci()

## Risposta al motore VBScript per ogni membro richiesto dallo script.
## modo: 0 lettura, 1 scrittura (valore in args[0]), 2 metodo, 3 «esiste questo nome?» (solo globale).
func _chiamata(parte: int, membro: String, modo: int, args: Array) -> Array:
	var r: Array = _chiamata_vera(parte, membro, modo, args)
	if traccia.is_valid() and modo != 3:
		var nome := "globale"
		var tipo := "globale"
		if _pezzi.has(parte):
			nome = str(_pezzi[parte]["nome"])
			tipo = str(_pezzi[parte]["tipo"])
		elif _raccolte.has(parte):
			nome = str(_raccolte[parte]["nome"])
			tipo = str(_raccolte[parte]["tipo"])
		elif _parte_palline.has(parte):
			nome = "ball#%d" % parte
			tipo = "ball"
		elif _plugin.has(parte):
			nome = "plugin#%d" % parte
			tipo = "plugin:" + str(_plugin[parte]["classe"])
		traccia.call(nome, tipo, membro, modo, args, r)
	return r

## Vero per i pezzi solo da disegnare (flasher, primitive): riscrivere lo stesso valore non ha effetti.
func _solo_memoria(parte: int) -> bool:
	if _solo_memoria_noti.has(parte):
		return bool(_solo_memoria_noti[parte])
	var r := false
	if _pezzi.has(parte):
		var t := str(_pezzi[parte].get("tipo", "")).to_lower()
		r = t == "flasher" or t == "primitive"
	_solo_memoria_noti[parte] = r
	return r

## S3b: risposta al motore VBScript con il TIPO COM che l'IDL di VUPIICS dichiara per quel membro del pezzo
## (NomiScript.tipo_di), come fa VPX: float -> {"r4": float(valore)} (il ponte C++ lo dà come Single, VT_R4);
## long/int/OLE_COLOR -> int (Long); VARIANT_BOOL -> bool; BSTR -> String. Quello che non è in tabella (VARIANT,
## double, oggetti, metodi senza [out, retval]) resta come prima. `_chiamata()` (sotto) resta il valore semplice:
## la traccia e chi chiama _chiamata in GDScript continuano a vederlo.
const TIPI_FISICI := {"kicker": true, "hittarget": true, "surface": true, "wall": true, "ramp": true, "flipper": true, "spinner": true, "gate": true,
	"plunger": true, "trigger": true, "bumper": true}
## F3: membri che vivono solo nella memoria dello script (tutti tranne quelli gestiti da _azione_superficie e
## _azione_bersaglio).
const MEMBRI_FISICI := {"ramp": {"collidable": true}, "surface": {"collidable": true, "isdropped": true}, "wall": {"collidable": true, "isdropped": true}, "hittarget": {"collidable": true, "isdropped": true}}
func _membro_solo_memoria(parte: int, membro: String) -> bool:
	if not _pezzi.has(parte):
		return false
	var t = _tipi_minuscoli.get(parte)
	if t == null:
		t = str(_pezzi[parte].get("tipo", "")).to_lower()
		_tipi_minuscoli[parte] = t
	var m = MEMBRI_FISICI.get(t)
	if m == null:
		return false
	return not bool(m.get(_minuscolo(membro), false))

func _puo_toccare_fisica(parte: int, membro: String, modo: int) -> bool:
	if modo == 3:
		return false
	if parte == 0:
		return modo == 2 and _minuscolo(membro) == "nudge"
	if _parte_palline.has(parte):
		return modo != 0
	if _membro_solo_memoria(parte, membro):
		return false
	var f = _parti_fisiche.get(parte)
	if f == null:
		f = _pezzi.has(parte) and TIPI_FISICI.has(str(_pezzi[parte].get("tipo", "")).to_lower())
		_parti_fisiche[parte] = f
	return bool(f) and (modo != 0 or str(_pezzi[parte].get("tipo", "")).to_lower() == "kicker")

## V3: prima lettura vera di questo scatto: adesso gli specchi servono.
func _copia_specchi_pigri() -> void:
	_specchi_pigri = false
	_fisica.aggiorna_specchi()
	if giro_acceso and _motore.has_method("script_giro_ferma"):
		_motore.script_giro_ferma()      # F9: dopo una copia gli specchi valgono solo per questo ms

## Domande che non guardano palline ne' pezzi della fisica: rispondono uguale anche con gli specchi di prima, quindi non
## fanno ricopiare tutto a ogni ms (le palette tenute su chiedono GameTime a ogni scatto del loro timer).
const SENZA_SPECCHI := {"gametime": true, "playsound": true, "playsoundat": true, "stopsound": true, "updatematerial": true}
const TIPI_SENZA_SPECCHI := {"light": true, "timer": true, "flasher": true, "primitive": true}
var _parti_senza_specchi := {}
func _serve_specchi(parte: int, membro: String) -> bool:
	if parte == 0:
		return not SENZA_SPECCHI.has(_minuscolo(membro))
	if _membro_solo_memoria(parte, membro):
		return false
	if _pezzi.has(parte) and _minuscolo(membro) == "isdropped":
		var t = _tipi_minuscoli.get(parte)
		if t == null:
			t = str(_pezzi[parte].get("tipo", "")).to_lower()
			_tipi_minuscoli[parte] = t
		if t == "surface" or t == "wall":
			return false       # la risposta sta in _stati_pezzi
	var f = _parti_senza_specchi.get(parte)
	if f == null:
		# F2: raccolte, plugin e tabellone non guardano la fisica; plugin e tabellone nascono durante il gioco,
		# quindi non si ricordano in _parti_senza_specchi
		if _plugin.has(parte) or (_tabellone != null and _tabellone.ha(parte)):
			return false
		f = _raccolte.has(parte) or (_pezzi.has(parte) and TIPI_SENZA_SPECCHI.has(str(_pezzi[parte].get("tipo", "")).to_lower()))
		_parti_senza_specchi[parte] = f
	return not bool(f)

func _chiamata_ponte(parte: int, membro: String, modo: int, args: Array) -> Array:
	if not traccia.is_valid():
		# F2: il tabellone risponde qui, senza passare dai controlli dei pezzi e dagli specchi
		if _tabellone != null and modo != 3 and _tabellone.ha(parte):
			var rt: Array = _tabellone.chiama(parte, membro, modo, args)
			if _ricorda_tab:
				if _tabellone.solo_questo:
					_motore.script_dimentica_chiamate_di(parte)
				if _tabellone.ricordabile:
					_motore.script_ricorda_chiamata(parte, _minuscolo(membro), modo, args, rt[1] if rt.size() > 1 else null)
				elif not _tabellone.neutro:
					_motore.script_dimentica_chiamate()
			if rt != [false]:
				return rt
			_errore("tabellone: membro sconosciuto " + membro.to_lower())
			return rt
		# F3: GetInPlay* delle luci risponde qui, senza copiare la fisica
		if parte > 1 and (modo == 0 or modo == 2) and _pezzi.has(parte):
			var mg := _minuscolo(membro)
			if mg.begins_with("getinplay") and _e_luce(parte):
				_conta(str(_pezzi[parte]["tipo"]), mg, modo)
				var vl = _luce_viva(parte, mg)
				var tipo_com_l := _tipo_com(parte, membro)
				if tipo_com_l == "":
					return [true, vl]
				var valore_l = _valore_com(tipo_com_l, vl)
				if typeof(valore_l) != typeof(vl) or valore_l != vl:
					return [true, valore_l]
				return [true, vl]
		if modo == 0:
			var palla = _parte_palline.get(parte)
			if palla != null:
				if _specchi_pigri: _copia_specchi_pigri()
				var mv := _minuscolo(membro)
				var val := 0.0
				var noto := true
				match mv:
					"velx": val = palla.vel.x
					"vely": val = palla.vel.y
					"z": val = palla.pos.z
					"y": val = palla.pos.y
					"x": val = palla.pos.x
					"velz": val = palla.vel.z
					_: noto = false
				if noto:
					_conta("ball", mv, modo)
					return [true, {"r4": val}]       # stessa risposta di _membro_pallina + _valore_com (Single)
		elif modo == 2 and args.size() >= 1:
			var racc = _raccolte.get(parte)
			if racc != null and membro == "_valore":
				var parti: Array = racc["parti"]
				var ind := int(args[0])
				if ind >= 0 and ind < parti.size():
					_conta(str(racc["tipo"]), "_valore", modo)
					return [true, {"parte": int(parti[ind])}]
		if parte == 0 and modo == 2 and not severo and _minuscolo(membro) == "stopsound" and args.size() > 0 and args[0] is String and _suoni_mancanti.has(_minuscolo(args[0])):
			_conta("globale", "stopsound", modo)
			return [true, null]          # suono che non esiste: niente da fermare
		if modo == 1 and args.size() > 0 and _solo_memoria(parte):
			var ml := _minuscolo(membro)
			if not SCRITTURE_SPECIALI.has(ml) and not ml.begins_with("timer"):
				_conta(str(_pezzi[parte]["tipo"]), ml, modo)
				_memoria_scrivi(parte, ml, args[0])      # non scrive nulla se il valore e' lo stesso
				return [true]
	if _specchi_pigri and _serve_specchi(parte, membro): _copia_specchi_pigri()
	if _veloci and _puo_toccare_fisica(parte, membro, modo):
		toccato = true
		_motore.script_specchi_sporchi()
	_dalla_memoria = false
	var r: Array = _chiamata(parte, membro, modo, args)
	if (modo != 0 and modo != 2) or r.size() < 2 or not bool(r[0]):
		return r
	var tipo_com := _tipo_com(parte, membro)
	if tipo_com == "":
		if _ricorda_valori and modo == 0 and _dalla_memoria and args.is_empty() and _ricordabile(parte):
			_motore.script_ricorda(parte, _minuscolo(membro), r[1])
		return r
	var valore = _valore_com(tipo_com, r[1])
	if _ricorda_valori and modo == 0 and _dalla_memoria and args.is_empty() and _ricordabile(parte):
		_motore.script_ricorda(parte, _minuscolo(membro), valore)
	if _ricorda_valori and modo == 0 and args.is_empty() and _minuscolo(membro) == "isdropped":
		var tp_is := str(_pezzi.get(parte, {}).get("tipo", "")).to_lower()
		if tp_is == "surface" or tp_is == "wall":
			_motore.script_ricorda(parte, "isdropped", valore)
	if typeof(valore) != typeof(r[1]) or valore != r[1]:
		return [r[0], valore]
	return r

## F1: pezzi il cui valore letto si ricorda nel C++ (luce, flasher, primitive); cache parte -> bool.
func _ricordabile(parte: int) -> bool:
	var r = _ricordabili.get(parte)
	if r == null:
		var t := ""
		if _pezzi.has(parte):
			t = str(_pezzi[parte].get("tipo", "")).to_lower()
		r = t == "light" or t == "flasher" or t == "primitive"
		_ricordabili[parte] = r
	return bool(r)

## L1: la parte è una LUCE? Tipo dalla cottura (elementi[].tipo, es. «luce») o da table.json ($type, es. «light»),
## MAI dal nome del pezzo.
func _e_luce(parte: int) -> bool:
	if not _pezzi.has(parte):
		return false
	if _luci_note.has(parte):
		return bool(_luci_note[parte])
	var p: Dictionary = _pezzi[parte]
	var t := str(p.get("tipo", "")).to_lower()
	var r := t == "light" or t == "luce"
	if not r:
		var tc := str(_tipi_cottura.get(str(p.get("nome", "")).to_lower(), ""))
		r = tc == "luce" or tc == "light"
	_luci_note[parte] = r
	return r

## L1: le scritture di State/BlinkPattern/BlinkInterval delle luci, in ordine (per la regia che nasce dopo le Init).
func scritture_luci() -> Array:
	return _scritture_luci.duplicate() if _ultime_luci.is_empty() else _ultime_luci.values()

## I comandi dati alle LightSeq dallo script, in ordine (copia).
func comandi_sequenze() -> Array:
	return _comandi_sequenze.duplicate(true)

## F1a (18/12/2026): quello che lo script leggerebbe ADESSO per un membro di un pezzo, letto a ogni fotogramma da chi
## disegna (come VUPIICS Play2D.cpp ScriptPartFrame: ReadBool/ReadFloat/ReadString sul pezzo vivo). Ordine della lettura
## di _chiamata_vera: stato del timer, memoria scritta dallo script, stato della fisica (IsDropped), valore della
## cottura, altrimenti «predefinito». Nessun segnale: si legge quando serve.
func _minuscolo(s: String) -> String:
	var r = _minuscole.get(s)
	if r == null:
		r = s.to_lower()
		_minuscole[s] = r
	return r


## F5: porta in _memoria le scritture che il C++ ha rinviato.
func _porta_scritture() -> void:
	if _motore == null:
		return
	var a: Array = _motore.script_scritture_attesa()
	var i := 0
	while i + 2 < a.size():
		_memoria_scrivi(int(a[i]), str(a[i + 1]), a[i + 2])
		i += 3


func _memoria_scrivi(parte: int, m: String, valore) -> void:
	var vecchia = _memoria_n.get(parte)
	if vecchia != null and (vecchia as Dictionary).has(m) and typeof((vecchia as Dictionary)[m]) == typeof(valore) and (vecchia as Dictionary)[m] == valore:
		return
	if m == "tablesoundvolume" and _motore != null and _motore.has_method("script_voci_perse"):
		_motore.script_voci_perse()
	if _ricorda_valori:
		_motore.script_dimentica(parte, m)
	_versione_memoria += 1
	_versione_parte[parte] = _versione_memoria
	_memoria["%d:%s" % [parte, m]] = valore
	var d = _memoria_n.get(parte)
	if d == null:
		d = {}
		_memoria_n[parte] = d
	d[m] = valore


func valore_pezzo(nome: String, membro: String, predefinito):
	if _rinvia and _letture_accese:
		_porta_scritture()
	var nl := _minuscolo(str(nome))
	var m := _minuscolo(str(membro))
	if _per_nome.has(nl):
		var parte: int = int(_per_nome[nl])
		var p: Dictionary = _pezzi.get(parte, {})
		if _timer.has(parte):
			var st: Dictionary = _timer[parte]
			var mt := m
			if str(p.get("tipo", "")).to_lower() == "timer":
				if m == "enabled":
					mt = "timerenabled"
				elif m == "interval":
					mt = "timerinterval"
			if mt == "timerinterval" and bool(st.get("noto_interval", false)):
				return int(st["raw"])
			if mt == "timerenabled" and bool(st.get("noto_enabled", false)):
				return bool(st["enabled"])
		var mp = _memoria_n.get(parte)
		if mp != null and (mp as Dictionary).has(m):
			return (mp as Dictionary)[m]
		if m == "isdropped" and _fisica != null:
			var tp := str(p.get("tipo", "")).to_lower()
			if tp == "hittarget":
				var bz = _fisica.bersaglio(str(p.get("nome", "")))
				if bz != null:
					return bool(bz.is_dropped)
			elif tp == "surface" or tp == "wall":
				var stp = _stati_pezzi.get(parte, {})
				if stp.has("isdropped") and stp["isdropped"] != null:
					return bool(stp["isdropped"])
		var vals: Dictionary = p.get("valori", {})
		if vals.has(m):
			return vals[m]
	if _valori_pezzi.has(nl):
		var v2: Dictionary = _valori_pezzi[nl]
		if v2.has(m):
			return v2[m]
	return predefinito


# ================================================================ A1a: i suoni comandati dallo script (VUPIICS)
## Nomi dei suoni chiesti dallo script e non trovati nel pack (per prove e rapporto).
func suoni_mancanti() -> Array:
	var k := _suoni_mancanti.keys()
	k.sort()
	return k

## Elenco dei suoni del pack, letto una volta sola da <pack>/sounds/ (nomi senza maiuscole, come PinTable::GetSound,
## pintable.cpp 4927-4934). Accanto a ogni file c'è <nome>.json con volume_offset, left_right_offset, rear_front_offset
## (interi in percento: quantizeSignedPercent, math.h 103-107) e output_target. La frequenza si legge solo dai WAV
## (intestazione RIFF): per MP3/OGG resta 0 (in A1a non si inventa).
func _leggi_suoni_pack() -> void:
	_suoni_pack.clear()
	_suoni_letti = true
	if _pack == "":
		return
	var dir := _pack.path_join("sounds")
	if not DirAccess.dir_exists_absolute(dir):
		return
	var d := DirAccess.open(dir)
	if d == null:
		return
	var elenco: Array = Array(d.get_files())
	elenco.sort()
	var sm = load("res://addons/themelooh_pinball_studio/motore/suoni_meccanici.gd") if suoni_tps else null
	for f in elenco:
		var nomef := str(f)
		var ext := nomef.get_extension().to_lower()
		if ext != "wav" and ext != "mp3" and ext != "ogg":
			continue
		var nome := nomef.get_basename().to_lower()
		if _suoni_pack.has(nome):
			continue
		var percorso := dir.path_join(nomef)
		var js := {}
		var jf := dir.path_join(nomef.get_basename() + ".json")
		if FileAccess.file_exists(jf):
			var x = JSON.parse_string(_leggi_testo(jf))
			if x is Dictionary:
				js = x
		var volume := int(js.get("volume_offset", 0))
		var ext_freq := ext
		if suoni_tps:
			var mecc: String = sm.per_nome(nome)
			if mecc != "":
				percorso = mecc
				volume = 0
				ext_freq = "wav"
		_suoni_pack[nome] = {
			"nome": nome, "file": percorso,
			"volume": volume,
			"pan": int(js.get("left_right_offset", 0)),
			"fade": int(js.get("rear_front_offset", 0)),
			"target": str(js.get("output_target", "playfield")).to_lower(),
			"freq": _frequenza_wav(percorso, ext_freq),
		}

## Frequenza in Hz del file WAV (chunk «fmt », campo sampleRate, little endian). 0 per MP3/OGG o file non leggibili.
static func _frequenza_wav(percorso: String, ext: String) -> int:
	if ext != "wav":
		return 0
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return 0
	var b := f.get_buffer(4096)
	f.close()
	if b.size() < 12 or b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 12).get_string_from_ascii() != "WAVE":
		return 0
	var i := 12
	while i + 8 <= b.size():
		var id := b.slice(i, i + 4).get_string_from_ascii()
		var sz := int(b.decode_u32(i + 4))
		if id == "fmt " and i + 16 <= b.size():
			return int(b.decode_u32(i + 12))
		i += 8 + sz + (sz & 1)
	return 0

## dequantizeSignedPercent (math.h 97-101): clamp(i/100, -1, 1)
static func _dequant_signed(i: int) -> float:
	return clampf(float(i) / 100.0, -1.0, 1.0)

## dequantizeUnsignedPercent (math.h 109-113): min(i/100, 1)
static func _dequant_unsigned(i: int) -> float:
	return minf(float(i) / 100.0, 1.0)

## I file dei suoni del pack (valori "file" di _suoni_pack), per prepararli all'avvio (Audio.prepara_script).
func file_dei_suoni() -> Array:
	if not _suoni_letti:
		_leggi_suoni_pack()
	var fuori: Array = []
	for nome in _suoni_pack:
		var d: Dictionary = _suoni_pack[nome]
		if d.has("file"):
			fuori.append(d["file"])
	return fuori

## Volume del tavolo (TableSoundVolume): valore scritto dallo script se c'è, altrimenti dalla cottura, altrimenti 1.0
## (pintable.cpp 3799); dequantizeUnsignedPercent (pintable.cpp 6142-6150).
func _volume_tavolo() -> float:
	var chiave := "1:tablesoundvolume"
	if _memoria.has(chiave):
		return _dequant_unsigned(int(_numero(_memoria[chiave], 100.0)))
	if _valori_tavolo.has("tablesoundvolume"):
		return _dequant_unsigned(int(_numero(_valori_tavolo["tablesoundvolume"], 100.0)))
	return 1.0

## Larghezza e altezza del tavolo (unità VPX) per PlaySoundAt: dalla cottura (tavolo.proprieta Width/Height),
## altrimenti i predefiniti di VUPIICS AudioPlayer.h 203-204 (950 × 2100).
func _dimensioni_tavolo() -> Vector2:
	var w := float(_numero(_valori_tavolo.get("width", 950.0), 950.0))
	var h := float(_numero(_valori_tavolo.get("height", 2100.0), 2100.0))
	if w <= 0.0:
		w = 950.0
	if h <= 0.0:
		h = 2100.0
	return Vector2(w, h)

static func _numero(v, def: float) -> float:
	if v == null:
		return def
	if v is bool:
		return 1.0 if v else 0.0
	if v is int or v is float:
		return float(v)
	if v is String and (v as String).strip_edges().is_valid_float():
		return (v as String).to_float()
	return def

## Argomento numerico con il default dell'IDL (motore_vpx/nomi_script.gd): l'engine VBScript passa solo gli argomenti dati.
static func _arg_num(args: Array, i: int, def: float) -> float:
	if i >= args.size():
		return def
	return _numero(args[i], def)

static func _arg_bool(args: Array, i: int, def: bool) -> bool:
	if i >= args.size() or args[i] == null:
		return def
	return _vero(args[i])

## CALCOLA I VALORI DI UN SUONO DELLO SCRIPT come VUPIICS (funzione pura, usata da PlaySound/PlaySoundAt e dalle prove).
## - guadagno: (dequantizeSignedPercent(volume del suono) + volume) × volume del tavolo (AudioPlayer.cpp 689/697),
##   poi saturate(x*m_mainVolume) e sqrt (SoundPlayer::ApplyVolume, 285-293; m_mainVolume = 1.0, AudioPlayer.h 197-198);
## - pan: pan del suono + pan della chiamata (AudioPlayer.cpp 696), clamp e de-curva ^0.1 (SoundPlayer.cpp 345-346);
##   con PlaySoundAt (ha_pos): nx = clamp(x/larghezza*2-1,-1,1), localPan = segno*|nx|^10 (338-341), la de-curva
##   riporta a nx;
## - fade: 0 col modo 3D predefinito SNDCFG_SND3D2CH (dati/predefiniti_vpx.json) che azzera rearFrontFade
##   (SoundPlayer.cpp 350-354); per output_target backglass non si applica (riga 347);
## - ripetizioni: loopcount < 0 → -1 (infinito), <= 1 → 1 (una volta), n → n volte (SoundPlayer.cpp 374-376);
## - tono: (freq + pitch) / freq (SoundPlayer.cpp 383-391); se randompitch > 0:
##   × (1 + randompitch*rndh² - randompitch*rndl²*0.5) (385-390). Se la frequenza non è nota (0) e pitch=0 e
##   randompitch<=0 il fattore è 1 (esatto); altrimenti tono=1 e tono_noto=false;
## - restart/usesame: passati come sono (AudioPlayer.cpp 726-741).
## rndh, rndl: i due numeri in [0,1) del generatore effetti (rand_fx_01, def.h 659), passati per le prove.
static func calcola_suono(dati: Dictionary, loopcount: int, volume: float, pan: float, randompitch: float, pitch: int,
		usesame: bool, restart: bool, front_rear_fade: float, volume_tavolo: float, ha_pos: bool, pos_x: float,
		pos_y: float, larghezza_tavolo: float, altezza_tavolo: float, rndh: float, rndl: float) -> Dictionary:
	var vol_suono := _dequant_signed(int(dati.get("volume", 0)))
	var gain_lin := (vol_suono + volume) * volume_tavolo
	var guadagno := sqrt(clampf(gain_lin, 0.0, 1.0))
	var pan_grezzo := _dequant_signed(int(dati.get("pan", 0))) + pan
	if ha_pos:
		var nx := clampf(pos_x / maxf(larghezza_tavolo, 1e-6) * 2.0 - 1.0, -1.0, 1.0)
		var lp := -pow(-nx, 10.0) if nx < 0.0 else pow(nx, 10.0)
		pan_grezzo = lp
	var p := clampf(pan_grezzo, -1.0, 1.0)
	var pan_curva := -pow(-p, 0.1) if p < 0.0 else pow(p, 0.1)
	var fade_curva := 0.0
	if str(dati.get("target", "playfield")) != "backglass" and not ha_pos:
		var fc := clampf(_dequant_signed(int(dati.get("fade", 0))) + front_rear_fade, -1.0, 1.0)
		fade_curva = -pow(-fc, 0.1) if fc < 0.0 else pow(fc, 0.1)
	# SoundPlayer.cpp 352-354: col modo 3D predefinito SNDCFG_SND3D2CH il fade effettivo è 0
	fade_curva = 0.0
	var ripetizioni := -1 if loopcount < 0 else (1 if loopcount <= 1 else loopcount)
	var freq := float(dati.get("freq", 0))
	var tono := 1.0
	var tono_noto := true
	if freq > 0.0:
		var nuova := freq + float(pitch)
		if randompitch > 0.0:
			nuova *= 1.0 + (randompitch * rndh * rndh) - (randompitch * rndl * rndl * 0.5)
		tono = nuova / freq
	elif pitch != 0 or randompitch > 0.0:
		tono = 1.0
		tono_noto = false
	return {"guadagno": guadagno, "pan": pan_curva, "fade": fade_curva, "ripetizioni": ripetizioni,
		"tono": tono, "tono_noto": tono_noto, "restart": restart, "usesame": usesame}

## Cerca il suono per nome senza maiuscole; non trovato: avviso UNA volta sola (come m_loggedSoundErrors di VPX,
## pintable.cpp 4935-4953). «knock»/«knocker»: VUPIICS chiama ushock_output_knock() (martelletto hardware): qui
## non c'è, si ignora e si dichiara.
func _dati_suono(nome: String) -> Dictionary:
	if not _suoni_letti:
		_leggi_suoni_pack()
	var nl := nome.to_lower()
	if nl == "knock" or nl == "knocker":
		return {}
	var dati = _suoni_pack.get(nl, null)
	if dati == null:
		if nome != "" and not _suoni_mancanti.has(nl):
			_suoni_mancanti[nl] = true
			if _veloci:
				_motore.script_suono_mancante(nl)
			push_warning("PlaySound/StopSound: suono non trovato nel pack: %s" % nome)
		return {}
	return dati

## PlaySound(Sound, LoopCount=1, Volume=1, pan=0, randompitch=0, pitch=0, usesame=0, restart=1, front_rear_fade=0)
## (motore_vpx/nomi_script.gd; ScriptGlobalTable.cpp 92; PinTable::PlaySound pintable.cpp 4935).
func _suona_script(args: Array) -> void:
	var nome := str(args[0]) if args.size() > 0 and args[0] != null else ""
	var dati := _dati_suono(nome)
	if dati.is_empty():
		return
	var dim := _dimensioni_tavolo()
	var v := calcola_suono(dati, int(_arg_num(args, 1, 1.0)), _arg_num(args, 2, 1.0), _arg_num(args, 3, 0.0),
		_arg_num(args, 4, 0.0), int(_arg_num(args, 5, 0.0)), _arg_bool(args, 6, false), _arg_bool(args, 7, true),
		_arg_num(args, 8, 0.0), _volume_tavolo(), false, 0.0, 0.0, dim.x, dim.y, _rng_suoni.randf(), _rng_suoni.randf())
	v["nome"] = str(dati["nome"])
	v["file"] = str(dati["file"])
	v["output_target"] = str(dati["target"])
	if _ricorda_valori:
		_motore.script_suono_acceso(nome.to_lower())
	suono_script.emit(v)

## PlaySoundAt(Sound, x, y, z=0, LoopCount=1, Volume=1, randompitch=0, pitch=0, usesame=0, restart=1)
## (motore_vpx/nomi_script.gd; ScriptGlobalTable.cpp 98; PinTable::PlaySoundAt pintable.cpp 4955; AudioPlayer.cpp 686-691).
## La z non entra nel suono stereo (SoundPlayer.cpp 338-341 usa solo x e y).
func _suona_script_at(args: Array) -> void:
	var nome := str(args[0]) if args.size() > 0 and args[0] != null else ""
	var dati := _dati_suono(nome)
	if dati.is_empty():
		return
	var dim := _dimensioni_tavolo()
	var v := calcola_suono(dati, int(_arg_num(args, 4, 1.0)), _arg_num(args, 5, 1.0), 0.0,
		_arg_num(args, 6, 0.0), int(_arg_num(args, 7, 0.0)), _arg_bool(args, 8, false), _arg_bool(args, 9, true),
		0.0, _volume_tavolo(), true, _arg_num(args, 1, 0.0), _arg_num(args, 2, 0.0), dim.x, dim.y, _rng_suoni.randf(), _rng_suoni.randf())
	v["nome"] = str(dati["nome"])
	v["file"] = str(dati["file"])
	v["output_target"] = str(dati["target"])
	if _ricorda_valori:
		_motore.script_suono_acceso(nome.to_lower())
	suono_script.emit(v)

## StopSound(Sound) (ScriptGlobalTable.cpp 110; PinTable::StopSound pintable.cpp 4975; AudioPlayer.cpp 752-759):
## si fermano tutti i player di quel suono. Suono non trovato → avviso una volta sola, nessun segnale.
func _ferma_suono(args: Array) -> void:
	var nome := str(args[0]) if args.size() > 0 and args[0] != null else ""
	if nome == "":
		return
	var nl := nome.to_lower()
	if nl == "knock" or nl == "knocker":
		return
	var dati := _dati_suono(nome)
	if dati.is_empty():
		return
	suono_fermato.emit(str(dati["nome"]))
	if _ricorda_valori:
		_motore.script_suono_mancante(nl)

## S3b: tipo COM del membro del pezzo ("" se non è in tabella). Il tipo TPS è lo $type del pack; parte 0 = oggetto
## globale (ITableGlobal), palline = «ball», raccolte = «collection».
func _tipo_com(parte: int, membro: String) -> String:
	var tipo := ""
	if parte == 0:
		tipo = "globale"
	elif _pezzi.has(parte):
		tipo = str(_pezzi[parte]["tipo"]).to_lower()
	elif _raccolte.has(parte):
		tipo = str(_raccolte[parte]["tipo"]).to_lower()
	elif _parte_palline.has(parte):
		tipo = "ball"
	if tipo == "":
		return ""
	return NomiScript.tipo_di(tipo, membro)

## S3b: valore semplice -> valore del tipo COM del membro (vedi NomiScript). null resta null.
func _valore_com(tipo_com: String, valore):
	if valore == null:
		return valore
	match tipo_com:
		"r4":
			if valore is int or valore is float or valore is bool:
				return {"r4": float(valore)}
		"i4":
			if valore is bool:
				return 1 if valore else 0
			if valore is int or valore is float:
				return int(valore)
			if valore is String and (valore as String).is_valid_int():
				return (valore as String).to_int()
		"bool":
			if valore is bool or valore is int or valore is float or valore is String:
				return _vero(valore)
		"str":
			if not (valore is String):
				return str(valore)
	return valore

func _chiamata_vera(parte: int, membro: String, modo: int, args: Array) -> Array:
	var m := membro.to_lower()
	# ---- oggetto globale (parte 0)
	if parte == 0:
		# S2b6: le costanti dell'API di script di VPX (SeqRandom, LightStateOn, ...) sono nomi dell'oggetto globale
		# (in VUPIICS GetIDsOfNames di ScriptGlobalTable). Esistenza e lettura rispondono col valore, in permissiva e
		# in severa, e NON si contano in uso. Una variabile dello script con lo stesso nome ha la precedenza (VBScript
		# la trova prima e non chiede nulla all'oggetto globale).
		if (modo == 3 or modo == 0) and NomiScript.costanti().has(m):
			if modo == 3:
				return [true]
			return [true, int(NomiScript.costanti()[m])]
		# S2c3: i tasti del giocatore (LeftFlipperKey, PlungerKey, LeftTiltKey…), come i getter di ScriptGlobalTable:
		# 0x10000 | id dell'azione (tabella TASTI_VPX qui sopra). Si scrivono mai: in permissiva si ignora.
		if TASTI_VPX.has(m):
			if modo == 3:
				return [true]
			if modo == 0:
				return [true, codice_tasto(str(TASTI_VPX[m]))]
			return [true]
		# 17/12/2026: versione del programma come VUPIICS (ScriptGlobalTable::get_Version/get_VPBuildVersion/...,
		# core/vpversion.h 10.9.0 e git_version.h GIT_REVISION 9999 della compilazione). Prima vuote: gli
		# script comuni che controllano la versione sbagliavano strada e restavano senza fondale.
		if VERSIONE_VPX.has(m):
			if modo == 3:
				return [true]
			_conta("globale", m, modo)
			if modo == 1:
				return [true] if not severo else [false]
			return [true, VERSIONE_VPX[m]]
		# Orologio di gioco: VUPIICS src/core/ScriptGlobalTable.cpp get_GameTime -> LONG g_pplayer->m_time_msec;
		# get_PreciseGameTime -> double g_pplayer->m_time_sec. In TPS lo stesso tempo è _tempo_ms.
		if m == "gametime" or m == "precisegametime":
			if modo == 3:
				return [true]
			_conta("globale", m, modo)
			if modo == 1:
				return [true] if not severo else [false]
			if m == "gametime":
				return [true, int(_tempo_ms)]
			return [true, float(_tempo_ms) / 1000.0]
		# H (21/12/2026): le proprietà della modalità di gioco, come ScriptGlobalTable.cpp di VUPIICS
		# (get_RenderingMode 1293-1308: 0 = 2D, 1 = Stereo 3D, 2 = VR; get_ShowDT/get_ShowFSS 792-812: in
		# Play2D fasulle, Play2D::RispostaCabinato, R21M). TPS gioca solo in 2D (nessuno stereo, nessun visore):
		# RenderingMode vale 0 (Long), ShowDT e ShowFSS False. Prima rispondevano vuoto (Empty): uno script che
		# confronta o passa il valore a una funzione vedeva Empty invece di 0, e in modalità severa falliva.
		if m == "renderingmode" or m == "showdt" or m == "showfss":
			if modo == 3:
				return [true]
			_conta("globale", m, modo)
			if modo == 1:
				return [true] if not severo else [false]
			return [true, 0] if m == "renderingmode" else [true, false]
		if m == "tpsballscount" or m == "tpsballat":
			if modo == 3:
				return [true]
			_sincronizza_palline()
			var vive := _palline_vive()
			if m == "tpsballscount":
				return [true, vive.size()]
			var i := -1
			if args.size() > 0 and args[0] != null:
				i = int(args[0])
			if i < 0 or i >= vive.size():
				return [false]
			return [true, {"parte": int(_palline_parte[vive[i]])}]
		# CL3: TpsClassifica <punti> (o TpsClassifica(punti) in una condizione): il punteggio va alla classifica di
		# TPS (segnale partita_finita, differito). Ritorna False come funzione, cosi' lo script prende il ramo Else.
		if m == "tpsclassifica":
			if modo == 3:
				return [true]
			if classifica_accesa:
				var v := 0.0
				if args.size() > 0 and args[0] != null:
					if args[0] is int or args[0] is float:
						v = float(args[0])
					elif args[0] is String:
						v = (args[0] as String).to_float()
				if v > 0.0:
					partita_finita.emit.call_deferred(int(v))
			return [true, false]
		if m == "activeball":
			if modo == 3:
				return [true]
			_conta("globale", m, modo)
			if modo == 1:
				return [true] if not severo else [false]
			_sincronizza_palline()
			if _palla_attiva == null or not _palline_parte.has(_palla_attiva):
				if severo:
					return [false]
				return [true, null]
			return [true, {"parte": int(_palline_parte[_palla_attiva])}]
		if m == "getballs":
			if modo == 3:
				return [true]
			_conta("globale", m, modo)
			# Di norma lo script usa la funzione GetBalls aggiunta in coda (array vero); qui solo il ripiego.
			if severo:
				return [false]
			return [true, null]
		if modo == 3:
			# Controllo di esistenza: NON è una chiamata, non si conta.
			return [_globali_set.has(m)]
		_conta("globale", m, modo)
		if m == "filename":
			return [true, _file_vpx_tavolo]
		if m == "gettextfile":
			return [true, _get_text_file(args)]
		if m == "createpluginobject":
			return _crea_oggetto_plugin(args)
		if m == "savevalue":
			_salva_valore(args)
			return [true, null]
		if m == "loadvalue":
			return [true, _leggi_valore(args)]
		if severo:
			return [false]
		# A1a (18/12/2026): PlaySound/PlaySoundAt/StopSound in permissiva (in severa restano [false] come prima).
		# _conta è già stata chiamata una volta sola sopra: la risposta e i conteggi restano quelli di prima.
		if m == "playsound":
			_suona_script(args)
			return [true, null]
		# 25/12/2026: Nudge angolo, forza → motore (ScriptGlobalTable::Nudge di VUPIICS). Prima non faceva nulla.
		if m == "nudge":
			if _motore != null and _motore.has_method("scossa") and args.size() >= 2 and args[0] != null and args[1] != null:
				_motore.scossa(float(args[0]), float(args[1]))
			return [true, null]
		if m == "playsoundat":
			_suona_script_at(args)
			return [true, null]
		if m == "stopsound":
			_ferma_suono(args)
			return [true, null]
		return [true, null]
	# ---- raccolte
	if _raccolte.has(parte):
		var r: Dictionary = _raccolte[parte]
		_conta(str(r["tipo"]), m, modo)
		var parti: Array = r["parti"]
		if m == "count" and modo != 1:
			return [true, parti.size()]
		if (m == "item" or m == "_valore") and args.size() >= 1:
			var i := int(args[0])
			if i < 0 or i >= parti.size():
				return [false]
			return [true, {"parte": int(parti[i])}]
		if severo:
			return [false]
		return [true, null]
	# ---- pezzi (tavolo compreso)
	if _pezzi.has(parte):
		var p: Dictionary = _pezzi[parte]
		# VUPIICS pintable.cpp 6965-7117 (PinTable::get_Option): valore salvato o predefinito; E_FAIL se i parametri non tornano.
		if parte == 1 and m == "option":
			if modo == 3:
				return [true]
			_conta("table", m, modo)
			var nome_opt: String = str(args[0]).strip_edges().to_lower() if args.size() > 0 else ""
			var chiave: String = ""
			for i in nome_opt.length():
				var c: String = nome_opt[i]
				chiave += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
			if modo == 1:
				if args.size() > 0:
					_opzioni[chiave] = float(args[-1])
				return [true]
			if args.size() < 5:
				return [false]
			var vmin: float = float(args[1])
			var vmax: float = float(args[2])
			var passo: float = float(args[3])
			var predef: float = float(args[4])
			if vmin >= vmax or passo <= 0.0 or predef < vmin or predef > vmax:
				return [false]
			var valore: float = float(_opzioni.get(chiave, predef))
			if (args.size() > 6 and typeof(args[6]) == TYPE_ARRAY) or (round(passo) == 1.0 and round(vmin) == vmin):
				valore = float(int(valore))
			return [true, valore]
		# D1c3 (18/12/2026): Table1.Filename in VUPIICS e' il path del file .vpx del tavolo (senza estensione): lo
		# script fa FlexDMD.TableFile = Table1.Filename & ".vpx" per le risorse VPX.* lette dal plugin col file .vpx.
		if parte == 1 and m == "filename":
			if modo == 3:
				return [true]
			if modo == 0:
				return [true, _file_vpx_tavolo]
			return [true] if not severo else [false]
		_conta(str(p["tipo"]), m, modo)
		# S2c1a: TimerInterval/TimerEnabled come IEditable (ieditable.cpp 175-197): TimerInterval si scrive
		# grezzo e chiama SEMPRE SetInterval; TimerEnabled chiama TimerStateChange solo se il valore cambia.
		# S2c2b2b: i pezzi di tipo Timer di VPX hanno SOLO gli alias Enabled/Interval (motore_vpx/nomi_script.gd;
		# timer.h 78-81 get_/put_Enabled → TimerEnabled, get_/put_Interval → TimerInterval; nel proxy standalone
		# Timer::GetIDsOfNames 8481-8494 espone Enabled/Interval e non TimerEnabled/TimerInterval). Lo script dei
		# tavoli scrive quasi sempre «Timer.Enabled = …»: senza l'alias il timer non partiva.
		var m_timer := m
		if str(p["tipo"]).to_lower() == "timer":
			if m == "enabled":
				m_timer = "timerenabled"
			elif m == "interval":
				m_timer = "timerinterval"
		if _timer.has(parte) and (m_timer == "timerinterval" or m_timer == "timerenabled"):
			var st: Dictionary = _timer[parte]
			if modo == 1:
				if m_timer == "timerinterval":
					var iv := 0
					if args.size() > 0 and args[0] != null:
						iv = int(args[0])
					_timer_interval(parte, iv)
				else:
					var ab := false
					if args.size() > 0:
						ab = _vero(args[0])
					_timer_enabled(parte, ab)
				return [true]
			if modo == 0 or modo == 2:
				# S2c2a2: il timer risponde col suo stato solo se il valore è noto (dalla cottura o scritto dallo
				# script); altrimenti si scende nel comportamento permissivo/severo come ogni altra proprietà.
				if m_timer == "timerinterval" and bool(st.get("noto_interval", false)):
					return [true, int(st["raw"])]
				if m_timer == "timerenabled" and bool(st.get("noto_enabled", false)):
					return [true, bool(st["enabled"])]
		# S2c2b1: comandi dello script su buche, bersagli, muri/rampe, palette -> fisica vera.
		var rf = _azione_fisica(parte, p, m, modo, args)
		if rf != null:
			return rf
		if modo != 1 and m.begins_with("getinplay") and _e_luce(parte):
			return [true, _luce_viva(parte, m)]
		if m == "duration" and modo != 1 and args.size() >= 3 and _e_luce(parte):
			_scrivi_stato_luce(parte, _stato_luce(args[0]))
			if int(args[1]) > 0:
				_durate_luci[parte] = [_tempo_ms + int(args[1]), _stato_luce(args[2])]
			else:
				_durate_luci.erase(parte)
			return [true, null]
		# LightSeq.Play / StopPlay dello script -> motore SequenzeLuci (lightseq.cpp 369-460).
		if modo != 1 and (m == "play" or m == "stopplay"):
			var tp_seq := str(p.get("tipo", "")).to_lower()
			if tp_seq == "sequenza_luci" or tp_seq == "lightseq":
				var argomenti: Array = []
				if m == "play":
					var predef := [0, 0, 1, 0]
					for i in 4:
						var v := int(predef[i])
						if i < args.size() and args[i] != null:
							var ta := typeof(args[i])
							if ta == TYPE_INT or ta == TYPE_FLOAT:
								v = int(args[i])
							elif ta == TYPE_STRING:
								if str(args[i]).is_valid_int():
									v = int(args[i])
								elif str(args[i]).is_valid_float():
									v = int(float(args[i]))
						argomenti.append(v)
					var iv = _memoria.get("%d:updateinterval" % parte)
					if iv == null:
						iv = (p.get("valori", {}) as Dictionary).get("updateinterval", 25)
					argomenti.append(int(iv) if iv != null else 25)
				var nome_seq := str(p.get("nome", ""))
				_comandi_sequenze.append([nome_seq, m, argomenti])
				while _comandi_sequenze.size() > 200:
					_comandi_sequenze.pop_front()
				sequenza_comandata.emit(nome_seq, m, argomenti)
				return [true, null]
		if modo == 1:
			if m == "name":
				return [true]
			var scritto = args[0] if args.size() > 0 else null
			if m == "state" and _durate_luci.has(parte) and _stato_luce(scritto) != _stato_luce(_memoria.get("%d:state" % parte)):
				_durate_luci.erase(parte)
			_memoria_scrivi(parte, m, scritto)
			if _e_luce(parte) and (m == "state" or m == "blinkpattern" or m == "blinkinterval"):
				var nome_luce := str(p["nome"])
				_annota_luce(nome_luce, membro, scritto)
				luce_scritta.emit(nome_luce, membro, scritto)
			return [true]
		if m == "name":
			return [true, p["nome"]]
		if modo == 0:
			var chiave := "%d:%s" % [parte, m]
			if _memoria.has(chiave):
				_dalla_memoria = true
				return [true, _memoria[chiave]]
			var vals: Dictionary = p.get("valori", {})
			if vals.has(m):
				_dalla_memoria = true
				return [true, vals[m]]
		# metodi, proprietà sconosciute: permissivo o severo
		if severo:
			return [false]
		return [true, null]
	# ---- tabellone FlexDMD nostro (tabellone_comandi.gd)
	if _tabellone != null and _tabellone.ha(parte):
		var rtab: Array = _tabellone.chiama(parte, membro, modo, args)
		if _ricorda_tab and not _tabellone.neutro:
			_motore.script_dimentica_chiamate()
		if modo != 3 and rtab == [false]:
			_errore("tabellone: membro sconosciuto " + m)
		return rtab
	# ---- oggetti muti dei plugin (S2b4 + S2b5): parte nuova, tipo «plugin:<classe>», uso
	# «plugin.<classe>.<membro>» sempre con la classe d'origine (anche per gli oggetti figli).
	if _plugin.has(parte):
		var pl: Dictionary = _plugin[parte]
		var classe_pl := str(pl["classe"])
		_conta("plugin." + classe_pl, m, modo)
		var chiave_pl := "%d:%s" % [parte, m]
		if modo == 1:
			_memoria_scrivi(parte, m, args[0] if args.size() > 0 else null)
			return [true]
		# Proprietà già scritta: si rilegge uguale (anche se richiamata come metodo).
		if _memoria.has(chiave_pl) and (modo == 0 or modo == 2):
			return [true, _memoria[chiave_pl]]
		if severo:
			return [false]
		# Valore predefinito (DISPID_VALUE → membro «_valore») di un oggetto muto: vuoto (tipo 0), così
		# `If x Then` e `x = ""` non danno errore.
		if m == "_valore":
			return [true, null]
		if modo == 3:
			return [true]
		# S2b5: in permissiva un membro letto o un metodo chiamato sconosciuto restituisce un oggetto muto figlio della
		# stessa classe d'origine (catena: F.NewGroup(...).AddActor ...).
		# 17/12/2026: lo STESSO membro con gli STESSI argomenti sullo stesso oggetto dà lo stesso figlio, come un
		# oggetto vero (DMDScene.GetImage("Dig1") è sempre la stessa immagine). Prima ogni chiamata creava un figlio
		# nuovo: in una partita lunga (timer del DMD) si arrivava al limite e da lì Controller/FlexDMD erano vuoti
		# («Object required» negli script dei tavoli, Sub interrotte a metà).
		var chiave_figlio := "%d:%s:%s" % [parte, m, var_to_str(args)]
		if _figli_plugin.has(chiave_figlio):
			return [true, {"parte": _figli_plugin[chiave_figlio]}]
		var figlia := _nuovo_oggetto_muto(classe_pl)
		if figlia < 0:
			return [true, null]
		_figli_plugin[chiave_figlio] = figlia
		return [true, {"parte": figlia}]
	# ---- palline (S2c2a): una parte per pallina viva. Proprietà fisiche sulla PallaVPX vera di FisicaVPX;
	# proprietà solo grafiche (e Name/UserValue) ricordate in memoria, come in VUPIICS.
	if _parte_palline.has(parte):
		_conta("ball", m, modo)
		return _membro_pallina(parte, _parte_palline[parte], m, modo, args)
	# parte sconosciuta
	if severo:
		return [false]
	return [true, null]


## S2c2a: lettura/scrittura di un membro della pallina, con le stesse conversioni di VUPIICS (parts/ball.cpp):
## posizione/velocità in unità VPU, AngVel = angmom / Inertia(), Inertia() = 2/5 r² m (PallaVPX.inerzia()).
func _membro_pallina(parte: int, palla, m: String, modo: int, args: Array) -> Array:
	var v = args[0] if args.size() > 0 else null
	if modo == 1:
		match m:
			"x":
				palla.pos.x = float(v)
			"y":
				palla.pos.y = float(v)
			"z":
				palla.pos.z = float(v)
			"velx":
				palla.vel.x = float(v)
			"vely":
				palla.vel.y = float(v)
			"velz":
				palla.vel.z = float(v)
			"angvelx":
				palla.angmom.x = float(v) * palla.inerzia()
			"angvely":
				palla.angmom.y = float(v) * palla.inerzia()
			"angvelz":
				palla.angmom.z = float(v) * palla.inerzia()
			"angmomx":
				palla.angmom.x = float(v)
			"angmomy":
				palla.angmom.y = float(v)
			"angmomz":
				palla.angmom.z = float(v)
			"mass":
				palla.mass = float(v)
			"radius":
				palla.radius = float(v)
			"id":
				# VUPIICS put_ID: l'ID non si può cambiare (fallisce se diverso).
				if int(v) != int(palla.id):
					return [false]
				return [true]
			"name":
				_memoria_pallina(parte)["name"] = str(v) if v != null else ""
				return [true]
			"uservalue":
				_memoria_pallina(parte)["uservalue"] = v
				return [true]
			"color":
				_memoria_pallina(parte)["color"] = int(v) if v != null else 0
				return [true]
			"image":
				_memoria_pallina(parte)["image"] = str(v) if v != null else ""
				return [true]
			"frontdecal":
				_memoria_pallina(parte)["frontdecal"] = str(v) if v != null else ""
				return [true]
			"decalmode", "reflectionenabled", "forcereflection", "visible":
				_memoria_pallina(parte)[m] = _vero(v)
				return [true]
			"bulbintensityscale", "playfieldreflectionscale":
				_memoria_pallina(parte)[m] = float(v) if v != null else 0.0
				return [true]
			_:
				if severo:
					return [false]
				return [true]
		# proprietà fisica scritta: portarla subito nella pallina vera (e nel mondo C++, se c'è)
		if _fisica != null and _fisica.has_method("allinea_palline"):
			_fisica.allinea_palline()
		return [true]
	if modo == 0 or modo == 2:
		match m:
			"x":
				return [true, palla.pos.x]
			"y":
				return [true, palla.pos.y]
			"z":
				return [true, palla.pos.z]
			"velx":
				return [true, palla.vel.x]
			"vely":
				return [true, palla.vel.y]
			"velz":
				return [true, palla.vel.z]
			"angvelx":
				return [true, palla.angmom.x / palla.inerzia()]
			"angvely":
				return [true, palla.angmom.y / palla.inerzia()]
			"angvelz":
				return [true, palla.angmom.z / palla.inerzia()]
			"angmomx":
				return [true, palla.angmom.x]
			"angmomy":
				return [true, palla.angmom.y]
			"angmomz":
				return [true, palla.angmom.z]
			"mass":
				return [true, palla.mass]
			"radius":
				return [true, palla.radius]
			"id":
				return [true, palla.id]
			"name":
				var mp: Dictionary = _ball_memoria.get(parte, {})
				if mp.has("name"):
					return [true, mp["name"]]
				return [true, "LiveBall%d" % int(palla.id)]
			"uservalue":
				var mpu: Dictionary = _ball_memoria.get(parte, {})
				if mpu.has("uservalue"):
					return [true, mpu["uservalue"]]
				return [true, null]
			_:
				if PALLINA_GRAFICHE.has(m):
					var mg: Dictionary = _ball_memoria.get(parte, {})
					if mg.has(m):
						return [true, mg[m]]
					return [true, PALLINA_GRAFICHE[m]]
	if severo:
		return [false]
	return [true, null]


func _memoria_pallina(parte: int) -> Dictionary:
	if not _ball_memoria.has(parte):
		_ball_memoria[parte] = {}
	return _ball_memoria[parte]


## Crea una parte nuova muta per un oggetto dei plugin (radice o figlio a catena), con la sua classe d'origine.
## Oltre MAX_OGGETTI_MUTI_PLUGIN per caricamento risponde -1 e annota UNA volta l'errore.
func _nuovo_oggetto_muto(classe: String) -> int:
	if _plugin.size() >= MAX_OGGETTI_MUTI_PLUGIN:
		_errore("troppi oggetti muti dei plugin")
		return -1
	var parte := _prossima_parte
	_prossima_parte += 1
	_plugin[parte] = {"classe": classe}
	return parte


func _nuova_parte_tabellone() -> int:
	var p := _prossima_parte
	_prossima_parte += 1
	return p


func dammi_dmd() -> Dictionary:
	return _tabellone.immagine() if _tabellone != null else {}


func avanza_tabellone(secondi: float) -> void:
	if _tabellone != null:
		_tabellone.avanza(secondi)
		if _ricorda_tab:
			var st: int = _tabellone.struttura_totale()
			if st != _struttura_tab:
				_struttura_tab = st
				_motore.script_dimentica_chiamate()


## CreatePluginObject("classe"): classe non registrata in CLASSI_PLUGIN → [false] (nessun oggetto).
## Oggi: le classi flexdmd* creano una parte nuova nel nostro tabellone (TabelloneComandi); tutte le altre classi
## diventano una parte nuova muta. Restituisce {"parte": n}. Oltre il limite degli oggetti muti → vuoto.
func _crea_oggetto_plugin(args: Array) -> Array:
	var classe := ""
	if args.size() >= 1 and args[0] != null:
		classe = str(args[0]).to_lower()
	if not CLASSI_PLUGIN.has(classe):
		return [false]
	if classe.begins_with("flexdmd"):
		if _tabellone == null:
			_tabellone = TabelloneComandi.new()
			if _ricorda_tab:
				_struttura_tab = -1
				_motore.script_dimentica_chiamate()
			var dir_immagini := ""
			if _pack != "":
				dir_immagini = _pack.path_join("images")
			_tabellone.prepara(_nuova_parte_tabellone, dir_immagini)
		if not _oggetti_plugin.has(classe):
			_oggetti_plugin.append(classe)
		var ptb: int = _tabellone.crea()
		if _ricorda_tab:
			_struttura_tab = _tabellone.struttura_totale()
			_motore.script_dimentica_chiamate()
		return [true, {"parte": ptb}]
	var parte := _nuovo_oggetto_muto(classe)
	if parte < 0:
		return [true, null]
	if not _oggetti_plugin.has(classe):
		_oggetti_plugin.append(classe)
	return [true, {"parte": parte}]


## GetTextFile(nome): cerca senza maiuscole/minuscole prima nel pack, poi in ognuna di cartelle_script.
## Restituisce il testo (UTF-8 se valido, altrimenti latin-1 byte per byte); non trovato → "" e nota negli errori.
func _get_text_file(args: Array) -> String:
	var nome := ""
	if args.size() >= 1 and args[0] != null:
		nome = str(args[0])
	if nome == "":
		return ""
	for c in [_pack] + _cartelle_script:
		var base := str(c)
		if base == "":
			continue
		var trovato := _risolvi_file(base, nome)
		if trovato != "":
			_file_letti.append(nome)
			# 17/12/2026: come VUPIICS ScriptGlobalTable::GetTextFile (460-465), anche i file .vbs letti dallo script
			# (core.vbs, controller.vbs…) passano per ApplyScriptCOMObjectOverrides: CreateObject("B2S.Server") in
			# controller.vbs diventa CreatePluginObject. Prima restava CreateObject → errore 429, B2SOn falso.
			if plugin_attivi and nome.get_extension().to_lower() == "vbs":
				return _riscrivi_createobject(_leggi_testo(trovato))
			return _leggi_testo(trovato)
	if not _file_mancanti.has(nome.to_lower()):
		_file_mancanti[nome.to_lower()] = true
		_errore("GetTextFile: file non trovato: %s" % nome)
	return ""


## Risolve un percorso relativo dentro base cercando i nomi senza maiuscole/minuscole.
static func _risolvi_file(base: String, rel: String) -> String:
	var cur := base
	for pezzo in rel.replace("\\", "/").split("/", false):
		if pezzo == ".":
			continue
		if pezzo == "..":
			cur = cur.path_join(pezzo).simplify_path()
			continue
		if not DirAccess.dir_exists_absolute(cur):
			return ""
		var esatto := cur.path_join(pezzo)
		if FileAccess.file_exists(esatto) or DirAccess.dir_exists_absolute(esatto):
			cur = esatto
			continue
		var d := DirAccess.open(cur)
		if d == null:
			return ""
		var l := pezzo.to_lower()
		var trov := ""
		for f in d.get_files():
			if f.to_lower() == l:
				trov = cur.path_join(f)
				break
		if trov == "":
			for s in d.get_directories():
				if s.to_lower() == l:
					trov = cur.path_join(s)
					break
		if trov == "":
			return ""
		cur = trov
	return cur if FileAccess.file_exists(cur) else ""


## Testo di un file: UTF-8 se i byte sono UTF-8 validi (BOM tolto), altrimenti latin-1 byte per byte.
static func _leggi_testo(percorso: String) -> String:
	var b := FileAccess.get_file_as_bytes(percorso)
	if _utf8_valido(b):
		var s := b.get_string_from_utf8()
		if s.begins_with(String.chr(0xFEFF)):
			s = s.substr(1)
		return s
	var out := ""
	for x in b:
		out += String.chr(x)
	return out


## Vero se tutti i byte sono una sequenza UTF-8 valida (niente surrogati, niente overlong, niente > U+10FFFF).
static func _utf8_valido(b: PackedByteArray) -> bool:
	var i := 0
	var n := b.size()
	while i < n:
		var c := b[i]
		if c < 0x80:
			i += 1
			continue
		var k := 0
		var minv := 0
		if c >= 0xC2 and c <= 0xDF:
			k = 1
			minv = 0x80
		elif c >= 0xE0 and c <= 0xEF:
			k = 2
			minv = 0x800
		elif c >= 0xF0 and c <= 0xF4:
			k = 3
			minv = 0x10000
		else:
			return false
		if i + k >= n:
			return false
		var cp := c & (0x7F >> k)
		for j in range(1, k + 1):
			var cc := b[i + j]
			if cc < 0x80 or cc > 0xBF:
				return false
			cp = (cp << 6) | (cc & 0x3F)
		if cp < minv or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF):
			return false
		i += k + 1
	return true


static func _norm(s: String) -> String:
	return s.to_lower().replace("_", "")


## Valore vero/falso da JSON o dallo script (VBScript: Boolean, -1/0, "True"/"False").
static func _vero(v) -> bool:
	if v is bool:
		return v
	if v == null:
		return false
	if v is String:
		return (v as String).to_lower() in ["true", "1", "-1"]
	return int(v) != 0


func _conta(tipo: String, membro: String, modo: int) -> void:
	var d = _uso_n.get(tipo)
	if d == null:
		d = {}
		_uso_n[tipo] = d
	var dm = d.get(membro)
	if dm == null:
		dm = {}
		d[membro] = dm
	dm[modo] = int(dm.get(modo, 0)) + 1


func _errore(testo: String) -> void:
	if not testo in _errori:
		_errori.append(testo)


## Rapporto completo: {"ok", "errori", "errori_script", "init_chiamate", "uscita", "uso", "pezzi", "raccolte",
## "file_letti", "oggetti_plugin", "eventi_chiamati", "timer_scattati", "senza_valori", "avvisi"}.
## 17/12/2026: stato del generatore casuale di VBScript (Rnd, 24 bit) come lo registra VUPIICS in misura (Export2D
## MeasureBeforeTimers: Rnd(0) * 2^24); -1 se lo script non c'è o non risponde.
func stato_rnd() -> int:
	if _motore == null:
		return -1
	var s := str(_motore.script_valuta("Rnd(0) * 16777216"))
	if not s.is_valid_float():
		return -1
	return int(round(s.to_float()))


## 17/12/2026: mette il generatore di Rnd nello stato «stato» (24 bit) registrato da VUPIICS, così lo script pesca gli
## stessi numeri casuali di VPX (i tavoli lo seminano con l'orologio: Randomize). Usa solo VBScript: Rnd(f) con f negativo
## in Wine vbscript (global.c, Global_Rnd) prende i bit v del float f e fa stato = prossimo(v + (v >> 24)), con
## prossimo(x) = (x * 0x43fd43fd + 0xc39ec3) & 0xffffff. Si sceglie f così che il risultato sia «stato»; f si scrive come
## -(n / 2^k), una divisione esatta, per non dipendere dalla lettura dei numeri decimali.
func imposta_rnd(stato: int) -> bool:
	if _motore == null or stato < 0:
		return false
	const MOLT := 0x43fd43fd & 0xffffff
	var inv := MOLT   # inverso di MOLT modulo 2^24 (metodo di Newton: ogni passo raddoppia i bit giusti)
	for i in 5:
		inv = (inv * ((2 - ((MOLT * inv) & 0xffffff)) & 0xffffff)) & 0xffffff
	var v := (((stato - 0xc39ec3) & 0xffffff) * inv) & 0xffffff
	var bit := 0xBF000000 | ((v - 0xBF) & 0xffffff)   # float negativo, byte alto 0xBF: v + (v >> 24) torna a v
	var esp := (bit >> 23) & 0xff
	var n := 0x800000 | (bit & 0x7fffff)
	return _motore.script_esegui("Call Rnd(-(%d / %d))" % [n, 1 << (150 - esp)])


func rapporto() -> Dictionary:
	var uso := {}
	for tipo in _uso_n:
		for membro in _uso_n[tipo]:
			for modo in _uso_n[tipo][membro]:
				uso["%s.%s:%d" % [tipo, membro, modo]] = int(_uso_n[tipo][membro][modo])
	if _veloci:
		var uv: Dictionary = _motore.script_uso_veloce()
		for k in uv:
			uso[k] = int(uso.get(k, 0)) + int(uv[k])
	return {
		"ok": _avvio_ok and _errori.is_empty(),
		"errori": _errori.duplicate(),
		"errori_script": _errori_script,
		"init_chiamate": _init_chiamate,
		"uscita": _uscita.duplicate(),
		"uso": uso,
		"pezzi": _n_pezzi,
		"raccolte": _n_raccolte,
		"file_letti": _file_letti.duplicate(),
		"oggetti_plugin": _oggetti_plugin.duplicate(),
		"eventi_chiamati": _eventi_chiamati.duplicate(),
		"timer_scattati": timer_scattati,
		"senza_valori": _senza_valori.duplicate(),
		"avvisi": _avvisi.duplicate(),
	}


# ------------------------------------------------------------------------------------------------- S2c2b1: comandi alla fisica
func _azione_fisica(parte: int, p: Dictionary, m: String, modo: int, args: Array):
	if _fisica == null:
		return null
	var tipo := str(p.get("tipo", "")).to_lower()
	match tipo:
		"kicker":
			return _azione_kicker(parte, str(p.get("nome", "")), m, modo, args)
		"hittarget":
			return _azione_bersaglio(parte, str(p.get("nome", "")), m, modo, args)
		"surface", "wall":
			return _azione_superficie(parte, str(p.get("nome", "")), m, modo, args, true)
		"ramp":
			return _azione_superficie(parte, str(p.get("nome", "")), m, modo, args, false)
		"flipper":
			return _azione_flipper(parte, str(p.get("nome", "")), m, modo, args)
		"spinner", "gate":
			return _azione_girello(str(p.get("nome", "")), m, modo)
		"plunger":
			return _azione_molla(str(p.get("nome", "")), m, modo, args)
		"bumper":
			_azione_bumper(str(p.get("nome", "")), m, modo, args)      # la memoria dello script si aggiorna come sempre
	return null


## Bumper: Force, Threshold e HasHitEvent scritte dallo script vanno alla fisica (Bumper::put_*). Lettura e memoria: comportamento di sempre.
const PROP_BUMPER := {"force": 0, "threshold": 1, "hashitevent": 2}
func _azione_bumper(nome: String, m: String, modo: int, args: Array) -> void:
	if modo != 1 or not PROP_BUMPER.has(m) or args.is_empty():
		return
	var quale: int = PROP_BUMPER[m]
	if quale == 2:
		_fisica.imposta_bumper(nome, quale, _vero(args[0]))
	elif args[0] is int or args[0] is float or args[0] is bool or (args[0] is String and (args[0] as String).is_valid_float()):
		_fisica.imposta_bumper(nome, quale, float(args[0]))

## Molla comandata dallo script: PullBack, Fire, Position e proprietà vive, come VUPIICS (parts/plunger.cpp 938-1376).
## Senza molla nella fisica si scende nel comportamento di sempre (null).
func _azione_molla(nome: String, m: String, modo: int, args: Array):
	var mo = null
	for x in _fisica.molle:
		if str(x.parte).to_lower() == nome.to_lower():
			mo = x
	if mo == null:
		return null
	if modo != 1:
		match m:
			"pullback": mo.pull_back(); return [true]
			"fire": mo.fire_script(); return [true]
			"position": return [true, mo.posizione_script()]
	if not mo.PROPRIETA.has(m):
		return null
	if modo != 1:
		return [true, mo.get(mo.PROPRIETA[m])]
	var a = args[0] if args.size() > 0 else 0.0
	_fisica.imposta_molla(mo, m, (1.0 if _vero(a) else 0.0) if m.ends_with("plunger") else float(a))
	return [true]

## Vero se lo script tira o lascia da sé questa molla: allora il tasto del giocatore passa solo da lui (come VUPIICS).
func comanda_molla(nome: String) -> bool:
	var re := RegEx.new()
	return nome != "" and re.compile("(?im)^[^'\\r\\n]*\\b" + nome + "\\s*\\.\\s*(pullback|fire)\\b") == OK and re.search(_testo_script) != null

# Spinner::get_CurrentAngle (VUPIICS src/parts/spinner.cpp 732-741) = RADTOANG(m_spinnerMover.m_angle);
# Gate::get_CurrentAngle (VUPIICS src/parts/gate.cpp 913-922) = RADTOANG(m_gateMover.m_angle):
# l'angolo VIVO in gradi. Senza pezzo nella fisica si scende nel comportamento di sempre (null).
func _azione_girello(nome: String, m: String, modo: int):
	if m == "currentangle" and (modo == 0 or modo == 2):
		var g = _fisica.pezzo(nome)
		if g == null:
			return null
		return [true, _radtoang(g.angle)]
	return null

func _val_bool_pezzo(parte: int, chiave: String):
	var vals: Dictionary = _pezzi.get(parte, {}).get("valori", {})
	if not vals.has(chiave):
		return null
	return _vero(vals[chiave])

func _stato_pezzo(parte: int) -> Dictionary:
	if not _stati_pezzi.has(parte):
		_stati_pezzi[parte] = {
			"collidable": _val_bool_pezzo(parte, "collidable"),
			"isdropped": _val_bool_pezzo(parte, "isdropped"),
			"droppable": _val_bool_pezzo(parte, "candrop"),
			"enabled": _val_bool_pezzo(parte, "enabled"),
		}
	return _stati_pezzi[parte]

func _argomenti_mancanti(nome: String, metodo: String) -> Array:
	_errore("%s.%s: argomenti mancanti" % [nome, metodo])
	return [false]

func _azione_kicker(parte: int, nome: String, m: String, modo: int, args: Array):
	match m:
		"createball":
			if modo != 2 and modo != 0: return null
			return _buca_crea(nome, DEFAULT_BALL_SIZE, 1.0)
		"createsizedball":
			if modo != 2 and modo != 0: return null
			if args.is_empty(): return _argomenti_mancanti(nome, "CreateSizedBall")
			return _buca_crea(nome, float(args[0]), 1.0)
		"createsizedballwithmass":
			if modo != 2 and modo != 0: return null
			if args.size() < 2: return _argomenti_mancanti(nome, "CreateSizedBallWithMass")
			return _buca_crea(nome, float(args[0]), float(args[1]))
		"kick":
			if modo != 2 and modo != 0: return null
			if args.size() < 2: return _argomenti_mancanti(nome, "Kick")
			var inc := float(args[2]) if args.size() > 2 else 0.0
			return _buca_calcia(nome, float(args[0]), float(args[1]), inc, 0.0, 0.0, 0.0)
		"kickxyz":
			if modo != 2 and modo != 0: return null
			if args.size() < 6: return _argomenti_mancanti(nome, "KickXYZ")
			return _buca_calcia(nome, float(args[0]), float(args[1]), float(args[2]), float(args[3]), float(args[4]), float(args[5]))
		"kickz":
			if modo != 2 and modo != 0: return null
			if args.size() < 4: return _argomenti_mancanti(nome, "KickZ")
			return _buca_calcia(nome, float(args[0]), float(args[1]), float(args[2]), 0.0, 0.0, float(args[3]))
		"destroyball":
			if modo != 2 and modo != 0: return null
			return _buca_distruggi(nome)
		"ballcntover":
			if modo != 2 and modo != 0: return null
			return _buca_ball_cnt(nome)
		"lastcapturedball":
			if modo == 0 or modo == 2: return _buca_ultima_presa(nome)
			return null
		"enabled":
			var st := _stato_pezzo(parte)
			if modo == 0 or modo == 2:
				if st["enabled"] == null: return null
				return [true, bool(st["enabled"])]
			if modo == 1:
				var v := _vero(args[0] if args.size() > 0 else false)
				st["enabled"] = v
				if not _fisica.ha_parte(nome):
					_errore("fisica: buca mancante per il pezzo «%s» (Enabled)" % nome)
					return [true]
				_fisica.solido(nome, v)
				return [true]
	return null

func _buca_crea(nome: String, raggio: float, massa: float) -> Array:
	var k = _fisica.buca(nome)
	if k == null:
		_errore("fisica: buca mancante per il pezzo «%s» (CreateBall)" % nome)
		return [true, null]
	var b = k.crea_pallina(raggio, massa)
	if b == null:
		_errore("fisica: pallina non creata nella buca «%s»" % nome)
		return [true, null]
	_sincronizza_palline()
	if not _palline_parte.has(b): return [true, null]
	return [true, {"parte": int(_palline_parte[b])}]

func _buca_calcia(nome: String, angolo: float, velocita: float, inclinazione: float, dx: float, dy: float, dz: float) -> Array:
	var k = _fisica.buca(nome)
	if k == null:
		_errore("fisica: buca mancante per il pezzo «%s» (Kick)" % nome)
		return [true]
	k.kick(angolo, velocita, inclinazione, dx, dy, dz)
	return [true]

func _buca_distruggi(nome: String) -> Array:
	var k = _fisica.buca(nome)
	if k == null:
		_errore("fisica: buca mancante per il pezzo «%s» (DestroyBall)" % nome)
		return [true, 0]
	var n: int = int(k.distruggi_pallina())
	_sincronizza_palline()
	return [true, n]

func _buca_ultima_presa(nome: String) -> Array:
	var k = _fisica.buca(nome)
	if k == null:
		_errore("fisica: buca mancante per il pezzo «%s» (LastCapturedBall)" % nome)
		return [true, null]
	var b = k.ultima_presa
	if b == null:
		_errore("LastCapturedBall: nessuna pallina presa da «%s»" % nome)
		return [false]
	if not _palline_vive().has(b):
		_errore("LastCapturedBall: la pallina presa da «%s» è già stata distrutta" % nome)
		return [false]
	_sincronizza_palline()
	if not _palline_parte.has(b): return [false]
	return [true, {"parte": int(_palline_parte[b])}]

func _buca_ball_cnt(nome: String) -> Array:
	var k = _fisica.buca(nome)
	if k == null:
		_errore("fisica: buca mancante per il pezzo «%s» (BallCntOver)" % nome)
		return [true, 0]
	var cnt := 0
	var ch = k.chiave()
	for b in _palline_vive():
		var dentro := false
		var vo = b.get("vol_objs")
		if vo is Array and (vo as Array).has(ch): dentro = true
		if not dentro and k.palla_presa == b: dentro = true
		if dentro:
			cnt += 1
			_palla_attiva = b
	return [true, cnt]

func _azione_bersaglio(parte: int, nome: String, m: String, modo: int, args: Array):
	if m == "isdropped":
		var bz = _fisica.bersaglio(nome)
		if bz == null:
			_errore("fisica: bersaglio mancante per il pezzo «%s» (IsDropped)" % nome)
			return null
		if modo == 0 or modo == 2: return [true, bool(bz.is_dropped)]
		if modo == 1:
			bz.imposta_giu(_vero(args[0] if args.size() > 0 else false))
			return [true]
		return null
	if m == "collidable":
		var st := _stato_pezzo(parte)
		if modo == 0 or modo == 2:
			if st["collidable"] != null: return [true, bool(st["collidable"])]
			return null
		if modo == 1:
			if not _fisica.ha_parte(nome):
				_errore("fisica: bersaglio «%s» senza forme d'urto (Collidable)" % nome)
				return [true]
			var v := _vero(args[0] if args.size() > 0 else false)
			st["collidable"] = v
			_fisica.solido(nome, v)
			return [true]
		return null
	return null

func _azione_superficie(parte: int, nome: String, m: String, modo: int, args: Array, e_superficie: bool):
	if m == "isdropped" and e_superficie:
		var st := _stato_pezzo(parte)
		if modo == 0 or modo == 2:
			if st["isdropped"] != null: return [true, bool(st["isdropped"])]
			return null
		if modo == 1:
			if not _fisica.ha_parte(nome):
				_errore("fisica: superficie «%s» senza forme d'urto (IsDropped)" % nome)
				return [true]
			if st["droppable"] == null:
				_errore("superficie «%s»: manca il dato CanDrop nella cottura (IsDropped)" % nome)
				return [true]
			if not bool(st["droppable"]):
				_errore("superficie «%s»: IsDropped con CanDrop falso (E_FAIL come surface.cpp)" % nome)
				return [false]
			if st["collidable"] == null:
				_errore("superficie «%s»: manca il dato Collidable nella cottura (IsDropped)" % nome)
				return [true]
			var v := _vero(args[0] if args.size() > 0 else false)
			if st["isdropped"] == null or bool(st["isdropped"]) != v:
				st["isdropped"] = v
				if _ricorda_valori:
					_motore.script_dimentica(parte, "isdropped")
				_fisica.solido(nome, (not v) and bool(st["collidable"]))
			return [true]
		return null
	if m == "collidable":
		var st2 := _stato_pezzo(parte)
		if modo == 0 or modo == 2:
			if st2["collidable"] != null: return [true, bool(st2["collidable"])]
			return null
		if modo == 1:
			if not _fisica.ha_parte(nome):
				_errore("fisica: pezzo «%s» senza forme d'urto (Collidable)" % nome)
				return [true]
			var v2 := _vero(args[0] if args.size() > 0 else false)
			if e_superficie:
				if st2["droppable"] == null or st2["isdropped"] == null:
					_errore("superficie «%s»: manca un dato nella cottura (Collidable)" % nome)
					return [true]
				st2["collidable"] = v2
				var acceso: bool = v2
				if bool(st2["droppable"]) and bool(st2["isdropped"]): acceso = false
				_fisica.solido(nome, acceso)
			else:
				st2["collidable"] = v2
				_fisica.solido(nome, v2)
			return [true]
		return null
	return null

## RADTOANG di VUPIICS (core/def.h 404: `(x) * (float)(180.0/M_PI)`) in virgola singola come VPX: i gradi che
## l'API di script dà leggendo un angolo (es. Flipper.CurrentAngle).
static func _radtoang(rad: float) -> float:
	var c2 := PackedFloat32Array([180.0 / PI])[0]
	var r := PackedFloat32Array([rad])[0]
	return PackedFloat32Array([r * c2])[0]

## P1f: proprietà fisiche della paletta che lo script può scrivere/leggere a partita in corso (VUPIICS
## Flipper::put_/get_, src/parts/flipper.cpp 792-1198): ognuna arriva alla fisica come in VPX.
const PROP_PALETTA := ["strength", "elasticity", "elasticityfalloff", "friction", "scatter", "return", "rampup",
	"mass", "eostorque", "eostorqueangle", "startangle", "endangle", "enabled", "overridephysics",
	"baseradius", "endradius", "length", "x", "y"]

func _azione_flipper(parte: int, nome: String, m: String, modo: int, args: Array):
	# Flipper::get_CurrentAngle (VUPIICS src/parts/flipper.cpp 884-891): se la paletta ha il suo oggetto fisico
	# (m_phitflipper) risponde `RADTOANG(m_flipperMover.m_angleCur)`, cioè l'angolo VIVO in gradi; se non ce l'ha
	# risponde m_d.m_StartAngle (= il valore della cottura: qui si scende nel comportamento di sempre).
	if m == "currentangle" and (modo == 0 or modo == 2):
		var pv = _paletta_di(nome)
		if pv == null:
			return null
		return [true, _radtoang(pv.angle_cur)]
	# P1f: put_/get_ delle proprietà fisiche della paletta: come VPX, la scrittura va alla fisica e la lettura dà il
	# valore che la fisica ha davvero (m_d o HitFlipper). Senza paletta nella fisica si scende nel comportamento di sempre.
	if PROP_PALETTA.has(m) and (modo == 0 or modo == 1 or modo == 2):
		var pp = _paletta_di(nome)
		if pp == null:
			return null
		if modo == 0 or modo == 2:
			return [true, _fisica.leggi_paletta_proprieta(pp, m)]
		var v := 0.0
		var a0 = args[0] if args.size() > 0 else null
		if m == "enabled":
			v = 1.0 if _vero(a0) else 0.0
		elif a0 is bool:
			v = 1.0 if a0 else 0.0
		elif a0 is int or a0 is float:
			v = float(a0)
		elif a0 is String and (a0 as String).is_valid_float():
			v = float(a0)
		_fisica.imposta_paletta(pp, m, v)
		return [true]
	if not (modo == 2 or modo == 0) or (m != "rotatetoend" and m != "rotatetostart"):
		return null
	var pt = _paletta_di(nome)
	if pt == null:
		_errore("fisica: paletta mancante per il pezzo «%s» (%s)" % [nome, m])
		return [true]
	_fisica.premi_paletta(pt, m == "rotatetoend")
	return [true]

func _paletta_di(nome: String):
	if _fisica == null: return null
	var l := nome.to_lower()
	for pt in _fisica.palette:
		if str(pt.parte).to_lower() == l: return pt
	return null


## Nome stabile del tabellone per Table1.Filename (FlexDMD.TableFile): è il nome del pack (o `_nome_tavolo`) unito
## alla cartella del pack, relativo alla cartella di lavoro. Non si cerca nessun file .vpx: il tabellone legge le
## immagini dalla cartella «images» del pack.
func _percorso_tavolo() -> String:
	if _pack == "":
		return ""
	var nome := _nome_tavolo if _nome_tavolo != "" else _pack.get_file()
	return _relativo_a_cwd(_pack.path_join(nome))


## Percorso relativo alla cartella di lavoro (dove gira Godot: FlexDMD lo antepone a "./"): un path assoluto
static func _relativo_a_cwd(p: String) -> String:
	# E5 (19/12/2026): nel gioco esportato la cartella del tavolo è «res://gioco/»: il motore C++ e FlexDMD non
	# sanno aprire «res://»/«user://», quindi si converte PRIMA in percorso di disco (es. /…/x/y) e poi si fa il resto.
	if p.begins_with("res://") or p.begins_with("user://"):
		p = ProjectSettings.globalize_path(p)
	var q := p.simplify_path()
	if not q.begins_with("/"):
		return q
	# E2 (19/12/2026): il percorso va dato relativo alla cartella di lavoro VERA del processo (FlexDMD gli antepone
	# «./»): quando Godot gira con --path su un'altra cartella (prove, gioco esportato) «res://» non è la cartella di
	# lavoro. Se non si può sapere, resta «res://» come prima.
	var base := ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	var cwd := DirAccess.open(".")
	if cwd != null:
		var c := cwd.get_current_dir().simplify_path().trim_suffix("/")
		if c != "":
			base = c
	if base == "/":
		base = ""
	if not q.begins_with(base + "/"):
		var a0 := base.split("/", false)
		var b0 := q.split("/", false)
		var i0 := 0
		while i0 < a0.size() and i0 < b0.size() and a0[i0] == b0[i0]:
			i0 += 1
		var out0: Array = []
		for k in range(i0, a0.size()):
			out0.append("..")
		for k in range(i0, b0.size()):
			out0.append(b0[k])
		return "/".join(out0)
	return q.substr(base.length() + 1)
