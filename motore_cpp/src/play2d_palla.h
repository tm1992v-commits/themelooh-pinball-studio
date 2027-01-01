// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - Play2DPallaCpp: the ball drawn only where it is visible (step G5b of PIANO_GRAFICA_COME_PLAY2D.md).
// Copied from VUPIICS src/renderer/Play2D.cpp (GPLv3+): DrawBallMasked 1580-2031 (without diagnostics and photos),
// ProjectBall 594-630, SampleBilinear 1552-1578, PoseDepth 198-224, Invert4 561-591, and the bake loading of
// IsReady 1038-1095 and 1284-1297. Same precision as that C++: double where it uses double, float where it uses float.
// No drawing: maschera() returns the same Dictionary as Play2DPalla.maschera (GDScript).
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <cstdint>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <vector>

namespace godot {

class Play2DPallaCpp : public RefCounted {
	GDCLASS(Play2DPallaCpp, RefCounted)

	struct BallImage {
		int w = 0, h = 0;
		std::vector<uint8_t> px;
	};

	// The bake (same data as the statics of Play2D.cpp): s_bakedW/H (100), s_cam/s_invVP/s_vp/s_zNear/s_haveVP (553-555),
	// s_dist (526), s_distOpaque/s_trasp (529-530), s_ballPages/s_ballSimple (541-542), s_plasticaPiu/Meno (546),
	// s_profCache/s_profOrder (192-193), s_profFolder (191)
	float s_bakedW = 1.f, s_bakedH = 1.f;
	double s_cam[3] = { 0.0, 0.0, 0.0 }, s_invVP[16] = {}, s_vp[16] = {};
	double s_zNear = -1.0;
	bool s_haveVP = false;
	std::vector<float> s_dist;
	std::vector<float> s_distOpaque;
	std::vector<uint8_t> s_trasp;
	BallImage s_plasticaPiu, s_plasticaMeno;
	std::map<int, BallImage> s_ballPages; // atlas page -> its pixels
	std::set<int> s_pagine_fallite; // pages tried and not readable (not loaded twice)
	BallImage s_ballSimple; // palla.png
	String s_cartella; // bake folder
	std::string s_profFolder; // Play2D.cpp:191 (s_profFolder)
	// Play2D.cpp:192 (F15): shared, so a ball keeps its map alive even when the cache drops the first of the 8
	std::map<std::string, std::shared_ptr<const std::vector<uint16_t>>> s_profCache;
	std::vector<std::string> s_profOrder; // Play2D.cpp:193

	// One pose ready for the ball loop (plays the role of the locals of Play2D.cpp:1897-1941): F15
	struct Posaf {
		bool haProf = false;
		float x = 0.f, y = 0.f, w = 0.f, h = 0.f;
		float base = 0.f, scala = 0.25f, opacita = 1.f;
		int fx0 = 0, fy0 = 0, fw = 0, fh = 0; // rounded rectangle of the pose (1907)
		int ax0 = 0, ay0 = 0, ax1 = 0, ay1 = 0; // its part that crosses the ball rectangle (1908-1909)
		std::shared_ptr<const std::vector<uint16_t>> mappa; // depth map of the pose (1912)
	};

	// What maschera/maschere need between prepara (main thread), calcola (any thread) and risultato (main thread): F15
	struct Lavoro {
		enum Esito { NESSUNA, VUOTA, INTERA_SEMPLICE, INTERA_COMPLETA, NIENTE, COPERTA, TOPPA };
		Esito esito = NESSUNA;
		Dictionary fotogramma; // only for risultato: the frame dictionary as passed by the caller
		bool ha_fotogramma = false;
		int W = 0, H = 0;
		float px = 0.f, py = 0.f, pz = 0.f, r = 0.f;
		float c_x = 0.f, c_y = 0.f, rx = 0.f, ry = 0.f;
		const BallImage *img = nullptr;
		float u0 = 0.f, v0 = 0.f, u1 = 1.f, v1 = 1.f;
		int x0 = 0, y0 = 0, w = 0, h = 0;
		double rr = 0.0;
		double oc[3] = { 0.0, 0.0, 0.0 };
		double oc2 = 0.0;
		std::vector<Posaf> pose;
		std::vector<uint8_t> pixels;
		int nDisc = 0, nBehind = 0, nascosti = 0, visibili = 0, posaCoperti = 0;
		bool coerente = true;
	};

protected:
	static void _bind_methods();

public:
	Play2DPallaCpp() = default;
	// Reads distanza.bin, distanza_opaca.bin, trasparenza.bin, plastica_piu/meno and the ball atlas pages of the bake
	// (IsReady 1038-1095, 1284-1297) and sets the baking camera (camera, inv_vp, z_vicino; s_vp = Invert4(inv_vp)).
	// Returns true when distanza.bin is usable (ball cover on).
	bool carica(const String &cartella_cottura, int64_t larghezza, int64_t altezza, const PackedFloat64Array &camera,
		const PackedFloat64Array &inv_vp, double z_vicino);
	// Same view (camera, inv_vp, z_vicino) with the view-projection vp already inverted by the caller, without
	// reloading the bake files (Play2DDati.vp, vp = Invert4(inv_vp) in normal use).
	void imposta_vista(const PackedFloat64Array &camera, const PackedFloat64Array &inv_vp, const PackedFloat64Array &vp,
		double z_vicino);
	// DrawBallMasked 1580-2031 without diagnostics and photos: pos = ball position, raggio = ball radius, fotogramma =
	// the chosen ball frame {pagina, u0, v0, u1, v1} ({} = palla.png), pose = the active poses of this frame with a
	// depth map [{x, y, w, h, opacita, file, base, scala, ha_prof, cartella}].
	Dictionary maschera(const Vector3 &pos, double raggio, const Dictionary &fotogramma, const Array &pose);
	// F15: same as maschera for many balls at once. palle = [[pos: Vector3, raggio: float, fotogramma: Dictionary], ...];
	// returns one result per ball in the same order. With piu_core and at least two balls to compute, the balls run on
	// worker threads (WorkerThreadPool group task) while the main thread computes the first; all are ready on return.
	Array maschere(const Array &palle, const Array &pose, bool piu_core);

private:
	// F15: maschera split in three (prepara: main thread, Godot types; calcola: numbers only, any thread; risultato: main thread)
	void prepara(Lavoro &l, const Vector3 &pos, double raggio, const Dictionary &fotogramma, const Array &pose);
	void calcola(Lavoro &l) const;
	Dictionary risultato(const Lavoro &l);
	static bool Invert4(const double *m, double *inv); // Play2D.cpp:561-591
	void ProjectBall(float px, float py, float pz, float r, float &cx, float &cy, float &rx) const; // Play2D.cpp:594-630
	bool LoadCpuImage(const String &path, BallImage &out); // Play2D.cpp:656-672
	const BallImage *pagina_pallina(int pg);
	std::shared_ptr<const std::vector<uint16_t>> PoseDepth(const String &cartella, const String &file, int n); // Play2D.cpp:198-224 (F15)
	static void SampleBilinear(const BallImage &img, double fx, double fy, float out[4]); // Play2D.cpp:1552-1578
};

} // namespace godot
