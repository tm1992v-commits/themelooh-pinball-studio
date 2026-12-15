# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MUSICHE DI UN TAVOLO IMPORTATO DA VPX (R8E, 05/12/2026, R3 quarta parte).
## I dati stanno nel tavolo, in `desc["musiche"]`:
##   {"volume": table_music_volume, "brani": [
##       {"file": "<nome>.ogg", "gain": 0.83, "da": "<Sub dello script>", "momento": "partita"|"fine"|"modalita"|"sconosciuto", "caso": bool}]}
## - `file` è il file COPIATO (o ricodificato) accanto al tavolo in `<cartella>/suoni/`, mai dentro il `.tavolo`;
## - `gain` è il guadagno LINEARE (come in R8C: (1 + volume_offset) × volume del tavolo — per `PlayMusic` si usa
##   table_music_volume, per `PlaySound …, -1` table_sound_volume); il volume scritto a mano nella chiamata (es.
##   `SongVolume`) NON si traduce, come per gli effetti (dichiarato nel rapporto);
## - `da` è la Sub dello script in cui il brano viene chiesto (es. «ChangeSong»), `caso` quando lo script lo sceglie a
##   caso (Select Case su un numero casuale);
## - `momento` è la classe: `partita` (musica di base durante la partita/palla), `fine` (fine partita/attesa),
##   `modalita` (le altre: battaglie, guerre…, si salvano ma non si agganciano ancora), `sconosciuto` se non è sicura.
## PESO (obiettivo: Raspberry Pi 4 da 1 GB): al salvataggio le musiche si ricodificano in OGG Vorbis mono 22050 Hz a
## circa 48 kbit/s con ffmpeg (a bassa priorità); se ffmpeg non c'è si copia l'originale e si dichiara quanto pesa.
## Runtime: `scegli()` dice al gioco quale brano far partire per un momento; lo fa `motore/main.gd`.
class_name MusichePezzi

const CHIAVE := "musiche"
const CARTELLA := "suoni"                     # la stessa dei suoni dei pezzi (R8C)
const MOMENTI := ["partita", "fine", "modalita", "sconosciuto"]
const EST := ["ogg", "mp3", "wav"]
## Comando ffmpeg e stato: -1 = si controlla se c'è, 0 = non c'è (copia l'originale), 1 = c'è (ricodifica).
## Sono variabili per poter simulare le due situazioni nelle prove.
static var ffmpeg_comando := "ffmpeg"
static var ffmpeg_forzato := -1
## Ultimo risultato della copia (file, MB prima/dopo, gruppi): lo legge il salvataggio per dirlo nel diario.
static var ultimo := {}

## Tutti i brani del tavolo: [] se il tavolo non ne ha.
static func brani(desc: Dictionary) -> Array:
	var m = desc.get(CHIAVE, {})
	if not m is Dictionary:
		return []
	var b = m.get("brani", [])
	return b if b is Array else []

## Volume delle musiche del tavolo (`table_music_volume`, 1.0 se non c'è).
static func volume(desc: Dictionary) -> float:
	var m = desc.get(CHIAVE, {})
	if m is Dictionary:
		return clampf(float(m.get("volume", 1.0)), 0.0, 1.0)
	return 1.0

## I brani di un momento (partita, fine, modalita, sconosciuto).
static func per_momento(desc: Dictionary, momento: String) -> Array:
	return brani(desc).filter(func(b): return b is Dictionary and str(b.get("momento", "")) == momento)

## Un brano a caso per quel momento ({} se non ce ne sono). `escluso` = file da non ripetere se ce n'è un altro.
static func scegli(desc: Dictionary, momento: String, escluso := "") -> Dictionary:
	var lista := per_momento(desc, momento)
	if lista.size() > 1:
		var altri := lista.filter(func(b): return str(b.get("file", "")) != escluso)
		if not altri.is_empty():
			lista = altri
	if lista.is_empty():
		return {}
	return lista[randi() % lista.size()]

## R10I (07/12/2026): LA MUSICA DELLE BATTAGLIE. Nel tavolo, `desc["musiche"]["modalita"]` (scritto dal lettore delle
## musiche, vedi editor/suoni_script_vpx.gd) lega ai NUMERI delle battaglie gli insiemi di brani che lo script sceglie:
##   {"selettore", "scelte": [{"numeri": [1,…,12,17], "brani": ["mu_battle1.ogg", …], "caso": true, "da": "…"}],
##    "non_agganciate": [righe «MODALITA musica non agganciata …»]}
## Lo script, quando una battaglia è in corso, fa suonare UNO dei brani dell'insieme scelto A CASO (il suo generatore non è
## riproducibile): qui si fa lo stesso, con la nostra scelta casuale dichiarata. Nessun brano nuovo: solo quelli già copiati.
static func modalita(desc: Dictionary) -> Dictionary:
	var m = desc.get(CHIAVE, {})
	if not m is Dictionary:
		return {}
	var mo = (m as Dictionary).get("modalita", {})
	return mo if mo is Dictionary else {}

## Gli insiemi di brani che valgono per la battaglia `n` (vuoto = quella battaglia non ha una musica letta).
static func scelte_battaglia(desc: Dictionary, n: int) -> Array:
	var out: Array = []
	for s in (modalita(desc).get("scelte", []) as Array):
		if s is Dictionary and (s.get("numeri", []) as Array).has(n):
			out.append(s)
	return out

## Il brano che deve partire per la battaglia `n` ({} se quella battaglia non ne ha uno agganciato): uno dell'insieme,
## A CASO quando l'insieme ne ha più di uno (è quello che fa lo script). `escluso` = file da non ripetere se si può.
static func scegli_battaglia(desc: Dictionary, n: int, escluso := "") -> Dictionary:
	var scelte := scelte_battaglia(desc, n)
	if scelte.size() != 1:
		return {}                       # nessuna musica letta, oppure due insiemi diversi per la stessa battaglia: non si indovina
	var brani := (scelte[0].get("brani", []) as Array)
	if brani.size() > 1 and escluso != "":
		var altri := brani.filter(func(f): return str(f) != escluso)
		if not altri.is_empty():
			brani = altri
	if brani.is_empty():
		return {}
	var file := str(brani[randi() % brani.size()])
	# il guadagno è quello del brano nella musica del tavolo (stessa voce: stesso volume, nessun numero nuovo). Il nome si
	# cerca esatto e, se non c'è, per nome senza estensione (la copia può aver cambiato estensione a un tavolo vecchio).
	for b in brani(desc):
		var nome_b := str((b as Dictionary).get("file", "")) if b is Dictionary else ""
		if b is Dictionary and (nome_b == file or (nome_b.get_basename().to_lower() == file.get_basename().to_lower())):
			var v: Dictionary = (b as Dictionary).duplicate()
			v["caso"] = bool(scelte[0].get("caso", false)) or brani.size() > 1
			v["insieme"] = brani.size()
			return v
	return {"file": file, "gain": 1.0, "da": str(scelte[0].get("da", "")), "momento": "modalita",
		"caso": true, "insieme": brani.size()}

## Quanti insiemi di brani delle battaglie sono agganciati (per il diario e le prove).
static func insiemi_battaglie(desc: Dictionary) -> int:
	return (modalita(desc).get("scelte", []) as Array).size()

## R10I: le righe delle battaglie con PIÙ di un insieme di brani (lo script ne sceglierebbe uno per caso, ma il lettore non
## sa quale sia il giusto): per quelle battaglie non si sceglie niente e lo si DICHIARA. Una riga per battaglia.
static func dichiarazioni_battaglie(desc: Dictionary) -> Array:
	var out: Array = []
	var numeri := {}
	for s in (modalita(desc).get("scelte", []) as Array):
		if s is Dictionary:
			for n in (s.get("numeri", []) as Array):
				numeri[int(n)] = true
	var chiavi: Array = numeri.keys()
	chiavi.sort()
	for n in chiavi:
		var scelte := scelte_battaglia(desc, int(n))
		if scelte.size() > 1:
			var nomi: Array = []
			for s in scelte:
				nomi.append(str((s.get("brani", []) as Array).size()) + " brani da «" + str(s.get("da", "")) + "»")
			out.append("MODALITA musica non agganciata: la battaglia %d ha %d insiemi di brani diversi (%s): non si sa quale parte, resta la musica della partita" % [
				n, scelte.size(), "; ".join(nomi)])
	return out

## La riga per l'editor e per il diario: «musica delle battaglie: N insiemi, M brani; la battaglia si sceglie a caso».
## "" se il tavolo non ha musiche di modalità.
static func riassunto_battaglie(desc: Dictionary) -> String:
	var scelte: Array = modalita(desc).get("scelte", [])
	if scelte.is_empty():
		return ""
	var brani := {}
	var caso := false
	for s in scelte:
		if not s is Dictionary:
			continue
		caso = caso or bool(s.get("caso", false))
		for f in (s.get("brani", []) as Array):
			brani[str(f)] = true
	var s2 := "Musica delle battaglie: %d insiemi (%d brani)" % [scelte.size(), brani.size()]
	if caso:
		s2 += ", scelti a caso dallo script"
	return s2 + "."

## L'etichetta per l'editor (sola lettura): «musica: mu_battle1.ogg, … (uno a caso)». "" se quella battaglia non ne ha.
static func etichetta_battaglia(desc: Dictionary, n: int) -> String:
	var scelte := scelte_battaglia(desc, n)
	if scelte.is_empty():
		return ""
	var nomi: Array = (scelte[0].get("brani", []) as Array).map(func(f): return str(f).get_basename())
	if nomi.size() > 1:
		return ", ".join(nomi) + " (uno a caso)"
	return ", ".join(nomi)

## I file delle musiche (nome → quante volte compare), per la copia e il registro licenze.
static func file_usati(desc: Dictionary) -> Dictionary:
	var out := {}
	for b in brani(desc):
		if b is Dictionary and str(b.get("file", "")) != "":
			var f := str(b["file"])
			out[f] = int(out.get(f, 0)) + 1
	return out

## ffmpeg c'è? (Si può forzare nelle prove con `ffmpeg_forzato`.)
static func disponibile_ffmpeg() -> bool:
	if ffmpeg_forzato >= 0:
		return ffmpeg_forzato == 1
	if ffmpeg_comando == "":
		return false
	var uscita: Array = []
	return OS.execute(ffmpeg_comando, ["-version"], uscita, true) == 0

## Il file del brano dentro i suoni del pack (cerca per nome senza estensione, senza badare alle maiuscole).
static func _sorgente(pack: String, nome: String) -> String:
	if pack == "" or nome == "" or not DirAccess.dir_exists_absolute(pack):
		return ""
	var base := nome.get_basename().to_lower()
	for f in DirAccess.get_files_at(pack):
		if f.get_basename().to_lower() == base and f.get_extension().to_lower() in EST:
			return pack.path_join(f)
	return ""

## COPIA/RICODIFICA DELLE MUSICHE accanto al file del tavolo (`<cartella>/suoni/`). Solo i brani agganciati.
## Con ffmpeg: OGG Vorbis mono 22050 Hz circa 48 kbit/s, a bassa priorità (`nice -n 10`); senza ffmpeg: copia
## l'originale e lo dichiara. Aggiorna `brani[i]["file"]` col nome del file davvero scritto (es. .ogg).
## Restituisce {"file": copiati, "ricodificati": n, "mb_prima": x, "mb_dopo": y, "ffmpeg": bool,
##              "gruppi": {momento: {"n": n, "prima": MB, "dopo": MB}}, "mancanti": [nomi], "senza_ricodifica": bool}.
static func copia(desc: Dictionary, cartella: String) -> Dictionary:
	var out := {"file": 0, "ricodificati": 0, "mb_prima": 0.0, "mb_dopo": 0.0, "ffmpeg": disponibile_ffmpeg(),
		"gruppi": {}, "mancanti": [], "senza_ricodifica": false}
	var lista := brani(desc)
	if lista.is_empty() or cartella == "":
		ultimo = out
		return out
	var pack := SuoniPezzi.sorgente(desc, cartella).path_join("sounds")
	var rinomina := {}
	var dest := cartella.path_join(CARTELLA)
	DirAccess.make_dir_recursive_absolute(dest)
	var ff := bool(out["ffmpeg"])
	for b in lista:
		if not b is Dictionary:
			continue
		var nome := str(b.get("file", ""))
		if nome == "":
			continue
		var gruppo := str(b.get("momento", "sconosciuto"))
		if not out["gruppi"].has(gruppo):
			out["gruppi"][gruppo] = {"n": 0, "prima": 0.0, "dopo": 0.0}
		var g: Dictionary = out["gruppi"][gruppo]
		g["n"] = int(g["n"]) + 1
		var sorg := _sorgente(pack, nome)
		var base := nome.get_basename()
		var est := str(sorg).get_extension().to_lower() if sorg != "" else nome.get_extension().to_lower()
		if ff:
			est = "ogg"
		var bersaglio := base + "." + est
		var da := dest.path_join(bersaglio)
		# già copiato/ricodificato: non si rifà (salvare spesso non deve costare niente)
		if not (FileAccess.file_exists(da) and FileAccess.get_file_as_bytes(da).size() > 0):
			if sorg == "":
				# il pack non c'è più: se il file è già nella cartella del tavolo con un altro nome si tiene
				if not FileAccess.file_exists(da):
					out["mancanti"].append(nome)
			elif ff:
				if _ricodifica(sorg, da):
					out["ricodificati"] = int(out["ricodificati"]) + 1
					out["file"] = int(out["file"]) + 1
				elif DirAccess.copy_absolute(sorg, da) == OK:
					# ffmpeg ha fallito su questo file: si copia l'originale (dichiarato)
					bersaglio = sorg.get_file()
					da = dest.path_join(bersaglio)
					if FileAccess.file_exists(da):
						DirAccess.remove_absolute(da)
					var da2 := dest.path_join(bersaglio)
					if DirAccess.copy_absolute(sorg, da2) == OK:
						da = da2
						out["file"] = int(out["file"]) + 1
						out["senza_ricodifica"] = true
			elif DirAccess.copy_absolute(sorg, da) == OK:
				out["file"] = int(out["file"]) + 1
		else:
			out["file"] = int(out["file"]) + 1
		var prima := float(FileAccess.get_file_as_bytes(sorg).size()) / 1048576.0 if sorg != "" else 0.0
		var dopo := float(FileAccess.get_file_as_bytes(da).size()) / 1048576.0 if FileAccess.file_exists(da) else 0.0
		b["file"] = bersaglio
		if bersaglio != nome:
			rinomina[nome] = bersaglio
		out["mb_prima"] = float(out["mb_prima"]) + prima
		out["mb_dopo"] = float(out["mb_dopo"]) + dopo
		g["prima"] = float(g["prima"]) + prima
		g["dopo"] = float(g["dopo"]) + dopo
	if not rinomina.is_empty():
		# R10I: la ricodifica cambia l'estensione (mp3 → ogg) e i nomi dei brani compaiono ANCHE negli insiemi delle
		# battaglie: se non si rinominano pure quelli, a gioco la musica della battaglia non si trova (era il difetto).
		_allinea_nomi(desc, rinomina)
	if not ff:
		out["senza_ricodifica"] = true
	ultimo = out
	return out

## Ricodifica un file in OGG Vorbis mono 22050 Hz (~48 kbit/s) con ffmpeg a bassa priorità. true se è andata.
static func _ricodifica(da: String, a: String) -> bool:
	var tmp := a + ".tmp.ogg"
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	var uscita: Array = []
	var cod := OS.execute("nice", ["-n", "10", ffmpeg_comando, "-y", "-hide_banner", "-loglevel", "error",
		"-i", da, "-ac", "1", "-ar", "22050", "-c:a", "libvorbis", "-q:a", "0", tmp], uscita, true)
	if cod != 0 or not FileAccess.file_exists(tmp) or FileAccess.get_file_as_bytes(tmp).size() == 0:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(a):
		DirAccess.remove_absolute(a)
	return DirAccess.rename_absolute(tmp, a) == OK

## R10I: i nomi dei brani compaiono in due posti (l'elenco `brani` e gli insiemi delle battaglie): quando la copia
## cambia nome a un file (ricodifica mp3 → ogg) si rinominano anche i riferimenti degli insiemi, altrimenti a gioco la
## musica di quella battaglia non si trova più.
static func _allinea_nomi(desc: Dictionary, rinomina: Dictionary) -> void:
	var mo = modalita(desc)
	if mo.is_empty():
		return
	for s in (mo.get("scelte", []) as Array):
		if not s is Dictionary:
			continue
		var nuovi: Array = []
		for f in (s.get("brani", []) as Array):
			nuovi.append(str(rinomina.get(str(f), str(f))))
		s["brani"] = nuovi

## Dimensione in MB di un brano: prima accanto al tavolo (`suoni/`), poi nei suoni del pack. -1 se non si trova.
static func mb_file(desc: Dictionary, cartella: String, nome: String) -> float:
	if cartella != "":
		var locale := cartella.path_join(CARTELLA).path_join(nome)
		if FileAccess.file_exists(locale):
			return float(FileAccess.get_file_as_bytes(locale).size()) / 1048576.0
	var pack := SuoniPezzi.sorgente(desc, cartella)
	var sorg := _sorgente(pack.path_join("sounds") if pack != "" else "", nome)
	if sorg != "":
		return float(FileAccess.get_file_as_bytes(sorg).size()) / 1048576.0
	return -1.0

## R10I3: IL PESO CHE CONTA, cioè il file che va NEL GIOCO: quello copiato/ricodificato accanto al tavolo (`suoni/`).
## {"mb": MB, "dove": "gioco"|"pack"|""}. Se la copia non c'è si legge l'originale del pack e lo si DICE (`dove = pack`):
## mostrare il peso dell'originale come se fosse quello del gioco era il difetto del pannello delle musiche.
static func peso_brano(desc: Dictionary, cartella: String, nome: String) -> Dictionary:
	if cartella != "" and nome != "":
		var locale := cartella.path_join(CARTELLA).path_join(nome)
		if FileAccess.file_exists(locale):
			return {"mb": float(FileAccess.get_file_as_bytes(locale).size()) / 1048576.0, "dove": "gioco"}
	var pack := SuoniPezzi.sorgente(desc, cartella)
	var sorg := _sorgente(pack.path_join("sounds") if pack != "" else "", nome)
	if sorg != "":
		return {"mb": float(FileAccess.get_file_as_bytes(sorg).size()) / 1048576.0, "dove": "pack"}
	return {"mb": -1.0, "dove": ""}

## Riga per il rapporto dell'importazione: quanti brani, per momento, con i nomi. "" se non ce ne sono.
static func riassunto(desc: Dictionary) -> String:
	var lista := brani(desc)
	if lista.is_empty():
		return ""
	var conta := {}
	for b in lista:
		if b is Dictionary:
			var m := str(b.get("momento", "sconosciuto"))
			conta[m] = int(conta.get(m, 0)) + 1
	var parti: Array = []
	for m in MOMENTI:
		if conta.has(m):
			var nomi: Array = lista.filter(func(b): return str(b.get("momento", "")) == m).map(func(b): return str(b.get("file", "")).get_basename())
			parti.append("%d %s (%s)" % [int(conta[m]), m, ", ".join(nomi)])
	return "Musiche del tavolo: %d brani — %s. Volume delle musiche %.2f." % [lista.size(), "; ".join(parti), volume(desc)]

## Riga sul peso: MB dei brani (originale e dopo la ricodifica). Usa l'ultima copia se c'è (`ultimo`).
static func riassunto_peso(desc: Dictionary, cartella: String) -> String:
	var lista := brani(desc)
	if lista.is_empty():
		return ""
	var prima := 0.0
	var dopo := 0.0
	for b in lista:
		if not b is Dictionary:
			continue
		var mb := mb_file(desc, cartella, str(b.get("file", "")))
		if mb >= 0.0:
			dopo += mb
		var sorg := _sorgente(SuoniPezzi.sorgente(desc, cartella).path_join("sounds"), str(b.get("file", "")))
		if sorg != "":
			prima += float(FileAccess.get_file_as_bytes(sorg).size()) / 1048576.0
	if prima <= 0.0:
		prima = dopo
	var riga := "Musiche del tavolo: %.1f MB (originali %.1f MB" % [dopo, prima]
	if bool((ultimo as Dictionary).get("senza_ricodifica", false)):
		riga += "; ffmpeg non disponibile: conviene ricodificarle per il Raspberry"
	else:
		riga += "; ricodificate in OGG mono 22050 Hz"
	return riga + ")."
