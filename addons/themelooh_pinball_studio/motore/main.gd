# SPDX-License-Identifier: GPL-3.0-or-later
## Scena principale: collega tavolo fisico, regole, vista 2D, tabellone, comandi e audio.
## Argomenti (dopo "--"): --prova=SECONDI (partita automatica senza grafica, stampa il collaudo)
##   --gioca (partita automatica con grafica) --foto=FILE --dopo=SECONDI (foto della finestra e chiude)
##   --debug (F6 nuova pallina, F8 multiball, F9 completa missione, F11 nuova partita)
##   --luce=NOME (prova di un effetto di luce ogni 3 s, es. --luce=festa)
##   --menu (apre il menu dopo 1 s, per le foto)  --partita (partita vera senza giocatore automatico) --debug_lancio (dove sta la pallina in corsia sullo schermo)
##   --prova_fionde=N (R14E: N tiri a turno sulla fionda sinistra e destra, foto dei pixel in user://prova_fionde/)
extends Node

const SCRIPT_GUIDA := preload("res://addons/themelooh_pinball_studio/interfaccia/guida_comandi.gd")      # zone dei comandi sul telefono
const DatiAndroid := preload("res://addons/themelooh_pinball_studio/motore/dati_android.gd")
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")

var desc: Dictionary
var tavolo: TavoloFisico
var regole: RegoleBase
var vista: Vista2D
var hud: Hud
var menu: MenuGioco
var scrivi_nome: ScriviNome
var pubblicita: Pubblicita
var _strisce := {}                   # tocco -> [posizione e tempo di partenza] (strisciata = scossa)
var _gravita := Vector3.ZERO         # accelerometro medio (per riconoscere un colpo secco)
var _attesa_scossa := 0.0
var _tocchi := {}                    # dito -> azione tenuta premuta (palette, lancio)
var _moneta_in_corso := false        # tocco in alto sul tabellone: gettone e START in corso
var _prova := -1.0
var _t := 0.0
var conteggio := {}
var partite := 0
## R8C: cartella dei suoni del tavolo importato (accanto al file del tavolo) e conteggio dei suoni partiti, uno per
## pezzo ed evento (serve alle prove della partita automatica: «SUONI_TAVOLO … | bumper1/bumper=12, …»).
var cartella_suoni := ""
var suoni_tavolo := {}
## R8C: quante richieste di suono del tavolo sono andate a buon fine, quanti file non si sono trovati, quante volte la
## richiesta è stata rimandata (già troppe copie dello stesso suono) e quante volte è partito il nostro suono predefinito.
var suoni_file_caricati := 0
var suoni_file_mancanti := 0
var suoni_file_saltati := 0
var suoni_predefiniti := 0
## R8E (05/12): MUSICHE DEL TAVOLO importate da VPX (desc["musiche"]): quale brano è partito per ultimo, quante volte e
## quante volte il file non si è trovato (serve alle prove della partita automatica: «MUSICA_TAVOLO …»).
var musica_tavolo := {}
var musica_tavolo_partiti := 0
var musica_tavolo_mancanti := 0
var musica_tavolo_conta := {}
## R8H (06/12): SEQUENZE DI LUCI del tavolo (i pezzi «lightseq» di VPX): motore in grafica/sequenze_luci.gd. Lo possiede
## il gioco (così gira anche senza finestra, per le prove) e la regia delle luci ne legge lo stato.
var sequenze_luci: SequenzeLuci = null
## R10E (07/12/2026): gli EFFETTI DI LUCE DELLE REGOLE: a ogni momento di gioco riconosciuto (colpo su un pezzo, banco
## completato, jackpot, multiball, pallina extra, salva-pallina, bonus, tiro abilità) partono le sequenze che lo script
## del tavolo fa partire lì (motore/effetti_luci.gd). Senza sequenze nel tavolo non c'è niente da fare.
var effetti_luci: EffettiLuci = null
## R10E: quanto costa un fotogramma alle sequenze di luci (µs misurati con `Time.get_ticks_usec`), per il rapporto.
var _seq_ore_us := 0
var _seq_fotogrammi := 0
var _seq_massimo_us := 0
var _seq_ore_att_us := 0
var _seq_fotogrammi_att := 0

## 0.37 (02/12, PERF-006): su telefoni e Raspberry il gioco si compone su un foglio di 720 punti di larghezza (la misura
## base del progetto) e lo schermo lo ingrandisce: le immagini del tavolo restano le stesse, cambia solo quanti punti
## o --risoluzione=… per le prove.
func _risoluzione() -> void:
	var ris := str(Parametri.valore("grafica", "risoluzione_2d", "auto"))
	if Parametri.arg("risoluzione") != "":
		ris = Parametri.arg("risoluzione")
	var bassa := ris == "720" or (ris == "auto" and (OS.has_feature("mobile") or OS.has_feature("arm64") or OS.has_feature("arm32")))
	if bassa:
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT

## 0.37 (02/12, MEM-001): con --misura scrive la memoria a ogni fase del caricamento (dove si accumula).
## R14A (MEM-003, 07/12/2026): anche il MASSIMO dall'avvio, che è il numero che conta per il Raspberry (il picco).
func _mem(fase: String) -> void:
	if Parametri.argomenti.has("misura") or Parametri.argomenti.has("memoria"):
		print("MEMORIA %-22s statica %.0f MB (massimo dall'avvio %.0f MB) | video %.0f MB | texture %.0f MB" % [fase, OS.get_static_memory_usage() / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# cursore_nascosto: il cursore del mouse non si vede durante la partita (vedi cursore.gd)
	var cursore = preload("res://addons/themelooh_pinball_studio/motore/cursore.gd").new()
	add_child(cursore)
	Barra.passo("avvio")
	_mem("avvio")
	# menu3: NUOVA PARTITA dal menu riapre il tavolo da capo (in VUPIICS: chiudi e riapri), poi gettone e START da soli
	if Engine.has_meta("tps_ricomincia"):
		Engine.remove_meta("tps_ricomincia")
		get_tree().create_timer(3.0).timeout.connect(_moneta_e_start)
	# E13 (20/12/2026): partite ripetibili con --seme=N (stessa successione di numeri casuali di Godot per giocatore
	# automatico e carica della molla delle prove); senza l'argomento resta tutto come prima.
	if Parametri.arg("seme") != "":
		seed(int(Parametri.arg("seme")))
	_risoluzione()
	# tavolo: --tavolo=NOME dalla riga di comando, altrimenti [sistema] tavolo nel file dei parametri
	var nome_tavolo: String = Parametri.arg("tavolo") if Parametri.arg("tavolo") != "" else str(Parametri.valore("sistema", "tavolo", "base"))
	var script_regole := "res://addons/themelooh_pinball_studio/tavoli/%s/regole_%s.gd" % [nome_tavolo, nome_tavolo]
	# v0.20 (Pinball Editor 2D, ESPORTA): un gioco esportato porta il suo tavolo dentro (res://gioco/…)
	# R14A (MEM-003, 07/12/2026): dentro un gioco esportato il tavolo è BINARIO (si legge senza il picco di memoria del
	# testo); il testo si cerca ancora, così i pacchetti esportati prima continuano a funzionare.
	var tavolo_file := Parametri.arg("tavolo_file")
	if tavolo_file == "":
		tavolo_file = FileTavolo.file_del_gioco("res://gioco")
	# Android: i dati del tavolo arrivano in un archivio ZIP dentro l'APK e si scompattano in user:// al primo avvio
	var da_archivio := false
	if tavolo_file == "" and FileAccess.file_exists("res://gioco/" + DatiAndroid.ARCHIVIO):
		# Nel browser user:// è IndexedDB (lento e doppio): i dati si scompattano in memoria (/tmp/gioco).
		var dove := "/tmp/gioco" if OS.has_feature("web") else ProjectSettings.globalize_path("user://gioco")
		var quanti := DatiAndroid.scompatta("res://gioco/" + DatiAndroid.ARCHIVIO, dove)
		print("DATI_ANDROID scompattati %d file in %s" % [quanti, dove])
		tavolo_file = FileTavolo.file_del_gioco(dove)
		da_archivio = tavolo_file != ""
	if tavolo_file != "":
		# Pinball Editor 2D: tavolo da un file salvato dall'editor (GIOCA, prove, esportazione)
		# E2 (19/12/2026): i percorsi della cottura e del pack scritti relativi nel tavolo si risolvono rispetto alla
		# cartella del file .tavolo (in un gioco esportato: res://gioco/); quelli assoluti restano come sono.
		PercorsiVPX.cartella_tavolo = tavolo_file.get_base_dir()
		desc = FileTavolo.leggi(tavolo_file)
		Barra.passo("tavolo letto")
		# R14A: quale file e in quale formato è stato letto (serve alle prove e al rapporto: binario o testo)
		var _tf := FileAccess.open(tavolo_file, FileAccess.READ)
		# R14B: quante immagini arrivano ancora in TESTO base64 (0 = il file è nel formato nuovo, dati in byte)
		var _b64 := PittorePezzi.immagini_in_base64(desc)
		print("TAVOLO_FILE %s formato=%s peso=%.1f MB immagini_base64=%d" % [tavolo_file, "binario" if FileTavolo.e_binario(tavolo_file) else "testo",
			float(_tf.get_length() if _tf != null else 0) / 1048576.0, _b64])
		if _tf != null:
			_tf.close()
		# R14B: col file binario nuovo non c'è niente da convertire (le immagini sono già byte); resta per il tavolo in
		# testo e per i giochi esportati prima, dove le immagini viaggiano in base64
		PittorePezzi.compatta_immagini(desc)
		Barra.passo("immagini")
		# R8C (05/12): i suoni del tavolo importato stanno in «suoni/» accanto al file del tavolo (mai dentro il .tavolo)
		cartella_suoni = tavolo_file.get_base_dir().path_join(SuoniPezzi.CARTELLA)
		SuoniRegole.cartella = cartella_suoni            # R13F: le voci delle regole stanno nella stessa cartella
		SuoniRegole.azzera()
		_verifica_audio_tavolo()
		_mem("tavolo letto")
		if desc.is_empty():
			push_error("FILE TAVOLO NON LEGGIBILE: " + tavolo_file)
			get_tree().quit(1)
			Barra.fine()
			return
		if tavolo_file.begins_with("res://gioco/") or da_archivio:
			desc["cartella_musica"] = tavolo_file.get_base_dir().path_join("musica")
			DisplayServer.window_set_title(str(desc.get("titolo", desc.get("nome", "Pinball"))).capitalize())
		nome_tavolo = str(desc.get("nome", "tavolo"))
		script_regole = str(desc.get("regole", FileTavolo.REGOLE_BASE))
		if not ResourceLoader.exists(script_regole):
			script_regole = FileTavolo.REGOLE_BASE
		if not ResourceLoader.exists(str(desc.get("luci", ""))):
			desc["luci"] = FileTavolo.LUCI_BASE
	else:
		PercorsiVPX.cartella_tavolo = ""
		desc = load("res://addons/themelooh_pinball_studio/tavoli/%s/layout_%s.gd" % [nome_tavolo, nome_tavolo]).descrizione()
		# 0.36: un tavolo di serie senza regole proprie (es. «base») usa le regole di base
		if not ResourceLoader.exists(script_regole):
			script_regole = FileTavolo.REGOLE_BASE
	# v0.13: lingua del tabellone scelta nell'editor (i tavoli finiti restano in italiano)
	Testi.lingua = str(desc.get("lingua", "it"))
	tavolo = TavoloVPX.new(desc) if TavoloVPX.scelto(desc) else TavoloFisico.new(desc)   # 0.36: motore riscritto se scelto (TavoloVPX)
	Barra.passo("motore creato")
	if tavolo_file != "":
		tavolo.cartella_tavolo = tavolo_file.get_base_dir()
	tavolo.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(tavolo)
	Barra.passo("motore pronto")
	_mem("motore pronto")
	print("MOTORE DELLA PALLINA: ", tavolo.descrizione_motore())
	regole = load(script_regole).new()
	regole.titolo = str(desc.get("titolo", nome_tavolo.to_upper()))
	regole.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(regole)
	regole.collega(tavolo)
	_collega_classifica_script()
	Barra.passo("regole")
	regole.effetto.connect(_suono)
	tavolo.evento.connect(_suono_tavolo)
	tavolo.evento.connect(func(tipo, id, _p): conteggio[tipo + ":" + id] = int(conteggio.get(tipo + ":" + id, 0)) + 1)
	var headless := DisplayServer.get_name() == "headless"
	# R8H: sequenze di luci del tavolo (lightseq di VPX): il motore c'è solo se il tavolo ne ha
	if desc.get("sequenze_luci") is Array and not (desc["sequenze_luci"] as Array).is_empty():
		sequenze_luci = SequenzeLuci.new()
		var n_seq := sequenze_luci.prepara(desc["sequenze_luci"])
		print("SEQUENZE_LUCI sequenze=%d luci=%d" % [n_seq, sequenze_luci.luci_totali()])
		if tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso():
			# con lo script vero le sequenze le comanda solo lui (come in VUPIICS): i comandi già dati e poi il segnale
			sequenze_luci.da_script = true
			var st = tavolo.script_tavolo()
			for c in st.comandi_sequenze():
				sequenze_luci.comanda(str(c[0]), str(c[1]), c[2])
			st.sequenza_comandata.connect(sequenze_luci.comanda)
		else:
			# R10E: gli effetti agganciati agli eventi delle regole (partono dai segnali del tavolo e delle regole)
			effetti_luci = EffettiLuci.new()
			effetti_luci.name = "effetti_luci"
			add_child(effetti_luci)
			var n_ev := effetti_luci.prepara(desc, sequenze_luci)
			effetti_luci.collega(tavolo, regole)
			print("LUCI_SEQ effetti=%d eventi=%d" % [effetti_luci.chiamate_agganciate, n_ev])
	if Parametri.argomenti.has("prova"):
		_prova = float(Parametri.arg("prova"))
		tavolo.autoplay = true
		regole.salva_record = false
		regole.nuova_partita()
	if not headless and Parametri.argomenti.has("finestra"):
		_finestra_nello_schermo()
	if not headless and not Parametri.senza("vista"):
		vista = Vista2D.new()
		add_child(vista)
		vista.prepara(desc, tavolo, regole)
		Barra.passo("grafica pronta")
		if vista.regia != null:
			vista.regia.sequenze_luci = sequenze_luci      # R8H: la regia accende le luci che le sequenze comandano
		_mem("grafica pronta")
		if not Parametri.senza("hud"):
			hud = Hud.new()
			add_child(hud)
			hud.prepara(regole)
			hud.collega_vista(vista)      # Q1: l'HUD sa se il tavolo si disegna con Play2D (striscia via, DMD nel riquadro)
		menu = MenuGioco.new()
		add_child(menu)
		menu.prepara(vista, regole)
		menu.ricomincia.connect(_ricomincia)
		cursore.menu = menu
		scrivi_nome = ScriviNome.new()
		scrivi_nome.regole = regole
		scrivi_nome.stile = {"col_a": menu.col_a, "col_b": menu.col_b, "col_testo": menu.col_testo, "font": menu.font, "font_titolo": menu.font_titolo}
		add_child(scrivi_nome)
		regole.nome_da_scrivere.connect(scrivi_nome.apri)
		scrivi_nome.chiusa.connect(regole.prossimo_nome)
		Barra.passo("menu")
		if Parametri.argomenti.has("menu"):
			# --menu apre il menu; --menu=tour_1 apre direttamente quella pagina (foto e prove sul telefono)
			var p_menu: String = Parametri.arg("menu")
			get_tree().create_timer(1.0).timeout.connect(func(): menu.apri("principale" if p_menu == "1" else p_menu))
		if Pubblicita.disponibile():
			_prepara_pubblicita()
		Engine.max_fps = int(Parametri.valore("grafica", "fps_massimi", 60))
		# M1 (02/01/2027): FPS scelti dal menu (60/55/50); sul PC non si scende più da soli.
		# La discesa automatica (fps_fissi.gd) resta solo sul telefono, oppure col --fps_automatici.
		# Prova: tests/test_fps_menu.gd. Nel browser no: il ritmo lo dà il browser, e i primi secondi lenti bloccavano il gioco a 30.
		# Browser: dopo un fotogramma lento Godot rifà fino a 8 passi di fisica in uno solo; lì costano più del ritardo e il calo
		# si allunga da solo. Al massimo 2: per un attimo il gioco rallenta, ma non va a scatti.
		if Parametri.nel_browser():
			Engine.max_physics_steps_per_frame = 2
		if Engine.max_fps > 0 and not OS.has_feature("web") and (OS.has_feature("mobile") or Parametri.argomenti.has("fps_automatici")):
			add_child(preload("res://addons/themelooh_pinball_studio/motore/fps_fissi.gd").new(Engine.max_fps))
		if bool(Parametri.valore("sistema", "schermo_intero", false)) and not Parametri.argomenti.has("finestra"):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# musica: brano principale in gioco, versione d'attesa fuori partita, più veloce nel multiball.
	# R8E (05/12): se il tavolo porta le SUE musiche (importate dallo script di VPX, desc["musiche"]) allora durante la
	# partita suona il brano «partita» (in ciclo; se sono più di uno, a caso) e a fine partita/attesa il brano «fine»:
	# sostituiscono la nostra musica SOLO per questo tavolo. Il volume del menu resta quello del canale «Musica» (bus).
	var ha_musiche_tavolo := not MusichePezzi.brani(desc).is_empty()
	if ha_musiche_tavolo:
		if not _cambia_musica_tavolo("fine", "attract"):
			pass
		regole.stato_cambiato.connect(func(st):
			if st == RegoleBase.GIOCO:
				if not _cambia_musica_tavolo("partita", "multiball" if regole.multiball else "main"):
					pass
			elif st == RegoleBase.GAME_OVER or st == RegoleBase.ATTESA:
				if not _cambia_musica_tavolo("fine", "attract"):
					pass)
		# R10I: le musiche delle BATTAGLIE (momento «modalita» dello script): brano della battaglia all'avvio, ritorno al
		# brano della partita alla vittoria e a fine pallina. Se il tavolo non ne ha, non si aggancia niente.
		if not (MusichePezzi.modalita(desc).get("scelte", []) as Array).is_empty():
			regole.effetto.connect(_su_effetto_musiche_tavolo)
			print(MusichePezzi.riassunto_battaglie(desc))
			for r in MusichePezzi.dichiarazioni_battaglie(desc):
				print(r)
		for r in (MusichePezzi.modalita(desc).get("non_agganciate", []) as Array):
			print(r)
	elif not headless and not _suoni_dallo_script():      # con lo script vero la musica la suona solo lui
		Audio.musica(_musica("attract"))
		regole.stato_cambiato.connect(func(st):
			if st == RegoleBase.GIOCO:
				Audio.musica(_musica("multiball" if regole.multiball else "main"))
			elif st == RegoleBase.GAME_OVER or st == RegoleBase.ATTESA:
				Audio.musica(_musica("attract")))
		regole.effetto.connect(func(nome, _p):
			if nome == "multiball" or nome == "eruzione":
				Audio.musica(_musica("multiball"))
			elif nome == "fine_multiball" or nome == "fine_eruzione":
				Audio.musica(_musica("main"))
			elif nome == "missione_inizio" and _musica_missione() != "":
				Audio.musica(_musica_missione())
			elif nome in ["missione_completa", "missione_fallita"] and desc.get("musica") is Dictionary:
				Audio.musica(_musica("multiball" if regole.multiball else "main")))
	if Parametri.argomenti.has("partita"):
		# partita vera senza giocatore automatico (prove della telecamera del lancio)
		regole.salva_record = false
		regole.nuova_partita()
	# R8H: con --attesa il gioco RESTA in attesa (nessuna partita): serve alle prove delle sequenze di luci del modo attesa
	var resta_in_attesa := Parametri.argomenti.has("attesa")
	if Parametri.argomenti.has("gioca") and not resta_in_attesa:
		tavolo.autoplay = true
		regole.salva_record = false
		regole.nuova_partita()
	# R8C (05/12): con --esci_dopo e basta (partita automatica cronometrata per contare gli eventi e i suoni del tavolo)
	# la partita deve partire da sola: prima, senza --gioca, il gioco restava in attesa e non stampava nessun conteggio.
	elif Parametri.arg("esci_dopo") != "" and not Parametri.argomenti.has("prova") and not resta_in_attesa:
		tavolo.autoplay = true
		regole.salva_record = false
		regole.nuova_partita()
	if Parametri.argomenti.has("stampa_messaggi"):
		# prova (sviluppo, 28/11): ogni messaggio del tabellone sul terminale, con il tempo di gioco e i punti
		regole.messaggio.connect(func(a, b, _d): print("MSG t=%.0f punti=%d pallina=%d | %s | %s" % [regole.t, regole.punti, regole.pallina, a, b]))
	var conta_eventi := {}
	if Parametri.arg("esci_dopo") != "":
		tavolo.evento.connect(func(ti, id, _p): conta_eventi[ti + ":" + id.get_slice("#", 0)] = int(conta_eventi.get(ti + ":" + id.get_slice("#", 0), 0)) + 1)
		if Parametri.argomenti.has("gioca"):
			# prova lunga: a fine partita ne riparte un'altra. F2 (20/12/2026): prima il Timer a 3 s in polling poteva
			# scattare nello STESSO fotogramma del GAME OVER e azzerare punti/pallina prima che il messaggio GAME OVER
			# (6 s, RegoleBase._fine_partita) fosse mostrato: la prova a tempo leggeva la partita nuova (0 punti,
			# pallina 1) invece di quella appena finita. Ora si aspetta la durata del messaggio GAME OVER.
			var t_rip := Timer.new()
			t_rip.one_shot = true
			t_rip.wait_time = 6.0
			add_child(t_rip)
			t_rip.timeout.connect(func():
				if regole.stato == RegoleBase.GAME_OVER and float(Parametri.arg("esci_dopo")) - regole.t > 20.0:
					# F2: non si fa ripartire una partita nuova se alla chiusura mancano meno di 20 s (non si
					# farebbe in tempo a giocarla: la prova a tempo riporterebbe punti 0 e pallina 1 di una
					# partita appena cominciata invece dell'ultima giocata).
					regole.nuova_partita())
			regole.stato_cambiato.connect(func(s):
				if s == RegoleBase.GAME_OVER:
					t_rip.start())

		# prova (sviluppo): chiude il gioco dopo N secondi e stampa il riassunto della partita
		get_tree().create_timer(float(Parametri.arg("esci_dopo")), true, true).timeout.connect(func():
			var mm = regole.get("missioni")
			print("FINE_PROVA punti=%d pallina=%d stato=%d incastri=%d missioni_fatte=%s" % [regole.punti, regole.pallina, regole.stato,
				tavolo.incastri, str(mm.completate) if mm else "-"])
			var ch: Array = conta_eventi.keys()
			ch.sort_custom(func(x, y): return conta_eventi[x] > conta_eventi[y])
			var zone := {}
			for r in tavolo.registro_incastri:
				var k := "%s@%d,%d" % [r[0], int(Vector2(r[1]).x / 20.0) * 20, int(Vector2(r[1]).y / 20.0) * 20]
				zone[k] = int(zone.get(k, 0)) + 1
			print("INCASTRI ", zone)
			print("EVENTI ", ", ".join(ch.map(func(k): return "%s=%d" % [k, conta_eventi[k]])))
			# R8C: quanti suoni del TAVOLO sono partiti per evento (i suoni dei pezzi agganciati dallo script di VPX)
			var sk: Array = suoni_tavolo.keys()
			sk.sort_custom(func(x, y): return suoni_tavolo[x] > suoni_tavolo[y])
			var totale := 0
			for k in sk:
				totale += int(suoni_tavolo[k])
			print("SUONI_TAVOLO partiti=%d file_caricati=%d file_mancanti=%d rimandati=%d nostri_predefiniti=%d pezzi=%d | %s" % [totale,
				int(suoni_file_caricati), int(suoni_file_mancanti), int(suoni_file_saltati), int(suoni_predefiniti), suoni_tavolo.size(),
				", ".join(sk.map(func(k): return "%s=%d" % [k, suoni_tavolo[k]]))])
			# R13F: quante VOCI delle regole sono partite (i suoni delle Sub: blocco, multiball, jackpot, missioni)
			var riga_voci := SuoniRegole.riassunto(desc)
			if riga_voci != "":
				print(riga_voci)
			# R8E: quale musica del tavolo è partita e per quale momento (accanto a SUONI_TAVOLO)
			var mk: Array = musica_tavolo_conta.keys()
			mk.sort_custom(func(x, y): return musica_tavolo_conta[x] > musica_tavolo_conta[y])
			print("MUSICA_TAVOLO partiti=%d file_mancanti=%d brani=%d | %s" % [int(musica_tavolo_partiti), int(musica_tavolo_mancanti),
				MusichePezzi.brani(desc).size(), ", ".join(mk.map(func(k): return "%s=%d" % [k, musica_tavolo_conta[k]]))])
			_report_sequenze()      # R8H: «LUCI_SEQ momento=… nome=… passi=…»
			# R9: i punti letti dallo script del tavolo contro quelli dati davvero (uguali/diversi)
			if Parametri.argomenti.has("punti_tavolo"):
				if regole.has_method("riassunto_punti_tavolo"):
					print(regole.riassunto_punti_tavolo())
				else:
					print("PUNTI_TAVOLO uguali=0 diversi=0 (questo tavolo non applica punti del tavolo)")
			get_tree().quit())
	if Parametri.argomenti.has("luce") and vista and vista.regia:
		# prova delle luci (sviluppo): --luce=NOME fa partire quell'effetto ogni 3 secondi
		var t_luce := Timer.new()
		t_luce.wait_time = 3.0
		t_luce.autostart = true
		t_luce.timeout.connect(func(): vista.regia.evento(Parametri.arg("luce"), Vector2.ZERO))
		add_child(t_luce)
	if Parametri.argomenti.has("memoria"):
		# diagnosi: memoria e oggetti ogni 5 secondi (per trovare perdite di memoria)
		var t_mem := Timer.new()
		t_mem.wait_time = 5.0
		t_mem.autostart = true
		t_mem.timeout.connect(func(): print("MEMORIA t=%d statica %.1f MB | oggetti %d | risorse %d | nodi %d | orfani %d | video %.1f MB" % [
			Time.get_ticks_msec() / 1000, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]))
		add_child(t_mem)
	if Parametri.argomenti.has("debug") or (Parametri.debug_attivo() and not Parametri.argomenti.has("foto")):
		_pannello_debug()
	# R10E (prova con --effetto_luci=EVENTO, es. `pezzo:target13|bersaglio`): fa partire SUBITO quell'effetto di luce
	# delle regole, così la foto in finestra lo prende a metà animazione.
	if Parametri.arg("effetto_luci") != "" and effetti_luci != null:
		var t_ef := Timer.new()
		t_ef.wait_time = 1.0
		t_ef.timeout.connect(func():
			var ev := Parametri.arg("effetto_luci")
			print("LUCI_SEQ effetto prova evento=%s partite=%d" % [ev, effetti_luci.evento(ev)]))
		add_child(t_ef)
		t_ef.start()
	if Parametri.argomenti.has("foto"):
		_foto.call_deferred()
	# R14E (11/12/2026): PROVA DELLE FIONDE DENTRO IL GIOCO, con le foto dei pixel (motore/prova_fionde_gioco.gd):
	# --prova_fionde=N mette una pallina davanti alla fionda sinistra e poi alla destra, a turno, ogni 3 s, e salva in
	# user://prova_fionde/ il ritaglio della fionda colpita dei fotogrammi 0..8 dopo il colpo, più uno a riposo.
	# Si accende solo da riga di comando (o da user://argomenti.txt nel gioco esportato): senza l'argomento non esiste e
	# il gioco normale non paga niente per fotogramma.
	if Parametri.argomenti.has("prova_fionde") and not headless and vista != null:
		var prova_f: ProvaFiondeGioco = ProvaFiondeGioco.new()
		prova_f.name = "prova_fionde"          # nome fisso: le prove controllano che senza argomento NON ci sia
		add_child(prova_f)
		prova_f.avvia(self, int(Parametri.arg("prova_fionde")))
	# G8 (19/12/2026): PROVA --foto_tavolo=<json> (tradotta da VUPIICS Play2D.cpp FotoTavolo): foto della finestra del
	# tavolo, niente pallina, stati di luce fissi. Si accende SOLO con l'argomento, in finestra e col disegno Play2D;
	# senza, il gioco normale non cambia.
	if Parametri.arg("foto_tavolo") != "" and not headless and vista != null:
		var foto_t: Node = load("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_foto_tavolo.gd").new()
		foto_t.name = "foto_tavolo"            # nome fisso: le prove controllano che senza argomento NON ci sia
		add_child(foto_t)
		# G8: nella foto solo cio' che c'e' anche nella foto di VUPIICS: i pulsanti rotondi del menu (telecamera, ☰)
		# non ci sono nel gioco 2D di VUPIICS e restano fuori dalla prova. Solo qui: il gioco normale non cambia.
		if menu != null:
			menu.visible = false
		foto_t.avvia(vista, Parametri.arg("foto_tavolo"))
	# R14F (12/12/2026): PARTITA GUIDATA DENTRO IL GIOCO (`--partita_guidata`, oppure `--partita_guidata=eventi|pallina`):
	# lo STESSO strumento delle prove (addons/themelooh_pinball_studio/motore/partita_guidata.gd, riusato: una copia sola) gioca
	# una partita mirata su questo tavolo e stampa nel log il copione e il riepilogo. È così che si prova sul telefono, dove
	# una riga di comando non c'è (si scrive l'argomento in user://argomenti.txt). Si accende SOLO con l'argomento: senza,
	# questo pezzo di codice non fa niente e il gioco resta identico a prima.
	if Parametri.argomenti.has("partita_guidata"):
		var pg: Node = load("res://addons/themelooh_pinball_studio/motore/partita_guidata.gd").new()
		pg.name = "partita_guidata"
		add_child(pg)
	if Parametri.argomenti.has("bench"):
		_bench.call_deferred(float(Parametri.arg("bench")))
	if Parametri.argomenti.has("prova_iniziali"):
		# foto di controllo (v0.23): fine partita con un punteggio da classifica, iniziali da scrivere
		regole.salva_record = false
		if regole.classifica:
			regole.classifica.salva = false
		get_tree().create_timer(1.0).timeout.connect(func():
			regole.punti = 123450
			regole._fine_partita()
			if regole.scrittura == null:
				regole.chiedi_nome(regole.punti)
			if regole.scrittura != null:
				regole.scrittura.nome = "TPS")
	if Parametri.argomenti.has("registra") and not headless:
		_registra.call_deferred(Parametri.arg("registra"), float(Parametri.arg("durata")) if Parametri.arg("durata") != "" else 30.0)
	if Parametri.argomenti.has("velocita"):
		# v0.23: misura della velocità in 2 fasi con rapporto (pulsante «Misura la velocità» dell'editor)
		var mv := MisuraVelocita.new()
		add_child(mv)
		mv.avvia(self, float(Parametri.arg("velocita")), Parametri.arg("rapporto"))
	if Parametri.argomenti.has("multiball"):
		_prova_multiball.call_deferred(float(Parametri.arg("multiball")))
	if Parametri.argomenti.has("misura"):
		_misura.call_deferred(float(Parametri.arg("misura")))
	Barra.fine()

## La classifica dei tavoli con lo script vero: i punti di fine partita arrivano da lui, il nome lo chiede TPS.
func _collega_classifica_script() -> void:
	if regole.classifica == null or not (tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso()):
		return
	var st = tavolo.script_tavolo()
	st.partita_finita.connect(func(p): regole.chiedi_nome(p))
	regole.classifica.importa_predefinite(st.record_dello_script())
	st.scrivi_record(regole.classifica.primi(4))
	regole.nome_registrato.connect(func(nome, posto):
		st.scrivi_record(regole.classifica.primi(4))
		st.nome_scritto(nome, posto))

## Prova sul telefono (21/11, solo APK di sviluppo con user://argomenti.txt): dopo `attesa` s dall'inizio della
## partita parte il multiball pieno; ogni secondo scrive FPS, palline e stato della corsia di lancio (adb logcat).
func _prova_multiball(attesa: float) -> void:
	while regole.stato != RegoleBase.GIOCO or tavolo.pallina_in_corsia != null:
		await get_tree().create_timer(0.5).timeout
	while true:
		await get_tree().create_timer(attesa).timeout
		if regole.stato != RegoleBase.GIOCO or tavolo.pallina_in_corsia != null:
			await get_tree().create_timer(0.5).timeout
			continue
		regole.avvia_multiball_pieno()
		print("PROVA_MB avviato")
		var i := 0
		while regole.multiball and regole.stato == RegoleBase.GIOCO:
			var f0 := Engine.get_frames_drawn()
			await get_tree().create_timer(1.0).timeout
			print("PROVA_MB s=%d fps=%d palline=%d corsia=%s molla=%s sx=%s dx=%s" % [i, Engine.get_frames_drawn() - f0,
				tavolo.palline.size(), tavolo.pallina_in_corsia != null, tavolo.aspetta_molla(),
				Input.is_action_pressed("paletta_sx"), Input.is_action_pressed("paletta_dx")])
			i += 1

## Misura in partita vera (22/11, prova di 60 FPS stabili sul Pixel): limiti normali (60 FPS, vsync), partita
## automatica; ogni 10 s scrive nel registro (adb logcat) FPS, tempo medio e 1% peggiore dei fotogrammi, fotogrammi
## oltre 16,7 / 20 / 33 ms, tempo di fisica e di disegno, memoria, disegni, palline. Ogni 60 s un multiball pieno
## (5 palline, luci della festa) per mettere sotto sforzo il tavolo. Alla fine un riepilogo e il gioco si chiude.
func _misura(durata: float) -> void:
	# 0.37 (02/12, PERF-006): --senza_limite = niente sincronia con lo schermo né tetto di FPS: si vede quanto margine
	# c'è sopra i 60 (il Raspberry Pi è più lento del telefono). Tempi del disegno misurati da Godot (CPU e GPU).
	if Parametri.argomenti.has("senza_limite"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	_mem("inizio misura")
	Vista2D.cronometro = true
	Vista2D.tempi.clear()
	await get_tree().create_timer(3.0).timeout
	var t0 := Time.get_ticks_usec()
	var prec := t0
	var blocco: Array[float] = []
	var tutti: Array[float] = []
	var ultimo_mb := 0.0
	var ultimo_log := 0.0
	var fis := 0.0
	var dis := 0.0
	var r_cpu := 0.0
	var r_gpu := 0.0
	var n := 0
	while (Time.get_ticks_usec() - t0) / 1e6 < durata:
		await get_tree().process_frame
		var ora := Time.get_ticks_usec()
		var ms := (ora - prec) / 1000.0
		prec = ora
		blocco.append(ms)
		tutti.append(ms)
		fis += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		dis += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		r_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		r_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		n += 1
		var sec := (ora - t0) / 1e6
		if sec - ultimo_mb > 60.0 and regole.stato == RegoleBase.GIOCO and not regole.multiball:
			ultimo_mb = sec
			regole.avvia_multiball_pieno()
			if vista and vista.regia:
				vista.regia.evento("festa", Vector2.ZERO)
		if sec - ultimo_log >= 10.0:
			ultimo_log = sec
			print("MISURA " + _riassunto_tempi(blocco) + " | fisica %.2f ms | processo+attesa %.2f ms | disegno cpu %.2f ms | gpu %.2f ms | palline %d | memoria %.0f MB | video %.0f MB | disegni %d | t=%d s" % [
				fis / maxf(n, 1), dis / maxf(n, 1), r_cpu / maxf(n, 1), r_gpu / maxf(n, 1), tavolo.palline.size(), OS.get_static_memory_usage() / 1048576.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), int(sec)])
			var cr: Array = []
			for k in Vista2D.tempi:
				cr.append("%s %.2f" % [k, float(Vista2D.tempi[k]) / maxf(n, 1)])
			print("TEMPI ms per fotogramma: " + " | ".join(PackedStringArray(cr)))
			Vista2D.tempi.clear()
			blocco.clear()
			fis = 0.0
			dis = 0.0
			r_cpu = 0.0
			r_gpu = 0.0
			n = 0
	print("MISURA_FINE " + _riassunto_tempi(tutti) + " | durata %d s" % int(durata))
	get_tree().quit()

func _riassunto_tempi(t: Array[float]) -> String:
	if t.is_empty():
		return "-"
	var o := t.duplicate()
	o.sort()
	var somma := 0.0
	var c16 := 0
	var c20 := 0
	var c33 := 0
	for x in o:
		somma += x
		c16 += 1 if x > 17.5 else 0
		c20 += 1 if x > 20.0 else 0
		c33 += 1 if x > 33.4 else 0
	return "fps %.1f | medio %.2f ms | 1%% peggiore %.1f ms | max %.1f ms | oltre 16,7 ms %d | oltre 20 ms %d | oltre 33 ms %d | fotogrammi %d" % [
		1000.0 * o.size() / somma, somma / o.size(), o[int(o.size() * 0.99)], o[-1], c16, c20, c33, o.size()]

## Misura dei fotogrammi (con la grafica): FPS medi, 1% peggiore, fotogrammi oltre 20 ms.
func _bench(durata: float) -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(2.0).timeout
	var tempi: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var prec := t0
	var multi := false
	while (Time.get_ticks_usec() - t0) / 1e6 < durata:
		await get_tree().process_frame
		var ora := Time.get_ticks_usec()
		tempi.append((ora - prec) / 1000.0)
		prec = ora
		if not multi and (ora - t0) / 1e6 > durata * 0.5:
			multi = true
			regole.avvia_multiball(2)
	tempi.sort()
	var somma := 0.0
	for x in tempi:
		somma += x
	var peggiori := tempi.slice(int(tempi.size() * 0.99))
	var p1 := 0.0
	for x in peggiori:
		p1 += x
	p1 /= maxf(1.0, peggiori.size())
	var oltre := 0
	for x in tempi:
		if x > 20.0:
			oltre += 1
	print("BENCH %d fotogrammi: FPS medi %.0f | 1%% peggiore %.0f FPS | oltre 20 ms: %d | disegni %d | memoria %.0f MB" % [tempi.size(), 1000.0 * tempi.size() / somma, 1000.0 / p1, oltre, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), OS.get_static_memory_usage() / 1048576.0])
	get_tree().quit()

func _foto() -> void:
	await get_tree().create_timer(float(Parametri.arg("dopo")) if Parametri.arg("dopo") != "" else 1.5).timeout
	# R10E: cosa stanno facendo le sequenze di luci ADESSO (così la foto dice da sé cosa si vede)
	if sequenze_luci != null:
		print("LUCI_SEQ foto sequenze_in_corso=%d" % sequenze_luci.in_corso())
		for v in sequenze_luci.rapporto_effetti():
			print(sequenze_luci.riga_effetto(v))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Parametri.arg("foto"))
	print("FOTO ", Parametri.arg("foto"))
	get_tree().quit()

## R8H: le sequenze di luci del tavolo girano qui (attesa in ciclo, tilt, effetti), sempre, anche senza finestra:
## le luci che comandano le accende la regia (grafica/regia_luci_2d.gd).
func _process(delta: float) -> void:
	if sequenze_luci == null:
		return
	var fuori := regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER
	var t0 := Time.get_ticks_usec()
	sequenze_luci.passo(delta * 1000.0, fuori, tavolo.tilt)
	if sequenze_luci.da_script:
		for nome in sequenze_luci.prendi_finiti():
			tavolo.script_tavolo().chiama_evento(str(nome), "PlayDone")
	var costo := Time.get_ticks_usec() - t0
	_seq_ore_us += costo
	_seq_fotogrammi += 1
	_seq_massimo_us = maxi(_seq_massimo_us, costo)
	if sequenze_luci.in_corso() > 0:
		_seq_ore_att_us += costo
		_seq_fotogrammi_att += 1

## R8H: righe di prova delle sequenze di luci (momento, nome, passi fatti).
func _report_sequenze() -> void:
	if sequenze_luci == null:
		return
	for v in sequenze_luci.rapporto():
		print(sequenze_luci.riga_rapporto(v))
	# R10E: gli effetti delle regole andati in scena, e quelli agganciati che non sono mai partiti (dichiarati)
	for v in sequenze_luci.rapporto_effetti():
		print(sequenze_luci.riga_effetto(v))
	if effetti_luci != null:
		for v in effetti_luci.righe(true):
			print("LUCI_SEQ effetto mai partito evento=%s agganciate=%d" % [str(v["evento"]), int(v["agganciate"])])
	# R10E: costo misurato delle sequenze (quello che pesa sul fotogramma: nessun disegno nuovo, solo stati delle luci)
	if _seq_fotogrammi > 0:
		print("LUCI_SEQ costo fotogrammi=%d media_us=%.1f massimo_us=%d | con_sequenza=%d media_att_us=%.1f in_corso=%d" % [
			_seq_fotogrammi, float(_seq_ore_us) / float(_seq_fotogrammi), _seq_massimo_us, _seq_fotogrammi_att,
			float(_seq_ore_att_us) / float(maxi(1, _seq_fotogrammi_att)), sequenze_luci.in_corso()])

## A1b (18/12/2026): VERO se i suoni li fa lo SCRIPT VERO del tavolo (TavoloVPX con lo script acceso): i suoni ricavati
## all'importazione (suoni dei pezzi, musiche, voci delle regole) non partono più. Interruttore unico, chiesto al tavolo.
func _suoni_dallo_script() -> bool:
	return tavolo != null and tavolo.has_method("suoni_dallo_script") and bool(tavolo.suoni_dallo_script())

## v0.12: musica del tavolo scelta nell'editor (desc["musica"] = {"main"|"multiball"|"attract": file} nella cartella
## desc["cartella_musica"]); senza scelta resta quella di prima.
func _musica(ruolo: String) -> String:
	var m = desc.get("musica", {})
	if m is Dictionary and str(m.get(ruolo, "")) != "":
		return _brano(str(m[ruolo]))
	if m is Dictionary and ruolo != "main" and str(m.get("main", "")) != "":
		return _brano(str(m["main"]))
	return ruolo

## 0.36: un brano del plugin (res://…, es. la musica dei tavoli d'esempio) oppure un file della cartella del tavolo
func _brano(f: String) -> String:
	return f if f.begins_with("res://") else "file:" + str(desc.get("cartella_musica", "")).path_join(f)

func _musica_missione() -> String:
	var mm = regole.get("missioni")
	if mm == null or mm.corrente < 0:
		return ""
	var f := str(mm.missioni[mm.corrente].get("musica", ""))
	return _brano(f) if f != "" else ""

## R8E (05/12): MUSICA DEL TAVOLO IMPORTATO. Sceglie un brano del momento richiesto (a caso fra quelli disponibili),
## lo fa partire in ciclo sulla canale «Musica» col guadagno del tavolo e stampa «MUSICA_TAVOLO …» (prove automatiche).
## Se il momento non ha brani (o il file non c'è) torna la nostra musica predefinita `predefinito` (main/attract/…).
func _cambia_musica_tavolo(momento: String, predefinito: String) -> bool:
	return _suona_musica_tavolo(MusichePezzi.scegli(desc, momento, str(musica_tavolo.get("file", ""))), momento, predefinito)

## R10I (07/12/2026): fa partire UN brano del tavolo già scelto (es. quello della battaglia che comincia), in ciclo, col
## suo guadagno, e stampa «MUSICA_TAVOLO …». Se il brano non c'è (o il file manca) si torna alla nostra musica `predefinito`.
func _suona_musica_tavolo(b: Dictionary, momento: String, predefinito: String) -> bool:
	# A1b (18/12/2026): con lo script vero acceso le musiche del tavolo le suona lo script (PlaySound in ciclo): le
	# musiche ricavate all'importazione non partono più (e nemmeno la nostra musica di ripiego).
	if _suoni_dallo_script():
		return false
	var percorso := cartella_suoni.path_join(str(b.get("file", ""))) if not b.is_empty() else ""
	# R8F: `Audio.esiste` guarda sia il disco sia il pacchetto esportato (dove il file è una risorsa importata)
	if b.is_empty() or not Audio.esiste(percorso):
		if not b.is_empty():
			musica_tavolo_mancanti = int(musica_tavolo_mancanti) + 1
		if DisplayServer.get_name() != "headless":
			Audio.musica(_musica(predefinito))
		return false
	var guadagno := clampf(float(b.get("gain", 1.0)), 0.0001, 4.0)
	Audio.musica("file:" + percorso, 1.2, linear_to_db(guadagno))
	musica_tavolo = b
	musica_tavolo_partiti = int(musica_tavolo_partiti) + 1
	var chiave := momento + "/" + str(b.get("file", ""))
	musica_tavolo_conta[chiave] = int(musica_tavolo_conta.get(chiave, 0)) + 1
	print("MUSICA_TAVOLO momento=%s file=%s gain=%.2f da=%s volume=%.2f in_corso=%s" % [momento, str(b.get("file", "")),
		guadagno, str(b.get("da", "")), MusichePezzi.volume(desc), Audio.in_corso()])
	return true

## R10I: LA MUSICA DELLE BATTAGLIE. A `battaglia_inizio` parte il brano della battaglia in corso (l'insieme che lo script
## sceglie per quel numero: se sono più di uno, a caso, come fa lui); a `battaglia_vinta`/`battaglia_fine` si torna al brano
## «partita». Nessun brano nuovo: sono quelli già copiati accanto al tavolo.
func _su_effetto_musiche_tavolo(nome: String, _pos: Vector2) -> void:
	if _suoni_dallo_script():
		return
	if nome == "battaglia_inizio":
		var m = regole.get("modalita") if regole != null else null
		var n := int(m.get("attiva")) if m != null else 0
		if n > 0:
			var b := MusichePezzi.scegli_battaglia(desc, n, str(musica_tavolo.get("file", "")))
			if not b.is_empty():
				_suona_musica_tavolo(b, "modalita", "main")
		return
	if nome == "battaglia_vinta" or nome == "battaglia_fine":
		_cambia_musica_tavolo("partita", "multiball" if regole.multiball else "main")

func _suono(nome: String, _pos: Vector2) -> void:
	# v0.11: suono scelto nell'editor per questo tavolo ("" = nessuno)
	var scelto = RegiaDati.suono(desc, nome)
	if scelto != null:
		if scelto != "":
			Audio.suona(scelto)
		return
	match nome:
		"multiball", "promozione": Audio.suona("multiball_spazio")
		"jackpot", "skill_shot": Audio.suona("jackpot_spazio")
		"missione_completa": Audio.suona("missione_completa")
		"missione_inizio": Audio.suona("missione_inizio")
		"missione_fallita": Audio.suona("missione_fallita")
		"tilt": Audio.suona("tilt")
		"avviso": Audio.suona("avviso")
		"salva_pallina": Audio.suona("pallina_extra")
		"pallina_extra": Audio.suona("pallina_extra", 2.0)
		"extra_accesa": Audio.suona("pallina_extra", -2.0, 0.8)
		"kicker_alto": Audio.suona("lock")
		"kickback": Audio.suona("lancio")
		"orbita": Audio.suona("combo")
		"corsia": Audio.suona("corsia_spazio")
		"spinner": Audio.suona("spinner")

## R8F (05/12/2026): I FILE DEI SUONI E DELLE MUSICHE DEL TAVOLO CI SONO DAVVERO? Una riga sola all'avvio (solo per i
## tavoli che hanno suoni o musiche del tavolo): se un file manca si sa subito, invece di scoprirlo pezzo per pezzo
## giocando. Conta i file DISTINTI elencati in desc["suoni_pezzi"] e desc["musiche"] e li cerca come li cerca il gioco:
## `<cartella del tavolo>/suoni/<file>`, sul disco (gioco accanto al tavolo) o dentro il pacchetto esportato (risorsa).
func _verifica_audio_tavolo() -> void:
	var usati := SuoniPezzi.file_usati(desc)
	for f in MusichePezzi.file_usati(desc):
		usati[f] = int(usati.get(f, 0)) + 1
	if usati.is_empty():
		return
	var mancanti: Array = []
	for rel in usati:
		if not Audio.esiste(cartella_suoni.path_join(str(rel))):
			mancanti.append(str(rel))
	print("AUDIO_TAVOLO cartella=%s file=%d presenti=%d mancanti=%d | %s" % [cartella_suoni, usati.size(),
		usati.size() - mancanti.size(), mancanti.size(), ", ".join(mancanti) if not mancanti.is_empty() else "nessuno"])

func _suono_tavolo(tipo: String, _id: String, _pos: Vector2) -> void:
	# A1b (18/12/2026): con lo script vero acceso i suoni dei pezzi li fa partire lo script (PlaySound/PlaySoundAt):
	# quelli ricavati all'importazione qui NON partono più.
	if _suoni_dallo_script():
		return
	# R8C (05/12): SUONO DEL TAVOLO ORIGINALE agganciato a questo pezzo e a questo evento (importato dallo script di VPX,
	# vedi motore/suoni_pezzi.gd). Sostituisce il nostro suono predefinito SOLO per quel pezzo/evento: gli altri pezzi
	# restano come prima. L'id dei tratti-fionda dei muri è «<muro>#<n>»: il suono è del muro.
	var id := _id.get_slice("#", 0)
	var su := SuoniPezzi.scegli(desc, id, tipo)
	if not su.is_empty():
		var percorso: String = str(su["file"])
		if cartella_suoni != "":
			percorso = cartella_suoni.path_join(percorso)
		if not Audio.esiste(percorso):
			suoni_file_mancanti = int(suoni_file_mancanti) + 1        # file non copiato/leggibile: si sente il nostro
		elif Audio.suona_file(percorso, float(su.get("gain", 1.0))):
			suoni_tavolo[id + "/" + tipo] = int(suoni_tavolo.get(id + "/" + tipo, 0)) + 1
			suoni_file_caricati = int(suoni_file_caricati) + 1
			return
		else:
			suoni_file_saltati = int(suoni_file_saltati) + 1           # copie/ritmo: rimandato (non è un errore)
	suoni_predefiniti = int(suoni_predefiniti) + 1
	var scelto = RegiaDati.suono(desc, tipo)
	if scelto != null:
		if scelto != "":
			Audio.suona(scelto)
		return
	match tipo:
		"bumper": Audio.suona("bumper", 0.0, randf_range(0.95, 1.05))
		"fionda": Audio.suona("fionda")
		"bersaglio", "captive": Audio.suona("bersaglio")
		"rampa_entrata": Audio.suona("rampa")
		"rampa": Audio.suona("rampa_fine")
		"lancio": Audio.suona("lancio")
		"campo_acceso", "buca":
			if _id == "pozzo" or _id == "pozzo_centro":
				Audio.suona("pozzo")
		"magnete_presa", "magnete_lancio": Audio.suona("magnete")

func _prepara_pubblicita() -> void:
	pubblicita = Pubblicita.new()
	pubblicita.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pubblicita)
	menu.pubblicita = pubblicita
	var c = Pubblicita.consenso_scelto()
	if c == null:
		menu.chiedi_consenso(func(si): pubblicita.cambia_consenso(si))
	else:
		pubblicita.avvia(bool(c))
	regole.offri_premio = pubblicita.premio_pronto
	regole.stato_cambiato.connect(func(st):
		if st == RegoleBase.PREMIO:
			menu.proponi_premio(func():
				pubblicita.mostra_premio(func(visto: bool):
					if visto:
						regole.premio_ricevuto()
					else:
						regole.premio_rifiutato(true)),
				func(): regole.premio_rifiutato())
		if st == RegoleBase.GAME_OVER:
			# un attimo per vedere il punteggio; se intanto è ripartita una partita, niente pubblicità
			get_tree().create_timer(2.5).timeout.connect(func():
				if regole.stato == RegoleBase.GAME_OVER or regole.stato == RegoleBase.ATTESA:
					pubblicita.fine_partita()))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_tocco(e)
		return
	var con_script: bool = tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso()
	if not con_script and e.is_action_pressed("credito"):
		if regole.metti_gettone():
			Audio.suona("gettone")
		return
	if e.is_action_pressed("start") and (regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER):
		if con_script:
			regole.nuova_partita()
		else:
			regole.avvia_con_gettone()
	elif e.is_action_pressed("lancio"):
		tavolo.inizia_carica()
	elif e.is_action_released("lancio"):
		tavolo.rilascia_carica()
	elif e.is_action_pressed("spinta"):
		_spinta(Vector2(0, -1))
	elif e.is_action_pressed("spinta_sx"):
		_spinta(Vector2(1, -0.3))
	elif e.is_action_pressed("spinta_dx"):
		_spinta(Vector2(-1, -0.3))
	elif e is InputEventKey and e.pressed and e.keycode == KEY_V and vista:
		if menu:
			menu.visuale_successiva()
		else:
			vista.cambia_visuale()
	elif e.is_action_pressed("pausa"):
		if menu:
			if menu.aperto:
				menu.chiudi()
			else:
				menu.apri()
		else:
			get_tree().paused = not get_tree().paused
	elif (e.is_action_pressed("paletta_sx") or e.is_action_pressed("paletta_dx")) and regole.in_gioco():
		Audio.suona("paletta")
	elif e is InputEventKey and e.pressed and Parametri.debug_attivo():
		match e.keycode:
			KEY_F6: tavolo.genera_pallina(Vector2(240, 600), Vector2(0, -900))
			KEY_F8: regole.avvia_multiball(2)
			KEY_F11: regole.nuova_partita()

## 01/12: riquadro di DEBUG (GIOCA con «Debug» acceso nell'editor, o --debug): quale motore muove la pallina, FPS,
## tempo di calcolo della fisica, palline in gioco e i tasti di prova. Mai nella modalità normale.
func _pannello_debug() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	var l := Label.new()
	l.position = Vector2(8, 8)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(l)
	var tm := Timer.new()
	tm.wait_time = 0.5
	tm.autostart = true
	tm.timeout.connect(func():
		l.text = "DEBUG\nMotore: %s\nFPS %d | fisica %.2f ms per fotogramma\nPalline in gioco: %d\nF6 nuova pallina · F8 multiball · F11 nuova partita" % [
			tavolo.descrizione_motore(), Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, tavolo.palline.size() if "palline" in tavolo else 0])
	add_child(tm)

## Comandi touch (telefono): metà sinistra = paletta sinistra, metà destra = paletta destra; con la pallina nella
## corsia di lancio, l'angolo in basso a destra (corsia) carica la molla (tieni premuto) e lancia (lascia). Fuori partita: START.
## (I pulsanti del menu e della telecamera prendono il tocco prima: questa funzione riceve solo il resto.)
func _tocco(e: InputEvent) -> void:
	var dim := get_viewport().get_visible_rect().size
	var con_script: bool = tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso()
	if con_script and Parametri.nel_browser():      # zone di VUPIICS: solo nel browser
		_tocco_script(e, dim)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if con_script and e.position.y < dim.y * 0.14:
				_moneta_e_start()
				return
			if not con_script and (regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER):
				# sullo schermo il gettone è compreso nel tocco: qui si parte senza crediti
				regole.nuova_partita()
				return
			var destra: bool = e.position.x > dim.x * 0.5
			var azione := "paletta_dx" if destra else "paletta_sx"
			# basso a destra, vicino alla corsia (prima: tutta la metà destra sotto il 45%, e la paletta destra non rispondeva)
			if destra and tavolo.aspetta_molla() and e.position.x > dim.x * 0.76 and e.position.y > dim.y * 0.5:
				azione = "lancio"
				if con_script:
					Input.action_press("lancio")      # prima del tiro: la molla la muove lo script
				tavolo.inizia_carica()
			else:
				Input.action_press(azione)
				if regole.in_gioco():
					Audio.suona("paletta")
			_tocchi[e.index] = azione
			if Parametri.argomenti.has("multiball"):
				print("PROVA_MB tocco %s a %s" % [azione, e.position.round()])
			_strisce[e.index] = [e.position, Time.get_ticks_msec()]
		elif _tocchi.has(e.index):
			_strisce.erase(e.index)
			var azione: String = _tocchi[e.index]
			_tocchi.erase(e.index)
			if azione == "lancio":
				tavolo.rilascia_carica()
				if con_script:
					Input.action_release("lancio")
			elif not _tocchi.values().has(azione):
				Input.action_release(azione)

	elif e is InputEventScreenDrag and _strisce.has(e.index):
		# strisciata veloce del dito = scossa (nudge): in su = frontale, a sinistra/destra = laterale. Una per tocco.
		var inizio: Vector2 = _strisce[e.index][0]
		var spostamento: Vector2 = e.position - inizio
		var tempo := Time.get_ticks_msec() - int(_strisce[e.index][1])
		if spostamento.length() > dim.x * 0.12 and tempo < 300:
			_strisce.erase(e.index)
			if absf(spostamento.x) > absf(spostamento.y):
				_spinta(Vector2(signf(spostamento.x), -0.3))
			elif spostamento.y < 0.0:
				_spinta(Vector2(0, -1))
		elif tempo >= 300:
			_strisce.erase(e.index)

## Comandi touch dei tavoli con lo script vero: le zone sono quelle di VUPIICS (GuidaComandi.ZONE), le stesse che
## disegna la guida. La pressione manda l'azione allo script come un tasto vero; il rilascio la lascia (se nessun
## altro dito tiene la stessa azione). Un dito che scorre non preme altri comandi.
## Input.action_press non genera eventi: _unhandled_input non fa doppio lavoro.
func _tocco_script(e: InputEvent, dim: Vector2) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			var azione := SCRIPT_GUIDA.azione_in(e.position, dim)
			if azione == "":
				return
			if azione == "pausa":
				if menu:
					menu.apri()
				return
			_tocchi[e.index] = azione
			Input.action_press(azione)
			if azione == "lancio":
				tavolo.inizia_carica()
			elif azione == "spinta":
				_spinta(Vector2(0, -1))
			elif azione == "spinta_sx":
				_spinta(Vector2(1, -0.3))
			elif azione == "spinta_dx":
				_spinta(Vector2(-1, -0.3))
		elif _tocchi.has(e.index):
			var azione: String = _tocchi[e.index]
			_tocchi.erase(e.index)
			if not _tocchi.values().has(azione):
				Input.action_release(azione)
			if azione == "lancio":
				tavolo.rilascia_carica()

## menu3: NUOVA PARTITA dal menu (tavoli con lo script vero): si fermano le voci dello script, il tavolo si riapre da capo
## e il gettone con lo START arrivano da soli appena il tavolo è pronto (_ready).
func _ricomincia() -> void:
	Audio.ferma_tutto_script()
	Engine.set_meta("tps_ricomincia", true)
	get_tree().paused = false
	get_tree().reload_current_scene()

## Tocco sul tabellone (striscia in alto) = gettone e START, per chi gioca sul telefono e non ha i tasti del cabinato.
## Le azioni "credito" e "start" passano dallo stesso Input che legge lo script vero (tavolo_vpx._tasti_allo_script).
func _moneta_e_start() -> void:
	if _moneta_in_corso:
		return
	_moneta_in_corso = true
	var premi_credito := InputEventAction.new()
	premi_credito.action = "credito"
	premi_credito.pressed = true
	Input.parse_input_event(premi_credito)
	await get_tree().create_timer(0.15).timeout
	var lascia_credito := InputEventAction.new()
	lascia_credito.action = "credito"
	lascia_credito.pressed = false
	Input.parse_input_event(lascia_credito)
	await get_tree().create_timer(0.35).timeout
	var premi_start := InputEventAction.new()
	premi_start.action = "start"
	premi_start.pressed = true
	Input.parse_input_event(premi_start)
	await get_tree().create_timer(0.15).timeout
	var lascia_start := InputEventAction.new()
	lascia_start.action = "start"
	lascia_start.pressed = false
	Input.parse_input_event(lascia_start)
	_moneta_in_corso = false

## Scossa del telefono (accelerometro): un colpo secco del telefono = nudge, come sul flipper vero.
func _scossa_telefono(delta: float) -> void:
	if not OS.has_feature("mobile") or Parametri.senza("accelerometro") or not bool(Parametri.valore("comandi", "scossa_telefono", true)):
		return
	var a := Input.get_accelerometer()
	if a == Vector3.ZERO:
		return
	if _gravita == Vector3.ZERO:
		_gravita = a
	var colpo := a - _gravita
	_gravita = _gravita.lerp(a, minf(1.0, delta * 3.0))
	_attesa_scossa -= delta
	if _attesa_scossa <= 0.0 and colpo.length() > float(Parametri.valore("comandi", "soglia_scossa", 11.0)):
		_attesa_scossa = 0.5
		# telefono spinto di lato: la pallina va dall'altra parte; spinto in avanti/su: scossa frontale
		if absf(colpo.x) > absf(colpo.y) and absf(colpo.x) > absf(colpo.z):
			_spinta(Vector2(-signf(colpo.x), -0.3))
		else:
			_spinta(Vector2(0, -1))

func _spinta(dir: Vector2) -> void:
	regole.spinta(dir)
	if vista:
		vista.scossa(dir)

func _physics_process(delta: float) -> void:
	_scossa_telefono(delta)
	if _prova < 0.0:
		return
	_t += delta
	if regole.stato == RegoleBase.GAME_OVER:
		partite += 1
		regole.nuova_partita()
	if _t >= _prova:
		print("COLLAUDO %d s: interventi delle sicurezze = %d %s" % [int(_t), tavolo.incastri, str(tavolo.registro_incastri.slice(0, 30))])
		var chiavi := conteggio.keys()
		chiavi.sort()
		for k in chiavi:
			print("  ", k, " = ", conteggio[k])
		print("partite finite ", partite)
		print("punti ", regole.punti, "  missioni ", regole.missioni_fatte if "missioni_fatte" in regole else [])
		get_tree().quit()

## v0.21: finestra di prova (GIOCA dall'editor) alta quanto lo schermo libero, in proporzione da telefono (9:16),
## al centro: su un portatile basso la finestra da 800 px usciva dallo schermo e il tabellone copriva il tavolo.
func _finestra_nello_schermo() -> void:
	var sc := DisplayServer.window_get_current_screen()
	var area := DisplayServer.screen_get_usable_rect(sc)
	var h := int(minf(area.size.y * 0.9, 1280.0))
	var w := int(h * 9.0 / 16.0)
	DisplayServer.window_set_size(Vector2i(w, h))
	DisplayServer.window_set_position(area.position + Vector2i((area.size.x - w) / 2, (area.size.y - h) / 2))

## v0.25 VIDEO PROMOZIONALE: partita automatica registrata in tempo reale dalla finestra del gioco con ffmpeg
## (cattura dello schermo X11: veloce come il gioco, non come il Movie Maker). Senza audio: la musica si aggiunge al
## montaggio. Uso: -- --tavolo_file=F --finestra --registra=FILE.mp4 [--durata=30]
func _registra(file: String, durata: float) -> void:
	tavolo.autoplay = true
	regole.salva_record = false
	regole.nuova_partita()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	await get_tree().create_timer(2.0).timeout
	var p := DisplayServer.window_get_position()
	var d := DisplayServer.window_get_size()
	d = Vector2i(d.x - d.x % 2, d.y - d.y % 2)
	var schermo := OS.get_environment("DISPLAY") if OS.get_environment("DISPLAY") != "" else ":0"
	var args := ["-y", "-loglevel", "error", "-f", "x11grab", "-draw_mouse", "0", "-framerate", "30", "-video_size", "%dx%d" % [d.x, d.y],
		"-i", "%s+%d,%d" % [schermo, p.x, p.y], "-t", str(durata), "-c:v", "libx264", "-preset", "veryfast", "-pix_fmt", "yuv420p", file]
	var pid := OS.create_process("ffmpeg", args)
	print("REGISTRA ", "avviato" if pid > 0 else "ffmpeg non trovato", " ", file)
	await get_tree().create_timer(durata + 1.5).timeout
	get_tree().quit()
