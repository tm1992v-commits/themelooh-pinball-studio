// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - LuciVPX, see luci_godot.h. GPL-3.0-or-later.
#include "luci_godot.h"
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

int LuciVPX::aggiungi(double intensita, int fader, double su, double giu, const String &pattern, int intervallo, double stato)
{
	luci_vpx::Luce l;
	l.m_intensity = (float)intensita;
	l.m_fader = fader;
	l.m_fadeSpeedUp = (float)su;
	l.m_fadeSpeedDown = (float)giu;
	l.m_rgblinkpattern = pattern.utf8().get_data();
	l.m_blinkinterval = (uint32_t)(intervallo > 0 ? intervallo : 125);
	l.m_inPlayState = (float)stato;
	luci_vpx::inizia(l, tempo_ms);
	luci.push_back(l);
	return (int)luci.size() - 1;
}

void LuciVPX::imposta_stato(int id, double stato)
{
	if (id >= 0 && id < (int)luci.size())
		luci_vpx::stato(luci[id], (float)stato, tempo_ms);
}

void LuciVPX::imposta_schema(int id, const String &pattern)
{
	if (id >= 0 && id < (int)luci.size())
		luci_vpx::schema(luci[id], pattern.utf8().get_data(), tempo_ms);
}

void LuciVPX::imposta_intervallo(int id, int intervallo)
{
	if (id >= 0 && id < (int)luci.size())
		luci_vpx::intervallo(luci[id], intervallo, tempo_ms);
}

void LuciVPX::imposta_forza(int id, double piena)
{
	if (id >= 0 && id < (int)luci.size())
		luci_vpx::forza(luci[id], (float)piena);
}

void LuciVPX::avanza(int ms)
{
	if (ms <= 0)
		return;
	tempo_ms += (uint32_t)ms;
	for (luci_vpx::Luce &l : luci)
		luci_vpx::anima(l, tempo_ms, (float)ms);
}

double LuciVPX::stato(int id) const { return id >= 0 && id < (int)luci.size() ? (double)luci[id].m_inPlayState : 0.0; }
double LuciVPX::intensita(int id) const { return id >= 0 && id < (int)luci.size() ? luci[id].m_currentIntensity : 0.0; }
bool LuciVPX::accesa(int id) const { return id >= 0 && id < (int)luci.size() && luci_vpx::accesa(luci[id]); }

PackedFloat32Array LuciVPX::tutte() const
{
	PackedFloat32Array a;
	a.resize((int64_t)luci.size());
	for (size_t i = 0; i < luci.size(); i++)
		a[(int64_t)i] = luci[i].m_currentIntensity;
	return a;
}

void LuciVPX::_bind_methods()
{
	ClassDB::bind_method(D_METHOD("aggiungi", "intensita", "fader", "su", "giu", "pattern", "intervallo", "stato"), &LuciVPX::aggiungi);
	ClassDB::bind_method(D_METHOD("imposta_stato", "id", "stato"), &LuciVPX::imposta_stato);
	ClassDB::bind_method(D_METHOD("imposta_schema", "id", "pattern"), &LuciVPX::imposta_schema);
	ClassDB::bind_method(D_METHOD("imposta_intervallo", "id", "intervallo"), &LuciVPX::imposta_intervallo);
	ClassDB::bind_method(D_METHOD("imposta_forza", "id", "piena"), &LuciVPX::imposta_forza);
	ClassDB::bind_method(D_METHOD("avanza", "ms"), &LuciVPX::avanza);
	ClassDB::bind_method(D_METHOD("stato", "id"), &LuciVPX::stato);
	ClassDB::bind_method(D_METHOD("intensita", "id"), &LuciVPX::intensita);
	ClassDB::bind_method(D_METHOD("accesa", "id"), &LuciVPX::accesa);
	ClassDB::bind_method(D_METHOD("tutte"), &LuciVPX::tutte);
	ClassDB::bind_method(D_METHOD("quante"), &LuciVPX::quante);
}
