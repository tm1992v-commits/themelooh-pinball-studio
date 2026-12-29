# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## BRANI DELLO SCRIPT NEL BROWSER (26/12/2026): li suona il browser stesso (elemento Audio di HTML), non Godot. Decodificare
## un brano dentro il gioco costava un terzo degli FPS sul telefono, e intero in memoria peserebbe decine di MB.
## Stesse regole di Audio.suona_script: nome, ripetizioni (-1 = ciclo), guadagno. Si zittisce se la scheda va in secondo piano;
## se il browser non lascia ancora suonare (prima di un tocco), parte al primo tocco o tasto.

const JS := """
window.tpsMusica = window.tpsMusica || (function () {
	const url = {}, voci = {}; let volume = 0.8;
	const prova = v => { const p = v.a.play(); if (p) p.then(() => { v.attesa = false; }).catch(() => { v.attesa = true; }); };
	const sveglia = () => { if (!document.hidden) for (const n in voci) if (voci[n].attesa) prova(voci[n]); };
	for (const e of ['pointerdown', 'touchend', 'keydown']) window.addEventListener(e, sveglia, true);
	document.addEventListener('visibilitychange', () => { for (const n in voci) { if (document.hidden) { voci[n].a.pause(); voci[n].attesa = true; } } sveglia(); });
	const livello = v => { v.a.volume = Math.max(0, Math.min(1, v.g * volume)); };
	const ferma = n => { const v = voci[n]; if (v) { delete voci[n]; v.a.onended = null; v.a.pause(); v.a.removeAttribute('src'); v.a.load(); } };
	return {
		ha: f => f in url,
		carica: (f, b64, tipo) => { const s = atob(b64), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i); url[f] = URL.createObjectURL(new Blob([b], { type: tipo })); },
		suona: (n, f, g, rip) => { ferma(n); const v = { a: new Audio(url[f]), g: g, r: rip, attesa: true }; voci[n] = v; v.a.loop = rip < 0; livello(v);
			v.a.onended = () => { v.r--; if (v.r > 0) prova(v); else ferma(n); }; if (!document.hidden) prova(v); },
		regola: (n, g) => { if (voci[n]) { voci[n].g = g; livello(voci[n]); } },
		attiva: n => n in voci, ferma: ferma,
		ferma_tutto: () => { for (const n of Object.keys(voci)) ferma(n); },
		volume: x => { volume = x; for (const n in voci) livello(voci[n]); },
		stato: () => JSON.stringify(Object.keys(voci).map(n => [n, voci[n].a.currentTime, voci[n].a.volume, voci[n].a.paused]))
	};
})();
"""

var _js: JavaScriptObject = null

func _init() -> void:
	JavaScriptBridge.eval(JS, true)
	_js = JavaScriptBridge.get_interface("tpsMusica")

func pronta() -> bool:
	return _js != null

## Consegna il brano al browser (una volta sola). Falso se il file non si legge.
func prepara(file: String) -> bool:
	if bool(_js.ha(file)):
		return true
	var dati := FileAccess.get_file_as_bytes(file)
	if dati.is_empty():
		return false
	_js.carica(file, Marshalls.raw_to_base64(dati), "audio/mpeg" if file.get_extension().to_lower() == "mp3" else "audio/ogg")
	return true

func suona(nome: String, file: String, guadagno: float, ripetizioni: int, riparti: bool) -> bool:
	if not riparti and bool(_js.attiva(nome)):
		_js.regola(nome, guadagno)
		return true
	if not prepara(file):
		return false
	_js.suona(nome, file, guadagno, ripetizioni)
	return true

func ferma(nome: String) -> void:
	_js.ferma(nome)

func ferma_tutto() -> void:
	_js.ferma_tutto()

func volume(v: float) -> void:
	_js.volume(v)
