// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - native static hit tests of the rewritten Visual Pinball X physics (GDExtension).
//
// Derived from Visual Pinball X (https://github.com/vpinball/vpinball), files src/physics/collide.cpp, collide.h,
// collideex.cpp, physconst.h - license: GPLv3+. Copyright (C) The Visual Pinball X developers.
// Line by line the same as editor_app/motore_vpx/urti_vpx.gd (GDScript fallback). As in GDScript, scalars are
// doubles and Godot vectors are 32-bit floats: the same arithmetic gives the same numbers on the bench.
// This file is distributed under GPLv3+ like the rest of Pinball Editor 2D.
#include "statici_vpx.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>
#include <cstdlib>

// 2026-11-29: ORIGINAL VPX hit tests (GPL files compiled unchanged, vpx_originale/), the default; the environment
// variable MOTORE_VPX_ORIGINALE=0 selects our line-by-line translation below (kept for comparison and as reference).
#include "../vpx_originale/ponte/ponte_vpx.h"

using namespace godot;

namespace {
constexpr double PHYS_TOUCH = 0.05;
constexpr double C_LOWNORMVEL = 0.0001;
constexpr double C_CONTACTVEL = 0.099;
constexpr double C_TOL_ENDPNTS = 0.0;
constexpr int TIPO_SPINNER = 4;
constexpr int TIPO_GATE = 5;

inline bool non_valido(double x) { return std::isnan(x) || std::isinf(x); }

// SolveQuadraticEq
inline bool quadratica(double a, double b, double c, double &t1, double &t2) {
	double d = b * b - 4.0 * a * c;
	if (d < 0.0)
		return false;
	d = std::sqrt(d);
	const double inv = -0.5 / a;
	t1 = (b + d) * inv;
	t2 = (b - d) * inv;
	return true;
}
} // namespace

// ------------------------------------------------------------------------------------------------ construction
int StaticiVPX::aggiungi_linea(Vector2 v1, Vector2 v2, double zl, double zh, int tipo_obj, bool end_tol) {
	Urto u;
	u.forma = LINEA;
	u.tipo_obj = tipo_obj;
	u.end_tol = end_tol;
	u.v1 = v1;
	u.v2 = v2;
	const Vector2 vt = v1 - v2;
	u.length = vt.length();
	const double inv = 1.0 / u.length;
	u.normal2 = Vector2(vt.y * inv, -vt.x * inv);
	u.bb_min = Vector3(std::min(v1.x, v2.x), std::min(v1.y, v2.y), zl);
	u.bb_max = Vector3(std::max(v1.x, v2.x), std::max(v1.y, v2.y), zh);
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_cerchio(Vector2 c, double r, double zl, double zh, int tipo_obj) {
	Urto u;
	u.forma = CERCHIO;
	u.tipo_obj = tipo_obj;
	u.center = c;
	u.radius = r;
	u.bb_min = Vector3(c.x - r, c.y - r, zl);
	u.bb_max = Vector3(c.x + r, c.y + r, zh);
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_linea_z(Vector2 xy, double zl, double zh, int tipo_obj) {
	Urto u;
	u.forma = LINEA_Z;
	u.tipo_obj = tipo_obj;
	u.center = xy;
	u.zlow = zl;
	u.zhigh = zh;
	u.bb_min = Vector3(xy.x, xy.y, zl);
	u.bb_max = Vector3(xy.x, xy.y, zh);
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_linea_3d(Basis m, Vector2 xy, double zl, double zh, Vector3 bb_min, Vector3 bb_max, int tipo_obj) {
	Urto u;
	u.forma = LINEA_3D;
	u.tipo_obj = tipo_obj;
	u.m = m;
	u.center = xy;
	u.zlow = zl;
	u.zhigh = zh;
	u.bb_min = bb_min;
	u.bb_max = bb_max;
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_punto(Vector3 p, int tipo_obj) {
	Urto u;
	u.forma = PUNTO;
	u.tipo_obj = tipo_obj;
	u.p = p;
	u.bb_min = p;
	u.bb_max = p;
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_triangolo(Vector3 a, Vector3 b, Vector3 c, Vector3 normal, int tipo_obj) {
	Urto u;
	u.forma = TRIANGOLO;
	u.tipo_obj = tipo_obj;
	u.tv[0] = a;
	u.tv[1] = b;
	u.tv[2] = c;
	u.normal3 = normal;
	u.bb_min = Vector3(std::min(a.x, std::min(b.x, c.x)), std::min(a.y, std::min(b.y, c.y)), std::min(a.z, std::min(b.z, c.z)));
	u.bb_max = Vector3(std::max(a.x, std::max(b.x, c.x)), std::max(a.y, std::max(b.y, c.y)), std::max(a.z, std::max(b.z, c.z)));
	urti.push_back(u);
	return (int)urti.size() - 1;
}

int StaticiVPX::aggiungi_poligono(PackedVector3Array pts, Vector3 normal, int tipo_obj) {
	Urto u;
	u.forma = POLIGONO;
	u.tipo_obj = tipo_obj;
	u.pts = pts;
	u.normal3 = normal;
	if (pts.size() > 0) {
		u.bb_min = pts[0];
		u.bb_max = pts[0];
		for (int i = 0; i < pts.size(); i++) {
			u.bb_min = u.bb_min.min(pts[i]);
			u.bb_max = u.bb_max.max(pts[i]);
		}
	}
	urti.push_back(u);
	return (int)urti.size() - 1;
}

void StaticiVPX::imposta_attivo(int i, bool v) {
	if (i >= 0 && i < (int)urti.size())
		urti[i].attivo = v;
}

void StaticiVPX::imposta_profilo109(bool v) { p109 = v; }

void StaticiVPX::estremi_linea_3d(int i, Vector3 a, Vector3 b) {
	if (i >= 0 && i < (int)urti.size()) {
		urti[i].a3 = a;
		urti[i].b3 = b;
		urti[i].estremi = true;
	}
}

int StaticiVPX::quanti() const { return (int)urti.size(); }

int64_t StaticiVPX::conta_test() const { return conta; }

// Grid instead of VPX's quadtree (same as fisica_vpx.gd prepara(): same cells, same order)
void StaticiVPX::prepara(double p_cella) {
	cella = p_cella;
	// 2026-11-29: the original VPX hit objects are the default (bench: equal or closer to VPX on every shot);
	// MOTORE_VPX_ORIGINALE=0 goes back to our translation below.
	const char *o = std::getenv("MOTORE_VPX_ORIGINALE");
	originale = !(o != nullptr && o[0] == '0');
	Vector2 lo(INFINITY, INFINITY), hi(-INFINITY, -INFINITY);
	for (const Urto &u : urti) {
		lo = lo.min(Vector2(u.bb_min.x, u.bb_min.y));
		hi = hi.max(Vector2(u.bb_max.x, u.bb_max.y));
	}
	if (urti.empty()) {
		lo = Vector2();
		hi = Vector2(1000, 2000);
	}
	minimo = lo - Vector2(cella, cella);
	nx = (int)((hi.x - minimo.x) / cella) + 2;
	ny = (int)((hi.y - minimo.y) / cella) + 2;
	celle.assign((size_t)nx * ny, std::vector<int>());
	for (int k = 0; k < (int)urti.size(); k++) {
		const Urto &u = urti[k];
		const int x0 = std::clamp((int)((u.bb_min.x - minimo.x) / cella), 0, nx - 1);
		const int x1 = std::clamp((int)((u.bb_max.x - minimo.x) / cella), 0, nx - 1);
		const int y0 = std::clamp((int)((u.bb_min.y - minimo.y) / cella), 0, ny - 1);
		const int y1 = std::clamp((int)((u.bb_max.y - minimo.y) / cella), 0, ny - 1);
		for (int y = y0; y <= y1; y++)
			for (int x = x0; x <= x1; x++)
				celle[(size_t)y * nx + x].push_back(k);
	}
	timbro.assign(urti.size(), 0);
	giro = 0;
	if (originale)
		costruisci_originali();
}

// ------------------------------------------------------------------------------------------------ hit tests
// LineSeg::HitTestBasic with direction, lateral and rigid all true (static walls)
double StaticiVPX::test_linea(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector2 &normal = u.normal2;
	const double bvx = vel.x;
	const double bvy = vel.y;
	const double bnv = bvx * normal.x + bvy * normal.y;
	if (bnv > C_LOWNORMVEL)
		return -1.0;
	const double bx = pos.x;
	const double by = pos.y;
	const double rolling = radius;
	const double bcpd = (bx - u.v1.x) * normal.x + (by - u.v1.y) * normal.y;
	double bnd = bcpd - rolling;
	if (u.tipo_obj == TIPO_SPINNER || u.tipo_obj == TIPO_GATE)
		bnd = bcpd + rolling;
	const bool inside = bnd <= 0.0;
	double hittime = 0.0;
	if (bnd < -radius || bcpd < 0.0)
		return -1.0;
	if (bnd <= PHYS_TOUCH) {
		if (inside || std::abs(bnv) > C_CONTACTVEL || bnd <= -PHYS_TOUCH)
			hittime = 0.0;
		else
			hittime = p109 ? 0.0 : bnd * (1.0 / (2.0 * PHYS_TOUCH)) + 0.5;
	} else if (std::abs(bnv) > C_LOWNORMVEL)
		hittime = bnd / -bnv;
	else
		return -1.0;
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	const double btv = bvx * normal.y - bvy * normal.x;
	const double btd = (bx - u.v1.x) * normal.y - (by - u.v1.y) * normal.x + btv * hittime;
	const double end_tol = u.end_tol ? radius : C_TOL_ENDPNTS;
	if (btd < -end_tol || btd > u.length + end_tol)
		return -1.0;
	const double hitz = pos.z + vel.z * hittime;
	if (hitz + radius * 0.5 < u.bb_min.z || hitz - radius * 0.5 > u.bb_max.z)
		return -1.0;
	c.hitnormal = Vector3(normal.x, normal.y, 0.0);
	c.hitdistance = bnd;
	c.is_contact = std::abs(bnv) <= C_CONTACTVEL && std::abs(bnd) <= PHYS_TOUCH;
	if (c.is_contact)
		c.hit_org_normalvelocity = bnv;
	return hittime;
}

// HitCircle::HitTestBasicRadius with direction, lateral and rigid all true (posts, bumper bases)
double StaticiVPX::test_cerchio(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector3 cc(u.center.x, u.center.y, 0.0);
	Vector3 dist = pos - cc;
	Vector3 dv = vel;
	const double target_radius = u.radius + radius;
	dist.z = 0.0;
	dv.z = 0.0;
	const double bcddsq = dist.length_squared();
	const double bcdd = std::sqrt(bcddsq);
	if (bcdd <= 1.0e-6)
		return -1.0;
	const double bb = dist.dot(dv);
	const double bnv = bb / bcdd;
	if (bnv > C_LOWNORMVEL)
		return -1.0;
	const double bnd = bcdd - target_radius;
	const double a = dv.length_squared();
	double hittime = 0.0;
	bool is_contact = false;
	if (bnd < PHYS_TOUCH) {
		if (bnd < -radius)
			return -1.0;
		else if (std::abs(bnv) <= C_CONTACTVEL)
			is_contact = true;
		else
			hittime = std::max(0.0, -bnd / bnv);
	} else {
		if (a < 1.0e-8)
			return -1.0;
		double t1, t2;
		if (!quadratica(a, 2.0 * bb, bcddsq - target_radius * target_radius, t1, t2))
			return -1.0;
		const bool un_hit = t1 * t2 < 0.0;
		hittime = un_hit ? std::max(t1, t2) : std::min(t1, t2);
	}
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	const double hitz = pos.z + vel.z * hittime;
	if (hitz + radius * 0.5 < u.bb_min.z || hitz - radius * 0.5 > u.bb_max.z)
		return -1.0;
	const double hitx = pos.x + vel.x * hittime;
	const double hity = pos.y + vel.y * hittime;
	const double sqrlen = (hitx - cc.x) * (hitx - cc.x) + (hity - cc.y) * (hity - cc.y);
	if (sqrlen > 1.0e-8) {
		const double inv = 1.0 / std::sqrt(sqrlen);
		c.hitnormal = Vector3((hitx - cc.x) * inv, (hity - cc.y) * inv, 0.0);
	} else
		c.hitnormal = Vector3(0, 1, 0);
	c.is_contact = is_contact;
	if (is_contact)
		c.hit_org_normalvelocity = bnv;
	c.hitdistance = bnd;
	return hittime;
}

// HitLineZ::HitTest (also used by HitLine3D in its rotated space)
double StaticiVPX::test_linea_z(const Vector2 &xy, double zl, double zh, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector2 bp2(pos.x, pos.y);
	const Vector2 dist = bp2 - xy;
	const Vector2 dv(vel.x, vel.y);
	const double bcddsq = dist.length_squared();
	const double bcdd = std::sqrt(bcddsq);
	if (bcdd <= 1.0e-6)
		return -1.0;
	const double bb = dist.dot(dv);
	const double bnv = bb / bcdd;
	if (bnv > C_CONTACTVEL)
		return -1.0;
	const double bnd = bcdd - radius;
	const double a = dv.length_squared();
	double hittime = 0.0;
	bool is_contact = false;
	if (bnd < PHYS_TOUCH) {
		if (std::abs(bnv) <= C_CONTACTVEL) {
			is_contact = true;
			hittime = 0.0;
		} else
			hittime = -bnd / bnv;
	} else {
		if (a < 1.0e-8)
			return -1.0;
		double t1, t2;
		if (!quadratica(a, 2.0 * bb, bcddsq - radius * radius, t1, t2))
			return -1.0;
		hittime = t1 * t2 < 0.0 ? std::max(t1, t2) : std::min(t1, t2);
	}
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	const double hitz = pos.z + hittime * vel.z;
	if (hitz < zl || hitz > zh)
		return -1.0;
	const Vector2 n = Vector2(pos.x + hittime * vel.x - xy.x, pos.y + hittime * vel.y - xy.y).normalized();
	c.hitnormal = Vector3(n.x, n.y, 0.0);
	c.is_contact = is_contact;
	if (is_contact)
		c.hit_org_normalvelocity = bnv;
	c.hitdistance = bnd;
	return hittime;
}

// HitPoint::HitTest
double StaticiVPX::test_punto(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector3 dist = pos - u.p;
	const double bcddsq = dist.length_squared();
	const double bcdd = std::sqrt(bcddsq);
	if (bcdd <= 1.0e-6)
		return -1.0;
	const double bb = dist.dot(vel);
	const double bnv = bb / bcdd;
	if (bnv > C_CONTACTVEL)
		return -1.0;
	const double bnd = bcdd - radius;
	const double a = vel.length_squared();
	double hittime = 0.0;
	bool is_contact = false;
	if (bnd < PHYS_TOUCH) {
		if (std::abs(bnv) <= C_CONTACTVEL)
			is_contact = true;
		else
			hittime = std::max(0.0, -bnd / bnv);
	} else {
		if (a < 1.0e-8)
			return -1.0;
		double t1, t2;
		if (!quadratica(a, 2.0 * bb, bcddsq - radius * radius, t1, t2))
			return -1.0;
		hittime = t1 * t2 < 0.0 ? std::max(t1, t2) : std::min(t1, t2);
	}
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	c.hitnormal = ((pos + (real_t)hittime * vel) - u.p).normalized();
	c.is_contact = is_contact;
	if (is_contact)
		c.hit_org_normalvelocity = bnv;
	c.hitdistance = bnd;
	return hittime;
}

// HitTriangle::HitTest
double StaticiVPX::test_triangolo(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector3 &normal = u.normal3;
	const double bnv = normal.dot(vel);
	if (bnv > C_CONTACTVEL)
		return -1.0;
	Vector3 hit_pos = pos - (real_t)radius * normal;
	const double bnd = normal.dot(hit_pos - u.tv[0]);
	if (bnd < -radius)
		return -1.0;
	bool is_contact = false;
	double hittime = 0.0;
	if (bnd <= PHYS_TOUCH) {
		if (std::abs(bnv) <= C_CONTACTVEL) {
			hittime = 0.0;
			is_contact = true;
		} else if (bnd <= 0.0)
			hittime = 0.0;
		else
			hittime = bnd / -bnv;
	} else if (std::abs(bnv) > C_LOWNORMVEL)
		hittime = bnd / -bnv;
	else
		return -1.0;
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	hit_pos += (real_t)hittime * vel;
	const Vector3 e0 = u.tv[2] - u.tv[0];
	const Vector3 e1 = u.tv[1] - u.tv[0];
	const Vector3 e2 = hit_pos - u.tv[0];
	const double d00 = e0.dot(e0);
	const double d01 = e0.dot(e1);
	const double d02 = e0.dot(e2);
	const double d11 = e1.dot(e1);
	const double d12 = e1.dot(e2);
	const double inv = 1.0 / (d00 * d11 - d01 * d01);
	const double uu = (d11 * d02 - d01 * d12) * inv;
	const double w = (d00 * d12 - d01 * d02) * inv;
	if (uu >= 0.0 && w >= 0.0 && uu + w <= 1.0) {
		c.hitnormal = normal;
		c.hitdistance = bnd;
		c.is_contact = is_contact;
		if (is_contact)
			c.hit_org_normalvelocity = bnv;
		return hittime;
	}
	return -1.0;
}

// Hit3DPoly::HitTest (solid polygons only: trigger polygons stay in GDScript)
double StaticiVPX::test_poligono(const Urto &u, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c) const {
	const Vector3 &normal = u.normal3;
	const double bnv = normal.dot(vel);
	if (bnv > C_LOWNORMVEL)
		return -1.0;
	Vector3 hit_pos = pos - (real_t)radius * normal;
	const double bnd = normal.dot(hit_pos - u.pts[0]);
	const bool inside = bnd <= 0.0;
	double hittime = 0.0;
	bool is_contact = false;
	if (bnd < -radius)
		return -1.0;
	if (bnd <= PHYS_TOUCH) {
		if (p109) {
			if (std::abs(bnv) <= C_CONTACTVEL && bnd > -PHYS_TOUCH) {
				hittime = 0.0;
				is_contact = true;
			} else if (inside)
				hittime = 0.0;
			else
				hittime = bnd / -bnv;
		} else {
			if (inside || std::abs(bnv) > C_CONTACTVEL || bnd <= -PHYS_TOUCH)
				hittime = 0.0;
			else
				hittime = bnd * (1.0 / (2.0 * PHYS_TOUCH)) + 0.5;
		}
	} else if (std::abs(bnv) > C_LOWNORMVEL)
		hittime = bnd / -bnv;
	else
		return -1.0;
	if (non_valido(hittime) || hittime < 0.0 || hittime > dtime)
		return -1.0;
	hit_pos += (real_t)hittime * vel;
	double x2 = u.pts[0].x;
	double y2 = u.pts[0].y;
	bool hx2 = hit_pos.x >= x2;
	bool hy2 = hit_pos.y <= y2;
	int cross = 0;
	const int cnt = (int)u.pts.size();
	for (int i = 0; i < cnt; i++) {
		const double x1 = x2;
		const double y1 = y2;
		const bool hx1 = hx2;
		const bool hy1 = hy2;
		const int j = i < cnt - 1 ? i + 1 : 0;
		x2 = u.pts[j].x;
		y2 = u.pts[j].y;
		hx2 = hit_pos.x >= x2;
		hy2 = hit_pos.y <= y2;
		if (y1 == y2 || (hy1 && hy2) || (!hy1 && !hy2) || (hx1 && hx2))
			continue;
		if (!hx1 && !hx2) {
			cross ^= 1;
			continue;
		}
		if (x2 == x1) {
			if (!hx2)
				cross ^= 1;
			continue;
		}
		if (x2 - (y2 - hit_pos.y) * (x1 - x2) / (y1 - y2) > hit_pos.x)
			cross ^= 1;
	}
	if (cross & 1) {
		c.hitnormal = normal;
		c.hitdistance = bnd;
		if (p109) {
			c.is_contact = is_contact;
			if (is_contact)
				c.hit_org_normalvelocity = bnv;
		}
		return hittime;
	}
	return -1.0;
}

// ------------------------------------------------------------------------------------------------ ball test
// The ORIGINAL VPX hit objects (vpx_originale/), built once in prepara() when MOTORE_VPX_ORIGINALE=1:
// LineSeg, HitCircle, HitLineZ, HitPoint (collide.cpp), HitLine3D, HitTriangle, Hit3DPoly (collideex.cpp). A 3D line
// whose two ends were not given (old GDScript engine) stays ours.
void StaticiVPX::costruisci_originali() {
	if (mondo)
		ponte_vpx::distruggi(mondo);
	mondo = ponte_vpx::crea();
	maniglia.assign(urti.size(), -1);
	const char *f = std::getenv("MOTORE_VPX_FILI_ORIGINALI"); // bench only: 0 = wires stay ours
	const bool fili = !(f != nullptr && f[0] == '0');
	girati = 0;
	degeneri = 0;
	for (size_t k = 0; k < urti.size(); k++) {
		const Urto &u = urti[k];
		bool g = false;
		int h = -1;
		switch (u.forma) {
			case LINEA: {
				const float a[2] = {(float)u.v1.x, (float)u.v1.y}, z[2] = {(float)u.v2.x, (float)u.v2.y};
				h = ponte_vpx::linea(mondo, a, z, (float)u.bb_min.z, (float)u.bb_max.z, u.tipo_obj, u.end_tol, p109);
				break;
			}
			case CERCHIO: {
				const float cc[2] = {(float)u.center.x, (float)u.center.y};
				h = ponte_vpx::cerchio(mondo, cc, (float)u.radius, (float)u.bb_min.z, (float)u.bb_max.z, u.tipo_obj, p109);
				break;
			}
			case LINEA_Z: {
				const float xy[2] = {(float)u.center.x, (float)u.center.y};
				h = ponte_vpx::linea_z(mondo, xy, (float)u.zlow, (float)u.zhigh, u.tipo_obj, p109);
				break;
			}
			case PUNTO: {
				const float p[3] = {(float)u.p.x, (float)u.p.y, (float)u.p.z};
				h = ponte_vpx::punto(mondo, p, u.tipo_obj, p109);
				break;
			}
			case LINEA_3D: {
				if (u.estremi && fili) {
					const float a[3] = {(float)u.a3.x, (float)u.a3.y, (float)u.a3.z};
					const float b[3] = {(float)u.b3.x, (float)u.b3.y, (float)u.b3.z};
					h = ponte_vpx::linea_3d(mondo, a, b, u.tipo_obj, p109);
				}
				break;
			}
			case TRIANGOLO: {
				const float a[3] = {(float)u.tv[0].x, (float)u.tv[0].y, (float)u.tv[0].z};
				const float b[3] = {(float)u.tv[1].x, (float)u.tv[1].y, (float)u.tv[1].z};
				const float c[3] = {(float)u.tv[2].x, (float)u.tv[2].y, (float)u.tv[2].z};
				const float n[3] = {(float)u.normal3.x, (float)u.normal3.y, (float)u.normal3.z};
				h = ponte_vpx::triangolo(mondo, a, b, c, n, u.tipo_obj, p109, g);
				if (h < 0) {
					h = -2; // degenerate for VPX: VPX does not add it, so it is never tested
					degeneri++;
				}
				break;
			}
			case POLIGONO: {
				std::vector<float> xyz;
				for (int i = 0; i < u.pts.size(); i++) {
					xyz.push_back(u.pts[i].x); xyz.push_back(u.pts[i].y); xyz.push_back(u.pts[i].z);
				}
				const float n[3] = {(float)u.normal3.x, (float)u.normal3.y, (float)u.normal3.z};
				h = ponte_vpx::poligono(mondo, xyz.data(), (int)u.pts.size(), n, u.tipo_obj, p109, g);
				break;
			}
			default:
				break;
		}
		if (g)
			girati++;
		maniglia[k] = h;
	}
}

// true = done by the original VPX object (t and c filled); false = shape not covered, our code is used
bool StaticiVPX::test_originale(int k, const Vector3 &pos, const Vector3 &vel, double radius, double dtime, Coll &c, double &t) const {
	const int h = maniglia[k];
	if (h == -1)
		return false;
	if (h == -2) {
		t = -1.0;
		return true;
	}
	ponte_vpx::Palla b{{(float)pos.x, (float)pos.y, (float)pos.z}, {(float)vel.x, (float)vel.y, (float)vel.z}, (float)radius};
	ponte_vpx::Coll pc;
	t = ponte_vpx::prova(mondo, h, b, (float)dtime, pc);
	c.hitdistance = pc.hitdistance;
	c.hitnormal = Vector3(pc.nx, pc.ny, pc.nz);
	c.hit_org_normalvelocity = pc.hit_org_normalvelocity;
	c.is_contact = pc.is_contact;
	return true;
}

int StaticiVPX::originali_girati() const { return girati; }
int StaticiVPX::originali_degeneri() const { return degeneri; }

StaticiVPX::~StaticiVPX() {
	if (mondo)
		ponte_vpx::distruggi(mondo);
}

PackedFloat64Array StaticiVPX::prova(Vector3 pos, Vector3 vel, double radius, Vector3 bmin, Vector3 bmax, double hittime, bool registra) {
	PackedFloat64Array out;
	out.push_back(0.0);
	if (urti.empty())
		return out;
	giro++;
	const int x0 = std::clamp((int)((bmin.x - minimo.x) / cella), 0, nx - 1);
	const int x1 = std::clamp((int)((bmax.x - minimo.x) / cella), 0, nx - 1);
	const int y0 = std::clamp((int)((bmin.y - minimo.y) / cella), 0, ny - 1);
	const int y1 = std::clamp((int)((bmax.y - minimo.y) / cella), 0, ny - 1);
	double cur = hittime;
	int n = 0;
	int best = -1;
	double best_t = 0.0;
	Coll best_c;
	for (int y = y0; y <= y1; y++) {
		for (int x = x0; x <= x1; x++) {
			for (int k : celle[(size_t)y * nx + x]) {
				if (timbro[k] == giro)
					continue;
				timbro[k] = giro;
				const Urto &u = urti[k];
				if (u.bb_max.x < bmin.x || u.bb_min.x > bmax.x || u.bb_max.y < bmin.y || u.bb_min.y > bmax.y || u.bb_max.z < bmin.z || u.bb_min.z > bmax.z)
					continue;
				if (!u.attivo)
					continue;
				conta++;
				Coll c;
				double t = -1.0;
				if (originale && test_originale(k, pos, vel, radius, cur, c, t)) {
					// done by the original VPX code
				} else switch (u.forma) {
					case LINEA: t = test_linea(u, pos, vel, radius, cur, c); break;
					case CERCHIO: t = test_cerchio(u, pos, vel, radius, cur, c); break;
					case LINEA_Z: t = test_linea_z(u.center, u.zlow, u.zhigh, pos, vel, radius, cur, c); break;
					case LINEA_3D: {
						t = test_linea_z(u.center, u.zlow, u.zhigh, u.m.xform(pos), u.m.xform(vel), radius, cur, c);
						if (t >= 0.0)
							c.hitnormal = u.m.transposed().xform(c.hitnormal);
						break;
					}
					case PUNTO: t = test_punto(u, pos, vel, radius, cur, c); break;
					case TRIANGOLO: t = test_triangolo(u, pos, vel, radius, cur, c); break;
					case POLIGONO: t = test_poligono(u, pos, vel, radius, cur, c); break;
				}
				if (t >= 0.0 && t <= cur) {
					if (c.is_contact && registra) {
						out.push_back(k); out.push_back(t); out.push_back(c.hitdistance);
						out.push_back(c.hitnormal.x); out.push_back(c.hitnormal.y); out.push_back(c.hitnormal.z);
						out.push_back(c.hit_org_normalvelocity); out.push_back(1.0); out.push_back(1.0);
						n++;
					} else {
						cur = t;
						best = k;
						best_t = t;
						best_c = c;
					}
				}
			}
		}
	}
	if (best >= 0) {
		out.push_back(best); out.push_back(best_t); out.push_back(best_c.hitdistance);
		out.push_back(best_c.hitnormal.x); out.push_back(best_c.hitnormal.y); out.push_back(best_c.hitnormal.z);
		out.push_back(best_c.hit_org_normalvelocity); out.push_back(best_c.is_contact ? 1.0 : 0.0); out.push_back(0.0);
		n++;
	}
	out.set(0, n);
	return out;
}

void StaticiVPX::_bind_methods() {
	ClassDB::bind_method(D_METHOD("estremi_linea_3d", "i", "a", "b"), &StaticiVPX::estremi_linea_3d);
	ClassDB::bind_method(D_METHOD("originali_girati"), &StaticiVPX::originali_girati);
	ClassDB::bind_method(D_METHOD("originali_degeneri"), &StaticiVPX::originali_degeneri);
	ClassDB::bind_method(D_METHOD("aggiungi_linea", "v1", "v2", "zl", "zh", "tipo_obj", "end_tol"), &StaticiVPX::aggiungi_linea);
	ClassDB::bind_method(D_METHOD("aggiungi_cerchio", "c", "r", "zl", "zh", "tipo_obj"), &StaticiVPX::aggiungi_cerchio);
	ClassDB::bind_method(D_METHOD("aggiungi_linea_z", "xy", "zl", "zh", "tipo_obj"), &StaticiVPX::aggiungi_linea_z);
	ClassDB::bind_method(D_METHOD("aggiungi_linea_3d", "m", "xy", "zl", "zh", "bb_min", "bb_max", "tipo_obj"), &StaticiVPX::aggiungi_linea_3d);
	ClassDB::bind_method(D_METHOD("aggiungi_punto", "p", "tipo_obj"), &StaticiVPX::aggiungi_punto);
	ClassDB::bind_method(D_METHOD("aggiungi_triangolo", "a", "b", "c", "normal", "tipo_obj"), &StaticiVPX::aggiungi_triangolo);
	ClassDB::bind_method(D_METHOD("aggiungi_poligono", "pts", "normal", "tipo_obj"), &StaticiVPX::aggiungi_poligono);
	ClassDB::bind_method(D_METHOD("imposta_attivo", "i", "v"), &StaticiVPX::imposta_attivo);
	ClassDB::bind_method(D_METHOD("imposta_profilo109", "v"), &StaticiVPX::imposta_profilo109);
	ClassDB::bind_method(D_METHOD("prepara", "cella"), &StaticiVPX::prepara);
	ClassDB::bind_method(D_METHOD("quanti"), &StaticiVPX::quanti);
	ClassDB::bind_method(D_METHOD("conta_test"), &StaticiVPX::conta_test);
	ClassDB::bind_method(D_METHOD("prova", "pos", "vel", "radius", "bb_min", "bb_max", "hittime", "registra"), &StaticiVPX::prova);
}
