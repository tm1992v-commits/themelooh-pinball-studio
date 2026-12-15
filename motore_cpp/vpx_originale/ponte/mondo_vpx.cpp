// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - the world of the native VPX engine (see mondo_vpx.h). Our own code, GPL-3.0-or-later.
// Every collider, the ball and the flipper are the ORIGINAL VPX classes (collide.cpp, collideex.cpp, hitball.cpp,
// hitflipper.cpp, kdtree.cpp: GPLv3+, compiled unchanged). The cycle below follows, step by step, the algorithm of
// PhysicsEngine::UpdatePhysics (the per-millisecond part) and PhysicsEngine::PhysicsSimulateCycle of VPX
// (src/physics/PhysicsEngine.cpp, GPLv3+, Copyright (C) The Visual Pinball X developers): same order, same constants,
// same random choices (rand_mt_01). Our container replaces the VPX player (timers, script, input, plugins).
#include "core/stdafx.h"
#include "physics/collideex.h"
#include "physics/hitflipper.h"
#include "physics/kdtree.h"
#include "parts/bumper.h"
#include "parts/flipper.h"
#include "parts/gate.h"
#include "parts/kicker.h"
#include "meshes/kickerHitMesh.h"
#include "parts/plunger.h"
#include "parts/spinner.h"
#include "physics/hitplunger.h"
#include "parts/hittarget.h"
#include "parts/surface.h"
#include "parts/trigger.h"
#include "mondo_vpx.h"

#include <memory>
#include <unordered_map>

extern uint64_t mwc64x_state; // VPX random generator state (defined in ponte_vpx.cpp)

namespace mondo_vpx {

struct Chi { Mondo *m; int parte; };

struct Parte {
	int genere = GENERICO;
	std::unique_ptr<IFireEvents> eventi; // the VPX part stand-in (Bumper, Trigger, HitTarget, Flipper, Surface…)
	Chi chi;
	std::vector<HitObject *> urti;    // colliders of the part (Collidable)
};

struct Limite { float massimo; int ogni_ms; };

struct Bersaglio {
	HitTarget *ht;
	DatiBersaglio d;
	bool anima = false, giu_mov = false;
	float offset = 0.f;
	int tempo = 0;
};

struct Mobile {
	int genere;                         // SPINNER, CANCELLO, MOLLA
	std::unique_ptr<HitObject> h;
	LineSeg *muro = nullptr;            // gate: rigid one-way segment (VPX Gate::m_plineseg)
	Gate *gate = nullptr;
};

struct Mondo {
	PhysicsEngine motore;               // our stand-in (collegamenti/physics/PhysicsEngine.h): contacts, gravity, time
	std::vector<std::unique_ptr<HitObject>> statici;
	std::vector<std::unique_ptr<HitFlipper>> palette;
	std::vector<std::unique_ptr<Parte>> parti;
	std::vector<MoverObject *> mover;   // m_vmover of VPX: part movers first, then the balls (in creation order)
	std::vector<HitFlipper *> vflippers;
	std::vector<Mobile> mobili;         // spinners, gates, plungers
	std::vector<KickerHitCircle *> buche;
	std::vector<Bersaglio> bersagli;
	std::unordered_map<int, std::unique_ptr<HitBall>> palline;
	std::unordered_map<const HitBall *, int> id_palla;
	int prossima_palla = 1;
	HitKD albero_statico{nullptr};       // VPX: m_hitoctree (a quadtree, or this kd-tree: same colliders found)
	HitKD albero_dinamico{nullptr};      // VPX: m_hitoctree_dynamic (kd-tree)
	HitPlane piano{nullptr, Vertex3Ds(0.f, 0.f, 1.f), 0.f};
	HitPlane vetro{nullptr, Vertex3Ds(0.f, 0.f, -1.f), 210.f};
	bool piano_implicito = true;
	std::vector<Limite> limiti;
	Evento evento = nullptr;
	void *utente = nullptr;
	HitBall *attiva = nullptr;          // VPX g_pplayer->m_pactiveball: the ball doing the collision
	uint64_t giri = 0;
	Mondo() : albero_statico(&motore), albero_dinamico(&motore) {}
};

} // namespace mondo_vpx

using namespace mondo_vpx;

namespace {

int id_di(const Mondo *m, const HitBall *b)
{
	if (b == nullptr)
		return -1;
	const auto it = m->id_palla.find(b);
	return it == m->id_palla.end() ? -1 : it->second;
}

void manda(void *chi, int dispid, float valore)
{
	const Chi *c = (const Chi *)chi;
	Mondo *m = c->m;
	if (m->evento == nullptr)
		return;
	// events of moving parts (end of stroke, spin, drop) carry no ball, as in our GDScript engine
	const bool con_palla = dispid == DISPID_HitEvents_Hit || dispid == DISPID_HitEvents_Unhit || dispid == DISPID_SurfaceEvents_Slingshot || dispid == DISPID_FlipperEvents_Collide;
	m->evento(m->utente, c->parte, dispid, con_palla ? id_di(m, m->attiva) : -1, valore);
}

void palline_urto(void *chi, HitBall *a, HitBall *b, float v)
{
	Mondo *m = (Mondo *)chi;
	if (m->evento)
		m->evento(m->utente, -1, 100, id_di(m, a), v);
}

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

Parte *parte_di(Mondo *m, int p) { return (p >= 0 && p < (int)m->parti.size()) ? m->parti[p].get() : nullptr; }

void materiale(HitObject *h, const Materiale &mat)
{
	h->m_elasticity = mat.elasticita;
	h->m_elasticityFalloff = mat.calo;
	h->SetFriction(mat.attrito);
	h->m_scatter = mat.dispersione;
	h->m_threshold = mat.soglia;
	h->m_fe = mat.eventi;
	h->m_enabled = mat.attivo;
}

// adds a static collider: material, part (m_obj = the part stand-in, as VPX SetupHitObject), profile
int aggiungi(Mondo *m, HitObject *h, const int parte, const int tipo, const eObjType base, const Materiale &mat)
{
	h->m_ObjType = tipo_vpx(tipo, base);
	materiale(h, mat);
	h->SetPhysics(&m->motore);
	Parte *p = parte_di(m, parte);
	if (p != nullptr) {
		h->m_obj = p->eventi.get();
		p->urti.push_back(h);
	} else
		h->m_fe = false;     // no part = no events (cabinet walls)
	h->CalcHitBBox();
	m->statici.emplace_back(h);
	return (int)m->statici.size() - 1;
}

template <typename T> T *pezzo(Mondo *m, int parte) { Parte *p = parte_di(m, parte); return p ? dynamic_cast<T *>(p->eventi.get()) : nullptr; }

} // namespace

namespace mondo_vpx {

Mondo *crea(bool p109)
{
	Mondo *m = new Mondo();
	m->motore.m_profile = p109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	m->motore.m_tavolo.m_eventoPalline = palline_urto;
	m->motore.m_tavolo.m_chiPalline = m;
	m->piano.SetPhysics(&m->motore);
	m->vetro.SetPhysics(&m->motore);
	return m;
}

void distruggi(Mondo *m) { delete m; }

void imposta_evento(Mondo *m, Evento e, void *utente) { m->evento = e; m->utente = utente; }

void imposta_tavolo(Mondo *m, const float g[3], float difficolta, float dura, bool piano_implicito)
{
	m->motore.m_gravity = Vertex3Ds(g[0], g[1], g[2]);
	m->motore.m_tavolo.m_globalDifficulty = difficolta;
	c_hardScatter = dura;
	m->piano_implicito = piano_implicito;
}

void imposta_seme(uint64_t seme) { mwc64x_state = seme; }

void piano(Mondo *m, const float n[3], float d, const Materiale &mat)
{
	m->piano = HitPlane(nullptr, Vertex3Ds(n[0], n[1], n[2]), d);
	m->piano.SetPhysics(&m->motore); // copy assignment does not keep it (as VPX AddCabinetBoundingHitShapes)
	materiale(&m->piano, mat);
	m->piano.m_fe = false;
}

void vetro(Mondo *m, const float n[3], float d, const Materiale &mat)
{
	m->vetro = HitPlane(nullptr, Vertex3Ds(n[0], n[1], n[2]), d);
	m->vetro.SetPhysics(&m->motore);
	materiale(&m->vetro, mat);
	m->vetro.m_fe = false;
}

void limite_velocita(Mondo *m, float massimo, int ogni_ms) { if (ogni_ms > 0) m->limiti.push_back({massimo, ogni_ms}); }

int parte(Mondo *m, int genere)
{
	auto p = std::make_unique<Parte>();
	p->genere = genere;
	switch (genere) {
		case BUMPER: p->eventi = std::make_unique<Bumper>(); break;
		case SENSORE: p->eventi = std::make_unique<Trigger>(); break;
		case BERSAGLIO: p->eventi = std::make_unique<HitTarget>(); break;
		case PALETTA: {
			auto f = std::make_unique<Flipper>();
			f->m_ptable = &m->motore.m_tavolo;
			p->eventi = std::move(f);
			break;
		}
		case MURO: p->eventi = std::make_unique<Surface>(); break;
		case SPINNER: p->eventi = std::make_unique<Spinner>(); break;
		case CANCELLO: p->eventi = std::make_unique<Gate>(); break;
		case MOLLA: p->eventi = std::make_unique<Plunger>(); break;
		case BUCA: p->eventi = std::make_unique<Kicker>(); break;
		default: p->eventi = std::make_unique<IFireEvents>(); break;
	}
	p->chi = Chi{m, (int)m->parti.size()};
	p->eventi->m_evento = manda;
	p->eventi->m_chi = &p->chi;
	m->parti.push_back(std::move(p));
	return (int)m->parti.size() - 1;
}

void dati_bumper(Mondo *m, int p, float forza, float soglia, bool evento)
{
	if (Bumper *b = pezzo<Bumper>(m, p)) {
		b->m_d.m_force = forza;
		b->m_d.m_threshold = soglia;
		b->m_d.m_hitEvent = evento;
	}
}

void dati_fionda(Mondo *m, int p, float soglia)
{
	if (Surface *s = pezzo<Surface>(m, p))
		s->m_d.m_slingshot_threshold = soglia;
}

int linea(Mondo *m, int p, int tipo, const float v1[2], const float v2[2], float zl, float zh, bool end_tol, const Materiale &mat)
{
	LineSeg *h = new LineSeg(nullptr, Vertex2D(v1[0], v1[1]), Vertex2D(v2[0], v2[1]), zl, zh);
	h->m_ballRadiusEndTolerance = end_tol;
	return aggiungi(m, h, p, tipo, eLineSeg, mat);
}

int fionda(Mondo *m, int p, const float v1[2], const float v2[2], float zl, float zh, float forza, const Materiale &mat)
{
	Surface *s = pezzo<Surface>(m, p);
	if (s == nullptr)
		return -1;
	LineSegSlingshot *h = new LineSegSlingshot(s, Vertex2D(v1[0], v1[1]), Vertex2D(v2[0], v2[1]), zl, zh);
	h->m_force = forza;
	return aggiungi(m, h, p, 0, eLineSegSlingshot, mat);
}

int cerchio(Mondo *m, int p, int tipo, const float c[2], float r, float zl, float zh, const Materiale &mat)
{
	return aggiungi(m, new HitCircle(nullptr, Vertex2D(c[0], c[1]), r, zl, zh), p, tipo, eCircle, mat);
}

int bumper(Mondo *m, int p, const float c[2], float r, float zl, float zh, const Materiale &mat)
{
	Bumper *b = pezzo<Bumper>(m, p);
	if (b == nullptr)
		return -1;
	return aggiungi(m, new BumperHitCircle(b, Vertex2D(c[0], c[1]), r, zl, zh), p, 0, eCircle, mat);
}

int linea_z(Mondo *m, int p, int tipo, const float xy[2], float zl, float zh, const Materiale &mat)
{
	return aggiungi(m, new HitLineZ(nullptr, Vertex2D(xy[0], xy[1]), zl, zh), p, tipo, eJoint, mat);
}

int punto(Mondo *m, int p, int tipo, const float q[3], const Materiale &mat)
{
	return aggiungi(m, new HitPoint(nullptr, Vertex3Ds(q[0], q[1], q[2])), p, tipo, ePoint, mat);
}

int linea_3d(Mondo *m, int p, int tipo, const float a[3], const float b[3], const Materiale &mat)
{
	return aggiungi(m, new HitLine3D(nullptr, Vertex3Ds(a[0], a[1], a[2]), Vertex3Ds(b[0], b[1], b[2])), p, tipo, e3DLine, mat);
}

int triangolo(Mondo *m, int p, int tipo, const float a[3], const float b[3], const float c[3], const float atteso[3], const Materiale &mat, bool &girato)
{
	Vertex3Ds v[3] = {Vertex3Ds(a[0], a[1], a[2]), Vertex3Ds(b[0], b[1], b[2]), Vertex3Ds(c[0], c[1], c[2])};
	HitTriangle *h = new HitTriangle(nullptr, v, m->motore.m_profile);
	girato = false;
	if (h->m_normal.Dot(Vertex3Ds(atteso[0], atteso[1], atteso[2])) < 0.f) {
		delete h;
		std::swap(v[1], v[2]);
		h = new HitTriangle(nullptr, v, m->motore.m_profile);
		girato = true;
	}
	if (h->IsDegenerate()) {
		delete h;
		return -1;
	}
	return aggiungi(m, h, p, tipo, eTriangle, mat);
}

int poligono(Mondo *m, int p, int tipo, const float *xyz, int n, const float atteso[3], const Materiale &mat, bool &girato)
{
	// same orientation check as ponte_vpx.cpp::poligono (Hit3DPoly wants counter-clockwise vertices)
	float nx = 0.f, ny = 0.f, nz = 0.f;
	for (int i = 0; i < n; i++) {
		const float *a = xyz + 3 * i, *b = xyz + 3 * ((i + 1) % n);
		nx += (a[1] - b[1]) * (a[2] + b[2]);
		ny += (a[2] - b[2]) * (a[0] + b[0]);
		nz += (a[0] - b[0]) * (a[1] + b[1]);
	}
	girato = -(nx * atteso[0] + ny * atteso[1] + nz * atteso[2]) < 0.f;
	Vertex3Ds *v = new Vertex3Ds[n]; // owned by Hit3DPoly
	for (int i = 0; i < n; i++) {
		const int k = girato ? n - 1 - i : i;
		v[i] = Vertex3Ds(xyz[3 * k], xyz[3 * k + 1], xyz[3 * k + 2]);
	}
	return aggiungi(m, new Hit3DPoly(nullptr, v, n), p, tipo, e3DPoly, mat);
}

int sensore_linea(Mondo *m, int p, const float v1[2], const float v2[2], float zl, float zh, const Materiale &mat)
{
	Trigger *t = pezzo<Trigger>(m, p);
	if (t == nullptr)
		return -1;
	return aggiungi(m, new TriggerLineSeg(t, Vertex2D(v1[0], v1[1]), Vertex2D(v2[0], v2[1]), zl, zh), p, 8, eTrigger, mat);
}

int sensore_cerchio(Mondo *m, int p, const float c[2], float r, float zl, float zh, const Materiale &mat)
{
	Trigger *t = pezzo<Trigger>(m, p);
	if (t == nullptr)
		return -1;
	return aggiungi(m, new TriggerHitCircle(t, Vertex2D(c[0], c[1]), r, zl, zh), p, 8, eTrigger, mat);
}

int paletta(Mondo *m, int p, const Paletta &d, bool attiva)
{
	Flipper *f = pezzo<Flipper>(m, p);
	if (f == nullptr)
		return -1;
	f->m_d.m_mass = d.massa;
	f->m_d.m_strength = d.forza;
	f->m_d.m_return = d.ritorno;
	f->m_d.m_rampUp = d.salita;
	f->m_d.m_torqueDamping = d.smorzamento;
	f->m_d.m_torqueDampingAngle = d.angolo_smorzamento;
	f->m_d.m_elasticity = d.elasticita;
	f->m_d.m_elasticityFalloff = d.calo;
	f->m_d.m_friction = d.attrito;
	f->m_d.m_scatter = d.dispersione;
	// as VPX Flipper::PhysicSetup: radii at least 0.01, flipper length at least 0.01
	HitFlipper *h = new HitFlipper(Vertex2D(d.centro[0], d.centro[1]), std::max(d.raggio_base, 0.01f), std::max(d.raggio_punta, 0.01f),
		std::max(d.lunghezza, 0.01f), d.angolo_inizio, d.angolo_fine, d.zlow, d.zhigh, f, m->motore.m_profile);
	h->m_flipperMover.m_enabled = attiva;
	h->m_enabled = attiva;
	h->SetPhysics(&m->motore);
	h->m_obj = f;
	f->m_phitflipper = h;
	parte_di(m, p)->urti.push_back(h);
	m->palette.emplace_back(h);
	m->vflippers.push_back(h);
	m->mover.push_back(&h->m_flipperMover); // VPX RegisterHitObject
	return (int)m->palette.size() - 1;
}

void premi(Mondo *m, int i, bool su)
{
	if (i >= 0 && i < (int)m->palette.size())
		m->palette[i]->m_flipperMover.SetSolenoidState(su);
}

StatoPaletta leggi_paletta(const Mondo *m, int i)
{
	StatoPaletta s{};
	if (i < 0 || i >= (int)m->palette.size())
		return s;
	const FlipperMoverObject &f = m->palette[i]->m_flipperMover;
	s.angolo = f.m_angleCur;
	s.velocita = f.m_angleSpeed;
	s.momento = f.m_angularMomentum;
	s.premuta = f.m_solState;
	s.attiva = m->palette[i]->m_enabled;
	return s;
}

void scrivi_paletta(Mondo *m, int i, float angolo, float velocita, float momento)
{
	if (i < 0 || i >= (int)m->palette.size())
		return;
	FlipperMoverObject &f = m->palette[i]->m_flipperMover;
	f.m_angleCur = angolo;
	f.m_angleSpeed = velocita;
	f.m_angularMomentum = momento;
}

int spinner(Mondo *m, int p, const DatiSpinner &d, const Materiale &mat)
{
	Spinner *sp = pezzo<Spinner>(m, p);
	if (sp == nullptr)
		return -1;
	// as VPX Spinner::PhysicSetup: angle inversions corrected on the part
	sp->m_d.m_vCenter = Vertex2D(d.centro[0], d.centro[1]);
	sp->m_d.m_length = d.lunghezza;
	sp->m_d.m_height = d.altezza;
	sp->m_d.m_rotation = d.rotazione;
	sp->m_d.m_angleMin = std::min(d.angolo_min, d.angolo_max);
	sp->m_d.m_angleMax = std::max(d.angolo_min, d.angolo_max);
	sp->m_d.m_damping = d.smorzamento;
	sp->m_d.m_elasticity = d.elasticita;
	sp->m_d.m_visible = d.visibile;
	HitSpinner *h = new HitSpinner(sp, d.base, m->motore.m_profile);
	materiale(h, mat);
	h->m_fe = false;
	h->SetPhysics(&m->motore);
	parte_di(m, p)->urti.push_back(h);
	m->mover.push_back(h->GetMoverObject());
	m->mobili.push_back(Mobile{SPINNER, std::unique_ptr<HitObject>(h)});
	return (int)m->mobili.size() - 1;
}

int cancello(Mondo *m, int p, const DatiCancello &d, int muro, const Materiale &mat)
{
	Gate *g = pezzo<Gate>(m, p);
	if (g == nullptr)
		return -1;
	// as VPX Gate::PhysicSetup
	g->m_d.m_vCenter = Vertex2D(d.centro[0], d.centro[1]);
	g->m_d.m_length = d.lunghezza;
	g->m_d.m_height = d.altezza;
	g->m_d.m_rotation = d.rotazione;
	g->m_d.m_angleMin = std::min(d.angolo_min, d.angolo_max);
	g->m_d.m_angleMax = std::max(d.angolo_min, d.angolo_max);
	g->m_d.m_damping = d.smorzamento;
	g->m_d.m_gravityfactor = d.gravita;
	g->m_d.m_twoWay = d.due_vie;
	g->m_d.m_collidable = d.solido;
	g->m_d.m_type = (GateType)d.tipo;
	HitGate *h = new HitGate(g, d.base, m->motore.m_profile);
	materiale(h, mat);
	h->m_twoWay = d.due_vie;
	h->m_obj = g;
	h->m_fe = true;
	h->m_enabled = d.solido && mat.attivo;
	LineSeg *ls = (muro >= 0 && muro < (int)m->statici.size()) ? dynamic_cast<LineSeg *>(m->statici[muro].get()) : nullptr;
	if (ls != nullptr && m->motore.m_profile == PhysicProfile::V10_9)
		h->m_pblockseg = ls;
	h->SetPhysics(&m->motore);
	parte_di(m, p)->urti.push_back(h);
	m->mover.push_back(h->GetMoverObject());
	Mobile mo{CANCELLO, std::unique_ptr<HitObject>(h)};
	mo.muro = ls;
	mo.gate = g;
	m->mobili.push_back(std::move(mo));
	return (int)m->mobili.size() - 1;
}

int molla(Mondo *m, int p, const DatiMolla &d, const Materiale &mat)
{
	Plunger *pl = pezzo<Plunger>(m, p);
	if (pl == nullptr)
		return -1;
	pl->m_d.m_scatterVelocity = d.dispersione;
	pl->m_d.m_parkPosition = d.riposo;
	pl->m_d.m_speedFire = d.forza_lancio;
	pl->m_d.m_mechStrength = d.forza_meccanica;
	pl->m_d.m_momentumXfer = d.trasferimento;
	pl->m_d.m_autoPlunger = d.automatica;
	pl->m_d.m_mechPlunger = d.meccanica;
	pl->m_d.m_speedPull = d.tiro;
	// as VPX Plunger::PhysicSetup: HitPlunger(x - width, y + height, x + width, surface, y - stroke, y)
	HitPlunger *h = new HitPlunger(d.x, d.y, d.x2, d.z, d.cima, d.fondo, pl);
	materiale(h, mat);
	h->m_pplunger = pl;
	h->SetPhysics(&m->motore);
	parte_di(m, p)->urti.push_back(h);
	m->mover.push_back(h->GetMoverObject());
	m->mobili.push_back(Mobile{MOLLA, std::unique_ptr<HitObject>(h)});
	return (int)m->mobili.size() - 1;
}

// spinner: [angle, angle speed]; gate: [angle, angle speed, open, forced move, hit direction, angle min, angle max,
// enabled]; plunger: [position, speed, pull force, fire timer, fire speed, fire bounce, travel limit]
int stato_mobile(const Mondo *m, int i, float *o, int max)
{
	if (i < 0 || i >= (int)m->mobili.size() || max < 8)
		return 0;
	const Mobile &mo = m->mobili[i];
	switch (mo.genere) {
		case SPINNER: {
			const SpinnerMoverObject &s = static_cast<HitSpinner *>(mo.h.get())->m_spinnerMover;
			o[0] = s.m_angle; o[1] = s.m_anglespeed;
			return 2;
		}
		case CANCELLO: {
			const HitGate *h = static_cast<HitGate *>(mo.h.get());
			const GateMoverObject &g = h->m_gateMover;
			o[0] = g.m_angle; o[1] = g.m_anglespeed; o[2] = g.m_open; o[3] = g.m_forcedMove; o[4] = g.m_hitDirection;
			o[5] = g.m_angleMin; o[6] = g.m_angleMax; o[7] = h->m_enabled;
			return 8;
		}
		case MOLLA: {
			const PlungerMoverObject &q = static_cast<HitPlunger *>(mo.h.get())->m_plungerMover;
			o[0] = q.m_pos; o[1] = q.m_speed; o[2] = q.m_pullForce; o[3] = (float)q.m_fireTimer; o[4] = q.m_fireSpeed;
			o[5] = q.m_fireBounce; o[6] = q.m_travelLimit;
			return 7;
		}
	}
	return 0;
}

void scrivi_mobile(Mondo *m, int i, const float *v, int n)
{
	if (i < 0 || i >= (int)m->mobili.size())
		return;
	Mobile &mo = m->mobili[i];
	switch (mo.genere) {
		case SPINNER:
			if (n >= 2) {
				SpinnerMoverObject &s = static_cast<HitSpinner *>(mo.h.get())->m_spinnerMover;
				s.m_angle = v[0]; s.m_anglespeed = v[1];
			}
			break;
		case CANCELLO:
			if (n >= 2) {
				GateMoverObject &g = static_cast<HitGate *>(mo.h.get())->m_gateMover;
				g.m_angle = v[0]; g.m_anglespeed = v[1];
			}
			break;
		case MOLLA:
			if (n >= 7) {
				HitPlunger *h = static_cast<HitPlunger *>(mo.h.get());
				PlungerMoverObject &q = h->m_plungerMover;
				q.m_pos = v[0]; q.m_speed = v[1]; q.m_pullForce = v[2]; q.m_fireTimer = (int)v[3]; q.m_fireSpeed = v[4];
				q.m_fireBounce = v[5]; q.m_travelLimit = v[6];
				q.SetObjects(q.m_pos);
			}
			break;
	}
}

// Gate::put_Open of VPX (src/parts/gate.cpp, GPLv3+), rewritten for our part record
void apri_cancello(Mondo *m, int i, bool v)
{
	if (i < 0 || i >= (int)m->mobili.size() || m->mobili[i].genere != CANCELLO)
		return;
	Mobile &mo = m->mobili[i];
	HitGate *h = static_cast<HitGate *>(mo.h.get());
	GateMoverObject &g = h->m_gateMover;
	g.m_hitDirection = false;
	g.m_angleMax = mo.gate->m_d.m_angleMax;
	g.m_angleMin = mo.gate->m_d.m_angleMin;
	g.m_forcedMove = true;
	g.m_open = v;
	if (g.m_open) {
		h->m_enabled = false;
		if (mo.muro)
			mo.muro->m_enabled = false;
		if (g.m_angle < g.m_angleMax)
			g.m_anglespeed = 0.2f;
	} else {
		h->m_enabled = mo.gate->m_d.m_collidable;
		if (mo.muro)
			mo.muro->m_enabled = mo.gate->m_d.m_collidable;
		if (g.m_angle > g.m_angleMin)
			g.m_anglespeed = -0.2f;
	}
}

// Plunger::PullBack / Plunger::Fire of VPX (src/parts/plunger.cpp, GPLv3+): the original mover methods. The player
// option «pull back and retract» lives in a VPX file without free licence: off (our choice), as in our GDScript engine.
void tira_molla(Mondo *m, int i)
{
	if (i < 0 || i >= (int)m->mobili.size() || m->mobili[i].genere != MOLLA)
		return;
	HitPlunger *h = static_cast<HitPlunger *>(m->mobili[i].h.get());
	h->m_plungerMover.PullBack(h->m_pplunger->m_d.m_speedPull);
}

void lascia_molla(Mondo *m, int i)
{
	if (i < 0 || i >= (int)m->mobili.size() || m->mobili[i].genere != MOLLA)
		return;
	HitPlunger *h = static_cast<HitPlunger *>(m->mobili[i].h.get());
	if (h->m_pplunger->m_d.m_autoPlunger)
		h->m_plungerMover.Fire(1.0f);
	else
		h->m_plungerMover.Fire();
}

// as VPX Kicker::PhysicSetup (src/parts/kicker.cpp, GPLv3+): hit mesh of the bevel for non-legacy kickers
int buca(Mondo *m, int p, const DatiBuca &d, const Materiale &mat)
{
	Kicker *k = pezzo<Kicker>(m, p);
	if (k == nullptr)
		return -1;
	k->m_d.m_hitAccuracy = d.precisione;
	k->m_d.m_scatter = d.dispersione;
	k->m_d.m_fallThrough = d.cade;
	k->m_d.m_legacyMode = d.legacy;
	k->m_d.m_enabled = d.attiva;
	KickerHitCircle *h = new KickerHitCircle(k, Vertex2D(d.centro[0], d.centro[1]), d.raggio, d.zl, d.zh);
	if (!d.legacy) {
		const float rad = h->radius * 0.8f;
		k->m_hitMesh.resize(kickerHitNumVertices);
		for (unsigned int t = 0; t < kickerHitNumVertices; t++) {
			Vertex3Ds vpos(kickerHitMesh[t].x, kickerHitMesh[t].y, kickerHitMesh[t].z);
			vpos.x = vpos.x * rad + d.centro[0];
			vpos.y = vpos.y * rad + d.centro[1];
			vpos.z = vpos.z * rad + d.zl;
			k->m_hitMesh[t] = vpos;
		}
	}
	Materiale mt = mat;
	mt.attivo = d.attiva;
	const int id = aggiungi(m, h, p, 9, eKicker, mt);
	h->m_ObjType = eKicker;
	h->m_pkicker = k;
	m->buche.push_back(h);
	return (int)m->buche.size() - 1;
}

KickerHitCircle *buca_di(const Mondo *m, int i) { return (i >= 0 && i < (int)m->buche.size()) ? m->buche[i] : nullptr; }

// Kicker::CreateSizedBallWithMass + Player::CreateBall of VPX: ball at the kicker centre on its surface, speed 0.1
int buca_crea_palla(Mondo *m, int i, float raggio, float massa)
{
	KickerHitCircle *h = buca_di(m, i);
	if (h == nullptr)
		return -1;
	const float height = h->m_hitBBox.zlow;
	const float pos[3] = {h->center.x, h->center.y, height + raggio}, vel[3] = {0.1f, 0.f, 0.f};
	const int id = nuova_palla(m, pos, vel, raggio, massa);
	HitBall *pb = m->palline[id].get();
	pb->m_coll.m_hitflag = true; // HACK of VPX: avoid capture leaving kicker
	static constexpr Vertex3Ds hitnormal{FLT_MAX, FLT_MAX, FLT_MAX};
	h->DoCollide(pb, hitnormal, false, true);
	return id;
}

// Kicker::KickXYZ of VPX (src/parts/kicker.cpp, GPLv3+), without the ball control of the VPX debugger
void buca_calcia(Mondo *m, int i, float angle, float speed, float inclination, float x, float y, float z)
{
	KickerHitCircle *h = buca_di(m, i);
	if (h == nullptr || h->m_pHitBall == nullptr)
		return;
	float anglerad = ANGTORAD(angle);
	if (fabsf(inclination) > (float)(M_PI / 2.0))
		inclination *= (float)(M_PI / 180.0);
	float scatterAngle = (h->m_pkicker->m_d.m_scatter < 0.0f) ? c_hardScatter : ANGTORAD(h->m_pkicker->m_d.m_scatter);
	scatterAngle *= m->motore.m_tavolo.m_globalDifficulty;
	if (scatterAngle > 1.0e-5f) {
		float scatter = rand_mt_m11();
		scatter *= (1.0f - scatter * scatter) * 2.59808f * scatterAngle;
		anglerad += scatter;
	}
	const float speedz = sinf(inclination) * speed;
	if (speedz > 0.0f)
		speed *= cosf(inclination);
	HitBall *b = h->m_pHitBall;
	b->m_angularmomentum.SetZero();
	b->m_coll.m_hitdistance = 0.0f;
	b->m_coll.m_hittime = -1.0f;
	b->m_coll.m_hitnormal.SetZero();
	b->m_coll.m_hitvel.SetZero();
	b->m_coll.m_hitflag = false;
	b->m_coll.m_isContact = false;
	b->m_coll.m_hitmoment_bit = true;
	b->m_d.m_pos.x += x;
	b->m_d.m_pos.y += y;
	b->m_d.m_pos.z += z;
	b->m_d.m_vel.x = sinf(anglerad) * speed;
	b->m_d.m_vel.y = -cosf(anglerad) * speed;
	b->m_d.m_vel.z = speedz;
	b->m_d.m_lockedInKicker = false;
	h->m_pHitBall = nullptr;
}

// Kicker::DestroyBall of VPX: removes the captured ball, returns its id (-1: none)
int buca_distruggi_palla(Mondo *m, int i)
{
	KickerHitCircle *h = buca_di(m, i);
	if (h == nullptr || h->m_pHitBall == nullptr)
		return -1;
	HitBall *b = h->m_pHitBall;
	h->m_pHitBall = nullptr;
	const int id = id_di(m, b);
	for (KickerHitCircle *k : m->buche)
		if (k->m_lastCapturedBall == b)
			k->m_lastCapturedBall = nullptr;
	togli_palla(m, id);
	return id;
}

void buca_stato(const Mondo *m, int i, int &presa, int &ultima)
{
	const KickerHitCircle *h = buca_di(m, i);
	presa = h ? id_di(m, h->m_pHitBall) : -1;
	ultima = h ? id_di(m, h->m_lastCapturedBall) : -1;
}

constexpr float DROP_TARGET_LIMIT = 52.f; // VPX hittarget.cpp
bool e_drop(const Bersaglio &b) { return b.d.tipo == 1 || b.d.tipo == 2 || b.d.tipo == 7; } // DropTargetBeveled, Simple, FlatSimple

int bersaglio(Mondo *m, int p, const DatiBersaglio &d)
{
	HitTarget *ht = pezzo<HitTarget>(m, p);
	if (ht == nullptr)
		return -1;
	Bersaglio b{ht, d};
	ht->m_d.m_isDropped = d.giu;
	if (d.giu && e_drop(b))
		b.offset = -DROP_TARGET_LIMIT;
	m->bersagli.push_back(b);
	return (int)m->bersagli.size() - 1;
}

void bersaglio_giu(Mondo *m, int i, bool v)
{
	if (i < 0 || i >= (int)m->bersagli.size())
		return;
	Bersaglio &b = m->bersagli[i];
	if (b.ht->m_d.m_isDropped == v)
		return;
	b.ht->m_d.m_isDropped = v;
	b.anima = true;
	if (v) {
		b.offset = 0.f;
		b.giu_mov = true;
	} else {
		b.offset = -DROP_TARGET_LIMIT;
		b.giu_mov = false;
		b.tempo = (int)m->motore.m_time_msec;
	}
}

int stato_bersaglio(const Mondo *m, int i, float *o, int max)
{
	if (i < 0 || i >= (int)m->bersagli.size() || max < 6)
		return 0;
	const Bersaglio &b = m->bersagli[i];
	o[0] = b.ht->m_d.m_isDropped; o[1] = b.offset; o[2] = b.anima; o[3] = b.giu_mov; o[4] = (float)b.tempo; o[5] = b.ht->m_hitEvent;
	return 6;
}

void scrivi_bersaglio(Mondo *m, int i, const float *v, int n)
{
	if (i < 0 || i >= (int)m->bersagli.size() || n < 6)
		return;
	Bersaglio &b = m->bersagli[i];
	b.ht->m_d.m_isDropped = v[0] > 0.5f; b.offset = v[1]; b.anima = v[2] > 0.5f; b.giu_mov = v[3] > 0.5f;
	b.tempo = (int)v[4]; b.ht->m_hitEvent = v[5] > 0.5f;
}

void prepara(Mondo *m)
{
	std::vector<HitObject *> v;
	v.reserve(m->statici.size());
	for (auto &h : m->statici)
		v.push_back(h.get());
	m->albero_statico.Reset(v);
	m->albero_statico.Finalize();
	std::vector<HitObject *> d;
	for (auto &f : m->palette)
		d.push_back(f.get());
	for (auto &mo : m->mobili)
		d.push_back(mo.h.get());
	m->albero_dinamico.Reset(d);
}

int nuova_palla(Mondo *m, const float pos[3], const float vel[3], float raggio, float massa)
{
	auto b = std::make_unique<HitBall>();
	b->m_d.m_pos = Vertex3Ds(pos[0], pos[1], pos[2]);
	b->m_d.m_vel = Vertex3Ds(vel[0], vel[1], vel[2]);
	b->m_d.m_radius = raggio;
	b->m_d.m_mass = massa;
	b->m_ObjType = eBall;
	// VPX PhysicsEngine::AddCollider
	b->SetPhysics(&m->motore);
	b->m_mover.SetPhysics(&m->motore);
	b->CalcHitBBox();
	HitBall *pb = b.get();
	m->mover.push_back(&pb->m_mover);
	m->motore.m_vballs.push_back(pb);
	m->albero_dinamico.Insert(pb);
	const int id = m->prossima_palla++;
	m->id_palla[pb] = id;
	m->palline[id] = std::move(b);
	return id;
}

void togli_palla(Mondo *m, int id)
{
	const auto it = m->palline.find(id);
	if (it == m->palline.end())
		return;
	HitBall *pb = it->second.get();
	// VPX PhysicsEngine::RemoveCollider
	m->mover.erase(std::remove(m->mover.begin(), m->mover.end(), (MoverObject *)&pb->m_mover), m->mover.end());
	auto &vb = m->motore.m_vballs;
	vb.erase(std::remove(vb.begin(), vb.end(), pb), vb.end());
	m->albero_dinamico.Remove(pb);
	if (m->attiva == pb)
		m->attiva = nullptr;
	for (KickerHitCircle *k : m->buche) { // a kicker never keeps a ball that is gone
		if (k->m_pHitBall == pb)
			k->m_pHitBall = nullptr;
		if (k->m_lastCapturedBall == pb)
			k->m_lastCapturedBall = nullptr;
	}
	m->id_palla.erase(pb);
	m->palline.erase(it);
}

bool leggi_palla(const Mondo *m, int id, StatoPalla &s)
{
	const auto it = m->palline.find(id);
	if (it == m->palline.end())
		return false;
	const HitBall *b = it->second.get();
	for (int k = 0; k < 3; k++) {
		s.pos[k] = (&b->m_d.m_pos.x)[k];
		s.vel[k] = (&b->m_d.m_vel.x)[k];
		s.angmom[k] = (&b->m_angularmomentum.x)[k];
	}
	s.raggio = b->m_d.m_radius;
	s.massa = b->m_d.m_mass;
	s.presa = b->m_d.m_lockedInKicker;
	return true;
}

void scrivi_palla(Mondo *m, int id, const float pos[3], const float vel[3], const float angmom[3], bool presa)
{
	const auto it = m->palline.find(id);
	if (it == m->palline.end())
		return;
	HitBall *b = it->second.get();
	b->m_d.m_pos = Vertex3Ds(pos[0], pos[1], pos[2]);
	b->m_d.m_vel = Vertex3Ds(vel[0], vel[1], vel[2]);
	b->m_angularmomentum = Vertex3Ds(angmom[0], angmom[1], angmom[2]);
	b->m_d.m_lockedInKicker = presa;
}

void solido(Mondo *m, int p, bool v)
{
	if (Parte *q = parte_di(m, p))
		for (HitObject *h : q->urti)
			h->m_enabled = v;
}

uint32_t tempo_ms(const Mondo *m) { return m->motore.m_time_msec; }
uint64_t giri(const Mondo *m) { return m->giri; }
int quanti(const Mondo *m) { return (int)m->statici.size(); }

} // namespace mondo_vpx

namespace {

// speed limiter of the table script: our code, same effect as our GDScript engine (FisicaVPX._limita)
void limita(Mondo *m, float mx)
{
	for (HitBall *b : m->motore.m_vballs) {
		Vertex3Ds &v = b->m_d.m_vel;
		if (std::lround(v.x) != 0 && v.y != 0.f) {
			const float fx = fabsf(mx / v.x), fy = fabsf(mx / v.y);
			if (fx < 1.f) { v.x *= fx; v.y *= fx; }
			if (fy < 1.f) { v.x *= fy; v.y *= fy; }
		}
	}
}

// PhysicsEngine::PhysicsSimulateCycle of VPX (GPLv3+), without the debug counters, C_DYNAMIC (off in VPX) and Embree
void simula_ciclo(Mondo *m, float dtime)
{
	PhysicsEngine &pe = m->motore;
	std::vector<HitBall *> &vballs = pe.m_vballs;
	int StaticCnts = STATICCNTS;
	m->albero_dinamico.Update();
	while (dtime > 0.f) {
		m->giri++;
		float hittime = dtime;
		for (HitFlipper *f : m->vflippers) {
			const float fliphit = f->GetHitTime();
			if ((fliphit > 0.f) && (fliphit <= hittime))
				hittime = fliphit;
		}
		pe.m_recordContacts = true;
		pe.m_contacts.clear();
		for (size_t i = 0; i < vballs.size(); i++) {
			HitBall *const pball = vballs[i];
			if (!pball->m_d.m_lockedInKicker) {
				pball->m_coll.m_hittime = hittime;
				pball->m_coll.m_obj = nullptr;
				if (m->piano_implicito)
					DoHitTest(pball, &m->piano, pball->m_coll);
				DoHitTest(pball, &m->vetro, pball->m_coll);
				if (rand_mt_01() < 0.5f) {
					m->albero_dinamico.HitTestBall(pball, pball->m_coll);
					m->albero_statico.HitTestBall(pball, pball->m_coll);
				} else {
					m->albero_statico.HitTestBall(pball, pball->m_coll);
					m->albero_dinamico.HitTestBall(pball, pball->m_coll);
				}
				const float htz = pball->m_coll.m_hittime;
				if (htz < 0.f)
					pball->m_coll.m_obj = nullptr;
				if (pball->m_coll.m_obj && htz <= hittime) {
					hittime = htz;
					if (hittime < STATICTIME) {
						if (--StaticCnts < 0) {
							StaticCnts = 0;
							hittime = STATICTIME;
						}
					}
				}
			}
		}
		pe.m_recordContacts = false;
		if (hittime > STATICTIME)
			StaticCnts = STATICCNTS;
		for (size_t i = 0; i < m->mover.size(); i++)
			m->mover[i]->UpdateDisplacements(hittime);
		for (size_t i = 0; i < vballs.size(); i++) {
			HitBall *const pball = vballs[i];
			if (pball->m_coll.m_obj && pball->m_coll.m_hittime <= hittime) {
				HitObject *const pho = pball->m_coll.m_obj;
				m->attiva = pball;
				pho->Collide(pball->m_coll);
				pball->m_coll.m_obj = nullptr;
				if (i >= vballs.size() || vballs[i] != pball) { // the script removed the ball
					--i;
					continue;
				}
			}
		}
		if (pe.GetPhysicProfile() == PhysicProfile::V10_9) {
			for (HitBall *const pball : vballs)
				pball->m_contactDeltaV.SetZero();
			const bool forward = rand_mt_01() < 0.5f;
			for (int pass = 0; pass < 2; ++pass)
				for (size_t i = 0; i < pe.m_contacts.size(); ++i) {
					CollisionEvent &contact = pe.m_contacts[forward ? i : pe.m_contacts.size() - 1 - i];
					if ((contact.m_obj->GetType() == eBall) == (pass == 0))
						contact.m_obj->Contact(contact, hittime);
				}
		} else {
			if (rand_mt_01() < 0.5f)
				for (size_t i = 0; i < pe.m_contacts.size(); ++i)
					pe.m_contacts[i].m_obj->Contact(pe.m_contacts[i], hittime);
			else
				for (int i = (int)pe.m_contacts.size() - 1; i != -1; --i)
					pe.m_contacts[i].m_obj->Contact(pe.m_contacts[i], hittime);
		}
		pe.m_contacts.clear();
		// C_BALL_SPIN_HACK
		for (HitBall *const hitBall : vballs) {
			if (hitBall->m_coll.m_hitdistance >= (float)PHYS_TOUCH)
				continue;
			const Vertex3Ds oldPos0 = hitBall->GetOldPosition(pe.m_time_msec - 90);
			if (oldPos0.x == FLT_MAX)
				continue;
			const Vertex3Ds oldPos1 = hitBall->GetOldPosition(pe.m_time_msec - 80);
			if (oldPos1.x == FLT_MAX)
				continue;
			const Vertex3Ds diff_pos = oldPos0 - hitBall->m_d.m_pos;
			const float mag = diff_pos.x * diff_pos.x + diff_pos.y * diff_pos.y;
			const Vertex3Ds diff_pos2 = oldPos1 - hitBall->m_d.m_pos;
			const float mag2 = diff_pos2.x * diff_pos2.x + diff_pos2.y * diff_pos2.y;
			const float threshold = (hitBall->m_angularmomentum.x * hitBall->m_angularmomentum.x + hitBall->m_angularmomentum.y * hitBall->m_angularmomentum.y) / std::max(mag, mag2);
			if (!infNaN(threshold) && threshold > 666.f) {
				const float damp = clamp(1.0f - (threshold - 666.f) / 10000.f, 0.23f, 1.f);
				hitBall->m_angularmomentum *= damp;
			}
		}
		dtime -= hittime;
		pe.m_swapBallCollision = !pe.m_swapBallCollision;
	}
}

} // namespace

namespace {

// HitTarget::UpdateAnimation of VPX (src/parts/hittarget.cpp, GPLv3+), every physics millisecond (VPX: every frame)
void anima_bersaglio(Mondo *m, Bersaglio &b)
{
	if (!b.d.visibile)
		return;
	HitTarget *ht = b.ht;
	if (ht->m_hitEvent) {
		if (!ht->m_d.m_isDropped)
			b.giu_mov = true;
		b.anima = true;
		ht->m_hitEvent = false;
	}
	if (!b.anima)
		return;
	const int adesso = (int)m->motore.m_time_msec;
	if (e_drop(b)) {
		float step = b.d.velocita;
		if (b.giu_mov)
			step = -step;
		else if (adesso - b.tempo < b.d.attesa)
			step = 0.f;
		b.offset += step;
		if (b.giu_mov) {
			if (b.offset <= -DROP_TARGET_LIMIT) {
				b.offset = -DROP_TARGET_LIMIT;
				b.giu_mov = false;
				ht->m_d.m_isDropped = true;
				b.anima = false;
				b.tempo = 0;
				if (b.d.eventi)
					ht->FireGroupEvent(DISPID_TargetEvents_Dropped);
			}
		} else if (b.offset >= 0.f) {
			b.offset = 0.f;
			b.anima = false;
			ht->m_d.m_isDropped = false;
			if (b.d.eventi)
				ht->FireGroupEvent(DISPID_TargetEvents_Raised);
		}
	} else {
		float step = b.d.velocita;
		if (!b.giu_mov)
			step = -step;
		b.offset += step;
		if (b.giu_mov) {
			if (b.offset >= 13.f) {
				b.offset = 13.f;
				b.giu_mov = false;
			}
		} else if (b.offset <= 0.f) {
			b.offset = 0.f;
			b.anima = false;
		}
	}
}

} // namespace

namespace mondo_vpx {

void avanza_ms(Mondo *m, int n)
{
	PhysicsEngine &pe = m->motore;
	for (int k = 0; k < n; k++) {
		// timers of the table (here: only the speed limiter of the script) fire first, as VPX FireTimers
		for (const Limite &l : m->limiti)
			if ((pe.m_time_msec + 1) % (uint32_t)l.ogni_ms == 0)
				limita(m, l.massimo);
		for (size_t i = 0; i < m->mover.size(); i++)
			m->mover[i]->UpdateVelocities();
		simula_ciclo(m, (float)PHYS_FACTOR);
		for (HitBall *const ball : pe.m_vballs)
			ball->OnPhysicStepProcessed(pe.m_time_msec);
		pe.m_time_msec++;
		for (Bersaglio &b : m->bersagli)
			anima_bersaglio(m, b);
	}
}

} // namespace mondo_vpx
