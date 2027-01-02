# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## ESPORTAZIONE (Pinball Editor 2D v0.20, Fase 8): dal tavolo dell'editor al GIOCO VERO, con il motore vero.
## Il tavolo (e le sue musiche) va dentro il gioco in res://gioco/ (il gioco lo carica da solo, motore/main.gd), poi
## Godot esporta con i preset del progetto. Accanto al gioco: i file legali (closed source) e il registro licenze.
## "conferma_utente"); chiavi, keystore e ID della pubblicità MAI nel progetto; sui telefoni solo pubblicità di prova.
class_name Esportazione

const DatiAndroid := preload("res://addons/themelooh_pinball_studio/motore/dati_android.gd")
const LetturaCottura := preload("res://addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd")
const ConsegnaGioco := preload("res://addons/themelooh_pinball_studio/editor/consegna_gioco.gd")
const GrandezzaImmagini := preload("res://addons/themelooh_pinball_studio/editor/grandezza_immagini.gd")
const PIATTAFORME := {
	"linux": {"nome": "PC (Linux)", "preset": "Linux x86_64", "est": ".x86_64"},
	"windows": {"nome": "PC (Windows)", "preset": "Windows x86_64", "est": ".exe"},
	"pi": {"nome": "Raspberry Pi 4 (Linux ARM64)", "preset": "Linux ARM64 (Raspberry Pi 4)", "est": ".arm64"},
	"android": {"nome": "APK Android di PROVA (senza pubblicità)", "preset": "Android (prova telefono)", "est": ".apk"},
	"godot": {"nome": "PROGETTO GODOT completo (da aprire e modificare in Godot)", "preset": "", "est": ""},
	"web": {"nome": "Browser (itch.io)", "preset": "Web", "est": ".html"},
}
## Cartelle del motore che NON vanno nel progetto Godot esportato (prove, attrezzi, cache, prove locali).
const FUORI_DAL_PROGETTO := [".godot", ".git", "tests", "tools", "gioco", "build", "foto"]
const FILE_LEGALI := ["LICENSE", "EULA.md", "COPYRIGHT.md", "THIRD_PARTY_LICENSES.md"]
## Testi legali messi accanto ai giochi esportati con ESPORTA (build di prova e progetto Godot): modelli in questa cartella.
const CARTELLA_MODELLI_LEGALI := "res://addons/themelooh_pinball_studio/licenze_giochi"

# ---------------------------------------------------------------- MODELLI DI ESPORTAZIONE di Godot (v0.26.1)
## Servono per creare i giochi (Linux, Windows, Raspberry Pi, Android). Si scaricano UNA volta dal rilascio ufficiale
## di Godot (controllo SHA-512) e si installano dove Godot li cerca; si tengono solo i file usati dall'editor.
const URL_GODOT := "https://github.com/godotengine/godot/releases/download/%s/"
const MODELLI_USATI := ["linux_release.x86_64", "linux_release.arm64", "windows_release_x86_64.exe", "android_debug.apk", "android_release.apk", "version.txt"]

static func versione_godot() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d.%s" % [v["major"], v["minor"], v["patch"], v["status"]]

static func cartella_modelli() -> String:
	# Linux ~/.local/share/godot, Windows %APPDATA%/Godot, macOS ~/Library/Application Support/Godot
	return OS.get_data_dir().path_join("godot" if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] else "Godot").path_join("export_templates").path_join(versione_godot())

static func modelli_presenti(dir := "") -> bool:
	var d := dir if dir != "" else cartella_modelli()
	for f in ["linux_release.x86_64", "windows_release_x86_64.exe", "linux_release.arm64"]:
		if not FileAccess.file_exists(d.path_join(f)):
			return false
	return true

static func nome_tpz() -> String:
	var v := Engine.get_version_info()
	return "Godot_v%d.%d.%d-%s_export_templates.tpz" % [v["major"], v["minor"], v["patch"], v["status"]]

static func url_rilascio_godot() -> String:
	var v := Engine.get_version_info()
	return URL_GODOT % ("%d.%d.%d-%s" % [v["major"], v["minor"], v["patch"], v["status"]])

## Installa i modelli dal file .tpz scaricato (controlla l'SHA-512 se `somme` è dato). Ritorna {ok, messaggio}.
static func installa_modelli(tpz: String, somme := "", dest_prova := "") -> Dictionary:
	if somme != "":
		var atteso := ""
		for r in somme.split("\n"):
			if r.strip_edges().ends_with(nome_tpz()):
				atteso = r.split(" ")[0].strip_edges()
		var calcolato := _sha512_file(tpz)
		if atteso == "" or calcolato != atteso:
			return {"ok": false, "messaggio": "Il file scaricato non corrisponde a quello ufficiale di Godot (controllo SHA-512): riprova"}
	var z := ZIPReader.new()
	if z.open(tpz) != OK:
		return {"ok": false, "messaggio": "Non riesco ad aprire i modelli scaricati"}
	var dest := dest_prova if dest_prova != "" else cartella_modelli()
	DirAccess.make_dir_recursive_absolute(dest)
	var n := 0
	for f in z.get_files():
		var nome := f.get_file()
		if nome in MODELLI_USATI:
			var fa := FileAccess.open(dest.path_join(nome), FileAccess.WRITE)
			if fa != null:
				fa.store_buffer(z.read_file(f))
				fa.close()
				n += 1
	z.close()
	if OS.get_name() != "Windows":
		for f in ["linux_release.x86_64", "linux_release.arm64"]:
			OS.execute("chmod", ["+x", dest.path_join(f)])
	return {"ok": modelli_presenti(dest), "messaggio": "Modelli di esportazione installati (%d file) in %s" % [n, dest] if modelli_presenti(dest) else "Installazione incompleta"}

static func _sha512_file(f: String) -> String:
	# SHA-512 senza caricare tutto il file in memoria (il .tpz pesa più di 1 GB)
	var out: Array = []
	if OS.get_name() == "Windows":
		OS.execute("certutil", ["-hashfile", f, "SHA512"], out, true)
		var righe := "\n".join(out).split("\n")
		return righe[1].strip_edges().replace(" ", "").to_lower() if righe.size() > 1 else ""
	OS.execute("sha512sum", [f], out, true)
	return "\n".join(out).split(" ")[0].strip_edges()

## R8F (05/12/2026): I SUONI E LE MUSICHE DEL TAVOLO DENTRO IL GIOCO ESPORTATO. Il gioco li cerca in
## `<cartella del file del tavolo>/suoni/` (motore/main.gd: `cartella_suoni`), quindi vanno copiati in `gioco/suoni/`
## della cartella che si esporta: SOLO i file elencati in `desc["suoni_pezzi"]` e `desc["musiche"]` (non tutta la
## cartella `suoni/`, non i file estranei), presi da `<cartella del tavolo>/suoni/`. Vale per OGNI piattaforma e per
## OGNI tavolo (D-029); un tavolo senza suoni del tavolo non copia niente e l'esportazione resta identica a prima.
## Il valore nel tavolo è il percorso che il gioco usa (`suoni.path_join(valore)`): il file di partenza si cerca in
## `suoni/` col suo nome, il file di arrivo si mette in `gioco/suoni/` con lo STESSO valore, così il gioco lo trova.
## Ritorna {"attesi": quanti file servono, "file": copiati, "mb": MB copiati, "mancanti": [valori senza file]}.
static func copia_suoni_tavolo(desc: Dictionary, cartella_tavolo: String, cartella_gioco: String) -> Dictionary:
	var out := {"attesi": 0, "file": 0, "mb": 0.0, "mancanti": []}
	var usati := SuoniPezzi.file_usati(desc)
	for f in MusichePezzi.file_usati(desc):
		usati[f] = int(usati.get(f, 0)) + 1
	out["attesi"] = usati.size()
	if usati.is_empty() or cartella_tavolo == "" or cartella_gioco == "":
		return out
	var da_cartella := cartella_tavolo.path_join(SuoniPezzi.CARTELLA)
	var a_cartella := cartella_gioco.path_join(SuoniPezzi.CARTELLA)
	for rel in usati:
		var valore := str(rel)
		var da := da_cartella.path_join(valore.get_file())
		var a := a_cartella.path_join(valore)
		if not FileAccess.file_exists(da):
			out["mancanti"].append(valore)
			continue
		DirAccess.make_dir_recursive_absolute(a.get_base_dir())
		if DirAccess.copy_absolute(da, a) != OK:
			out["mancanti"].append(valore)
			continue
		out["file"] = int(out["file"]) + 1
		out["mb"] = float(out["mb"]) + float(FileAccess.get_file_as_bytes(a).size()) / 1048576.0
	return out

## Pezzo di frase per il messaggio dell'esportazione: quanti suoni/musiche del tavolo sono entrati nel gioco (e quali
## file non si sono trovati). "" per un tavolo senza suoni del tavolo (messaggio identico a prima, R8F).
static func riga_suoni_tavolo(r: Dictionary) -> String:
	if int(r.get("attesi", 0)) == 0:
		return ""
	var manc: Array = r.get("mancanti", []) if r.get("mancanti") is Array else []
	var riga := ", con %d suoni/musiche del tavolo (%.1f MB)" % [int(r.get("file", 0)), float(r.get("mb", 0.0))]
	if not manc.is_empty():
		riga += "; %d file del tavolo NON trovati in suoni/: %s" % [manc.size(), ", ".join(manc.slice(0, 6))]
	return riga

static func cartella_gioco() -> String:
	return ProjectSettings.globalize_path("res://gioco")

## Nome del file del gioco (senza spazi né caratteri strani).
static func nome_file(p: ProgettoEditor) -> String:
	var n := str(p.desc.get("titolo", p.desc.get("nome", "tavolo"))).strip_edges().to_lower().validate_filename().replace(" ", "_")
	return n if n != "" else "tavolo"

## E2 (19/12/2026): LA COTTURA E IL PACK VIAGGIANO COL TAVOLO. Copia in `<cartella_gioco>/cottura/` e
## `<cartella_gioco>/pack/` SOLO i file che il gioco legge davvero (elenco ricavato dai lettori: Play2DDati,
## Play2DFonteTPS, ScriptTavoloVPX, TavoloVPX, vista_2d):
##  - cottura: play2d.json, fondo.png, sopra.png, palla.png, atlas.png + atlas_N.png contigue, distanza.bin,
##    editor2d.json, pacchetto.json, i file citati in play2d.json (trasparenza.file, distanza_opaca, plastica_piu/meno,
##    velo, velati[].file, parti[].fotogrammi[].prof.file), eventuali user/ e scripts/ della cottura;
##  - pack: script.vbs, table.json, pacchetto.json, parts/, collections/, images/, sounds/, user/, scripts/;
##  - vpx_immagini (se fuori dal pack): la sua cartella in `immagini_pack/`;
##  - vpx_fisica: il file, in `cottura/` (di solito editor2d.json).
## Poi riscrive in `d` (la copia del tavolo che va nel gioco) i percorsi RELATIVI alla cartella del tavolo esportato:
## «cottura», «pack», «pack/images» (o «immagini_pack»), «cottura/<file>». Le chiavi il cui file non esiste si
## tolgono (un percorso assoluto del PC in un gioco esportato non servirebbe a niente). Il tavolo del progetto
## nell'editor NON si tocca: i percorsi assoluti restano lì.
## Ritorna {file, mb, cottura, pack, immagini, mancanti}.
const CARTELLA_COTTURA_ESPORTA := "cottura"
const CARTELLA_PACK_ESPORTA := "pack"
const CARTELLA_IMMAGINI_ESPORTA := "immagini_pack"
const FILE_COTTURA_ESPORTA := ["play2d.json", "fondo.png", "sopra.png", "palla.png", "distanza.bin", "editor2d.json", "pacchetto.json"]
const FILE_PACK_ESPORTA := ["script.vbs", "script.gd", "table.json", "pacchetto.json"]
const CARTELLE_PACK_ESPORTA := ["parts", "collections", "images", "sounds", "user", "scripts"]
const CARTELLE_COTTURA_ESPORTA := ["user", "scripts", "scene", "stati"]
const MAX_PAGINE_ATLANTE_ESPORTA := 64

static func _assoluto(p: String) -> String:
	if p.begins_with("res://") or p.begins_with("user://"):
		return ProjectSettings.globalize_path(p)
	return p

static func _mb_di_file(percorso: String) -> float:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return 0.0
	var n := f.get_length()
	f.close()
	return float(n) / 1048576.0

static func _copia_file_conta(da: String, a: String, out: Dictionary) -> bool:
	if not FileAccess.file_exists(da):
		return false
	DirAccess.make_dir_recursive_absolute(_assoluto(a).get_base_dir())
	if DirAccess.copy_absolute(_assoluto(da), _assoluto(a)) != OK:
		return false
	out["file"] = int(out["file"]) + 1
	out["mb"] = float(out["mb"]) + _mb_di_file(da)
	return true

static func _copia_cartella_conta(da: String, a: String, out: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(da):
		return
	for f in DirAccess.get_files_at(da):
		if str(f).ends_with(".tmp"):
			continue
		_copia_file_conta(da.path_join(f), a.path_join(f), out)
	for sub in DirAccess.get_directories_at(da):
		_copia_cartella_conta(da.path_join(sub), a.path_join(sub), out)

## 27/12/2026: testo di uno script VBS: UTF-8 se i byte sono UTF-8 validi, altrimenti ASCII, senza errori.
static func _testo_vbs(percorso: String) -> String:
	if not FileAccess.file_exists(percorso):
		return ""
	var b := FileAccess.get_file_as_bytes(percorso)
	var s := b.get_string_from_utf8()
	if s.to_utf8_buffer() == b:
		return s
	return b.get_string_from_ascii()

## MP20: tipi di pezzo che nel gioco 2D sono foto (le loro immagini originali non si aprono mai).
const TIPI_PARTI_3D_ESPORTA := ["primitive", "surface", "ramp", "rubber", "flipper", "bumper", "gate", "spinner", "trigger", "kicker", "plunger", "hittarget"]
## Elenchi di table.json che non sono «citazioni» di immagini.
const CHIAVI_ELENCHI_TAVOLO_ESPORTA := ["parts", "materials", "collections", "images", "sounds"]

static func _testi_di(v, fuori: Array) -> void:
	if v is String:
		fuori.append((v as String).to_lower())
	elif v is Dictionary:
		for k in v:
			_testi_di((v as Dictionary)[k], fuori)
	elif v is Array:
		for x in v:
			_testi_di(x, fuori)

## Testi tra virgolette di uno script, col carattere (non spazio) prima e dopo.
static func _virgolette_script(testo: String) -> Array:
	var res: Array = []
	var continuazione := ""
	for riga0 in testo.replace("\r", "").split("\n"):
		var riga := str(riga0)
		var n := riga.length()
		var i := 0
		var attesa := continuazione
		while i < n:
			var c := riga[i]
			if c == "'":
				break
			if c == "R" or c == "r":
				if i + 3 <= n and riga.substr(i, 3).to_lower() == "rem":
					var dopo_rem := i + 3
					if dopo_rem == n or riga[dopo_rem] == " " or riga[dopo_rem] == "\t":
						var b := i - 1
						while b >= 0 and (riga[b] == " " or riga[b] == "\t"):
							b -= 1
						if b < 0 or riga[b] == ":":
							break
			if c == "\"":
				var q := ""
				var j := i + 1
				var chiusa := false
				while j < n:
					if riga[j] == "\"":
						if j + 1 < n and riga[j + 1] == "\"":
							q += "\""
							j += 2
							continue
						chiusa = true
						break
					q += riga[j]
					j += 1
				if not chiusa:
					j = n
				var prima := ""
				var k := i - 1
				while k >= 0 and (riga[k] == " " or riga[k] == "\t"):
					k -= 1
				if k >= 0:
					prima = riga[k]
				elif attesa != "":
					prima = attesa
				var dopo := ""
				if chiusa:
					var m := j + 1
					while m < n and (riga[m] == " " or riga[m] == "\t"):
						m += 1
					if m < n:
						dopo = riga[m]
				res.append({"q": q, "prima": prima, "dopo": dopo})
				attesa = ""
				i = j + (1 if chiusa else 0)
			else:
				i += 1
		continuazione = ""
		var cod := riga.substr(0, mini(i, n)).rstrip(" \t")
		if cod.ends_with("_"):
			var p := cod.length() - 2
			while p >= 0 and (cod[p] == " " or cod[p] == "\t"):
				p -= 1
			if p >= 0:
				continuazione = cod[p]
	return res

## Testi tra virgolette di uno script GDScript (script.gd), col carattere (non spazio) prima e dopo. Ogni testo fra
## virgolette trovato riga per riga con "((?:[^"\\]|\\.)*)", anche nei commenti (in GDScript sono #, nel dubbio resta).
static func _virgolette_gd(testo: String) -> Array:
	var res: Array = []
	var re := RegEx.new()
	if re.compile("\"((?:[^\"\\\\]|\\\\.)*)\"") != OK:
		return res
	for riga0 in testo.replace("\r", "").split("\n"):
		var riga := str(riga0)
		var n := riga.length()
		for m in re.search_all(riga):
			var i := m.get_start()
			var j := m.get_end() - 1
			var prima := ""
			var k := i - 1
			while k >= 0 and (riga[k] == " " or riga[k] == "\t"):
				k -= 1
			if k >= 0:
				prima = riga[k]
			var dopo := ""
			var z := j + 1
			while z < n and (riga[z] == " " or riga[z] == "\t"):
				z += 1
			if z < n:
				dopo = riga[z]
			res.append({"q": m.get_string(1), "prima": prima, "dopo": dopo})
	return res

## Il testo dello script del pack dove cercare i nomi: script.gd se c'è (motore in GDScript), altrimenti script.vbs, più i
## file dello stesso tipo in scripts/. {"esiste": c'è uno script, "gd": è script.gd, "testo": String, "leggibile": bool}.
static func _testo_script_pack(pack: String) -> Dictionary:
	var gd := pack.path_join("script.gd")
	if FileAccess.file_exists(gd):
		var fg := FileAccess.open(gd, FileAccess.READ)
		if fg == null:
			return {"esiste": true, "gd": true, "testo": "", "leggibile": false}
		var tg := fg.get_as_text()
		fg.close()
		var dir_gd := pack.path_join("scripts")
		if DirAccess.dir_exists_absolute(dir_gd):
			var altri_gd: Array = Array(DirAccess.get_files_at(dir_gd))
			altri_gd.sort()
			for f in altri_gd:
				if str(f).get_extension().to_lower() == "gd":
					var fa := FileAccess.open(dir_gd.path_join(str(f)), FileAccess.READ)
					if fa != null:
						tg += "\n" + fa.get_as_text()
						fa.close()
		return {"esiste": true, "gd": true, "testo": tg, "leggibile": true}
	var vbs := pack.path_join("script.vbs")
	if not FileAccess.file_exists(vbs):
		return {"esiste": false, "gd": false, "testo": "", "leggibile": true}
	var fw := FileAccess.open(vbs, FileAccess.READ)
	if fw == null:
		return {"esiste": true, "gd": false, "testo": "", "leggibile": false}
	fw.close()
	var tv := _testo_vbs(vbs)
	var dir_sc := pack.path_join("scripts")
	if DirAccess.dir_exists_absolute(dir_sc):
		var altri: Array = Array(DirAccess.get_files_at(dir_sc))
		altri.sort()
		for f in altri:
			if str(f).get_extension().to_lower() == "vbs":
				tv += "\n" + _testo_vbs(dir_sc.path_join(str(f)))
	return {"esiste": true, "gd": false, "testo": tv, "leggibile": true}

## GD5: modello di nome da un testo GDScript col segnaposto ("tuono_%d" -> "tuono_*", "%02d" compreso). Vuoto se
## il testo non ha segnaposto %d/%s/%f, se contiene già * o ?, o se è fatto solo del segnaposto ("%s").
static func _modello_segnaposto(testo: String) -> String:
	if testo.find("%") < 0 or testo.find("*") >= 0 or testo.find("?") >= 0:
		return ""
	var re := RegEx.new()
	if re.compile("%[0-9]*[dsf]") != OK or re.search(testo) == null:
		return ""
	var pat := re.sub(testo, "*", true).to_lower()
	return "" if pat == "*" else pat

## MP20: lo script nomina il nome (uguale, o col pezzo tra virgolette attaccato a & o + ; in GDScript anche %).
static func _script_nomina(virg: Array, nome: String, gd := false) -> bool:
	for v in virg:
		var q := str((v as Dictionary)["q"])
		if q == "":
			continue
		if q == nome:
			return true
		if gd:
			var pat := _modello_segnaposto(q)
			if pat != "" and nome.to_lower().matchn(pat):
				return true
		var dopo := str((v as Dictionary)["dopo"])
		if (dopo == "&" or dopo == "+" or dopo == "%") and nome.begins_with(q):
			return true
		var prima := str((v as Dictionary)["prima"])
		if (prima == "&" or prima == "+" or prima == "%") and nome.ends_with(q):
			return true
	return false

## MP20 (28/12/2026): immagini del pack che nel gioco non servono: nome minuscolo -> motivo. Si tolgono SOLO se le cita
## almeno un pezzo 3D (i cui originali sono già foto), nessun altro pezzo/tavola/collezioni, e lo script non le nomina.
## Nel dubbio resta; se script.vbs c'è ma non si legge, o un JSON non si legge, non si toglie niente.
static func immagini_inutili(pack: String) -> Dictionary:
	var out := {}
	var dir_img := pack.path_join("images")
	if not DirAccess.dir_exists_absolute(dir_img):
		return out
	var nomi: Array = []
	for f in DirAccess.get_files_at(dir_img):
		var n := str(f)
		if n.ends_with(".tmp"):
			continue
		var b := n.get_basename().to_lower()
		if not nomi.has(b):
			nomi.append(b)
	var candidati := {}
	var esclusi := {}
	var dir_parti := pack.path_join("parts")
	if DirAccess.dir_exists_absolute(dir_parti):
		for f in DirAccess.get_files_at(dir_parti):
			if str(f).get_extension().to_lower() != "json":
				continue
			var x = JSON.parse_string(FileAccess.get_file_as_string(dir_parti.path_join(str(f))))
			if not (x is Dictionary):
				return {}
			var d: Dictionary = x
			var t := str(d.get("$type", "")).to_lower()
			var testi: Array = []
			_testi_di(d, testi)
			if TIPI_PARTI_3D_ESPORTA.has(t):
				for s in testi:
					candidati[str(s)] = true
			else:
				for s in testi:
					esclusi[str(s)] = true
	var ft := pack.path_join("table.json")
	if FileAccess.file_exists(ft):
		var xt = JSON.parse_string(FileAccess.get_file_as_string(ft))
		if not (xt is Dictionary):
			return {}
		var resto := {}
		for k in (xt as Dictionary):
			if not CHIAVI_ELENCHI_TAVOLO_ESPORTA.has(str(k)):
				resto[k] = (xt as Dictionary)[k]
		var testi_t: Array = []
		_testi_di(resto, testi_t)
		for s in testi_t:
			esclusi[str(s)] = true
	var dir_col := pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dir_col):
		for f in DirAccess.get_files_at(dir_col):
			if str(f).get_extension().to_lower() != "json":
				continue
			var xc = JSON.parse_string(FileAccess.get_file_as_string(dir_col.path_join(str(f))))
			if not (xc is Dictionary):
				return {}
			var testi_c: Array = []
			_testi_di(xc, testi_c)
			for s in testi_c:
				esclusi[str(s)] = true
	var sc := _testo_script_pack(pack)
	if not bool(sc["leggibile"]):
		return {}
	var virg: Array = []
	if sc["gd"]:
		virg = _virgolette_gd(str(sc["testo"]).to_lower())
	elif str(sc["testo"]) != "":
		virg = _virgolette_script(str(sc["testo"]).to_lower())
	for b in nomi:
		var nome := str(b)
		if not candidati.has(nome) or esclusi.has(nome):
			continue
		if _script_nomina(virg, nome, bool(sc["gd"])):
			continue
		out[nome] = "citata solo da pezzi 3D e mai dallo script"
	return out

static func _copia_immagini_conta(da: String, a: String, inutili: Dictionary, tolte: Dictionary, out: Dictionary) -> float:
	var mb := 0.0
	for f in DirAccess.get_files_at(da):
		var nomef := str(f)
		if nomef.ends_with(".tmp"):
			continue
		var base := nomef.get_basename().to_lower()
		if inutili.has(base):
			tolte[base] = true
			mb += _mb_di_file(da.path_join(nomef))
			continue
		_copia_file_conta(da.path_join(nomef), a.path_join(nomef), out)
	for sub in DirAccess.get_directories_at(da):
		mb += _copia_immagini_conta(da.path_join(sub), a.path_join(sub), inutili, tolte, out)
	return mb

## MP20: copia images/ del pack saltando le immagini inutili (file vero e .json) e ne conta numero e MB.
static func _copia_immagini_pack(src_pack: String, dst_pack: String, out: Dictionary) -> void:
	var src_dir := src_pack.path_join("images")
	if not DirAccess.dir_exists_absolute(src_dir):
		return
	var inutili := immagini_inutili(src_pack)
	var tolte := {}
	var mb := _copia_immagini_conta(src_dir, dst_pack.path_join("images"), inutili, tolte, out)
	var nomi: Array = tolte.keys()
	nomi.sort()
	out["immagini_tolte"] = int(out.get("immagini_tolte", 0)) + nomi.size()
	out["immagini_tolte_mb"] = float(out.get("immagini_tolte_mb", 0.0)) + mb
	var elenco: Array = out.get("immagini_tolte_nomi", [])
	elenco.append_array(nomi)
	out["immagini_tolte_nomi"] = elenco

## Un suono del pack: se «tps» e il nome e' un rumore meccanico si mette quello di TPS (col suo .json aggiornato),
## altrimenti si copia identico col suo .json.
static func _copia_un_suono(src_dir: String, dst_dir: String, nomef: String, tps: bool, sm, out: Dictionary) -> void:
	var base := nomef.get_basename()
	if tps:
		var mecc: String = sm.per_nome(base)
		if mecc != "":
			_copia_file_conta(mecc, dst_dir.path_join(base + ".wav"), out)
			var js := {}
			var jf := src_dir.path_join(base + ".json")
			if FileAccess.file_exists(jf):
				var x = JSON.parse_string(_testo_vbs(jf))
				if x is Dictionary:
					js = x
			js["volume_offset"] = 0
			js["import_path"] = base + ".wav"
			DirAccess.make_dir_recursive_absolute(_assoluto(dst_dir))
			var f := FileAccess.open(dst_dir.path_join(base + ".json"), FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(js, " "))
				f.close()
			return
	_copia_file_conta(src_dir.path_join(nomef), dst_dir.path_join(nomef), out)
	var jf2 := src_dir.path_join(base + ".json")
	if FileAccess.file_exists(jf2):
		_copia_file_conta(jf2, dst_dir.path_join(base + ".json"), out)

## Suoni del pack nell'esportazione (27/12/2026): si copiano solo quelli che lo script nomina, e con «tps» i rumori
## meccanici sono quelli di TPS. Senza script.vbs nel pack si copia tutto come prima.
static func _copia_suoni_pack(src_pack: String, dst_pack: String, tps: bool, out: Dictionary) -> void:
	if not out.has("suoni_non_usati"):
		out["suoni_non_usati"] = 0
	var src_dir := src_pack.path_join("sounds")
	if not DirAccess.dir_exists_absolute(src_dir):
		return
	var dst_dir := dst_pack.path_join("sounds")
	var sm = load("res://addons/themelooh_pinball_studio/motore/suoni_meccanici.gd")
	var suoni: Array = []
	var nomi: Array = []
	for f in DirAccess.get_files_at(src_dir):
		var nomef := str(f)
		var ext := nomef.get_extension().to_lower()
		if ext != "wav" and ext != "mp3" and ext != "ogg":
			continue
		suoni.append(nomef)
		nomi.append(nomef.get_basename().to_lower())
	suoni.sort()
	var sc := _testo_script_pack(src_pack)
	var c_script := bool(sc["esiste"])
	var nominati := {}
	var testi_gd: Array = []
	if c_script:
		var testo := str(sc["testo"])
		if sc["gd"]:
			# GDScript: i commenti sono # e i testi hanno \", quindi si danno a nominati come «PlaySound "nome"»
			var righe: Array = []
			for v in _virgolette_gd(testo):
				var q := str((v as Dictionary)["q"])
				if q != "":
					righe.append("PlaySound \"" + q + "\"")
					testi_gd.append(q)
			testo = "\n".join(righe)
		nominati = sm.nominati(testo, nomi)
		# GD5: i testi col segnaposto ("tuono_%d" % n) nominano tutti i suoni che corrispondono al modello
		for t in testi_gd:
			var pat := _modello_segnaposto(str(t))
			if pat == "":
				continue
			for nome in nomi:
				if str(nome).matchn(pat):
					nominati[str(nome)] = true
	for nomef in suoni:
		if c_script and not nominati.has(str(nomef).get_basename().to_lower()):
			out["suoni_non_usati"] = int(out["suoni_non_usati"]) + 1
			continue
		_copia_un_suono(src_dir, dst_dir, str(nomef), tps, sm, out)

## Nome relativo sicuro (niente percorsi assoluti né «..» usciti dalla cartella della cottura).
static func _rel_sicura(rel: String) -> bool:
	var r := rel.strip_edges().replace("\\", "/")
	if r == "" or r.is_absolute_path() or r.begins_with("res://") or r.begins_with("user://"):
		return false
	for pezzo in r.split("/"):
		if pezzo == "..":
			return false
	return true

static func copia_cottura_e_pack(d: Dictionary, cartella_tavolo: String, cartella_gioco: String, browser := false) -> Dictionary:
	var out := {"file": 0, "mb": 0.0, "cottura": false, "pack": false, "immagini": false, "mancanti": [], "immagini_tolte": 0, "immagini_tolte_mb": 0.0, "immagini_tolte_nomi": []}
	if cartella_gioco == "":
		return out
	var src_cot := PercorsiVPX.percorso_vpx(d, "vpx_cottura", cartella_tavolo)
	var src_pack := PercorsiVPX.percorso_vpx(d, "vpx_pack", cartella_tavolo)
	var src_img := PercorsiVPX.percorso_vpx(d, "vpx_immagini", cartella_tavolo)
	var src_fis := PercorsiVPX.percorso_vpx(d, "vpx_fisica", cartella_tavolo)
	var cot_ok := src_cot != "" and DirAccess.dir_exists_absolute(src_cot)
	var pack_ok := src_pack != "" and DirAccess.dir_exists_absolute(src_pack)
	var dst_cot := cartella_gioco.path_join(CARTELLA_COTTURA_ESPORTA)
	var dst_pack := cartella_gioco.path_join(CARTELLA_PACK_ESPORTA)
	if cot_ok:
		var elenco := {}
		for f in FILE_COTTURA_ESPORTA:
			elenco[f] = true
		var p_json := src_cot.path_join("play2d.json")
		var js = JSON.parse_string(FileAccess.get_file_as_string(p_json)) if FileAccess.file_exists(p_json) else null
		if js is Dictionary:
			var j: Dictionary = js
			# pagine di atlante contigue da atlas.png (stessa regola di Play2DDati)
			for k in MAX_PAGINE_ATLANTE_ESPORTA:
				var n := "atlas.png" if k == 0 else "atlas_%d.png" % k
				if not FileAccess.file_exists(src_cot.path_join(n)):
					break
				elenco[n] = true
			# mappa di trasparenza, plastiche e velo (play2d.json «trasparenza»)
			if j.get("trasparenza") is Dictionary:
				var tj: Dictionary = j["trasparenza"]
				elenco[str(tj.get("file", "trasparenza.bin"))] = true
				elenco[str(tj.get("distanza_opaca", "distanza_opaca.bin"))] = true
				if str(tj.get("plastica_piu", "")) != "":
					elenco[str(tj["plastica_piu"])] = true
				if str(tj.get("plastica_meno", "")) != "":
					elenco[str(tj["plastica_meno"])] = true
				if tj.has("velo"):
					elenco[str(tj.get("velo", "velo.bin"))] = true
			# copie velate dei flasher (velati[].file)
			for jv in (j.get("velati", []) if j.get("velati") is Array else []):
				if jv is Dictionary and str((jv as Dictionary).get("file", "")) != "":
					elenco[str((jv as Dictionary)["file"])] = true
			# mappe di profondità delle pose (parti[].fotogrammi[].prof.file)
			for jp in (j.get("parti", []) if j.get("parti") is Array else []):
				if not jp is Dictionary:
					continue
				for jf in ((jp as Dictionary).get("fotogrammi", []) if (jp as Dictionary).get("fotogrammi") is Array else []):
					if jf is Dictionary and jf.get("prof") is Dictionary:
						var pf := str((jf["prof"] as Dictionary).get("file", ""))
						if pf != "":
							elenco[pf] = true
		# sfondo e LED della cottura sono facoltativi: se ci sono vanno nel gioco
		for fac in ["sfondo.png", "led.json", "scene.json", "stati.json"] + (["menu.json"] if browser else []):
			if FileAccess.file_exists(src_cot.path_join(fac)):
				elenco[fac] = true
		for rel in elenco:
			var r := str(rel)
			if not _rel_sicura(r):
				continue
			if not _copia_file_conta(src_cot.path_join(r), dst_cot.path_join(r), out):
				out["mancanti"].append(r)
		for sub in CARTELLE_COTTURA_ESPORTA + (["crediti"] if browser else []):      # menu e crediti nuovi: solo browser
			_copia_cartella_conta(src_cot.path_join(sub), dst_cot.path_join(sub), out)
		out["cottura"] = true
	if pack_ok:
		for f in FILE_PACK_ESPORTA:
			_copia_file_conta(src_pack.path_join(f), dst_pack.path_join(f), out)
		for sub in CARTELLE_PACK_ESPORTA:
			if sub == "sounds":
				_copia_suoni_pack(src_pack, dst_pack, str(d.get("suoni_meccanici", "")) == "tps", out)
			elif sub == "images":
				_copia_immagini_pack(src_pack, dst_pack, out)
			else:
				_copia_cartella_conta(src_pack.path_join(sub), dst_pack.path_join(sub), out)
		out["pack"] = true
		d.erase("suoni_meccanici")
	# vpx_fisica: file singolo (di solito editor2d.json della cottura)
	var fis_dest := ""
	if src_fis != "" and FileAccess.file_exists(src_fis):
		if cot_ok and src_fis.simplify_path() == src_cot.path_join("editor2d.json").simplify_path():
			fis_dest = CARTELLA_COTTURA_ESPORTA + "/editor2d.json"
		elif cot_ok and src_fis.simplify_path().begins_with(src_cot.simplify_path().path_join("")):
			var rel_f := src_fis.simplify_path().substr(src_cot.simplify_path().length()).trim_prefix("/")
			if _rel_sicura(rel_f) and _copia_file_conta(src_fis, dst_cot.path_join(rel_f), out):
				fis_dest = CARTELLA_COTTURA_ESPORTA + "/" + rel_f
		if fis_dest == "":
			var bn := src_fis.get_file()
			if _copia_file_conta(src_fis, dst_cot.path_join(bn), out):
				fis_dest = CARTELLA_COTTURA_ESPORTA + "/" + bn
	# chiavi del tavolo esportato: percorsi relativi a gioco/; se il file non c'è la chiave si toglie
	if bool(out["cottura"]):
		d["vpx_cottura"] = CARTELLA_COTTURA_ESPORTA
	else:
		d.erase("vpx_cottura")
	if bool(out["pack"]):
		d["vpx_pack"] = CARTELLA_PACK_ESPORTA
	else:
		d.erase("vpx_pack")
	if d.has("vpx_immagini"):
		if src_img != "" and DirAccess.dir_exists_absolute(src_img):
			if pack_ok and src_img.simplify_path() == src_pack.path_join("images").simplify_path() \
					and DirAccess.dir_exists_absolute(src_pack.path_join("images")):
				d["vpx_immagini"] = CARTELLA_PACK_ESPORTA + "/images"
				out["immagini"] = true
			else:
				_copia_cartella_conta(src_img, cartella_gioco.path_join(CARTELLA_IMMAGINI_ESPORTA), out)
				d["vpx_immagini"] = CARTELLA_IMMAGINI_ESPORTA
				out["immagini"] = true
		else:
			d.erase("vpx_immagini")
	if d.has("vpx_fisica"):
		if fis_dest != "":
			d["vpx_fisica"] = fis_dest
		else:
			d.erase("vpx_fisica")
	_alleggerisci_cottura(d, dst_cot.path_join("editor2d.json"), out)
	return out

## 28/12/2026: nel gioco esportato editor2d.json non porta i dati pesanti che il gioco non legge (urti_tutti,
## urti): con il motore VPX (vpx_motore Dictionary) le forme d'urto le legge il motore; senza motore servono e il file
## copiato resta com'è. Il file di partenza nella cartella del tavolo non si tocca: qui si riscrive solo la copia.
static func _alleggerisci_cottura(d: Dictionary, file: String, out: Dictionary) -> void:
	if not FileAccess.file_exists(file):
		return
	if not (d.get("vpx_motore") is Dictionary):
		return
	var js = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (js is Dictionary):
		out["mancanti"].append(file.get_file())
		return
	var dati: Dictionary = js
	for k in LetturaCottura.PESANTI:
		dati.erase(k)
	var prima := _mb_di_file(file)
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		out["mancanti"].append(file.get_file())
		return
	f.store_string(JSON.stringify(dati, "", false, true))
	f.close()
	out["mb"] = maxf(0.0, float(out["mb"]) - maxf(0.0, prima - _mb_di_file(file)))

## Pezzo di frase per il messaggio dell'esportazione: cosa è stato copiato di cottura e pack. "" se niente.
static func riga_cottura_pack(r: Dictionary) -> String:
	if not bool(r.get("cottura", false)) and not bool(r.get("pack", false)):
		return ""
	var manc: Array = r.get("mancanti", []) if r.get("mancanti") is Array else []
	var s := ", con cottura e pack nel gioco (%d file, %.1f MB)" % [int(r.get("file", 0)), float(r.get("mb", 0.0))]
	if not manc.is_empty():
		s += "; non trovati nella cottura: " + ", ".join(manc.slice(0, 6))
	return s + GrandezzaImmagini.riga(r.get("grandezza", {}))

## R14A (MEM-003, 07/12/2026): riempie la cartella del GIOCO (res://gioco) con il TAVOLO IN BINARIO, le musiche e i
## suoni del tavolo. È la parte dell'esportazione che decide che cosa finisce dentro il pacchetto; sta da sola perché la
## prova del pacchetto (tests/test_pacchetto.gd) la usa senza compilare niente, e perché la compilazione di un Rilascio
## ufficiale fa la stessa cosa con il tavolo del sorgente (rilascio.gd).
## Ritorna {ok, messaggio, cartella, su, cottura_pack} (su = esito della copia dei suoni/musiche del tavolo).
static func prepara_gioco(p: ProgettoEditor, in_cartella := "", browser := false) -> Dictionary:
	var gioco := in_cartella if in_cartella != "" else cartella_gioco()
	_svuota(gioco)
	DirAccess.make_dir_recursive_absolute(gioco.path_join("musica"))
	var d := p.desc.duplicate(false)
	d.erase("cartella_musica")
	d.erase("tiri_riferimento")
	# EX4 (28/12/2026): le regole e le luci del tavolo scritte in file FUORI da res:// viaggiano dentro il gioco: si
	# copiano accanto al tavolo esportato e il tavolo esportato le nomina in res://gioco/. d è una copia di p.desc: il
	# tavolo aperto resta com'è (il suo percorso assoluto sul disco dell'autore non cambia).
	var esterni := {}
	for chiave in ["regole", "luci"]:
		var percorso := str(d.get(chiave, ""))
		if percorso == "" or percorso.begins_with("res://"):
			continue
		var nome_tavolo := percorso.get_file()
		if esterni.has(nome_tavolo) and esterni[nome_tavolo] != percorso:
			return {"ok": false, "messaggio": "I file delle regole e delle luci del tavolo sono diversi ma hanno lo stesso nome (%s): rinominane uno" % nome_tavolo}
		esterni[nome_tavolo] = percorso
		if not FileAccess.file_exists(percorso):
			return {"ok": false, "messaggio": "Il file delle %s del tavolo non c'è: %s" % [chiave, percorso]}
		if DirAccess.copy_absolute(percorso, gioco.path_join(nome_tavolo)) != OK:
			return {"ok": false, "messaggio": "Non riesco a copiare nel gioco il file delle %s del tavolo: %s" % [chiave, percorso]}
		d[chiave] = "res://gioco/" + nome_tavolo
	# E2: cottura e pack nel gioco (file usati davvero) e percorsi relativi nel tavolo esportato
	var cp := copia_cottura_e_pack(d, p.cartella, gioco, browser)
	# 01/01/2027: profilo «grandezza delle immagini» del progetto: si riduce solo la copia nel gioco, mai la cottura
	if bool(cp.get("cottura", false)):
		var gi := GrandezzaImmagini.riduci(gioco.path_join(CARTELLA_COTTURA_ESPORTA), GrandezzaImmagini.leggi(p.cartella))
		if not bool(gi["ok"]):
			return {"ok": false, "messaggio": "Non riesco a ridurre le immagini del gioco: %s" % gi["errore"]}
		cp["grandezza"] = gi
	# R14A: nel pacchetto il tavolo è BINARIO: all'avvio il gioco lo legge a pezzi, senza il picco di memoria del testo
	if FileTavolo.salva_binario(d, gioco.path_join(FileTavolo.NOME_BINARIO)) != OK:
		return {"ok": false, "messaggio": "Non riesco a preparare il tavolo per il gioco"}
	var mus := p.cartella.path_join("musica")
	if DirAccess.dir_exists_absolute(mus):
		for f in DirAccess.get_files_at(mus):
			DirAccess.copy_absolute(mus.path_join(f), gioco.path_join("musica").path_join(f))
	# R8F (05/12): i SUONI e le MUSICHE DEL TAVOLO (quelli elencati nel tavolo, non tutta la cartella suoni/) dentro il
	# gioco: il gioco li cerca in gioco/suoni/ accanto al file del tavolo, anche dentro il pacchetto esportato
	return {"ok": true, "cartella": gioco, "su": copia_suoni_tavolo(d, p.cartella, gioco), "cottura_pack": cp}

## Esporta (bloccante: da chiamare in un thread dall'editor). Ritorna {ok, messaggio, file, testo_ripreso}.
static func esporta(p: ProgettoEditor, piattaforma: String, conferma_utente := false) -> Dictionary:
	if piattaforma not in ["linux", "windows", "pi"] or p.cartella == "":
		return _esporta_gioco(p, piattaforma, conferma_utente)
	var tit := ConsegnaGioco.titolo_scelto(p.cartella)
	var aveva_t := p.desc.has("titolo")
	var vecchio_t = p.desc.get("titolo")
	var aveva_n := p.desc.has("nome")
	var vecchio_n = p.desc.get("nome")
	if tit != "":
		p.desc["titolo"] = tit
		p.desc["nome"] = tit
	var r: Dictionary = _esporta_gioco(p, piattaforma, conferma_utente)
	if tit != "":
		if aveva_t:
			p.desc["titolo"] = vecchio_t
		else:
			p.desc.erase("titolo")
		if aveva_n:
			p.desc["nome"] = vecchio_n
		else:
			p.desc.erase("nome")
	if not bool(r.get("ok", false)):
		return r
	var titolo := tit if tit != "" else str(p.desc.get("titolo", p.desc.get("nome", "tavolo"))).strip_edges()
	var file_gioco := str(r.get("file", ""))
	var c: Dictionary = ConsegnaGioco.consegna(p.cartella, file_gioco, piattaforma, titolo, p.desc)
	if not bool(c.get("ok", false)):
		return {"ok": false, "messaggio": "Gioco esportato ma non consegnato: %s. Il gioco è rimasto in %s" % [str(c.get("messaggio", "")), file_gioco.get_base_dir()], "file": file_gioco, "testo_crediti": str(c.get("testo_crediti", ""))}
	r["messaggio"] = str(r.get("messaggio", "")) + " Cartella: " + str(c.get("messaggio", ""))
	r["file"] = str(c.get("file", ""))
	r["testo_ripreso"] = bool(c.get("testo_ripreso", false))
	r["testo_crediti"] = str(c.get("testo_crediti", ""))
	return r

## Esporta il gioco (corpo di sempre). Ritorna {ok, messaggio, file}.
## COLORE DEL GIOCO PER IL CABINATO (W11): accanto al gioco Linux esportato scrive `cabinato.json` con il nome del
## tavolo e i colori del suo menu (col_a -> "colore", col_b -> "colore2"), cosi' l'interfaccia del cabinato puo'
## colorarsi come il tavolo. Come si spegne: togliere i colori dal menu del tavolo (senza col_a non scrive niente).
## Prova: tests/test_colore_cabinato.gd. Problema e rimedio: se il file c'e' gia' ed e' un JSON valido si cambiano
## solo "colore" e "colore2" e si tengono tutte le altre chiavi (nome compreso); se il JSON e' rotto si riscrive.
static func scrivi_cabinato(desc: Dictionary, titolo: String, cartella: String) -> bool:
	var m = desc.get("menu", {})
	if not (m is Dictionary):
		return false
	var ca = m.get("col_a")
	if not (ca is Color):
		return false
	var percorso := cartella.path_join("cabinato.json")
	var dati := {"nome": titolo}
	if FileAccess.file_exists(percorso):
		var g := JSON.new()
		if g.parse(FileAccess.get_file_as_string(percorso)) == OK and g.data is Dictionary:
			dati = g.data
	dati["colore"] = "#" + (ca as Color).to_html(false)
	var cb = m.get("col_b")
	if cb is Color:
		dati["colore2"] = "#" + (cb as Color).to_html(false)
	else:
		dati.erase("colore2")
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(dati, "\t"))
	f.close()
	return true

static func _esporta_gioco(p: ProgettoEditor, piattaforma: String, conferma_utente := false) -> Dictionary:
	if not PIATTAFORME.has(piattaforma):
		return {"ok": false, "messaggio": "Piattaforma sconosciuta: " + piattaforma}
	if piattaforma == "android" and not conferma_utente:
		return {"ok": false, "messaggio": "L'APK si crea solo con la conferma dell'utente"}
	if p.cartella == "":
		return {"ok": false, "messaggio": "Salva prima il tavolo: il gioco va nella sua cartella «esportati»"}
	if piattaforma == "godot":
		return esporta_progetto(p)
	var pf: Dictionary = PIATTAFORME[piattaforma]
	# 1) il tavolo e le musiche dentro il gioco (R14A: il tavolo in BINARIO dentro il pacchetto)
	var pg := prepara_gioco(p, "", piattaforma == "web")
	if not pg.get("ok", false):
		_togli_cartella(cartella_gioco())
		return pg
	var gioco: String = pg["cartella"]
	var su: Dictionary = pg["su"]
	# Android e browser: lì res:// non è una cartella vera, quindi i dati del tavolo viaggiano in un unico archivio ZIP
	if piattaforma in ["android", "web"]:
		var nomi: Array = []
		var dg := DirAccess.open(gioco)
		if dg == null:
			return {"ok": false, "messaggio": "Cartella del gioco non trovata: " + gioco}
		for f in dg.get_files():
			nomi.append(f)
		for sub in dg.get_directories():
			nomi.append(sub)
		var quanti := DatiAndroid.impacchetta(gioco, nomi, gioco.path_join(DatiAndroid.ARCHIVIO))
		if quanti <= 0:
			return {"ok": false, "messaggio": "Archivio dei dati del tavolo NON riuscito (%d file)" % quanti}
		_svuota(gioco, [DatiAndroid.ARCHIVIO])
		if not FileAccess.file_exists(gioco.path_join(DatiAndroid.ARCHIVIO)):
			return {"ok": false, "messaggio": "L'archivio dei dati del tavolo non è rimasto nella cartella del gioco"}
	# 2) esportazione con Godot
	var esportati := p.cartella.path_join("esportati")
	var in_corso := esportati.path_join("linux_in_corso")
	var out_dir := esportati.path_join(piattaforma)
	if piattaforma == "linux":
		if DirAccess.dir_exists_absolute(in_corso):
			_svuota(in_corso)
		DirAccess.make_dir_recursive_absolute(in_corso)
		out_dir = in_corso
	else:
		DirAccess.make_dir_recursive_absolute(out_dir)
	var out := out_dir.path_join(nome_file(p) + str(pf["est"]))
	if piattaforma == "web":
		out = out_dir.path_join("index.html")
	if FileAccess.file_exists(out):
		DirAccess.remove_absolute(out)
	var uscita: Array = []
	var cod := 0
	var crash := 0
	var el := {}
	var cantiere := ProjectSettings.globalize_path("user://cantiere_esportazione")
	if piattaforma == "linux":
		# elenco dei file del gioco e cantiere (progetto Godot con solo quei file): si esporta dal cantiere
		el = ElencoGioco.calcola(p.desc)
		var manc: Array = el.get("mancanti", [])
		if not manc.is_empty():
			_togli_cartella(in_corso)
			_svuota(gioco)
			DirAccess.remove_absolute(gioco)
			return {"ok": false, "messaggio": "Esportazione fermata: mancano file del gioco: " + ", ".join(PackedStringArray(manc.slice(0, 6)))}
		if DirAccess.dir_exists_absolute(cantiere):
			_svuota(cantiere)
		var cr: Dictionary = ElencoGioco.cantiere(el["file"], cantiere)
		if not cr.get("ok", false):
			_togli_cartella(in_corso)
			_svuota(gioco)
			DirAccess.remove_absolute(gioco)
			if DirAccess.dir_exists_absolute(cantiere):
				_svuota(cantiere)
				DirAccess.remove_absolute(cantiere)
			return {"ok": false, "messaggio": "Esportazione fermata: cantiere non pronto: " + str(cr.get("messaggio", ""))}
		if FILO_DISEGNO_SEPARATO:
			var prg := cantiere.path_join("project.godot")
			var ft := FileAccess.open(prg, FileAccess.READ)
			var testo_prg := ""
			if ft != null:
				testo_prg = ft.get_as_text()
				ft.close()
			var scrittura_ok := false
			if testo_prg != "":
				var fw := FileAccess.open(prg, FileAccess.WRITE)
				if fw != null:
					fw.store_string(con_filo_disegno(testo_prg))
					fw.close()
					scrittura_ok = true
			if not scrittura_ok:
				push_warning("F18: filo di disegno separato non impostato")
		var nel_cantiere := cantiere.path_join("gioco")
		if DirAccess.rename_absolute(gioco, nel_cantiere) != OK:
			if not _copia_cartella(gioco, nel_cantiere):
				_togli_cartella(in_corso)
				_svuota(gioco)
				DirAccess.remove_absolute(gioco)
				if DirAccess.dir_exists_absolute(cantiere):
					_svuota(cantiere)
					DirAccess.remove_absolute(cantiere)
				return {"ok": false, "messaggio": "Esportazione fermata: copia dei dati del tavolo non riuscita"}
			_svuota(gioco)
			DirAccess.remove_absolute(gioco)
		# importazione e poi esportazione dal cantiere (MP27: se Godot va in crash si pulisce e si riprova)
		var passo := func() -> Dictionary:
			var usc_imp: Array = []
			var c_imp := OS.execute(OS.get_executable_path(), ["--headless", "--path", cantiere, "--import"], usc_imp, true)
			if c_imp < 0 or c_imp >= 128:
				return {"cod": c_imp, "uscita": usc_imp}
			var usc_esp: Array = []
			var c_esp := OS.execute(OS.get_executable_path(), ["--headless", "--path", cantiere, "--export-release", str(pf["preset"]), out], usc_esp, true)
			return {"cod": c_esp, "uscita": usc_esp}
		var pulisci := func() -> void:
			var gd := cantiere.path_join(".godot")
			if DirAccess.dir_exists_absolute(gd):
				_svuota(gd)
				DirAccess.remove_absolute(gd)
			if FileAccess.file_exists(out):
				DirAccess.remove_absolute(out)
		var rr: Dictionary = _con_ripresa(passo, pulisci)
		cod = int(rr.get("cod", 0))
		uscita = rr.get("uscita", [])
		crash = int(rr.get("crash", 0))
		# il cantiere e la cartella gioco nel progetto non si lasciano in giro
		_svuota(cantiere)
		DirAccess.remove_absolute(cantiere)
		if DirAccess.dir_exists_absolute(gioco):
			_svuota(gioco)
			DirAccess.remove_absolute(gioco)
	else:
		cod = OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--export-release" if piattaforma != "android" else "--export-debug", str(pf["preset"]), out], uscita, true)
		_svuota(gioco)
		DirAccess.remove_absolute(gioco)
	if not FileAccess.file_exists(out):
		if piattaforma == "linux":
			_togli_cartella(in_corso)
		var testo := "\n".join(uscita)
		var perche := "mancano i «modelli di esportazione» di Godot per questa piattaforma" if testo.contains("template") else "vedi il Diario"
		var msg := "Esportazione NON riuscita (%s, codice %d)" % [perche, cod]
		if crash >= 3:
			msg += " Godot si è fermato %d volte: riprova" % crash
		return {"ok": false, "messaggio": msg, "dettagli": testo.right(1500)}
	# controllo del pacchetto (Linux): dentro solo i file dell'elenco
	if piattaforma == "linux":
		var c := ElencoGioco.controlla(out, el["file"])
		if bool(c.get("illeggibile", false)):
			_togli_cartella(in_corso)
			return {"ok": false, "messaggio": "Esportazione fermata: il pacchetto non si legge"}
		var est: Array = c.get("estranei", [])
		var ass: Array = c.get("assenti", [])
		if not est.is_empty() or not ass.is_empty():
			_togli_cartella(in_corso)
			return {"ok": false, "messaggio": "Esportazione fermata: nel gioco ci sono file non previsti: %s / mancano: %s" % [", ".join(PackedStringArray(est.slice(0, 6))), ", ".join(PackedStringArray(ass.slice(0, 6)))]}
		# il gioco nuovo prende il posto di quello vecchio solo ora (quello vecchio va nel cestino)
		var vecchia := esportati.path_join("linux")
		if not _sostituisci(in_corso, vecchia):
			return {"ok": false, "messaggio": "Il gioco nuovo è pronto in esportati/linux_in_corso, ma non riesco a mettere da parte quello vecchio"}
		out = vecchia.path_join(out.get_file())
		out_dir = vecchia
	# 3) file legali (closed source) col NOME DEL TAVOLO al posto di quello del modello, e registro licenze
	var titolo := str(p.desc.get("titolo", p.desc.get("nome", "tavolo"))).strip_edges()
	var legali_mancanti: Array = []
	for f in FILE_LEGALI:
		var src := ProjectSettings.globalize_path(CARTELLA_MODELLI_LEGALI).path_join(f)
		if FileAccess.file_exists(src):
			var testo := FileAccess.get_file_as_string(src).replace("{TITOLO}", titolo.to_upper()).replace("{Titolo}", titolo.capitalize())
			var fw := FileAccess.open(out_dir.path_join(f), FileAccess.WRITE)
			if fw != null:
				fw.store_string(testo)
				fw.close()
			else:
				legali_mancanti.append(f)
		else:
			legali_mancanti.append(f)
	if piattaforma == "linux":
		scrivi_cabinato(p.desc, titolo, out_dir)
	var lg := FileAccess.open(out_dir.path_join("LEGGIMI_ESPORTAZIONE.md"), FileAccess.WRITE)
	if lg != null:
		var leg := ("# %s – gioco esportato da TheMelooh Pinball Studio (%s)\n\n" % [titolo.capitalize(), Time.get_date_string_from_system()]
			+ "- Gioco: `%s` (%s). Si avvia con un doppio clic (su Linux: renderlo eseguibile).\n" % [out.get_file(), pf["nome"]]
			+ "- Testi legali accanto al gioco: presi dai modelli della cartella `licenze_giochi` dell'editor (con il nome del tavolo): **rileggerli prima di pubblicare**.\n"
			+ "- `THIRD_PARTY_LICENSES.md`: licenze di terzi del motore e dei suoni (da controllare che siano quelli usati).\n"
			+ "- `%s`: fonte di ogni immagine e musica del tavolo.\n" % ProgettoEditor.FILE_REGISTRO
			+ "- Il tavolo è DENTRO il pacchetto in formato binario (`gioco/tavolo.tavolo.bin`): le stesse misure del progetto, salvate in modo compatto perché il gioco si avvii con poca memoria (conta sui telefoni e sul Raspberry). Per riaprirlo e modificarlo serve il tavolo in testo, che si ottiene con ESPORTA → «PROGETTO GODOT completo».\n"
			+ "- Questa è una BUILD DI PROVA: per distribuire il pinball usa il Rilascio ufficiale (sorgente pubblico). Niente pubblicità, chiavi o ID dentro.\n")
		var cp: Dictionary = pg.get("cottura_pack", {})
		var tolte_nomi: Array = cp.get("immagini_tolte_nomi", []) if cp.get("immagini_tolte_nomi") is Array else []
		if int(cp.get("immagini_tolte", 0)) > 0:
			leg += "\n## Immagini non incluse\n\n"
			leg += "%d immagini (%.1f MB) del pack non sono state copiate: nel gioco 2D i pezzi 3D sono già foto, quindi le loro immagini originali non si aprono mai.\n" % [int(cp["immagini_tolte"]), float(cp.get("immagini_tolte_mb", 0.0))]
			leg += "Si toglie un'immagine solo se la citano esclusivamente pezzi 3D, nessun altro pezzo/tavola/collezioni e nessuno script; nel dubbio resta.\n\n"
			leg += ", ".join(PackedStringArray(tolte_nomi)) + "\n"
		lg.store_string(leg)
		lg.close()
	p.esegui({"comando": "registro_licenze"}, "editor")
	var reg := p.cartella.path_join(ProgettoEditor.FILE_REGISTRO)
	if FileAccess.file_exists(reg):
		DirAccess.copy_absolute(reg, out_dir.path_join(ProgettoEditor.FILE_REGISTRO))
	var mb := 0.0
	if piattaforma == "web":
		# Nel browser il gioco è fatto di più file (index.html, .js, .wasm, .pck): il peso è la somma di tutti
		var dw := DirAccess.open(out_dir)
		if dw != null:
			for f in dw.get_files():
				mb += float(FileAccess.open(out_dir.path_join(f), FileAccess.READ).get_length()) / 1048576.0
	else:
		mb = float(FileAccess.open(out, FileAccess.READ).get_length()) / 1048576.0
	var frase := "Gioco %s pronto: %s (%.0f MB)%s%s" % [pf["nome"], out.get_file(), mb, riga_suoni_tavolo(su), riga_cottura_pack(pg.get("cottura_pack", {}))]
	if piattaforma == "linux":
		frase += ", %d file dell'elenco" % (el.get("file", []) as Array).size()
	if legali_mancanti.is_empty():
		frase += ", con i file legali e il registro licenze"
	else:
		frase += ", ATTENZIONE: mancano i testi legali %s (il registro licenze c'è)" % ", ".join(PackedStringArray(legali_mancanti))
	if crash > 0:
		frase += " (Godot si era fermato, ho riprovato: riuscita)"
	return {"ok": true, "messaggio": frase, "file": out}

## 02/01/2027: la cartella di un'esportazione già presente che verrebbe sostituita, oppure "" se non c'è
## o è vuota. Per godot è esportati/progetto_godot/<nome>, per le altre PINBALL_PRONTI/<destinazione>. Non tocca nulla.
static func verra_sostituito(p: ProgettoEditor, piattaforma: String) -> String:
	if p.cartella == "":
		return ""
	var dir := p.cartella.path_join("esportati").path_join("progetto_godot").path_join(nome_file(p)) if piattaforma == "godot" else ConsegnaGioco.destinazione(nome_file(p), piattaforma)
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var dw := DirAccess.open(dir)
	if dw == null:
		return ""
	if dw.get_files().size() > 0 or dw.get_directories().size() > 0:
		return dir
	return ""

## PROGETTO GODOT 4.7 completo e indipendente: motore, grafica, menu, il tavolo in res://gioco/tavolo.tavolo (testo
## leggibile), le immagini come file PNG in res://gioco/immagini/, le musiche, i file legali e un LEGGIMI in italiano.
## Si apre con Godot (Importa → project.godot) e si gioca con F5. Nessuna chiave, nessuna pubblicità.
static func esporta_progetto(p: ProgettoEditor, cartella_out := "") -> Dictionary:
	var titolo := str(p.desc.get("titolo", p.desc.get("nome", "tavolo"))).strip_edges()
	var out := cartella_out if cartella_out != "" else p.cartella.path_join("esportati").path_join("progetto_godot").path_join(nome_file(p))
	if DirAccess.dir_exists_absolute(out):
		_svuota(out, [".git"])             # (solo la copia esportata prima: si rifà da capo; la cronologia git resta)
	DirAccess.make_dir_recursive_absolute(out)
	var sorgente := ProjectSettings.globalize_path("res://")
	_copia_cartella(sorgente, out, true)
	# il tavolo, con le immagini anche come file PNG
	var gioco := out.path_join("gioco")
	DirAccess.make_dir_recursive_absolute(gioco.path_join("immagini"))
	DirAccess.make_dir_recursive_absolute(gioco.path_join("musica"))
	var d := p.desc.duplicate(true)
	d.erase("cartella_musica")
	d.erase("tiri_riferimento")
	d.erase("editor_livelli")
	# E2 (19/12/2026): cottura e pack nel gioco esportato (solo i file usati) e percorsi RELATIVI nel tavolo esportato;
	# il tavolo del progetto nell'editor resta con i suoi percorsi, come prima
	var cp := copia_cottura_e_pack(d, p.cartella, gioco)
	var n_img := 0
	if d.get("immagini") is Dictionary:
		for nome in d["immagini"]:
			var fw := FileAccess.open(gioco.path_join("immagini").path_join(str(nome) + ".png"), FileAccess.WRITE)
			if fw != null:
				fw.store_buffer(Marshalls.base64_to_raw(str(d["immagini"][nome])))
				fw.close()
				n_img += 1
	if FileTavolo.salva(d, gioco.path_join("tavolo.tavolo")) != OK:
		return {"ok": false, "messaggio": "Non riesco a scrivere il tavolo nel progetto Godot"}
	var mus := p.cartella.path_join("musica")
	if DirAccess.dir_exists_absolute(mus):
		for f in DirAccess.get_files_at(mus):
			DirAccess.copy_absolute(mus.path_join(f), gioco.path_join("musica").path_join(f))
	# R8F (05/12): anche nel PROGETTO Godot (e quindi nel sorgente del Rilascio ufficiale, che si compila da qui) i suoni
	# e le musiche del tavolo elencati nel tavolo stanno in gioco/suoni/, esattamente dove il gioco li cerca
	var su := copia_suoni_tavolo(d, p.cartella, gioco)
	# nome del progetto = nome del tavolo
	var pg := out.path_join("project.godot")
	var testo := FileAccess.get_file_as_string(pg)
	testo = testo.replace('config/name="TheMelooh Pinball Studio"', 'config/name="%s"' % titolo.capitalize().replace('"', ""))
	var fp := FileAccess.open(pg, FileAccess.WRITE)
	if fp != null:
		fp.store_string(testo)
		fp.close()
	# file legali col nome del tavolo e registro licenze
	for f in FILE_LEGALI:
		var src := ProjectSettings.globalize_path(CARTELLA_MODELLI_LEGALI).path_join(f)
		if FileAccess.file_exists(src):
			var tl := FileAccess.get_file_as_string(src).replace("{TITOLO}", titolo.to_upper()).replace("{Titolo}", titolo.capitalize())
			var fl := FileAccess.open(out.path_join(f), FileAccess.WRITE)
			if fl != null:
				fl.store_string(tl)
				fl.close()
	p.esegui({"comando": "registro_licenze"}, "editor")
	var reg := p.cartella.path_join(ProgettoEditor.FILE_REGISTRO)
	if FileAccess.file_exists(reg):
		DirAccess.copy_absolute(reg, out.path_join(ProgettoEditor.FILE_REGISTRO))
	var lg := FileAccess.open(out.path_join("LEGGIMI_GODOT.md"), FileAccess.WRITE)
	if lg != null:
		lg.store_string(LEGGIMI_GODOT.replace("{TITOLO}", titolo.capitalize()).replace("{DATA}", Time.get_date_string_from_system()))
		lg.close()
	return {"ok": true, "messaggio": "Progetto Godot pronto (%d immagini come PNG)%s%s: cartella «esportati/progetto_godot/%s». Aprilo in Godot con «Apri in Godot» o da Godot → Importa → project.godot" % [n_img, riga_suoni_tavolo(su), riga_cottura_pack(cp), nome_file(p)], "file": out, "cottura_pack": cp}

## Copia ricorsiva (senza le cartelle di FUORI_DAL_PROGETTO al primo livello e senza i file .tmp).
## Ritorna falso se una cartella non si crea o una copia non riesce (continua comunque con gli altri file).
static func _copia_cartella(da: String, a: String, radice := false) -> bool:
	var riuscita := true
	if DirAccess.make_dir_recursive_absolute(a) != OK:
		riuscita = false
	for f in DirAccess.get_files_at(da):
		if not f.ends_with(".tmp"):
			if DirAccess.copy_absolute(da.path_join(f), a.path_join(f)) != OK:
				riuscita = false
	for sub in DirAccess.get_directories_at(da):
		if radice and sub in FUORI_DAL_PROGETTO:
			continue
		if not _copia_cartella(da.path_join(sub), a.path_join(sub)):
			riuscita = false
	return riuscita

const LEGGIMI_GODOT := """# {TITOLO} – progetto Godot (esportato da TheMelooh Pinball Studio il {DATA})

Questa cartella è un **progetto Godot 4.7 completo**: si apre, si modifica e si esporta come qualunque gioco Godot.

## Aprire
1. Avvia **Godot 4.7.2** (scaricabile gratis da https://godotengine.org).
2. **Importa** → scegli il file `project.godot` di questa cartella → Apri.
3. Premi **F5** (▶ in alto a destra): parte il gioco con il tuo tavolo.

## Dove sta cosa
| Cosa | Dove | Come si modifica |
|---|---|---|
| Il TAVOLO (posizione e misure di ogni pezzo, missioni, luci, suoni, colori) | `gioco/tavolo.tavolo` | è un file di TESTO: si apre in Godot (doppio clic) o con un editor di testo. Misure in millimetri. |
| Le immagini dei pezzi e del fondo | `gioco/immagini/*.png` | ridipingi o sostituisci il PNG (stesso nome): il gioco usa il file nuovo. |
| Le musiche | `gioco/musica/` | sostituisci i file (stesso nome). |
| Fisica (pallina, palette, rampe, urti) | `motore/tavolo_fisico.gd`, `motore/pallina.gd` | codice GDScript. |
| Regole, punti, missioni a mattoncini | `motore/regole_base.gd`, `motore/mattoncini.gd` | codice GDScript. |
| Disegno del tavolo e luci | `grafica/vista_2d.gd`, `grafica/pittore_pezzi.gd`, `grafica/regia_luci_2d.gd` | codice GDScript. |
| Tabellone e menu | `interfaccia/hud.gd`, `interfaccia/menu.gd`, `interfaccia/menu_comune.gd` | codice GDScript. |
| Scena principale | `scenes/main.tscn` (script `motore/main.gd`) | |

Il tavolo si può anche **riaprire nel TheMelooh Pinball Studio**: `gioco/tavolo.tavolo` è lo stesso formato dei progetti
dell'editor (copialo in una cartella `NOME.pinproj/` dentro `progetti/`).

## Esportare il gioco da Godot
Progetto → Esporta: ci sono già i profili Linux, Raspberry Pi 4 e Android di prova. Per Android servono i modelli di
esportazione di Godot. **Chiavi, keystore e ID della pubblicità non sono qui e non vanno messi qui.**

## Prima di pubblicare
- Testi legali: presi dai modelli della cartella `licenze_giochi` dell'editor: rileggerli prima di pubblicare.
- `LICENZE_GRAFICA_E_MUSICA.md`: da dove viene ogni immagine e musica.
- `THIRD_PARTY_LICENSES.md`: licenze del motore Godot e dei suoni.
"""

## F18 (01/01/2027): il gioco Linux disegna su un filo separato, come il RenderThread di VUPIICS: il primo core calcola il fotogramma
## dopo mentre l'altro parla con la scheda grafica. Solo nel gioco Linux esportato: editor, browser e Android restano come prima.
## Spento il 02/01/2027: un gioco si e' chiuso mentre si apriva il menu (FATAL cowdata.h, nel filo del disegno).
## Per riaccenderlo: FILO_DISEGNO_SEPARATO = true e riesportare, oppure avviare il gioco con --render-thread separate.
## Prova: tests/test_filo_disegno.tscn. Problemi: chi legge lo schermo o i tempi della GPU a ogni fotogramma annulla il guadagno.
const FILO_DISEGNO_SEPARATO := false
static func con_filo_disegno(testo: String) -> String:
	var riga := "driver/threads/thread_model=2"
	var righe: PackedStringArray = testo.split("\n")
	var trovata_sezione := false
	for r in righe:
		if r.strip_edges() == "[rendering]":
			trovata_sezione = true
			break
	if not trovata_sezione:
		return testo + "\n[rendering]\n\n" + riga + "\n"
	var c_e := false
	for r in righe:
		if r.begins_with("driver/threads/thread_model="):
			c_e = true
			break
	var fuori: PackedStringArray = PackedStringArray()
	var messa := false
	for r in righe:
		if r.begins_with("driver/threads/thread_model="):
			if not messa:
				fuori.append(riga)
				messa = true
			continue
		fuori.append(r)
		if not c_e and not messa and r.strip_edges() == "[rendering]":
			fuori.append(riga)
			messa = true
	return "\n".join(fuori)

## Svuota e toglie una cartella (se c'è): per la pulizia delle cartelle di lavoro.
static func _togli_cartella(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		_svuota(dir)
		DirAccess.remove_absolute(dir)

## Mette al posto della cartella `vecchia` quella `nuova` appena preparata: se `vecchia` contiene qualcosa va nel
## cestino (se il cestino non riesce non si cancella niente e ritorna falso); se è vuota si toglie; poi si rinomina.
static func _sostituisci(nuova: String, vecchia: String) -> bool:
	if DirAccess.dir_exists_absolute(vecchia):
		var da := DirAccess.open(vecchia)
		var vuota := false
		if da != null:
			da.include_hidden = true
			vuota = da.get_files().is_empty() and da.get_directories().is_empty()
		if vuota:
			DirAccess.remove_absolute(vecchia)
		elif OS.move_to_trash(vecchia) != OK:
			return false
	return DirAccess.rename_absolute(nuova, vecchia) == OK

## MP27: Godot 4.7.2 a volte va in crash (segfault, codice <0 o >=128) mentre importa o esporta; con gli stessi dati
## la volta dopo riesce. Si chiama `pulisci` e si riprova, al massimo `volte` giri in tutto. Un errore normale
## (codice 1-127) NON si riprova. Rende l'ultimo esito più "crash": quanti crash sono capitati.
static func _con_ripresa(passo: Callable, pulisci: Callable, volte := 3) -> Dictionary:
	var r := {"cod": 0, "uscita": []}
	var crash := 0
	for giro in range(volte):
		r = passo.call()
		var cod := int(r.get("cod", 0))
		if not (cod < 0 or cod >= 128):
			break
		crash += 1
		pulisci.call()
		if giro + 1 >= volte:
			break
	var res: Dictionary = (r as Dictionary).duplicate()
	res["crash"] = crash
	return res

static func _svuota(dir: String, tieni: Array = []) -> void:
	# v0.26: anche file e cartelle NASCOSTI (es. .git di un rilascio precedente), tranne quelli in `tieni`
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	for sub in da.get_directories():
		if sub in tieni:
			continue
		_svuota(dir.path_join(sub))
		DirAccess.remove_absolute(dir.path_join(sub))
	for f in da.get_files():
		if not f in tieni:
			DirAccess.remove_absolute(dir.path_join(f))
