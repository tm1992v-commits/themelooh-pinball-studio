// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - MotoreVPX: the whole VPX physics engine in C++ (GDExtension), 2026-11-29, plan «MONDO C++».
// Godot face of the world in vpx_originale/ponte/mondo_vpx.cpp, where every collider, the ball, the flipper and
// the kd-tree are the ORIGINAL Visual Pinball X classes (https://github.com/vpinball/vpinball, GPLv3+, compiled
// unchanged) and the 1 ms cycle follows VPX PhysicsEngine.cpp. Used by FisicaVPX (motore_vpx/fisica_vpx.gd) when
// EVERY part of the table is supported here; otherwise the GDScript engine runs alone (never half and half).
// Our own code, GPL-3.0-or-later.
#pragma once

#include "script_vbs.h"
#include "luci_godot.h"

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/char_string.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <cstdint>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace mondo_vpx { struct Mondo; }

namespace godot {

class MotoreVPX : public RefCounted {
	GDCLASS(MotoreVPX, RefCounted)

	mondo_vpx::Mondo *mondo = nullptr;
	Ref<MotoreVPX> motore_fisica;   // V2: physics object whose world feeds the fast reads
	void *script = nullptr;      // VBScript engine of this object (script_vbs.h), created on first use
	Callable chiamata;           // events: chiamata.call(parte, dispid, palla, valore)
	Callable risposta;           // script piece members: risposta.call(parte, membro, modo, args) -> [ok, valore]
	CharString testo_risposta;   // keeps a text result alive while the bridge copies it into a BSTR
	int girati = 0;

	// V1: fast answers to the script's frequent reads, kept in C++ (same values as the GDScript path).
	struct UltimoValore {
		int tipo = 0;
		double numero = 0.0;
		std::string testo;
	};
	struct Raccolta {
		std::string tipo;
		std::vector<int> parti;
	};
	struct SoloMemoria {
		std::string tipo;
		std::unordered_map<std::string, UltimoValore> ultimi;
	};
	struct ScritturaAttesa {
		int parte = 0;
		std::string membro;
		UltimoValore valore;
	};
	bool rinvia_scritture = false;
	Callable richiamo_scritture;
	std::vector<ScritturaAttesa> scritture_attesa;
	std::unordered_map<int, std::unordered_map<std::string, size_t>> attesa_indice;
	std::unordered_map<int, int> bersagli_parti;
	std::unordered_map<int, SoloMemoria> solo_uservalue;
	// F8: live lights (LuciVPX): GetInPlayStateBool answered here. parte -> id in luci_vive
	Ref<LuciVPX> luci_vive;
	std::unordered_map<int, int> luci_vive_id;
	bool luci_dirette = false;  // F21
	// F11: script voices already playing (PlaySound with usesame=1, restart=0): volume/pan/pitch updated here.
	struct VoceViva { uint64_t player = 0; uint64_t panner = 0; double vol = 0, pan = 0, freq = 0; };
	std::unordered_map<std::string, VoceViva> voci_vive;
	double voci_volume = 1.0;
	Ref<RandomNumberGenerator> voci_caso;
	struct PalettaParti {
		std::string tipo;
		int indice = 0;
	};
	struct PallaVeloce {
		int parte = 0;
		int id_mondo = 0;
		int id_script = 0;
	};
	bool veloci_consentite = false;
	bool letture_attive = false;
	bool specchi_sporchi = false;
	bool palle_scrivibili = false;  // F19
	bool timer_scrivibili = false;  // F20
	Dictionary giro_timer;          // F20: same Dictionary as _timer in GDScript, only during the ms loop
	Array giro_cambi_timer;         // F20: same Array as _changed_timer
	std::unordered_set<int> parti_timer;  // F20: pieces of type Timer (they also answer to Enabled/Interval)
	// F9: the per-millisecond loop (script timers, then 1 ms of physics) in C++; see script_giro().
	struct SubTimer { CharString nome; String nome_gd; bool con_indice = false; int indice = 0; int64_t volte = 0; };
	std::unordered_map<int, std::vector<SubTimer>> giro_sub;
	MotoreVPX *giro_di = nullptr;   // on the physics object: the script object that is running the loop
	Object *giro_ponte = nullptr;   // on the script object: script_tavolo_vpx.gd
	bool giro_fisica = false;       // in the physics half of the millisecond
	bool giro_ferma = false;        // GDScript has to finish this millisecond
	bool giro_evento = false;       // the physics called an event in this millisecond
	bool giro_ora_detta = false;    // GDScript already knows the time of this millisecond
	int giro_ms = 0;                // ms of the current step
	int giro_fatti = 0;             // ms completed in this call
	// F14: a collision does not stop the millisecond loop any more.
	bool giro_urti_dentro = false;   // the caller asked to keep going through physics events
	bool giro_rinvia_prima = false;  // rinvia_scritture to put back when the ms closes here
	void giro_di_ora();
	std::unordered_map<int, Raccolta> raccolte;
	std::unordered_map<int, SoloMemoria> solo_memoria;
	std::unordered_map<int, PalettaParti> palette_parti;
	std::unordered_set<std::string> suoni_mancanti;
	// F1: values read by the script from lights/flashers/primitives, remembered for fast answers.
	struct ValoreNoto { int tipo = 0; double numero = 0.0; std::string testo; };
	std::unordered_map<int, std::unordered_map<std::string, ValoreNoto>> valori_noti;
	int ora_ms = -1;
	std::vector<PallaVeloce> palle_veloci;
	int palla_attiva_parte = -1;     // F14: ActiveBall part, answered by risposta_veloce()
	std::unordered_map<std::string, int64_t> uso_veloce;
	// F7: repeated calls to the table board (FlexDMD): remembered answers, given back from C++.
	std::unordered_map<int, std::unordered_map<std::string, ValoreNoto>> chiamate_note; // by part
	std::unordered_set<int> parti_tabellone;
	std::string chiave_veloce;
	// F12: last numbers handed to GDScript for movable parts, targets and kickers: specchi_cambiati() returns only what changed.
	std::unordered_map<int, std::vector<float>> visti_mobili, visti_bersagli;
	std::unordered_map<int, std::pair<int, int>> visti_buche;
	int risposta_veloce(int parte, const char *membro, int modo, int nargs, const sv_valore *args, sv_valore *risultato);

	void *motore_script();

	static void evento(void *utente, int parte, int dispid, int palla, float valore);
	static int chiamata_pezzi(void *utente, int parte, const char *membro, int modo, int nargs, const sv_valore *args,
		sv_valore *risultato);

public:
	// hit shapes of a WALL (Surface) built by the ORIGINAL VUPIICS code (motore_cpp/vpx_originale/vpx/parts/
	// surface_fisica.cpp), in the exact fields of the VUPIICS bake «urti_tutti». Pure function, no engine needed:
	// same input -> same shapes. See tools/confronta_forme_vupiics.gd.
	static Array forme_muro(const Dictionary &dati);
	// hit shapes of a RAMP built by the ORIGINAL VUPIICS code (motore_cpp/vpx_originale/vpx/parts/ramp_fisica.cpp),
	// same fields as forme_muro. Pure function, no engine needed. See tools/confronta_forme_vupiics.gd.
	static Array forme_rampa(const Dictionary &dati);
	// hit shapes of a RUBBER built by the ORIGINAL VUPIICS code (motore_cpp/vpx_originale/vpx/parts/rubber_fisica.cpp),
	// same fields as forme_muro. Pure function, no engine needed. See tools/confronta_forme_vupiics.gd.
	static Array forme_gomma(const Dictionary &dati);
	// hit shapes of a PRIMITIVE built by the ORIGINAL VUPIICS code (motore_cpp/vpx_originale/vpx/parts/
	// primitive_fisica.cpp), same fields as forme_muro. Pure function, no engine needed.
	static Array forme_primitiva(const Dictionary &dati);
	// PHYSICS SETTINGS OF THE TABLE computed by the ORIGINAL VUPIICS code, from the table fields with the names of
	// the VUPIICS table JSON (angle_tilt_min, angle_tilt_max, difficulty, gravity, friction, elasticity,
	// elasticity_falloff, scatter, override_physics and the override fields override_min_slope, override_max_slope,
	// override_gravity_constant, override_contact_friction, override_elasticity, override_elasticity_falloff,
	// override_scatter_angle). Returns the same fields and names as the bake's «fisica»: pendenza_gradi,
	// gravita_forza, gravita [x, y, z] (PhysicsEngine::SetGravity) and piano { attrito, elasticita,
	// caduta_elasticita, dispersione_gradi }. Pure function, no engine needed: same table -> same numbers.
	static Dictionary fisica_tavolo(const Dictionary &dati);

protected:
	static void _bind_methods();

public:
	MotoreVPX();
	~MotoreVPX();

	void inizia(bool p109);
	void imposta_eventi(const Callable &c);
	// pendenza_gradi and gravita_forza: the slope (degrees) and the gravity strength (VPU/VPT²) the bake carries
	// (editor2d.json -> fisica); they go straight to PhysicsEngine::SetGravity as VUPIICS does. ha_pendenza_forza =
	// false ONLY for old bakes without them: gravita (the gravity vector) is then all we have, and the slope and
	// strength are rebuilt from it (1 ulp away from VUPIICS, see mondo_vpx.h).
	void imposta_tavolo(Vector3 gravita, double pendenza_gradi, double gravita_forza, bool ha_pendenza_forza, double difficolta,
		double dispersione_dura, bool piano_implicito, double nudge_time, int physics_max_loops, bool override_physics_flipper);
	// E12 (20/12/2026): values really in use by the world (tests/tools); fields documented in ponte/mondo_vpx.h.
	PackedFloat32Array stato_tavolo() const;
	PackedFloat32Array leggi_collider(int id) const;
	PackedFloat32Array leggi_buca_proprieta(int i) const;
	PackedFloat32Array leggi_bersaglio_proprieta(int i) const;
	PackedFloat32Array leggi_mobile_proprieta(int i) const;
	// rigid one-way segment of a gate built by the ORIGINAL 10.9 rules (out = [v1.x, v1.y, v2.x, v2.y]; empty if not)
	static PackedFloat32Array cancello_muro_10_9(double lunghezza, double rotazione_gradi, double angolo_min_rad, int tipo);
	// gravity vector of the ORIGINAL engine of the built world (PhysicsEngine::GetGravity): empty if not prepared.
	// Used to check a world built from a bake against the bake's «fisica.gravita» bit for bit.
	PackedFloat32Array gravita_mondo() const;
	void imposta_seme(int64_t seme);
	int64_t stato_seme() const;
	void piano(Vector3 n, double d, PackedFloat32Array mat);
	void vetro(Vector3 n, double d, PackedFloat32Array mat);
	void bordi_tavolo(PackedFloat32Array b);
	void limite_velocita(double massimo, int ogni_ms);
	int parte(int genere);
	void dati_bumper(int p, double forza, double soglia, bool evento);
	// G2c (18/12/2026): animation data of bumper and trigger parts (VUPIICS bumper.cpp UpdateAnimation/UpdateSkirt,
	// trigger.cpp UpdateAnimation): read by Play2D (anello_bumper, gonna_bumper, scostamento_trigger).
	void dati_bumper_anim(int p, double x, double y, double height_scale, double ring_speed, double ring_drop_offset, bool enable_skirt_animation);
	void dati_trigger(int p, double radius, int shape, double anim_speed);
	// One frame of the visual animations with the ms passed since the previous frame (as VPX Player::PrepareFrame,
	// core/player.cpp 2769-2777: only when ms > 0): UpdateAnimation of every bumper and trigger.
	void anima_fotogramma(double ms);
	// Live animation state: bumper -> [ring offset, m_rotx, m_roty] (empty if not a bumper);
	// trigger -> m_animHeightOffset (NAN if not a trigger).
	PackedFloat32Array anim_bumper(int p) const;
	double anim_trigger(int p) const;
	// G5c (18/12/2026): the same live animation state for a list of part ids in ONE call (3 floats per id for the
	// bumpers, 1 per id for the triggers: Play2DFonteTPS.istantanea_play2d builds the live snapshot of the frame).
	PackedFloat32Array anim_bumper_pids(const PackedInt32Array &pids) const;
	PackedFloat32Array anim_trigger_pids(const PackedInt32Array &pids) const;
	void dati_fionda(int p, double soglia);
	int linea(int p, int tipo, Vector2 v1, Vector2 v2, double zl, double zh, bool end_tol, PackedFloat32Array mat);
	int fionda(int p, Vector2 v1, Vector2 v2, double zl, double zh, double forza, PackedFloat32Array mat);
	int cerchio(int p, int tipo, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat);
	int bumper(int p, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat);
	int linea_z(int p, int tipo, Vector2 xy, double zl, double zh, PackedFloat32Array mat);
	int punto(int p, int tipo, Vector3 q, PackedFloat32Array mat);
	int linea_3d(int p, int tipo, Vector3 a, Vector3 b, PackedFloat32Array mat);
	int triangolo(int p, int tipo, Vector3 a, Vector3 b, Vector3 c, Vector3 atteso, PackedFloat32Array mat);
	int poligono(int p, int tipo, PackedVector3Array pts, Vector3 atteso, PackedFloat32Array mat);
	int sensore_linea(int p, Vector2 v1, Vector2 v2, double zl, double zh, PackedFloat32Array mat);
	int sensore_cerchio(int p, Vector2 c, double r, double zl, double zh, PackedFloat32Array mat);
	int paletta(int p, PackedFloat32Array dati, bool attiva);
	void premi(int i, bool su);
	// P1f: script write/read of a flipper property as VUPIICS Flipper::put_/get_ (mondo_vpx::imposta_paletta).
	// imposta_paletta returns false if the name is not a flipper property; leggi_paletta_proprieta returns NAN then.
	bool imposta_paletta(int i, const String &chiave, double valore);
	bool imposta_molla(int i, const String &chiave, double valore);
	double leggi_paletta_proprieta(int i, const String &chiave) const;
	PackedFloat32Array stato_paletta(int i) const;
	void scrivi_paletta(int i, double angolo, double velocita, double momento);
	int spinner(int p, PackedFloat32Array dati, PackedFloat32Array mat);
	int cancello(int p, PackedFloat32Array dati, int muro, PackedFloat32Array mat);
	void muro_cancello(int cancello, int muro);
	int molla(int p, PackedFloat32Array dati, PackedFloat32Array mat);
	PackedFloat32Array stato_mobile(int i) const;
	void scrivi_mobile(int i, PackedFloat32Array v);
	void apri_cancello(int i, bool v);
	void tira_molla(int i);
	void lascia_molla(int i);
	int buca(int p, PackedFloat32Array dati, PackedFloat32Array mat);
	int buca_crea_palla(int i, double raggio, double massa);
	void buca_calcia(int i, double angolo, double velocita, double inclinazione, Vector3 spost);
	int buca_distruggi_palla(int i);
	PackedInt32Array buca_stato(int i) const;
	int bersaglio(int p, PackedFloat32Array dati);
	void bersaglio_giu(int i, bool v);
	PackedFloat32Array stato_bersaglio(int i) const;
	void scrivi_bersaglio(int i, PackedFloat32Array v);
	// F12: one call gives only the changed movable parts, targets and kickers: pairs [kind (0 part, 1 target, 2 kicker), position in list].
	PackedInt32Array specchi_cambiati(const PackedInt32Array &mobili, const PackedInt32Array &bersagli, const PackedInt32Array &buche);
	void specchi_dimentica();
	void prepara();
	int nuova_palla(Vector3 pos, Vector3 vel, double raggio, double massa);
	void togli_palla(int id);
	PackedFloat32Array leggi_palla(int id) const;
	void scrivi_palla(int id, Vector3 pos, Vector3 vel, Vector3 angmom, bool presa);
	void solido(int p, bool v);
	void avanza_ms(int n);
	int tempo_ms() const;
	int64_t giri() const;
	int quanti() const;
	PackedFloat32Array albero() const;
	int triangoli_girati() const { return girati; }
	// VBScript engine (libwinevbs of VUPIICS, loaded at runtime with dlopen; see vpx_originale/ponte/script_vbs.h).
	// All strings are UTF-8. On platforms where the library cannot be loaded these answer false / empty.
	bool script_carica(const String &percorso);
	bool script_esegui(const String &testo);
	String script_valuta(const String &espressione);
	// TPS (E14b, 20/12/2026): orologio del motore di script per Randomize (VBScript semina Rnd con GetTickCount): i ms
	// del GIOCO, così la sequenza casuale è la stessa a ogni giro; -1 ridà l'orologio del PC. true se applicato.
	bool script_orologio_gioco(int ms);
	// Table pieces visible to the script: add them BEFORE running the table script.
	// classe = class name (coclass of the VUPIICS IDL, e.g. "Flasher") returned by VBScript TypeName(); empty = none.
	bool script_aggiungi_pezzo(const String &nome, int parte, const String &classe = String());
	// Global object (SCRIPTITEM_GLOBALMEMBERS): its members are called without prefix (PlaySound, GameTime...).
	bool script_aggiungi_globale(const String &nome, int parte, const String &classe = String());
	// Class name of a part created at runtime (balls): TypeName() of the script object it becomes.
	bool script_imposta_classe(int parte, const String &classe);
	// Callback for every piece member: returns [true, valore] if the member exists, [false] if not.
	void script_imposta_chiamata(const Callable &c);
	// V1: fast script answers in C++ (all opt-in; nobody calls them -> nothing changes).
	void script_consenti_veloci(bool si);
	void script_azzera_veloci();
	void script_raccolta_veloce(int parte, const String &tipo, const PackedInt32Array &parti);
	void script_solo_memoria(int parte, const String &tipo);
	void script_paletta_veloce(int parte, const String &tipo, int indice);
	void script_suono_mancante(const String &nome_minuscolo);
	void script_suono_acceso(const String &nome_minuscolo);
	// F11: live script voices (PlaySound usesame=1, restart=0): remember player/panner and update them in C++.
	void script_voce_viva(const String &nome_minuscolo, Object *player, Object *panner, double vol, double pan, double freq, double volume_tavolo, const Ref<RandomNumberGenerator> &caso);
	void script_voce_persa(const String &nome_minuscolo);
	void script_voci_perse();
	void script_ricorda(int parte, const String &membro_minuscolo, const Variant &valore);
	void script_dimentica(int parte, const String &membro_minuscolo);
	void script_ricorda_chiamata(int parte, const String &membro_minuscolo, int modo, const Array &args, const Variant &risultato);
	void script_dimentica_chiamate();
	void script_dimentica_chiamate_di(int parte);
	void script_rinvia_scritture(bool si);
	Array script_scritture_attesa();
	void script_richiamo_scritture(const Callable &c);
	void script_bersaglio_veloce(int parte, int id_mondo);
	void script_solo_uservalue(int parte, const String &tipo);
	void script_luci_vive(const Ref<LuciVPX> &luci, const PackedInt32Array &coppie);
	void script_luci_dirette(bool si);
	void script_ora(int ms);
	void script_letture_veloci(bool attive, Object *fisica, const PackedInt32Array &palle);
	void script_specchi_sporchi();
	void script_palle_scrivibili(bool si);
	void script_timer_scrivibili(bool si);
	void script_parti_timer(const PackedInt32Array &parti);
	int script_giro(Object *fisica, int n, const Array &attivi, const Dictionary &timer, const Array &cambi, Object *ponte, bool orologio, bool urti_dentro, bool cambi_dentro);
	void script_giro_ferma();
	void script_giro_azzera();
	void script_palla_attiva(int parte);
	Dictionary script_uso_veloce() const;
	bool script_chiama(const String &sub);
	// Event with arguments (script order). False without error if the Sub does not exist.
	bool script_chiama_args(const String &sub, const Array &args);
	PackedStringArray script_uscita();
	String script_errore();
	bool script_disponibile();
	void scossa(double angolo, double forza); // Nudge of the table script
};

} // namespace godot
