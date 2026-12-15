# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## stesso titolare). Partita automatica in 2 fasi: «gioco normale» e «multiball». Per ogni fase: FPS medi, 1% dei
## fotogrammi peggiori, tempo di calcolo della logica e della FISICA, fotogrammi lenti, e un giudizio
## (OK 60 / SOLO 30 / INSUFFICIENTE). Alla fine: memoria, oggetti, disegni, temperatura del processore (se c'è).
## Uso: -- --tavolo_file=F --velocita=SECONDI_PER_FASE [--rapporto=FILE]. Il rapporto va anche nell'uscita del programma.
## 26/11 (PERF-001, docs/testing/PERFORMANCE_TESTS.md): in più FPS minimi, «1% low» vero (media dell'1% dei fotogrammi
## peggiori), tempo dei fotogrammi medio / p95 / p99, scatti (fotogrammi oltre il doppio della mediana), tempo di
## disegno CPU e GPU, fisica massima, coppie di urti, memoria video, pezzi e luci del tavolo, interventi delle sicurezze;
## e un rapporto JSON (FILE.json) per confrontare le misure in docs/testing/BENCHMARKS.md.
class_name MisuraVelocita
extends Node

const FASI := ["gioco normale", "multiball"]
var main: Node
var durata := 10.0
var rapporto_file := ""
var _fase := -1
var _t := 0.0
var _riscaldamento := 2.0
var _tempi: PackedFloat32Array = []
var _cpu: PackedFloat32Array = []
var _fis: PackedFloat32Array = []
var _righe := PackedStringArray()
var _giudizi: Array = []
var _rcpu: PackedFloat32Array = []
var _rgpu: PackedFloat32Array = []
var _coppie: PackedFloat32Array = []
var _fasi_json: Array = []
var _incastri_0 := 0

func avvia(m: Node, secondi: float, file := "") -> void:
	main = m
	durata = clampf(secondi, 3.0, 120.0)
	rapporto_file = file
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main.tavolo.autoplay = true
	main.regole.salva_record = false
	main.regole.nuova_partita()
	_righe.append("MISURA DELLA VELOCITÀ – %s" % str(main.desc.get("titolo", "tavolo")))
	_righe.append("Data: %s" % Time.get_datetime_string_from_system())
	_righe.append("Sistema: %s %s | processore: %s (%d core)" % [OS.get_name(), Engine.get_architecture_name(), OS.get_processor_name(), OS.get_processor_count()])
	_righe.append("Scheda video: %s | finestra %s | sincronia verticale spenta (margine vero) | %d s per fase" % [RenderingServer.get_video_adapter_name(), str(DisplayServer.window_get_size()), int(durata)])
	_righe.append("Temperatura all'inizio: %s" % _temperatura())
	_righe.append("")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _process(delta: float) -> void:
	if _fase < 0:
		_riscaldamento -= delta
		if _riscaldamento <= 0.0:
			_inizia(0)
		return
	_tempi.append(delta)
	_cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_fis.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var vp := get_viewport().get_viewport_rid()
	_rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
	_rgpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	_coppie.append(Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS))
	_t += delta
	if main.regole.stato == RegoleBase.GAME_OVER or main.regole.stato == RegoleBase.ATTESA:
		main.regole.nuova_partita()          # la misura continua anche se la partita finisce
	if _t >= durata:
		_chiudi()
		if _fase + 1 < FASI.size():
			_inizia(_fase + 1)
		else:
			_fine()

func _inizia(i: int) -> void:
	_fase = i
	_t = 0.0
	_tempi.clear()
	_cpu.clear()
	_fis.clear()
	_rcpu.clear()
	_rgpu.clear()
	_coppie.clear()
	_incastri_0 = main.tavolo.incastri
	if i == 1 and not main.regole.multiball:
		main.regole.avvia_multiball(2)

static func _media(a) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)

func _chiudi() -> void:
	var ord := Array(_tempi)
	ord.sort()
	var n := ord.size()
	var medio := _media(ord)
	var p99: float = ord[int(n * 0.99)] if n > 0 else 0.0
	var lenti := 0
	for v in ord:
		if v > 1.0 / 50.0:
			lenti += 1
	var giudizio := "OK 60" if p99 <= 1.0 / 58.0 else ("SOLO 30" if p99 <= 1.0 / 30.0 else "INSUFFICIENTE")
	_giudizi.append(giudizio)
	_righe.append("%-14s FPS medi %4d | 1%% peggiore %4d | logica %.2f ms | fisica %.2f ms | fotogrammi lenti %d | palline %d | %s" % [
		FASI[_fase], int(1.0 / maxf(medio, 0.0001)), int(1.0 / maxf(p99, 0.0001)), _media(_cpu), _media(_fis), lenti,
		main.tavolo.palline.size(), giudizio])
	var m := statistiche(_tempi)
	m["fase"] = FASI[_fase]
	m["logica_ms"] = _media(_cpu)
	m["fisica_ms"] = _media(_fis)
	m["fisica_max_ms"] = Array(_fis).max() if _fis.size() > 0 else 0.0
	m["disegno_cpu_ms"] = _media(_rcpu)
	m["disegno_gpu_ms"] = _media(_rgpu)
	m["coppie_urti_media"] = _media(_coppie)
	m["coppie_urti_max"] = Array(_coppie).max() if _coppie.size() > 0 else 0.0
	m["palline"] = main.tavolo.palline.size()
	m["sicurezze"] = main.tavolo.incastri - _incastri_0
	m["giudizio"] = giudizio
	_fasi_json.append(m)
	_righe.append("%-14s FPS minimi %d | 1%% low %d | fotogrammi ms medio %.2f, p95 %.2f, p99 %.2f | scatti %d | disegno CPU %.2f ms, GPU %.2f ms | fisica max %.2f ms | coppie di urti %.1f (max %d) | sicurezze %d" % [
		"", int(m["fps_min"]), int(m["fps_1_low"]), m["ms_medio"], m["ms_p95"], m["ms_p99"], m["scatti"], m["disegno_cpu_ms"],
		m["disegno_gpu_ms"], m["fisica_max_ms"], m["coppie_urti_media"], int(m["coppie_urti_max"]), m["sicurezze"]])


## Statistiche dei tempi dei fotogrammi (secondi). Usata anche dalle prove.
static func statistiche(tempi) -> Dictionary:
	var ord := Array(tempi)
	ord.sort()
	var n := ord.size()
	if n == 0:
		return {"fotogrammi": 0, "fps_medi": 0.0, "fps_min": 0.0, "fps_1_low": 0.0, "ms_medio": 0.0, "ms_p95": 0.0, "ms_p99": 0.0, "scatti": 0}
	var medio := _media(ord)
	var peggiori := ord.slice(n - maxi(1, int(ceil(n * 0.01))))
	var mediana: float = ord[n / 2]
	var scatti := 0
	for v in ord:
		if v > 2.0 * mediana:
			scatti += 1
	return {"fotogrammi": n, "fps_medi": 1.0 / maxf(medio, 0.0001), "fps_min": 1.0 / maxf(ord[n - 1], 0.0001),
		"fps_1_low": 1.0 / maxf(_media(peggiori), 0.0001), "ms_medio": medio * 1000.0,
		"ms_p95": ord[mini(n - 1, int(n * 0.95))] * 1000.0, "ms_p99": ord[mini(n - 1, int(n * 0.99))] * 1000.0, "scatti": scatti}

func _fine() -> void:
	_righe.append("")
	_righe.append("Memoria: %.1f MB | oggetti: %d | disegni nell'ultimo fotogramma: %d" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	var pezzi := 0
	for k in main.desc:
		if main.desc[k] is Array and not k in ["muri", "cancello", "inserti"]:
			pezzi += main.desc[k].size()
	var luci: int = main.desc.get("inserti", []).size()          # luci del tavolo (inserti); "luci" è il file delle regole di luce
	_righe.append("Pezzi del tavolo: %d | luci: %d | memoria video: %.1f MB | oggetti fisici attivi: %d" % [pezzi, luci,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)])
	_righe.append("Temperatura alla fine: %s" % _temperatura())
	var peggiore := "OK 60"
	for g in _giudizi:
		if g == "INSUFFICIENTE" or (g == "SOLO 30" and peggiore == "OK 60"):
			peggiore = g
	_righe.append("GIUDIZIO: %s  (OK 60 = anche i fotogrammi peggiori restano sopra ~58 al secondo, su QUESTO computer)" % peggiore)
	var testo := "\n".join(_righe)
	print("VELOCITA_INIZIO\n" + testo + "\nVELOCITA_FINE")
	if rapporto_file != "":
		var f := FileAccess.open(rapporto_file, FileAccess.WRITE)
		if f:
			f.store_string(testo + "\n")
			f.close()
		var j := FileAccess.open(rapporto_file.get_basename() + ".json", FileAccess.WRITE)
		if j:
			j.store_string(JSON.stringify({"tavolo": str(main.desc.get("titolo", "")), "data": Time.get_datetime_string_from_system(),
				"sistema": OS.get_name(), "architettura": Engine.get_architecture_name(), "modello": OS.get_model_name(),
				"processore": OS.get_processor_name(), "core": OS.get_processor_count(), "scheda_video": RenderingServer.get_video_adapter_name(),
				"finestra": str(DisplayServer.window_get_size()), "passi_fisici": Engine.physics_ticks_per_second, "fasi": _fasi_json,
				"memoria_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				"memoria_video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				"pezzi": pezzi, "luci": luci, "giudizio": peggiore}, "  "))
			j.close()
	get_tree().quit()

static func _temperatura() -> String:
	var f := FileAccess.open("/sys/class/thermal/thermal_zone0/temp", FileAccess.READ)
	if f == null:
		return "non disponibile"
	return "%.1f °C" % (float(f.get_line().strip_edges()) / 1000.0)
