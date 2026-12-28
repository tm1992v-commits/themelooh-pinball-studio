// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - the WORLD of the native VPX engine (2026-11-29, plan «MONDO C++»): balls, flippers, playfield,
// glass, every part collider and the 1 ms physics cycle, all with the ORIGINAL VUPIICS classes (GPL files in ../vpx/,
// compiled unchanged). Plain C++ types only (no Godot, no VPX headers here), so the Godot class MotoreVPX
// (src/motore_vpx.cpp) and the VPX code never see each other's headers. Our own code, GPL-3.0-or-later.
// The cycle IS the ORIGINAL VUPIICS PhysicsEngine (../vpx/physics/PhysicsEngine.cpp, quadtree.cpp,
// AsyncDynamicQuadTree.cpp, copied unchanged): our code only builds the table it simulates and steps it one
// millisecond at a time with PhysicsEngine::UpdatePhysics (fixed steps, the player in CaptureAttract mode).
#pragma once
#include <cstdint>
#include <string>
#include <utility>
#include <vector>

namespace mondo_vpx {

// material of a collider (HitObject fields): elasticity, falloff, friction, scatter (RADIANS), threshold, events
struct Materiale {
	float elasticita = 0.3f, calo = 0.f, attrito = 0.3f, dispersione = 0.f, soglia = 0.f;
	bool eventi = true, attivo = true;
};

// event fired by the VPX code: part = our part id (-1: none), dispid = DISPID_* of collegamenti_vpx.h
// (+100 = ball/ball collision), ball = id of the ball doing the collision (-1: none), value = event parameter
using Evento = void (*)(void *utente, int parte, int dispid, int palla, float valore);

// kind of a part: which VPX part stand-in fires its events (the GPL colliders cast m_obj to it)
enum Genere { GENERICO = 0, BUMPER = 1, SENSORE = 2, BERSAGLIO = 3, PALETTA = 4, SPINNER = 5, CANCELLO = 6, MURO = 7, MOLLA = 8, BUCA = 9 };

struct Paletta {
	float centro[2] = {0.f, 0.f};
	float raggio_base = 21.5f, raggio_punta = 13.f, lunghezza = 130.f;
	float raggio_min = 0.f;      // m_FlipperRadiusMin (E12 Passo 4)
	float altezza = 50.f;        // m_d.m_height
	int override_physics = 0;    // m_d.m_OverridePhysics
	float angolo_inizio = 2.1f, angolo_fine = 1.2f; // radians
	float angolo_inizio_gradi = 120.f, angolo_fine_gradi = 70.f; // degrees, the Flipper m_d values (P1f)
	float massa = 1.f, forza = 2200.f, ritorno = 0.058f, salita = 3.f, smorzamento = 0.75f, angolo_smorzamento = 6.f; // degrees
	float elasticita = 0.8f, calo = 0.43f, attrito = 0.6f, dispersione = 0.f; // dispersione in DEGREES (as the VPX part)
	float zlow = 0.f, zhigh = 50.f;
};

struct StatoPalla {
	float pos[3], vel[3], angmom[3];
	float raggio, massa;
	bool presa; // locked in a kicker
};

struct StatoPaletta {
	float angolo, velocita, momento;
	bool premuta, attiva;
};

struct Mondo;

Mondo *crea(bool p109);
void distruggi(Mondo *m);
void imposta_evento(Mondo *m, Evento e, void *utente);
// The table settings VUPIICS uses when it starts playing (core/player.cpp:654-657): the playfield slope in degrees
// and the gravity strength (VPU/VPT²), which go straight into PhysicsEngine::SetGravity(slope, strength). A VUPIICS
// bake carries both (editor2d.json -> fisica: «pendenza_gradi», «gravita_forza»): when they are there
// (ha_pendenza_forza) they are used AS THEY ARE, bit for bit what VUPIICS gives.
// `gravita` (the gravity vector of the bake) is read ONLY for OLD bakes that carry neither field: the strength and the
// slope are then rebuilt from it with sqrtf/atan2f, which is NOT how VUPIICS computes the gravity and gives a
// gravity 1 ulp different from VUPIICS (measured: (0, 0.18630826, -1.7726047) instead of (0, 0.18630825, -1.7726046)).
// difficolta = table difficulty (scatter weighting), dispersione_dura = hard scatter (radians, VPX c_hardScatter).
// 25/12/2026: ScriptGlobalTable::Nudge of VUPIICS (angle in degrees, force without unit)
void scossa(float angolo, float forza);
void imposta_tavolo(Mondo *m, const float gravita[3], float pendenza_gradi, float gravita_forza, bool ha_pendenza_forza,
   float difficolta, float dispersione_dura, bool piano_implicito, float nudge_time, int physics_max_loops,
   bool override_physics_flipper);
// gravity vector of the ORIGINAL engine of a built world (PhysicsEngine::GetGravity), false if the world is not
// prepared yet: used to check a world built from a bake against the bake's «fisica.gravita» bit for bit
bool gravita_mondo(const Mondo *m, float g[3]);
void imposta_seme(uint64_t seme); // state of the VPX random generator (mwc64x), shared by the whole library
uint64_t stato_seme(); // current state of the VPX random generator (mwc64x), read-only
void piano(Mondo *m, const float normale[3], float d, const Materiale &mat);
void vetro(Mondo *m, const float normale[3], float d, const Materiale &mat);
// table edges and glass heights as the VPX table has them (PinTable m_left/m_top/m_right/m_bottom, m_glassTopHeight,
// m_glassBottomHeight): the engine then makes the cabinet bounds and the glass itself, at the end of the collider list,
// and builds the static quadtree over the table bounds (PinTable::GetBoundingBox), exactly as VPX does. Replaces vetro().
void bordi_tavolo(Mondo *m, float sinistra, float alto, float destra, float basso, float vetro_alto, float vetro_basso);
// speed limiter of the table script (ours, ScriptVPX): every `ogni_ms` ms, |vx|,|vy| scaled to at most `massimo`
void limite_velocita(Mondo *m, float massimo, int ogni_ms);

// E12 (20/12/2026): getters for the tests of every parameter (the values really in use by the world) and for tools.
// Table settings actually in use, out = [profilo_109 (0/1), difficolta, dispersione_dura_gradi, glass_top_height,
// glass_bottom_height, piano_attrito, piano_elasticita, piano_caduta_elasticita, piano_dispersione_gradi (degrees),
// pendenza_gradi, gravita_forza, nudge_time, physics_max_loops, m_top, m_bottom, override_physics_flipper]. 16.
int stato_tavolo(const Mondo *m, float *out, int max);
// One static collider (id returned by linea/cerchio/fionda/...), out = [elasticita, caduta_elasticita, attrito,
// dispersione_gradi, soglia, eventi (0/1), attivo (0/1), tipo_obj (eObjType number), left, top, zlow, right, bottom,
// zhigh]. Returns 14, 0 if the id is not a collider.
int leggi_collider(const Mondo *m, int id, float *out, int max);
// Values set on a moving part (id returned by spinner/cancello/molla): numbers, see mondo_vpx.cpp. Returns how many.
int leggi_mobile_proprieta(const Mondo *m, int i, float *out, int max);
// E12 (Passo 5): properties of a kicker (id returned by buca): out = [hitAccuracy, scatter, fallThrough (0/1),
// legacy (0/1), enabled (0/1), radius, zlow, zhigh]. Returns 8, 0 if the id is not a kicker.
int leggi_buca_proprieta(const Mondo *m, int i, float *out, int max);
// E12 (Passo 5): properties of a hit target (id returned by bersaglio): out = [targetType, visible (0/1), dropped
// (0/1), drop speed, raise delay, has hit event (0/1)]. Returns 6, 0 if the id is not a hit target.
int leggi_bersaglio_proprieta(const Mondo *m, int i, float *out, int max);
// E12: the rigid one-way segment of a gate built by the ORIGINAL 10.9 rules (parts/gate.cpp 266-277 with the lamina
// geometry of HitGate, physics/collideex.cpp 148-160): out = [v1.x, v1.y, v2.x, v2.y]. False if not built.
bool cancello_muro_10_9(float lunghezza, float rotazione_gradi, float angolo_min_rad, int tipo, float out[4]);

// part: name used only for debugging; returns its id. Bumper and slingshot data go on the part (as VPX).
int parte(Mondo *m, int genere);
void dati_bumper(Mondo *m, int parte, float forza, float soglia, bool evento);
// G2c (18/12/2026): fields of the bumper animations (VUPIICS parts/bumper.cpp: m_d.m_vCenter, m_heightScale,
// m_ringSpeed, m_ringDropOffset, EnableSkirtAnimation -> m_enableSkirtAnimation), and of the trigger animations
// (parts/trigger.cpp: m_d.m_radius, m_d.m_shape, m_d.m_animSpeed).
void dati_bumper_anim(Mondo *m, int parte, float x, float y, float height_scale, float ring_speed, float ring_drop_offset, bool enable_skirt_animation);
void dati_trigger(Mondo *m, int parte, float radius, int shape, float anim_speed);
void dati_fionda(Mondo *m, int parte, float soglia);

// static colliders (tipo = UrtiVPX.Tipo: 0 normal, 4 spinner, 5 gate, 6 hit target, 7 primitive, 8 trigger, 9 kicker).
// Each returns the collider id, -1 if VPX rejects it (degenerate triangle). `girato`: see ponte_vpx.h.
int linea(Mondo *m, int parte, int tipo, const float v1[2], const float v2[2], float zl, float zh, bool end_tol, const Materiale &mat);
int fionda(Mondo *m, int parte, const float v1[2], const float v2[2], float zl, float zh, float forza, const Materiale &mat);
int cerchio(Mondo *m, int parte, int tipo, const float c[2], float r, float zl, float zh, const Materiale &mat);
int bumper(Mondo *m, int parte, const float c[2], float r, float zl, float zh, const Materiale &mat);
int linea_z(Mondo *m, int parte, int tipo, const float xy[2], float zl, float zh, const Materiale &mat);
int punto(Mondo *m, int parte, int tipo, const float p[3], const Materiale &mat);
int linea_3d(Mondo *m, int parte, int tipo, const float a[3], const float b[3], const Materiale &mat);
int triangolo(Mondo *m, int parte, int tipo, const float a[3], const float b[3], const float c[3], const float atteso[3], const Materiale &mat, bool &girato);
int poligono(Mondo *m, int parte, int tipo, const float *xyz, int n, const float atteso[3], const Materiale &mat, bool &girato);
int sensore_linea(Mondo *m, int parte, const float v1[2], const float v2[2], float zl, float zh, const Materiale &mat);
int sensore_cerchio(Mondo *m, int parte, const float c[2], float r, float zl, float zh, const Materiale &mat);

// flippers (original HitFlipper), returns the flipper id
int paletta(Mondo *m, int parte, const Paletta &d, bool attiva);
void premi(Mondo *m, int paletta, bool su);
// P1f: script write/read of a flipper property, as VUPIICS Flipper::put_*/get_* (src/parts/flipper.cpp). `chiave` is
// the lowercase property name (strength, elasticity, elasticityfalloff, friction, scatter, return, rampup, mass,
// eostorque, eostorqueangle, startangle, endangle, enabled, overridephysics). Both return false for an unknown name.
bool imposta_paletta(Mondo *m, int paletta, const char *chiave, float valore);
bool imposta_molla(Mondo *m, int mobile, const char *chiave, float valore); // Plunger::put_* (parts/plunger.cpp)
bool leggi_paletta_proprieta(const Mondo *m, int paletta, const char *chiave, float &valore);
StatoPaletta leggi_paletta(const Mondo *m, int paletta);
// sets the flipper angle, angular speed and momentum (bench: flipper back at rest between two shots)
void scrivi_paletta(Mondo *m, int paletta, float angolo, float velocita, float momento);

// moving parts (original HitSpinner, HitGate, HitPlunger), in the order of the table like the flippers; each returns
// the id of the moving part. Spinner angles in DEGREES (VPX part), gate angles in RADIANS (VPX part), as VPX stores them.
struct DatiSpinner { float centro[2], lunghezza, altezza, rotazione, angolo_min, angolo_max, smorzamento, elasticita, base; bool visibile; };
struct DatiCancello { float centro[2], lunghezza, altezza, rotazione, angolo_min, angolo_max, smorzamento, gravita, base; bool due_vie, solido; int tipo; };
// E12 Passo 7: the Plunger fields of VUPIICS (parts/plunger.h): geometry and properties, plus the ones read by
// HitPlunger (physics/hitplunger.cpp) and the two that stay on the part (type, zAdjust).
struct DatiMolla {
	float x, y, x2, z, cima, fondo, dispersione, riposo, forza_lancio, forza_meccanica, trasferimento;
	bool automatica, meccanica;
	float tiro;
	float larghezza, altezza, corsa; // m_width, m_height, m_stroke
	int tipo;                        // m_type (PlungerType: 1 modern, 2 flat, 3 custom; solo disegno in VUPIICS)
	float z_adjust;                  // m_zAdjust (solo disegno/selezione: PhysicSetup non lo usa)
};
int spinner(Mondo *m, int parte, const DatiSpinner &d, const Materiale &mat);
int cancello(Mondo *m, int parte, const DatiCancello &d, int muro_senso_unico, const Materiale &mat); // muro = static collider id or -1
// the rigid one-way segment of a gate created BEFORE it (VPX Gate::PhysicSetup adds the HitGate first, then the
// LineSeg): links it afterwards, as cancello() does when the segment already exists
void muro_cancello(Mondo *m, int cancello, int muro);
int molla(Mondo *m, int parte, const DatiMolla &d, const Materiale &mat);
// state of a moving part, as a list of numbers (see mondo_vpx.cpp: stato_mobile); scrivi_mobile writes it back
int stato_mobile(const Mondo *m, int mobile, float *out, int max);
void scrivi_mobile(Mondo *m, int mobile, const float *v, int n);
// script actions: Gate.Open = v (as VPX Gate::put_Open), Plunger.PullBack / Plunger.Fire (original mover methods)
void apri_cancello(Mondo *m, int mobile, bool v);
void tira_molla(Mondo *m, int mobile);
void lascia_molla(Mondo *m, int mobile);

// kickers (original KickerHitCircle, static collider): radius = the reduced VPX hit radius, zl/zh = hit cylinder
struct DatiBuca { float centro[2], raggio, zl, zh, precisione, dispersione; bool cade, legacy, attiva; };
int buca(Mondo *m, int parte, const DatiBuca &d, const Materiale &mat);
// script: Kicker.CreateBall / KickXYZ / DestroyBall (our rewrite of VPX kicker.cpp and Player::CreateBall, GPLv3+);
// the ids are ball ids (-1: none)
int buca_crea_palla(Mondo *m, int buca, float raggio, float massa);
void buca_calcia(Mondo *m, int buca, float angolo, float velocita, float inclinazione, float x, float y, float z);
int buca_distruggi_palla(Mondo *m, int buca);
void buca_stato(const Mondo *m, int buca, int &presa, int &ultima);

// hit and drop targets: state of the part (our rewrite of VPX HitTarget::UpdateAnimation / put_IsDropped, GPLv3+,
// same as our GDScript bersagli_vpx.gd: animation every physics millisecond). Colliders: the triangles of the part
// (tipo 6), whose m_obj is this HitTarget, so DoHitTest skips them while the target is down (as VPX).
struct DatiBersaglio { int tipo; bool visibile, giu, eventi; float velocita; int attesa; };
int bersaglio(Mondo *m, int parte, const DatiBersaglio &d);
void bersaglio_giu(Mondo *m, int bersaglio, bool v);   // script: Target.IsDropped = v
// [dropped, offset, moving, moving down, time stamp, hit event]
int stato_bersaglio(const Mondo *m, int bersaglio, float *out, int max);
void scrivi_bersaglio(Mondo *m, int bersaglio, const float *v, int n);

// builds the kd-trees: call once after adding every collider (VPX PhysicsEngine init)
void prepara(Mondo *m);

// balls (original HitBall)
int nuova_palla(Mondo *m, const float pos[3], const float vel[3], float raggio, float massa);
void togli_palla(Mondo *m, int palla);
bool leggi_palla(const Mondo *m, int palla, StatoPalla &s);
void scrivi_palla(Mondo *m, int palla, const float pos[3], const float vel[3], const float angmom[3], bool presa);

// script: PART.Collidable = v (every collider of the part, flippers included)
void solido(Mondo *m, int parte, bool v);

// WALL (Surface) hit shapes built by the ORIGINAL VUPIICS code (vpx/parts/surface_fisica.cpp: Surface::PhysicSetup)
// from the wall as our editor/table describes it (points, curve, heights, material, slingshot), WITHOUT a game
// running: the same shapes the VUPIICS bake writes in «urti_tutti» (renderer/Export2D.cpp fields).
struct DatiMuro {
	struct Punto { float x = 0.f, y = 0.f, z = 0.f; bool smooth = false, slingshot = false; };
	struct MaterialeMuro { float elasticita = 0.f, calo = 0.f, attrito = 0.f, dispersione_gradi = 0.f; };
	std::vector<Punto> punti;
	std::vector<std::pair<std::string, MaterialeMuro>> materiali; // table materials by name (PinTable::GetMaterial)
	std::string physics_material;
	bool overwrite_physics = false;
	float elasticita = 0.3f, calo = 0.f, attrito = 0.1f, dispersione_gradi = 0.f; // dispersione in DEGREES (as VPX part)
	float threshold = 2.f, slingshot_force = 80.f, slingshot_threshold = 0.f;
	float height_bottom = 0.f, height_top = 50.f;
	bool is_bottom_solid = false, collidable = true, hit_event = false, droppable = false;
	bool playfield = true; // reference space is the playfield (VPX: non-playfield walls have no gameplay colliders)
};
// one shape, fields of the exported «urti_tutti» of VUPIICS Export2D; tipo/ruolo are the eObjType numbers
struct FormaUrto {
	int tipo = 0;
	int ruolo = 0;
	bool attivo = true, eventi = false;
	float box[6] = {0.f, 0.f, 0.f, 0.f, 0.f, 0.f}; // left, top, zlow, right, bottom, zhigh
	float elasticita = 0.f, caduta_elasticita = 0.f, attrito = 0.f, dispersione_gradi = 0.f, soglia = 0.f;
	// geometry in the Export2D order: line 4 [x1,y1,x2,y2], joint 2 [x,y], 3D line 6 [x1,y1,z1,x2,y2,z2],
	// circle 3 [cx,cy,r], polygon 3*n, triangle 9; empty for a 3D point (no «p» field, as Export2D)
	std::vector<float> p;
	std::vector<float> normale; // polygon and triangle only
};
std::vector<FormaUrto> forme_muro(const DatiMuro &d);

// RAMP hit shapes built by the ORIGINAL VUPIICS code (vpx/parts/ramp_fisica.cpp: Ramp::PhysicSetup, which asks
// Ramp::GetRampVertex for the outline) from the ramp as our editor/table describes it, WITHOUT a game running: the
// same shapes the VUPIICS bake writes in «urti_tutti». The physics profile of the table (VPX PhysicProfile: 10.8 or
// 10.9) is the one the ramp's walls are built for.
struct DatiRampa {
	struct Punto { float x = 0.f, y = 0.f, z = 0.f; bool smooth = false; };
	struct MaterialeRampa { float elasticita = 0.f, calo = 0.f, attrito = 0.f, dispersione_gradi = 0.f; };
	std::vector<Punto> punti;
	std::vector<std::pair<std::string, MaterialeRampa>> materiali; // table materials by name (PinTable::GetMaterial)
	std::string material, physics_material;
	bool overwrite_physics = false;
	float elasticita = 0.3f, attrito = 0.3f, dispersione_gradi = 0.f; // dispersione in DEGREES (as VPX part)
	float threshold = 2.f;
	float height_bottom = 0.f, height_top = 50.f;
	float width_bottom = 75.f, width_top = 60.f;
	float left_wall_height = 62.f, right_wall_height = 62.f;
	float wire_diameter = 6.f, wire_distance_x = 38.f, wire_distance_y = 88.f;
	int type = 0; // RampType of the table format (0 flat, 1 four wire, 2 two wire, 3 three wire left, 4 right, 5 one wire)
	bool collidable = true, hit_event = false;
	bool playfield = true;   // reference space is the playfield (VPX: non-playfield ramps have no gameplay colliders)
	bool profilo_109 = false; // physics profile of the table (VPX PhysicProfile::V10_9, else V10_8)
};
std::vector<FormaUrto> forme_rampa(const DatiRampa &d);

// RUBBER hit shapes built by the ORIGINAL VUPIICS code (vpx/parts/rubber_fisica.cpp: Rubber::PhysicSetup, which
// builds the mesh with Rubber::GenerateMesh(6, true), places it with Rubber::UpdateRubber and creates the
// triangles, edges and vertices of the hit shape) from the rubber as our editor/table describes it, WITHOUT a game
// running: the same shapes the VUPIICS bake writes in «urti_tutti». The physics profile of the table (VPX
// PhysicProfile: 10.8 or 10.9) is the one the hit triangles are built for (it sets their normals and what counts
// as degenerate).
struct DatiGomma {
	struct Punto { float x = 0.f, y = 0.f, z = 0.f; bool smooth = false; };
	struct MaterialeGomma { float elasticita = 0.f, calo = 0.f, attrito = 0.f, dispersione_gradi = 0.f; };
	std::vector<Punto> punti;
	std::vector<std::pair<std::string, MaterialeGomma>> materiali; // table materials by name (PinTable::GetMaterial)
	std::string material, physics_material;
	bool overwrite_physics = false;
	float elasticita = 0.3f, calo = 0.f, attrito = 0.1f, dispersione_gradi = 0.f; // dispersione in DEGREES (as VPX part)
	float height = 0.f, hit_height = 0.f; // m_height (display) and m_hitHeight (the height the hit shape is built at)
	int thickness = 2;
	float rot_x = 0.f, rot_y = 0.f, rot_z = 0.f; // degrees
	bool static_rendering = false;
	bool collidable = true, hit_event = false;
	bool playfield = true;     // reference space is the playfield (VPX: non-playfield rubbers have no gameplay colliders)
	bool profilo_109 = false;  // physics profile of the table (VPX PhysicProfile::V10_9, else V10_8)
};
std::vector<FormaUrto> forme_gomma(const DatiGomma &d);

// PRIMITIVE hit shapes built by the ORIGINAL VUPIICS code (vpx/parts/primitive_fisica.cpp: Primitive::PhysicSetup,
// which builds the transform matrix with RecalculateMatrices, transforms the mesh vertices with TransformVertices,
// reduces the mesh when collision_reduction_factor asks for it and creates a HitTriangle, its unique edges
// (HitLine3D) and a HitPoint for every vertex) from the primitive as our editor/table describes it, WITHOUT a game
// running: the same shapes the VUPIICS bake writes in «urti_tutti». A mesh primitive («use_mesh») carries its
// vertices and indices already converted to VPX units and axes (x, y, z per vertex, winding reversed as VUPIICS
// Mesh::LoadGLB does); a primitive with «sides» builds its vertices with CalculateBuiltinOriginal. A toy primitive
// (m_toy) or one outside the playfield reference space contributes no shapes, as in VUPIICS.
struct DatiPrimitiva {
	struct MaterialePrimitiva { float elasticita = 0.f, calo = 0.f, attrito = 0.f, dispersione_gradi = 0.f; };
	std::vector<std::pair<std::string, MaterialePrimitiva>> materiali; // table materials by name (PinTable::GetMaterial)
	std::string nome; // the part name (VUPIICS Primitive::IsPlayfield tests «playfield_mesh»)
	std::string physics_material;
	bool overwrite_physics = false;
	float elasticita = 0.3f, calo = 0.5f, attrito = 0.3f, dispersione_gradi = 0.f; // dispersione in DEGREES (as VPX part)
	float threshold = 2.f;
	bool collidable = true, hit_event = false, toy = false, draw_textures_inside = false;
	bool playfield = true;     // reference space is the playfield (VPX: non-playfield parts have no gameplay colliders)
	bool profilo_109 = false;  // physics profile of the table (VPX PhysicProfile::V10_9, else V10_8)
	int sides = 4;             // m_d.m_Sides (clamped 3..100 as VPX loading does)
	bool use_mesh = false;     // m_d.m_use3DMesh
	float position[3] = {0.f, 0.f, 0.f};
	float size[3] = {1.f, 1.f, 1.f};
	float rot1[3] = {0.f, 0.f, 0.f};  // m_aRotAndTra[0..2], degrees
	float trans[3] = {0.f, 0.f, 0.f}; // m_aRotAndTra[3..5]
	float rot2[3] = {0.f, 0.f, 0.f};  // m_aRotAndTra[6..8], degrees
	float collision_reduction_factor = 0.f;
	// mesh of a «use_mesh» primitive: 3 floats per vertex (VPX units, as VUPIICS Mesh::LoadGLB gives them), and the
	// indices with the winding reversed as Mesh::LoadGLB does
	std::vector<float> vertici;
	std::vector<unsigned int> indici;
	// playfield material of the table: only read when the part is the playfield mesh (IsPlayfield), as in VUPIICS
	float piano_attrito = 0.025f, piano_elasticita = 0.2f, piano_calda = 0.f, piano_dispersione_gradi = 0.f;
};
std::vector<FormaUrto> forme_primitiva(const DatiPrimitiva &d);

// PHYSICS SETTINGS OF THE TABLE as VUPIICS computes them (F3, 2026-12-16), WITHOUT a game running: the slope
// (core/player.cpp:654-656, lerp of the two tilt angles by the table difficulty), the gravity strength, the gravity
// vector (PhysicsEngine::SetGravity, the ORIGINAL engine code) and the playfield material (PhysicsEngine.cpp:314-317,
// the same values Export2D.cpp:6077-6078 writes in the bake's «fisica.piano»). The input carries the table fields with
// the names of the VUPIICS table JSON (utils/JSONSerializer.cpp: «angle_tilt_min», «angle_tilt_max», «difficulty»,
// «gravity», «friction», «elasticity», «elasticity_falloff», «scatter», «override_physics»). The override-physics set
// (VUPIICS core/player.cpp:526-538 reads it from the player settings; the table JSON of VUPIICS has no such fields)
// is passed with its own names: «override_min_slope», «override_max_slope», «override_gravity_constant»,
// «override_contact_friction», «override_elasticity», «override_elasticity_falloff», «override_scatter_angle».
struct DatiTavolo {
	// the members of the VUPIICS PinTable the two lines above read; the defaults are the VPX ones of a new table
	// (physics/physconst.h: DEFAULT_TABLE_* and GRAVITYCONST = 1.81751, 0.97 * it = the table gravity of VPX)
	// PinTable code member defaults (pintable.cpp 3786-3787): 4.5/6 degrees. Note: the NEW TABLE template of VUPIICS
	// (src/assets/blankTable.vpz/table.json) has 5/10 degrees; the drawn tables of the editor use the template values
	// (TraduciEditor.tavola_fisica_vpx), this struct keeps the code defaults for a bare PinTable.
	float angle_tilt_min = 4.5f, angle_tilt_max = 6.f; // degrees (pintable.h defaults)
	float difficulty = 0.2f;                           // m_globalDifficulty
	float gravity = 0.97f * 1.81751f;                  // m_Gravity (VPU/VPT²)
	float friction = 0.075f, elasticity = 0.25f;       // DEFAULT_TABLE_CONTACTFRICTION, DEFAULT_TABLE_ELASTICITY
	float elasticity_falloff = 0.f, scatter = 0.f;     // table scatter in DEGREES
	int override_physics = 0; // 0 = the table values; 1..n = override set (as VUPIICS m_overridePhysics)
	float override_min_slope = 6.f, override_max_slope = 6.f, override_gravity_constant = 0.97f * 1.81751f;
	float override_contact_friction = 0.075f, override_elasticity = 0.25f; // dati/predefiniti_vpx.json: DEFAULT_TABLE_ELASTICITY 0.25
	float override_elasticity_falloff = 0.f, override_scatter_angle = 0.f; // degrees
	// E12 (20/12/2026): m_defaultScatter, nudge time and physics max loops of the table (pintable.h 708-717);
	// default_scatter is in DEGREES, the override set contact scatter angle is DEGREE 0.5 (DEFAULT_TABLE_SCATTERANGLE)
	float default_scatter = 0.f;
	float override_contact_scatter_angle = 0.5f;
	float nudge_time = 5.f;
	int physics_max_loops = -1; // -1 = 0xFFFFFFFF = off (VUPIICS Settings Player_PhysicsMaxLoops default)
};
struct FisicaTavolo {
	float pendenza_gradi = 0.f;         // playfield slope in degrees
	float gravita_forza = 0.f;          // gravity strength (VPU/VPT²)
	float gravita[3] = {0.f, 0.f, 0.f}; // PhysicsEngine::SetGravity(pendenza_gradi, gravita_forza)
	float attrito = 0.f, elasticita = 0.f, caduta_elasticita = 0.f, dispersione_gradi = 0.f; // playfield material
	// E12 (20/12/2026): difficulty and hard scatter in use (core/player.cpp:526-540: with an override-physics set the
	// hard scatter is the set contact scatter angle, else the table default scatter), all degrees
	float difficolta = 0.f;
	float dispersione_dura_gradi = 0.f;
};
FisicaTavolo fisica_tavolo(const DatiTavolo &d);

// G2c (18/12/2026): one frame of the visual animations, as VPX Player::PrepareFrame (core/player.cpp 2769-2777):
// calls UpdateAnimation(ms) of every bumper and trigger part, only when ms > 0.
void anima_fotogramma(Mondo *m, float ms);
// live state of a bumper: out = [ring offset (BumperHitCircle::m_bumperanim_ringAnimOffset), m_rotx, m_roty];
// false if part is not a bumper (the outputs are not touched). 0 for the ring if the bumper has no hit circle.
bool anim_bumper(const Mondo *m, int parte, float out[3]);
// live offset of a trigger (Trigger::m_animHeightOffset), as Trigger::GetAnimOffset; false if part is not a trigger.
bool anim_trigger(const Mondo *m, int parte, float &out);
// advances n physics steps of 1 ms (PhysicsEngine::UpdatePhysics, one step per call)
void avanza_ms(Mondo *m, int n);
uint32_t tempo_ms(const Mondo *m);
uint64_t giri(const Mondo *m);      // statistics: 1 ms physics steps executed
int quanti(const Mondo *m);         // colliders
// the static quadtree of the engine, in its own (built) order: [type, left, top, zlow, right, bottom, zhigh] per collider
std::vector<float> albero(const Mondo *m);

} // namespace mondo_vpx
