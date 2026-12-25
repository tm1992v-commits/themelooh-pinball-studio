// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - MotoreVPX: the whole VPX physics engine in C++ (GDExtension), 2026-11-29, plan «MONDO C++».
// Godot face of the world in vpx_originale/ponte/mondo_vpx.cpp, where every collider, the ball, the flipper and
// the kd-tree are the ORIGINAL Visual Pinball X classes (https://github.com/vpinball/vpinball, GPLv3+, compiled
// unchanged) and the 1 ms cycle follows VPX PhysicsEngine.cpp. Used by FisicaVPX (motore_vpx/fisica_vpx.gd) when
// EVERY part of the table is supported here; otherwise the GDScript engine runs alone (never half and half).
// Our own code, GPL-3.0-or-later.
#pragma once

#include "script_vbs.h"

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
	std::unordered_map<int, Raccolta> raccolte;
	std::unordered_map<int, SoloMemoria> solo_memoria;
	std::unordered_map<int, PalettaParti> palette_parti;
	std::unordered_set<std::string> suoni_mancanti;
	std::vector<PallaVeloce> palle_veloci;
	std::unordered_map<std::string, int64_t> uso_veloce;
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
	// Class name of a part created at runtime (balls, plugin objects): TypeName() of the script object it becomes.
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
	void script_letture_veloci(bool attive, Object *fisica, const PackedInt32Array &palle);
	void script_specchi_sporchi();
	Dictionary script_uso_veloce() const;
	bool script_chiama(const String &sub);
	// Event with arguments (script order). False without error if the Sub does not exist.
	bool script_chiama_args(const String &sub, const Array &args);
	PackedStringArray script_uscita();
	String script_errore();
	bool script_disponibile();
	// D1c1: plugin host of VUPIICS (MsgPluginManager + FlexDMDPluginLoad). Returns the number of script classes
	// registered by the plugin (0 on platforms without the plugin host).
	int avvia_plugin();
	void imposta_tavolo_plugin(const String &percorso);
	int plugin_classi = 0;
	bool plugin_avviato = false;
	// D1c6: the DMD frame of the default display source (FlexDMD) as VUPIICS reads it; empty if no source.
	// {larghezza, altezza, formato (CTLPI_DISPLAY_FORMAT_xxx), frame_id, dati: PackedByteArray}
	Dictionary dammi_dmd();
	// D1c3: creates a plugin COM object (VUPIICS CreateCOMPluginObject). Empty Dictionary if the class is not
	// registered by a loaded plugin, otherwise {"estraneo": index} (the bridge type 5, a real IDispatch).
	Dictionary crea_plugin(const String &classe);
	void scossa(double angolo, double forza); // Nudge of the table script
	// Q2 (18/12/2026): the ancillary renderer of the Backglass window (B2S plugin), as VUPIICS collects them
	// (Player::OnAuxRendererChanged, core/player.cpp 2941-2981). True if a plugin announced one AND a frame would be
	// asked for it: the game calls rendi_backglass only when this is true.
	bool ha_backglass() const;
	// Q2: draws the Backglass window into an RGBA8 CPU image of the given size, like VUPIICS
	// Renderer::RenderAncillaryWindow (renderer/Renderer.cpp 2239-2330). Dictionary:
	// {reso (bool, the return value of AncillaryRendererDef::Render), cambiato (bool, image differs from the previous
	// call of the same size), larghezza, altezza, dati (PackedByteArray RGBA8, row 0 at the top; only when cambiato,
	// H1: when the image is the same as the previous call the bytes are not copied nor sent)}. Empty if the plugin
	// host is not there or the size is not valid.
	Dictionary rendi_backglass(int larghezza, int altezza);
	std::vector<unsigned char> _backglass_pixel; // H1: buffer riusato da rendi_backglass (nessuna allocazione a ogni fotogramma)
};

} // namespace godot
