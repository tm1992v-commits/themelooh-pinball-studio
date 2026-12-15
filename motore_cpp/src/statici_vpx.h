// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - native static hit tests of the rewritten Visual Pinball X physics (GDExtension).
//
// Derived from Visual Pinball X (https://github.com/vpinball/vpinball), files src/physics/collide.cpp, collide.h,
// collideex.cpp, physconst.h (LineSeg::HitTestBasic, HitCircle::HitTestBasicRadius, HitLineZ, HitLine3D, HitPoint,
// HitTriangle, Hit3DPoly::HitTest) - license: GPLv3+. Copyright (C) The Visual Pinball X developers.
// It is the same code as editor_app/motore_vpx/urti_vpx.gd (the GDScript version, kept as fallback), written in C++
// only for speed: the results must match the GDScript version on the bench (tools/banco_vpx.tscn).
// This file is distributed under GPLv3+ like the rest of Pinball Editor 2D.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <vector>

namespace ponte_vpx { struct Mondo; }

namespace godot {

class StaticiVPX : public RefCounted {
	GDCLASS(StaticiVPX, RefCounted)

public:
	enum Forma { LINEA = 0, CERCHIO = 1, LINEA_Z = 2, LINEA_3D = 3, PUNTO = 4, TRIANGOLO = 5, POLIGONO = 6 };

	struct Urto {
		int forma = 0;
		int tipo_obj = 0;            // m_ObjType (same numbers as UrtiVPX.Tipo)
		bool attivo = true;          // enabled and not a dropped target
		bool end_tol = false;        // LineSeg: ball radius end tolerance (gate rigid wall, profile 10.9)
		Vector3 bb_min, bb_max;
		// geometry
		Vector2 v1, v2, normal2;     // LineSeg
		double length = 0.0;
		Vector2 center;              // HitCircle / HitLineZ (xy)
		double radius = 0.0;
		double zlow = 0.0, zhigh = 0.0;
		Basis m;                     // HitLine3D
		Vector3 p;                   // HitPoint
		Vector3 tv[3];               // HitTriangle
		Vector3 normal3;             // HitTriangle / Hit3DPoly
		PackedVector3Array pts;      // Hit3DPoly
		Vector3 a3, b3;              // HitLine3D ends (for the original VPX object)
		bool estremi = false;
	};

	struct Coll {
		double hitdistance = 0.0;
		Vector3 hitnormal;
		double hit_org_normalvelocity = 0.0;
		bool is_contact = false;
	};

private:
	std::vector<Urto> urti;
	std::vector<std::vector<int>> celle;
	std::vector<int> timbro;
	int giro = 0;
	Vector2 minimo;
	int nx = 1, ny = 1;
	double cella = 32.0;
	bool p109 = false;
	int64_t conta = 0;
	bool originale = false;     // original VPX hit tests (vpx_originale/), default; MOTORE_VPX_ORIGINALE=0 = ours
	ponte_vpx::Mondo *mondo = nullptr;
	std::vector<int> maniglia;  // VPX object of each shape (-1 = ours, -2 = degenerate for VPX)
	int girati = 0, degeneri = 0;
	void costruisci_originali();

	double test_linea(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;
	double test_cerchio(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;
	double test_linea_z(const Vector2 &xy, double zl, double zh, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;
	double test_punto(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;
	double test_triangolo(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;
	bool test_originale(int k, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c, double &t) const;
	double test_poligono(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const;

protected:
	static void _bind_methods();

public:
	~StaticiVPX();
	int originali_girati() const;
	int originali_degeneri() const;
	int aggiungi_linea(Vector2 v1, Vector2 v2, double zl, double zh, int tipo_obj, bool end_tol);
	int aggiungi_cerchio(Vector2 c, double r, double zl, double zh, int tipo_obj);
	int aggiungi_linea_z(Vector2 xy, double zl, double zh, int tipo_obj);
	int aggiungi_linea_3d(Basis m, Vector2 xy, double zl, double zh, Vector3 bb_min, Vector3 bb_max, int tipo_obj);
	int aggiungi_punto(Vector3 p, int tipo_obj);
	int aggiungi_triangolo(Vector3 a, Vector3 b, Vector3 c, Vector3 normal, int tipo_obj);
	int aggiungi_poligono(PackedVector3Array pts, Vector3 normal, int tipo_obj);
	void imposta_attivo(int i, bool v);
	void estremi_linea_3d(int i, Vector3 a, Vector3 b);
	void imposta_profilo109(bool v);
	void prepara(double p_cella);
	int quanti() const;
	int64_t conta_test() const;
	// Tests the ball against every active shape whose box touches the ball box, in grid order, like the GDScript
	// version. Returns [n, (index, hittime, hitdistance, nx, ny, nz, hit_org_normalvelocity, is_contact, kind) * n]:
	// kind 1 = contact to register, kind 0 = the earliest hit found (at most one, last).
	PackedFloat64Array prova(Vector3 pos, Vector3 vel, double radius, Vector3 bb_min, Vector3 bb_max, double hittime, bool registra);
};

} // namespace godot
