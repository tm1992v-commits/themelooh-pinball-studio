// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - the world of the native VPX engine (see mondo_vpx.h). Our own code, GPL-3.0-or-later.
// Every collider, the ball and the flipper are the ORIGINAL VPX classes (collide.cpp, collideex.cpp, hitball.cpp,
// hitflipper.cpp, kdtree.cpp: GPLv3+, compiled unchanged). The cycle is the ORIGINAL VUPIICS physics engine
// (physics/PhysicsEngine.cpp, quadtree.cpp, AsyncDynamicQuadTree.cpp: GPLv3+, compiled unchanged, copied from
// VUPIICS): the parts' colliders are collected by PhysicsEngine::CollectColliders through their IHitable, the
// engine builds the quadtree and the kd-tree and advances the time in PhysicsEngine::UpdatePhysics, which runs
// PhysicsSimulateCycle. Our container only connects the table (colliders, flippers, plunger, spinner, gate, kicker)
// and steps the physics one millisecond at a time (fixed steps, mode CaptureAttract of the VPX player).
#include "core/stdafx.h"
#include "core/VPApp.h"
#include "utils/denormals.h"
#include "physics/collideex.h"
#include "physics/hitflipper.h"
#include "physics/hitable.h"
#include "physics/kdtree.h"
#include "parts/bumper.h"
#include "parts/flipper.h"
#include "parts/gate.h"
#include "parts/kicker.h"
#include "meshes/kickerHitMesh.h"
#include "parts/plunger.h"
#include "parts/primitive.h"
#include "parts/spinner.h"
#include "physics/hitplunger.h"
#include "parts/hittarget.h"
#include "parts/ramp.h"
#include "parts/rubber.h"
#include "parts/surface.h"
#include "parts/trigger.h"
#include "mondo_vpx.h"

#include <cstring>
#include <memory>
#include <unordered_map>

extern uint64_t mwc64x_state; // VPX random generator state (defined in ponte_vpx.cpp)

namespace {

// The minimal player of the ORIGINAL VUPIICS cycle (collegamenti/core/player.h) and the VPX application object:
// one per library, as in VPX (g_pplayer is what the GPL physics cycle reads). They are filled by mondo_vpx.
Player giocatore;
VPApp applicazione;

// part's collision interface: PhysicsEngine collects the colliders of the part from here (IHitable). Our colliders
// are created by the bridge and owned by its containers, so PhysicRelease only forgets them (no delete).
class HitableParte final : public IHitable
{
public:
   std::vector<HitObject *> lista;
   void PhysicSetup(PhysicsEngine *physics, const bool isUI) override
   {
      if (isUI)
         return;
      m_hitObjects[0].clear();
      for (HitObject *h : lista)
         AddHitObject(physics, h, false);
   }
   void PhysicRelease(PhysicsEngine *, const bool isUI) override
   {
      if (!isUI)
         m_hitObjects[0].clear();
   }
   bool IsConstCollidable() const override { return false; } // the script can switch the part solid/not solid
};

// part with no own scriptable object (VPX: a part of the table; ours: walls with no name and unnamed shapes)
class ParteGenerica final : public IEditable, public IFireEvents
{
};

} // namespace

Player *g_pplayer = &giocatore;
VPApp *g_app = &applicazione;

namespace mondo_vpx {

struct Chi { Mondo *m; int parte; };

struct Parte {
   int genere = GENERICO;
   std::unique_ptr<IEditable> ed;      // the VPX part stand-in (Bumper, Surface, ...); also an IFireEvents
   IFireEvents *eventi = nullptr;      // same object as IFireEvents (HitObject::m_obj)
   std::unique_ptr<HitableParte> hitable; // its colliders, collected by PhysicsEngine::CollectColliders
   Chi chi;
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

// a ball: HitBall (the VPX physics object) and Ball (its object model, Player::m_pactiveball, with the bridge id)
struct Palla {
	std::unique_ptr<Ball> modello;
	std::unique_ptr<HitBall> urto;
};

struct Mondo {
	PinTable tavolo;                    // the table as the VPX engine sees it (parts, bounds, materials)
	PhysicsEngine *motore = nullptr;    // the ORIGINAL VUPIICS engine, created by prepara()
	PhysicProfile profilo = PhysicProfile::V10_9;
	float gravita_forza = 1.81751f;     // gravity strength (VPU/VPT^2) for PhysicsEngine::SetGravity
	float gravita_pendenza = 0.f;       // playfield slope in degrees for PhysicsEngine::SetGravity
	bool piano_implicito = true;
	bool bordi_veri = false;            // bordi_tavolo() given: table bounds = the VPX table edges, not the colliders box
	std::vector<std::unique_ptr<HitObject>> statici;    // static colliders (linea, cerchio, triangolo, buca...)
	std::vector<std::unique_ptr<HitFlipper>> palette;
	std::vector<std::unique_ptr<Parte>> parti;
	std::vector<Mobile> mobili;         // spinners, gates, plungers
	std::vector<KickerHitCircle *> buche;
	std::vector<Bersaglio> bersagli;
	std::unique_ptr<Parte> fuori;       // the colliders with no part (cabinet borders, unnamed walls)
	std::unordered_map<int, std::unique_ptr<Palla>> palline;
	// S2c2b1: palline tolte DENTRO un passo fisico (DestroyBall dallo script in un evento): staccate subito dal motore
	// (RemoveCollider, come VPX Player::DestroyBall -> PhysicRelease) ma la memoria si libera a fine avanza_ms, come
	// m_vballDelete di VUPIICS (player.cpp 1767 e 2866-2873): il motore puo' ancora usare il puntatore nel passo in corso.
	std::vector<std::unique_ptr<Palla>> palline_morte;
	int in_avanza = 0;
	std::unordered_map<const HitBall *, int> id_palla;
	int prossima_palla = 1;
	std::vector<Limite> limiti;
	Evento evento = nullptr;
	void *utente = nullptr;
	uint32_t passi = 0;                 // physics steps of 1 ms executed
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
	// VPX publishes the ball doing the collision in g_pplayer->m_pactiveball (PhysicsSimulateCycle)
	const Ball *attiva = g_pplayer->m_pactiveball;
	m->evento(m->utente, c->parte, dispid, con_palla && attiva ? attiva->m_id : -1, valore);
}

void palline_urto(void *chi, HitBall *a, HitBall *b, float v)
{
	Mondo *m = (Mondo *)chi;
	if (m->evento)
		m->evento(m->utente, id_di(m, b), 100, id_di(m, a), v);      // 100: al posto della parte va la seconda pallina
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

// adds a static collider: material, part (m_editable / m_obj as VPX SetupHitObject), profile of the engine
int aggiungi(Mondo *m, HitObject *h, const int parte, const int tipo, const eObjType base, const Materiale &mat)
{
	h->m_ObjType = tipo_vpx(tipo, base);
	materiale(h, mat);
	Parte *p = parte_di(m, parte);
	if (p != nullptr) {
		h->m_editable = p->ed.get();
		h->m_obj = p->eventi;
	} else {
		p = m->fuori.get();      // no part: cabinet walls and unnamed shapes (no events, as VPX cabinet bounds)
		h->m_editable = p->ed.get();
		h->m_obj = nullptr;
		h->m_fe = false;
	}
	p->hitable->lista.push_back(h);
	h->CalcHitBBox();
	m->statici.emplace_back(h);
	return (int)m->statici.size() - 1;
}

template <typename T> T *pezzo(Mondo *m, int parte) { Parte *p = parte_di(m, parte); return p ? dynamic_cast<T *>(p->eventi) : nullptr; }

// timer of the physics step: VPX Player::FireTimers(0) at the start of every physics millisecond (ACCURATETIMERS).
// Ready hook of the table script timers (next task); today it runs the speed limiter of the table script only.
void timer_del_passo(void *utente, int parm)
{
	Mondo *m = (Mondo *)utente;
	if (parm != 0 || m->motore == nullptr)
		return;
	for (const Limite &l : m->limiti)
		if (m->motore->GetTimeMsec() % (uint32_t)l.ogni_ms == 0) { // S2c2b1e: come HitTimer di VUPIICS (hittimer.cpp 19-49: m_nextfire = m_time_msec + intervallo al SetInterval, Update scatta con m_nextfire <= m_time_msec): timer acceso al tempo 0 con intervallo N scatta quando m_time_msec e' multiplo di N (prima il +1 compensava l'orologio del banco 1 ms indietro a MeasureStep)
			for (HitBall *b : m->motore->GetBalls()) {
				Vertex3Ds &v = b->m_d.m_vel;
				if (std::lround(v.x) != 0 && v.y != 0.f) {
					const float fx = fabsf(l.massimo / v.x), fy = fabsf(l.massimo / v.y);
					if (fx < 1.f) { v.x *= fx; v.y *= fx; }
					if (fy < 1.f) { v.x *= fy; v.y *= fy; }
				}
			}
		}
}

// the world whose physics is running: its player hook for FireTimers
void attiva(Mondo *m)
{
	g_pplayer->m_utente_timer = m;
	g_pplayer->m_su_timer = &timer_del_passo;
}

int tempo_simulato(const Mondo *m)
{
	if (m->motore == nullptr)
		return 0;
	// m_time_msec of the engine is the time at the start of the last step: the time reached is one step later
	return (int)(m->passi > 0 ? m->motore->GetTimeMsec() + 1 : 0);
}

} // namespace

namespace mondo_vpx {

Mondo *crea(bool p109)
{
	Mondo *m = new Mondo();
	m->profilo = p109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	m->tavolo.m_physicProfile = m->profilo;
	m->tavolo.m_eventoPalline = palline_urto;
	m->tavolo.m_chiPalline = m;
	// the part of the colliders with no part (cabinet borders and unnamed walls): first, as they are created first
	m->fuori = std::make_unique<Parte>();
	auto generica = std::make_unique<ParteGenerica>();
	m->fuori->eventi = generica.get();
	m->fuori->ed = std::move(generica);
	m->fuori->hitable = std::make_unique<HitableParte>();
	m->fuori->ed->m_hitable = m->fuori->hitable.get();
	m->fuori->chi = Chi{m, -1};
	m->fuori->eventi->m_evento = manda;
	m->fuori->eventi->m_chi = &m->fuori->chi;
	m->tavolo.m_parts.push_back(m->fuori->ed.get());
	attiva(m);
	return m;
}

void distruggi(Mondo *m)
{
	if (m == nullptr)
		return;
	// the engine first (its destructor releases the cabinet hit objects), then our colliders
	delete m->motore;
	m->motore = nullptr;
	delete m;
}

void imposta_evento(Mondo *m, Evento e, void *utente) { m->evento = e; m->utente = utente; }

void scossa(float angolo, float forza) { g_pplayer->m_pininput.m_nudgeHandler->ApplyKeyboardImpulse(angolo, forza); }

void imposta_tavolo(Mondo *m, const float g[3], float pendenza_gradi, float gravita_forza, bool ha_pendenza_forza,
	float difficolta, float dura, bool piano_implicito, float nudge_time, int physics_max_loops, bool override_physics_flipper)
{
	// gravity: VUPIICS sets it with PhysicsEngine::SetGravity(slopeDeg, strength) (core/player.cpp:654-657: the slope
	// is lerp(minSlope, maxSlope, difficulty) and the strength the table gravity or the override one). Those two
	// numbers are in the bake (editor2d.json -> fisica: «pendenza_gradi», «gravita_forza»): when they are there they
	// are used AS THEY ARE, so the engine computes the very same gravity vector as VUPIICS, bit for bit.
	// Only for OLD bakes, written before F3 (16/12/2026), which carry neither field: the strength and the slope are
	// rebuilt from the gravity vector with sqrtf/atan2f. That is NOT VUPIICS's computation and gives a gravity 1 ulp
	// different from VUPIICS (measured on the reference bakes: (0, 0.18630826, -1.7726047) instead of VUPIICS's
	// (0, 0.18630825, -1.7726046)), so it stays only for those old data, where nothing better exists.
	if (ha_pendenza_forza) {
		m->gravita_pendenza = pendenza_gradi;
		m->gravita_forza = gravita_forza;
	} else {
		const float gy = g[1], gz = g[2];
		m->gravita_forza = sqrtf(gy * gy + gz * gz);
		m->gravita_pendenza = RADTOANG(atan2f(gy, -gz));
	}
	m->tavolo.m_playfieldSlope = m->gravita_pendenza;
	m->tavolo.m_globalDifficulty = difficolta;
	m->tavolo.m_nudgeTime = nudge_time;
	g_pplayer->m_pininput.m_nudgeHandler->Azzera(); // new table: no nudge left from the previous one
	m->tavolo.m_overridePhysicsFlipper = override_physics_flipper;
	m->tavolo.m_PhysicsMaxLoops = physics_max_loops < 0 ? 0xFFFFFFFFu : (uint32_t)physics_max_loops;
	c_hardScatter = dura;
	m->piano_implicito = piano_implicito;
}

bool gravita_mondo(const Mondo *m, float g[3])
{
	if (m->motore == nullptr)
		return false;
	const Vertex3Ds &v = m->motore->GetGravity(); // PhysicsEngine::GetGravity: the vector SetGravity computed
	g[0] = v.x;
	g[1] = v.y;
	g[2] = v.z;
	return true;
}

void imposta_seme(uint64_t seme) { mwc64x_state = seme; }
uint64_t stato_seme() { return mwc64x_state; }

// playfield: VPX simulates it as the infinite plane z = 0 with the table material (the GDScript engine passes the
// same plane); only the material is taken from the bridge.
void piano(Mondo *m, const float n[3], float d, const Materiale &mat)
{
	(void)n;
	(void)d;
	m->tavolo.m_overridePhysics = 0;
	m->tavolo.m_friction = mat.attrito;
	m->tavolo.m_elasticity = mat.elasticita;
	m->tavolo.m_elasticityFalloff = mat.calo;
	m->tavolo.m_scatter = RADTOANG(mat.dispersione); // VPX stores the table scatter in degrees
}

void vetro(Mondo *m, const float n[3], float d, const Materiale &mat)
{
	// VPX builds the top glass plane from the table bounds and the glass heights at both ends
	// (PhysicsEngine::AddCabinetBoundingHitShapes). Our tables give the finished plane (normal n, distance d): the
	// two glass heights are set so that the engine computes exactly that plane. m_bottom - m_top is 1 (far away,
	// the four cabinet segments of the engine stay out of the playfield: our tables bring their own walls), so the
	// glass normal is (0, -n.y/n.z, -1)/len = n and the plane is n.p = d.
	// E12 (20/12/2026, VETRO): the plane is anchored at y = m_top (VPX: z = glassTop + (glassBottom-glassTop)*(y-m_top)/
	// (m_bottom-m_top)); with m_top far away the two heights must shift by -(n.y/n.z)*m_top, otherwise a sloped glass
	// (glassTop != glassBottom) lands far from the playfield (the old flat 210/210 never showed it because n.y = 0).
	const float nz = n[2] != 0.f ? n[2] : -1.f;
	const float dy = m->tavolo.m_bottom - m->tavolo.m_top;
	const float alto = (d - n[1] * m->tavolo.m_top) / nz;
	m->tavolo.m_glassTopHeight = alto;
	m->tavolo.m_glassBottomHeight = alto - n[1] / nz * dy;
	(void)mat; // VPX glass material: elasticity 0.2 and default friction/scatter (what the bridge passes)
}

void bordi_tavolo(Mondo *m, float sinistra, float alto, float destra, float basso, float vetro_alto, float vetro_basso)
{
	m->tavolo.m_left = sinistra;
	m->tavolo.m_top = alto;
	m->tavolo.m_right = destra;
	m->tavolo.m_bottom = basso;
	m->tavolo.m_glassTopHeight = vetro_alto;
	m->tavolo.m_glassBottomHeight = vetro_basso;
	m->bordi_veri = true;
}

void limite_velocita(Mondo *m, float massimo, int ogni_ms) { if (ogni_ms > 0) m->limiti.push_back({massimo, ogni_ms}); }

int parte(Mondo *m, int genere)
{
	auto p = std::make_unique<Parte>();
	p->genere = genere;
	switch (genere) {
		case BUMPER: { auto e = std::make_unique<Bumper>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case SENSORE: { auto e = std::make_unique<Trigger>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case BERSAGLIO: { auto e = std::make_unique<HitTarget>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case PALETTA: {
			auto f = std::make_unique<Flipper>();
			f->m_ptable = &m->tavolo;
			p->eventi = f.get();
			p->ed = std::move(f);
			break;
		}
		case MURO: { auto e = std::make_unique<Surface>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case SPINNER: { auto e = std::make_unique<Spinner>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case CANCELLO: { auto e = std::make_unique<Gate>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case MOLLA: { auto e = std::make_unique<Plunger>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		case BUCA: { auto e = std::make_unique<Kicker>(); p->eventi = e.get(); p->ed = std::move(e); break; }
		default: { auto e = std::make_unique<ParteGenerica>(); p->eventi = e.get(); p->ed = std::move(e); break; }
	}
	p->hitable = std::make_unique<HitableParte>();
	p->ed->m_hitable = p->hitable.get();
	p->chi = Chi{m, (int)m->parti.size()};
	p->eventi->m_evento = manda;
	p->eventi->m_chi = &p->chi;
	m->tavolo.m_parts.push_back(p->ed.get());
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

// G2c (18/12/2026): animation fields of the bumper part (VUPIICS BumperData / Bumper::put_EnableSkirtAnimation).
void dati_bumper_anim(Mondo *m, int p, float x, float y, float height_scale, float ring_speed, float ring_drop_offset, bool enable_skirt_animation)
{
	if (Bumper *b = pezzo<Bumper>(m, p)) {
		b->m_d.m_vCenter = Vertex2D(x, y);
		b->m_d.m_heightScale = height_scale;
		b->m_d.m_ringSpeed = ring_speed;
		b->m_d.m_ringDropOffset = ring_drop_offset;
		b->SetEnableSkirtAnimation(enable_skirt_animation);
	}
}

// G2c (18/12/2026): animation fields of the trigger part (VUPIICS TriggerData).
void dati_trigger(Mondo *m, int p, float radius, int shape, float anim_speed)
{
	if (Trigger *t = pezzo<Trigger>(m, p)) {
		t->m_d.m_radius = radius;
		t->m_d.m_shape = (TriggerShape)shape;
		t->m_d.m_animSpeed = anim_speed;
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
	// as VUPIICS Bumper::PhysicSetup (parts/bumper.cpp 119-131): the hit circle is kept on the bumper, its initial hit
	// flag is m_d.m_hitEvent, and the center is the bumper center (used by UpdateSkirt)
	b->m_d.m_vCenter = Vertex2D(c[0], c[1]);
	BumperHitCircle *const h = new BumperHitCircle(b, Vertex2D(c[0], c[1]), r, zl, zh);
	h->m_bumperanim_hitEvent = b->m_d.m_hitEvent;
	b->SetHitCircle(h);
	return aggiungi(m, h, p, 0, eCircle, mat);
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
	HitTriangle *h = new HitTriangle(nullptr, v, m->profilo);
	girato = false;
	if (h->m_normal.Dot(Vertex3Ds(atteso[0], atteso[1], atteso[2])) < 0.f) {
		delete h;
		std::swap(v[1], v[2]);
		h = new HitTriangle(nullptr, v, m->profilo);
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
	// P1f: the rest of the VUPIICS FlipperData the put_/get_ code reads (geometry and angles in degrees, enabled),
	// and the override fields: TPS has no player physics sets, so they hold the values in use of the part
	f->m_d.m_BaseRadius = d.raggio_base;
	f->m_d.m_EndRadius = d.raggio_punta;
	f->m_d.m_FlipperRadiusMax = d.lunghezza;
	f->m_d.m_FlipperRadiusMin = d.raggio_min;
	f->m_d.m_height = d.altezza;
	f->m_d.m_OverridePhysics = d.override_physics;
	f->m_d.m_StartAngle = d.angolo_inizio_gradi;
	f->m_d.m_EndAngle = d.angolo_fine_gradi;
	f->m_d.m_CenterX = d.centro[0];
	f->m_d.m_CenterY = d.centro[1];
	f->m_d.m_enabled = attiva;
	f->m_d.m_OverrideMass = f->m_d.m_mass;
	f->m_d.m_OverrideStrength = f->m_d.m_strength;
	f->m_d.m_OverrideReturnStrength = f->m_d.m_return;
	f->m_d.m_OverrideCoilRampUp = f->m_d.m_rampUp;
	f->m_d.m_OverrideTorqueDamping = f->m_d.m_torqueDamping;
	f->m_d.m_OverrideTorqueDampingAngle = f->m_d.m_torqueDampingAngle;
	f->m_d.m_OverrideElasticity = f->m_d.m_elasticity;
	f->m_d.m_OverrideElasticityFalloff = f->m_d.m_elasticityFalloff;
	f->m_d.m_OverrideFriction = f->m_d.m_friction;
	f->m_d.m_OverrideScatterAngle = f->m_d.m_scatter;
	// as VPX Flipper::PhysicSetup (parts/flipper.cpp 196-239): the radius can shrink with the table difficulty when
	// FlipperRadiusMin > 0; radii at least 0.01, flipper length at least 0.01, and one circle inside the other has no
	// tangent faces (the length is lengthened just enough)
	float raggio = d.lunghezza;
	if (d.raggio_min > 0.f && d.lunghezza > d.raggio_min) {
		raggio = d.lunghezza - (d.lunghezza - d.raggio_min) * m->tavolo.m_globalDifficulty;
		raggio = std::max(raggio, d.raggio_base - d.raggio_punta + 0.05f);
	}
	const float baseRadius = std::max(d.raggio_base, 0.01f);
	const float endRadius = std::max(d.raggio_punta, 0.01f);
	if (std::fabs(baseRadius - endRadius) >= raggio)
		raggio = std::fabs(baseRadius - endRadius) + 0.05f;
	f->m_d.m_FlipperRadius = raggio;
	HitFlipper *h = new HitFlipper(Vertex2D(d.centro[0], d.centro[1]), baseRadius, endRadius,
		std::max(raggio, 0.01f), d.angolo_inizio, d.angolo_fine, d.zlow, d.zhigh, f, m->profilo);
	h->m_flipperMover.m_enabled = attiva;
	h->m_enabled = attiva;
	h->m_obj = f;
	h->CalcHitBBox();
	f->m_phitflipper = h;
	parte_di(m, p)->hitable->lista.push_back(h);
	m->palette.emplace_back(h);
	return (int)m->palette.size() - 1;
}

// P1f: script write/read of a flipper property as VUPIICS Flipper::put_*/get_* (src/parts/flipper.cpp 792-1198 and
// flipper.h 116-160). Our Flipper is the stand-in of collegamenti/parts/flipper.h (no COM), the HitFlipper is the
// ORIGINAL hitflipper.cpp of VUPIICS: every write lands on the same fields VPX's put_ writes (m_d or the HitFlipper),
// with the same OverridePhysics guards and the same clamps.
namespace {
inline float angtorad_vpx(float a) { return a * (float)(M_PI / 180.0); } // ANGTORAD (core/def_fisica.h)
inline float radtoang_vpx(float a) { return a * (float)(180.0 / M_PI); } // RADTOANG
inline bool override_fisica(const Flipper *f)
{
	return f->m_d.m_OverridePhysics != 0 || (f->m_ptable->m_overridePhysicsFlipper && f->m_ptable->m_overridePhysics != 0);
}
} // namespace

bool imposta_paletta(Mondo *m, int i, const char *k, float v)
{
	if (m == nullptr || k == nullptr || i < 0 || i >= (int)m->palette.size())
		return false;
	HitFlipper *h = m->palette[i].get();
	Flipper *f = h ? h->m_flipperMover.m_pflipper : nullptr;
	if (f == nullptr)
		return false;
	const bool ov = override_fisica(f);
	// put_BaseRadius / EndRadius / Length / X / Y / Height: VPX stores in m_d and does not rebuild the collider
	if (!strcmp(k, "strength")) { if (h && ov) return true; f->m_d.m_strength = v; return true; }            // put_Strength
	if (!strcmp(k, "elasticity")) {                                                                          // put_Elasticity
		if (h) { if (!ov) h->m_elasticity = v; } else f->m_d.m_elasticity = v;
		return true;
	}
	if (!strcmp(k, "elasticityfalloff")) {                                                                   // put_ElasticityFalloff
		if (h) { if (!ov) h->m_elasticityFalloff = v; } else f->m_d.m_elasticityFalloff = v;
		return true;
	}
	if (!strcmp(k, "friction")) {                                                                            // put_Friction
		const float w = v > 0.f ? v : 0.f;
		if (h) h->SetFriction(w); else f->m_d.m_friction = w;
		return true;
	}
	if (!strcmp(k, "scatter")) {                                                                             // put_Scatter
		if (h) { if (!ov) h->m_scatter = angtorad_vpx(v); } else f->m_d.m_scatter = v;
		return true;
	}
	if (!strcmp(k, "return")) {                                                                              // put_Return -> SetReturn
		if (h && ov) return true;
		f->m_d.m_return = v < 0.f ? 0.f : (v > 1.f ? 1.f : v);                                               // saturate
		return true;
	}
	if (!strcmp(k, "rampup")) {                                                                              // put_RampUp -> SetRampUp
		if (h && ov) return true;
		f->m_d.m_rampUp = v;
		return true;
	}
	if (!strcmp(k, "mass")) {                                                                                // put_Mass
		if (h) { if (!ov) h->m_flipperMover.SetMass(v); } else f->m_d.m_mass = v;
		return true;
	}
	if (!strcmp(k, "eostorque")) {                                                                           // put_EOSTorque
		if (h && ov) return true;
		f->m_d.m_torqueDamping = v;
		return true;
	}
	if (!strcmp(k, "eostorqueangle")) {                                                                      // put_EOSTorqueAngle
		if (h && ov) return true;
		f->m_d.m_torqueDampingAngle = v;
		return true;
	}
	if (!strcmp(k, "startangle")) {                                                                          // put_StartAngle
		f->m_d.m_StartAngle = v;
		if (h) h->m_flipperMover.SetStartAngle(angtorad_vpx(v));
		return true;
	}
	if (!strcmp(k, "endangle")) {                                                                            // put_EndAngle
		f->m_d.m_EndAngle = v;
		if (h) h->m_flipperMover.SetEndAngle(angtorad_vpx(v));
		return true;
	}
	if (!strcmp(k, "enabled")) {                                                                             // put_Enabled
		if (h) h->m_flipperMover.m_enabled = v != 0.f; else f->m_d.m_enabled = v != 0.f;
		return true;
	}
	if (!strcmp(k, "overridephysics")) {                                                                     // put_OverridePhysics
		f->m_d.m_OverridePhysics = (int)v;
		if (h) {
			// UpdatePhysicsSettings() of VUPIICS reads the player's physics sets (g_settingsService), which TPS does
			// not have: the part's Override* fields already hold the values in use (see paletta()).
			h->UpdatePhysicsFromFlipper();
		}
		return true;
	}
	// put_BaseRadius / put_EndRadius / put_Length / put_X / put_Y / put_Height: stored in m_d, no physics change
	if (!strcmp(k, "baseradius")) { f->m_d.m_BaseRadius = v; return true; }
	if (!strcmp(k, "endradius")) { f->m_d.m_EndRadius = v; return true; }
	if (!strcmp(k, "length")) { f->m_d.m_FlipperRadiusMax = v; return true; }
	if (!strcmp(k, "x")) { f->m_d.m_CenterX = v; return true; }
	if (!strcmp(k, "y")) { f->m_d.m_CenterY = v; return true; }
	return false;
}

bool leggi_paletta_proprieta(const Mondo *m, int i, const char *k, float &out)
{
	if (m == nullptr || k == nullptr || i < 0 || i >= (int)m->palette.size())
		return false;
	const HitFlipper *h = m->palette[i].get();
	const Flipper *f = h ? h->m_flipperMover.m_pflipper : nullptr;
	if (f == nullptr)
		return false;
	const bool ov = override_fisica(f);
	if (!strcmp(k, "strength")) { out = h ? h->m_flipperMover.GetStrength() : f->m_d.m_strength; return true; }
	if (!strcmp(k, "elasticity")) { out = h ? h->m_elasticity : f->m_d.m_elasticity; return true; }
	if (!strcmp(k, "elasticityfalloff")) { out = h ? h->m_elasticityFalloff : f->m_d.m_elasticityFalloff; return true; }
	if (!strcmp(k, "friction")) { out = h ? h->m_friction : f->m_d.m_friction; return true; }
	if (!strcmp(k, "scatter")) { out = h ? radtoang_vpx(h->m_scatter) : f->m_d.m_scatter; return true; }
	if (!strcmp(k, "return")) { out = h ? h->m_flipperMover.GetReturnRatio() : f->m_d.m_return; return true; }
	if (!strcmp(k, "rampup")) { out = ov ? f->m_d.m_OverrideCoilRampUp : f->m_d.m_rampUp; return true; }
	if (!strcmp(k, "mass")) { out = h ? h->m_flipperMover.GetMass() : f->m_d.m_mass; return true; }
	if (!strcmp(k, "eostorque")) { out = ov ? f->m_d.m_OverrideTorqueDamping : f->m_d.m_torqueDamping; return true; }
	if (!strcmp(k, "eostorqueangle")) { out = ov ? f->m_d.m_OverrideTorqueDampingAngle : f->m_d.m_torqueDampingAngle; return true; }
	if (!strcmp(k, "startangle")) { out = f->m_d.m_StartAngle; return true; }
	if (!strcmp(k, "endangle")) { out = f->m_d.m_EndAngle; return true; }
	if (!strcmp(k, "enabled")) { out = (h ? h->m_flipperMover.m_enabled : f->m_d.m_enabled) ? 1.f : 0.f; return true; }
	if (!strcmp(k, "overridephysics")) { out = (float)f->m_d.m_OverridePhysics; return true; }
	if (!strcmp(k, "baseradius")) { out = f->m_d.m_BaseRadius; return true; }
	if (!strcmp(k, "endradius")) { out = f->m_d.m_EndRadius; return true; }
	if (!strcmp(k, "length")) { out = f->m_d.m_FlipperRadiusMax; return true; }
	if (!strcmp(k, "x")) { out = f->m_d.m_CenterX; return true; }
	if (!strcmp(k, "y")) { out = f->m_d.m_CenterY; return true; }
	if (!strcmp(k, "flipperradiusmin")) { out = f->m_d.m_FlipperRadiusMin; return true; }
	if (!strcmp(k, "flipperradius")) { out = f->m_d.m_FlipperRadius; return true; }
	if (!strcmp(k, "height")) { out = f->m_d.m_height; return true; }
	return false;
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
	HitSpinner *h = new HitSpinner(sp, d.base, m->profilo);
	materiale(h, mat);
	h->m_fe = false;
	h->CalcHitBBox();
	parte_di(m, p)->hitable->lista.push_back(h);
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
	HitGate *h = new HitGate(g, d.base, m->profilo);
	materiale(h, mat);
	h->m_twoWay = d.due_vie;
	h->m_obj = g;
	h->m_fe = true;
	h->m_enabled = d.solido && mat.attivo;
	LineSeg *ls = (muro >= 0 && muro < (int)m->statici.size()) ? dynamic_cast<LineSeg *>(m->statici[muro].get()) : nullptr;
	if (ls != nullptr && m->profilo == PhysicProfile::V10_9)
		h->m_pblockseg = ls;
	h->CalcHitBBox();
	parte_di(m, p)->hitable->lista.push_back(h);
	Mobile mo{CANCELLO, std::unique_ptr<HitObject>(h)};
	mo.muro = ls;
	mo.gate = g;
	m->mobili.push_back(std::move(mo));
	return (int)m->mobili.size() - 1;
}

void muro_cancello(Mondo *m, int cancello, int muro)
{
	if (cancello < 0 || cancello >= (int)m->mobili.size() || m->mobili[cancello].genere != CANCELLO)
		return;
	LineSeg *ls = (muro >= 0 && muro < (int)m->statici.size()) ? dynamic_cast<LineSeg *>(m->statici[muro].get()) : nullptr;
	if (ls == nullptr)
		return;
	if (m->profilo == PhysicProfile::V10_9)
		static_cast<HitGate *>(m->mobili[cancello].h.get())->m_pblockseg = ls;
	m->mobili[cancello].muro = ls;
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
	pl->m_d.m_width = d.larghezza;
	pl->m_d.m_height = d.altezza;
	pl->m_d.m_stroke = d.corsa;
	pl->m_d.m_type = d.tipo;
	pl->m_d.m_zAdjust = d.z_adjust;
	// as VPX Plunger::PhysicSetup: HitPlunger(x - width, y + height, x + width, surface, y - stroke, y)
	HitPlunger *h = new HitPlunger(d.x, d.y, d.x2, d.z, d.cima, d.fondo, pl);
	materiale(h, mat);
	h->m_pplunger = pl;
	h->CalcHitBBox();
	parte_di(m, p)->hitable->lista.push_back(h);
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
bool imposta_molla(Mondo *m, int i, const char *k, float v)
{
	if (k == nullptr || i < 0 || i >= (int)m->mobili.size() || m->mobili[i].genere != MOLLA)
		return false;
	auto &d = static_cast<HitPlunger *>(m->mobili[i].h.get())->m_pplunger->m_d;
	// as Plunger::put_* (parts/plunger.cpp, GPLv3+): the value goes to m_d, read live by hitplunger.cpp
	if (!strcmp(k, "autoplunger")) d.m_autoPlunger = v != 0.f;
	else if (!strcmp(k, "mechplunger")) d.m_mechPlunger = v != 0.f;
	else if (!strcmp(k, "pullspeed")) d.m_speedPull = v;
	else if (!strcmp(k, "firespeed")) d.m_speedFire = v;
	else if (!strcmp(k, "mechstrength")) d.m_mechStrength = v;
	else if (!strcmp(k, "momentumxfer")) d.m_momentumXfer = v;
	else if (!strcmp(k, "scattervelocity")) d.m_scatterVelocity = v;
	else return false;
	return true;
}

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
	if (id < 0)
		return -1;
	HitBall *pb = m->palline[id]->urto.get();
	pb->m_coll.m_hitflag = true; // HACK of VPX: avoid capture leaving kicker
	static constexpr Vertex3Ds hitnormal{FLT_MAX, FLT_MAX, FLT_MAX};
	attiva(m);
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
	scatterAngle *= m->tavolo.m_globalDifficulty;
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
		b.tempo = tempo_simulato(m);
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
	if (m->motore != nullptr) {
		delete m->motore;
		m->motore = nullptr;
	}
	// table bounds: bounding box of the colliders given by the bridge (VPX: PinTable::GetBoundingBox)
	FRect3D b;
	b.Clear();
	for (const auto &h : m->statici) b.Extend(h->m_hitBBox);
	for (const auto &f : m->palette) b.Extend(f->m_hitBBox);
	for (const auto &mo : m->mobili) b.Extend(mo.h->m_hitBBox);
	if (m->bordi_veri) { // VPX PinTable::GetBoundingBox: the table edges, from z 0 to the top glass height
		b.left = m->tavolo.m_left;
		b.right = m->tavolo.m_right;
		b.top = m->tavolo.m_top;
		b.bottom = m->tavolo.m_bottom;
		b.zlow = 0.f;
		b.zhigh = m->tavolo.m_glassTopHeight;
	}
	m->tavolo.m_bounds = b;
	m->tavolo.m_physicProfile = m->profilo;
	m->tavolo.m_playfieldSlope = m->gravita_pendenza;
	// the ORIGINAL VUPIICS engine: collects the parts' colliders, builds the quadtree and the kd-tree, adds the
	// cabinet bounds, registers flippers, plungers and movers (PhysicsEngine constructor)
	m->motore = new PhysicsEngine(&m->tavolo);
	m->motore->SetGravity(m->gravita_pendenza, m->gravita_forza);
	m->motore->SetImplicitPlayfieldMesh(m->piano_implicito);
	m->motore->StartPhysics();
	m->passi = 0;
	attiva(m);
}

int nuova_palla(Mondo *m, const float pos[3], const float vel[3], float raggio, float massa)
{
	if (m->motore == nullptr)
		return -1;
	auto p = std::make_unique<Palla>();
	p->modello = std::make_unique<Ball>();
	p->urto = std::make_unique<HitBall>();
	HitBall *pb = p->urto.get();
	pb->m_d.m_pos = Vertex3Ds(pos[0], pos[1], pos[2]);
	pb->m_d.m_vel = Vertex3Ds(vel[0], vel[1], vel[2]);
	pb->m_d.m_radius = raggio;
	pb->m_d.m_mass = massa;
	pb->m_ObjType = eBall;
	const int id = m->prossima_palla++;
	p->modello->m_id = id;
	pb->m_pBall = p->modello.get();
	pb->m_editable = p->modello.get();
	m->motore->AddCollider(pb, false); // as VPX PhysicsEngine::AddCollider: SetPhysics, CalcHitBBox, movers, kd-tree
	m->id_palla[pb] = id;
	m->palline[id] = std::move(p);
	return id;
}

void togli_palla(Mondo *m, int id)
{
	const auto it = m->palline.find(id);
	if (it == m->palline.end())
		return;
	HitBall *pb = it->second->urto.get();
	// VPX PhysicsEngine::RemoveCollider
	if (m->motore != nullptr)
		m->motore->RemoveCollider(pb, false);
	if (g_pplayer->m_pactiveball == pb->m_pBall)
		g_pplayer->m_pactiveball = nullptr;
	for (KickerHitCircle *k : m->buche) { // a kicker never keeps a ball that is gone
		if (k->m_pHitBall == pb)
			k->m_pHitBall = nullptr;
		if (k->m_lastCapturedBall == pb)
			k->m_lastCapturedBall = nullptr;
	}
	m->id_palla.erase(pb);
	if (m->in_avanza > 0)
		m->palline_morte.push_back(std::move(it->second));
	m->palline.erase(it);
}

bool leggi_palla(const Mondo *m, int id, StatoPalla &s)
{
	const auto it = m->palline.find(id);
	if (it == m->palline.end())
		return false;
	const HitBall *b = it->second->urto.get();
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
	HitBall *b = it->second->urto.get();
	b->m_d.m_pos = Vertex3Ds(pos[0], pos[1], pos[2]);
	b->m_d.m_vel = Vertex3Ds(vel[0], vel[1], vel[2]);
	b->m_angularmomentum = Vertex3Ds(angmom[0], angmom[1], angmom[2]);
	b->m_d.m_lockedInKicker = presa;
}

void solido(Mondo *m, int p, bool v)
{
	if (Parte *q = parte_di(m, p))
		for (HitObject *h : q->hitable->lista)
			h->m_enabled = v;
}

uint32_t tempo_ms(const Mondo *m)
{
	return (uint32_t)tempo_simulato(m);
}

uint64_t giri(const Mondo *m) { return m->passi; }
int quanti(const Mondo *m) { return (int)m->statici.size(); }

std::vector<float> albero(const Mondo *m)
{
	std::vector<float> out;
	if (m->motore == nullptr)
		return out;
	for (const HitObject *h : m->motore->GetHitObjects()) {
		out.push_back((float)h->GetType());
		out.push_back(h->m_hitBBox.left);
		out.push_back(h->m_hitBBox.top);
		out.push_back(h->m_hitBBox.zlow);
		out.push_back(h->m_hitBBox.right);
		out.push_back(h->m_hitBBox.bottom);
		out.push_back(h->m_hitBBox.zhigh);
	}
	return out;
}

// HitTarget::UpdateAnimation of VPX (src/parts/hittarget.cpp, GPLv3+): advances the drop/raise animation of one target
// by diff_time_msec of game time (VPX: once per frame, as Player::PrepareFrame does).
void anima_bersaglio(Mondo *m, Bersaglio &b, float diff_time_msec);

// G2c (18/12/2026): one frame of the visual animations, as VUPIICS Player::PrepareFrame (core/player.cpp 2769-2777):
// UpdateAnimation(diff_time_msec) of every part with it (here: the bumpers, the triggers and the hit targets, whose
// drop/raise animation decides when a drop target stops colliding), only if ms > 0.
void anima_fotogramma(Mondo *m, float ms)
{
	if (m == nullptr || !(ms > 0.f))
		return;
	for (auto &p : m->parti) {
		IEditable *const ed = p->ed.get();
		if (Bumper *const b = dynamic_cast<Bumper *>(ed)) {
			// as VUPIICS Bumper::UpdateAnimation, which needs the hit circle created by Bumper::PhysicSetup
			if (b->GetHitCircle() != nullptr)
				b->UpdateAnimation(ms);
		} else if (Trigger *const t = dynamic_cast<Trigger *>(ed)) {
			t->UpdateAnimation(ms);
		}
	}
	for (Bersaglio &b : m->bersagli)
		anima_bersaglio(m, b, ms);
}

// G2c (18/12/2026): live animation state of a bumper: [BumperHitCircle::m_bumperanim_ringAnimOffset, m_rotx, m_roty].
bool anim_bumper(const Mondo *m, int p, float out[3])
{
	if (m == nullptr || p < 0 || p >= (int)m->parti.size())
		return false;
	Bumper *const b = dynamic_cast<Bumper *>(m->parti[p]->ed.get());
	if (b == nullptr)
		return false;
	const BumperHitCircle *const hc = b->GetHitCircle();
	out[0] = hc != nullptr ? hc->m_bumperanim_ringAnimOffset : 0.f;
	out[1] = b->GetSkirtRotX();
	out[2] = b->GetSkirtRotY();
	return true;
}

// G2c (18/12/2026): live animation offset of a trigger (Trigger::GetAnimOffset = m_animHeightOffset).
bool anim_trigger(const Mondo *m, int p, float &out)
{
	if (m == nullptr || p < 0 || p >= (int)m->parti.size())
		return false;
	Trigger *const t = dynamic_cast<Trigger *>(m->parti[p]->ed.get());
	if (t == nullptr)
		return false;
	out = t->GetAnimOffset();
	return true;
}

} // namespace mondo_vpx

namespace mondo_vpx {

// HitTarget::UpdateAnimation of VPX (src/parts/hittarget.cpp, GPLv3+, lines 524-612), called once per frame with the
// ms passed since the previous frame (Player::PrepareFrame), as VUPIICS does.
void anima_bersaglio(Mondo *m, Bersaglio &b, float diff_time_msec)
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
	const int adesso = tempo_simulato(m);
	if (e_drop(b)) {
		float step = b.d.velocita;
		if (b.giu_mov)
			step = -step;
		else if (adesso - b.tempo < b.d.attesa)
			step = 0.f;
		b.offset += step * diff_time_msec;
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
		b.offset += step * diff_time_msec;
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

} // namespace mondo_vpx

namespace mondo_vpx {

namespace {

// Reads the shapes a part created back in the fields VUPIICS Export2D writes in «urti_tutti» (its format 3 list):
// type, role, box, material values, the geometry of each kind in the Export2D order. It takes ownership of the
// objects (the part's PhysicSetup allocates them and they belong to nobody else here) and deletes them.
std::vector<FormaUrto> leggi_forme(std::vector<HitObject *> &oggetti)
{
	std::vector<FormaUrto> out;
	out.reserve(oggetti.size());
	for (const HitObject *ho : oggetti) {
		FormaUrto f;
		f.tipo = ho->GetType();
		f.ruolo = (int)ho->m_ObjType;
		f.attivo = ho->m_enabled;
		f.eventi = ho->m_fe;
		f.box[0] = ho->m_hitBBox.left;
		f.box[1] = ho->m_hitBBox.top;
		f.box[2] = ho->m_hitBBox.zlow;
		f.box[3] = ho->m_hitBBox.right;
		f.box[4] = ho->m_hitBBox.bottom;
		f.box[5] = ho->m_hitBBox.zhigh;
		f.elasticita = ho->m_elasticity;
		f.caduta_elasticita = ho->m_elasticityFalloff;
		f.attrito = ho->m_friction;
		f.dispersione_gradi = RADTOANG(ho->m_scatter);
		f.soglia = ho->m_threshold;
		// geometry, branch by branch as VUPIICS Export2D writes it in «urti_tutti»
		switch (ho->GetType()) {
			case eLineSeg:
			case eLineSegSlingshot: {
				const LineSeg *l = static_cast<const LineSeg *>(ho);
				f.p = {l->v1.x, l->v1.y, l->v2.x, l->v2.y};
				break;
			}
			case eCircle: {
				const HitCircle *c = static_cast<const HitCircle *>(ho);
				f.p = {c->center.x, c->center.y, c->radius};
				break;
			}
			case eJoint: {
				const HitLineZ *z = static_cast<const HitLineZ *>(ho);
				f.p = {z->m_xy.x, z->m_xy.y};
				break;
			}
			case e3DLine: {
				const HitLine3D *l = static_cast<const HitLine3D *>(ho);
				f.p = {l->GetV1().x, l->GetV1().y, l->GetV1().z, l->GetV2().x, l->GetV2().y, l->GetV2().z};
				break;
			}
			case e3DPoly: {
				const Hit3DPoly *q = static_cast<const Hit3DPoly *>(ho);
				for (int i = 0; i < q->GetVertexCount(); i++)
					f.p.insert(f.p.end(), {q->GetVertices()[i].x, q->GetVertices()[i].y, q->GetVertices()[i].z});
				f.normale = {q->GetNormal().x, q->GetNormal().y, q->GetNormal().z};
				break;
			}
			case eTriangle: {
				const HitTriangle *q = static_cast<const HitTriangle *>(ho);
				for (int i = 0; i < 3; i++)
					f.p.insert(f.p.end(), {q->m_rgv[i].x, q->m_rgv[i].y, q->m_rgv[i].z});
				f.normale = {q->m_normal.x, q->m_normal.y, q->m_normal.z};
				break;
			}
			default: break; // ePoint: no «p» field, as Export2D
		}
		out.push_back(std::move(f));
	}
	for (HitObject *ho : oggetti)
		delete ho;
	return out;
}

// the table the shapes belong to: its materials (PinTable::GetMaterial) and their values, as the bake carries them
template <typename M>
void riempi_materiali(PinTable &tavolo, std::vector<Material> &materiali, const std::vector<std::pair<std::string, M>> &elenco)
{
	materiali.reserve(elenco.size());
	for (const auto &mm : elenco) {
		Material mat;
		mat.m_name = mm.first;
		mat.m_fElasticity = mm.second.elasticita;
		mat.m_fElasticityFalloff = mm.second.calo;
		mat.m_fFriction = mm.second.attrito;
		mat.m_fScatterAngle = mm.second.dispersione_gradi;
		materiali.push_back(mat);
		tavolo.m_materiali.push_back(&materiali.back());
	}
}

} // namespace

// 2026-12-17: collision log, the same lines as VUPIICS (PhysicsEngine.cpp, TracciaUrto) so the two can be compared line by
// line. With the environment variable TPS_TRACCIA_URTI set, every collision of step 3 of PhysicsSimulateCycle is printed
// to stderr: VPX writes the colliding ball in g_pplayer->m_pactiveball right before Collide, and our Player observes that
// assignment (collegamenti/core/player.h, PallaAttiva). The velocity after Collide is printed at the next collision or at
// the end of the physics millisecond. The part is our part index (#n), not its name. No effect on the simulation.
static Mondo *s_traccia_mondo = nullptr;
static const HitBall *s_traccia_ultima = nullptr;

static void traccia_dopo()
{
	if (s_traccia_ultima == nullptr)
		return;
	fprintf(stderr, "URTO   dopo v=(%.9g,%.9g,%.9g)\n", s_traccia_ultima->m_d.m_vel.x, s_traccia_ultima->m_d.m_vel.y, s_traccia_ultima->m_d.m_vel.z);
	s_traccia_ultima = nullptr;
}

static void traccia_urto(Ball *b)
{
	Mondo *m = s_traccia_mondo;
	if (m == nullptr || m->motore == nullptr)
		return;
	traccia_dopo();
	const HitBall *pball = nullptr;
	for (const auto &kv : m->palline)
		if (kv.second->modello.get() == b)
			pball = kv.second->urto.get();
	if (pball == nullptr || pball->m_coll.m_obj == nullptr)
		return;
	const CollisionEvent &c = pball->m_coll;
	const HitObject *pho = c.m_obj;
	int parte = -1;
	for (size_t i = 0; i < m->parti.size(); i++)
		if (m->parti[i]->ed.get() == pho->m_editable)
			parte = (int)i;
	fprintf(stderr, "URTO t=%llu ht=%.9g tipo=%d parte=#%d box=(%.3f,%.3f,%.3f,%.3f,%.3f,%.3f) n=(%.9g,%.9g,%.9g) d=%.9g c=%d pos=(%.9g,%.9g,%.9g) v=(%.9g,%.9g,%.9g)\n",
		(unsigned long long)(m->motore->GetCurrentTime() - m->motore->GetStartTime()), c.m_hittime, (int)pho->GetType(), parte,
		pho->m_hitBBox.left, pho->m_hitBBox.top, pho->m_hitBBox.zlow, pho->m_hitBBox.right, pho->m_hitBBox.bottom, pho->m_hitBBox.zhigh,
		c.m_hitnormal.x, c.m_hitnormal.y, c.m_hitnormal.z, c.m_hitdistance, (int)c.m_isContact,
		pball->m_d.m_pos.x, pball->m_d.m_pos.y, pball->m_d.m_pos.z, pball->m_d.m_vel.x, pball->m_d.m_vel.y, pball->m_d.m_vel.z);
	s_traccia_ultima = pball;
}

void avanza_ms(Mondo *m, int n)
{
	static const bool traccia = getenv("TPS_TRACCIA_URTI") != nullptr;
	if (traccia) {
		s_traccia_mondo = m;
		Player::PallaAttiva::osserva = traccia_urto;
	}
	if (m->motore == nullptr)
		return;
	attiva(m);
	const uint64_t inizio = m->motore->GetStartTime();
	m->in_avanza++;
	for (int k = 0; k < n; k++) {
		// one physics millisecond: PhysicsEngine::UpdatePhysics runs exactly one step of PhysicsSimulateCycle
		// (the target time is just past the next physics frame boundary)
		const uint64_t bersaglio = inizio + (uint64_t)(m->passi + 1) * PHYSICS_STEPTIME + 1;
		m->motore->UpdatePhysics(bersaglio);
		if (traccia) {
			traccia_dopo();
			// 2026-12-17: state of every flipper at the end of the step, the same line as VUPIICS (PhysicsEngine.cpp, PALETTA)
			for (const auto &h : m->palette) {
				const FlipperMoverObject &f = h->m_flipperMover;
				fprintf(stderr, "PALETTA t=%llu inizio=%.9g a=%.9g w=%.9g L=%.9g coppia=%.9g sol=%d\n",
					(unsigned long long)(m->motore->GetCurrentTime() - m->motore->GetStartTime()), f.m_angleStart, f.m_angleCur,
					f.m_angleSpeed, f.m_angularMomentum, f.m_curTorque, (int)f.m_solState);
			}
			// and every ball, in the order of the engine (m_vballs), the same line as VUPIICS (PhysicsEngine.cpp, PALLA)
			const auto &vb = m->motore->GetBalls();
			for (size_t i = 0; i < vb.size(); i++)
				fprintf(stderr, "PALLA t=%llu i=%d pos=(%.9g,%.9g,%.9g) v=(%.9g,%.9g,%.9g) presa=%d vol=%d\n",
					(unsigned long long)(m->motore->GetCurrentTime() - m->motore->GetStartTime()), (int)i, vb[i]->m_d.m_pos.x, vb[i]->m_d.m_pos.y,
					vb[i]->m_d.m_pos.z, vb[i]->m_d.m_vel.x, vb[i]->m_d.m_vel.y, vb[i]->m_d.m_vel.z, (int)vb[i]->m_d.m_lockedInKicker,
					vb[i]->m_d.m_vpVolObjs ? (int)vb[i]->m_d.m_vpVolObjs->size() : -1);
		}
		m->passi++;
		// timers of the table run inside the step (Player::FireTimers). The drop targets animate per FRAME, as VUPIICS
		// Player::PrepareFrame (core/player.cpp 2773-2778): anima_fotogramma, not here.
	}
	m->in_avanza--;
	if (m->in_avanza == 0)
		m->palline_morte.clear(); // libera la memoria delle palline tolte durante il passo (VPX: fine fotogramma)
}

// The wall (Surface) hit shapes, built by the ORIGINAL VUPIICS code of the wall (vpx/parts/surface_fisica.cpp:
// Surface::PhysicSetup with isUI = false, exactly as PhysicsEngine::CollectColliders calls it during a bake) and
// read back in the fields VUPIICS Export2D writes in «urti_tutti». No engine, no game and no quadtree: the shapes
// are those the wall contributes, in creation order.
std::vector<FormaUrto> forme_muro(const DatiMuro &d)
{
	// the table the wall belongs to: its materials (PinTable::GetMaterial) and the playfield scene layout
	PinTable tavolo;
	std::vector<Material> materiali;
	materiali.reserve(d.materiali.size());
	for (const auto &mm : d.materiali) {
		Material mat;
		mat.m_name = mm.first;
		mat.m_fElasticity = mm.second.elasticita;
		mat.m_fElasticityFalloff = mm.second.calo;
		mat.m_fFriction = mm.second.attrito;
		mat.m_fScatterAngle = mm.second.dispersione_gradi;
		materiali.push_back(mat);
		tavolo.m_materiali.push_back(&materiali.back());
	}
	Surface muro;
	muro.m_ptable = &tavolo;
	muro.m_spazio = d.playfield ? VPX::SpaceReference::Playfield : VPX::SpaceReference::Room;
	muro.m_d.m_szPhysicsMaterial = d.physics_material;
	muro.m_d.m_overwritePhysics = d.overwrite_physics;
	muro.m_d.m_elasticity = d.elasticita;
	muro.m_d.m_elasticityFalloff = d.calo;
	muro.m_d.m_friction = d.attrito;
	muro.m_d.m_scatter = d.dispersione_gradi;
	muro.m_d.m_threshold = d.threshold;
	muro.m_d.m_slingshotforce = d.slingshot_force;
	muro.m_d.m_slingshot_threshold = d.slingshot_threshold;
	muro.m_d.m_heightbottom = d.height_bottom;
	muro.m_d.m_heighttop = d.height_top;
	muro.m_d.m_isBottomSolid = d.is_bottom_solid;
	muro.m_d.m_collidable = d.collidable;
	muro.m_d.m_hitEvent = d.hit_event;
	muro.m_d.m_droppable = d.droppable;
	for (const DatiMuro::Punto &pt : d.punti) {
		std::unique_ptr<DragPoint> dp = std::make_unique<DragPoint>(&muro.m_curve, pt.x, pt.y, pt.z, pt.smooth);
		dp->m_slingshot = pt.slingshot;
		muro.m_curve.PushPoint(std::move(dp));
	}
	muro.PhysicSetup(nullptr, false); // the ORIGINAL VUPIICS wall physics setup
	std::vector<HitObject *> oggetti = muro.GetHitObjects(false);
	muro.PhysicRelease(nullptr, false);
	return leggi_forme(oggetti);
}

// The ramp hit shapes, built by the ORIGINAL VUPIICS code of the ramp (vpx/parts/ramp_fisica.cpp: Ramp::PhysicSetup
// with isUI = false, exactly as PhysicsEngine::CollectColliders calls it during a bake; the outline comes from
// Ramp::GetRampVertex) and read back in the fields VUPIICS Export2D writes in «urti_tutti». No game and no
// quadtree: the engine is only there because the ramp asks it for the physics profile of the table, which selects
// how its walls are built (10.8: rectangle line segments, 10.9: exact sloped quads). The shapes are those the ramp
// contributes, in creation order.
std::vector<FormaUrto> forme_rampa(const DatiRampa &d)
{
	PinTable tavolo;
	std::vector<Material> materiali;
	riempi_materiali(tavolo, materiali, d.materiali);
	tavolo.m_physicProfile = d.profilo_109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	// table bounds: the engine only needs a valid box (nothing of the ramp goes into its quadtree: the shapes are
	// collected here from the part, as in forme_muro)
	FRect3D limiti;
	limiti.left = limiti.top = limiti.zlow = 1e30f;
	limiti.right = limiti.bottom = limiti.zhigh = -1e30f;
	for (const DatiRampa::Punto &pt : d.punti) {
		const FRect3D q(pt.x, pt.x, pt.y, pt.y, pt.z + d.height_bottom, pt.z + d.height_top);
		limiti.Extend(q);
	}
	if (limiti.left > limiti.right) // no points: a small valid box
		limiti = FRect3D(0.f, 100.f, 0.f, 100.f, 0.f, 100.f);
	tavolo.m_bounds = limiti;
	Ramp rampa;
	rampa.m_ptable = &tavolo;
	rampa.m_spazio = d.playfield ? VPX::SpaceReference::Playfield : VPX::SpaceReference::Room;
	rampa.m_d.m_szMaterial = d.material;
	rampa.m_d.m_szPhysicsMaterial = d.physics_material;
	rampa.m_d.m_overwritePhysics = d.overwrite_physics;
	rampa.m_d.m_elasticity = d.elasticita;
	rampa.m_d.m_friction = d.attrito;
	rampa.m_d.m_scatter = d.dispersione_gradi;
	rampa.m_d.m_threshold = d.threshold;
	rampa.m_d.m_collidable = d.collidable;
	rampa.m_d.m_hitEvent = d.hit_event;
	rampa.m_d.m_heightbottom = d.height_bottom;
	rampa.m_d.m_heighttop = d.height_top;
	rampa.m_d.m_widthbottom = d.width_bottom;
	rampa.m_d.m_widthtop = d.width_top;
	rampa.m_d.m_type = (RampType)d.type;
	rampa.m_d.m_leftwallheight = d.left_wall_height;
	rampa.m_d.m_rightwallheight = d.right_wall_height;
	rampa.m_d.m_wireDiameter = d.wire_diameter;
	rampa.m_d.m_wireDistanceX = d.wire_distance_x;
	rampa.m_d.m_wireDistanceY = d.wire_distance_y;
	for (const DatiRampa::Punto &pt : d.punti) {
		std::unique_ptr<DragPoint> dp = std::make_unique<DragPoint>(&rampa.m_curve, pt.x, pt.y, pt.z, pt.smooth);
		rampa.m_curve.PushPoint(std::move(dp));
	}
	// the ORIGINAL engine, only for its physics profile (VUPIICS: Ramp::PhysicSetup asks the engine for it)
	PhysicsEngine motore(&tavolo);
	rampa.PhysicSetup(&motore, false); // the ORIGINAL VUPIICS ramp physics setup
	std::vector<HitObject *> oggetti = rampa.GetHitObjects(false);
	rampa.PhysicRelease(&motore, false);
	return leggi_forme(oggetti);
}

// The rubber hit shapes, built by the ORIGINAL VUPIICS code of the rubber (vpx/parts/rubber_fisica.cpp:
// Rubber::PhysicSetup with isUI = false, exactly as PhysicsEngine::CollectColliders calls it during a bake; the
// mesh comes from Rubber::GenerateMesh(6, true) and is placed by Rubber::UpdateRubber) and read back in the fields
// VUPIICS Export2D writes in «urti_tutti». No game and no quadtree: the engine is only there because Rubber builds
// its hit triangles for the physics profile of the table (10.8: thin triangles kept, 10.9: degenerate threshold).
// The shapes are those the rubber contributes (triangles, edges, vertices), in creation order.
std::vector<FormaUrto> forme_gomma(const DatiGomma &d)
{
	PinTable tavolo;
	std::vector<Material> materiali;
	riempi_materiali(tavolo, materiali, d.materiali);
	tavolo.m_physicProfile = d.profilo_109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	// table bounds: the engine only needs a valid box (nothing of the rubber goes into its quadtree: the shapes are
	// collected here from the part, as in forme_muro and forme_rampa)
	const float mezzo = (float)d.thickness * 0.5f;
	FRect3D limiti;
	limiti.left = limiti.top = limiti.zlow = 1e30f;
	limiti.right = limiti.bottom = limiti.zhigh = -1e30f;
	for (const DatiGomma::Punto &pt : d.punti) {
		const FRect3D q(pt.x - mezzo, pt.x + mezzo, pt.y - mezzo, pt.y + mezzo, pt.z + d.hit_height - mezzo, pt.z + d.hit_height + mezzo);
		limiti.Extend(q);
	}
	if (limiti.left > limiti.right) // no points: a small valid box
		limiti = FRect3D(0.f, 100.f, 0.f, 100.f, 0.f, 100.f);
	tavolo.m_bounds = limiti;
	Rubber gomma;
	gomma.m_ptable = &tavolo;
	gomma.m_spazio = d.playfield ? VPX::SpaceReference::Playfield : VPX::SpaceReference::Room;
	gomma.m_d.m_szMaterial = d.material;
	gomma.m_d.m_szPhysicsMaterial = d.physics_material;
	gomma.m_d.m_overwritePhysics = d.overwrite_physics;
	gomma.m_d.m_elasticity = d.elasticita;
	gomma.m_d.m_elasticityFalloff = d.calo;
	gomma.m_d.m_friction = d.attrito;
	gomma.m_d.m_scatter = d.dispersione_gradi;
	gomma.m_d.m_height = d.height;
	gomma.m_d.m_hitHeight = d.hit_height;
	gomma.m_d.m_thickness = d.thickness;
	gomma.m_d.m_rotX = d.rot_x;
	gomma.m_d.m_rotY = d.rot_y;
	gomma.m_d.m_rotZ = d.rot_z;
	gomma.m_d.m_staticRendering = d.static_rendering;
	gomma.m_d.m_collidable = d.collidable;
	gomma.m_d.m_hitEvent = d.hit_event;
	for (const DatiGomma::Punto &pt : d.punti) {
		std::unique_ptr<DragPoint> dp = std::make_unique<DragPoint>(&gomma.m_curve, pt.x, pt.y, pt.z, pt.smooth);
		gomma.m_curve.PushPoint(std::move(dp));
	}
	// the ORIGINAL engine, only for its physics profile (VUPIICS: Rubber::PhysicSetup asks it to build HitTriangle)
	PhysicsEngine motore(&tavolo);
	gomma.PhysicSetup(&motore, false); // the ORIGINAL VUPIICS rubber physics setup
	std::vector<HitObject *> oggetti = gomma.GetHitObjects(false);
	gomma.PhysicRelease(&motore, false);
	return leggi_forme(oggetti);
}

// The primitive hit shapes, built by the ORIGINAL VUPIICS code of the primitive (vpx/parts/primitive_fisica.cpp:
// Primitive::PhysicSetup with isUI = false, exactly as PhysicsEngine::CollectColliders calls it during a bake; the
// part's vertices are placed by RecalculateMatrices/TransformVertices, the mesh file vertices come from the pack's
// GLB already in VPX units and axes as Mesh::LoadGLB leaves them, and a «sides» primitive builds them with
// CalculateBuiltinOriginal as Primitive::Load does) and read back in the fields VUPIICS Export2D writes in
// «urti_tutti». No game and no quadtree: the engine is only there because the hit triangles are built for the
// physics profile of the table. A toy primitive (and one outside the playfield reference space) contributes no
// shapes, as VUPIICS returns before creating any. The shapes are those the primitive contributes (triangles, their
// unique edges, every vertex), in creation order.
std::vector<FormaUrto> forme_primitiva(const DatiPrimitiva &d)
{
	PinTable tavolo;
	std::vector<Material> materiali;
	riempi_materiali(tavolo, materiali, d.materiali);
	tavolo.m_physicProfile = d.profilo_109 ? PhysicProfile::V10_9 : PhysicProfile::V10_8;
	// table playfield material: only the playfield mesh (part named «playfield_mesh») reads it, in SetupHitObject
	tavolo.m_friction = d.piano_attrito;
	tavolo.m_elasticity = d.piano_elasticita;
	tavolo.m_elasticityFalloff = d.piano_calda;
	tavolo.m_scatter = d.piano_dispersione_gradi;
	// table bounds: the engine only needs a valid box (nothing of the primitive goes into its quadtree: the shapes
	// are collected here from the part, as in forme_muro, forme_rampa and forme_gomma)
	tavolo.m_bounds = FRect3D(0.f, 100.f, 0.f, 100.f, 0.f, 100.f);

	Primitive primitiva;
	primitiva.m_ptable = &tavolo;
	primitiva.m_spazio = d.playfield ? VPX::SpaceReference::Playfield : VPX::SpaceReference::Room;
	primitiva.m_name = d.nome;
	PrimitiveData &pd = primitiva.m_d;
	pd.m_Sides = clamp(d.sides, 3, 100); // as VUPIICS Primitive::Load (FID(SIDS))
	pd.m_vPosition = Vertex3Ds(d.position[0], d.position[1], d.position[2]);
	pd.m_vSize = Vertex3Ds(d.size[0], d.size[1], d.size[2]);
	pd.m_aRotAndTra[0] = d.rot1[0];
	pd.m_aRotAndTra[1] = d.rot1[1];
	pd.m_aRotAndTra[2] = d.rot1[2];
	pd.m_aRotAndTra[3] = d.trans[0];
	pd.m_aRotAndTra[4] = d.trans[1];
	pd.m_aRotAndTra[5] = d.trans[2];
	pd.m_aRotAndTra[6] = d.rot2[0];
	pd.m_aRotAndTra[7] = d.rot2[1];
	pd.m_aRotAndTra[8] = d.rot2[2];
	pd.m_szPhysicsMaterial = d.physics_material;
	pd.m_overwritePhysics = d.overwrite_physics;
	pd.m_elasticity = d.elasticita;
	pd.m_elasticityFalloff = d.calo;
	pd.m_friction = d.attrito;
	pd.m_scatter = d.dispersione_gradi;
	pd.m_threshold = d.threshold;
	pd.m_collision_reductionFactor = d.collision_reduction_factor;
	pd.m_collidable = d.collidable;
	pd.m_toy = d.toy;
	pd.m_hitEvent = d.hit_event;
	pd.m_drawTexturesInside = d.draw_textures_inside;
	pd.m_use3DMesh = d.use_mesh;
	if (d.use_mesh) {
		const size_t nv = d.vertici.size() / 3;
		// as VUPIICS DropInvalidMesh: a mesh whose indices point past its vertices has no collision at all
		bool invalido = d.indici.size() % 3 != 0;
		for (size_t i = 0; !invalido && i < d.indici.size(); i++)
			if (d.indici[i] >= nv)
				invalido = true;
		if (!invalido) {
			primitiva.m_mesh.m_vertices.resize(nv);
			for (size_t i = 0; i < nv; i++) {
				Vertex3D_NoTex2 &v = primitiva.m_mesh.m_vertices[i];
				v.x = d.vertici[i * 3];
				v.y = d.vertici[i * 3 + 1];
				v.z = d.vertici[i * 3 + 2];
				v.nx = 0.f;
				v.ny = 0.f;
				v.nz = 1.f;
				v.tu = 0.f;
				v.tv = 0.f;
			}
			primitiva.m_mesh.m_indices = d.indici;
		}
	}
	// as VUPIICS Primitive::Load: a primitive with «sides» gets its vertices here (returns at once for a mesh)
	primitiva.CalculateBuiltinOriginal();
	// the ORIGINAL engine, only for its physics profile (VUPIICS: Primitive::PhysicSetup asks it to build HitTriangle)
	PhysicsEngine motore(&tavolo);
	primitiva.PhysicSetup(&motore, false); // the ORIGINAL VUPIICS primitive physics setup
	std::vector<HitObject *> oggetti = primitiva.GetHitObjects(false);
	primitiva.PhysicRelease(&motore, false);
	return leggi_forme(oggetti);
}

// The physics settings of the TABLE, computed by VUPIICS itself, WITHOUT a game or a bake running (F3, 16/12/2026).
// The table is filled with the fields of the table JSON (utils/JSONSerializer.cpp) and the two lines VUPIICS runs
// when it starts playing are executed on it (core/player.cpp:654-657): the slope is lerp(minSlope, maxSlope,
// difficulty) and PhysicsEngine::SetGravity computes the gravity vector from the slope and the strength. The playfield
// material is what PhysicsEngine::AddCabinetBoundingHitShapes puts on the playfield plane (PhysicsEngine.cpp:314-317)
// and what VUPIICS Export2D.cpp:6077-6078 writes in the bake's «fisica.piano».
// E12 (20/12/2026): getters for the tests of every parameter.
int stato_tavolo(const Mondo *m, float *out, int max)
{
	if (m == nullptr || out == nullptr || max < 16)
		return 0;
	out[0] = m->tavolo.m_physicProfile == PhysicProfile::V10_9 ? 1.f : 0.f;
	out[1] = m->tavolo.m_globalDifficulty;
	out[2] = RADTOANG(c_hardScatter);
	out[3] = m->tavolo.m_glassTopHeight;
	out[4] = m->tavolo.m_glassBottomHeight;
	out[5] = m->tavolo.m_friction;
	out[6] = m->tavolo.m_elasticity;
	out[7] = m->tavolo.m_elasticityFalloff;
	out[8] = m->tavolo.m_scatter; // degrees (VPX m_scatter is stored in degrees)
	out[9] = m->gravita_pendenza;
	out[10] = m->gravita_forza;
	out[11] = m->tavolo.m_nudgeTime;
	out[12] = (float)(int)m->tavolo.m_PhysicsMaxLoops;
	// m_top / m_bottom del tavolo (per ricavare il piano del vetro dalle due quote: z(y) = top + (bottom-top)*(y-m_top)/(m_bottom-m_top))
	out[13] = m->tavolo.m_top;
	out[14] = m->tavolo.m_bottom;
	out[15] = m->tavolo.m_overridePhysicsFlipper ? 1.f : 0.f;
	return 16;
}

int leggi_collider(const Mondo *m, int id, float *out, int max)
{
	if (m == nullptr || out == nullptr || max < 14 || id < 0 || id >= (int)m->statici.size())
		return 0;
	const HitObject *h = m->statici[id].get();
	out[0] = h->m_elasticity;
	out[1] = h->m_elasticityFalloff;
	out[2] = h->m_friction;
	out[3] = RADTOANG(h->m_scatter);
	out[4] = h->m_threshold;
	out[5] = h->m_fe ? 1.f : 0.f;
	out[6] = h->m_enabled ? 1.f : 0.f;
	out[7] = (float)(int)h->m_ObjType;
	out[8] = h->m_hitBBox.left;
	out[9] = h->m_hitBBox.top;
	out[10] = h->m_hitBBox.zlow;
	out[11] = h->m_hitBBox.right;
	out[12] = h->m_hitBBox.bottom;
	out[13] = h->m_hitBBox.zhigh;
	return 14;
}

// ids of the moving parts in the order of the call to spinner/cancello/molla (same order as stato_mobile)
int leggi_mobile_proprieta(const Mondo *m, int i, float *out, int max)
{
	if (m == nullptr || out == nullptr || max < 16 || i < 0 || i >= (int)m->mobili.size())
		return 0;
	const Mobile &mo = m->mobili[i];
	switch (mo.genere) {
		case SPINNER: {
			const Spinner *s = static_cast<HitSpinner *>(mo.h.get())->m_spinnerMover.m_pspinner;
			if (s == nullptr) return 0;
			out[0] = s->m_d.m_vCenter.x; out[1] = s->m_d.m_vCenter.y;
			out[2] = s->m_d.m_length; out[3] = s->m_d.m_height; out[4] = s->m_d.m_rotation;
			out[5] = s->m_d.m_angleMin; out[6] = s->m_d.m_angleMax; // degrees (as the part stores them)
			out[7] = s->m_d.m_damping; out[8] = s->m_d.m_elasticity; out[9] = mo.h->m_hitBBox.zlow;
			return 10;
		}
		case CANCELLO: {
			const Gate *g = mo.gate;
			if (g == nullptr) return 0;
			out[0] = g->m_d.m_vCenter.x; out[1] = g->m_d.m_vCenter.y;
			out[2] = g->m_d.m_length; out[3] = g->m_d.m_height; out[4] = g->m_d.m_rotation;
			out[5] = g->m_d.m_angleMin; out[6] = g->m_d.m_angleMax; // RADIANS (as the part stores them)
			out[7] = g->m_d.m_damping; out[8] = g->m_d.m_gravityfactor;
			out[9] = g->m_d.m_twoWay ? 1.f : 0.f; out[10] = g->m_d.m_collidable ? 1.f : 0.f;
			out[11] = (float)(int)g->m_d.m_type; out[12] = mo.h->m_hitBBox.zlow;
			return 13;
		}
		case MOLLA: {
			const Plunger *pl = static_cast<HitPlunger *>(mo.h.get())->m_pplunger;
			if (pl == nullptr) return 0;
			out[0] = pl->m_d.m_scatterVelocity; out[1] = pl->m_d.m_parkPosition; out[2] = pl->m_d.m_speedFire;
			out[3] = pl->m_d.m_mechStrength; out[4] = pl->m_d.m_momentumXfer;
			out[5] = pl->m_d.m_autoPlunger ? 1.f : 0.f; out[6] = pl->m_d.m_mechPlunger ? 1.f : 0.f;
			out[7] = pl->m_d.m_speedPull;
			// E12 Passo 7: geometry and part fields of the Plunger (parts/plunger.h), then center and height
			const HitPlunger *hp = static_cast<HitPlunger *>(mo.h.get());
			out[8] = pl->m_d.m_width; out[9] = pl->m_d.m_height; out[10] = pl->m_d.m_stroke;
			out[11] = (float)pl->m_d.m_type; out[12] = pl->m_d.m_zAdjust;
			out[13] = (hp->m_plungerMover.m_x + hp->m_plungerMover.m_x2) * 0.5f;
			out[14] = hp->m_plungerMover.m_y - pl->m_d.m_height; // Plunger::PhysicSetup passes y + height as HitPlunger's y
			out[15] = hp->m_hitBBox.zlow;
			return 16;
		}
	}
	return 0;
}

int leggi_buca_proprieta(const Mondo *m, int i, float *out, int max)
{
	if (m == nullptr || out == nullptr || max < 8 || i < 0 || i >= (int)m->buche.size())
		return 0;
	const KickerHitCircle *h = m->buche[i];
	const Kicker *k = h ? h->m_pkicker : nullptr;
	if (k == nullptr)
		return 0;
	out[0] = k->m_d.m_hitAccuracy;
	out[1] = k->m_d.m_scatter;
	out[2] = k->m_d.m_fallThrough ? 1.f : 0.f;
	out[3] = k->m_d.m_legacyMode ? 1.f : 0.f;
	out[4] = k->m_d.m_enabled ? 1.f : 0.f;
	out[5] = h->radius;
	out[6] = h->m_hitBBox.zlow;
	out[7] = h->m_hitBBox.zhigh;
	return 8;
}

int leggi_bersaglio_proprieta(const Mondo *m, int i, float *out, int max)
{
	if (m == nullptr || out == nullptr || max < 6 || i < 0 || i >= (int)m->bersagli.size())
		return 0;
	const Bersaglio &b = m->bersagli[i];
	out[0] = (float)b.d.tipo;
	out[1] = b.d.visibile ? 1.f : 0.f;
	out[2] = b.ht->m_d.m_isDropped ? 1.f : 0.f;
	out[3] = b.d.velocita;
	out[4] = (float)b.d.attesa;
	out[5] = b.d.eventi ? 1.f : 0.f;
	return 6;
}

// the rigid one-way segment of a gate as the ORIGINAL VUPIICS code builds it with the 10.9 profile (parts/gate.cpp
// 266-277): the lamina geometry comes from HitGate itself (physics/collideex.cpp 148-160), no numbers copied here.
bool cancello_muro_10_9(float lunghezza, float rotazione_gradi, float angolo_min_rad, int tipo, float out[4])
{
	if (out == nullptr)
		return false;
	Gate g;
	g.m_d.m_vCenter = Vertex2D(0.f, 0.f);
	g.m_d.m_length = lunghezza;
	g.m_d.m_height = 50.f;
	g.m_d.m_rotation = rotazione_gradi;
	g.m_d.m_angleMin = angolo_min_rad;
	g.m_d.m_angleMax = angolo_min_rad;
	g.m_d.m_type = (GateType)tipo;
	HitGate h(&g, 0.f, PhysicProfile::V10_9);
	const SwingLamina &lm = h.m_gateMover.m_lamina;
	const Vertex2D normal(-lm.m_tangent.y, lm.m_tangent.x); // Gate::PhysicSetup normal(-tangent.y, tangent.x)
	const Vertex2D c = g.m_d.m_vCenter - normal * (lm.m_alongMax * sinf(g.m_d.m_angleMin));
	const Vertex2D a = c + lm.m_halfSpan * lm.m_tangent;
	const Vertex2D b = c - lm.m_halfSpan * lm.m_tangent;
	out[0] = a.x; out[1] = a.y; out[2] = b.x; out[3] = b.y;
	return true;
}

FisicaTavolo fisica_tavolo(const DatiTavolo &d)
{
	// the table as the VPX engine sees it: the members core/player.cpp:526-538 and 654-657 read
	PinTable tavolo;
	// a valid box: the engine only needs one (nothing of this table goes into its quadtree)
	tavolo.m_bounds = FRect3D(0.f, 100.f, 0.f, 100.f, 0.f, 100.f);
	tavolo.m_angletiltMin = d.angle_tilt_min;
	tavolo.m_angletiltMax = d.angle_tilt_max;
	tavolo.m_globalDifficulty = d.difficulty;
	tavolo.m_Gravity = d.gravity;
	tavolo.m_friction = d.friction;
	tavolo.m_elasticity = d.elasticity;
	tavolo.m_elasticityFalloff = d.elasticity_falloff;
	tavolo.m_scatter = d.scatter;
	tavolo.m_overridePhysics = d.override_physics;
	tavolo.m_fOverrideMinSlope = d.override_min_slope;
	tavolo.m_fOverrideMaxSlope = d.override_max_slope;
	tavolo.m_fOverrideGravityConstant = d.override_gravity_constant;
	tavolo.m_fOverrideContactFriction = d.override_contact_friction;
	tavolo.m_fOverrideElasticity = d.override_elasticity;
	tavolo.m_fOverrideElasticityFalloff = d.override_elasticity_falloff;
	tavolo.m_fOverrideScatterAngle = d.override_scatter_angle;
	tavolo.m_defaultScatter = d.default_scatter;
	tavolo.m_fOverrideContactScatterAngle = d.override_contact_scatter_angle;
	// the ORIGINAL VUPIICS engine: its SetGravity is the one that computes the gravity vector of the table
	PhysicsEngine motore(&tavolo);
	// VUPIICS core/player.cpp:654-657, unchanged:
	const float minSlope = (tavolo.m_overridePhysics ? tavolo.m_fOverrideMinSlope : tavolo.m_angletiltMin);
	const float maxSlope = (tavolo.m_overridePhysics ? tavolo.m_fOverrideMaxSlope : tavolo.m_angletiltMax);
	const float slope = lerp(minSlope, maxSlope, tavolo.m_globalDifficulty);
	motore.SetGravity(slope, tavolo.m_overridePhysics ? tavolo.m_fOverrideGravityConstant : tavolo.m_Gravity);
	FisicaTavolo r;
	r.pendenza_gradi = slope;
	r.gravita_forza = tavolo.m_overridePhysics ? tavolo.m_fOverrideGravityConstant : tavolo.m_Gravity;
	const Vertex3Ds &g = motore.GetGravity();
	r.gravita[0] = g.x;
	r.gravita[1] = g.y;
	r.gravita[2] = g.z;
	// the playfield plane of the engine (PhysicsEngine.cpp:314-317): the same values VUPIICS exports in the bake
	// (Export2D.cpp:6077-6078), the scatter in DEGREES as the table has it
	r.attrito = tavolo.m_overridePhysics ? tavolo.m_fOverrideContactFriction : tavolo.m_friction;
	r.elasticita = tavolo.m_overridePhysics ? tavolo.m_fOverrideElasticity : tavolo.m_elasticity;
	r.caduta_elasticita = tavolo.m_overridePhysics ? tavolo.m_fOverrideElasticityFalloff : tavolo.m_elasticityFalloff;
	r.dispersione_gradi = tavolo.m_overridePhysics ? tavolo.m_fOverrideScatterAngle : tavolo.m_scatter;
	// E12: difficulty and hard scatter as core/player.cpp:526-540 leaves them (override set contact scatter angle, else
	// the table default scatter)
	r.difficolta = tavolo.m_globalDifficulty;
	r.dispersione_dura_gradi = tavolo.m_overridePhysics ? tavolo.m_fOverrideContactScatterAngle : tavolo.m_defaultScatter;
	return r;
}

} // namespace mondo_vpx
