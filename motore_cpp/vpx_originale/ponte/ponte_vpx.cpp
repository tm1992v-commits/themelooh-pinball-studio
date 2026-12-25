// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - bridge to the ORIGINAL VPX hit objects (see ponte_vpx.h). Our own code, GPL-3.0-or-later.
// The objects are the VPX classes of src/physics/collide.cpp and collideex.cpp (GPLv3+, compiled unchanged):
// LineSeg, HitCircle, HitLineZ, HitPoint, HitLine3D, HitTriangle, Hit3DPoly. Their HitTest is called as it is.
#include "core/stdafx.h"
#include "physics/collideex.h"
#include "ponte_vpx.h"

#include <memory>

// global that VPX defines in a file we do not compile (random generator state, as VUPIICS starts it).
// VUPIICS src/core/def.cpp:41: uint64_t mwc64x_state = 4077358422479273989ull;
uint64_t mwc64x_state = 4077358422479273989ull;

struct ponte_vpx::Mondo {
	std::vector<std::unique_ptr<HitObject>> oggetti;
};

namespace {

eObjType tipo_vpx(const int tipo, const eObjType base)
{
	switch (tipo) {
		case 4: return eSpinner;
		case 5: return eGate;
		case 6: return eHitTarget;
		case 7: return ePrimitive;
		case 8: return eTrigger;
		case 9: return eKicker;
		default: return base;
	}
}

int aggiungi(ponte_vpx::Mondo *m, HitObject *h, const int tipo, const eObjType base, const bool p109)
{
	h->m_ObjType = tipo_vpx(tipo, base);
	h->m_physicProfile = p109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	// hit objects of the GDScript fallback path are tested one by one (HitTest only): no engine behind them
	h->CalcHitBBox();
	m->oggetti.emplace_back(h);
	return (int)m->oggetti.size() - 1;
}

} // namespace

namespace ponte_vpx {

Mondo *crea() { return new Mondo(); }
void distruggi(Mondo *m) { delete m; }

int linea(Mondo *m, const float v1[2], const float v2[2], float zlow, float zhigh, int tipo, bool end_tol, bool p109)
{
	LineSeg *h = new LineSeg(nullptr, Vertex2D(v1[0], v1[1]), Vertex2D(v2[0], v2[1]), zlow, zhigh);
	h->m_ballRadiusEndTolerance = end_tol;
	return aggiungi(m, h, tipo, eLineSeg, p109);
}

int cerchio(Mondo *m, const float centro[2], float raggio, float zlow, float zhigh, int tipo, bool p109)
{
	return aggiungi(m, new HitCircle(nullptr, Vertex2D(centro[0], centro[1]), raggio, zlow, zhigh), tipo, eCircle, p109);
}

int linea_z(Mondo *m, const float xy[2], float zlow, float zhigh, int tipo, bool p109)
{
	return aggiungi(m, new HitLineZ(nullptr, Vertex2D(xy[0], xy[1]), zlow, zhigh), tipo, eJoint, p109);
}

int punto(Mondo *m, const float p[3], int tipo, bool p109)
{
	return aggiungi(m, new HitPoint(nullptr, Vertex3Ds(p[0], p[1], p[2])), tipo, ePoint, p109);
}

int linea_3d(Mondo *m, const float a[3], const float b[3], int tipo, bool p109)
{
	return aggiungi(m, new HitLine3D(nullptr, Vertex3Ds(a[0], a[1], a[2]), Vertex3Ds(b[0], b[1], b[2])), tipo, e3DLine, p109);
}

int triangolo(Mondo *m, const float a[3], const float b[3], const float c[3], const float atteso[3], int tipo, bool p109, bool &girato)
{
	Vertex3Ds v[3] = {Vertex3Ds(a[0], a[1], a[2]), Vertex3Ds(b[0], b[1], b[2]), Vertex3Ds(c[0], c[1], c[2])};
	const PhysicProfile pr = p109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	HitTriangle *h = new HitTriangle(nullptr, v, pr);
	girato = false;
	if (h->m_normal.Dot(Vertex3Ds(atteso[0], atteso[1], atteso[2])) < 0.f) {
		delete h;
		std::swap(v[1], v[2]);
		h = new HitTriangle(nullptr, v, pr);
		girato = true;
	}
	if (h->IsDegenerate()) {
		delete h;
		return -1;
	}
	return aggiungi(m, h, tipo, eTriangle, p109);
}

int poligono(Mondo *m, const float *xyz, int n, const float atteso[3], int tipo, bool p109, bool &girato)
{
	// orientation of the given vertex order (Newell's sum, our own check). Hit3DPoly::Init takes MINUS the Newell sum
	// (it wants counter-clockwise vertices), so the order is right when -sum points like `atteso`.
	float nx = 0.f, ny = 0.f, nz = 0.f;
	for (int i = 0; i < n; i++) {
		const float *p = xyz + 3 * i, *q = xyz + 3 * ((i + 1) % n);
		nx += (p[1] - q[1]) * (p[2] + q[2]);
		ny += (p[2] - q[2]) * (p[0] + q[0]);
		nz += (p[0] - q[0]) * (p[1] + q[1]);
	}
	girato = -(nx * atteso[0] + ny * atteso[1] + nz * atteso[2]) < 0.f;
	Vertex3Ds *v = new Vertex3Ds[n]; // owned and deleted by Hit3DPoly
	for (int i = 0; i < n; i++) {
		const int k = girato ? n - 1 - i : i;
		v[i] = Vertex3Ds(xyz[3 * k], xyz[3 * k + 1], xyz[3 * k + 2]);
	}
	return aggiungi(m, new Hit3DPoly(nullptr, v, n), tipo, e3DPoly, p109);
}

float prova(const Mondo *m, int h, const Palla &b, float dtime, Coll &c)
{
	BallS s;
	s.m_pos = Vertex3Ds(b.pos[0], b.pos[1], b.pos[2]);
	s.m_vel = Vertex3Ds(b.vel[0], b.vel[1], b.vel[2]);
	s.m_radius = b.radius;
	s.m_vpVolObjs = nullptr;
	CollisionEvent e;
	const float t = m->oggetti[h]->HitTest(s, dtime, e);
	c.hitdistance = e.m_hitdistance;
	c.nx = e.m_hitnormal.x;
	c.ny = e.m_hitnormal.y;
	c.nz = e.m_hitnormal.z;
	c.hit_org_normalvelocity = e.m_hit_org_normalvelocity;
	c.is_contact = e.m_isContact;
	return t;
}

} // namespace ponte_vpx
