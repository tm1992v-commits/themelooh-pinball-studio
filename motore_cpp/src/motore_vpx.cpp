// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - MotoreVPX (see motore_vpx.h). Our own code, GPL-3.0-or-later.
// Platform capabilities: on the web VBScript is built in (no dynamic library to load).
#if defined(__linux__) || defined(__EMSCRIPTEN__)
#define TPS_CON_SCRIPT 1
#endif
#if defined(__linux__)
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#endif
#if defined(TPS_CON_SCRIPT)
#include "script_vbs.h"
#include <cstring>
#endif
#if defined(__linux__)
#include <dlfcn.h>
#endif
#include "motore_vpx.h"
#include "mondo_vpx.h"

#include <godot_cpp/classes/audio_effect_panner.hpp>
#include <godot_cpp/classes/audio_stream_player.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <cstdint>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>
#ifdef _WIN32
#include <string.h>
#else
#include <strings.h>
#endif

using namespace godot;

namespace {

// V1: case-insensitive ASCII compare (member names of the script).
int confronta_ascii(const char *a, const char *b)
{
#ifdef _WIN32
	return _stricmp(a, b);
#else
	return strcasecmp(a, b);
#endif
}

// V1: ASCII lowercase copy of a member name.
std::string membro_minuscolo(const char *s)
{
	std::string r;
	if (!s)
		return r;
	for (const unsigned char *p = (const unsigned char *)s; *p; ++p)
		r.push_back((char)(*p >= 'A' && *p <= 'Z' ? *p + 32 : *p));
	return r;
}

// Members of a physical part that live only in the script memory: writing the same value again changes nothing.
// F5: UserValue. F8: HeightBottom/HeightTop of ramps (the engine does not move the ramp, only the drawing reads them).
bool membro_solo_scritto(const std::string &tipo, const char *membro)
{
	const std::string m = membro_minuscolo(membro);
	return m == "uservalue" || (membro_minuscolo(tipo.c_str()) == "ramp" && (m == "heightbottom" || m == "heighttop"));
}

// V1: members whose same-value write can be answered without calling GDScript.
bool membro_memorizzabile(const char *membro)
{
	std::string m = membro_minuscolo(membro);
	if (m == "name" || m == "state" || m == "blinkpattern" || m == "blinkinterval")
		return false;
	if (m.rfind("timer", 0) == 0)
		return false;
	return true;
}

#if defined(__linux__)
// Address inside this library, used with dladdr to find the folder of libpinball_vpx...so.
void ancora_dladdr() {}
#endif

// material: [elasticity, falloff, friction, scatter (radians), threshold, events (0/1), enabled (0/1)]
mondo_vpx::Materiale mat_da(const PackedFloat32Array &a)
{
	mondo_vpx::Materiale m;
	const int n = a.size();
	if (n > 0) m.elasticita = a[0];
	if (n > 1) m.calo = a[1];
	if (n > 2) m.attrito = a[2];
	if (n > 3) m.dispersione = a[3];
	if (n > 4) m.soglia = a[4];
	if (n > 5) m.eventi = a[5] > 0.5f;
	if (n > 6) m.attivo = a[6] > 0.5f;
	return m;
}

} // namespace

MotoreVPX::MotoreVPX() {}

MotoreVPX::~MotoreVPX()
{
	if (mondo)
		mondo_vpx::distruggi(mondo);
#if defined(TPS_CON_SCRIPT)
	if (script)
		sv_distruggi(script);
#endif
}

void MotoreVPX::evento(void *utente, int parte, int dispid, int palla, float valore)
{
	MotoreVPX *self = (MotoreVPX *)utente;
	if (MotoreVPX *g = self->giro_di) {
		if (g->giro_fisica) {
			if (!g->giro_evento) {
				g->giro_evento = true;
				if (g->giro_urti_dentro) {
					// F14: the script reads the live world during the event (as in VUPIICS), fast reads stay on.
					g->ora_ms = g->giro_ms;
					g->giro_rinvia_prima = g->rinvia_scritture;
				} else
					g->letture_attive = false;
				g->rinvia_scritture = false;
				g->giro_ponte->call("giro_evento", g->giro_ms, g->giro_fatti);
			}
		} else
			g->giro_ferma = true;
	}
	if (self->chiamata.is_valid())
		self->chiamata.call(parte, dispid, palla, valore);
}

int MotoreVPX::chiamata_pezzi(void *utente, int parte, const char *membro, int modo, int nargs, const sv_valore *args,
	sv_valore *risultato)
{
	MotoreVPX *self = (MotoreVPX *)utente;
	if (risultato) {
		risultato->tipo = 0;
		risultato->numero = 0.0;
		risultato->testo = nullptr;
	}
	if (!self->risposta.is_valid())
		return 0;
	if (self->risposta_veloce(parte, membro, modo, nargs, args, risultato) == 1)
		return 1;
	if (self->giro_ponte && !self->giro_fisica && !self->giro_ora_detta)
		self->giro_di_ora();
	Array a;
	for (int i = 0; i < nargs; i++) {
		const sv_valore &v = args[i];
		if (v.tipo == 1) {
			// Integral values go to GDScript as int, decimal ones as float.
			double d = v.numero;
			if (d >= -9007199254740992.0 && d <= 9007199254740992.0 && d == (double)(int64_t)d)
				a.append((int64_t)d);
			else
				a.append(d);
		} else if (v.tipo == 2)
			a.append(v.numero != 0.0);
		else if (v.tipo == 3)
			a.append(String::utf8(v.testo ? v.testo : ""));
		else if (v.tipo == 4) {
			Dictionary d;
			d["parte"] = (int)v.numero;
			a.append(d);
		} else if (v.tipo == 5) {
			Dictionary d;
			d["estraneo"] = (int)v.numero;
			a.append(d);
		} else if (v.tipo == 7) {
			// Elenco di numeri separati da virgola -> PackedFloat64Array.
			PackedFloat64Array arr;
			if (v.testo && v.testo[0] != '\0')
				arr = String::utf8(v.testo).split_floats(",");
			a.append(arr);
		} else
			a.append(Variant());
	}
	if (!self->scritture_attesa.empty() && self->richiamo_scritture.is_valid() &&
		(parte == 0 || self->attesa_indice.find(parte) != self->attesa_indice.end()))
		self->richiamo_scritture.call();
	Array r = self->risposta.call(parte, String::utf8(membro ? membro : ""), modo, a);
	if (r.size() < 1 || !(bool)r[0])
		return 0;
	if (risultato && r.size() >= 2) {
		Variant v = r[1];
		switch (v.get_type()) {
		case Variant::NIL:
			risultato->tipo = 0;
			break;
		case Variant::BOOL:
			risultato->tipo = 2;
			risultato->numero = (bool)v ? 1.0 : 0.0;
			break;
		case Variant::INT:
			risultato->tipo = 1;
			risultato->numero = (double)(int64_t)v;
			break;
		case Variant::FLOAT:
			risultato->tipo = 1;
			risultato->numero = (double)v;
			break;
		case Variant::STRING:
			risultato->tipo = 3;
			self->testo_risposta = String(v).utf8();
			risultato->testo = self->testo_risposta.get_data();
			break;
		case Variant::DICTIONARY: {
			Dictionary d = v;
			if (d.has("parte")) {
				risultato->tipo = 4;
				risultato->numero = (double)(int64_t)d["parte"];
			} else if (d.has("estraneo")) {
				risultato->tipo = 5;
				risultato->numero = (double)(int64_t)d["estraneo"];
			} else if (d.has("r4")) {
				// S3b: numero a virgola singola (VT_R4), per i membri float dell'IDL di VUPIICS.
				risultato->tipo = 6;
				risultato->numero = (double)d["r4"];
			} else if (d.has("niente")) {
				// Nessun oggetto (Nothing): tipo 8 -> VT_DISPATCH con puntatore NULL.
				risultato->tipo = 8;
			}
			break;
		}
		default:
			risultato->tipo = 0;
			break;
		}
	}
	// V1: remember a written value for the fast same-value check (and drop it on object writes).
	if (modo == 1 && self->veloci_consentite && membro != nullptr && nargs >= 1 && args != nullptr) {
		auto it = self->solo_memoria.find(parte);
		if (it != self->solo_memoria.end() && membro_memorizzabile(membro)) {
			std::string chiave = membro_minuscolo(membro);
			int t = args[0].tipo;
			if (t == 4 || t == 5)
				it->second.ultimi.erase(chiave);
			else if (t == 0 || t == 1 || t == 2 || t == 3) {
				MotoreVPX::UltimoValore u;
				u.tipo = t;
				u.numero = args[0].numero;
				u.testo = (t == 3 && args[0].testo) ? std::string(args[0].testo) : std::string();
				it->second.ultimi[chiave] = u;
			}
		}
		{
			auto iuv = self->solo_uservalue.find(parte);
			if (iuv != self->solo_uservalue.end() && membro_solo_scritto(iuv->second.tipo, membro)) {
				std::string chiave = membro_minuscolo(membro);
				int t = args[0].tipo;
				if (t == 4 || t == 5)
					iuv->second.ultimi.erase(chiave);
				else if (t == 0 || t == 1 || t == 2 || t == 3 || t == 6) {
					MotoreVPX::UltimoValore u;
					u.tipo = t;
					u.numero = args[0].numero;
					u.testo = (t == 3 && args[0].testo) ? std::string(args[0].testo) : std::string();
					iuv->second.ultimi[chiave] = u;
				}
			}
		}
	}
	return 1;
}

void MotoreVPX::inizia(bool p109)
{
	if (mondo)
		mondo_vpx::distruggi(mondo);
	mondo = mondo_vpx::crea(p109);
	mondo_vpx::imposta_evento(mondo, &MotoreVPX::evento, this);
	girati = 0;
}

void MotoreVPX::imposta_eventi(const Callable &c) { chiamata = c; }

void MotoreVPX::imposta_tavolo(Vector3 g, double pendenza_gradi, double gravita_forza, bool ha_pendenza_forza, double difficolta,
	double dura, bool piano_implicito, double nudge_time, int physics_max_loops, bool override_physics_flipper)
{
	const float gv[3] = {(float)g.x, (float)g.y, (float)g.z};
	mondo_vpx::imposta_tavolo(mondo, gv, (float)pendenza_gradi, (float)gravita_forza, ha_pendenza_forza, (float)difficolta, (float)dura,
		piano_implicito, (float)nudge_time, physics_max_loops, override_physics_flipper);
}

PackedFloat32Array MotoreVPX::stato_tavolo() const
{
	PackedFloat32Array r;
	float v[16];
	const int n = mondo_vpx::stato_tavolo(mondo, v, 16);
	for (int i = 0; i < n; i++)
		r.push_back(v[i]);
	return r;
}

PackedFloat32Array MotoreVPX::leggi_collider(int id) const
{
	PackedFloat32Array r;
	float v[14];
	const int n = mondo_vpx::leggi_collider(mondo, id, v, 14);
	for (int i = 0; i < n; i++)
		r.push_back(v[i]);
	return r;
}

PackedFloat32Array MotoreVPX::leggi_buca_proprieta(int i) const
{
	PackedFloat32Array r;
	float v[8];
	const int n = mondo_vpx::leggi_buca_proprieta(mondo, i, v, 8);
	for (int k = 0; k < n; k++)
		r.push_back(v[k]);
	return r;
}

PackedFloat32Array MotoreVPX::leggi_bersaglio_proprieta(int i) const
{
	PackedFloat32Array r;
	float v[6];
	const int n = mondo_vpx::leggi_bersaglio_proprieta(mondo, i, v, 6);
	for (int k = 0; k < n; k++)
		r.push_back(v[k]);
	return r;
}

PackedFloat32Array MotoreVPX::leggi_mobile_proprieta(int i) const
{
	PackedFloat32Array r;
	float v[16];
	const int n = mondo_vpx::leggi_mobile_proprieta(mondo, i, v, 16);
	for (int k = 0; k < n; k++)
		r.push_back(v[k]);
	return r;
}

PackedFloat32Array MotoreVPX::cancello_muro_10_9(double lunghezza, double rotazione_gradi, double angolo_min_rad, int tipo)
{
	PackedFloat32Array r;
	float v[4];
	if (mondo_vpx::cancello_muro_10_9((float)lunghezza, (float)rotazione_gradi, (float)angolo_min_rad, tipo, v)) {
		for (int i = 0; i < 4; i++)
			r.push_back(v[i]);
	}
	return r;
}

PackedFloat32Array MotoreVPX::gravita_mondo() const
{
	float g[3] = {0.f, 0.f, 0.f};
	PackedFloat32Array r;
	if (!mondo || !mondo_vpx::gravita_mondo(mondo, g))
		return r;
	r.resize(3);
	r.set(0, g[0]);
	r.set(1, g[1]);
	r.set(2, g[2]);
	return r;
}

void MotoreVPX::imposta_seme(int64_t seme) { mondo_vpx::imposta_seme((uint64_t)seme); }
int64_t MotoreVPX::stato_seme() const { return (int64_t)mondo_vpx::stato_seme(); }

bool MotoreVPX::script_carica(const String &percorso)
{
#if defined(TPS_CON_SCRIPT)
#if defined(__EMSCRIPTEN__)
	(void)percorso;
	return sv_carica("") != 0;
#else
	String p = percorso;
	if (p.is_empty()) {
		// Default: libwinevbs.so.0 next to our own library (bin/ folder).
		Dl_info info;
		if (dladdr((void *)&ancora_dladdr, &info) == 0 || info.dli_fname == nullptr)
			return false;
#ifdef __ANDROID__
		p = "libwinevbs.so"; // inside the APK (lib/arm64-v8a): the system linker finds it by name
#else
		p = String(info.dli_fname).get_base_dir().path_join("libwinevbs.so.0");
#endif
	}
	return sv_carica(p.utf8().get_data()) != 0;
#endif
#else
	(void)percorso;
	return false;
#endif
}

bool MotoreVPX::script_disponibile()
{
#if defined(TPS_CON_SCRIPT)
	return script_carica(String());
#else
	return false;
#endif
}

void MotoreVPX::scossa(double angolo, double forza) { mondo_vpx::scossa((float)angolo, (float)forza); }

void *MotoreVPX::motore_script()
{
#if defined(TPS_CON_SCRIPT)
	if (!script) {
		if (!script_carica(String()))
			return nullptr;
		script = sv_crea();
	}
	return script;
#else
	return nullptr;
#endif
}

bool MotoreVPX::script_esegui(const String &testo)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	return sv_esegui(m, testo.utf8().get_data()) != 0;
#else
	(void)testo;
	return false;
#endif
}

String MotoreVPX::script_valuta(const String &espressione)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return String();
	char uscita[4096];
	uscita[0] = 0;
	if (!sv_valuta(m, espressione.utf8().get_data(), uscita, (int)sizeof(uscita)))
		return String();
	return String::utf8(uscita);
#else
	(void)espressione;
	return String();
#endif
}

bool MotoreVPX::script_orologio_gioco(int ms)
{
#if defined(TPS_CON_SCRIPT)
	if (!motore_script())
		return false;
	return sv_orologio_gioco((double)ms) != 0;
#else
	(void)ms;
	return false;
#endif
}

bool MotoreVPX::script_aggiungi_pezzo(const String &nome, int parte, const String &classe)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	if (sv_aggiungi_pezzo(m, nome.utf8().get_data(), parte) == 0)
		return false;
	if (!classe.is_empty() && sv_imposta_classe(m, parte, classe.utf8().get_data()) == 0)
		return false;
	return true;
#else
	(void)nome;
	(void)parte;
	(void)classe;
	return false;
#endif
}

bool MotoreVPX::script_aggiungi_globale(const String &nome, int parte, const String &classe)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	if (sv_aggiungi_globale(m, nome.utf8().get_data(), parte) == 0)
		return false;
	if (!classe.is_empty() && sv_imposta_classe(m, parte, classe.utf8().get_data()) == 0)
		return false;
	return true;
#else
	(void)nome;
	(void)parte;
	(void)classe;
	return false;
#endif
}

bool MotoreVPX::script_imposta_classe(int parte, const String &classe)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	return sv_imposta_classe(m, parte, classe.utf8().get_data()) != 0;
#else
	(void)parte;
	(void)classe;
	return false;
#endif
}

void MotoreVPX::script_imposta_chiamata(const Callable &c)
{
	risposta = c;
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return;
	sv_imposta_chiamata(m, &MotoreVPX::chiamata_pezzi, this);
#else
	(void)c;
#endif
}

// V1: fast script answers in C++ (same values as the GDScript path; nobody calls these -> nothing changes).
void MotoreVPX::script_consenti_veloci(bool si)
{
	veloci_consentite = si;
	letture_attive = false;
	valori_noti.clear();
	chiamate_note.clear();
	parti_tabellone.clear();
	scritture_attesa.clear();
	attesa_indice.clear();
	for (auto &kv : solo_memoria)
		kv.second.ultimi.clear();
	for (auto &kv : solo_uservalue)
		kv.second.ultimi.clear();
}

void MotoreVPX::script_azzera_veloci()
{
	raccolte.clear();
	solo_memoria.clear();
	palette_parti.clear();
	suoni_mancanti.clear();
	valori_noti.clear();
	chiamate_note.clear();
	parti_tabellone.clear();
	scritture_attesa.clear();
	attesa_indice.clear();
	bersagli_parti.clear();
	solo_uservalue.clear();
	luci_vive_id.clear();
	luci_vive.unref();
	voci_vive.clear();
	ora_ms = -1;
	palle_veloci.clear();
	uso_veloce.clear();
	letture_attive = false;
	specchi_sporchi = false;
	motore_fisica.unref();
}

void MotoreVPX::script_raccolta_veloce(int parte, const String &tipo, const PackedInt32Array &parti)
{
	Raccolta &r = raccolte[parte];
	r.tipo = tipo.utf8().get_data();
	r.parti.clear();
	r.parti.reserve((size_t)parti.size());
	for (int64_t i = 0; i < (int64_t)parti.size(); i++)
		r.parti.push_back((int)parti[i]);
}

void MotoreVPX::script_solo_memoria(int parte, const String &tipo)
{
	SoloMemoria &s = solo_memoria[parte];
	s.tipo = tipo.utf8().get_data();
	s.ultimi.clear();
}

void MotoreVPX::script_paletta_veloce(int parte, const String &tipo, int indice)
{
	PalettaParti &p = palette_parti[parte];
	p.tipo = tipo.utf8().get_data();
	p.indice = indice;
}

void MotoreVPX::script_suono_mancante(const String &nome_minuscolo)
{
	suoni_mancanti.insert(nome_minuscolo.utf8().get_data());
}

// F1: the sound now exists in the pack -> it is no longer "missing".
void MotoreVPX::script_suono_acceso(const String &nome_minuscolo)
{
	suoni_mancanti.erase(nome_minuscolo.utf8().get_data());
}

// F11: a script voice is now playing with PlaySound usesame=1, restart=0: later calls on it are updated here.
void MotoreVPX::script_voce_viva(const String &nome_minuscolo, Object *player, Object *panner, double vol, double pan, double freq,
	double volume_tavolo, const Ref<RandomNumberGenerator> &caso)
{
	if (player == nullptr || panner == nullptr)
		return;
	VoceViva &v = voci_vive[std::string(nome_minuscolo.utf8().get_data())];
	v.player = (uint64_t)player->get_instance_id();
	v.panner = (uint64_t)panner->get_instance_id();
	v.vol = vol;
	v.pan = pan;
	v.freq = freq;
	voci_volume = volume_tavolo;
	voci_caso = caso;
}

void MotoreVPX::script_voce_persa(const String &nome_minuscolo)
{
	voci_vive.erase(std::string(nome_minuscolo.utf8().get_data()));
}

void MotoreVPX::script_voci_perse()
{
	voci_vive.clear();
}

// F1: remember a value the script has just read (same variant types as chiamata_pezzi).
void MotoreVPX::script_ricorda(int parte, const String &membro_minuscolo, const Variant &valore)
{
	std::string m = membro_minuscolo.utf8().get_data();
	ValoreNoto v;
	switch (valore.get_type()) {
	case Variant::BOOL:
		v.tipo = 2;
		v.numero = (bool)valore ? 1.0 : 0.0;
		break;
	case Variant::INT:
		v.tipo = 1;
		v.numero = (double)(int64_t)valore;
		break;
	case Variant::FLOAT:
		v.tipo = 1;
		v.numero = (double)valore;
		break;
	case Variant::STRING:
		v.tipo = 3;
		v.testo = String(valore).utf8().get_data();
		break;
	case Variant::NIL:
		v.tipo = 0;
		break;
	case Variant::DICTIONARY: {
		Dictionary d = valore;
		if (d.size() != 1 || !d.has("r4")) {
			script_dimentica(parte, membro_minuscolo);
			return;
		}
		v.tipo = 6;
		v.numero = (double)d["r4"];
		break;
	}
	default:
		script_dimentica(parte, membro_minuscolo);
		return;
	}
	valori_noti[parte][m] = v;
}

void MotoreVPX::script_dimentica(int parte, const String &membro_minuscolo)
{
	auto it = valori_noti.find(parte);
	if (it != valori_noti.end())
		it->second.erase(membro_minuscolo.utf8().get_data());
}

// F7: remember the answer of a table-board call (FlexDMD). Key: parte|modo|membro| then tipo:valore; per arg,
// the same key that risposta_veloce builds from the script engine values.
void MotoreVPX::script_ricorda_chiamata(int parte, const String &membro_minuscolo, int modo, const Array &args, const Variant &risultato)
{
	parti_tabellone.insert(parte);
	std::string k;
	k.reserve(64);
	k += std::to_string(parte);
	k += '|';
	k += std::to_string(modo);
	k += '|';
	const CharString m = membro_minuscolo.utf8();
	k += m.get_data() ? m.get_data() : "";
	k += '|';
	const int n = args.size();
	for (int i = 0; i < n; i++) {
		const Variant a = args[i];
		char buf[48];
		switch (a.get_type()) {
		case Variant::NIL:
			k += "0;";
			break;
		case Variant::INT:
			snprintf(buf, sizeof buf, "1:%.17g;", (double)(int64_t)a);
			k += buf;
			break;
		case Variant::FLOAT:
			snprintf(buf, sizeof buf, "1:%.17g;", (double)a);
			k += buf;
			break;
		case Variant::BOOL:
			k += (bool)a ? "2:1;" : "2:0;";
			break;
		case Variant::STRING: {
			const String s = a;
			const CharString cs = s.utf8();
			const std::string t = cs.get_data() ? cs.get_data() : "";
			k += "3:";
			k += std::to_string(t.size());
			k += ':';
			k += t;
			k += ';';
			break;
		}
		case Variant::DICTIONARY: {
			const Dictionary d = a;
			if (d.size() != 1 || !d.has("parte"))
				return;
			const Variant p = d["parte"];
			if (p.get_type() != Variant::INT && p.get_type() != Variant::FLOAT)
				return;
			snprintf(buf, sizeof buf, "4:%d;", (int)(int64_t)p);
			k += buf;
			break;
		}
		default:
			return;
		}
	}
	ValoreNoto v;
	if (risultato.get_type() == Variant::NIL) {
		v.tipo = 0;
	} else if (risultato.get_type() == Variant::DICTIONARY) {
		const Dictionary d = risultato;
		if (d.size() == 1 && d.has("parte")) {
			const Variant p = d["parte"];
			if (p.get_type() != Variant::INT && p.get_type() != Variant::FLOAT)
				return;
			v.tipo = 4;
			v.numero = (double)(int64_t)p;
		} else if (d.has("niente")) {
			v.tipo = 8;
		} else {
			return;
		}
	} else {
		return;
	}
	chiamate_note[parte][k] = v;
}

// F7: one image changed its own figure: only its own answers are stale.
void MotoreVPX::script_dimentica_chiamate_di(int parte) { chiamate_note.erase(parte); }

void MotoreVPX::script_dimentica_chiamate()
{
	chiamate_note.clear();
}

void MotoreVPX::script_rinvia_scritture(bool si) { rinvia_scritture = si; }

void MotoreVPX::script_richiamo_scritture(const Callable &c) { richiamo_scritture = c; }

Array MotoreVPX::script_scritture_attesa()
{
	Array a;
	for (const ScritturaAttesa &s : scritture_attesa) {
		a.append((int64_t)s.parte);
		a.append(String::utf8(s.membro.c_str()));
		const UltimoValore &v = s.valore;
		if (v.tipo == 1) {
			double d = v.numero;
			if (d >= -9007199254740992.0 && d <= 9007199254740992.0 && d == (double)(int64_t)d)
				a.append((int64_t)d);
			else
				a.append(d);
		} else if (v.tipo == 2)
			a.append(v.numero != 0.0);
		else if (v.tipo == 3)
			a.append(String::utf8(v.testo.c_str()));
		else
			a.append(Variant());
	}
	scritture_attesa.clear();
	attesa_indice.clear();
	return a;
}

void MotoreVPX::script_bersaglio_veloce(int parte, int id_mondo) { bersagli_parti[parte] = id_mondo; }

// F8: pairs (parte, id): lights whose GetInPlayStateBool is answered from LuciVPX.
void MotoreVPX::script_luci_vive(const Ref<LuciVPX> &luci, const PackedInt32Array &coppie)
{
	luci_vive = luci;
	luci_vive_id.clear();
	for (int i = 0; i + 1 < coppie.size(); i += 2)
		luci_vive_id[coppie[i]] = coppie[i + 1];
}

// F21: GetInPlayIntensity and GetInPlayState answered here from LuciVPX too.
void MotoreVPX::script_luci_dirette(bool si) { luci_dirette = si; }

void MotoreVPX::script_solo_uservalue(int parte, const String &tipo)
{
	SoloMemoria &s = solo_uservalue[parte];
	s.tipo = tipo.utf8().get_data();
	s.ultimi.clear();
}

void MotoreVPX::script_ora(int ms) { ora_ms = ms; }

void MotoreVPX::script_letture_veloci(bool attive, Object *fisica, const PackedInt32Array &palle)
{
	MotoreVPX *f = Object::cast_to<MotoreVPX>(fisica);
	if (attive && f) {
		motore_fisica = Ref<MotoreVPX>(f);
		letture_attive = true;
	} else {
		motore_fisica.unref();
		letture_attive = false;
	}
	specchi_sporchi = false;
	palle_veloci.clear();
	for (int64_t i = 0; i + 2 < (int64_t)palle.size(); i += 3) {
		PallaVeloce p;
		p.parte = (int)palle[i];
		p.id_mondo = (int)palle[i + 1];
		p.id_script = (int)palle[i + 2];
		palle_veloci.push_back(p);
	}
}

void MotoreVPX::script_specchi_sporchi() { specchi_sporchi = true; }

void MotoreVPX::script_palle_scrivibili(bool si) { palle_scrivibili = si; }

void MotoreVPX::script_timer_scrivibili(bool si) { timer_scrivibili = si; }

void MotoreVPX::script_parti_timer(const PackedInt32Array &parti)
{
	parti_timer.clear();
	for (int i = 0; i < parti.size(); i++)
		parti_timer.insert((int)parti[i]);
}

void MotoreVPX::script_giro_ferma() { giro_ferma = true; }

void MotoreVPX::script_giro_azzera() { giro_sub.clear(); }

void MotoreVPX::script_palla_attiva(int parte) { palla_attiva_parte = parte; }

void MotoreVPX::giro_di_ora()
{
	giro_ora_detta = true;
	giro_ponte->call("giro_ora", giro_ms, giro_fatti);
}

// F9: same order as tavolo_vpx.gd: FireTimers(0), then 1 ms of physics. Call it with the fast reads already on
// (script_letture_veloci) and nothing waiting to be pushed into the world. Returns ms_done * 4 + reason:
// 0 = all done, 1 = the timers of the next ms have run and GDScript must finish that ms, 2 = the last ms had physics events.
int MotoreVPX::script_giro(Object *fisica, int n, const Array &attivi, const Dictionary &timer, const Array &cambi, Object *ponte, bool orologio,
	bool urti_dentro, bool cambi_dentro)
{
#if defined(TPS_CON_SCRIPT)
	MotoreVPX *f = Object::cast_to<MotoreVPX>(fisica);
	void *m = motore_script();
	if (!f || !f->mondo || !m || !ponte || n <= 0)
		return 0;
	std::vector<std::pair<int, Dictionary>> lista;
	auto rifai_lista = [&]() {
		lista.clear();
		lista.reserve((size_t)attivi.size());
		for (int64_t i = 0; i < attivi.size(); i++) {
			const Variant st = timer.get(attivi[i], Variant());
			if (st.get_type() == Variant::DICTIONARY)
				lista.emplace_back((int)(int64_t)attivi[i], (Dictionary)st);
		}
	};
	rifai_lista();
	const Variant k_int = "interval", k_next = "nextfire";
	giro_ponte = ponte;
	giro_timer = timer;
	giro_cambi_timer = cambi;
	f->giro_di = this;
	giro_fisica = false;
	giro_ferma = false;
	giro_evento = false;
	giro_fatti = 0;
	giro_urti_dentro = urti_dentro;
	int motivo = 0;
	int64_t scattati = 0;
	while (giro_fatti < n) {
		giro_ms = (int)mondo_vpx::tempo_ms(f->mondo);
		giro_ora_detta = false;
		bool prima = true;
		for (auto &voce : lista) {
			Dictionary &st = voce.second;
			const int64_t scade = (int64_t)st[k_next];
			if (scade > giro_ms || (int64_t)st[k_int] < 0)
				continue;
			if (prima) {
				prima = false;
				ora_ms = giro_ms;
				if (orologio)
					sv_orologio_gioco((double)giro_ms);
			}
			scattati++;
			auto is = giro_sub.find(voce.first);
			if (is == giro_sub.end()) {
				std::vector<SubTimer> v;
				const Array subs = ponte->call("sub_del_timer", voce.first);
				for (int64_t i = 0; i < subs.size(); i++) {
					const Array s = subs[i];
					const Array a = s[1];
					SubTimer t;
					t.nome_gd = s[0];
					t.nome = t.nome_gd.utf8();
					t.con_indice = a.size() > 0;
					t.indice = t.con_indice ? (int)(int64_t)a[0] : 0;
					v.push_back(t);
				}
				is = giro_sub.emplace(voce.first, std::move(v)).first;
			}
			for (SubTimer &t : is->second) {
				sv_valore a;
				a.tipo = 1;
				a.numero = (double)t.indice;
				a.testo = nullptr;
				const bool ok = sv_chiama_args(m, t.nome.get_data(), t.con_indice ? 1 : 0, t.con_indice ? &a : nullptr) != 0;
				if (ok)
					t.volte++;
				const char *e = ok ? "" : sv_errore(m);
				if (sv_uscita_conta(m) > 0 || (e && e[0]))
					ponte->call("giro_uscita", t.nome_gd, String::utf8(e ? e : ""));
			}
			if ((int64_t)st[k_next] == scade) {
				const int64_t passo = (int64_t)st[k_int];
				if (passo > 0) {
					int64_t nuovo = scade;
					while (nuovo <= giro_ms)
						nuovo += passo;
					st[k_next] = nuovo;
				}
			}
		}
		if (!scritture_attesa.empty() && richiamo_scritture.is_valid())
			richiamo_scritture.call();
		if (cambi_dentro && !giro_ferma && !specchi_sporchi && !cambi.is_empty()) {
			// F16: same point where GDScript applied them (Player::FireTimers, end): then the loop goes on.
			ponte->call("giro_cambi");
			rifai_lista();
		}
		if (giro_ferma || specchi_sporchi || !cambi.is_empty()) {
			if (!giro_ora_detta)
				giro_di_ora();
			motivo = 1;
			break;
		}
		giro_fisica = true;
		mondo_vpx::avanza_ms(f->mondo, 1);
		giro_fisica = false;
		giro_fatti++;
		if (giro_evento) {
			if (giro_urti_dentro && !giro_ferma && !specchi_sporchi && cambi.is_empty()) {
				// F14: the ms is closed here (the script read the live world): the loop goes on.
				rinvia_scritture = giro_rinvia_prima;
				giro_evento = false;
				giro_ponte->call("giro_urto_finito");
				continue;
			}
			motivo = 2;
			break;
		}
	}
	f->giro_di = nullptr;
	giro_ponte = nullptr;
	giro_timer = Dictionary();
	giro_cambi_timer = Array();
	if (scattati > 0) {
		Dictionary volte;
		for (auto &kv : giro_sub)
			for (SubTimer &t : kv.second)
				if (t.volte > 0) {
					volte[t.nome_gd] = (int64_t)volte.get(t.nome_gd, 0) + t.volte;
					t.volte = 0;
				}
		ponte->call("giro_conta", scattati, volte);
	}
	return giro_fatti * 4 + motivo;
#else
	(void)fisica; (void)n; (void)attivi; (void)timer; (void)cambi; (void)ponte; (void)orologio; (void)urti_dentro; (void)cambi_dentro;
	return 0;
#endif
}

Dictionary MotoreVPX::script_uso_veloce() const
{
	Dictionary d;
	for (const auto &kv : uso_veloce)
		d[String::utf8(kv.first.c_str())] = (int64_t)kv.second;
	return d;
}

int MotoreVPX::risposta_veloce(int parte, const char *membro, int modo, int nargs, const sv_valore *args, sv_valore *risultato)
{
	if (!veloci_consentite || membro == nullptr || risultato == nullptr)
		return 0;
	mondo_vpx::Mondo *mf = motore_fisica.is_valid() ? motore_fisica->mondo : nullptr;
	const bool L = letture_attive && !specchi_sporchi && mf != nullptr;

	// a. global object members (part 0)
	if (parte == 0) {
		if (L && (modo == 0 || modo == 2) && confronta_ascii(membro, "TpsBallsCount") == 0) {
			risultato->tipo = 1;
			risultato->numero = (double)palle_veloci.size();
			return 1;
		}
		if (L && (modo == 0 || modo == 2) && confronta_ascii(membro, "TpsBallAt") == 0 && nargs >= 1 && args != nullptr &&
			args[0].tipo == 1) {
			double d = args[0].numero;
			if (d == floor(d) && d >= 0.0 && d < (double)palle_veloci.size()) {
				risultato->tipo = 4;
				risultato->numero = (double)palle_veloci[(size_t)d].parte;
				return 1;
			}
			return 0;
		}
		// F14: ActiveBall answered from C++ (also during a physics event, when the world is live).
		if (L && (modo == 0 || modo == 2) && nargs == 0 && confronta_ascii(membro, "ActiveBall") == 0 &&
			palla_attiva_parte >= 0) {
			bool c_e = false;
			for (const PallaVeloce &pv : palle_veloci)
				if (pv.parte == palla_attiva_parte) {
					c_e = true;
					break;
				}
			if (c_e) {
				risultato->tipo = 4;
				risultato->numero = (double)palla_attiva_parte;
				uso_veloce[std::string("globale.activeball:") + std::to_string(modo)]++;
				return 1;
			}
		}
		if (letture_attive && ora_ms >= 0 && modo == 0 && confronta_ascii(membro, "GameTime") == 0) {
			risultato->tipo = 1;
			risultato->numero = (double)ora_ms;
			uso_veloce["globale.gametime:0"]++;
			return 1;
		}
		// F11: PlaySound on a script voice already playing (usesame=1, restart=0, loop): update the players here.
		if (modo == 2 && !voci_vive.empty() && confronta_ascii(membro, "PlaySound") == 0 && nargs >= 8 && args != nullptr &&
			args[0].tipo == 3 && args[0].testo != nullptr) {
			std::string basso;
			bool ascii = true;
			for (const unsigned char *p = (const unsigned char *)args[0].testo; *p; ++p) {
				if (*p >= 128) {
					ascii = false;
					break;
				}
				basso.push_back((char)(*p >= 'A' && *p <= 'Z' ? *p + 32 : *p));
			}
			if (!ascii)
				return 0;
			auto iv = voci_vive.find(basso);
			if (iv == voci_vive.end())
				return 0;
			bool tipi_ok = true;
			for (int i = 1; i <= 5 && tipi_ok; i++)
				if (args[i].tipo != 1 && args[i].tipo != 6)
					tipi_ok = false;
			if (tipi_ok && nargs > 8 && args[8].tipo != 1 && args[8].tipo != 6)
				tipi_ok = false;
			for (int i = 6; i <= 7 && tipi_ok; i++)
				if (args[i].tipo != 1 && args[i].tipo != 2 && args[i].tipo != 6)
					tipi_ok = false;
			if (!tipi_ok)
				return 0;
			const bool usesame = args[6].numero != 0.0;
			const bool restart = args[7].numero != 0.0;
			if (!usesame || restart)
				return 0;
			if ((int)args[1].numero >= 0)
				return 0;
			const VoceViva vv = iv->second;
			AudioStreamPlayer *player = Object::cast_to<AudioStreamPlayer>(ObjectDB::get_instance(vv.player));
			AudioEffectPanner *panner = Object::cast_to<AudioEffectPanner>(ObjectDB::get_instance(vv.panner));
			if (player == nullptr || panner == nullptr || !player->is_playing()) {
				voci_vive.erase(iv);
				return 0;
			}
			const double volume = args[2].numero, pan_arg = args[3].numero, randompitch = args[4].numero;
			const int pitch = (int)args[5].numero;
			const double rndh = voci_caso.is_valid() ? (double)voci_caso->randf() : 0.0;   // same two draws as the GDScript path, always
			const double rndl = voci_caso.is_valid() ? (double)voci_caso->randf() : 0.0;
			const double guadagno = sqrt(CLAMP((vv.vol + volume) * voci_volume, 0.0, 1.0));
			const double p = CLAMP(vv.pan + pan_arg, -1.0, 1.0);
			const double pan_curva = p < 0.0 ? -pow(-p, 0.1) : pow(p, 0.1);
			double tono = 1.0;
			if (vv.freq > 0.0) {
				double nuova = vv.freq + (double)pitch;
				if (randompitch > 0.0)
					nuova *= 1.0 + (randompitch * rndh * rndh) - (randompitch * rndl * rndl * 0.5);
				tono = nuova / vv.freq;
			}
			player->set_volume_db(UtilityFunctions::linear_to_db(CLAMP(guadagno, 0.0001, 4.0)));
			player->set_pitch_scale(MAX(tono, 0.001));
			panner->set_pan(CLAMP(pan_curva, -1.0, 1.0));
			risultato->tipo = 0;
			uso_veloce["globale.playsound:2"]++;
			return 1;
		}
		if (modo == 2 && confronta_ascii(membro, "StopSound") == 0 && nargs >= 1 && args != nullptr && args[0].tipo == 3) {
			const char *t = args[0].testo;
			if (t != nullptr) {
				std::string basso;
				bool ascii = true;
				for (const unsigned char *p = (const unsigned char *)t; *p; ++p) {
					if (*p >= 128) {
						ascii = false;
						break;
					}
					basso.push_back((char)(*p >= 'A' && *p <= 'Z' ? *p + 32 : *p));
				}
				if (ascii && suoni_mancanti.find(basso) != suoni_mancanti.end()) {
					risultato->tipo = 0;
					uso_veloce["globale.stopsound:2"]++;
					return 1;
				}
			}
		}
		return 0;
	}

	// F7: table board (FlexDMD): repeated calls give back the remembered answer
	if (parti_tabellone.find(parte) != parti_tabellone.end()) {
		chiave_veloce.clear();
		chiave_veloce += std::to_string(parte);
		chiave_veloce += '|';
		chiave_veloce += std::to_string(modo);
		chiave_veloce += '|';
		for (const unsigned char *p = (const unsigned char *)membro; *p; ++p)
			chiave_veloce.push_back((char)(*p >= 'A' && *p <= 'Z' ? *p + 32 : *p));
		chiave_veloce += '|';
		bool ok = true;
		for (int i = 0; i < nargs; i++) {
			if (args == nullptr) {
				ok = false;
				break;
			}
			const sv_valore &v = args[i];
			if (v.tipo == 0) {
				chiave_veloce += "0;";
			} else if (v.tipo == 1 || v.tipo == 6) {
				char buf[48];
				snprintf(buf, sizeof buf, "1:%.17g;", v.numero);
				chiave_veloce += buf;
			} else if (v.tipo == 2) {
				chiave_veloce += v.numero != 0.0 ? "2:1;" : "2:0;";
			} else if (v.tipo == 3) {
				const std::string t = v.testo ? v.testo : "";
				chiave_veloce += "3:";
				chiave_veloce += std::to_string(t.size());
				chiave_veloce += ':';
				chiave_veloce += t;
				chiave_veloce += ';';
			} else if (v.tipo == 4) {
				char buf[48];
				snprintf(buf, sizeof buf, "4:%d;", (int)v.numero);
				chiave_veloce += buf;
			} else {
				ok = false;
				break;
			}
		}
		if (ok) {
			const auto &note = chiamate_note[parte];
			auto ic = note.find(chiave_veloce);
			if (ic != note.end()) {
				const ValoreNoto &v = ic->second;
				risultato->tipo = v.tipo;
				risultato->numero = v.numero;
				risultato->testo = nullptr;
				uso_veloce["tabellone.ricordato"]++;
				return 1;
			}
		}
	}

	// b. known collection: _valore(index)
	auto ir = raccolte.find(parte);
	if (ir != raccolte.end() && modo == 2 && confronta_ascii(membro, "_valore") == 0 && nargs >= 1 && args != nullptr &&
		args[0].tipo == 1) {
		double d = args[0].numero;
		if (d == floor(d) && d >= 0.0 && d < (double)ir->second.parti.size()) {
			risultato->tipo = 4;
			risultato->numero = (double)ir->second.parti[(size_t)d];
			uso_veloce[ir->second.tipo + "._valore:2"]++;
			return 1;
		}
	}
	if (ir != raccolte.end()) {
		if (modo == 2 && confronta_ascii(membro, "Item") == 0 && nargs >= 1 && args != nullptr && args[0].tipo == 1) {
			double d = args[0].numero;
			if (d == floor(d) && d >= 0.0 && d < (double)ir->second.parti.size()) {
				risultato->tipo = 4;
				risultato->numero = (double)ir->second.parti[(size_t)d];
				uso_veloce[ir->second.tipo + ".item:2"]++;
				return 1;
			}
		}
		if ((modo == 0 || modo == 2) && confronta_ascii(membro, "Count") == 0 && nargs == 0) {
			risultato->tipo = 1;
			risultato->numero = (double)ir->second.parti.size();
			uso_veloce[ir->second.tipo + ".count:" + std::to_string(modo)]++;
			return 1;
		}
	}

	// f. remembered script values (lights, flashers, primitives)
	if (modo == 0 && nargs == 0) {
		auto iv = valori_noti.find(parte);
		if (iv != valori_noti.end()) {
			auto im = iv->second.find(membro_minuscolo(membro));
			if (im != iv->second.end()) {
				const ValoreNoto &v = im->second;
				risultato->tipo = v.tipo;
				risultato->numero = v.numero;
				risultato->testo = (v.tipo == 3) ? v.testo.c_str() : nullptr;
				uso_veloce["valore_noto:0"]++;
				return 1;
			}
		}
	}

	// F8: live light: Light::GetInPlayStateBool, straight from LuciVPX (same object the 2D light director uses)
	if ((modo == 0 || modo == 2) && nargs == 0 && !luci_vive_id.empty()) {
		auto il = luci_vive_id.find(parte);
		if (il != luci_vive_id.end() && confronta_ascii(membro, "GetInPlayStateBool") == 0 && luci_vive.is_valid()) {
			risultato->tipo = 2;
			risultato->numero = luci_vive->accesa(il->second) ? 1.0 : 0.0;
			uso_veloce["light.getinplaystatebool:0"]++;
			return 1;
		}
		if (luci_dirette && il != luci_vive_id.end() && luci_vive.is_valid()) {
			if (confronta_ascii(membro, "GetInPlayIntensity") == 0) {
				risultato->tipo = 6;
				risultato->numero = (double)(float)luci_vive->intensita(il->second);
				uso_veloce["light.getinplayintensity:0"]++;
				return 1;
			}
			if (confronta_ascii(membro, "GetInPlayState") == 0) {
				risultato->tipo = 6;
				risultato->numero = (double)(float)luci_vive->stato(il->second);
				uso_veloce["light.getinplaystate:0"]++;
				return 1;
			}
		}
	}

	// F20: timers during the ms loop: HitTimer state read and written here, same rules as _timer_enabled/_timer_interval (GDScript)
	if (timer_scrivibili && giro_ponte != nullptr && !giro_fisica && modo <= 2) {
		const bool di_tipo = parti_timer.count(parte) > 0;
		const bool acceso = confronta_ascii(membro, "TimerEnabled") == 0 || (di_tipo && confronta_ascii(membro, "Enabled") == 0);
		const bool interv = confronta_ascii(membro, "TimerInterval") == 0 || (di_tipo && confronta_ascii(membro, "Interval") == 0);
		if (acceso || interv) {
			const Variant vst = giro_timer.get(parte, Variant());
			if (vst.get_type() == Variant::DICTIONARY) {
				Dictionary st = vst;
				if ((modo == 0 || modo == 2) && nargs == 0) {
					if (interv && (bool)st.get("noto_interval", false)) {
						risultato->tipo = 1;
						risultato->numero = (double)(int64_t)st["raw"];
						uso_veloce["timer.letto:0"]++;
						return 1;
					}
					if (acceso && (bool)st.get("noto_enabled", false)) {
						risultato->tipo = 2;
						risultato->numero = (bool)st["enabled"] ? 1.0 : 0.0;
						uso_veloce["timer.letto:0"]++;
						return 1;
					}
				}
				if (modo == 1 && nargs >= 1 && args != nullptr &&
					(args[0].tipo == 1 || args[0].tipo == 2 || args[0].tipo == 6)) {
					if (interv) {
						int64_t iv;
						if (args[0].tipo == 2)
							iv = args[0].numero != 0.0 ? 1 : 0;
						else
							iv = (int64_t)args[0].numero;
						int64_t eff = iv >= 0 ? std::max<int64_t>(iv, 1) : std::max<int64_t>(-2, iv);
						st["raw"] = iv;
						st["noto_interval"] = true;
						st["interval"] = eff;
						st["nextfire"] = (int64_t)giro_ms + eff;
					} else {
						bool ab = args[0].tipo == 2 ? args[0].numero != 0.0 : (int64_t)args[0].numero != 0;
						if (ab != (bool)st["enabled"]) {
							if (ab)
								st["nextfire"] = (int64_t)giro_ms + (int64_t)st["interval"];
							else
								st["nextfire"] = (int64_t)0xFFFFFFFF;
							Array c;
							c.append(parte);
							c.append(ab);
							giro_cambi_timer.append(c);
						}
						st["enabled"] = ab;
						st["noto_enabled"] = true;
					}
					risultato->tipo = 0;
					uso_veloce["timer.scritto:1"]++;
					return 1;
				}
			}
		}
	}

	// F5: IsDropped of targets from the world
	if (L && modo == 0 && nargs == 0) {
		auto ib = bersagli_parti.find(parte);
		if (ib != bersagli_parti.end() && confronta_ascii(membro, "IsDropped") == 0) {
			float o[6];
			if (mondo_vpx::stato_bersaglio(mf, ib->second, o, 6) < 1)
				return 0;
			risultato->tipo = 2;
			risultato->numero = o[0] > 0.5f ? 1.0 : 0.0;
			uso_veloce["hittarget.isdropped:0"]++;
			return 1;
		}
	}

	// c. known flipper: CurrentAngle, StartAngle, EndAngle
	auto ip = palette_parti.find(parte);
	if (ip != palette_parti.end() && L && modo == 0) {
		const PalettaParti &pp = ip->second;
		if (confronta_ascii(membro, "CurrentAngle") == 0) {
			mondo_vpx::StatoPaletta sp = mondo_vpx::leggi_paletta(mf, pp.indice);
			float valore = (float)((double)sp.angolo * (double)(float)(180.0 / M_PI));
			risultato->tipo = 6;
			risultato->numero = (double)valore;
			uso_veloce[pp.tipo + ".currentangle:0"]++;
			return 1;
		}
		if (confronta_ascii(membro, "StartAngle") == 0 || confronta_ascii(membro, "EndAngle") == 0) {
			bool inizio = confronta_ascii(membro, "StartAngle") == 0;
			float v = 0.0f;
			if (!mondo_vpx::leggi_paletta_proprieta(mf, pp.indice, inizio ? "startangle" : "endangle", v))
				return 0;
			risultato->tipo = 6;
			risultato->numero = (double)v;
			uso_veloce[pp.tipo + (inizio ? ".startangle:0" : ".endangle:0")]++;
			return 1;
		}
	}

	// d. ball: X Y Z VelX VelY VelZ ID
	if (L && modo == 0) {
		for (const PallaVeloce &pv : palle_veloci) {
			if (pv.parte != parte)
				continue;
			if (confronta_ascii(membro, "ID") == 0) {
				risultato->tipo = 1;
				risultato->numero = (double)pv.id_script;
				uso_veloce["ball.id:0"]++;
				return 1;
			}
			int campo = -1;
			bool vel = false;
			if (confronta_ascii(membro, "X") == 0)
				campo = 0;
			else if (confronta_ascii(membro, "Y") == 0)
				campo = 1;
			else if (confronta_ascii(membro, "Z") == 0)
				campo = 2;
			else if (confronta_ascii(membro, "VelX") == 0) {
				campo = 0;
				vel = true;
			} else if (confronta_ascii(membro, "VelY") == 0) {
				campo = 1;
				vel = true;
			} else if (confronta_ascii(membro, "VelZ") == 0) {
				campo = 2;
				vel = true;
			}
			if (campo >= 0) {
				mondo_vpx::StatoPalla s;
				if (!mondo_vpx::leggi_palla(mf, pv.id_mondo, s))
					return 0;
				risultato->tipo = 6;
				risultato->numero = (double)(vel ? s.vel[campo] : s.pos[campo]);
				uso_veloce["ball." + membro_minuscolo(membro) + ":0"]++;
				return 1;
			}
			break;
		}
	}

	// F19: ball write (X Y Z VelX VelY VelZ) during the ms loop, straight into the world: same mondo_vpx::scrivi_palla
	// the GDScript path ends in, so the loop does not have to stop.
	if (L && palle_scrivibili && modo == 1 && giro_ponte != nullptr && nargs >= 1 && args != nullptr &&
		(args[0].tipo == 1 || args[0].tipo == 6)) {
		for (const PallaVeloce &pv : palle_veloci) {
			if (pv.parte != parte)
				continue;
			int campo = -1;
			bool vel = false;
			if (confronta_ascii(membro, "X") == 0)
				campo = 0;
			else if (confronta_ascii(membro, "Y") == 0)
				campo = 1;
			else if (confronta_ascii(membro, "Z") == 0)
				campo = 2;
			else if (confronta_ascii(membro, "VelX") == 0) {
				campo = 0;
				vel = true;
			} else if (confronta_ascii(membro, "VelY") == 0) {
				campo = 1;
				vel = true;
			} else if (confronta_ascii(membro, "VelZ") == 0) {
				campo = 2;
				vel = true;
			}
			if (campo >= 0) {
				mondo_vpx::StatoPalla s;
				if (!mondo_vpx::leggi_palla(mf, pv.id_mondo, s))
					return 0;
				if (vel)
					s.vel[campo] = (float)args[0].numero;
				else
					s.pos[campo] = (float)args[0].numero;
				mondo_vpx::scrivi_palla(mf, pv.id_mondo, s.pos, s.vel, s.angmom, s.presa);
				giro_ponte->call("giro_palla_scritta");
				risultato->tipo = 0;
				uso_veloce["ball." + membro_minuscolo(membro) + ":1"]++;
				return 1;
			}
			break;
		}
	}

	// e. memory-only part: same-value write
	auto is = solo_memoria.find(parte);
	if (is != solo_memoria.end() && modo == 1 && nargs >= 1 && args != nullptr) {
		int t = args[0].tipo;
		if ((t == 0 || t == 1 || t == 2 || t == 3) && membro_memorizzabile(membro)) {
			std::string m = membro_minuscolo(membro);
			auto iu = is->second.ultimi.find(m);
			if (iu != is->second.ultimi.end() && iu->second.tipo == t) {
				bool uguale = true;
				if (t == 1 || t == 2)
					uguale = (iu->second.numero == args[0].numero);
				else if (t == 3)
					uguale = (iu->second.testo == std::string(args[0].testo ? args[0].testo : ""));
				if (uguale) {
					risultato->tipo = 0;
					uso_veloce[is->second.tipo + "." + m + ":1"]++;
					return 1;
				}
			}
			if (rinvia_scritture && letture_attive) {
				UltimoValore u;
				u.tipo = t;
				u.numero = args[0].numero;
				u.testo = (t == 3 && args[0].testo) ? std::string(args[0].testo) : std::string();
				is->second.ultimi[m] = u;
				auto &indice = attesa_indice[parte];
				auto ia = indice.find(m);
				if (ia != indice.end()) {
					scritture_attesa[ia->second].valore = u;
				} else {
					ScritturaAttesa s;
					s.parte = parte;
					s.membro = m;
					s.valore = u;
					indice[m] = scritture_attesa.size();
					scritture_attesa.push_back(s);
				}
				auto iv = valori_noti.find(parte);
				if (iv != valori_noti.end())
					iv->second.erase(m);
				risultato->tipo = 0;
				uso_veloce[is->second.tipo + "." + m + ":1"]++;
				return 1;
			}
		}
	}
	// F5: UserValue equal write on walls and targets
	auto iusv = solo_uservalue.find(parte);
	if (iusv != solo_uservalue.end() && modo == 1 && nargs >= 1 && args != nullptr &&
		membro_solo_scritto(iusv->second.tipo, membro)) {
		int t = args[0].tipo;
		if (t == 0 || t == 1 || t == 2 || t == 3 || t == 6) {
			auto ium = iusv->second.ultimi.find(membro_minuscolo(membro));
			if (ium != iusv->second.ultimi.end() && ium->second.tipo == t) {
				bool uguale = true;
				if (t == 1 || t == 2 || t == 6)
					uguale = (ium->second.numero == args[0].numero);
				else if (t == 3)
					uguale = (ium->second.testo == std::string(args[0].testo ? args[0].testo : ""));
				if (uguale) {
					risultato->tipo = 0;
					uso_veloce[iusv->second.tipo + "." + membro_minuscolo(membro) + ":1"]++;
					return 1;
				}
			}
		}
	}
	return 0;
}

bool MotoreVPX::script_chiama(const String &sub)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	return sv_chiama(m, sub.utf8().get_data()) != 0;
#else
	(void)sub;
	return false;
#endif
}

bool MotoreVPX::script_chiama_args(const String &sub, const Array &args)
{
#if defined(TPS_CON_SCRIPT)
	void *m = motore_script();
	if (!m)
		return false;
	const int n = args.size();
	std::vector<sv_valore> valori((size_t)n);
	std::vector<CharString> testi((size_t)n);
	for (int i = 0; i < n; i++) {
		sv_valore &v = valori[(size_t)i];
		v.tipo = 0;
		v.numero = 0.0;
		v.testo = nullptr;
		Variant a = args[i];
		switch (a.get_type()) {
		case Variant::BOOL:
			v.tipo = 2;
			v.numero = (bool)a ? 1.0 : 0.0;
			break;
		case Variant::INT:
			v.tipo = 1;
			v.numero = (double)(int64_t)a;
			break;
		case Variant::FLOAT:
			v.tipo = 1;
			v.numero = (double)a;
			break;
		case Variant::STRING:
			v.tipo = 3;
			testi[(size_t)i] = String(a).utf8();
			v.testo = testi[(size_t)i].get_data();
			break;
		case Variant::DICTIONARY: {
			Dictionary d = a;
			if (d.has("parte")) {
				v.tipo = 4;
				v.numero = (double)(int64_t)d["parte"];
			} else if (d.has("estraneo")) {
				v.tipo = 5;
				v.numero = (double)(int64_t)d["estraneo"];
			}
			break;
		}
		default:
			break;
		}
	}
	return sv_chiama_args(m, sub.utf8().get_data(), n, n > 0 ? valori.data() : nullptr) != 0;
#else
	(void)sub;
	(void)args;
	return false;
#endif
}

PackedStringArray MotoreVPX::script_uscita()
{
	PackedStringArray r;
#if defined(TPS_CON_SCRIPT)
	if (!script)
		return r;
	const int n = sv_uscita_conta(script);
	for (int i = 0; i < n; i++)
		r.push_back(String::utf8(sv_uscita(script, i)));
	sv_uscita_svuota(script);
#endif
	return r;
}

String MotoreVPX::script_errore()
{
#if defined(TPS_CON_SCRIPT)
	if (!script)
		return String();
	return String::utf8(sv_errore(script));
#else
	return String();
#endif
}

void MotoreVPX::piano(Vector3 n, double d, PackedFloat32Array mat)
{
	const float nv[3] = {(float)n.x, (float)n.y, (float)n.z};
	mondo_vpx::piano(mondo, nv, (float)d, mat_da(mat));
}

void MotoreVPX::vetro(Vector3 n, double d, PackedFloat32Array mat)
{
	const float nv[3] = {(float)n.x, (float)n.y, (float)n.z};
	mondo_vpx::vetro(mondo, nv, (float)d, mat_da(mat));
}

void MotoreVPX::limite_velocita(double massimo, int ogni_ms) { mondo_vpx::limite_velocita(mondo, (float)massimo, ogni_ms); }
int MotoreVPX::parte(int genere) { return mondo_vpx::parte(mondo, genere); }
void MotoreVPX::dati_bumper(int p, double forza, double soglia, bool ev) { mondo_vpx::dati_bumper(mondo, p, (float)forza, (float)soglia, ev); }
void MotoreVPX::dati_bumper_anim(int p, double x, double y, double height_scale, double ring_speed, double ring_drop_offset, bool enable_skirt_animation)
{
	mondo_vpx::dati_bumper_anim(mondo, p, (float)x, (float)y, (float)height_scale, (float)ring_speed, (float)ring_drop_offset, enable_skirt_animation);
}
void MotoreVPX::dati_trigger(int p, double radius, int shape, double anim_speed)
{
	mondo_vpx::dati_trigger(mondo, p, (float)radius, shape, (float)anim_speed);
}
void MotoreVPX::anima_fotogramma(double ms) { mondo_vpx::anima_fotogramma(mondo, (float)ms); }
PackedFloat32Array MotoreVPX::anim_bumper(int p) const
{
	PackedFloat32Array r;
	float v[3];
	if (mondo_vpx::anim_bumper(mondo, p, v)) {
		r.push_back(v[0]);
		r.push_back(v[1]);
		r.push_back(v[2]);
	}
	return r;
}
double MotoreVPX::anim_trigger(int p) const
{
	float v = 0.f;
	if (mondo_vpx::anim_trigger(mondo, p, v))
		return (double)v;
	return NAN;
}
PackedFloat32Array MotoreVPX::anim_bumper_pids(const PackedInt32Array &pids) const
{
	PackedFloat32Array r;
	r.resize(pids.size() * 3);
	for (int64_t i = 0; i < pids.size(); i++) {
		float v[3];
		if (mondo_vpx::anim_bumper(mondo, (int)pids[i], v)) {
			r[i * 3] = v[0];
			r[i * 3 + 1] = v[1];
			r[i * 3 + 2] = v[2];
		}
	}
	return r;
}
PackedFloat32Array MotoreVPX::anim_trigger_pids(const PackedInt32Array &pids) const
{
	PackedFloat32Array r;
	r.resize(pids.size());
	for (int64_t i = 0; i < pids.size(); i++) {
		float v = 0.f;
		if (mondo_vpx::anim_trigger(mondo, (int)pids[i], v))
			r[i] = v;
	}
	return r;
}
void MotoreVPX::dati_fionda(int p, double soglia) { mondo_vpx::dati_fionda(mondo, p, (float)soglia); }

int MotoreVPX::linea(int p, int tipo, Vector2 v1, Vector2 v2, double zl, double zh, bool end_tol, PackedFloat32Array mat)
{
	const float a[2] = {(float)v1.x, (float)v1.y}, b[2] = {(float)v2.x, (float)v2.y};
	return mondo_vpx::linea(mondo, p, tipo, a, b, (float)zl, (float)zh, end_tol, mat_da(mat));
}

int MotoreVPX::fionda(int p, Vector2 v1, Vector2 v2, double zl, double zh, double forza, PackedFloat32Array mat)
{
	const float a[2] = {(float)v1.x, (float)v1.y}, b[2] = {(float)v2.x, (float)v2.y};
	return mondo_vpx::fionda(mondo, p, a, b, (float)zl, (float)zh, (float)forza, mat_da(mat));
}

int MotoreVPX::cerchio(int p, int tipo, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat)
{
	const float cv[2] = {(float)c.x, (float)c.y};
	return mondo_vpx::cerchio(mondo, p, tipo, cv, (float)r, (float)zl, (float)zh, mat_da(mat));
}

int MotoreVPX::bumper(int p, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat)
{
	const float cv[2] = {(float)c.x, (float)c.y};
	return mondo_vpx::bumper(mondo, p, cv, (float)r, (float)zl, (float)zh, mat_da(mat));
}

int MotoreVPX::linea_z(int p, int tipo, Vector2 xy, double zl, double zh, PackedFloat32Array mat)
{
	const float v[2] = {(float)xy.x, (float)xy.y};
	return mondo_vpx::linea_z(mondo, p, tipo, v, (float)zl, (float)zh, mat_da(mat));
}

int MotoreVPX::punto(int p, int tipo, Vector3 q, PackedFloat32Array mat)
{
	const float v[3] = {(float)q.x, (float)q.y, (float)q.z};
	return mondo_vpx::punto(mondo, p, tipo, v, mat_da(mat));
}

int MotoreVPX::linea_3d(int p, int tipo, Vector3 a, Vector3 b, PackedFloat32Array mat)
{
	const float av[3] = {(float)a.x, (float)a.y, (float)a.z}, bv[3] = {(float)b.x, (float)b.y, (float)b.z};
	return mondo_vpx::linea_3d(mondo, p, tipo, av, bv, mat_da(mat));
}

int MotoreVPX::triangolo(int p, int tipo, Vector3 a, Vector3 b, Vector3 c, Vector3 atteso, PackedFloat32Array mat)
{
	const float av[3] = {(float)a.x, (float)a.y, (float)a.z}, bv[3] = {(float)b.x, (float)b.y, (float)b.z};
	const float cv[3] = {(float)c.x, (float)c.y, (float)c.z}, nv[3] = {(float)atteso.x, (float)atteso.y, (float)atteso.z};
	bool g = false;
	const int r = mondo_vpx::triangolo(mondo, p, tipo, av, bv, cv, nv, mat_da(mat), g);
	if (g)
		girati++;
	return r;
}

int MotoreVPX::poligono(int p, int tipo, PackedVector3Array pts, Vector3 atteso, PackedFloat32Array mat)
{
	std::vector<float> xyz;
	xyz.reserve(pts.size() * 3);
	for (int i = 0; i < pts.size(); i++) {
		xyz.push_back((float)pts[i].x);
		xyz.push_back((float)pts[i].y);
		xyz.push_back((float)pts[i].z);
	}
	const float nv[3] = {(float)atteso.x, (float)atteso.y, (float)atteso.z};
	bool g = false;
	const int r = mondo_vpx::poligono(mondo, p, tipo, xyz.data(), (int)pts.size(), nv, mat_da(mat), g);
	if (g)
		girati++;
	return r;
}

int MotoreVPX::sensore_linea(int p, Vector2 v1, Vector2 v2, double zl, double zh, PackedFloat32Array mat)
{
	const float a[2] = {(float)v1.x, (float)v1.y}, b[2] = {(float)v2.x, (float)v2.y};
	return mondo_vpx::sensore_linea(mondo, p, a, b, (float)zl, (float)zh, mat_da(mat));
}

int MotoreVPX::sensore_cerchio(int p, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat)
{
	const float cv[2] = {(float)c.x, (float)c.y};
	return mondo_vpx::sensore_cerchio(mondo, p, cv, (float)r, (float)zl, (float)zh, mat_da(mat));
}

// dati: [cx, cy, base radius, end radius, length, start angle, end angle (radians), mass, strength, return, coil
// ramp up, torque damping, damping angle (degrees), elasticity, falloff, friction, scatter (degrees), zlow, zhigh]
int MotoreVPX::paletta(int p, PackedFloat32Array a, bool attiva)
{
	if (a.size() < 19)
		return -1;
	mondo_vpx::Paletta d;
	d.centro[0] = a[0]; d.centro[1] = a[1];
	d.raggio_base = a[2]; d.raggio_punta = a[3]; d.lunghezza = a[4];
	d.angolo_inizio = a[5]; d.angolo_fine = a[6];
	// P1f: the exact degrees of the bake (a[19], a[20], optional) for the Flipper m_d of the world
	d.angolo_inizio_gradi = a.size() > 19 ? a[19] : a[5];
	d.angolo_fine_gradi = a.size() > 20 ? a[20] : a[6];
	d.massa = a[7]; d.forza = a[8]; d.ritorno = a[9]; d.salita = a[10]; d.smorzamento = a[11]; d.angolo_smorzamento = a[12];
	d.elasticita = a[13]; d.calo = a[14]; d.attrito = a[15]; d.dispersione = a[16];
	d.zlow = a[17]; d.zhigh = a[18];
	// E12 (Passo 4): flipper_radius_min, altezza, override_physics (facoltativi: cotture vecchie senza)
	d.raggio_min = a.size() > 21 ? a[21] : 0.f;
	d.altezza = a.size() > 22 ? a[22] : 50.f;
	d.override_physics = a.size() > 23 ? (int)lroundf(a[23]) : 0;
	return mondo_vpx::paletta(mondo, p, d, attiva);
}

void MotoreVPX::premi(int i, bool su) { mondo_vpx::premi(mondo, i, su); }

bool MotoreVPX::imposta_molla(int i, const String &chiave, double valore)
{
	return mondo_vpx::imposta_molla(mondo, i, chiave.utf8().get_data(), (float)valore);
}

bool MotoreVPX::imposta_paletta(int i, const String &chiave, double valore)
{
	return mondo_vpx::imposta_paletta(mondo, i, chiave.utf8().get_data(), (float)valore);
}

double MotoreVPX::leggi_paletta_proprieta(int i, const String &chiave) const
{
	float v = 0.f;
	if (!mondo_vpx::leggi_paletta_proprieta(mondo, i, chiave.utf8().get_data(), v))
		return (double)NAN;
	return (double)v;
}

PackedFloat32Array MotoreVPX::stato_paletta(int i) const
{
	const mondo_vpx::StatoPaletta s = mondo_vpx::leggi_paletta(mondo, i);
	PackedFloat32Array r;
	r.resize(5);
	r.set(0, s.angolo);
	r.set(1, s.velocita);
	r.set(2, s.momento);
	r.set(3, s.premuta ? 1.f : 0.f);
	r.set(4, s.attiva ? 1.f : 0.f);
	return r;
}

void MotoreVPX::scrivi_paletta(int i, double a, double v, double mo) { mondo_vpx::scrivi_paletta(mondo, i, (float)a, (float)v, (float)mo); }

// dati: [cx, cy, length, height, rotation, angle min, angle max (degrees), damping, elasticity, surface height, visible]
int MotoreVPX::spinner(int p, PackedFloat32Array a, PackedFloat32Array mat)
{
	if (a.size() < 11)
		return -1;
	mondo_vpx::DatiSpinner d{{a[0], a[1]}, a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10] > 0.5f};
	return mondo_vpx::spinner(mondo, p, d, mat_da(mat));
}

// dati: [cx, cy, length, height, rotation, angle min, angle max (radians), damping, gravity factor, surface height,
// two way, collidable, gate type]
int MotoreVPX::cancello(int p, PackedFloat32Array a, int muro, PackedFloat32Array mat)
{
	if (a.size() < 13)
		return -1;
	mondo_vpx::DatiCancello d{{a[0], a[1]}, a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10] > 0.5f, a[11] > 0.5f, (int)a[12]};
	return mondo_vpx::cancello(mondo, p, d, muro, mat_da(mat));
}

void MotoreVPX::muro_cancello(int cancello, int muro) { mondo_vpx::muro_cancello(mondo, cancello, muro); }

// dati: [x, y, x2, surface height, frame top, frame bottom, scatter velocity, park position, fire speed, mech strength,
// momentum transfer, auto plunger, mech plunger, pull speed]
int MotoreVPX::molla(int p, PackedFloat32Array a, PackedFloat32Array mat)
{
	if (a.size() < 19)
		return -1;
	mondo_vpx::DatiMolla d{a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11] > 0.5f, a[12] > 0.5f, a[13],
		a[14], a[15], a[16], (int)lroundf(a[17]), a[18]};
	return mondo_vpx::molla(mondo, p, d, mat_da(mat));
}

PackedFloat32Array MotoreVPX::stato_mobile(int i) const
{
	float o[8];
	const int n = mondo_vpx::stato_mobile(mondo, i, o, 8);
	PackedFloat32Array r;
	r.resize(n);
	for (int k = 0; k < n; k++)
		r.set(k, o[k]);
	return r;
}

void MotoreVPX::scrivi_mobile(int i, PackedFloat32Array v)
{
	std::vector<float> a(v.size());
	for (int k = 0; k < v.size(); k++)
		a[k] = v[k];
	mondo_vpx::scrivi_mobile(mondo, i, a.data(), (int)a.size());
}

void MotoreVPX::apri_cancello(int i, bool v) { mondo_vpx::apri_cancello(mondo, i, v); }
void MotoreVPX::tira_molla(int i) { mondo_vpx::tira_molla(mondo, i); }
void MotoreVPX::lascia_molla(int i) { mondo_vpx::lascia_molla(mondo, i); }

// dati: [cx, cy, radius (reduced by VPX), zlow, zhigh, hit accuracy, scatter (degrees), fall through, legacy, enabled]
int MotoreVPX::buca(int p, PackedFloat32Array a, PackedFloat32Array mat)
{
	if (a.size() < 10)
		return -1;
	mondo_vpx::DatiBuca d{{a[0], a[1]}, a[2], a[3], a[4], a[5], a[6], a[7] > 0.5f, a[8] > 0.5f, a[9] > 0.5f};
	return mondo_vpx::buca(mondo, p, d, mat_da(mat));
}

int MotoreVPX::buca_crea_palla(int i, double r, double m) { return mondo_vpx::buca_crea_palla(mondo, i, (float)r, (float)m); }
void MotoreVPX::buca_calcia(int i, double a, double v, double inc, Vector3 s) { mondo_vpx::buca_calcia(mondo, i, (float)a, (float)v, (float)inc, (float)s.x, (float)s.y, (float)s.z); }
int MotoreVPX::buca_distruggi_palla(int i) { return mondo_vpx::buca_distruggi_palla(mondo, i); }

PackedInt32Array MotoreVPX::buca_stato(int i) const
{
	int presa = -1, ultima = -1;
	mondo_vpx::buca_stato(mondo, i, presa, ultima);
	PackedInt32Array r;
	r.push_back(presa);
	r.push_back(ultima);
	return r;
}

// dati: [target type, visible, dropped, drop speed, raise delay (ms), has hit event]
int MotoreVPX::bersaglio(int p, PackedFloat32Array a)
{
	if (a.size() < 6)
		return -1;
	mondo_vpx::DatiBersaglio d{(int)a[0], a[1] > 0.5f, a[2] > 0.5f, a[5] > 0.5f, a[3], (int)a[4]};
	return mondo_vpx::bersaglio(mondo, p, d);
}

void MotoreVPX::bersaglio_giu(int i, bool v) { mondo_vpx::bersaglio_giu(mondo, i, v); }

PackedFloat32Array MotoreVPX::stato_bersaglio(int i) const
{
	float o[6];
	const int n = mondo_vpx::stato_bersaglio(mondo, i, o, 6);
	PackedFloat32Array r;
	r.resize(n);
	for (int k = 0; k < n; k++)
		r.set(k, o[k]);
	return r;
}

void MotoreVPX::scrivi_bersaglio(int i, PackedFloat32Array v)
{
	float a[6] = {0, 0, 0, 0, 0, 0};
	for (int k = 0; k < 6 && k < v.size(); k++)
		a[k] = v[k];
	mondo_vpx::scrivi_bersaglio(mondo, i, a, (int)std::min<int64_t>(v.size(), 6));
}

// F12 (01/01/2027): one call giving GDScript only the movable parts, targets and kickers whose numbers changed
// since the last hand-over. Answer: pairs [kind (0 movable part, 1 target, 2 kicker), position in the given list].
PackedInt32Array MotoreVPX::specchi_cambiati(const PackedInt32Array &mobili, const PackedInt32Array &bersagli, const PackedInt32Array &buche)
{
	PackedInt32Array r;
	if (mondo == nullptr)
		return r;
	for (int64_t k = 0; k < mobili.size(); k++) {
		const int id = mobili[k];
		float o[8];
		const int n = mondo_vpx::stato_mobile(mondo, id, o, 8);
		const std::vector<float> v(o, o + n);
		const auto it = visti_mobili.find(id);
		const bool cambiato = it == visti_mobili.end() || it->second.size() != v.size()
			|| (n > 0 && std::memcmp(it->second.data(), v.data(), sizeof(float) * (size_t)n) != 0);
		visti_mobili[id] = v;
		if (cambiato) {
			r.push_back(0);
			r.push_back((int)k);
		}
	}
	for (int64_t k = 0; k < bersagli.size(); k++) {
		const int id = bersagli[k];
		float o[6];
		const int n = mondo_vpx::stato_bersaglio(mondo, id, o, 6);
		const std::vector<float> v(o, o + n);
		const auto it = visti_bersagli.find(id);
		const bool cambiato = it == visti_bersagli.end() || it->second.size() != v.size()
			|| (n > 0 && std::memcmp(it->second.data(), v.data(), sizeof(float) * (size_t)n) != 0);
		visti_bersagli[id] = v;
		if (cambiato) {
			r.push_back(1);
			r.push_back((int)k);
		}
	}
	for (int64_t k = 0; k < buche.size(); k++) {
		const int id = buche[k];
		int presa = -1, ultima = -1;
		mondo_vpx::buca_stato(mondo, id, presa, ultima);
		const std::pair<int, int> v(presa, ultima);
		const auto it = visti_buche.find(id);
		const bool cambiato = it == visti_buche.end() || it->second != v;
		visti_buche[id] = v;
		if (cambiato) {
			r.push_back(2);
			r.push_back((int)k);
		}
	}
	return r;
}

void MotoreVPX::specchi_dimentica()
{
	visti_mobili.clear();
	visti_bersagli.clear();
	visti_buche.clear();
}

void MotoreVPX::prepara() { mondo_vpx::prepara(mondo); }

int MotoreVPX::nuova_palla(Vector3 pos, Vector3 vel, double raggio, double massa)
{
	const float p[3] = {(float)pos.x, (float)pos.y, (float)pos.z}, v[3] = {(float)vel.x, (float)vel.y, (float)vel.z};
	return mondo_vpx::nuova_palla(mondo, p, v, (float)raggio, (float)massa);
}

void MotoreVPX::togli_palla(int id) { mondo_vpx::togli_palla(mondo, id); }

// [pos x y z, vel x y z, angular momentum x y z, locked (0/1)], empty if the ball is gone
PackedFloat32Array MotoreVPX::leggi_palla(int id) const
{
	PackedFloat32Array r;
	mondo_vpx::StatoPalla s;
	if (!mondo_vpx::leggi_palla(mondo, id, s))
		return r;
	r.resize(10);
	for (int k = 0; k < 3; k++) {
		r.set(k, s.pos[k]);
		r.set(3 + k, s.vel[k]);
		r.set(6 + k, s.angmom[k]);
	}
	r.set(9, s.presa ? 1.f : 0.f);
	return r;
}

void MotoreVPX::scrivi_palla(int id, Vector3 pos, Vector3 vel, Vector3 angmom, bool presa)
{
	const float p[3] = {(float)pos.x, (float)pos.y, (float)pos.z}, v[3] = {(float)vel.x, (float)vel.y, (float)vel.z};
	const float w[3] = {(float)angmom.x, (float)angmom.y, (float)angmom.z};
	mondo_vpx::scrivi_palla(mondo, id, p, v, w, presa);
}

void MotoreVPX::solido(int p, bool v) { mondo_vpx::solido(mondo, p, v); }
void MotoreVPX::avanza_ms(int n)
{
	if (mondo)
		mondo_vpx::avanza_ms(mondo, n);
}
int MotoreVPX::tempo_ms() const { return (int)mondo_vpx::tempo_ms(mondo); }
int64_t MotoreVPX::giri() const { return (int64_t)mondo_vpx::giri(mondo); }
int MotoreVPX::quanti() const { return mondo_vpx::quanti(mondo); }

// the static quadtree in its built order, 7 numbers per collider (type and box): to check it against VPX's
PackedFloat32Array MotoreVPX::albero() const
{
	const std::vector<float> v = mondo_vpx::albero(mondo);
	PackedFloat32Array out;
	out.resize((int64_t)v.size());
	for (size_t i = 0; i < v.size(); i++)
		out.set((int64_t)i, v[i]);
	return out;
}

// [left, top, right, bottom, glass top height, glass bottom height] of the VPX table (bake: tavolo/bordi, fisica/vetro)
void MotoreVPX::bordi_tavolo(PackedFloat32Array b)
{
	if (b.size() < 6)
		return;
	mondo_vpx::bordi_tavolo(mondo, b[0], b[1], b[2], b[3], b[4], b[5]);
}

// --- WALL (Surface) hit shapes built by the ORIGINAL VUPIICS code (vpx_originale/vpx/parts/surface_fisica.cpp) ---
// The input is the wall as our editor/table describes it; the output is one Dictionary per shape with the EXACT
// fields and value conventions of the VUPIICS bake «urti_tutti» (renderer/Export2D.cpp). Pure function: it needs no
// running engine and no Mondo (it may be called on the class, MotoreVPX.forme_muro(dati)).
// dati: { "nome": String, "dragpoints": [{ "x","y","z", "liscio","fionda" }],
//         "materiali": { nome: { "elasticita","caduta_elasticita","attrito","dispersione_gradi" } },
//         "physics_material": String, "overwrite_physics": bool,
//         "elasticita","caduta_elasticita","attrito","dispersione_gradi"(gradi), "threshold",
//         "slingshot_force","slingshot_threshold", "height_bottom","height_top",
//         "is_bottom_solid","collidable","hit_event","droppable","playfield" }
Array MotoreVPX::forme_muro(const Dictionary &dati)
{
	mondo_vpx::DatiMuro d;
	const Array punti = dati.get("dragpoints", Array());
	d.punti.reserve((size_t)punti.size());
	for (int64_t i = 0; i < punti.size(); i++) {
		const Dictionary p = punti[i];
		mondo_vpx::DatiMuro::Punto pt;
		pt.x = (float)(double)p.get("x", 0.0);
		pt.y = (float)(double)p.get("y", 0.0);
		pt.z = (float)(double)p.get("z", 0.0);
		pt.smooth = (bool)p.get("liscio", false);
		pt.slingshot = (bool)p.get("fionda", false);
		d.punti.push_back(pt);
	}
	const Dictionary mats = dati.get("materiali", Dictionary());
	const Array nomi = mats.keys();
	for (int64_t i = 0; i < nomi.size(); i++) {
		const String nome = nomi[i];
		const Dictionary m = mats[nome];
		mondo_vpx::DatiMuro::MaterialeMuro mm;
		mm.elasticita = (float)(double)m.get("elasticita", 0.0);
		mm.calo = (float)(double)m.get("caduta_elasticita", 0.0);
		mm.attrito = (float)(double)m.get("attrito", 0.0);
		mm.dispersione_gradi = (float)(double)m.get("dispersione_gradi", 0.0);
		d.materiali.emplace_back(std::string(nome.utf8().get_data()), mm);
	}
	d.physics_material = std::string(((String)dati.get("physics_material", String())).utf8().get_data());
	d.overwrite_physics = (bool)dati.get("overwrite_physics", false);
	d.elasticita = (float)(double)dati.get("elasticita", 0.3);
	d.calo = (float)(double)dati.get("caduta_elasticita", 0.0);
	d.attrito = (float)(double)dati.get("attrito", 0.1);
	d.dispersione_gradi = (float)(double)dati.get("dispersione_gradi", 0.0);
	d.threshold = (float)(double)dati.get("threshold", 2.0);
	d.slingshot_force = (float)(double)dati.get("slingshot_force", 80.0);
	d.slingshot_threshold = (float)(double)dati.get("slingshot_threshold", 0.0);
	d.height_bottom = (float)(double)dati.get("height_bottom", 0.0);
	d.height_top = (float)(double)dati.get("height_top", 50.0);
	d.is_bottom_solid = (bool)dati.get("is_bottom_solid", false);
	d.collidable = (bool)dati.get("collidable", true);
	d.hit_event = (bool)dati.get("hit_event", false);
	d.droppable = (bool)dati.get("droppable", false);
	d.playfield = (bool)dati.get("playfield", true);

	const std::vector<mondo_vpx::FormaUrto> forme = mondo_vpx::forme_muro(d);
	// same names as VUPIICS Export2D writes in «urti_tutti» (index = eObjType)
	static const char *const TIPI[] = {"nulla", "punto3d", "linea", "fionda", "punto", "cerchio", "paletta", "molla", "spinner", "palla",
		"poligono", "triangolo", "piano", "filo", "cancello", "testo", "rullo", "sequenza_luci", "primitiva", "bersaglio", "sensore", "kicker"};
	const int ntipi = (int)(sizeof(TIPI) / sizeof(TIPI[0]));
	const String nome_parte = (String)dati.get("nome", String());
	Array out;
	for (const mondo_vpx::FormaUrto &f : forme) {
		Dictionary u;
		u["parte"] = nome_parte;
		u["tipo"] = String(TIPI[f.tipo >= 0 && f.tipo < ntipi ? f.tipo : 0]);
		u["attivo"] = f.attivo;
		Array box;
		for (int i = 0; i < 6; i++)
			box.push_back((double)f.box[i]);
		u["box"] = box;
		u["elasticita"] = (double)f.elasticita;
		u["caduta_elasticita"] = (double)f.caduta_elasticita;
		u["attrito"] = (double)f.attrito;
		u["dispersione_gradi"] = (double)f.dispersione_gradi;
		u["soglia"] = (double)f.soglia;
		u["eventi"] = f.eventi;
		u["ruolo"] = String(TIPI[f.ruolo >= 0 && f.ruolo < ntipi ? f.ruolo : 0]);
		switch (f.tipo) {
			case 2: // eLineSeg
			case 3: // eLineSegSlingshot
			case 4: // eJoint
			case 5: // eCircle
			case 13: { // e3DLine: flat list of numbers, as Export2D
				Array p;
				for (float v : f.p)
					p.push_back((double)v);
				u["p"] = p;
				break;
			}
			case 10: { // e3DPoly: array of [x, y, z], plus the normal
				Array p;
				for (size_t i = 0; i + 2 < f.p.size(); i += 3) {
					Array q;
					q.push_back((double)f.p[i]);
					q.push_back((double)f.p[i + 1]);
					q.push_back((double)f.p[i + 2]);
					p.push_back(q);
				}
				u["p"] = p;
				break;
			}
			case 11: { // eTriangle: flat list of 9 numbers, plus the normal
				Array p;
				for (float v : f.p)
					p.push_back((double)v);
				u["p"] = p;
				break;
			}
			default: break; // ePoint: no «p» field, as Export2D
		}
		if (f.normale.size() == 3) {
			Array n;
			for (float v : f.normale)
				n.push_back((double)v);
			u["normale"] = n;
		}
		out.push_back(u);
	}
	return out;
}

// Shapes read back from a part's HitObjects in the fields of the VUPIICS bake «urti_tutti» (renderer/Export2D.cpp
// format 3): the same Dictionary forme_muro writes, one per shape.
static Array forme_in_dizionari(const std::vector<mondo_vpx::FormaUrto> &forme, const String &nome_parte)
{
	// same names as VUPIICS Export2D writes in «urti_tutti» (index = eObjType)
	static const char *const TIPI[] = {"nulla", "punto3d", "linea", "fionda", "punto", "cerchio", "paletta", "molla", "spinner", "palla",
		"poligono", "triangolo", "piano", "filo", "cancello", "testo", "rullo", "sequenza_luci", "primitiva", "bersaglio", "sensore", "kicker"};
	const int ntipi = (int)(sizeof(TIPI) / sizeof(TIPI[0]));
	Array out;
	for (const mondo_vpx::FormaUrto &f : forme) {
		Dictionary u;
		u["parte"] = nome_parte;
		u["tipo"] = String(TIPI[f.tipo >= 0 && f.tipo < ntipi ? f.tipo : 0]);
		u["attivo"] = f.attivo;
		Array box;
		for (int i = 0; i < 6; i++)
			box.push_back((double)f.box[i]);
		u["box"] = box;
		u["elasticita"] = (double)f.elasticita;
		u["caduta_elasticita"] = (double)f.caduta_elasticita;
		u["attrito"] = (double)f.attrito;
		u["dispersione_gradi"] = (double)f.dispersione_gradi;
		u["soglia"] = (double)f.soglia;
		u["eventi"] = f.eventi;
		u["ruolo"] = String(TIPI[f.ruolo >= 0 && f.ruolo < ntipi ? f.ruolo : 0]);
		switch (f.tipo) {
			case 2: // eLineSeg
			case 3: // eLineSegSlingshot
			case 4: // eJoint
			case 5: // eCircle
			case 13: { // e3DLine: flat list of numbers, as Export2D
				Array p;
				for (float v : f.p)
					p.push_back((double)v);
				u["p"] = p;
				break;
			}
			case 10: { // e3DPoly: array of [x, y, z], plus the normal
				Array p;
				for (size_t i = 0; i + 2 < f.p.size(); i += 3) {
					Array q;
					q.push_back((double)f.p[i]);
					q.push_back((double)f.p[i + 1]);
					q.push_back((double)f.p[i + 2]);
					p.push_back(q);
				}
				u["p"] = p;
				break;
			}
			case 11: { // eTriangle: flat list of 9 numbers, plus the normal
				Array p;
				for (float v : f.p)
					p.push_back((double)v);
				u["p"] = p;
				break;
			}
			default: break; // ePoint: no «p» field, as Export2D
		}
		if (f.normale.size() == 3) {
			Array n;
			for (float v : f.normale)
				n.push_back((double)v);
			u["normale"] = n;
		}
		out.push_back(u);
	}
	return out;
}

// The ramp (VUPIICS «Ramp») hit shapes built by the ORIGINAL VUPIICS code of the ramp, in the same fields of the
// VUPIICS bake «urti_tutti» as forme_muro. Pure function: no engine or game needed, same input -> same shapes.
// dati: { "nome": String, "dragpoints": [{ "x","y","z", "liscio" }],
//         "materiali": { nome: { "elasticita","caduta_elasticita","attrito","dispersione_gradi" } },
//         "material", "physics_material", "overwrite_physics",
//         "elasticita","caduta_elasticita","attrito","dispersione_gradi"(gradi), "threshold",
//         "height_bottom","height_top","width_bottom","width_top", "type"(RampType),
//         "left_wall_height","right_wall_height", "wire_diameter","wire_distance_x","wire_distance_y",
//         "collidable","hit_event","playfield","profilo_109" }
Array MotoreVPX::forme_rampa(const Dictionary &dati)
{
	mondo_vpx::DatiRampa d;
	const Array punti = dati.get("dragpoints", Array());
	d.punti.reserve((size_t)punti.size());
	for (int64_t i = 0; i < punti.size(); i++) {
		const Dictionary p = punti[i];
		mondo_vpx::DatiRampa::Punto pt;
		pt.x = (float)(double)p.get("x", 0.0);
		pt.y = (float)(double)p.get("y", 0.0);
		pt.z = (float)(double)p.get("z", 0.0);
		pt.smooth = (bool)p.get("liscio", false);
		d.punti.push_back(pt);
	}
	const Dictionary mats = dati.get("materiali", Dictionary());
	const Array nomi = mats.keys();
	for (int64_t i = 0; i < nomi.size(); i++) {
		const String nome = nomi[i];
		const Dictionary m = mats[nome];
		mondo_vpx::DatiRampa::MaterialeRampa mm;
		mm.elasticita = (float)(double)m.get("elasticita", 0.0);
		mm.calo = (float)(double)m.get("caduta_elasticita", 0.0);
		mm.attrito = (float)(double)m.get("attrito", 0.0);
		mm.dispersione_gradi = (float)(double)m.get("dispersione_gradi", 0.0);
		d.materiali.emplace_back(std::string(nome.utf8().get_data()), mm);
	}
	d.material = std::string(((String)dati.get("material", String())).utf8().get_data());
	d.physics_material = std::string(((String)dati.get("physics_material", String())).utf8().get_data());
	d.overwrite_physics = (bool)dati.get("overwrite_physics", false);
	d.elasticita = (float)(double)dati.get("elasticita", 0.3);
	d.attrito = (float)(double)dati.get("attrito", 0.3);
	d.dispersione_gradi = (float)(double)dati.get("dispersione_gradi", 0.0);
	d.threshold = (float)(double)dati.get("threshold", 2.0);
	d.height_bottom = (float)(double)dati.get("height_bottom", 0.0);
	d.height_top = (float)(double)dati.get("height_top", 50.0);
	d.width_bottom = (float)(double)dati.get("width_bottom", 75.0);
	d.width_top = (float)(double)dati.get("width_top", 60.0);
	d.left_wall_height = (float)(double)dati.get("left_wall_height", 62.0);
	d.right_wall_height = (float)(double)dati.get("right_wall_height", 62.0);
	d.wire_diameter = (float)(double)dati.get("wire_diameter", 6.0);
	d.wire_distance_x = (float)(double)dati.get("wire_distance_x", 38.0);
	d.wire_distance_y = (float)(double)dati.get("wire_distance_y", 88.0);
	d.type = (int)dati.get("type", 0);
	d.collidable = (bool)dati.get("collidable", true);
	d.hit_event = (bool)dati.get("hit_event", false);
	d.playfield = (bool)dati.get("playfield", true);
	d.profilo_109 = (bool)dati.get("profilo_109", false);

	const std::vector<mondo_vpx::FormaUrto> forme = mondo_vpx::forme_rampa(d);
	// the same dictionary as forme_muro writes (fields of VUPIICS Export2D «urti_tutti», index = eObjType)
	return forme_in_dizionari(forme, (String)dati.get("nome", String()));
}

// The rubber (VUPIICS «Rubber») hit shapes built by the ORIGINAL VUPIICS code of the rubber, in the same fields of
// the VUPIICS bake «urti_tutti» as forme_muro. Pure function: no engine or game needed, same input -> same shapes.
// dati: { "nome": String, "dragpoints": [{ "x","y","z", "liscio" }],
//         "materiali": { nome: { "elasticita","caduta_elasticita","attrito","dispersione_gradi" } },
//         "material", "physics_material", "overwrite_physics",
//         "elasticita","caduta_elasticita","attrito","dispersione_gradi"(gradi),
//         "height","hit_height","thickness", "rot_x","rot_y","rot_z", "static_rendering",
//         "collidable","hit_event","playfield","profilo_109" }
Array MotoreVPX::forme_gomma(const Dictionary &dati)
{
	mondo_vpx::DatiGomma d;
	const Array punti = dati.get("dragpoints", Array());
	d.punti.reserve((size_t)punti.size());
	for (int64_t i = 0; i < punti.size(); i++) {
		const Dictionary p = punti[i];
		mondo_vpx::DatiGomma::Punto pt;
		pt.x = (float)(double)p.get("x", 0.0);
		pt.y = (float)(double)p.get("y", 0.0);
		pt.z = (float)(double)p.get("z", 0.0);
		pt.smooth = (bool)p.get("liscio", false);
		d.punti.push_back(pt);
	}
	const Dictionary mats = dati.get("materiali", Dictionary());
	const Array nomi = mats.keys();
	for (int64_t i = 0; i < nomi.size(); i++) {
		const String nome = nomi[i];
		const Dictionary m = mats[nome];
		mondo_vpx::DatiGomma::MaterialeGomma mm;
		mm.elasticita = (float)(double)m.get("elasticita", 0.0);
		mm.calo = (float)(double)m.get("caduta_elasticita", 0.0);
		mm.attrito = (float)(double)m.get("attrito", 0.0);
		mm.dispersione_gradi = (float)(double)m.get("dispersione_gradi", 0.0);
		d.materiali.emplace_back(std::string(nome.utf8().get_data()), mm);
	}
	d.material = std::string(((String)dati.get("material", String())).utf8().get_data());
	d.physics_material = std::string(((String)dati.get("physics_material", String())).utf8().get_data());
	d.overwrite_physics = (bool)dati.get("overwrite_physics", false);
	d.elasticita = (float)(double)dati.get("elasticita", 0.8);
	d.calo = (float)(double)dati.get("caduta_elasticita", 0.3);
	d.attrito = (float)(double)dati.get("attrito", 0.6);
	d.dispersione_gradi = (float)(double)dati.get("dispersione_gradi", 5.0);
	d.height = (float)(double)dati.get("height", 25.0);
	d.hit_height = (float)(double)dati.get("hit_height", 25.0);
	d.thickness = (int)dati.get("thickness", 8);
	d.rot_x = (float)(double)dati.get("rot_x", 0.0);
	d.rot_y = (float)(double)dati.get("rot_y", 0.0);
	d.rot_z = (float)(double)dati.get("rot_z", 0.0);
	d.static_rendering = (bool)dati.get("static_rendering", true);
	d.collidable = (bool)dati.get("collidable", true);
	d.hit_event = (bool)dati.get("hit_event", false);
	d.playfield = (bool)dati.get("playfield", true);
	d.profilo_109 = (bool)dati.get("profilo_109", false);

	const std::vector<mondo_vpx::FormaUrto> forme = mondo_vpx::forme_gomma(d);
	// the same dictionary as forme_muro writes (fields of VUPIICS Export2D «urti_tutti», index = eObjType)
	return forme_in_dizionari(forme, (String)dati.get("nome", String()));
}

// The primitive (VUPIICS «Primitive») hit shapes built by the ORIGINAL VUPIICS code of the primitive, in the same
// fields of the VUPIICS bake «urti_tutti» as forme_muro. Pure function: no engine or game needed, same input ->
// same shapes. The mesh vertices of a «use_mesh» primitive arrive already converted to VPX units and axes with the
// winding reversed, exactly as VUPIICS Mesh::LoadGLB leaves them.
// dati: { "nome": String, "materiali": { nome: { "elasticita","caduta_elasticita","attrito","dispersione_gradi" } },
//         "physics_material", "overwrite_physics",
//         "elasticita","caduta_elasticita","attrito","dispersione_gradi"(gradi), "threshold",
//         "collidable","hit_event","toy","draw_textures_inside","playfield","profilo_109",
//         "sides","use_mesh", "collision_reduction_factor",
//         "pos_x","pos_y","pos_z", "size_x","size_y","size_z",
//         "rot1_x","rot1_y","rot1_z", "trans_x","trans_y","trans_z", "rot2_x","rot2_y","rot2_z",
//         "vertici": PackedFloat32Array (3 per vertex), "indici": PackedInt32Array,
//         "piano": { "attrito","elasticita","caduta_elasticita","dispersione_gradi" } (table playfield material) }
Array MotoreVPX::forme_primitiva(const Dictionary &dati)
{
	mondo_vpx::DatiPrimitiva d;
	const Dictionary mats = dati.get("materiali", Dictionary());
	const Array nomi = mats.keys();
	for (int64_t i = 0; i < nomi.size(); i++) {
		const String nome = nomi[i];
		const Dictionary m = mats[nome];
		mondo_vpx::DatiPrimitiva::MaterialePrimitiva mm;
		mm.elasticita = (float)(double)m.get("elasticita", 0.0);
		mm.calo = (float)(double)m.get("caduta_elasticita", 0.0);
		mm.attrito = (float)(double)m.get("attrito", 0.0);
		mm.dispersione_gradi = (float)(double)m.get("dispersione_gradi", 0.0);
		d.materiali.emplace_back(std::string(nome.utf8().get_data()), mm);
	}
	d.nome = std::string(((String)dati.get("nome", String())).utf8().get_data());
	d.physics_material = std::string(((String)dati.get("physics_material", String())).utf8().get_data());
	d.overwrite_physics = (bool)dati.get("overwrite_physics", false);
	d.elasticita = (float)(double)dati.get("elasticita", 0.3);
	d.calo = (float)(double)dati.get("caduta_elasticita", 0.5);
	d.attrito = (float)(double)dati.get("attrito", 0.3);
	d.dispersione_gradi = (float)(double)dati.get("dispersione_gradi", 0.0);
	d.threshold = (float)(double)dati.get("threshold", 2.0);
	d.collidable = (bool)dati.get("collidable", true);
	d.hit_event = (bool)dati.get("hit_event", false);
	d.toy = (bool)dati.get("toy", false);
	d.draw_textures_inside = (bool)dati.get("draw_textures_inside", false);
	d.playfield = (bool)dati.get("playfield", true);
	d.profilo_109 = (bool)dati.get("profilo_109", false);
	d.sides = (int)dati.get("sides", 4);
	d.use_mesh = (bool)dati.get("use_mesh", false);
	d.collision_reduction_factor = (float)(double)dati.get("collision_reduction_factor", 0.0);
	d.position[0] = (float)(double)dati.get("pos_x", 0.0);
	d.position[1] = (float)(double)dati.get("pos_y", 0.0);
	d.position[2] = (float)(double)dati.get("pos_z", 0.0);
	d.size[0] = (float)(double)dati.get("size_x", 1.0);
	d.size[1] = (float)(double)dati.get("size_y", 1.0);
	d.size[2] = (float)(double)dati.get("size_z", 1.0);
	d.rot1[0] = (float)(double)dati.get("rot1_x", 0.0);
	d.rot1[1] = (float)(double)dati.get("rot1_y", 0.0);
	d.rot1[2] = (float)(double)dati.get("rot1_z", 0.0);
	d.trans[0] = (float)(double)dati.get("trans_x", 0.0);
	d.trans[1] = (float)(double)dati.get("trans_y", 0.0);
	d.trans[2] = (float)(double)dati.get("trans_z", 0.0);
	d.rot2[0] = (float)(double)dati.get("rot2_x", 0.0);
	d.rot2[1] = (float)(double)dati.get("rot2_y", 0.0);
	d.rot2[2] = (float)(double)dati.get("rot2_z", 0.0);
	const PackedFloat32Array vert = (PackedFloat32Array)dati.get("vertici", PackedFloat32Array());
	d.vertici.reserve((size_t)vert.size());
	for (int64_t i = 0; i < vert.size(); i++)
		d.vertici.push_back(vert[i]);
	const PackedInt32Array ind = (PackedInt32Array)dati.get("indici", PackedInt32Array());
	d.indici.reserve((size_t)ind.size());
	for (int64_t i = 0; i < ind.size(); i++)
		d.indici.push_back((unsigned int)ind[i]);
	const Dictionary piano = dati.get("piano", Dictionary());
	d.piano_attrito = (float)(double)piano.get("attrito", 0.025);
	d.piano_elasticita = (float)(double)piano.get("elasticita", 0.2);
	d.piano_calda = (float)(double)piano.get("caduta_elasticita", 0.0);
	d.piano_dispersione_gradi = (float)(double)piano.get("dispersione_gradi", 0.0);

	const std::vector<mondo_vpx::FormaUrto> forme = mondo_vpx::forme_primitiva(d);
	// the same dictionary as forme_muro writes (fields of VUPIICS Export2D «urti_tutti», index = eObjType)
	return forme_in_dizionari(forme, (String)dati.get("nome", String()));
}

// --- PHYSICS SETTINGS OF THE TABLE computed by the ORIGINAL VUPIICS code (vpx_originale/ponte/mondo_vpx.cpp:
// fisica_tavolo). The input is the table with the field names of the VUPIICS table JSON (utils/JSONSerializer.cpp);
// the output has the same fields and names as the bake's «fisica» section. Pure function: no engine, no Mondo.
Dictionary MotoreVPX::fisica_tavolo(const Dictionary &dati)
{
	mondo_vpx::DatiTavolo d;
	// the table JSON fields; when a field is missing the VPX default of a new table stays (DatiTavolo)
	if (dati.has("angle_tilt_min"))
		d.angle_tilt_min = (float)(double)dati["angle_tilt_min"];
	if (dati.has("angle_tilt_max"))
		d.angle_tilt_max = (float)(double)dati["angle_tilt_max"];
	if (dati.has("difficulty"))
		d.difficulty = (float)(double)dati["difficulty"];
	if (dati.has("gravity"))
		d.gravity = (float)(double)dati["gravity"];
	if (dati.has("friction"))
		d.friction = (float)(double)dati["friction"];
	if (dati.has("elasticity"))
		d.elasticity = (float)(double)dati["elasticity"];
	if (dati.has("elasticity_falloff"))
		d.elasticity_falloff = (float)(double)dati["elasticity_falloff"];
	if (dati.has("scatter"))
		d.scatter = (float)(double)dati["scatter"];
	if (dati.has("default_scatter"))
		d.default_scatter = (float)(double)dati["default_scatter"];
	if (dati.has("override_physics"))
		d.override_physics = (int)(int64_t)dati["override_physics"];
	// the override-physics set (VUPIICS core/player.cpp:526-538 takes it from the player settings)
	if (dati.has("override_min_slope"))
		d.override_min_slope = (float)(double)dati["override_min_slope"];
	if (dati.has("override_max_slope"))
		d.override_max_slope = (float)(double)dati["override_max_slope"];
	if (dati.has("override_gravity_constant"))
		d.override_gravity_constant = (float)(double)dati["override_gravity_constant"];
	if (dati.has("override_contact_friction"))
		d.override_contact_friction = (float)(double)dati["override_contact_friction"];
	if (dati.has("override_elasticity"))
		d.override_elasticity = (float)(double)dati["override_elasticity"];
	if (dati.has("override_elasticity_falloff"))
		d.override_elasticity_falloff = (float)(double)dati["override_elasticity_falloff"];
	if (dati.has("override_scatter_angle"))
		d.override_scatter_angle = (float)(double)dati["override_scatter_angle"];
	if (dati.has("override_contact_scatter_angle"))
		d.override_contact_scatter_angle = (float)(double)dati["override_contact_scatter_angle"];

	const mondo_vpx::FisicaTavolo f = mondo_vpx::fisica_tavolo(d);
	// same fields and names as the bake's «fisica» section (renderer/Export2D.cpp «WriteEditorInfo»)
	Dictionary r;
	r["pendenza_gradi"] = (double)f.pendenza_gradi;
	r["gravita_forza"] = (double)f.gravita_forza;
	Array g;
	g.push_back((double)f.gravita[0]);
	g.push_back((double)f.gravita[1]);
	g.push_back((double)f.gravita[2]);
	r["gravita"] = g;
	Dictionary piano;
	piano["attrito"] = (double)f.attrito;
	piano["elasticita"] = (double)f.elasticita;
	piano["caduta_elasticita"] = (double)f.caduta_elasticita;
	piano["dispersione_gradi"] = (double)f.dispersione_gradi;
	r["piano"] = piano;
	r["difficolta"] = (double)f.difficolta;
	r["dispersione_dura_gradi"] = (double)f.dispersione_dura_gradi;
	return r;
}

void MotoreVPX::_bind_methods()
{
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("forme_muro", "dati"), &MotoreVPX::forme_muro);
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("forme_rampa", "dati"), &MotoreVPX::forme_rampa);
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("forme_gomma", "dati"), &MotoreVPX::forme_gomma);
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("forme_primitiva", "dati"), &MotoreVPX::forme_primitiva);
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("fisica_tavolo", "dati"), &MotoreVPX::fisica_tavolo);
	ClassDB::bind_method(D_METHOD("inizia", "p109"), &MotoreVPX::inizia);
	ClassDB::bind_method(D_METHOD("imposta_eventi", "chiamata"), &MotoreVPX::imposta_eventi);
	ClassDB::bind_method(D_METHOD("imposta_tavolo", "gravita", "pendenza_gradi", "gravita_forza", "ha_pendenza_forza", "difficolta",
		"dispersione_dura", "piano_implicito", "nudge_time", "physics_max_loops", "override_physics_flipper"), &MotoreVPX::imposta_tavolo);
	ClassDB::bind_method(D_METHOD("stato_tavolo"), &MotoreVPX::stato_tavolo);
	ClassDB::bind_method(D_METHOD("leggi_collider", "id"), &MotoreVPX::leggi_collider);
	ClassDB::bind_method(D_METHOD("leggi_mobile_proprieta", "i"), &MotoreVPX::leggi_mobile_proprieta);
	ClassDB::bind_method(D_METHOD("leggi_buca_proprieta", "i"), &MotoreVPX::leggi_buca_proprieta);
	ClassDB::bind_method(D_METHOD("leggi_bersaglio_proprieta", "i"), &MotoreVPX::leggi_bersaglio_proprieta);
	ClassDB::bind_static_method("MotoreVPX", D_METHOD("cancello_muro_10_9", "lunghezza", "rotazione_gradi", "angolo_min_rad", "tipo"),
		&MotoreVPX::cancello_muro_10_9);
	ClassDB::bind_method(D_METHOD("gravita_mondo"), &MotoreVPX::gravita_mondo);
	ClassDB::bind_method(D_METHOD("imposta_seme", "seme"), &MotoreVPX::imposta_seme);
	ClassDB::bind_method(D_METHOD("stato_seme"), &MotoreVPX::stato_seme);
	ClassDB::bind_method(D_METHOD("script_carica", "percorso"), &MotoreVPX::script_carica);
	ClassDB::bind_method(D_METHOD("script_esegui", "testo"), &MotoreVPX::script_esegui);
	ClassDB::bind_method(D_METHOD("script_valuta", "espressione"), &MotoreVPX::script_valuta);
	ClassDB::bind_method(D_METHOD("script_orologio_gioco", "ms"), &MotoreVPX::script_orologio_gioco);
	ClassDB::bind_method(D_METHOD("script_chiama", "sub"), &MotoreVPX::script_chiama);
	ClassDB::bind_method(D_METHOD("script_aggiungi_pezzo", "nome", "parte", "classe"), &MotoreVPX::script_aggiungi_pezzo,
		DEFVAL(String()));
	ClassDB::bind_method(D_METHOD("script_aggiungi_globale", "nome", "parte", "classe"), &MotoreVPX::script_aggiungi_globale,
		DEFVAL(String()));
	ClassDB::bind_method(D_METHOD("script_imposta_classe", "parte", "classe"), &MotoreVPX::script_imposta_classe);
	ClassDB::bind_method(D_METHOD("script_imposta_chiamata", "c"), &MotoreVPX::script_imposta_chiamata);
	ClassDB::bind_method(D_METHOD("script_consenti_veloci", "si"), &MotoreVPX::script_consenti_veloci);
	ClassDB::bind_method(D_METHOD("script_azzera_veloci"), &MotoreVPX::script_azzera_veloci);
	ClassDB::bind_method(D_METHOD("script_raccolta_veloce", "parte", "tipo", "parti"), &MotoreVPX::script_raccolta_veloce);
	ClassDB::bind_method(D_METHOD("script_solo_memoria", "parte", "tipo"), &MotoreVPX::script_solo_memoria);
	ClassDB::bind_method(D_METHOD("script_paletta_veloce", "parte", "tipo", "indice"), &MotoreVPX::script_paletta_veloce);
	ClassDB::bind_method(D_METHOD("script_suono_mancante", "nome_minuscolo"), &MotoreVPX::script_suono_mancante);
	ClassDB::bind_method(D_METHOD("script_suono_acceso", "nome_minuscolo"), &MotoreVPX::script_suono_acceso);
	ClassDB::bind_method(D_METHOD("script_ricorda", "parte", "membro_minuscolo", "valore"), &MotoreVPX::script_ricorda);
	ClassDB::bind_method(D_METHOD("script_dimentica", "parte", "membro_minuscolo"), &MotoreVPX::script_dimentica);
	ClassDB::bind_method(D_METHOD("script_ricorda_chiamata", "parte", "membro_minuscolo", "modo", "args", "risultato"), &MotoreVPX::script_ricorda_chiamata);
	ClassDB::bind_method(D_METHOD("script_dimentica_chiamate"), &MotoreVPX::script_dimentica_chiamate);
	ClassDB::bind_method(D_METHOD("script_dimentica_chiamate_di", "parte"), &MotoreVPX::script_dimentica_chiamate_di);
	ClassDB::bind_method(D_METHOD("script_rinvia_scritture", "si"), &MotoreVPX::script_rinvia_scritture);
	ClassDB::bind_method(D_METHOD("script_scritture_attesa"), &MotoreVPX::script_scritture_attesa);
	ClassDB::bind_method(D_METHOD("script_richiamo_scritture", "c"), &MotoreVPX::script_richiamo_scritture);
	ClassDB::bind_method(D_METHOD("script_bersaglio_veloce", "parte", "id_mondo"), &MotoreVPX::script_bersaglio_veloce);
	ClassDB::bind_method(D_METHOD("script_luci_vive", "luci", "coppie"), &MotoreVPX::script_luci_vive);
	ClassDB::bind_method(D_METHOD("script_luci_dirette", "si"), &MotoreVPX::script_luci_dirette);
	ClassDB::bind_method(D_METHOD("script_voce_viva", "nome_minuscolo", "player", "panner", "vol", "pan", "freq", "volume_tavolo", "caso"), &MotoreVPX::script_voce_viva);
	ClassDB::bind_method(D_METHOD("script_voce_persa", "nome_minuscolo"), &MotoreVPX::script_voce_persa);
	ClassDB::bind_method(D_METHOD("script_voci_perse"), &MotoreVPX::script_voci_perse);
	ClassDB::bind_method(D_METHOD("script_solo_uservalue", "parte", "tipo"), &MotoreVPX::script_solo_uservalue);
	ClassDB::bind_method(D_METHOD("script_ora", "ms"), &MotoreVPX::script_ora);
	ClassDB::bind_method(D_METHOD("script_letture_veloci", "attive", "fisica", "palle"), &MotoreVPX::script_letture_veloci);
	ClassDB::bind_method(D_METHOD("script_specchi_sporchi"), &MotoreVPX::script_specchi_sporchi);
	ClassDB::bind_method(D_METHOD("script_palle_scrivibili", "si"), &MotoreVPX::script_palle_scrivibili);
	ClassDB::bind_method(D_METHOD("script_timer_scrivibili", "si"), &MotoreVPX::script_timer_scrivibili);
	ClassDB::bind_method(D_METHOD("script_parti_timer", "parti"), &MotoreVPX::script_parti_timer);
	ClassDB::bind_method(D_METHOD("script_giro", "fisica", "n", "attivi", "timer", "cambi", "ponte", "orologio", "urti_dentro", "cambi_dentro"), &MotoreVPX::script_giro, DEFVAL(false));
	ClassDB::bind_method(D_METHOD("script_giro_ferma"), &MotoreVPX::script_giro_ferma);
	ClassDB::bind_method(D_METHOD("script_palla_attiva", "parte"), &MotoreVPX::script_palla_attiva);
	ClassDB::bind_method(D_METHOD("script_giro_azzera"), &MotoreVPX::script_giro_azzera);
	ClassDB::bind_method(D_METHOD("script_uso_veloce"), &MotoreVPX::script_uso_veloce);
	ClassDB::bind_method(D_METHOD("script_chiama_args", "sub", "args"), &MotoreVPX::script_chiama_args);
	ClassDB::bind_method(D_METHOD("script_uscita"), &MotoreVPX::script_uscita);
	ClassDB::bind_method(D_METHOD("script_errore"), &MotoreVPX::script_errore);
	ClassDB::bind_method(D_METHOD("script_disponibile"), &MotoreVPX::script_disponibile);
	ClassDB::bind_method(D_METHOD("scossa", "angolo", "forza"), &MotoreVPX::scossa);
	ClassDB::bind_method(D_METHOD("piano", "n", "d", "mat"), &MotoreVPX::piano);
	ClassDB::bind_method(D_METHOD("vetro", "n", "d", "mat"), &MotoreVPX::vetro);
	ClassDB::bind_method(D_METHOD("limite_velocita", "massimo", "ogni_ms"), &MotoreVPX::limite_velocita);
	ClassDB::bind_method(D_METHOD("parte", "genere"), &MotoreVPX::parte);
	ClassDB::bind_method(D_METHOD("dati_bumper", "p", "forza", "soglia", "evento"), &MotoreVPX::dati_bumper);
	ClassDB::bind_method(D_METHOD("dati_bumper_anim", "p", "x", "y", "height_scale", "ring_speed", "ring_drop_offset", "enable_skirt_animation"), &MotoreVPX::dati_bumper_anim);
	ClassDB::bind_method(D_METHOD("dati_trigger", "p", "radius", "shape", "anim_speed"), &MotoreVPX::dati_trigger);
	ClassDB::bind_method(D_METHOD("anima_fotogramma", "ms"), &MotoreVPX::anima_fotogramma);
	ClassDB::bind_method(D_METHOD("anim_bumper", "p"), &MotoreVPX::anim_bumper);
	ClassDB::bind_method(D_METHOD("anim_trigger", "p"), &MotoreVPX::anim_trigger);
	ClassDB::bind_method(D_METHOD("anim_bumper_pids", "pids"), &MotoreVPX::anim_bumper_pids);
	ClassDB::bind_method(D_METHOD("anim_trigger_pids", "pids"), &MotoreVPX::anim_trigger_pids);
	ClassDB::bind_method(D_METHOD("dati_fionda", "p", "soglia"), &MotoreVPX::dati_fionda);
	ClassDB::bind_method(D_METHOD("linea", "p", "tipo", "v1", "v2", "zl", "zh", "end_tol", "mat"), &MotoreVPX::linea);
	ClassDB::bind_method(D_METHOD("fionda", "p", "v1", "v2", "zl", "zh", "forza", "mat"), &MotoreVPX::fionda);
	ClassDB::bind_method(D_METHOD("cerchio", "p", "tipo", "c", "r", "zl", "zh", "mat"), &MotoreVPX::cerchio);
	ClassDB::bind_method(D_METHOD("bumper", "p", "c", "r", "zl", "zh", "mat"), &MotoreVPX::bumper);
	ClassDB::bind_method(D_METHOD("linea_z", "p", "tipo", "xy", "zl", "zh", "mat"), &MotoreVPX::linea_z);
	ClassDB::bind_method(D_METHOD("punto", "p", "tipo", "q", "mat"), &MotoreVPX::punto);
	ClassDB::bind_method(D_METHOD("linea_3d", "p", "tipo", "a", "b", "mat"), &MotoreVPX::linea_3d);
	ClassDB::bind_method(D_METHOD("triangolo", "p", "tipo", "a", "b", "c", "atteso", "mat"), &MotoreVPX::triangolo);
	ClassDB::bind_method(D_METHOD("poligono", "p", "tipo", "pts", "atteso", "mat"), &MotoreVPX::poligono);
	ClassDB::bind_method(D_METHOD("sensore_linea", "p", "v1", "v2", "zl", "zh", "mat"), &MotoreVPX::sensore_linea);
	ClassDB::bind_method(D_METHOD("sensore_cerchio", "p", "c", "r", "zl", "zh", "mat"), &MotoreVPX::sensore_cerchio);
	ClassDB::bind_method(D_METHOD("paletta", "p", "dati", "attiva"), &MotoreVPX::paletta);
	ClassDB::bind_method(D_METHOD("premi", "i", "su"), &MotoreVPX::premi);
	ClassDB::bind_method(D_METHOD("imposta_molla", "i", "chiave", "valore"), &MotoreVPX::imposta_molla);
	ClassDB::bind_method(D_METHOD("imposta_paletta", "i", "chiave", "valore"), &MotoreVPX::imposta_paletta);
	ClassDB::bind_method(D_METHOD("leggi_paletta_proprieta", "i", "chiave"), &MotoreVPX::leggi_paletta_proprieta);
	ClassDB::bind_method(D_METHOD("stato_paletta", "i"), &MotoreVPX::stato_paletta);
	ClassDB::bind_method(D_METHOD("scrivi_paletta", "i", "angolo", "velocita", "momento"), &MotoreVPX::scrivi_paletta);
	ClassDB::bind_method(D_METHOD("spinner", "p", "dati", "mat"), &MotoreVPX::spinner);
	ClassDB::bind_method(D_METHOD("cancello", "p", "dati", "muro", "mat"), &MotoreVPX::cancello);
	ClassDB::bind_method(D_METHOD("molla", "p", "dati", "mat"), &MotoreVPX::molla);
	ClassDB::bind_method(D_METHOD("stato_mobile", "i"), &MotoreVPX::stato_mobile);
	ClassDB::bind_method(D_METHOD("scrivi_mobile", "i", "v"), &MotoreVPX::scrivi_mobile);
	ClassDB::bind_method(D_METHOD("apri_cancello", "i", "v"), &MotoreVPX::apri_cancello);
	ClassDB::bind_method(D_METHOD("tira_molla", "i"), &MotoreVPX::tira_molla);
	ClassDB::bind_method(D_METHOD("lascia_molla", "i"), &MotoreVPX::lascia_molla);
	ClassDB::bind_method(D_METHOD("buca", "p", "dati", "mat"), &MotoreVPX::buca);
	ClassDB::bind_method(D_METHOD("buca_crea_palla", "i", "raggio", "massa"), &MotoreVPX::buca_crea_palla);
	ClassDB::bind_method(D_METHOD("buca_calcia", "i", "angolo", "velocita", "inclinazione", "spostamento"), &MotoreVPX::buca_calcia);
	ClassDB::bind_method(D_METHOD("buca_distruggi_palla", "i"), &MotoreVPX::buca_distruggi_palla);
	ClassDB::bind_method(D_METHOD("buca_stato", "i"), &MotoreVPX::buca_stato);
	ClassDB::bind_method(D_METHOD("bersaglio", "p", "dati"), &MotoreVPX::bersaglio);
	ClassDB::bind_method(D_METHOD("bersaglio_giu", "i", "v"), &MotoreVPX::bersaglio_giu);
	ClassDB::bind_method(D_METHOD("stato_bersaglio", "i"), &MotoreVPX::stato_bersaglio);
	ClassDB::bind_method(D_METHOD("scrivi_bersaglio", "i", "v"), &MotoreVPX::scrivi_bersaglio);
	ClassDB::bind_method(D_METHOD("specchi_cambiati", "mobili", "bersagli", "buche"), &MotoreVPX::specchi_cambiati);
	ClassDB::bind_method(D_METHOD("specchi_dimentica"), &MotoreVPX::specchi_dimentica);
	ClassDB::bind_method(D_METHOD("prepara"), &MotoreVPX::prepara);
	ClassDB::bind_method(D_METHOD("nuova_palla", "pos", "vel", "raggio", "massa"), &MotoreVPX::nuova_palla);
	ClassDB::bind_method(D_METHOD("togli_palla", "id"), &MotoreVPX::togli_palla);
	ClassDB::bind_method(D_METHOD("leggi_palla", "id"), &MotoreVPX::leggi_palla);
	ClassDB::bind_method(D_METHOD("scrivi_palla", "id", "pos", "vel", "angmom", "presa"), &MotoreVPX::scrivi_palla);
	ClassDB::bind_method(D_METHOD("solido", "p", "v"), &MotoreVPX::solido);
	ClassDB::bind_method(D_METHOD("avanza_ms", "n"), &MotoreVPX::avanza_ms);
	ClassDB::bind_method(D_METHOD("tempo_ms"), &MotoreVPX::tempo_ms);
	ClassDB::bind_method(D_METHOD("giri"), &MotoreVPX::giri);
	ClassDB::bind_method(D_METHOD("quanti"), &MotoreVPX::quanti);
	ClassDB::bind_method(D_METHOD("albero"), &MotoreVPX::albero);
	ClassDB::bind_method(D_METHOD("muro_cancello", "cancello", "muro"), &MotoreVPX::muro_cancello);
	ClassDB::bind_method(D_METHOD("bordi_tavolo", "b"), &MotoreVPX::bordi_tavolo);
	ClassDB::bind_method(D_METHOD("triangoli_girati"), &MotoreVPX::triangoli_girati);
}
