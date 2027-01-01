# SPDX-License-Identifier: GPL-3.0-or-later
## 01/01/2027: prova della lettura dei crediti (menu.gd, funzioni statiche _testo_crediti, _utf8_valido, _ha_file_crediti,
## _txt_in_piu): UTF-8 con accenti, BOM, UTF-16, ANSI, a capo di Windows, file vuoto, solo #, cartella assente, riga lunga,
## parentesi quadre, .txt in più. Cartelle finte sotto OS.get_cache_dir().
## 02/01/2027: si lancia come scena (tests/prova_lettura_crediti.tscn): con --script gli autoload (Parametri) non ci sono e
## interfaccia/menu.gd non si compila.
extends Node

const MENU := "res://addons/themelooh_pinball_studio/interfaccia/menu.gd"

var M
var base := ""
var ok := 0
var tot := 0

func _controlla(nome: String, uguale: bool) -> void:
	tot += 1
	if uguale:
		ok += 1
	else:
		print("FALLITO: " + nome)

func _scrivi(percorso: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()

func _ready() -> void:
	M = load(MENU)
	base = OS.get_cache_dir().path_join("prova_crediti_tps")
	DirAccess.make_dir_recursive_absolute(base.path_join("CREDITI_E_LICENZE"))
	DirAccess.make_dir_recursive_absolute(base.path_join("altra"))
	var d := base.path_join("CREDITI_E_LICENZE")
	# 1) UTF-8 con accenti
	_scrivi(d.path_join("CREDITI.txt"), "Perché è così\n".to_utf8_buffer())
	_controlla("utf8", M._testo_crediti(d.path_join("CREDITI.txt")) == "Perché è così")
	# 2) UTF-8 con BOM
	var bom := PackedByteArray([0xEF, 0xBB, 0xBF])
	_scrivi(d.path_join("bom.txt"), bom + "Città à\n".to_utf8_buffer())
	_controlla("bom", M._testo_crediti(d.path_join("bom.txt")) == "Città à")
	# 3) UTF-16 con BOM
	_scrivi(d.path_join("u16.txt"), PackedByteArray([0xFF, 0xFE]) + "è à ù ok\n".to_utf16_buffer())
	_controlla("utf16", M._testo_crediti(d.path_join("u16.txt")) == "è à ù ok")
	# 4) ANSI di Windows: è=E8, à=E0, ù=F9
	_scrivi(d.path_join("ansi.txt"), PackedByteArray([0xE8, 0x20, 0xE0, 0x20, 0xF9, 0x0A]))
	_controlla("ansi", M._testo_crediti(d.path_join("ansi.txt")) == "è à ù")
	_controlla("utf8_valido ansi", not M._utf8_valido(PackedByteArray([0xE8, 0x20])))
	_controlla("utf8_valido utf8", M._utf8_valido("è".to_utf8_buffer()))
	# 5) a capo di Windows, 6) file vuoto, 7) solo righe #
	_scrivi(d.path_join("win.txt"), "uno\r\ndue\r\n".to_utf8_buffer())
	_controlla("crlf", M._testo_crediti(d.path_join("win.txt")) == "uno\ndue")
	_scrivi(d.path_join("vuoto.txt"), PackedByteArray())
	_controlla("vuoto", M._testo_crediti(d.path_join("vuoto.txt")) == "")
	_scrivi(d.path_join("cancel.txt"), "# commento\n# altro\n\n".to_utf8_buffer())
	_controlla("solo #", M._testo_crediti(d.path_join("cancel.txt")) == "")
	_controlla("licenza tiene #", M._testo_crediti(d.path_join("cancel.txt"), false) == "# commento\n# altro")
	# 8) cartella e file assenti
	_controlla("assente", M._testo_crediti(base.path_join("non_esiste").path_join("CREDITI.txt")) == "")
	_controlla("ha_file assente", not M._ha_file_crediti(base.path_join("non_esiste")))
	_controlla("ha_file si", M._ha_file_crediti(d))
	_controlla("ha_file altra no", not M._ha_file_crediti(base.path_join("altra")))
	# 9) riga lunga 5000 caratteri, 10) parentesi quadre, caratteri di controllo
	var lunga := "x".repeat(5000)
	_scrivi(d.path_join("lunga.txt"), lunga.to_utf8_buffer())
	_controlla("riga lunga", M._testo_crediti(d.path_join("lunga.txt")).length() == 5000)
	_scrivi(d.path_join("quadre.txt"), "[b]grassetto[/b]\n".to_utf8_buffer())
	_controlla("quadre", M._testo_crediti(d.path_join("quadre.txt")) == "[b]grassetto[/b]")
	_scrivi(d.path_join("ctrl.txt"), "a\u0001b\tc\n".to_utf8_buffer())
	_controlla("controllo", M._testo_crediti(d.path_join("ctrl.txt")) == "ab\tc")
	# 11) oltre 1 MB: ""
	var grande := PackedByteArray()
	grande.resize(1100000)
	grande.fill(0x61)
	_scrivi(d.path_join("grande.txt"), grande)
	_controlla("oltre 1 MB", M._testo_crediti(d.path_join("grande.txt")) == "")
	grande = PackedByteArray()
	# 12) .txt in più nella cartella CREDITI_E_LICENZE, in ordine alfabetico
	_scrivi(d.path_join("CREDITI_E_LICENZE.txt"), "lic\n".to_utf8_buffer())
	_scrivi(d.path_join("b_extra.txt"), "Bee\n".to_utf8_buffer())
	_scrivi(d.path_join("a_extra.txt"), "Aia\n".to_utf8_buffer())
	_scrivi(d.path_join("nota.md"), "no\n".to_utf8_buffer())
	_scrivi(base.path_join("altra").path_join("a_extra.txt"), "Altro\n".to_utf8_buffer())
	# l'elenco dei .txt in più si controlla in una cartella CREDITI_E_LICENZE a parte, che contiene solo i file di questo
	# caso: quella qui sopra ha anche i file di tutti gli altri casi (bom.txt, ansi.txt, ...)
	var d2 := base.path_join("piu").path_join("CREDITI_E_LICENZE")
	DirAccess.make_dir_recursive_absolute(d2)
	_scrivi(d2.path_join("CREDITI.txt"), "cred\n".to_utf8_buffer())
	_scrivi(d2.path_join("CREDITI_E_LICENZE.txt"), "lic\n".to_utf8_buffer())
	_scrivi(d2.path_join("b_extra.txt"), "Bee\n".to_utf8_buffer())
	_scrivi(d2.path_join("a_extra.txt"), "Aia\n".to_utf8_buffer())
	_scrivi(d2.path_join("nota.md"), "no\n".to_utf8_buffer())
	var piu: Array = M._txt_in_piu(d2)
	_controlla("txt in piu", piu == ["a_extra.txt", "b_extra.txt"])
	_controlla("txt in piu altra", M._txt_in_piu(base.path_join("altra")).is_empty())
	_controlla("testo extra", M._testo_crediti(d2.path_join("a_extra.txt")) == "Aia")
	print("PROVA LETTURA OK %d/%d" % [ok, tot])
	get_tree().quit(0 if ok == tot else 1)
