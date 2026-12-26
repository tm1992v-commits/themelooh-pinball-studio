# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): lettore completo della cottura 2D (passo G0 del piano
## PIANO_GRAFICA_COME_PLAY2D.md). Legge una cartella di cottura ESATTAMENTE come IsReady (Play2D.cpp:1001-1385) con le
## funzioni che chiama per leggere: LoadLayer (644-652), LoadCpuImage (656-672), LoadVeloFlashers (886-992), Invert4
## (561-591). Nessun disegno: solo dati in strutture GDScript. Le immagini non si caricano in memoria grafica: si salvano
## i percorsi (fondo, sopra, palla, pagine atlante) e si legge come Image solo plastica_piu / plastica_meno (LoadCpuImage).
## Accanto a ogni blocco c'è la riga di Play2D.cpp da cui viene. I dati che il C++ scarta (file mancante, misura
## sbagliata, byte_pixel != 1...) si scartano qui allo stesso modo e il motivo resta in «avvisi».
##
## Strutture:
##  - parte (Dictionary, in «parti»): stessi nomi delle chiavi json; i valori mancanti hanno il predefinito del C++.
##  - fotogramma (Dictionary, in parte["fotogrammi"]): stessi nomi delle chiavi json. Tre nomi del C++ non sono chiavi
##    json e si tengono con il nome del C++ dentro il fotogramma: «perno» = [px, py], «asse» = [ax, ay], «verso» = sense,
##    «scala_min» = smin (sono comunque i nomi delle chiavi json). «modo» è l'intero del C++ Frame::mode: 0 nessuno,
##    1 ruota, 2 stringi (1205-1206). «k_rgb» = [kr, kg, kb] (senza k_rgb nel json: [k, k, k], 1202-1203).
##    «prof» (o null) = {file, w, h, base, scala, opacita, ha_prof} (ha_prof = file non vuoto e w, h > 0, 1169).
##    «bagliore» (o null) = {pagina, u0, v0, u1, v1, w, h, premoltiplicato} (1178-1190).
class_name Play2DDati
extends RefCounted

## Play2DFormat.h:14 (PLAY2D_FORMAT)
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")
const FORMATO_PLAY2D := 1
## Play2D.cpp:59 (s_soglia = 60.f)
const SOGLIA_SOPRA_PREDEFINITA := 60.0
## Play2D.cpp:1047 (z_vicino predefinito -1)
const Z_VICINO_PREDEFINITO := -1.0
## Play2D.cpp:1018 (al massimo 64 pagine di atlante)
const MAX_PAGINE_ATLANTE := 64

## Chiavi lette dal lettore, con la riga di Play2D.cpp da cui vengono. Le prove G0 confrontano questi elenchi con TUTTE
## le chiavi che compaiono nelle cotture vere (vedi tests/test_play2d_dati.gd).
const CHIAVI_RADICE := {
	"formato_play2d": "Play2D.cpp:1031",
	"soglia_sopra": "Play2D.cpp:1040",
	"camera": "Play2D.cpp:1041-1044",
	"inv_vp": "Play2D.cpp:1041-1050",
	"z_vicino": "Play2D.cpp:1047",
	"larghezza": "Play2D.cpp:1052,1115",
	"altezza": "Play2D.cpp:1052,1116",
	"trasparenza": "Play2D.cpp:1068-1097,1332",
	"velati": "Play2D.cpp:1102-1114",
	"schermo": "Play2D.cpp:1118-1130",
	"parti": "Play2D.cpp:1143-1259",
}
const CHIAVI_PARTE := {
	"nome": "Play2D.cpp:1146",
	"tipo": "Play2D.cpp:1153",
	"fotogrammi": "Play2D.cpp:1154",
	"proprieta_giro": "Play2D.cpp:1223",
	"proprieta_immagine": "Play2D.cpp:1224",
	"immagini": "Play2D.cpp:1225-1227",
	"mostra_nascondi": "Play2D.cpp:1228",
	"con_paletta": "Play2D.cpp:1229",
	"mobile": "Play2D.cpp:1231",
	"rif": "Play2D.cpp:1232-1237",
	"tinge": "Play2D.cpp:1239",
	"falloff": "Play2D.cpp:1240",
	"falloff_power": "Play2D.cpp:1241",
	"modula": "Play2D.cpp:1242",
	"campi": "Play2D.cpp:1244-1256",
}
const CHIAVI_FOTOGRAMMA := {
	"valore": "Play2D.cpp:1156",
	"x": "Play2D.cpp:1156",
	"y": "Play2D.cpp:1156",
	"w": "Play2D.cpp:1156",
	"h": "Play2D.cpp:1156",
	"u0": "Play2D.cpp:1156",
	"v0": "Play2D.cpp:1157",
	"u1": "Play2D.cpp:1157",
	"v1": "Play2D.cpp:1157",
	"bx": "Play2D.cpp:1157",
	"by": "Play2D.cpp:1157",
	"anello": "Play2D.cpp:1159",
	"gonna_rotx": "Play2D.cpp:1160",
	"gonna_roty": "Play2D.cpp:1161",
	"pagina": "Play2D.cpp:1162",
	"posa": "Play2D.cpp:1163",
	"prof": "Play2D.cpp:1165-1173",
	"immagine": "Play2D.cpp:1175",
	"decal": "Play2D.cpp:1176",
	"decal_mode": "Play2D.cpp:1177",
	"bagliore": "Play2D.cpp:1178-1190",
	"colore": "Play2D.cpp:1191",
	"colore_pieno": "Play2D.cpp:1192",
	"intensita_cotta": "Play2D.cpp:1193",
	"k": "Play2D.cpp:1194",
	"k_rgb": "Play2D.cpp:1196-1203",
	"errore": "Play2D.cpp:1204",
	"modo": "Play2D.cpp:1205-1206",
	"perno": "Play2D.cpp:1207-1210",
	"verso": "Play2D.cpp:1211",
	"asse": "Play2D.cpp:1212-1216",
	"scala_min": "Play2D.cpp:1217",
}
const CHIAVI_PROF := {
	"file": "Play2D.cpp:1168",
	"w": "Play2D.cpp:1169",
	"h": "Play2D.cpp:1169",
	"base": "Play2D.cpp:1170",
	"scala": "Play2D.cpp:1171",
	"opacita": "Play2D.cpp:1172",
}
const CHIAVI_BAGLIORE := {
	"pagina": "Play2D.cpp:1182",
	"u0": "Play2D.cpp:1183",
	"v0": "Play2D.cpp:1184",
	"u1": "Play2D.cpp:1185",
	"v1": "Play2D.cpp:1186",
	"w": "Play2D.cpp:1187",
	"h": "Play2D.cpp:1188",
	"premoltiplicato": "Play2D.cpp:1189",
}
const CHIAVI_CAMPO := {
	"nome": "Play2D.cpp:1248",
	"modo": "Play2D.cpp:1249",
	"passo": "Play2D.cpp:1250",
	"valori": "Play2D.cpp:1251-1253",
}
const CHIAVI_TRASPARENZA := {
	"file": "Play2D.cpp:1071",
	"distanza_opaca": "Play2D.cpp:1071",
	"byte_pixel": "Play2D.cpp:1077",
	"plastica_piu": "Play2D.cpp:1089",
	"plastica_meno": "Play2D.cpp:1089",
	"velo": "Play2D.cpp:921",
}
const CHIAVI_SCHERMO := {
	"backglass": "Play2D.cpp:1129",
	"punteggio": "Play2D.cpp:1130",
}
const CHIAVI_VELATI := {
	"immagine": "Play2D.cpp:1105",
	"file": "Play2D.cpp:1105",
}

## Cartella della cottura (Play2D.cpp:1012)
var cartella := ""
## s_state == 1: fondo.png c'è (Play2D.cpp:1013,1367). In C++ conta anche che la texture si carichi; qui non si caricano
## immagini, quindi la prova è l'esistenza di fondo.png.
var pronto := false
## Perché un dato è stato scartato o un avviso del C++ (testo con la riga di Play2D.cpp)
var avvisi: PackedStringArray = PackedStringArray()
## Play2D.cpp:1031 (formato_play2d, predefinito 1)
var formato_play2d := 1
## Play2D.cpp:1032: formato più nuovo di quello che questo lettore conosce (s_avvisoFormato)
var formato_troppo_nuovo := false
## Play2D.cpp:1040 (soglia_sopra, predefinita 60: s_soglia a 59)
var soglia_sopra := SOGLIA_SOPRA_PREDEFINITA
## Play2D.cpp:1043-1044 (s_cam, 3 numeri, doppia precisione)
var camera := PackedFloat64Array()
## Play2D.cpp:1045-1046 (s_invVP, 16 numeri, doppia precisione)
var inv_vp := PackedFloat64Array()
## Play2D.cpp:1048-1051 (s_vp, 16 numeri, doppia precisione: inversa di inv_vp calcolata da Invert4)
var vp := PackedFloat64Array()
## Play2D.cpp:1051 (s_haveVP)
var ha_vp := false
## Play2D.cpp:1047 (z_vicino, predefinito -1)
var z_vicino := Z_VICINO_PREDEFINITO
## Play2D.cpp:1052: w e h di play2d.json usate per distanza.bin / trasparenza.bin (predefiniti 0)
var larghezza := 0
var altezza := 0
## Play2D.cpp:1115-1116 (s_bakedW / s_bakedH, predefiniti 1)
var baked_w := 1.0
var baked_h := 1.0
## Play2D.cpp:1053-1064 (s_dist = distanza.bin, un float per pixel cotto)
var distanza := PackedFloat32Array()
## Play2D.cpp:1072-1082 (s_distOpaque = distanza_opaca.bin, un float per pixel cotto)
var distanza_opaca := PackedFloat32Array()
## Play2D.cpp:1073-1082 (s_trasp = trasparenza.bin, un byte per pixel cotto)
var trasparenza := PackedByteArray()
## Play2D.cpp:1089-1094 (LoadCpuImage di plastica_piu / plastica_meno, RGBA8 in memoria; null se non lette)
var plastica_piu: Image = null
var plastica_meno: Image = null
## Play2D.cpp:1102-1114 (s_veloBake: nome immagine -> percorso della copia velata già cotta, solo file esistenti)
var velati := {}
## Play2D.cpp:921-944 (s_velo, s_veloW, s_veloH: velo.bin, un byte per pixel cotto)
var velo := PackedByteArray()
var velo_w := 0
var velo_h := 0
## Play2D.cpp:1117-1130 (schermo.backglass / schermo.punteggio, 4 numeri ciascuno)
var schermo_retro := [0.0, 0.0, 0.0, 0.0]
var ha_schermo_retro := false
var schermo_punteggio := [0.0, 0.0, 0.0, 0.0]
var ha_schermo_punteggio := false
## Play2D.cpp:1142 (s_profFolder: dove leggere le mappe di profondità delle pose, prof.file)
var prof_cartella := ""
## Play2D.cpp:1015-1017,1018-1025: percorsi delle immagini ("" se il file non c'è; LoadLayer non fa niente, 646-647).
## fondo.png c'è sempre quando pronto; sopra.png e palla.png possono mancare. atlas = pagine contigue da atlas.png.
var fondo := ""
var sopra := ""
var palla := ""
var atlas: PackedStringArray = PackedStringArray()
## Play2D.cpp:1143-1259 (s_parts): una voce per ogni elemento di «parti» del json (stessi nomi delle chiavi json).
var parti: Array = []
## Play2D.cpp:1303-1313 (s_flaCotti): nome -> [indice del nucleo (-1), indice dell'alone (-1)]
var flasher_cotti := {}
## Play2D.cpp:1320-1322 (s_scriptCotti): nome -> true per i flasher disegnati da una parte dello script
var flasher_script := {}


func _init() -> void:
	# s_cam, s_invVP, s_vp sono statici a zero in C++ (553-555): qui si parte dagli stessi predefiniti
	camera.resize(3)
	inv_vp.resize(16)
	vp.resize(16)


## Legge una cartella di cottura 2D e restituisce i dati (Play2D.cpp:1001-1385).
static func carica(percorso_cartella: String):
	var d = new()
	d.cartella = percorso_cartella
	d._leggi()
	return d


func _leggi() -> void:
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1012-1014: la cartella della cottura è quella passata; senza fondo.png non è pronta (s_state = 0)
	prof_cartella = cartella  # Play2D.cpp:1142 (s_profFolder, anche se il json poi non si legge)
	var p_fondo := cartella.path_join("fondo.png")
	if not FileAccess.file_exists(p_fondo):
		pronto = false
		avvisi.append("Play2D.cpp:1013-1014: manca fondo.png in «%s», cottura non pronta" % cartella)
		return
	pronto = true  # Play2D.cpp:1367 (s_state = s_fondo.sampler ? 1 : 0): qui basta che fondo.png esista
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1015-1017: LoadLayer(s_fondo), LoadLayer(s_sopra), LoadLayer(s_palla). LoadLayer (644-652) non fa
	# niente se il file non c'è: percorso vuoto. Qui si salvano solo i percorsi.
	fondo = p_fondo
	var p_sopra := cartella.path_join("sopra.png")
	sopra = p_sopra if FileAccess.file_exists(p_sopra) else ""
	var p_palla := cartella.path_join("palla.png")
	palla = p_palla if FileAccess.file_exists(p_palla) else ""
	# Play2D.cpp:1018-1025: pagine di atlante atlas.png, atlas_1.png, ... fino alla prima mancante (al massimo 64)
	for k in MAX_PAGINE_ATLANTE:
		var pg := cartella.path_join("atlas.png" if k == 0 else "atlas_%d.png" % k)
		if not FileAccess.file_exists(pg):
			break
		atlas.append(pg)
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1028-1029,1363-1366: play2d.json
	var p_json := cartella.path_join("play2d.json")
	if not FileAccess.file_exists(p_json):
		avvisi.append("Play2D.cpp:1028-1029,1363-1365: play2d.json non leggibile (file mancante)")
		return
	var js = JSON.parse_string(FileAccess.get_file_as_string(p_json))
	if not js is Dictionary:
		avvisi.append("Play2D.cpp:1029,1363-1365: play2d.json non leggibile")
		return
	var j: Dictionary = js
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1030-1039: formato del pacchetto, senza il campo è 1 (Play2DFormat.h:8)
	formato_play2d = int(j.get("formato_play2d", 1))
	if formato_play2d > FORMATO_PLAY2D:
		formato_troppo_nuovo = true
		avvisi.append("Play2D.cpp:1032-1036: cottura di formato %d più nuovo di %d, può sembrare o andare male" % [formato_play2d, FORMATO_PLAY2D])
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1040: soglia_sopra (s_soglia predefinita 60, riga 59)
	soglia_sopra = float(j.get("soglia_sopra", SOGLIA_SOPRA_PREDEFINITA))
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1041-1099: camera della cottura, inv_vp, distanza.bin, mappa di trasparenza
	var inv_a = j.get("inv_vp", null)
	var p_distanza := cartella.path_join("distanza.bin")
	if j.has("camera") and inv_a is Array and (inv_a as Array).size() == 16 and FileAccess.file_exists(p_distanza):
		# Play2D.cpp:1043-1044: s_cam[0..2]
		var cam_a = j["camera"]
		if cam_a is Array and (cam_a as Array).size() >= 3:
			for k in 3:
				camera[k] = float(cam_a[k])
		else:
			avvisi.append("Play2D.cpp:1044: «camera» non ha 3 numeri")
		# Play2D.cpp:1045-1046: s_invVP[0..15]
		for k in 16:
			inv_vp[k] = float(inv_a[k])
		# Play2D.cpp:1047: z_vicino (predefinito -1)
		z_vicino = float(j.get("z_vicino", Z_VICINO_PREDEFINITO))
		# Play2D.cpp:1048-1051: s_haveVP = Invert4(inv_vp, s_vp) (Invert4 a 561-591)
		var invertita: Array = _inverti4(inv_vp)
		ha_vp = bool(invertita[0])
		if ha_vp:
			vp = invertita[1]
		else:
			# Invert4 non tocca inv: s_vp resta quella che era (zero all'avvio, 555)
			vp = PackedFloat64Array()
			vp.resize(16)
			avvisi.append("Play2D.cpp:573-574: inv_vp non invertibile (pivot < 1e-12), vp resta a zero")
		# Play2D.cpp:1052: w e h del json (predefiniti 0)
		larghezza = int(j.get("larghezza", 0))
		altezza = int(j.get("altezza", 0))
		var npixel := larghezza * altezza
		# Play2D.cpp:1053-1064: s_dist = w*h float da distanza.bin; il file deve avere esattamente w*h*4 byte e
		# essere leggibile, altrimenti s_dist si svuota ("ball cover off")
		var byte_attesi := npixel * 4
		var dati_dist := FileAccess.get_file_as_bytes(p_distanza)
		if dati_dist.size() != byte_attesi:
			distanza = PackedFloat32Array()
			avvisi.append("Play2D.cpp:1060-1063: distanza.bin non utilizzabile (%d byte, %d pixel), ball cover spento" % [dati_dist.size(), npixel])
		else:
			distanza = dati_dist.to_float32_array()
			# Play2D.cpp:1068-1097: mappa di trasparenza (solo se distanza.bin è utilizzabile)
			var tr = j.get("trasparenza", null)
			if tr is Dictionary:
				var tj: Dictionary = tr
				# Play2D.cpp:1071: nomi dei file (predefiniti trasparenza.bin / distanza_opaca.bin)
				var p_trasp := cartella.path_join(str(tj.get("file", "trasparenza.bin")))
				var p_opaca := cartella.path_join(str(tj.get("distanza_opaca", "distanza_opaca.bin")))
				# Play2D.cpp:1072-1077: s_distOpaque = w*h float, s_trasp = w*h byte; poi controlla che i due file
				# siano leggibili e byte_pixel == 1 (predefinito 1)
				var ok_opaca := FileAccess.file_exists(p_opaca)
				var ok_trasp := FileAccess.file_exists(p_trasp)
				var b_opaca := FileAccess.get_file_as_bytes(p_opaca) if ok_opaca else PackedByteArray()
				var b_trasp := FileAccess.get_file_as_bytes(p_trasp) if ok_trasp else PackedByteArray()
				var byte_pixel := int(tj.get("byte_pixel", 1))
				# ifstream legge esattamente w*h valori: un file più corto fa fallire la lettura (!of / !tf),
				# uno più lungo va bene (si legge solo quello che serve)
				if not ok_opaca or not ok_trasp or b_opaca.size() < npixel * 4 or b_trasp.size() < npixel or byte_pixel != 1:
					distanza_opaca = PackedFloat32Array()
					trasparenza = PackedByteArray()
					avvisi.append("Play2D.cpp:1077-1081: mappa di trasparenza non utilizzabile, palline sotto i pezzi trasparenti restano nascoste")
				else:
					if b_opaca.size() > npixel * 4:
						b_opaca.resize(npixel * 4)
					distanza_opaca = b_opaca.to_float32_array()
					if b_trasp.size() > npixel:
						b_trasp.resize(npixel)
					trasparenza = b_trasp
					# Play2D.cpp:1089-1095: plastica_piu / plastica_meno (se entrambi i nomi non sono vuoti)
					var pp := str(tj.get("plastica_piu", ""))
					var pm := str(tj.get("plastica_meno", ""))
					if pp != "" and pm != "":
						plastica_piu = _carica_immagine(cartella.path_join(pp))
						if plastica_piu == null:
							avvisi.append("Play2D.cpp:664-665: «%s» non leggibile in memoria" % pp)
						plastica_meno = _carica_immagine(cartella.path_join(pm))
						if plastica_meno == null:
							avvisi.append("Play2D.cpp:664-665: «%s» non leggibile in memoria" % pm)
	else:
		avvisi.append("Play2D.cpp:1041: manca camera o inv_vp (16 numeri) o distanza.bin: niente camera della cottura né mappe di profondità")
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1102-1114: velati[] = copie velate delle immagini dei flasher già fatte dalla cottura
	# (velati/<immagine>.png): si tiene solo nome immagine -> percorso, e solo se il file c'è
	var vel_a = j.get("velati", null)
	if vel_a is Array:
		for jv in vel_a:
			if not jv is Dictionary:
				continue
			var nome_img := str((jv as Dictionary).get("immagine", ""))
			var file_vel := str((jv as Dictionary).get("file", ""))
			if nome_img == "" or file_vel == "":
				continue
			var p_vel := cartella.path_join(file_vel)
			if FileAccess.file_exists(p_vel):
				velati[nome_img] = p_vel
			else:
				avvisi.append("Play2D.cpp:1112-1113: copia velata «%s» dell'immagine «%s» mancante, si calcola al caricamento" % [p_vel, nome_img])
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1115-1116: dimensione delle immagini cotte (s_bakedW / s_bakedH, predefinite 1)
	baked_w = float(j.get("larghezza", 1.0))
	baked_h = float(j.get("altezza", 1.0))
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1117-1130: schermo.backglass / schermo.punteggio (4 numeri 0..1 ciascuno)
	ha_schermo_retro = false
	ha_schermo_punteggio = false
	var sc = j.get("schermo", null)
	if sc is Dictionary:
		var schermo: Dictionary = sc
		var r_retro := _rettangolo(schermo, "backglass")
		if not r_retro.is_empty():
			schermo_retro = r_retro
			ha_schermo_retro = true
		var r_punt := _rettangolo(schermo, "punteggio")
		if not r_punt.is_empty():
			schermo_punteggio = r_punt
			ha_schermo_punteggio = true
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1142: s_profFolder = cartella della cottura (già impostata in alto)
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1143-1259: parti. In C++ una parte si tiene solo se il pezzo esiste nel tavolo (1146-1152) e se ha
	# fotogrammi (1257). Qui non c'è il tavolo: si leggono tutte le voci di «parti» del json; chi disegna salta le parti
	# senza fotogrammi come fa P.
	var parti_a = j.get("parti", null)
	if parti_a is Array:
		for jp in parti_a:
			if not jp is Dictionary:
				continue
			var jp_d: Dictionary = jp
			parti.append(_leggi_parte(jp_d))

	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1303-1313: flasher cotti (s_flaCotti): nome -> [indice del nucleo («flasher»), indice dell'alone
	# («flasher_alone»)], -1 dove manca. In C++ l'indice è quello in s_parts; qui è l'indice in «parti».
	for k in parti.size():
		var kind: String = str((parti[k] as Dictionary)["tipo"])
		if kind != "flasher" and kind != "flasher_alone":
			continue
		var nome_fl: String = str((parti[k] as Dictionary)["nome"])
		var indici: Array = flasher_cotti.get(nome_fl, [-1, -1])
		flasher_cotti[nome_fl] = indici
		if kind == "flasher":
			indici[0] = k
		else:
			indici[1] = k
	# Play2D.cpp:1320-1322: flasher disegnati da una parte dello script (s_scriptCotti)
	for sp in parti:
		var kind_sc: String = str((sp as Dictionary)["tipo"])
		if kind_sc == "script" or kind_sc == "script_rot" or kind_sc == "script_img" or kind_sc == "registro":
			flasher_script[str((sp as Dictionary)["nome"])] = true
	# ---------------------------------------------------------------------------------------------------------
	# Play2D.cpp:1332-1333 e LoadVeloFlashers (886-992): velo.bin, se play2d.json ha «trasparenza» (oggetto)
	var tr_velo = j.get("trasparenza", null)
	if tr_velo is Dictionary:
		var tj_velo: Dictionary = tr_velo
		_leggi_velo(tj_velo)


## LoadVeloFlashers (Play2D.cpp:886-992): la parte che legge velo.bin (uno byte per pixel cotto).
## In C++ (891-910), se la cottura ha le copie velate (velati[]) E c'è il render device, velo.bin NON si legge: le copie
## bastano e si caricano dalla cottura. Qui non c'è render device (equivale al ramo con rdBake == nullptr) e velo.bin
## serve anche per le immagini che lo script cambia dopo (84-85): si legge quando il C++ lo leggerebbe in quel ramo.
func _leggi_velo(tj: Dictionary) -> void:
	# Play2D.cpp:911-915: play2d.json (trasparenza) non cita «velo» -> nessun velo
	if not tj.has("velo"):
		avvisi.append("Play2D.cpp:911-915: play2d.json (trasparenza) non cita «velo»: i flasher vivi non sono velati")
		return
	# Play2D.cpp:916-920: serve la camera della cottura e W, H > 0 (W, H = int di s_bakedW / s_bakedH)
	var W := int(baked_w)
	var H := int(baked_h)
	if not ha_vp or W <= 0 or H <= 0:
		avvisi.append("Play2D.cpp:916-920: nessuna camera della cottura o dimensioni non valide: i flasher vivi non sono velati")
		return
	# Play2D.cpp:921: file velo (predefinito velo.bin)
	var fv := cartella.path_join(str(tj.get("velo", "velo.bin")))
	var npixel := W * H
	# Play2D.cpp:922-929: file_size deve essere esattamente W*H
	var esiste := FileAccess.file_exists(fv)
	var dati := FileAccess.get_file_as_bytes(fv) if esiste else PackedByteArray()
	if not esiste or dati.size() != npixel:
		avvisi.append("Play2D.cpp:923-928: velo.bin non utilizzabile (%d byte, %d pixel), i flasher vivi non sono velati" % [dati.size(), npixel])
		return
	# Play2D.cpp:930-944: s_velo = W*H byte (in C++ riempito di 255 e poi letto dal file; se la lettura fallisce si
	# svuota). Qui i byte letti sono già esattamente W*H.
	velo_w = W
	velo_h = H
	velo = dati


## Play2D.cpp:1153-1258: una SpritePart (s_parts) con i campi del C++ e i nomi delle chiavi json.
func _leggi_parte(jp: Dictionary) -> Dictionary:
	# Play2D.cpp:1146,1153-1154
	var sp := {
		"nome": str(jp.get("nome", "")),
		"tipo": str(jp.get("tipo", "")),
		"fotogrammi": [],
		# Play2D.cpp:1223-1229,1231
		"proprieta_giro": str(jp.get("proprieta_giro", "")),
		"proprieta_immagine": str(jp.get("proprieta_immagine", "")),
		"immagini": [],
		"mostra_nascondi": bool(jp.get("mostra_nascondi", true)),
		"con_paletta": bool(jp.get("con_paletta", false)),
		"mobile": bool(jp.get("mobile", false)),
		# Play2D.cpp:1232-1237: rifX, rifY, rifZ (predefiniti 0)
		"rif": [0.0, 0.0, 0.0],
		# Play2D.cpp:1239-1242
		"tinge": bool(jp.get("tinge", false)),
		"falloff": float(jp.get("falloff", 0.0)),
		"falloff_power": float(jp.get("falloff_power", 1.0)),
		"modula": float(jp.get("modula", 1.0)),
		# Play2D.cpp:1244-1256: campi del registro
		"campi": [],
	}
	# Play2D.cpp:1154-1221: fotogrammi
	var fr_a = jp.get("fotogrammi", null)
	if fr_a is Array:
		for jf in fr_a:
			if not jf is Dictionary:
				continue
			(sp["fotogrammi"] as Array).append(_leggi_fotogramma(jf))
	# Play2D.cpp:1225-1227: immagini (nomi delle immagini che lo script dà al pezzo)
	var im_a = jp.get("immagini", null)
	if im_a is Array:
		for im in im_a:
			(sp["immagini"] as Array).append(str(im))
	# Play2D.cpp:1232-1237: rif (3 numeri), solo se l'array ha esattamente 3 elementi
	var rif_a = jp.get("rif", null)
	if rif_a is Array and (rif_a as Array).size() == 3:
		sp["rif"] = [float(rif_a[0]), float(rif_a[1]), float(rif_a[2])]
	# Play2D.cpp:1244-1256: campi[] = {nome, angolo (modo == "angolo"), passo, valori}
	var campi_a = jp.get("campi", null)
	if campi_a is Array:
		for jc in campi_a:
			if not jc is Dictionary:
				continue
			var c := {
				"nome": str((jc as Dictionary).get("nome", "")),  # 1248
				"angolo": str((jc as Dictionary).get("modo", "")) == "angolo",  # 1249
				"passo": float((jc as Dictionary).get("passo", 1.0)),  # 1250
				"valori": [],
			}
			var val_a = (jc as Dictionary).get("valori", null)
			if val_a is Array:  # 1251-1253
				for v in val_a:
					(c["valori"] as Array).append(float(v))
			# Play2D.cpp:1254: si tiene solo il campo con un nome
			if str(c["nome"]) != "":
				(sp["campi"] as Array).append(c)
	return sp


## Play2D.cpp:1155-1221: un Frame con i predefiniti del C++.
func _leggi_fotogramma(jf: Dictionary) -> Dictionary:
	# Play2D.cpp:1156-1157: valore, x, y, w, h, u0, v0, u1, v1, bx, by (predefiniti 0)
	var valore := float(jf.get("valore", 0.0))
	# Play2D.cpp:1205-1206: modo "ruota" -> 1, "stringi" -> 2, altro -> 0 (Frame::mode)
	var modo_testo := str(jf.get("modo", ""))
	var mode := 1 if modo_testo == "ruota" else (2 if modo_testo == "stringi" else 0)
	var fr := {
		"valore": valore,
		"x": float(jf.get("x", 0.0)),
		"y": float(jf.get("y", 0.0)),
		"w": float(jf.get("w", 0.0)),
		"h": float(jf.get("h", 0.0)),
		"u0": float(jf.get("u0", 0.0)),
		"v0": float(jf.get("v0", 0.0)),
		"u1": float(jf.get("u1", 0.0)),
		"v1": float(jf.get("v1", 0.0)),
		"bx": float(jf.get("bx", 0.0)),
		"by": float(jf.get("by", 0.0)),
		# Play2D.cpp:1159: anello (senza il campo: il valore, cioè il comportamento di prima di R18D)
		"anello": float(jf.get("anello", valore)),
		# Play2D.cpp:1160-1161: inclinazione della gonna del bumper
		"gonna_rotx": float(jf.get("gonna_rotx", 0.0)),
		"gonna_roty": float(jf.get("gonna_roty", 0.0)),
		# Play2D.cpp:1162-1163
		"pagina": int(jf.get("pagina", 0)),
		"posa": int(jf.get("posa", 0)),
		# Play2D.cpp:1165-1173: profondità della posa (assente: null, come i predefiniti del C++)
		"prof": null,
		# Play2D.cpp:1175-1177
		"immagine": str(jf.get("immagine", "")),
		"decal": str(jf.get("decal", "")),
		"decal_mode": int(jf.get("decal_mode", -1)),
		# Play2D.cpp:1178-1190: sprite del bagliore (assente: null)
		"bagliore": null,
		# Play2D.cpp:1191-1194
		"colore": int(jf.get("colore", -1)),
		"colore_pieno": int(jf.get("colore_pieno", -1)),
		"intensita_cotta": float(jf.get("intensita_cotta", -1.0)),
		"k": float(jf.get("k", 0.0)),
		# Play2D.cpp:1196-1203 (riempito sotto)
		"k_rgb": [],
		# Play2D.cpp:1204
		"errore": float(jf.get("errore", 0.0)),
		# Play2D.cpp:1205-1220: modo, perno, verso, asse, scala_min (predefiniti del Frame a 115-116)
		"modo": mode,
		"perno": [0.0, 0.0],
		"verso": 1.0,
		"asse": [1.0, 0.0],
		"scala_min": 0.02,
	}
	# Play2D.cpp:1165-1173: prof = {file, w, h, base, scala, opacita}; haProf = file non vuoto e w, h > 0
	var pr = jf.get("prof", null)
	if pr is Dictionary:
		var file_prof := str((pr as Dictionary).get("file", ""))  # 1168
		var pw := int((pr as Dictionary).get("w", 0))  # 1169
		var ph := int((pr as Dictionary).get("h", 0))  # 1169
		fr["prof"] = {
			"file": file_prof,
			"w": pw,
			"h": ph,
			"base": float((pr as Dictionary).get("base", 0.0)),  # 1170
			"scala": float((pr as Dictionary).get("scala", 0.25)),  # 1171
			"opacita": float((pr as Dictionary).get("opacita", 1.0)),  # 1172
			"ha_prof": file_prof != "" and pw > 0 and ph > 0,  # 1169
		}
	# Play2D.cpp:1178-1190: bagliore = {pagina, u0, v0, u1, v1, w, h, premoltiplicato}
	var bg = jf.get("bagliore", null)
	if bg is Dictionary:
		fr["bagliore"] = {
			"pagina": int((bg as Dictionary).get("pagina", -1)),  # 1182
			"u0": float((bg as Dictionary).get("u0", 0.0)),  # 1183
			"v0": float((bg as Dictionary).get("v0", 0.0)),  # 1184
			"u1": float((bg as Dictionary).get("u1", 1.0)),  # 1185
			"v1": float((bg as Dictionary).get("v1", 1.0)),  # 1186
			"w": float((bg as Dictionary).get("w", 0.0)),  # 1187
			"h": float((bg as Dictionary).get("h", 0.0)),  # 1188
			"premoltiplicato": int((bg as Dictionary).get("premoltiplicato", 0)) != 0,  # 1189
		}
	# Play2D.cpp:1196-1203: k_rgb (3 numeri) se c'è, altrimenti k per tutti e tre i canali
	var krgb = jf.get("k_rgb", null)
	if krgb is Array and (krgb as Array).size() == 3:
		fr["k_rgb"] = [float(krgb[0]), float(krgb[1]), float(krgb[2])]
	else:
		var kk: float = fr["k"]
		fr["k_rgb"] = [kk, kk, kk]
	# Play2D.cpp:1207-1220: perno / verso / asse / scala_min solo se mode != 0 e «perno» ha 2 numeri; altrimenti mode = 0
	if mode != 0 and jf.has("perno") and jf["perno"] is Array and (jf["perno"] as Array).size() == 2:
		fr["perno"] = [float(jf["perno"][0]), float(jf["perno"][1])]  # 1209-1210 (px, py)
		fr["verso"] = float(jf.get("verso", 1.0))  # 1211 (sense)
		var asse = jf.get("asse", null)
		if asse is Array and (asse as Array).size() == 2:  # 1212-1216 (ax, ay)
			fr["asse"] = [float(asse[0]), float(asse[1])]
		fr["scala_min"] = float(jf.get("scala_min", 0.02))  # 1217 (smin)
	else:
		fr["modo"] = 0  # 1220
	return fr


## Play2D.cpp:561-591 (Invert4): inversa 4x4 in doppia precisione con pivot parziale. Restituisce
## [true, inversa] oppure [false, PackedFloat64Array vuota]: come il C++, se il pivot è < 1e-12 non scrive niente.
static func _inverti4(m: PackedFloat64Array) -> Array:
	var a: Array = []
	for i in 4:
		var riga: Array = []
		for j in 4:
			riga.append(m[i * 4 + j])
		for j in 4:
			riga.append(1.0 if j == i else 0.0)
		a.append(riga)
	for c in 4:
		var piv := c
		for r in range(c + 1, 4):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-12:  # 573-574
			return [false, PackedFloat64Array()]
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		var d: float = a[c][c]
		for j in 8:
			a[c][j] /= d
		for r in 4:
			if r != c:
				var f: float = a[r][c]
				for j in 8:
					a[r][j] -= f * a[c][j]
	var inv := PackedFloat64Array()
	inv.resize(16)
	for i in 4:
		for j in 4:
			inv[i * 4 + j] = a[i][j + 4]
	return [true, inv]


## Play2D.cpp:656-672 (LoadCpuImage): immagine del pacchetto in memoria come RGBA8. Null quando il file manca o non si
## legge (in C++: false e BallImage vuota).
static func _carica_immagine(percorso: String) -> Image:
	if not FileAccess.file_exists(percorso):
		return null
	var img := Image.load_from_file(percorso)
	if img == null:
		return null
	Barra.passo("foglio")
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() <= 0 or img.get_height() <= 0:
		return null
	return img


## Play2D.cpp:1121-1128 (lambda rect): un rettangolo di 4 numeri da schermo[chiave], [] se manca o non è di 4 numeri.
static func _rettangolo(sc: Dictionary, chiave: String) -> Array:
	if not sc.has(chiave):
		return []
	var v = sc[chiave]
	if not v is Array or (v as Array).size() != 4:
		return []
	return [float(v[0]), float(v[1]), float(v[2]), float(v[3])]
