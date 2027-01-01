# SPDX-License-Identifier: GPL-3.0-or-later
## Prove del RILASCIO UFFICIALE (v0.26): sorgente pubblico (repository git locale al posto di GitHub), gioco compilato
## dal commit pubblicato, pacchetto completo e coerente, e i casi in cui il rilascio DEVE fermarsi.
## Uso: godot --headless --path . res://tests/test_rilascio.tscn   (servono git e i modelli di esportazione di Godot)
extends Node

var ok := 0
var falliti := 0
## R8F: i nomi VERI dei file del tavolo (suoni dei pezzi e musiche) dopo il salvataggio
var nomi_suoni: Array = []
var nomi_mus: Array = []
var nomi_attesi: Array = []

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	# R8F: niente ricodifica con ffmpeg per tutta la prova: i nomi dei file del tavolo restano quelli scritti qui
	# (altrimenti il salvataggio rinomina la musica in .ogg e la prova cambierebbe da macchina a macchina)
	MusichePezzi.ffmpeg_forzato = 0
	var base := ProjectSettings.globalize_path("user://prova_rilascio")
	Esportazione._svuota(base)
	DirAccess.make_dir_recursive_absolute(base)
	var remoto := base.path_join("remoto.git")
	OS.execute("git", ["init", "-q", "--bare", remoto])
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova Rilascio"})
	p.esegui({"comando": "aggiungi_composto", "nome": "bumper_3", "pos": [300, 330]})
	# un'immagine propria (licenza dichiarata) sul fondo
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8))
	var f_img := base.path_join("fondo.png")
	img.save_png(f_img)
	p.esegui({"comando": "imposta_tavolo", "campo": "fondo", "valore": f_img})
	var cart := base.path_join("Prova.pinproj")
	# R8F (05/12): SUONI E MUSICHE DEL TAVOLO dentro il gioco esportato. Due suoni dei pezzi e una musica elencati nel
	# tavolo (i WAV sono generati qui: nessun file di terzi) + un file ESTRANEO nella cartella suoni/, che NON deve
	# entrare nel gioco (entrano solo i file elencati nel tavolo).
	DirAccess.make_dir_recursive_absolute(cart.path_join("suoni"))
	_wav(cart.path_join("suoni/fx_a.wav"), 440.0)
	_wav(cart.path_join("suoni/fx_b.wav"), 660.0)
	_wav(cart.path_join("suoni/mu_c.wav"), 220.0)
	_wav(cart.path_join("suoni/estraneo.wav"), 880.0)
	p.desc["suoni_pezzi"] = {
		"lancio": {"lancio": {"caso": false, "da": "prova", "suoni": [{"file": "fx_a.wav", "gain": 1.0}]}},
		"bumper_3": {"bumper": {"caso": false, "da": "prova", "suoni": [{"file": "fx_b.wav", "gain": 1.0}]}}}
	p.desc["musiche"] = {"volume": 1.0, "brani": [{"file": "mu_c.wav", "gain": 1.0, "da": "prova", "momento": "fine", "caso": false}]}
	p.salva(cart)
	# i nomi VERI dei file nel tavolo SALVATO (il salvataggio può rinominare le musiche: si legge quello che c'è)
	nomi_suoni = SuoniPezzi.file_usati(p.desc).keys()
	nomi_mus = MusichePezzi.file_usati(p.desc).keys()
	nomi_attesi = []
	for s in nomi_suoni:
		nomi_attesi.append(str(s))
	for s in nomi_mus:
		if not nomi_attesi.has(str(s)):
			nomi_attesi.append(str(s))
	nomi_attesi.sort()
	# i file del tavolo hanno la loro licenza libera dichiarata (altrimenti il rilascio ufficiale si ferma, ed è giusto)
	for s in nomi_attesi:
		p.esegui({"comando": "licenza", "chiave": "suono:" + str(s), "fonte": "mia", "licenza": "CC-BY-SA-4.0", "autore": "Pinco Pallino"})
	var dest := {"tipo": "git", "url": remoto}
	# 1) senza informazioni del gioco: fermo
	var r0 := Rilascio.rilascia(p, {"consenso": true, "dest": dest, "compila": false})
	_prova("senza autore il rilascio si ferma", not r0["ok"])
	p.esegui({"comando": "gioco_info", "nome": "Prova Rilascio", "autore": "Pinco Pallino", "descrizione": "Prova", "versione": "1.0.0"})
	# 2) licenza non libera: fermo
	p.esegui({"comando": "licenza", "chiave": "immagine:fondo_tavolo", "fonte": "licenza", "licenza": "CC-BY-NC-4.0", "autore": "Qualcuno"})
	var r1 := Rilascio.rilascia(p, {"consenso": true, "dest": dest, "compila": false})
	_prova("risorsa NonCommercial: il rilascio si ferma", not r1["ok"] and str(r1["messaggio"]).contains("fondo"))
	p.esegui({"comando": "licenza", "chiave": "immagine:fondo_tavolo", "fonte": "mia", "licenza": "CC-BY-SA-4.0", "autore": "Pinco Pallino"})
	_prova("licenza libera dichiarata: verifica superata", LicenzeProgetto.verifica(p)["ok"])
	# 3) senza consenso: fermo
	_prova("senza consenso alla pubblicazione il rilascio si ferma", not Rilascio.rilascia(p, {"consenso": false, "dest": dest})["ok"])
	# 4) pubblicazione impossibile: NON ufficiale, niente tag rimasto
	var r2 := Rilascio.rilascia(p, {"consenso": true, "dest": {"tipo": "git", "url": base.path_join("non_esiste.git")}, "compila": false})
	var src := cart.path_join("rilasci/sorgente")
	var tag_rimasto: bool = Rilascio._git(src, ["rev-parse", "-q", "--verify", "refs/tags/v1.0.0"])["ok"]
	_prova("pubblicazione fallita: rilascio NON ufficiale e tag tolto", not r2["ok"] and str(r2["messaggio"]).contains("NON ufficiale") and not tag_rimasto)
	# 5) rilascio completo
	# 28/12/2026: TPS si fa solo per Linux (PC e mini PC). Android è chiesto SENZA conferma: deve saltarlo e dirlo
	var r := Rilascio.rilascia(p, {"consenso": true, "dest": dest, "note": "Prima versione", "piattaforme": ["linux", "android"]})
	for ps in r.get("passi", []):
		print("   ", "✔" if ps[1] else "✖", " ", ps[0], " – ", ps[2])
	_prova("rilascio ufficiale completo", r["ok"])
	if not r["ok"]:
		_fine()
		return
	var pk: String = r["pacchetto"]
	_prova("verifica del pacchetto superata", Rilascio.verifica_pacchetto(pk)["ok"])
	var out: Array = []
	OS.execute("git", ["ls-remote", remoto, "refs/tags/v1.0.0"], out, true)
	_prova("il tag pubblicato punta al commit del rilascio", "".join(out).begins_with(str(r["commit"])))
	var ri = JSON.parse_string(FileAccess.get_file_as_string(pk.path_join("RELEASE_INFO.json")))
	_prova("RELEASE_INFO: versione, commit, URL, hash e runtime", ri["versione"] == "1.0.0" and ri["commit"] == r["commit"] and ri["repository"] == remoto and ri["giochi"].size() == 1 and ri["giochi"].all(func(g): return str(g["sha256"]).length() == 64) and str(ri["runtime"]).contains("Godot"))
	var mf = JSON.parse_string(FileAccess.get_file_as_string(pk.path_join("LICENSE_MANIFEST.json")))
	_prova("manifest: codice GPL, contenuti CC BY-SA, immagine con autore", mf["licenza_codice"] == "GPL-3.0-or-later" and mf["licenza_contenuti"] == "CC-BY-SA-4.0" and mf["componenti"].any(func(c): return str(c.get("componente", "")) == "fondo_tavolo" and c["titolari"] == ["Pinco Pallino"]))
	_prova("crediti: autore del pinball e dell'editor, distinti", FileAccess.get_file_as_string(pk.path_join("CREDITS.md")).contains("Pinco Pallino") and FileAccess.get_file_as_string(pk.path_join("CREDITS.md")).contains("Created by " + LicenzeProgetto.AUTORE_EDITOR))
	_prova("istruzioni AI nel sorgente (AI_INSTRUCTIONS, AGENTS, CLAUDE, Copilot)", FileAccess.get_file_as_string(pk.path_join("SOURCE/AI_INSTRUCTIONS.md")).contains("Do not remove credits") and FileAccess.file_exists(pk.path_join("SOURCE/.github/copilot-instructions.md")))
	_prova("sorgente nel pacchetto = sorgente pubblicato (stesso commit)", FileAccess.get_file_as_string(pk.path_join("SOURCE/gioco/rilascio.json")).contains("1.0.0"))
	_prova("sorgente senza prove, strumenti né modelli legali privati", not DirAccess.dir_exists_absolute(pk.path_join("SOURCE/tests")) and not DirAccess.dir_exists_absolute(pk.path_join("SOURCE/licenze_giochi")) and FileAccess.get_file_as_string(pk.path_join("SOURCE/LICENSE")).contains("GNU GENERAL PUBLIC LICENSE"))
	_prova("immagine originale nella cartella ASSETS", FileAccess.file_exists(pk.path_join("ASSETS/immagini/fondo_tavolo.png")))
	# il gioco compilato parte
	_prova("una versione sola: PC Linux (Android solo con conferma)", FileAccess.file_exists(pk.path_join("GAME/linux/prova-rilascio.x86_64")) and Array(DirAccess.get_directories_at(pk.path_join("GAME"))) == ["linux"], str(DirAccess.get_directories_at(pk.path_join("GAME"))))
	_prova("passo Android: non creato senza conferma", r["passi"].any(func(x): return str(x[0]).contains("Android") and str(x[2]).contains("conferma")))
	var gioco := pk.path_join("GAME/linux/prova-rilascio.x86_64")
	var codice := OS.execute(gioco, ["--headless", "--quit-after", "120"], [], true)
	_prova("il gioco compilato dal sorgente pubblicato si avvia", codice == 0)
	# ---------------------------------------------------------------- R8F (05/12): suoni e musiche del tavolo
	# 1) nel SORGENTE del rilascio (e quindi nel gioco compilato) entrano SOLO i 3 file elencati nel tavolo
	var audio_src := _audio_in(pk.path_join("SOURCE/gioco/suoni"))
	_prova("R8F: nel sorgente entrano solo i 3 file elencati nel tavolo (l'estraneo di suoni/ resta fuori)", audio_src == nomi_attesi, str(audio_src) + " attesi " + str(nomi_attesi))
	var audio_ass := _audio_in(pk.path_join("ASSETS/suoni_tavolo"))
	_prova("R8F: i 3 file del tavolo sono anche negli ASSETS del pacchetto", audio_ass == nomi_attesi, str(audio_ass))
	# 2) il gioco COMPILATO li trova e li suona (non basta che ci siano: si legge la riga vera del gioco)
	var uscita_gioco: Array = []
	OS.execute(gioco, ["--headless", "--", "--esci_dopo=12"], uscita_gioco, true)
	var testo_gioco := "\n".join(uscita_gioco)
	# R14A (MEM-003): dentro il gioco compilato il tavolo è BINARIO, mentre il SORGENTE del pacchetto tiene il testo
	var r_tavolo := _riga_con(testo_gioco, "TAVOLO_FILE ")
	_prova("R14A: il gioco compilato dal rilascio legge il tavolo BINARIO, il sorgente tiene il testo",
		r_tavolo.contains("formato=binario") and FileAccess.file_exists(pk.path_join("SOURCE/gioco/tavolo.tavolo"))
		and not FileAccess.file_exists(pk.path_join("SOURCE/gioco/tavolo.tavolo.bin")), r_tavolo)
	var r_audio := _riga_con(testo_gioco, "AUDIO_TAVOLO ")
	_prova("R8F: il gioco esportato trova i 3 file del tavolo dentro il pacchetto (AUDIO_TAVOLO file=3 mancanti=0)",
		r_audio.contains("file=3") and r_audio.contains("mancanti=0"), r_audio + " | " + testo_gioco.right(600))
	var r_suoni := _riga_con(testo_gioco, "SUONI_TAVOLO ")
	_prova("R8F: nel gioco esportato i suoni del tavolo partono davvero (SUONI_TAVOLO partiti>0 file_mancanti=0)",
		r_suoni.contains("file_mancanti=0") and not r_suoni.contains("partiti=0 "), r_suoni)
	var r_musica := _riga_con(testo_gioco, "MUSICA_TAVOLO partiti=")
	_prova("R8F: nel gioco esportato la musica del tavolo parte (MUSICA_TAVOLO partiti>0 file_mancanti=0)",
		r_musica.contains("file_mancanti=0") and not r_musica.contains("partiti=0 "), r_musica)
	# 3) registro licenze e manifest del pacchetto: i suoni del tavolo ci sono, con la loro fonte
	_prova("R8F: il registro licenze del gioco esportato nomina i suoni del tavolo",
		FileAccess.get_file_as_string(pk.path_join("SOURCE/LICENZE_GRAFICA_E_MUSICA.md")).contains(str(nomi_attesi[0])))
	var mf2 = JSON.parse_string(FileAccess.get_file_as_string(pk.path_join("LICENSE_MANIFEST.json")))
	_prova("R8F: il manifest del pacchetto elenca i suoni del tavolo (nome e dove si sentono)",
		mf2["componenti"].any(func(c): return str(c.get("componente", "")) == str(nomi_attesi[0]) and str(c.get("usato_in", "")).contains("lancio")), str(mf2["componenti"].size()))
	# 4) gli stessi file con fonte «tavolo» (i suoni del tavolo originale di un tavolo di terzi): il Rilascio ufficiale
	#    si FERMA e lo dice chiaro…
	for s in nomi_attesi:
		p.esegui({"comando": "licenza", "chiave": "suono:" + str(s), "fonte": "tavolo", "licenza": "", "autore": ""})
	p.desc["attribuzione"] = {"nome": "Ombra", "autori": "Tizio Caio"}
	var vb := LicenzeProgetto.verifica(p)
	_prova("R8F: suono del tavolo (fonte «tavolo»): il Rilascio ufficiale si ferma", not vb["ok"], "; ".join(vb["problemi"]))
	_prova("R8F: … e il messaggio dice che è del tavolo originale (nome e autore), uso locale, e cosa fare",
		"; ".join(vb["problemi"]).contains("suono del tavolo originale (Ombra, Tizio Caio)") and "; ".join(vb["problemi"]).contains("toglilo o sostituiscilo con un suono tuo"), "; ".join(vb["problemi"]))
	_prova("R8F: … e NON dice più «licenza sconosciuta»", not "; ".join(vb["problemi"]).contains("sconosciuta"), "; ".join(vb["problemi"]))
	# 5) la build NON ufficiale (uso locale: per sé) li porta dentro lo stesso e il gioco li suona
	# la prova non consegna nella cartella vera dei giochi pronti ma in una sua cartella temporanea
	Esportazione.ConsegnaGioco.cartella_prova = base.path_join("pronti")
	var eb := Esportazione.esporta(p, "linux")
	_prova("R8F: la build di prova (non ufficiale) con suoni del tavolo si fa lo stesso e lo dice",
		eb.get("ok", false) and str(eb.get("messaggio", "")).contains("suoni/musiche del tavolo"), str(eb.get("messaggio", "")))
	if eb.get("ok", false):
		var uc: Array = []
		OS.execute(str(eb["file"]), ["--headless", "--", "--esci_dopo=12"], uc, true)
		var tc := "\n".join(uc)
		var ra := _riga_con(tc, "AUDIO_TAVOLO ")
		var rs := _riga_con(tc, "SUONI_TAVOLO ")
		var rm2 := _riga_con(tc, "MUSICA_TAVOLO partiti=")
		_prova("R8F: nella build di prova i file del tavolo si trovano e si sentono (AUDIO_TAVOLO mancanti=0, SUONI_TAVOLO file_mancanti=0, MUSICA_TAVOLO file_mancanti=0)",
			ra.contains("mancanti=0") and rs.contains("file_mancanti=0") and not rs.contains("partiti=0 ") and rm2.contains("file_mancanti=0"), ra + " | " + rs + " | " + rm2)
		# il registro licenze accanto al gioco esportato: i file del tavolo con la fonte «tavolo» (uso locale)
		var reg_b := FileAccess.get_file_as_string(str(eb["file"]).get_base_dir().path_join("CREDITI_E_LICENZE").path_join(ProgettoEditor.FILE_REGISTRO))
		_prova("R8F: il registro licenze accanto al gioco esportato elenca i file con fonte «tavolo»",
			reg_b.contains(str(nomi_attesi[0])) and reg_b.contains("del tavolo originale"), reg_b.right(400))
	# si rimettono le licenze libere dichiarate (il rilascio 1.1.0 più sotto deve poter passare)
	for s in nomi_attesi:
		p.esegui({"comando": "licenza", "chiave": "suono:" + str(s), "fonte": "mia", "licenza": "CC-BY-SA-4.0", "autore": "Pinco Pallino"})
	_suoni_tavolo(base)
	# stessa versione due volte: no
	_prova("la stessa versione non si rilascia due volte", not Rilascio.rilascia(p, {"consenso": true, "dest": dest, "compila": false})["ok"])
	# versione nuova: la cronologia continua
	p.esegui({"comando": "gioco_info", "versione": "1.1.0"})
	var r3 := Rilascio.rilascia(p, {"consenso": true, "dest": dest, "compila": false, "note": "Più bumper"})
	var log: Array = []
	OS.execute("git", ["-C", src, "log", "--oneline"], log, true)
	_prova("versione 1.1.0: secondo commit nella cronologia, CHANGELOG con le due versioni", r3["ok"] and "".join(log).split("\n", false).size() >= 2 and FileAccess.get_file_as_string(src.path_join("CHANGELOG.md")).contains("1.0.0") and FileAccess.get_file_as_string(src.path_join("CHANGELOG.md")).contains("1.1.0"))
	# pacchetto manomesso: la verifica se ne accorge
	var fz := FileAccess.open(gioco, FileAccess.READ_WRITE)
	fz.seek(1000)
	fz.store_8(fz.get_8() ^ 0xFF)
	fz.close()
	_prova("gioco manomesso: la verifica del pacchetto lo scopre", not Rilascio.verifica_pacchetto(pk)["ok"])
	# dai comandi automatici: GitHub vietato
	_prova("i comandi automatici non possono pubblicare su GitHub", not p.esegui({"comando": "rilascio", "consenso": true, "dest": {"tipo": "github", "utente": "x", "repo": "y"}}, "ai")["ok"])
	_modelli()
	_fine()

## R8F (05/12/2026): la copia dei suoni e delle musiche del tavolo nel gioco esportato, provata da sola (senza
## compilare niente): solo i file elencati nel tavolo, nessun file estraneo, e un tavolo senza suoni del tavolo non
## crea nemmeno la cartella (esportazione identica a prima). La fonte «tavolo» nel registro licenze, come per i tavoli
## del tavolo originale di un tavolo di terzi.
func _suoni_tavolo(base: String) -> void:
	var dir := base.path_join("r8f_suoni")
	var tav := dir.path_join("tavolo")
	DirAccess.make_dir_recursive_absolute(tav.path_join("suoni"))
	_wav(tav.path_join("suoni/fx_a.wav"), 440.0)
	_wav(tav.path_join("suoni/mu_c.wav"), 220.0)
	_wav(tav.path_join("suoni/estraneo.wav"), 880.0)
	# tavolo SENZA suoni né musiche: non si copia niente e non si crea nemmeno gioco/suoni
	var v := Esportazione.copia_suoni_tavolo({"titolo": "vuoto"}, tav, dir.path_join("gioco_vuoto"))
	_prova("R8F: tavolo senza suoni/musiche del tavolo: niente da copiare, nessuna cartella creata (esportazione uguale a prima)",
		int(v["attesi"]) == 0 and int(v["file"]) == 0 and not DirAccess.dir_exists_absolute(dir.path_join("gioco_vuoto")))
	# tavolo con 1 suono + 1 musica elencati e un file ESTRANEO nella stessa cartella
	var desc := {"suoni_pezzi": {"lancio": {"lancio": {"suoni": [{"file": "fx_a.wav", "gain": 1.0}]}}},
		"musiche": {"volume": 1.0, "brani": [{"file": "mu_c.wav", "gain": 1.0, "momento": "fine"}]}}
	var r := Esportazione.copia_suoni_tavolo(desc, tav, dir.path_join("gioco"))
	var copiati := _audio_in(dir.path_join("gioco/suoni"))
	_prova("R8F: copia SOLO i file elencati nel tavolo (1 suono + 1 musica), non l'estraneo della cartella suoni/",
		copiati == ["fx_a.wav", "mu_c.wav"] and int(r["file"]) == 2 and int(r["attesi"]) == 2, str(copiati) + " " + str(r))
	_prova("R8F: la riga dell'esportazione dice quanti file e quanti MB", Esportazione.riga_suoni_tavolo(r).contains("2 suoni/musiche del tavolo"), Esportazione.riga_suoni_tavolo(r))
	# un file elencato nel tavolo che nella cartella suoni/ non c'è: si dice, non si perde in silenzio
	desc["suoni_pezzi"]["buca"] = {"buca": {"suoni": [{"file": "sparito.wav", "gain": 1.0}]}}
	var r2 := Esportazione.copia_suoni_tavolo(desc, tav, dir.path_join("gioco"))
	_prova("R8F: il file elencato nel tavolo ma assente in suoni/ è elencato fra i mancanti", (r2["mancanti"] as Array) == ["sparito.wav"], str(r2))
	# AUDIO_TAVOLO deve dire QUALE file manca (un tavolo salvato che elenca fx_a.wav e sparito.wav, con solo fx_a.wav)
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova Suoni"})
	p.desc["suoni_pezzi"] = {"lancio": {"lancio": {"suoni": [{"file": "fx_a.wav", "gain": 1.0}]}},
		"buca": {"buca": {"suoni": [{"file": "sparito.wav", "gain": 1.0}]}}}
	var es := FileTavolo.salva(p.desc, tav.path_join("tavolo.tavolo"))
	var uscita: Array = []
	var codice_gioco := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--",
		"--tavolo_file=" + tav.path_join("tavolo.tavolo"), "--esci_dopo=3"], uscita, true)
	var riga := _riga_con("\n".join(uscita), "AUDIO_TAVOLO ")
	_prova("R8F: AUDIO_TAVOLO dice QUALE file del tavolo manca", riga.contains("mancanti=1") and riga.contains("sparito.wav") and riga.contains("presenti=1"), riga + " | salva " + str(es) + " | codice " + str(codice_gioco) + " | " + "\n".join(uscita).right(300))
	Esportazione._svuota(dir)

## WAV mono 16 bit 22050 Hz di 0,2 s: un file audio VERO (il gioco lo apre davvero), generato qui.
func _wav(percorso: String, hz: float) -> void:
	var n := 4410
	var dati := PackedByteArray()
	dati.resize(n * 2)
	for i in n:
		dati.encode_s16(i * 2, int(sin(TAU * hz * float(i) / 22050.0) * 12000.0))
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_buffer("RIFF".to_utf8_buffer())
	f.store_32(36 + dati.size())
	f.store_buffer("WAVEfmt ".to_utf8_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(22050)
	f.store_32(22050 * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_utf8_buffer())
	f.store_32(dati.size())
	f.store_buffer(dati)
	f.close()

## I file AUDIO (non gli .import di Godot) di una cartella, in ordine. [] se la cartella non c'è.
func _audio_in(dir: String) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() in ["wav", "mp3", "ogg"]:
			out.append(f)
	out.sort()
	return out

## L'ultima riga del gioco che comincia con `prefisso` ("" se non c'è).
func _riga_con(testo: String, prefisso: String) -> String:
	var trovata := ""
	for r in testo.split("\n"):
		if r.begins_with(prefisso):
			trovata = r
	return trovata

## Installazione dei modelli di esportazione: un .tpz FINTO in una cartella di prova (i modelli veri non si toccano).
func _modelli() -> void:
	var dir := ProjectSettings.globalize_path("user://prova_modelli")
	Esportazione._svuota(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var tpz := dir.path_join("finto.tpz")
	var zp := ZIPPacker.new()
	zp.open(tpz)
	for f in ["templates/linux_release.x86_64", "templates/linux_release.arm64", "templates/windows_release_x86_64.exe", "templates/version.txt", "templates/web_release.zip"]:
		zp.start_file(f)
		zp.write_file(("contenuto " + f).to_utf8_buffer())
		zp.close_file()
	zp.close()
	var dest := dir.path_join("installati")
	var somma_sbagliata := "0000  " + Esportazione.nome_tpz()
	_prova("modelli: un file diverso da quello ufficiale è rifiutato (SHA-512)", not Esportazione.installa_modelli(tpz, somma_sbagliata, dest)["ok"])
	var out: Array = []
	OS.execute("sha512sum", [tpz], out, true)
	var somma_giusta := "".join(out).split(" ")[0] + "  " + Esportazione.nome_tpz()
	var r := Esportazione.installa_modelli(tpz, somma_giusta, dest)
	_prova("modelli: installati solo i file usati dall'editor", r["ok"] and FileAccess.file_exists(dest.path_join("windows_release_x86_64.exe")) and not FileAccess.file_exists(dest.path_join("web_release.zip")))
	_prova("modelli: percorso giusto per Godot (export_templates/%s)" % Esportazione.versione_godot(), Esportazione.cartella_modelli().ends_with("export_templates/" + Esportazione.versione_godot()))
	Esportazione._svuota(dir)

func _fine() -> void:
	MusichePezzi.ffmpeg_forzato = -1
	print("==== RILASCIO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
