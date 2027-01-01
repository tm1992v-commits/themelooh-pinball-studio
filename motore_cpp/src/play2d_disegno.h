// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - Play2DDisegnoCpp: the Play2D drawing in C++ (step G5c of PIANO_GRAFICA_COME_PLAY2D.md).
// Copied from VUPIICS src/renderer/Play2D.cpp (GPLv3+): Render 4034-4198, DrawRestLayer 2685-2693, DrawPezziOrdinati
// 2640-2677, DrawParts 2369-2475, DrawMovedSprite 2288-2337, DrawMovedFrame 2719-2743, DrawFrame 2523-2528,
// DrawQuad 1449-1477, ScriptPartFrame 2532-2628, FlipperAboveBall 2086-2099, PartState 2104-2121, StatePartOverBall
// 2126-2183, ProjectBall 594-630, PezzoTrasparente 2200-2208, ProfonditaPunto 2213-2218, ProfonditaPezzo 2278-2284,
// BumperPoseDistance 2351-2362, DrawLightsPass 2821-3065, DrawFlashers 3165-3320, FlasherOpacity 3100-3110,
// FlasherAlphaFull 3117-3125, FlasherFullOpacity 3130-3136, DrawBakedSprite 3139-3163, TableHeightAt 3070-3091,
// ProiettaBakePixel 2698-2710, and parts/flasher.cpp GetPlay2DQuad 960-976 and RenderSetup 906-926.
// The static data of the bake is passed once (configura); the live state of every frame arrives in ONE call as packed
// arrays (comandi). No drawing here: comandi() returns the same command list as Play2DVista.comandi_gdscript (the
// GDScript translation, which stays as reference and fallback when this class is missing).
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <array>
#include <cstdint>
#include <map>
#include <set>
#include <string>
#include <unordered_map>
#include <vector>

namespace godot {

class Play2DDisegnoCpp : public RefCounted {
	GDCLASS(Play2DDisegnoCpp, RefCounted)

	enum Kind {
		K_ALTRO = 0, K_RIPOSO, K_PALLA, K_FLIPPER, K_SPINNER, K_CANCELLO, K_BUMPER, K_BERSAGLIO, K_TRIGGER,
		K_LANCIATORE, K_LUCE, K_LUCE_ALONE, K_FLASHER, K_FLASHER_ALONE, K_SCRIPT, K_SCRIPT_ROT, K_SCRIPT_IMG, K_REGISTRO
	};

	struct Frame {
		double valore = 0, x = 0, y = 0, w = 0, h = 0, u0 = 0, v0 = 0, u1 = 0, v1 = 0;
		double anello = 0, gonna_rotx = 0, gonna_roty = 0;
		int pagina = 0, posa = 0, colore = -1;
		double intensita_cotta = -1;
		int modo = 0; // Play2D.cpp:1205-1206 Frame::mode: 0 none, 1 rotate, 2 squeeze
		double px = 0, py = 0, sense = 1, ax = 1, ay = 0, smin = 0.02;
		bool haBagliore = false;
		int bagPagina = -1;
		double bagU0 = 0, bagV0 = 0, bagU1 = 1, bagV1 = 1, bagW = 0, bagH = 0;
		bool bagPremoltiplicato = false;
	};

	struct CampoReg {
		bool angolo = false;
		double passo = 1;
		std::vector<double> valori;
	};

	struct Parte {
		std::string nome, nomeLower;
		Kind kind = K_ALTRO;
		bool conPaletta = false, mostraNascondi = true, mobile = false, tinge = false;
		double rifX = 0, rifY = 0, rifZ = 0;
		std::vector<std::string> immaginiLower;
		std::vector<Frame> frames;
		// static table data (computed once in GDScript with the same cached functions as Play2DScelte)
		double profondita = 0;
		bool trasparente = false;
		double bumperLimit = 1, bumperTilt = 1;
		int tipoState = 0; // 1 bumper, 2 hittarget, 3 trigger, 4 plunger
		bool haSopra = false;
		double qx0 = 0, qy0 = 0, qx1 = 0, qy1 = 0, da = 0;
		double flipCx = 0, flipCy = 0, flipQuota = 0;
		int luceUidx = -1;
		bool conRot = false; // a script part that also has script_rot/script_img/registro (Play2D.cpp 2539-2542)
		std::vector<CampoReg> campi;
		int regStart = 0; // offset in the live registro values array of the snapshot
	};

	struct Flasher {
		std::string nome;
		bool haPunti = false;
		double pts[4][2] = {};
		double centro[2] = {};
		double bordiW = 0, bordiH = 0;
	};

	struct Pezzo {
		int parte = 0;
		const Frame *f = nullptr;
		double valore = 0;
		double profondita = 0;
		bool trasparente = false;
	};

	// Only the parts with frames (s_parts of Play2D.cpp:1257, in the order of the bake)
	std::vector<Parte> parti;
	std::vector<Flasher> flashers;
	std::map<std::string, std::pair<int, int>> flaCotti; // name -> [s_parts index core, alone]
	std::set<std::string> flaScript; // s_scriptCotti (Play2D.cpp:1320-1322)
	Array posaDisegnata; // shared with Play2DScelte._posa_disegnata (isteresi delle pose, Play2D.cpp 2588-2597)

	double bakedW = 1, bakedH = 1;
	bool haVP = false;
	double vp[16] = {}, invVP[16] = {}, cam[3] = {};
	double zNear = -1;
	PackedFloat32Array distanza;
	bool haDistanza = false;
	double sogliaSopra = 60;
	int nAtlas = 0;
	std::vector<uint8_t> pagineOk;
	bool haFondo = false, haSopra = false, haPalla = false;
	bool configurato = false;

	// F4: a_lotti groups consecutive quads with the same fusion and page into one "lotto" command (see usa_lotti).
	// Off by default, so comandi() still returns one Dictionary per quad for the tests and the editor.
	struct Lotto {
		bool aperto = false;
		const char *fusione = nullptr;
		int paginaTipo = 0; // 0 = number, 1 = text
		int paginaInt = 0;
		std::string paginaTesto;
		std::vector<Vector2> punti, uv;
		std::vector<Color> colori;
	};
	Lotto lotto;
	bool a_lotti = false;

	// F6: lit-cell grid of an atlas page (8x8 pixel cells) and the lit pieces of a quad region, cached per
	// page + uv rectangle. Only used for fusion add* quads in batches (see appendQuad).
	struct Griglia {
		PackedByteArray dati;
		int w = 0, h = 0, W = 0, H = 0;
	};
	struct PezzoAcceso {
		float a0 = 0, b0 = 0, a1 = 1, b1 = 1;
	};
	std::unordered_map<int, Griglia> griglie;
	std::map<std::array<float, 5>, std::vector<PezzoAcceso>> cachePezzi;
	bool accesi = true;

	// Live state of the frame (pointers into the packed arrays of the snapshot)
	struct Stato {
		int nBall = 0;
		const double *ball = nullptr;
		const double *pf = nullptr; // 6 per part: val_a, val_b, val_c, mobx, moby, mobz
		const uint8_t *pb = nullptr; // 2 per part: shown, has_a
		const int32_t *pi = nullptr; // 2 per part: reg_start, reg_len
		const Array *ps = nullptr; // image string per part (script_img)
		const double *reg = nullptr;
		const double *luci = nullptr; // 7 per unique light: viva, colore, intensita, scala, centro x, y, alone
		const double *fla = nullptr; // 16 per flasher
		const uint8_t *flaB = nullptr; // 2 per flasher: lm_esiste, ha_immagine
		const Array *flaS = nullptr; // image name per flasher
	};

protected:
	static void _bind_methods();

public:
	Play2DDisegnoCpp() = default;
	// Static data of the bake and the table (Play2D.cpp IsReady 1001-1385 side data + the static table values).
	// Returns true when the data are usable.
	bool configura(const Dictionary &cfg);
	// One frame: builds the command list {prima, sopra_palline, dopo} from the live snapshot (arrays of numbers).
	// Same Dictionary format as Play2DVista.comandi_gdscript; "prima" holds fondo, riposo, pezzi, luci, flasher bassi
	// and palette; "sopra_palline" holds DrawParts over the balls (or the "sopra" layer of old bakes); "dopo" holds
	// the high flashers. The ball commands (Play2DPallaCpp) are inserted by GDScript between "prima" and "dopo".
	Dictionary comandi(const Dictionary &stato);
	// F4: true makes comandi() return the quads already grouped in "lotto" commands (see appendQuad/chiudiLotto).
	void usa_lotti(bool si);
	// F6: lit-cell grid of a page (8x8 cells, 1 byte each) and switch (default on) for cutting add* quads to the lit pieces.
	static PackedByteArray griglia_accesa(const PackedByteArray &rgba, int w, int h);
	void imposta_griglia(int pagina, const PackedByteArray &griglia, int w, int h);
	void usa_accesi(bool si);
	// G5d: prepara e disegna in C++ i quad consecutivi con la stessa texture dei comandi [da, a) sul canvas item rid
	// (stesso disegno del ciclo GDScript di Play2DVista._disegna_comandi). Si ferma e restituisce k su flasher_vivo /
	// palla_toppa (li disegna il GDScript); restituisce a quando ha finito.
	static int disegna_quad(const RID &rid, const Array &cmds, int da, int a, const Dictionary &pagine);
	// F13 (01/01/2027): the groups loop of Play2DVista._disegna_comandi in one C++ call (same drawing and order as
	// the GDScript reference). z, material and shader parameters are sent to RenderingServer only when they change.
	// Voices are created on demand through nuova_voce; returns the number of voices used.
	int disegna_gruppi(const Array &cmds, const Array &voci, const Dictionary &materiali, const Dictionary &pagine,
		const Rect2 &visibile, bool salta_invisibili, bool copie_ridotte, const Callable &nuova_voce,
		const Callable &copia_schermo, const Callable &tex_flasher, const Callable &tex_toppa);
	void dimentica_voci();

private:
	// F13: state remembered per voice and per flasher material so unchanged values are not re-sent.
	struct VoceStato {
		RID rid;
		int z;
		RID mat;
	};
	struct ParametriMat {
		Color colore;
		float alfa = 0;
		double m = 0;
		bool ha_colore = false, ha_alfa = false, ha_m = false;
	};
	std::vector<VoceStato> statoVoci;
	std::unordered_map<uint64_t, ParametriMat> parametriMat;
	static bool baglioreNullo(const Dictionary &cmd);
	static Rect2 rettFlasher(const Dictionary &cmd);
	bool disegnaFlasherVivo(const RID &rid, const Dictionary &cmd, ShaderMaterial *mat, const Callable &tex_flasher);
	void disegnaToppa(const RID &rid, const Dictionary &cmd, const Callable &tex_toppa);
	static std::string minuscolo(const String &s);
	static Kind leggiKind(const String &s);
	static Frame leggiFrame(const Dictionary &jf);
	Vector2 clipPixel(double cx, double cy) const;
	bool paginaOk(int pg) const;
	bool proiettaBakePixel(double x, double y, double z, double &px, double &py) const;
	double tableHeightAt(int X, int Y) const;
	void projectBall(double px, double py, double pz, double r, double &cx, double &cy, double &rx) const;
	bool stateOverBall(const Parte &p, const Stato &sv) const;
	bool flipperAboveBall(const Parte &p, const Stato &sv) const;
	double distanzaFrame(const Parte &p, const Frame &f, double value, double ring, double rotx, double roty) const;
	const Frame *scriptPartFrame(Parte &p, int idx, const Stato &sv);
	const Frame *scegliFrame(const Parte &p, double value, double ring, double rotx, double roty) const;
	double valoreStato(const Parte &p, const Stato &sv, int idx) const;
	void disegnaPezziOrdinati(Array &out, const Stato &sv);
	void disegnaParts(Array &out, const char *passo, const Stato &sv, bool overBalls, int flippers, std::vector<Pezzo> *raccolta);
	void disegnaLuci(Array &out, const Stato &sv);
	void disegnaFlashers(Array &out, const Stato &sv, bool overBalls);
	void disegnaRestLayer(Array &out);
	void appendQuad(Array &out, const char *passo, const char *tipo, const Variant &pagina, const Vector2 p[4],
		const Vector2 uv[4], const Color &colore, const char *fusione);
	void chiudiLotto(Array &out);
	void appendDrawQuad(Array &out, const char *passo, const char *tipo, const Variant &pagina, double x0, double y0,
		double x1, double y1, double u0, double v0, double u1, double v1, const Color &colore, const char *fusione);
	void appendFrame(Array &out, const char *passo, const char *tipo, int pagina, const Frame &fr, const Color &colore,
		const char *fusione);
	void appendMovedSprite(Array &out, const char *passo, const char *tipo, const Frame &f, double value);
	bool appendMovedFrame(Array &out, const char *passo, const Parte &p, const Frame &f, const Stato &sv, int idx);
	void appendCommand(Array &out, const String &passo, const String &tipo, const Variant &pagina, const Array &angoli,
		const Array &uv, const Color &colore, const String &fusione, const Dictionary &extra = Dictionary());
	const std::vector<PezzoAcceso> &pezziAccesi(int pagina, float u0, float v0, float u1, float v1);
};

} // namespace godot
