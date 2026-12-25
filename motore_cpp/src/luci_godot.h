// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - LuciVPX: the lights of a VPX table (state, blinking, fading) with the VPX logic (2026-11-29,
// point D). Godot face of vpx_originale/ponte/luci_vpx.cpp (light.cpp logic + original bulb.cpp). GPL-3.0-or-later.
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <vector>
#include "luci_vpx.h"

namespace godot {

class LuciVPX : public RefCounted {
	GDCLASS(LuciVPX, RefCounted)
	std::vector<luci_vpx::Luce> luci;
	uint32_t tempo_ms = 0;

protected:
	static void _bind_methods();

public:
	// intensity * scale as in VPX; fader 0 none / 1 linear / 2 incandescent; speeds per ms; pattern "10"…; state 0..1 or 2
	int aggiungi(double intensita, int fader, double su, double giu, const String &pattern, int intervallo, double stato);
	void imposta_stato(int id, double stato);
	void imposta_schema(int id, const String &pattern);
	void imposta_intervallo(int id, int intervallo);
	void imposta_forza(int id, double piena);  // Intensity * IntensityScale written by the script
	void avanza(int ms);                       // time goes on by ms (VPX calls UpdateAnimation once per frame)
	double stato(int id) const;                // m_inPlayState of the light (0..1, 2 = blinking)
	double intensita(int id) const;
	bool accesa(int id) const;
	PackedFloat32Array tutte() const;          // current intensity of every light, in order of aggiungi()
	int quante() const { return (int)luci.size(); }
};

}
