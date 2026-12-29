# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## CLASSIFICA degli 11 migliori con il nome (fino a 10 caratteri). Una classifica per tavolo, salvata in un file JSON
## leggibile anche dal catalogo del cabinato. Si spegne dal tavolo con desc["classifica"] = false (resta il record).
class_name ClassificaTavolo
extends RefCounted

const POSTI := 11
const LUNGHEZZA := 10
const LETTERE := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .-"
const VUOTO := "---"
const VERSIONE := 1

## Cartella usata dalle prove (vuota = cartella vera).
static var cartella_di_prova := ""

var salva := true                   # i test e le prove automatiche non toccano la classifica vera
var id := ""                        # codice del tavolo (16 hex) o nome del tavolo se il codice manca
var titolo := ""                    # nome da mostrare
var file := ""                      # cartella().path_join(id + ".json")
var versione_regole := 1            # versione delle regole del tavolo (la legge il modulo esterno)
var nome_vecchio := ""              # id ricavato dal nome: usato SOLO da _importa_cfg (il vecchio .cfg si chiama col nome)
## SEMPRE POSTI voci: [nome, punti:int, data:"AAAA-MM-GG" o "", predefinita:bool, codice:String, regole:int];
## vuota = [VUOTO, 0, "", false, "", 0]
var voci: Array = []
var _avvisato := false              # push_warning una volta sola

## Codice casuale del tavolo: 16 cifre esadecimali.
static func codice_casuale() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()

## Vero se è un codice del tavolo: esattamente 16 caratteri 0-9a-f.
static func codice_valido(c: String) -> bool:
	if c.length() != 16:
		return false
	for ch in c:
		if not "0123456789abcdef".contains(ch):
			return false
	return true

func _init(nome_tavolo: String, salva_file := true, titolo_ := "", codice_tavolo := "", versione_regole_ := 1) -> void:
	salva = salva_file
	var n := nome_tavolo.validate_filename().replace(" ", "_") if nome_tavolo != "" else ""
	nome_vecchio = n if n != "" else "tavolo"
	id = codice_tavolo if codice_valido(codice_tavolo) else nome_vecchio
	titolo = titolo_
	versione_regole = maxi(1, versione_regole_)
	file = cartella().path_join(id + ".json")
	voci = _riempi([])
	if salva:
		carica()

## Cartella delle classifiche: comune a tutti i giochi TPS del PC; in web/mobile dentro user://.
static func cartella() -> String:
	if cartella_di_prova != "":
		return cartella_di_prova
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return "user://classifiche"
	return OS.get_data_dir().path_join("TPS/classifiche")

## Aggiunge le voci vuote fino a POSTI e taglia l'eccedenza.
func _riempi(lista: Array) -> Array:
	while lista.size() < POSTI:
		lista.append([VUOTO, 0, "", false, "", 0])
	lista.resize(POSTI)
	return lista

## Riordina dal migliore, stabile: a parità il punteggio già presente resta sopra.
static func _ordina(lista: Array) -> void:
	var i := 1
	while i < lista.size():
		var v: Array = lista[i]
		var j := i - 1
		while j >= 0 and int(lista[j][1]) < int(v[1]):
			lista[j + 1] = lista[j]
			j -= 1
		lista[j + 1] = v
		i += 1

## Maiuscolo, solo caratteri di LETTERE, massimo LUNGHEZZA, senza spazi in testa e in fondo; vuoto -> VUOTO.
static func pulisci_nome(n: String) -> String:
	var s := n.to_upper()
	var out := ""
	for c in s:
		if LETTERE.contains(c):
			out += c
			if out.length() >= LUNGHEZZA:
				break
	out = out.strip_edges()
	return out if out != "" else VUOTO

## Posto in classifica di questi punti (0 = primo), -1 = fuori dai POSTI.
func posizione(punti: int) -> int:
	if punti <= 0:
		return -1
	for i in voci.size():
		if punti > int(voci[i][1]):
			return i
	return -1

func inserisci(nome: String, punti: int) -> int:
	var i := posizione(punti)
	if i < 0:
		return -1
	voci.insert(i, [pulisci_nome(nome), punti, Time.get_date_string_from_system(), false, codice_casuale(), versione_regole])
	voci.resize(POSTI)
	scrivi()
	return i

## Carica dal JSON; JSON rotto -> prova il .bak; se non c'è niente resta vuota (mai un errore che ferma il gioco).
func carica() -> void:
	if not FileAccess.file_exists(file):
		if _importa_cfg():
			scrivi()
		return
	if _leggi(file):
		return
	_leggi(file + ".bak")

func _leggi(percorso: String) -> bool:
	if not FileAccess.file_exists(percorso):
		return false
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return false
	var testo_letto := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(testo_letto) != OK:
		return false
	var dati = j.data
	if not (dati is Dictionary) or not (dati.get("voci", null) is Array):
		return false
	var nuove: Array = []
	for e in dati["voci"]:
		if not (e is Dictionary):
			continue
		var punti := int(e.get("punti", 0))
		if punti <= 0:
			continue
		var cod := str(e.get("codice", ""))
		nuove.append([pulisci_nome(str(e.get("nome", ""))), punti, str(e.get("data", "")), bool(e.get("predefinita", false)), cod if codice_valido(cod) else "", int(e.get("regole", 0))])
	_ordina(nuove)
	voci = _riempi(nuove)
	return true

## Vecchia classifica in user://classifica_<id>.cfg (ConfigFile, sezione "classifica", chiave "voci").
func _importa_cfg() -> bool:
	var vecchio := "user://classifica_%s.cfg" % nome_vecchio
	if not FileAccess.file_exists(vecchio):
		return false
	var cfg := ConfigFile.new()
	if cfg.load(vecchio) != OK:
		return false
	var v = cfg.get_value("classifica", "voci", null)
	if not (v is Array):
		return false
	var nuove: Array = []
	for e in v:
		if not (e is Array) or e.size() < 2:
			continue
		var punti := int(e[1])
		if punti <= 0:
			continue
		nuove.append([pulisci_nome(str(e[0])), punti, "", false, "", 0])
	_ordina(nuove)
	voci = _riempi(nuove)
	return true

## Salva: tmp, copia in .bak, rinomina. Solo se salva. Errore -> push_warning una volta.
func scrivi() -> void:
	if not salva:
		return
	var dir_glob := ProjectSettings.globalize_path(cartella())
	var err := DirAccess.make_dir_recursive_absolute(dir_glob)
	if err != OK and err != ERR_ALREADY_EXISTS:
		_avvisa("cartella non creata: %s" % cartella())
		return
	var elenco: Array = []
	for v in voci:
		elenco.append({"nome": str(v[0]), "punti": int(v[1]), "data": str(v[2]), "predefinita": bool(v[3]), "codice": str(v[4]), "regole": int(v[5])})
	var programma := ""
	if OS.has_feature("template"):
		programma = OS.get_executable_path().get_file().get_basename()
	var dati := {"versione": VERSIONE, "id": id, "titolo": titolo, "programma": programma, "regole": versione_regole, "voci": elenco}
	var f := FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if f == null:
		_avvisa("classifica non scrivibile: %s" % file)
		return
	f.store_string(JSON.stringify(dati, "\t"))
	f.close()
	if FileAccess.file_exists(file):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(file), ProjectSettings.globalize_path(file + ".bak"))
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(file + ".tmp"), ProjectSettings.globalize_path(file)) != OK:
		_avvisa("classifica non rinominata: %s" % file)

func _avvisa(testo: String) -> void:
	if _avvisato:
		return
	_avvisato = true
	push_warning(testo)

## Predefinite: valgono SOLO se non c'è nessuna voce con punti > 0. Lista di [nome, punti].
func importa_predefinite(lista: Array) -> void:
	for v in voci:
		if int(v[1]) > 0:
			return
	var nuove: Array = []
	for e in lista:
		if not (e is Array) or e.size() < 2:
			continue
		var punti := int(e[1])
		if punti <= 0:
			continue
		nuove.append([pulisci_nome(str(e[0])), punti, "", true, "", 0])
	_ordina(nuove)
	voci = _riempi(nuove)
	scrivi()

## Le prime n voci [nome, punti] (anche vuote).
func primi(n: int) -> Array:
	var out: Array = []
	for i in mini(n, voci.size()):
		out.append([str(voci[i][0]), int(voci[i][1])])
	return out

## Una riga per voce fino all'ultima con punti > 0, minimo 10 righe.
func testo() -> String:
	var ultima := 9
	for i in voci.size():
		if int(voci[i][1]) > 0:
			ultima = maxi(ultima, i)
	var righe := PackedStringArray()
	for i in mini(ultima + 1, voci.size()):
		var p := int(voci[i][1])
		righe.append("%2d.  %s   %s" % [i + 1, str(voci[i][0]).rpad(LUNGHEZZA), RegoleBase.formatta(p) if p > 0 else "-"])
	return "\n".join(righe)
