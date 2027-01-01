// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - Play2DDisegnoCpp (see play2d_disegno.h): the Play2D drawing in C++, copied from VUPIICS
// src/renderer/Play2D.cpp (GPLv3+). The line numbers next to every block are those of Play2D.cpp (or
// parts/flasher.cpp where written). The static bake data is read once in configura(); the live state of one frame
// arrives as packed arrays in comandi(). Precision: double where Play2D.cpp uses double and where the GDScript
// reference (Play2DVista.comandi_gdscript) computes in double; the results are rounded to Vector2/Vector3 (float32)
// exactly where the GDScript commands are.
#include "play2d_disegno.h"

#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rid.hpp>

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>

using namespace godot;

namespace {
constexpr double PI_GRADI = 3.14159265358979323846;
// Play2D.cpp:2430-2431 / play2d_scelte.gd GIRO_SPINNER: (float)(2.0 * M_PI)
constexpr double GIRO_SPINNER = 6.2831854820251465;
// Play2D.cpp:2588 ISTERESI_POSA
constexpr double ISTERESI_POSA = 0.5;
constexpr double LARGO_NEUTRO = -1e9;

std::string daString(const String &s) {
	return std::string(s.utf8().get_data());
}

// G8 (19/12/2026): COLORREF di VPX (0x00BBGGRR) arrivato come double da PackedFloat64Array. Il cast diretto
// (int)double e' indefinito in C++ quando il valore non entra in int (2^31): su x86 dava 0x80000000, cioe' nero.
// I colori dei flasher di alcune tavole (es. 0x804040FF) hanno il bit 31 acceso: si passa da uint32 (come COLORREF,
// a 32 bit) e si tengono i 32 bit, come (int)light->m_d.m_color in VUPIICS Play2D.cpp:2899.
inline int coloreDaDouble(double v) {
	return (int)(uint32_t)(int64_t)v;
}
} // namespace

void Play2DDisegnoCpp::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configura", "cfg"), &Play2DDisegnoCpp::configura);
	ClassDB::bind_method(D_METHOD("comandi", "stato"), &Play2DDisegnoCpp::comandi);
	ClassDB::bind_method(D_METHOD("usa_lotti", "si"), &Play2DDisegnoCpp::usa_lotti);
	ClassDB::bind_method(D_METHOD("usa_accesi", "si"), &Play2DDisegnoCpp::usa_accesi);
	ClassDB::bind_method(D_METHOD("imposta_griglia", "pagina", "griglia", "w", "h"), &Play2DDisegnoCpp::imposta_griglia);
	ClassDB::bind_static_method("Play2DDisegnoCpp", D_METHOD("griglia_accesa", "rgba", "w", "h"),
		&Play2DDisegnoCpp::griglia_accesa);
	ClassDB::bind_static_method("Play2DDisegnoCpp", D_METHOD("disegna_quad", "rid", "cmds", "da", "a", "pagine"),
		&Play2DDisegnoCpp::disegna_quad);
	ClassDB::bind_method(D_METHOD("disegna_gruppi", "cmds", "voci", "materiali", "pagine", "visibile",
								 "salta_invisibili", "copie_ridotte", "nuova_voce", "copia_schermo", "tex_flasher", "tex_toppa"),
		&Play2DDisegnoCpp::disegna_gruppi);
	ClassDB::bind_method(D_METHOD("dimentica_voci"), &Play2DDisegnoCpp::dimentica_voci);
}

int Play2DDisegnoCpp::disegna_quad(const RID &rid, const Array &cmds, int da, int a, const Dictionary &pagine) {
	int k = da;
	if (a > cmds.size())
		a = cmds.size();
	RenderingServer *rs = RenderingServer::get_singleton();
	while (k < a) {
		const Dictionary cmd = cmds[k];
		const std::string tipo = daString(String(cmd.get("tipo", String())));
		if (tipo == "flasher_vivo" || tipo == "palla_toppa")
			return k;
		if (tipo == "lotto") {
			Texture2D *texl = Object::cast_to<Texture2D>(pagine.get(cmd.get("pagina", Variant()), Variant()).get_validated_object());
			if (texl == nullptr) {
				k++;
				continue;
			}
			const PackedVector2Array lp = cmd.get("punti", PackedVector2Array());
			const PackedVector2Array lu = cmd.get("uv", PackedVector2Array());
			const PackedColorArray lc = cmd.get("colori", PackedColorArray());
			const PackedInt32Array li = cmd.get("indici", PackedInt32Array());
			if (rs != nullptr)
				rs->canvas_item_add_triangle_array(rid, li, lp, lc, lu, PackedInt32Array(), PackedFloat32Array(), texl->get_rid());
			k++;
			continue;
		}
		Texture2D *tex = Object::cast_to<Texture2D>(pagine.get(cmd.get("pagina", Variant()), Variant()).get_validated_object());
		if (tex == nullptr) {
			k++;
			continue;
		}
		const RID trid = tex->get_rid();
		int k2 = k + 1;
		while (k2 < a) {
			const Dictionary c2 = cmds[k2];
			const std::string t2 = daString(String(c2.get("tipo", String())));
			if (t2 == "flasher_vivo" || t2 == "palla_toppa" || t2 == "lotto")
				break;
			Texture2D *tex2 = Object::cast_to<Texture2D>(pagine.get(c2.get("pagina", Variant()), Variant()).get_validated_object());
			if (tex2 == nullptr || !(tex2->get_rid() == trid))
				break;
			k2++;
		}
		const int n = k2 - k;
		PackedVector2Array punti;
		PackedVector2Array uvs;
		PackedColorArray colori;
		PackedInt32Array indici;
		punti.resize(4 * n);
		uvs.resize(4 * n);
		colori.resize(4 * n);
		indici.resize(6 * n);
		Vector2 *pp = punti.ptrw();
		Vector2 *pu = uvs.ptrw();
		Color *pc = colori.ptrw();
		int32_t *pi = indici.ptrw();
		int q = 0;
		for (int kk = k; kk < k2; kk++) {
			const Dictionary cc = cmds[kk];
			const Array an = cc.get("angoli", Array());
			const Array uu = cc.get("uv", Array());
			if (an.size() != 4 || uu.size() != 4)
				continue;
			const int b = q * 4;
			const Color col = cc.get("colore", Color());
			pp[b] = an[0];
			pp[b + 1] = an[1];
			pp[b + 2] = an[2];
			pp[b + 3] = an[3];
			pu[b] = uu[0];
			pu[b + 1] = uu[1];
			pu[b + 2] = uu[2];
			pu[b + 3] = uu[3];
			pc[b] = col;
			pc[b + 1] = col;
			pc[b + 2] = col;
			pc[b + 3] = col;
			const int ib = q * 6;
			pi[ib] = b;
			pi[ib + 1] = b + 1;
			pi[ib + 2] = b + 2;
			pi[ib + 3] = b + 2;
			pi[ib + 4] = b + 1;
			pi[ib + 5] = b + 3;
			q++;
		}
		if (q > 0) {
			if (q != n) {
				punti.resize(4 * q);
				uvs.resize(4 * q);
				colori.resize(4 * q);
				indici.resize(6 * q);
			}
			if (rs != nullptr)
				rs->canvas_item_add_triangle_array(rid, indici, punti, colori, uvs, PackedInt32Array(), PackedFloat32Array(), trid);
		}
		k = k2;
	}
	return a;
}

// F13 (01/01/2027): forget the state remembered for voices and flasher shader parameters (the canvas items may have
// been freed or the next frame may come from the GDScript path).
void Play2DDisegnoCpp::dimentica_voci() {
	statoVoci.clear();
	parametriMat.clear();
}

// Play2DVista._bagliore_nullo: an AB_ADD flasher below 0.0015 adds less than half an 8-bit step and is skipped.
bool Play2DDisegnoCpp::baglioreNullo(const Dictionary &cmd) {
	const Color c = cmd.get("colore", Color());
	const double m = std::abs((double)cmd.get("modula", 0.9));
	return std::max((double)c.r, std::max((double)c.g, (double)c.b)) * std::abs((double)c.a) *
			std::max(1.0, m + std::abs(1.0 - m)) < 0.0015;
}

// Play2DVista._rett_flasher: bounding rectangle of the 4 corners, grown by 4 pixels; empty if not 4 corners.
Rect2 Play2DDisegnoCpp::rettFlasher(const Dictionary &cmd) {
	const Array ang = cmd.get("angoli", Array());
	if (ang.size() != 4)
		return Rect2();
	Rect2 r((Vector2)ang[0], Vector2());
	for (int k = 1; k < 4; k++)
		r = r.expand((Vector2)ang[k]);
	return r.grow(4.0);
}

// Play2DVista._aggiungi_poligono for flasher_vivo: shader parameters for the material (only when changed) and the quad
// in strip order p0 p1 p3 p2 (Play2D.cpp:3245).
bool Play2DDisegnoCpp::disegnaFlasherVivo(const RID &rid, const Dictionary &cmd, ShaderMaterial *mat, const Callable &tex_flasher) {
	if (mat == nullptr)
		return false;
	const Variant vt = tex_flasher.call(cmd);
	Texture2D *tex = Object::cast_to<Texture2D>(vt.get_validated_object());
	if (tex == nullptr)
		return false;
	const Color c = cmd.get("colore", Color());
	const uint64_t id = (uint64_t)mat->get_instance_id();
	ParametriMat &pm = parametriMat[id];
	const Color col(c.r, c.g, c.b, 1.0);
	if (!pm.ha_colore || pm.colore != col) {
		mat->set_shader_parameter("colore", col);
		pm.colore = col;
		pm.ha_colore = true;
	}
	if (!pm.ha_alfa || pm.alfa != c.a) {
		mat->set_shader_parameter("alfa_piena", (double)c.a);
		pm.alfa = c.a;
		pm.ha_alfa = true;
	}
	if ((int)(int64_t)cmd.get("add_blend", 0) == 1) {
		const double mv = (double)cmd.get("modula", 0.9);
		if (!pm.ha_m || pm.m != mv) {
			mat->set_shader_parameter("m", mv);
			pm.m = mv;
			pm.ha_m = true;
		}
	}
	const Array an = cmd.get("angoli", Array());
	const Array uu = cmd.get("uv", Array());
	if (an.size() != 4 || uu.size() != 4)
		return false;
	PackedVector2Array punti;
	PackedVector2Array uvs;
	PackedColorArray colori;
	punti.resize(4);
	uvs.resize(4);
	colori.resize(4);
	Vector2 *pp = punti.ptrw();
	Vector2 *pu = uvs.ptrw();
	Color *pc = colori.ptrw();
	pp[0] = (Vector2)an[0];
	pp[1] = (Vector2)an[1];
	pp[2] = (Vector2)an[3];
	pp[3] = (Vector2)an[2];
	pu[0] = (Vector2)uu[0];
	pu[1] = (Vector2)uu[1];
	pu[2] = (Vector2)uu[3];
	pu[3] = (Vector2)uu[2];
	pc[0] = c;
	pc[1] = c;
	pc[2] = c;
	pc[3] = c;
	PackedInt32Array indici;
	indici.resize(6);
	int32_t *pi = indici.ptrw();
	pi[0] = 0;
	pi[1] = 1;
	pi[2] = 2;
	pi[3] = 2;
	pi[4] = 1;
	pi[5] = 3;
	RenderingServer *rs = RenderingServer::get_singleton();
	if (rs != nullptr)
		rs->canvas_item_add_triangle_array(rid, indici, punti, colori, uvs, PackedInt32Array(), PackedFloat32Array(),
			tex->get_rid());
	return true;
}

// Play2DVista._aggiungi_poligono for palla_toppa: texture from tex_toppa, vertices and uv in command order.
void Play2DDisegnoCpp::disegnaToppa(const RID &rid, const Dictionary &cmd, const Callable &tex_toppa) {
	const int indice = (int)(int64_t)cmd.get("indice", 0);
	const Variant pixel = cmd.get("pixel", PackedByteArray());
	const int w = (int)(int64_t)cmd.get("w", 0);
	const int h = (int)(int64_t)cmd.get("h", 0);
	const Variant vt = tex_toppa.call(indice, pixel, w, h);
	Texture2D *tex = Object::cast_to<Texture2D>(vt.get_validated_object());
	if (tex == nullptr)
		return;
	const Array an = cmd.get("angoli", Array());
	const Array uu = cmd.get("uv", Array());
	if (an.size() != 4 || uu.size() != 4)
		return;
	PackedVector2Array punti;
	PackedVector2Array uvs;
	PackedColorArray colori;
	punti.resize(4);
	uvs.resize(4);
	colori.resize(4);
	Vector2 *pp = punti.ptrw();
	Vector2 *pu = uvs.ptrw();
	Color *pc = colori.ptrw();
	const Color col = cmd.get("colore", Color());
	for (int v = 0; v < 4; v++) {
		pp[v] = (Vector2)an[v];
		pu[v] = (Vector2)uu[v];
		pc[v] = col;
	}
	PackedInt32Array indici;
	indici.resize(6);
	int32_t *pi = indici.ptrw();
	pi[0] = 0;
	pi[1] = 1;
	pi[2] = 2;
	pi[3] = 2;
	pi[4] = 1;
	pi[5] = 3;
	RenderingServer *rs = RenderingServer::get_singleton();
	if (rs != nullptr)
		rs->canvas_item_add_triangle_array(rid, indici, punti, colori, uvs, PackedInt32Array(), PackedFloat32Array(),
			tex->get_rid());
}

int Play2DDisegnoCpp::disegna_gruppi(const Array &cmds, const Array &voci, const Dictionary &materiali,
	const Dictionary &pagine, const Rect2 &visibile, bool salta_invisibili, bool copie_ridotte,
	const Callable &nuova_voce, const Callable &copia_schermo, const Callable &tex_flasher, const Callable &tex_toppa) {
	RenderingServer *rs = RenderingServer::get_singleton();
	if (rs == nullptr)
		return 0;
	int indice_voce = 0;
	int z_voce = 0;
	bool copia_buona = false;
	std::vector<Rect2> disegnati;
	const int n_cmds = cmds.size();
	int i = 0;
	while (i < n_cmds) {
		const Dictionary ci = cmds[i];
		const std::string fus = daString(String(ci.get("fusione", String())));
		int j = i + 1;
		if (fus != "flasher_vivo") {
			while (j < n_cmds && daString(String(Dictionary(cmds[j]).get("fusione", String()))) == fus)
				j++;
		}
		// G8: a live AB_ADD flasher reads the screen (Play2D.cpp:3306): fresh copy right before, same place as the
		// sequence in which C++ reads dst.
		const int modo_fl = fus == "flasher_vivo" ? (int)(int64_t)ci.get("add_blend", 0) : 0;
		if (modo_fl == 1 && salta_invisibili && baglioreNullo(ci)) {
			i = j;
			continue;
		}
		if (modo_fl == 1) {
			const Rect2 rf = rettFlasher(ci);
			if (copie_ridotte && visibile.has_area() && rf.has_area() && !visibile.intersects(rf)) {
				i = j;
				continue;
			}
			bool serve = !copie_ridotte || !copia_buona || !rf.has_area();
			if (!serve) {
				for (const Rect2 &d : disegnati) {
					if (d.intersects(rf)) {
						serve = true;
						break;
					}
				}
			}
			if (serve) {
				copia_schermo.call(z_voce);
				z_voce++;
				copia_buona = true;
				disegnati.clear();
			}
		}
		if (voci.size() <= indice_voce) {
			nuova_voce.call(indice_voce);
			if (voci.size() <= indice_voce)
				break;
		}
		const Dictionary voce = voci[indice_voce];
		const RID rid = voce.get("rid", RID());
		RID matrid;
		ShaderMaterial *mat = nullptr;
		if (fus == "flasher_vivo") {
			const Dictionary mats = voce.get("mats", Dictionary());
			const char *chiave = modo_fl == 1 ? "add" : (modo_fl == 2 ? "abs" : "mix");
			mat = Object::cast_to<ShaderMaterial>(mats.get(chiave, Variant()).get_validated_object());
		} else {
			mat = Object::cast_to<ShaderMaterial>(
				materiali.get(String(fus.c_str()), Variant()).get_validated_object());
		}
		if (mat != nullptr)
			matrid = mat->get_rid();
		if ((int)statoVoci.size() <= indice_voce)
			statoVoci.resize(indice_voce + 1);
		VoceStato &st = statoVoci[indice_voce];
		const bool nuova = !(st.rid == rid);
		rs->canvas_item_clear(rid);
		if (nuova || st.z != z_voce) {
			rs->canvas_item_set_z_index(rid, z_voce);
			st.z = z_voce;
		}
		if (nuova || !(st.mat == matrid)) {
			rs->canvas_item_set_material(rid, matrid);
			st.mat = matrid;
		}
		if (nuova)
			st.rid = rid;
		z_voce++;
		// G5c: consecutive quads with the same texture go in one call (static disegna_quad stops at flasher_vivo and
		// palla_toppa); live flashers and patches are each their own call, as in the GDScript reference.
		int k = i;
		while (k < j) {
			const Dictionary cmd = cmds[k];
			const std::string tipo = daString(String(cmd.get("tipo", String())));
			if (tipo == "flasher_vivo") {
				disegnaFlasherVivo(rid, cmd, mat, tex_flasher);
				k++;
				continue;
			}
			if (tipo == "palla_toppa") {
				disegnaToppa(rid, cmd, tex_toppa);
				k++;
				continue;
			}
			k = disegna_quad(rid, cmds, k, j, pagine);
		}
		// things drawn over the copy: any non-flasher dirties it, flashers only in their own area
		if (fus == "flasher_vivo") {
			for (int kk = i; kk < j; kk++) {
				const Rect2 rk = rettFlasher(cmds[kk]);
				if (rk.has_area())
					disegnati.push_back(rk);
				else
					copia_buona = false;
			}
		} else {
			copia_buona = false;
		}
		indice_voce++;
		i = j;
	}
	const int usate = indice_voce;
	// unused pool voices stay empty (already cleared the next time they are used)
	while (indice_voce < voci.size()) {
		const Dictionary v = voci[indice_voce];
		const RID rid = v.get("rid", RID());
		if (rid.is_valid())
			rs->canvas_item_clear(rid);
		indice_voce++;
	}
	return usate;
}

std::string Play2DDisegnoCpp::minuscolo(const String &s) {
	return daString(s.to_lower());
}

Play2DDisegnoCpp::Kind Play2DDisegnoCpp::leggiKind(const String &s) {
	static const std::map<std::string, Kind> mappa = {
		{ "riposo", K_RIPOSO }, { "palla", K_PALLA }, { "flipper", K_FLIPPER }, { "spinner", K_SPINNER },
		{ "cancello", K_CANCELLO }, { "bumper", K_BUMPER }, { "bersaglio", K_BERSAGLIO }, { "trigger", K_TRIGGER },
		{ "lanciatore", K_LANCIATORE }, { "luce", K_LUCE }, { "luce_alone", K_LUCE_ALONE }, { "flasher", K_FLASHER },
		{ "flasher_alone", K_FLASHER_ALONE }, { "script", K_SCRIPT }, { "script_rot", K_SCRIPT_ROT },
		{ "script_img", K_SCRIPT_IMG }, { "registro", K_REGISTRO }
	};
	auto it = mappa.find(daString(s));
	return it == mappa.end() ? K_ALTRO : it->second;
}

// Play2DDati._leggi_fotogramma (the Frame of Play2D.cpp:1155-1221, same keys and defaults)
Play2DDisegnoCpp::Frame Play2DDisegnoCpp::leggiFrame(const Dictionary &jf) {
	Frame fr;
	fr.valore = (double)jf.get("valore", 0.0);
	fr.x = (double)jf.get("x", 0.0);
	fr.y = (double)jf.get("y", 0.0);
	fr.w = (double)jf.get("w", 0.0);
	fr.h = (double)jf.get("h", 0.0);
	fr.u0 = (double)jf.get("u0", 0.0);
	fr.v0 = (double)jf.get("v0", 0.0);
	fr.u1 = (double)jf.get("u1", 0.0);
	fr.v1 = (double)jf.get("v1", 0.0);
	fr.anello = (double)jf.get("anello", fr.valore);
	fr.gonna_rotx = (double)jf.get("gonna_rotx", 0.0);
	fr.gonna_roty = (double)jf.get("gonna_roty", 0.0);
	fr.pagina = (int)(int64_t)jf.get("pagina", 0);
	fr.posa = (int)(int64_t)jf.get("posa", 0);
	fr.colore = (int)(int64_t)jf.get("colore", -1);
	fr.intensita_cotta = (double)jf.get("intensita_cotta", -1.0);
	fr.modo = (int)(int64_t)jf.get("modo", 0);
	Variant perno = jf.get("perno", Variant());
	if (perno.get_type() == Variant::ARRAY) {
		Array a = perno;
		if (a.size() >= 2) {
			fr.px = (double)a[0];
			fr.py = (double)a[1];
		}
	}
	fr.sense = (double)jf.get("verso", 1.0);
	Variant asse = jf.get("asse", Variant());
	if (asse.get_type() == Variant::ARRAY) {
		Array a = asse;
		if (a.size() >= 2) {
			fr.ax = (double)a[0];
			fr.ay = (double)a[1];
		}
	}
	fr.smin = (double)jf.get("scala_min", 0.02);
	Variant bg = jf.get("bagliore", Variant());
	if (bg.get_type() == Variant::DICTIONARY) {
		Dictionary b = bg;
		fr.haBagliore = true;
		fr.bagPagina = (int)(int64_t)b.get("pagina", -1);
		fr.bagU0 = (double)b.get("u0", 0.0);
		fr.bagV0 = (double)b.get("v0", 0.0);
		fr.bagU1 = (double)b.get("u1", 1.0);
		fr.bagV1 = (double)b.get("v1", 1.0);
		fr.bagW = (double)b.get("w", 0.0);
		fr.bagH = (double)b.get("h", 0.0);
		fr.bagPremoltiplicato = (bool)b.get("premoltiplicato", false);
	}
	return fr;
}

bool Play2DDisegnoCpp::configura(const Dictionary &cfg) {
	configurato = false;
	parti.clear();
	flashers.clear();
	flaCotti.clear();
	flaScript.clear();
	posaDisegnata = Array();
	bakedW = (double)cfg.get("baked_w", 1.0);
	bakedH = (double)cfg.get("baked_h", 1.0);
	haVP = (bool)cfg.get("ha_vp", false);
	PackedFloat64Array vpa = cfg.get("vp", PackedFloat64Array());
	for (int i = 0; i < 16 && i < vpa.size(); i++)
		vp[i] = vpa[i];
	PackedFloat64Array cama = cfg.get("camera", PackedFloat64Array());
	for (int i = 0; i < 3 && i < cama.size(); i++)
		cam[i] = cama[i];
	PackedFloat64Array inva = cfg.get("inv_vp", PackedFloat64Array());
	for (int i = 0; i < 16 && i < inva.size(); i++)
		invVP[i] = inva[i];
	zNear = (double)cfg.get("z_vicino", -1.0);
	distanza = cfg.get("distanza", PackedFloat32Array());
	haDistanza = (bool)cfg.get("ha_distanza", false);
	sogliaSopra = (double)cfg.get("soglia_sopra", 60.0);
	nAtlas = (int)(int64_t)cfg.get("n_atlas", 0);
	PackedByteArray pok = cfg.get("pagine_ok", PackedByteArray());
	pagineOk.assign(pok.size(), 0);
	for (int64_t i = 0; i < pok.size(); i++)
		pagineOk[(size_t)i] = pok[i];
	haFondo = (bool)cfg.get("ha_fondo", false);
	haSopra = (bool)cfg.get("ha_sopra", false);
	haPalla = (bool)cfg.get("ha_palla", false);
	if (cfg.has("posa_disegnata") && cfg["posa_disegnata"].get_type() == Variant::ARRAY)
		posaDisegnata = cfg["posa_disegnata"];

	Array p_arr = cfg.get("parti", Array());
	PackedFloat64Array profondita = cfg.get("profondita", PackedFloat64Array());
	PackedByteArray trasparente = cfg.get("trasparente", PackedByteArray());
	PackedInt32Array tipoState = cfg.get("tipo_state", PackedInt32Array());
	PackedByteArray sopraOk = cfg.get("sopra_ok", PackedByteArray());
	PackedFloat64Array sopraDati = cfg.get("sopra_dati", PackedFloat64Array());
	PackedFloat64Array bumper = cfg.get("bumper", PackedFloat64Array());
	PackedFloat64Array flipper = cfg.get("flipper", PackedFloat64Array());
	PackedInt32Array luceUidx = cfg.get("luce_uidx", PackedInt32Array());
	Array regCampi = cfg.get("reg_campi", Array());
	const int n = (int)p_arr.size();
	if (profondita.size() < n || trasparente.size() < n || tipoState.size() < n || luceUidx.size() < n)
		return false;
	parti.resize(n);
	int regCounter = 0;
	for (int i = 0; i < n; i++) {
		const Dictionary sp = p_arr[i];
		Parte &p = parti[i];
		p.nome = daString((String)sp.get("nome", String()));
		p.nomeLower = minuscolo((String)sp.get("nome", String()));
		p.kind = leggiKind((String)sp.get("tipo", String()));
		p.conPaletta = (bool)sp.get("con_paletta", false);
		p.mostraNascondi = (bool)sp.get("mostra_nascondi", true);
		p.mobile = (bool)sp.get("mobile", false);
		p.tinge = (bool)sp.get("tinge", false);
		Variant rif = sp.get("rif", Variant());
		if (rif.get_type() == Variant::ARRAY) {
			Array ra = rif;
			if (ra.size() >= 3) {
				p.rifX = (double)ra[0];
				p.rifY = (double)ra[1];
				p.rifZ = (double)ra[2];
			}
		}
		Variant imm = sp.get("immagini", Variant());
		if (imm.get_type() == Variant::ARRAY) {
			Array ia = imm;
			for (int64_t k = 0; k < ia.size(); k++)
				p.immaginiLower.push_back(minuscolo((String)ia[k]));
		}
		Variant frs = sp.get("fotogrammi", Variant());
		if (frs.get_type() == Variant::ARRAY) {
			Array fa = frs;
			p.frames.resize(fa.size());
			for (int64_t k = 0; k < fa.size(); k++) {
				if (fa[k].get_type() == Variant::DICTIONARY)
					p.frames[(size_t)k] = leggiFrame((Dictionary)fa[k]);
			}
		}
		p.profondita = profondita[i];
		p.trasparente = trasparente[i] != 0;
		p.tipoState = tipoState[i];
		if (sopraOk.size() >= n && sopraOk[i] != 0) {
			p.haSopra = true;
			p.qx0 = sopraDati[i * 5];
			p.qy0 = sopraDati[i * 5 + 1];
			p.qx1 = sopraDati[i * 5 + 2];
			p.qy1 = sopraDati[i * 5 + 3];
			p.da = sopraDati[i * 5 + 4];
		}
		if (bumper.size() >= n * 2) {
			p.bumperLimit = bumper[i * 2];
			p.bumperTilt = bumper[i * 2 + 1];
		}
		if (flipper.size() >= n * 3) {
			p.flipCx = flipper[i * 3];
			p.flipCy = flipper[i * 3 + 1];
			p.flipQuota = flipper[i * 3 + 2];
		} else if (p.kind == K_FLIPPER) {
			p.flipQuota = 0;
		}
		p.luceUidx = luceUidx[i];
		if (p.kind == K_REGISTRO) {
			p.regStart = regCounter;
			if (regCampi.size() > i && regCampi[i].get_type() == Variant::ARRAY) {
				Array ca = regCampi[i];
				for (int64_t k = 0; k < ca.size(); k++) {
					Dictionary cd = ca[k];
					CampoReg cr;
					cr.angolo = (bool)cd.get("angolo", false);
					cr.passo = (double)cd.get("passo", 1.0);
					PackedFloat64Array va = cd.get("valori", PackedFloat64Array());
					cr.valori.resize((size_t)va.size());
					for (int64_t q = 0; q < va.size(); q++)
						cr.valori[(size_t)q] = va[q];
					p.campi.push_back(cr);
				}
			}
			regCounter += (int)p.campi.size();
		}
	}
	// ScriptPartFrame 2539-2542: a "script" part that also has script_rot/img/registro is drawn by those
	for (int i = 0; i < n; i++) {
		if (parti[i].kind != K_SCRIPT)
			continue;
		for (int j = 0; j < n; j++) {
			if (i == j)
				continue;
			if (parti[j].nome == parti[i].nome && (parti[j].kind == K_SCRIPT_ROT || parti[j].kind == K_SCRIPT_IMG || parti[j].kind == K_REGISTRO)) {
				parti[i].conRot = true;
				break;
			}
		}
	}
	// Flashers (order of nomi_flasher)
	Array f_arr = cfg.get("flashers", Array());
	flashers.resize((size_t)f_arr.size());
	for (int64_t k = 0; k < f_arr.size(); k++) {
		Dictionary fd = f_arr[k];
		Flasher &fl = flashers[(size_t)k];
		fl.nome = daString((String)fd.get("nome", String()));
		fl.haPunti = (bool)fd.get("ha_punti", false);
		PackedFloat64Array pts = fd.get("punti", PackedFloat64Array());
		for (int q = 0; q < 4; q++) {
			fl.pts[q][0] = q * 2 < pts.size() ? pts[q * 2] : 0.0;
			fl.pts[q][1] = q * 2 + 1 < pts.size() ? pts[q * 2 + 1] : 0.0;
		}
		PackedFloat64Array cen = fd.get("centro", PackedFloat64Array());
		if (cen.size() >= 2) {
			fl.centro[0] = cen[0];
			fl.centro[1] = cen[1];
		}
		PackedFloat64Array bd = fd.get("bordi", PackedFloat64Array());
		if (bd.size() >= 2) {
			fl.bordiW = bd[0];
			fl.bordiH = bd[1];
		}
	}
	if (cfg.has("fla_cotti") && cfg["fla_cotti"].get_type() == Variant::DICTIONARY) {
		Dictionary fc = cfg["fla_cotti"];
		Array keys = fc.keys();
		for (int64_t k = 0; k < keys.size(); k++) {
			String nm = keys[k];
			Variant v = fc[nm];
			if (v.get_type() == Variant::ARRAY) {
				Array a = v;
				if (a.size() >= 2)
					flaCotti[daString(nm)] = { (int)(int64_t)a[0], (int)(int64_t)a[1] };
			}
		}
	}
	Array fs_arr = cfg.get("fla_script", Array());
	for (int64_t k = 0; k < fs_arr.size(); k++)
		flaScript.insert(daString((String)fs_arr[k]));
	(void)regCounter;
	configurato = n > 0;
	// keep the counts in members through a small trick: they are recomputed in comandi from parti
	return configurato;
}

Vector2 Play2DDisegnoCpp::clipPixel(double cx, double cy) const {
	// Play2DVista._clip_a_pixel(p: Vector2): the clip coordinates pass through Vector2 (float32), then double math
	const float fx = (float)cx, fy = (float)cy;
	return Vector2((float)(((double)fx + 1.0) * 0.5 * bakedW), (float)((1.0 - (double)fy) * 0.5 * bakedH));
}

bool Play2DDisegnoCpp::paginaOk(int pg) const {
	return pg >= 0 && pg < (int)pagineOk.size() && pagineOk[(size_t)pg] != 0;
}

// Play2D.cpp:2698-2710 ProiettaBakePixel
bool Play2DDisegnoCpp::proiettaBakePixel(double x, double y, double z, double &px, double &py) const {
	if (!haVP)
		return false;
	double q[4];
	for (int k = 0; k < 4; k++)
		q[k] = x * vp[k] + y * vp[4 + k] + z * vp[8 + k] + vp[12 + k];
	if (fabs(q[3]) < 1e-12)
		return false;
	px = (q[0] / q[3] + 1.0) * 0.5 * bakedW;
	py = (1.0 - q[1] / q[3]) * 0.5 * bakedH;
	return true;
}

// Play2D.cpp:3070-3091 TableHeightAt
double Play2DDisegnoCpp::tableHeightAt(int X, int Y) const {
	const int W = (int)bakedW, H = (int)bakedH;
	if (distanza.size() == 0 || X < 0 || Y < 0 || X >= W || Y >= H)
		return LARGO_NEUTRO;
	const double d = (double)distanza[(int64_t)Y * W + X];
	if (d > 1e8)
		return LARGO_NEUTRO;
	const double nx = ((double)X + 0.5) / (double)W * 2.0 - 1.0;
	const double ny = 1.0 - ((double)Y + 0.5) / (double)H * 2.0;
	double a[4], b[4];
	for (int k = 0; k < 4; k++) {
		a[k] = nx * invVP[k] + ny * invVP[4 + k] + zNear * invVP[8 + k] + invVP[12 + k];
		b[k] = nx * invVP[k] + ny * invVP[4 + k] + (zNear + 0.5) * invVP[8 + k] + invVP[12 + k];
	}
	double dir[3];
	for (int k = 0; k < 3; k++)
		dir[k] = b[k] / b[3] - a[k] / a[3];
	const double l = sqrt(dir[0] * dir[0] + dir[1] * dir[1] + dir[2] * dir[2]);
	return l > 0.0 ? cam[2] + dir[2] / l * d : LARGO_NEUTRO;
}

// Play2D.cpp:594-630 ProjectBall (the live projection without the baking camera is the identity of Play2DFonte)
void Play2DDisegnoCpp::projectBall(double px, double py, double pz, double r, double &cx, double &cy, double &rx) const {
	if (haVP) {
		const double q0 = px * vp[0] + py * vp[4] + pz * vp[8] + vp[12];
		const double q1 = px * vp[1] + py * vp[5] + pz * vp[9] + vp[13];
		const double q3 = px * vp[3] + py * vp[7] + pz * vp[11] + vp[15];
		const double ex = px + r;
		const double e0 = ex * vp[0] + py * vp[4] + pz * vp[8] + vp[12];
		const double e3 = ex * vp[3] + py * vp[7] + pz * vp[11] + vp[15];
		cx = q0 / q3;
		cy = q1 / q3;
		rx = fabs(e0 / e3 - cx);
	} else {
		cx = px;
		cy = py;
		rx = fabs(r);
	}
}

// Play2D.cpp:2126-2183 StatePartOverBall (without logs)
bool Play2DDisegnoCpp::stateOverBall(const Parte &p, const Stato &sv) const {
	if (!p.haSopra)
		return false;
	for (int b = 0; b < sv.nBall; b++) {
		const double *bb = sv.ball + b * 5;
		if (bb[4] == 0.0)
			continue; // ball->m_d.m_visible
		double cx, cy, rx;
		projectBall(bb[0], bb[1], bb[2], bb[3], cx, cy, rx);
		// GDScript Play2DScelte._project_ball returns Vector3 (float32)
		const float fcx = (float)cx, fcy = (float)cy, frx = (float)rx;
		const double bx = ((double)fcx + 1.0) * 0.5 * bakedW;
		const double by = (1.0 - (double)fcy) * 0.5 * bakedH;
		const double br = (double)frx * 0.5 * bakedW;
		// 2170-2171
		if (bx + br < p.qx0 || bx - br > p.qx1 || by + br < p.qy0 || by - br > p.qy1)
			continue;
		// 2172-2174: db > da
		const double db = sqrt((bb[0] - cam[0]) * (bb[0] - cam[0]) + (bb[1] - cam[1]) * (bb[1] - cam[1]) + (bb[2] - cam[2]) * (bb[2] - cam[2]));
		if (db > p.da)
			return true;
	}
	return false;
}

// Play2D.cpp:2086-2099 FlipperAboveBall
bool Play2DDisegnoCpp::flipperAboveBall(const Parte &p, const Stato &sv) const {
	if (p.flipQuota < 10.0)
		return false;
	for (int b = 0; b < sv.nBall; b++) {
		const double *bb = sv.ball + b * 5;
		if (bb[4] == 0.0)
			continue;
		const double dx = bb[0] - p.flipCx;
		const double dy = bb[1] - p.flipCy;
		if (bb[2] + bb[3] < p.flipQuota + 1.0 && dx * dx + dy * dy < 400.0 * 400.0)
			return true;
	}
	return false;
}

// Play2D.cpp:2423-2434 distance of a frame from the live state (BumperPoseDistance 2351-2362, spinner round the circle)
double Play2DDisegnoCpp::distanzaFrame(const Parte &p, const Frame &f, double value, double ring, double rotx, double roty) const {
	if (p.kind == K_BUMPER) {
		const double dx = f.gonna_rotx - rotx;
		const double dy = f.gonna_roty - roty;
		return fabs(f.anello - ring) / p.bumperLimit + sqrt(dx * dx + dy * dy) / p.bumperTilt;
	}
	double d = fabs(f.valore - value);
	if (p.kind == K_SPINNER) {
		d = fmod(d, GIRO_SPINNER);
		d = std::min(d, GIRO_SPINNER - d);
	}
	return d;
}

// Play2D.cpp:2369-2475 choice of the frame of DrawParts (closest pose; first wins a tie: <)
const Play2DDisegnoCpp::Frame *Play2DDisegnoCpp::scegliFrame(const Parte &p, double value, double ring, double rotx, double roty) const {
	if (p.frames.empty())
		return nullptr;
	const Frame *best = &p.frames[0];
	double bestD = distanzaFrame(p, *best, value, ring, rotx, roty);
	for (size_t i = 1; i < p.frames.size(); i++) {
		const double d = distanzaFrame(p, p.frames[i], value, ring, rotx, roty);
		if (d < bestD) {
			best = &p.frames[i];
			bestD = d;
		}
	}
	return best;
}

// PartState (Play2D.cpp:2104-2121) for a state piece: the live value arrives in the snapshot (val_a); a bumper whose
// table piece is not a bumper has PartState 0 but still follows the ring and the skirt (DrawParts 2413-2420).
double Play2DDisegnoCpp::valoreStato(const Parte &p, const Stato &sv, int idx) const {
	const double va = sv.pf[idx * 6];
	if (p.kind == K_BUMPER)
		return p.tipoState == 1 ? va : 0.0;
	return va;
}

// Play2D.cpp:2532-2628 ScriptPartFrame (the live values arrive in the snapshot: visible/shown bit, rot, image, fields)
const Play2DDisegnoCpp::Frame *Play2DDisegnoCpp::scriptPartFrame(Parte &p, int idx, const Stato &sv) {
	if (p.conPaletta)
		return nullptr;
	if (p.kind != K_SCRIPT && p.kind != K_SCRIPT_ROT && p.kind != K_SCRIPT_IMG && p.kind != K_REGISTRO)
		return nullptr;
	const bool shown = sv.pb[idx * 2] != 0;
	if (p.kind == K_SCRIPT) {
		if (p.conRot)
			return nullptr;
		return shown ? &p.frames.back() : nullptr;
	}
	if (!shown)
		return nullptr;
	if (p.kind == K_REGISTRO) {
		if (p.campi.empty() || p.frames.empty())
			return nullptr;
		auto punteggio = [&p, &sv](const Frame &f) {
			double d = 0.0;
			for (size_t c = 0; c < p.campi.size(); c++) {
				const CampoReg &cr = p.campi[c];
				const double vivo = sv.reg[p.regStart + (int)c];
				const double v = (f.posa >= 0 && f.posa < (int)cr.valori.size()) ? cr.valori[(size_t)f.posa] : vivo;
				double diff = fabs(vivo - v);
				if (cr.angolo) {
					diff = fmod(diff, 360.0);
					diff = std::min(diff, 360.0 - diff);
				}
				d += diff / std::max(cr.passo, 1e-4);
			}
			return d;
		};
		const Frame *best = nullptr;
		double bestD = 0.0;
		for (const Frame &f : p.frames) {
			const double d = punteggio(f);
			if (!best || d < bestD) {
				best = &f;
				bestD = d;
			}
		}
		int oldPosa = -1;
		if (idx < posaDisegnata.size()) {
			const Variant v = posaDisegnata[idx];
			if (v.get_type() == Variant::INT)
				oldPosa = (int)(int64_t)v;
			else if (v.get_type() == Variant::FLOAT)
				oldPosa = (int)(double)v;
		}
		if (best && oldPosa >= 0) {
			for (const Frame &f : p.frames) {
				if (f.posa == oldPosa) {
					if (punteggio(f) - bestD <= ISTERESI_POSA)
						best = &f;
					break;
				}
			}
		}
		const int nuova = best ? best->posa : -1;
		if (idx < posaDisegnata.size())
			posaDisegnata[idx] = nuova;
		return best;
	}
	if (p.kind == K_SCRIPT_ROT) {
		const double a = sv.pf[idx * 6];
		const Frame *best = &p.frames[0];
		auto d = [a](const Frame &f) {
			const double x = fmod(fabs(f.valore - a), 360.0);
			return std::min(x, 360.0 - x);
		};
		double bestD = d(*best);
		for (size_t i = 1; i < p.frames.size(); i++) {
			const double di = d(p.frames[i]);
			if (di < bestD) {
				best = &p.frames[i];
				bestD = di;
			}
		}
		return best;
	}
	// script_img (2620-2627): the image the script gave to the part (lower case)
	const String cur = (sv.ps && idx < sv.ps->size()) ? (String)(*sv.ps)[idx] : String();
	const std::string curL = minuscolo(cur);
	const Frame *best = &p.frames[0];
	for (size_t k = 0; k < p.immaginiLower.size(); k++) {
		if (p.immaginiLower[k] == curL) {
			for (const Frame &f : p.frames) {
				if ((int)lround(f.valore) == (int)k)
					best = &f;
			}
		}
	}
	return best;
}

void Play2DDisegnoCpp::usa_lotti(bool si) {
	a_lotti = si;
}

void Play2DDisegnoCpp::usa_accesi(bool si) {
	accesi = si;
}

// F6: 8x8 cell grid of lit pixels (r,g,b > 0) plus the neighbouring cells touched by the linear filter (distance 1,
// diagonals included).
PackedByteArray Play2DDisegnoCpp::griglia_accesa(const PackedByteArray &rgba, int w, int h) {
	PackedByteArray out;
	if (w <= 0 || h <= 0 || rgba.size() != (int64_t)w * h * 4)
		return out;
	const int W = (w + 7) / 8, H = (h + 7) / 8;
	out.resize((int64_t)W * H);
	out.fill(0);
	uint8_t *g = out.ptrw();
	const uint8_t *src = rgba.ptr();
	for (int y = 0; y < h; y++) {
		const uint8_t *row = src + (size_t)y * w * 4;
		for (int x = 0; x < w; x++) {
			uint32_t px;
			memcpy(&px, row + (size_t)x * 4, 4);
			if ((px & 0x00FFFFFFu) == 0)
				continue;
			for (int dy = -1; dy <= 1; dy++) {
				const int ny = y + dy;
				if (ny < 0 || ny >= h)
					continue;
				const int ncy = ny / 8;
				for (int dx = -1; dx <= 1; dx++) {
					const int nx = x + dx;
					if (nx < 0 || nx >= w)
						continue;
					g[(size_t)ncy * W + nx / 8] = 1;
				}
			}
		}
	}
	return out;
}

void Play2DDisegnoCpp::imposta_griglia(int pagina, const PackedByteArray &griglia, int w, int h) {
	for (auto it = cachePezzi.begin(); it != cachePezzi.end();) {
		if ((int)it->first[0] == pagina)
			it = cachePezzi.erase(it);
		else
			++it;
	}
	if (griglia.size() == 0 || w <= 0 || h <= 0 || griglia.size() != (int64_t)((w + 7) / 8) * ((h + 7) / 8)) {
		griglie.erase(pagina);
		return;
	}
	Griglia gr;
	gr.dati = griglia;
	gr.w = w;
	gr.h = h;
	gr.W = (w + 7) / 8;
	gr.H = (h + 7) / 8;
	griglie[pagina] = gr;
}

// F6: lit pieces (fractions 0..1 of the region) of a quad, cached by page and uv rectangle.
const std::vector<Play2DDisegnoCpp::PezzoAcceso> &Play2DDisegnoCpp::pezziAccesi(int pagina, float u0, float v0, float u1, float v1) {
	const std::array<float, 5> chiave = { (float)pagina, u0, v0, u1, v1 };
	auto itc = cachePezzi.find(chiave);
	if (itc != cachePezzi.end())
		return itc->second;
	std::vector<PezzoAcceso> res;
	auto itg = griglie.find(pagina);
	if (itg == griglie.end() || !(u0 < u1 && v0 < v1)) {
		res.push_back(PezzoAcceso{ 0, 0, 1, 1 });
		return cachePezzi.emplace(chiave, std::move(res)).first->second;
	}
	const Griglia &gr = itg->second;
	const double px0 = (double)u0 * gr.w, py0 = (double)v0 * gr.h;
	const double px1 = (double)u1 * gr.w, py1 = (double)v1 * gr.h;
	int c0 = std::max(0, std::min((int)std::floor(px0 / 8.0 + 1e-3), gr.W));
	int c1 = std::max(0, std::min((int)std::ceil(px1 / 8.0 - 1e-3), gr.W));
	int rr0 = std::max(0, std::min((int)std::floor(py0 / 8.0 + 1e-3), gr.H));
	int rr1 = std::max(0, std::min((int)std::ceil(py1 / 8.0 - 1e-3), gr.H));
	const int nc = c1 - c0, nr = rr1 - rr0;
	if (nc <= 0 || nr <= 0) {
		res.push_back(PezzoAcceso{ 0, 0, 1, 1 });
		return cachePezzi.emplace(chiave, std::move(res)).first->second;
	}
	std::vector<uint8_t> g((size_t)nc * nr, 0);
	const uint8_t *gd = gr.dati.ptr();
	double areaAccesa = 0;
	bool qualcuno = false;
	for (int r = 0; r < nr; r++) {
		for (int c = 0; c < nc; c++) {
			if (!gd[(size_t)(rr0 + r) * gr.W + (c0 + c)])
				continue;
			g[(size_t)r * nc + c] = 1;
			qualcuno = true;
			const double xa = std::max(px0, (double)(c0 + c) * 8.0);
			const double xb = std::min(px1, (double)(c0 + c + 1) * 8.0);
			const double ya = std::max(py0, (double)(rr0 + r) * 8.0);
			const double yb = std::min(py1, (double)(rr0 + r + 1) * 8.0);
			if (xb > xa && yb > ya)
				areaAccesa += (xb - xa) * (yb - ya);
		}
	}
	if (!qualcuno)
		return cachePezzi.emplace(chiave, std::move(res)).first->second;
	const double areaReg = (px1 - px0) * (py1 - py0);
	if (areaReg <= 0 || areaAccesa > 0.85 * areaReg) {
		res.push_back(PezzoAcceso{ 0, 0, 1, 1 });
		return cachePezzi.emplace(chiave, std::move(res)).first->second;
	}
	struct Aperto {
		int r0, a, b;
		bool usato;
	};
	struct Chiuso {
		int r0, r1, a, b;
	};
	const int GAP = 4, SPRECO = 8;
	std::vector<Aperto> aperti;
	std::vector<Chiuso> chiusi;
	for (int r = 0; r < nr; r++) {
		std::vector<std::pair<int, int>> runs;
		for (int x = 0; x < nc; x++) {
			if (!g[(size_t)r * nc + x])
				continue;
			if (!runs.empty() && x - runs.back().second <= GAP)
				runs.back().second = x + 1;
			else
				runs.push_back({ x, x + 1 });
		}
		std::vector<Aperto> nuovi;
		for (size_t ri = 0; ri < runs.size(); ri++) {
			const int a = runs[ri].first, b = runs[ri].second;
			int bestIdx = -1, bestNa = 0, bestNb = 0, bestW = 0;
			for (size_t oi = 0; oi < aperti.size(); oi++) {
				const Aperto &o = aperti[oi];
				if (o.usato || !(o.a <= b && o.b >= a))
					continue;
				const int na = std::min(a, o.a), nb = std::max(b, o.b);
				const int w = (nb - na) * (r - o.r0 + 1) - (o.b - o.a) * (r - o.r0) - (b - a);
				if (w > SPRECO)
					continue;
				if (bestIdx >= 0 && w >= bestW)
					continue;
				bool libero = true;
				for (size_t pi = 0; pi < aperti.size() && libero; pi++) {
					if (pi == oi)
						continue;
					if (!(aperti[pi].b <= na || aperti[pi].a >= nb))
						libero = false;
				}
				for (size_t qi = 0; qi < runs.size() && libero; qi++) {
					if (qi == ri)
						continue;
					if (!(runs[qi].second <= na || runs[qi].first >= nb))
						libero = false;
				}
				for (const Aperto &n : nuovi) {
					if (!libero)
						break;
					if (!(n.b <= na || n.a >= nb))
						libero = false;
				}
				for (const Chiuso &cl : chiusi) {
					if (!libero)
						break;
					if (cl.r1 > o.r0 && !(cl.b <= na || cl.a >= nb))
						libero = false;
				}
				if (!libero)
					continue;
				bestIdx = (int)oi;
				bestNa = na;
				bestNb = nb;
				bestW = w;
			}
			if (bestIdx >= 0) {
				Aperto o = aperti[bestIdx];
				o.a = bestNa;
				o.b = bestNb;
				o.usato = true;
				aperti[bestIdx].a = bestNa;
				aperti[bestIdx].b = bestNb;
				aperti[bestIdx].usato = true;
				nuovi.push_back(o);
			} else {
				nuovi.push_back(Aperto{ r, a, b, true });
			}
		}
		for (const Aperto &o : aperti) {
			if (!o.usato)
				chiusi.push_back(Chiuso{ o.r0, r, o.a, o.b });
		}
		aperti = nuovi;
		for (Aperto &o : aperti)
			o.usato = false;
	}
	for (const Aperto &o : aperti)
		chiusi.push_back(Chiuso{ o.r0, nr, o.a, o.b });
	const double largU = px1 - px0, largV = py1 - py0;
	auto clamp01 = [](double x) { return (float)std::max(0.0, std::min(1.0, x)); };
	for (const Chiuso &cl : chiusi) {
		const double xa = (double)(c0 + cl.a) * 8.0, xb = (double)(c0 + cl.b) * 8.0;
		const double ya = (double)(rr0 + cl.r0) * 8.0, yb = (double)(rr0 + cl.r1) * 8.0;
		PezzoAcceso pz;
		pz.a0 = clamp01((xa - px0) / largU);
		pz.a1 = clamp01((xb - px0) / largU);
		pz.b0 = clamp01((ya - py0) / largV);
		pz.b1 = clamp01((yb - py0) / largV);
		if (pz.a1 <= pz.a0 || pz.b1 <= pz.b0)
			continue;
		res.push_back(pz);
	}
	return cachePezzi.emplace(chiave, std::move(res)).first->second;
}

// F4: one quad into the command list. With a_lotti off: the usual Dictionary with two Arrays, via appendCommand.
// With a_lotti on: the quad goes into the open batch (same fusion and page); chiudiLotto flushes it to out as one
// "lotto" command with packed arrays, same order and same triangles.
// F6: with a_lotti on, numeric page and fusion add*, only the lit pieces of the region are added (see pezziAccesi).
void Play2DDisegnoCpp::appendQuad(Array &out, const char *passo, const char *tipo, const Variant &pagina,
	const Vector2 p[4], const Vector2 uv[4], const Color &colore, const char *fusione) {
	if (!a_lotti) {
		Array angoli;
		angoli.resize(4);
		Array uvs;
		uvs.resize(4);
		for (int i = 0; i < 4; i++) {
			angoli[i] = p[i];
			uvs[i] = uv[i];
		}
		appendCommand(out, String(passo), String(tipo), pagina, angoli, uvs, colore, String(fusione));
		return;
	}
	const int ptipo = (pagina.get_type() == Variant::STRING) ? 1 : 0;
	const int pint = ptipo == 0 ? (int)(int64_t)pagina : 0;
	const std::string ptesto = ptipo == 1 ? daString(String(pagina)) : std::string();
	const std::vector<PezzoAcceso> *pezzi = nullptr;
	// only upright quads: on a rotated one two neighbouring pieces could leave a thin seam
	const bool dritto = p[0].y == p[1].y && p[2].y == p[3].y && p[0].x == p[2].x && p[1].x == p[3].x;
	if (accesi && dritto && ptipo == 0 && fusione != nullptr && strncmp(fusione, "add", 3) == 0) {
		const float ua = uv[1].x, ub = uv[0].x, va = uv[1].y, vb = uv[3].y;
		const float ru0 = std::min(ua, ub), ru1 = std::max(ua, ub);
		const float rv0 = std::min(va, vb), rv1 = std::max(va, vb);
		pezzi = &pezziAccesi(pint, ru0, rv0, ru1, rv1);
		if (pezzi->empty())
			return;
	}
	if (lotto.aperto) {
		const bool stessaFusione = lotto.fusione != nullptr && strcmp(lotto.fusione, fusione) == 0;
		const bool stessaPagina = lotto.paginaTipo == ptipo && (ptipo == 0 ? lotto.paginaInt == pint : lotto.paginaTesto == ptesto);
		if (!stessaFusione || !stessaPagina)
			chiudiLotto(out);
	}
	if (!lotto.aperto) {
		lotto.aperto = true;
		lotto.fusione = fusione;
		lotto.paginaTipo = ptipo;
		lotto.paginaInt = pint;
		lotto.paginaTesto = ptesto;
	}
	if (pezzi == nullptr || (pezzi->size() == 1 && (*pezzi)[0].a0 <= 0 && (*pezzi)[0].b0 <= 0 && (*pezzi)[0].a1 >= 1 && (*pezzi)[0].b1 >= 1)) {
		for (int i = 0; i < 4; i++) {
			lotto.punti.push_back(p[i]);
			lotto.uv.push_back(uv[i]);
			lotto.colori.push_back(colore);
		}
		return;
	}
	const Vector2 duP = p[0] - p[1], dvP = p[3] - p[1];
	const Vector2 duU = uv[0] - uv[1], dvU = uv[3] - uv[1];
	for (const PezzoAcceso &pz : *pezzi) {
		const float as[4] = { pz.a1, pz.a0, pz.a1, pz.a0 }; // TR, TL, BR, BL
		const float bs[4] = { pz.b0, pz.b0, pz.b1, pz.b1 };
		for (int k = 0; k < 4; k++) {
			lotto.punti.push_back(p[1] + duP * as[k] + dvP * bs[k]);
			lotto.uv.push_back(uv[1] + duU * as[k] + dvU * bs[k]);
			lotto.colori.push_back(colore);
		}
	}
}

void Play2DDisegnoCpp::chiudiLotto(Array &out) {
	if (!lotto.aperto)
		return;
	const int q = (int)lotto.punti.size() / 4;
	if (q > 0) {
		PackedVector2Array punti;
		punti.resize(4 * q);
		PackedVector2Array uvs;
		uvs.resize(4 * q);
		PackedColorArray colori;
		colori.resize(4 * q);
		PackedInt32Array indici;
		indici.resize(6 * q);
		Vector2 *pp = punti.ptrw();
		Vector2 *pu = uvs.ptrw();
		Color *pc = colori.ptrw();
		int32_t *pi = indici.ptrw();
		for (int i = 0; i < 4 * q; i++) {
			pp[i] = lotto.punti[(size_t)i];
			pu[i] = lotto.uv[(size_t)i];
			pc[i] = lotto.colori[(size_t)i];
		}
		for (int b = 0; b < q; b++) {
			const int v = b * 4;
			const int ib = b * 6;
			pi[ib] = v;
			pi[ib + 1] = v + 1;
			pi[ib + 2] = v + 2;
			pi[ib + 3] = v + 2;
			pi[ib + 4] = v + 1;
			pi[ib + 5] = v + 3;
		}
		Dictionary c;
		c["tipo"] = String("lotto");
		c["fusione"] = String(lotto.fusione ? lotto.fusione : "");
		c["pagina"] = lotto.paginaTipo == 1 ? Variant(String(lotto.paginaTesto.c_str())) : Variant((int64_t)lotto.paginaInt);
		c["punti"] = punti;
		c["uv"] = uvs;
		c["colori"] = colori;
		c["indici"] = indici;
		out.push_back(c);
	}
	lotto.punti.clear();
	lotto.uv.clear();
	lotto.colori.clear();
	lotto.aperto = false;
}

void Play2DDisegnoCpp::appendCommand(Array &out, const String &passo, const String &tipo, const Variant &pagina,
	const Array &angoli, const Array &uv, const Color &colore, const String &fusione, const Dictionary &extra) {
	Dictionary c;
	c["passo"] = passo;
	c["tipo"] = tipo;
	c["pagina"] = pagina;
	c["angoli"] = angoli;
	c["uv"] = uv;
	c["colore"] = colore;
	c["fusione"] = fusione;
	if (!extra.is_empty()) {
		const Array keys = extra.keys();
		for (int64_t i = 0; i < keys.size(); i++) {
			const Variant k = keys[i];
			c[k] = extra[k];
		}
	}
	out.push_back(c);
}

// Play2D.cpp:1449-1477 DrawQuad (in clip space; here the corners become baked pixels as in Play2DVista._clip_a_pixel)
void Play2DDisegnoCpp::appendDrawQuad(Array &out, const char *passo, const char *tipo, const Variant &pagina,
	double x0, double y0, double x1, double y1, double u0, double v0, double u1, double v1, const Color &colore, const char *fusione) {
	bool ok = false;
	if (pagina.get_type() == Variant::INT) {
		ok = paginaOk((int)(int64_t)pagina);
	} else if (pagina.get_type() == Variant::STRING) {
		const String s = pagina;
		ok = (s == "fondo") ? haFondo : ((s == "sopra") ? haSopra : ((s == "palla") ? haPalla : false));
	}
	if (!ok)
		return;
	Vector2 p[4];
	p[0] = clipPixel(x1, y1); // TR (1456)
	p[1] = clipPixel(x0, y1); // TL (1457)
	p[2] = clipPixel(x1, y0); // BR (1458)
	p[3] = clipPixel(x0, y0); // BL (1459)
	Vector2 uv[4];
	uv[0] = Vector2((float)u1, (float)v0);
	uv[1] = Vector2((float)u0, (float)v0);
	uv[2] = Vector2((float)u1, (float)v1);
	uv[3] = Vector2((float)u0, (float)v1);
	appendQuad(out, passo, tipo, pagina, p, uv, colore, fusione);
}

// DrawFrame 2523-2528 / DrawRestLayer 2685-2693 / DrawBakedSprite 3144-3150 rectangle of the baked frame
void Play2DDisegnoCpp::appendFrame(Array &out, const char *passo, const char *tipo, int pagina, const Frame &fr,
	const Color &colore, const char *fusione) {
	const double x0 = fr.x / bakedW * 2.0 - 1.0;
	const double x1 = (fr.x + fr.w) / bakedW * 2.0 - 1.0;
	const double y_top = 1.0 - fr.y / bakedH * 2.0;
	const double y_bot = 1.0 - (fr.y + fr.h) / bakedH * 2.0;
	appendDrawQuad(out, passo, tipo, Variant((int64_t)pagina), x0, y_bot, x1, y_top, fr.u0, fr.v0, fr.u1, fr.v1, colore, fusione);
}

// Play2D.cpp:2288-2337 DrawMovedSprite
void Play2DDisegnoCpp::appendMovedSprite(Array &out, const char *passo, const char *tipo, const Frame &f, double value) {
	if (!paginaOk(f.pagina))
		return;
	const double cx[4] = { f.x + f.w, f.x, f.x + f.w, f.x };
	const double cy[4] = { f.y, f.y, f.y + f.h, f.y + f.h }; // as DrawQuad: TR, TL, BR, BL
	const double uu[4] = { f.u1, f.u0, f.u1, f.u0 };
	const double vv[4] = { f.v0, f.v0, f.v1, f.v1 };
	double s = 1.0, c = 1.0, k = 1.0;
	if (f.modo == 1) {
		const double d = (value - f.valore) * f.sense;
		s = sin(d);
		c = cos(d);
	} else {
		const double base = sin(f.valore);
		k = fabs(base) > 1e-3 ? sin(value) / base : 1.0;
		if (fabs(k) < f.smin)
			k = k < 0.0 ? -f.smin : f.smin;
	}
	Vector2 p[4];
	Vector2 uv[4];
	for (int i = 0; i < 4; i++) {
		const double dx = cx[i] - f.px;
		const double dy = cy[i] - f.py;
		double x, y;
		if (f.modo == 1) {
			x = f.px + dx * c - dy * s;
			y = f.py + dx * s + dy * c;
		} else {
			const double t = dx * f.ax + dy * f.ay;
			const double n = -dx * f.ay + dy * f.ax;
			x = f.px + f.ax * t - f.ay * n * k;
			y = f.py + f.ay * t + f.ax * n * k;
		}
		const double clipX = x / bakedW * 2.0 - 1.0;
		const double clipY = 1.0 - y / bakedH * 2.0;
		p[i] = clipPixel(clipX, clipY);
		uv[i] = Vector2((float)uu[i], (float)vv[i]);
	}
	appendQuad(out, passo, tipo, Variant((int64_t)f.pagina), p, uv, Color(1, 1, 1, 1), "mix");
}

// Play2D.cpp:2719-2743 DrawMovedFrame
bool Play2DDisegnoCpp::appendMovedFrame(Array &out, const char *passo, const Parte &p, const Frame &f, const Stato &sv, int idx) {
	const double x = sv.pf[idx * 6 + 3], y = sv.pf[idx * 6 + 4], z = sv.pf[idx * 6 + 5];
	double lx, ly, rx, ry;
	if (!proiettaBakePixel(x, y, z, lx, ly) || !proiettaBakePixel(p.rifX, p.rifY, p.rifZ, rx, ry))
		return false;
	double scala = 1.0;
	{
		const double DZ = 10.0; // Play2D.cpp:2727
		double lz1x, lz1y, rz1x, rz1y;
		if (proiettaBakePixel(x, y, z + DZ, lz1x, lz1y) && proiettaBakePixel(p.rifX, p.rifY, p.rifZ + DZ, rz1x, rz1y)) {
			const double dl = sqrt((lz1x - lx) * (lz1x - lx) + (lz1y - ly) * (lz1y - ly));
			const double dr = sqrt((rz1x - rx) * (rz1x - rx) + (rz1y - ry) * (rz1y - ry));
			if (dl > 1e-6 && dr > 1e-6)
				scala = dl / dr;
		}
	}
	if (!paginaOk(f.pagina))
		return false;
	const double px0 = lx + (f.x - rx) * scala;
	const double px1 = lx + (f.x + f.w - rx) * scala;
	const double py0 = ly + (f.y - ry) * scala;
	const double py1 = ly + (f.y + f.h - ry) * scala;
	const double x0 = px0 / bakedW * 2.0 - 1.0;
	const double x1 = px1 / bakedW * 2.0 - 1.0;
	const double yTop = 1.0 - py0 / bakedH * 2.0;
	const double yBot = 1.0 - py1 / bakedH * 2.0;
	Vector2 qp[4];
	qp[0] = clipPixel(x1, yTop);
	qp[1] = clipPixel(x0, yTop);
	qp[2] = clipPixel(x1, yBot);
	qp[3] = clipPixel(x0, yBot);
	Vector2 uv[4];
	uv[0] = Vector2((float)f.u1, (float)f.v0);
	uv[1] = Vector2((float)f.u0, (float)f.v0);
	uv[2] = Vector2((float)f.u1, (float)f.v1);
	uv[3] = Vector2((float)f.u0, (float)f.v1);
	appendQuad(out, passo, "quad", Variant((int64_t)f.pagina), qp, uv, Color(1, 1, 1, 1), "mix");
	return true;
}

// Play2D.cpp:2685-2693 DrawRestLayer
void Play2DDisegnoCpp::disegnaRestLayer(Array &out) {
	for (Parte &p : parti) {
		if (p.kind == K_RIPOSO && !p.frames.empty())
			appendFrame(out, "riposo", "quad", p.frames[0].pagina, p.frames[0], Color(1, 1, 1, 1), "mix");
	}
}

// Play2D.cpp:2369-2475 DrawParts (frame chosen on the live state; collected in raccolta for DrawPezziOrdinati)
void Play2DDisegnoCpp::disegnaParts(Array &out, const char *passo, const Stato &sv, bool overBalls, int flippers, std::vector<Pezzo> *raccolta) {
	auto isState = [](Kind k) { return k == K_BUMPER || k == K_BERSAGLIO || k == K_TRIGGER || k == K_LANCIATORE; };
	for (int i = 0; i < (int)parti.size(); i++) {
		const Parte &p = parti[i];
		if (p.kind == K_RIPOSO || p.kind == K_PALLA)
			continue; // drawn by DrawRestLayer / DrawBall
		if ((flippers == 1 && p.kind == K_FLIPPER) || (flippers == 2 && p.kind != K_FLIPPER))
			continue;
		if (isState(p.kind)) {
			if (stateOverBall(p, sv) != overBalls)
				continue;
		} else if (overBalls && (p.kind != K_FLIPPER || !flipperAboveBall(p, sv)))
			continue;
		double value;
		if (p.kind == K_FLIPPER || p.kind == K_SPINNER || p.kind == K_CANCELLO) {
			if (sv.pb[i * 2 + 1] == 0)
				continue; // no HitFlipper / HitSpinner / HitGate
			value = sv.pf[i * 6];
		} else if (isState(p.kind)) {
			value = valoreStato(p, sv, i);
		} else {
			continue; // lights are drawn by DrawLights; script parts by ScriptPartFrame
		}
		double ring = 0.0, rotx = 0.0, roty = 0.0;
		if (p.kind == K_BUMPER) {
			ring = sv.pf[i * 6];
			rotx = sv.pf[i * 6 + 1];
			roty = sv.pf[i * 6 + 2];
		}
		const Frame *best = scegliFrame(p, value, ring, rotx, roty);
		if (!best || best->w <= 0.0)
			continue; // nothing to show in this state (target dropped)
		if (raccolta) {
			Pezzo pz;
			pz.parte = i;
			pz.f = best;
			pz.valore = value;
			pz.profondita = p.profondita;
			pz.trasparente = p.trasparente;
			raccolta->push_back(pz);
			continue;
		}
		if (best->modo != 0) {
			appendMovedSprite(out, passo, "quad", *best, value);
			continue;
		}
		appendFrame(out, passo, "quad", best->pagina, *best, Color(1, 1, 1, 1), "mix");
	}
}

// Play2D.cpp:2640-2677 DrawPezziOrdinati
void Play2DDisegnoCpp::disegnaPezziOrdinati(Array &out, const Stato &sv) {
	std::vector<Pezzo> pezzi;
	pezzi.reserve(parti.size());
	for (int i = 0; i < (int)parti.size(); i++) {
		Parte &p = parti[i];
		if (p.kind == K_RIPOSO || p.kind == K_PALLA || p.kind == K_FLIPPER)
			continue;
		const Frame *f = scriptPartFrame(p, i, sv);
		if (f && f->w > 0.0) {
			Pezzo pz;
			pz.parte = i;
			pz.f = f;
			pz.valore = 0.0;
			pz.profondita = p.profondita;
			pz.trasparente = p.trasparente;
			pezzi.push_back(pz);
		}
	}
	disegnaParts(out, "pezzi", sv, false, 1, &pezzi);
	std::stable_sort(pezzi.begin(), pezzi.end(), [](const Pezzo &a, const Pezzo &b) {
		if (a.trasparente != b.trasparente)
			return !a.trasparente;
		if (a.trasparente)
			return false;
		return a.profondita > b.profondita;
	});
	for (const Pezzo &pz : pezzi) {
		const Parte &p = parti[pz.parte];
		if (pz.f->modo != 0) {
			appendMovedSprite(out, "pezzi", "quad", *pz.f, pz.valore);
			continue;
		}
		if (p.mobile && haVP && appendMovedFrame(out, "pezzi", p, *pz.f, sv, pz.parte))
			continue;
		appendFrame(out, "pezzi", "quad", pz.f->pagina, *pz.f, Color(1, 1, 1, 1), "mix");
	}
}

// Play2D.cpp:2821-3065 DrawLightsPass
void Play2DDisegnoCpp::disegnaLuci(Array &out, const Stato &sv) {
	if (nAtlas == 0)
		return; // 2823-2824
	for (const Parte &p : parti) {
		if (p.kind != K_LUCE && p.kind != K_LUCE_ALONE)
			continue;
		if (p.kind == K_LUCE_ALONE && p.tinge)
			continue; // 2887-2888
		if (p.frames.empty() || p.luceUidx < 0)
			continue;
		const double *lv = sv.luci + p.luceUidx * 7;
		const double viva = lv[0];
		const Frame *pfr = &p.frames[0];
		if (p.frames.size() > 1) {
			const int vivo = coloreDaDouble(lv[1]);
			const Frame *vicino = nullptr;
			int distanza = 1 << 30;
			for (const Frame &f : p.frames) {
				if (f.colore < 0)
					continue;
				if (f.colore == vivo) {
					vicino = &f;
					distanza = 0;
					break;
				}
				const int dr = abs((f.colore & 255) - (vivo & 255));
				const int dg = abs(((f.colore >> 8) & 255) - ((vivo >> 8) & 255));
				const int db = abs(((f.colore >> 16) & 255) - ((vivo >> 16) & 255));
				const int d = dr + dg + db;
				if (d < distanza) {
					distanza = d;
					vicino = &f;
				}
			}
			if (vicino)
				pfr = vicino;
		}
		double full = pfr->intensita_cotta;
		if (full <= 0.0)
			full = lv[2] * lv[3]; // intensity * intensity_scale (2934)
		const double f = full > 0.0 ? std::min(viva / full, 1.0) : 0.0; // 2940
		if (f < 0.004)
			continue; // 2960-2973
		if (p.tinge) {
			// 2980-3024: a light that tinges is drawn only as its glow disc
			const Frame &fr = *pfr;
			if (!(fr.haBagliore && fr.bagW > 0.0 && fr.bagH > 0.0 && fr.bagPagina >= 0 && fr.bagPagina < nAtlas))
				continue;
			if (!paginaOk(fr.bagPagina))
				continue;
			double bxc, byc;
			if (!proiettaBakePixel(lv[4], lv[5], lv[6], bxc, byc))
				continue;
			const double hw = fr.bagW * 0.5, hh2 = fr.bagH * 0.5;
			Vector2 p[4];
			p[0] = clipPixel((bxc + hw) / bakedW * 2.0 - 1.0, 1.0 - (byc - hh2) / bakedH * 2.0);
			p[1] = clipPixel((bxc - hw) / bakedW * 2.0 - 1.0, 1.0 - (byc - hh2) / bakedH * 2.0);
			p[2] = clipPixel((bxc + hw) / bakedW * 2.0 - 1.0, 1.0 - (byc + hh2) / bakedH * 2.0);
			p[3] = clipPixel((bxc - hw) / bakedW * 2.0 - 1.0, 1.0 - (byc + hh2) / bakedH * 2.0);
			Vector2 uv[4];
			uv[0] = Vector2((float)fr.bagU1, (float)fr.bagV0);
			uv[1] = Vector2((float)fr.bagU0, (float)fr.bagV0);
			uv[2] = Vector2((float)fr.bagU1, (float)fr.bagV1);
			uv[3] = Vector2((float)fr.bagU0, (float)fr.bagV1);
			appendQuad(out, "luci", "quad", Variant((int64_t)fr.bagPagina), p, uv, Color(1, 1, 1, (float)f),
				fr.bagPremoltiplicato ? "add_dst_alpha" : "add");
			continue;
		}
		// 3027-3039: normal light, moved by (dx, dy) when mobile
		double dxp = 0.0, dyp = 0.0;
		if (p.mobile && haVP) {
			double lx, ly, rx, ry;
			if (proiettaBakePixel(lv[4], lv[5], lv[6], lx, ly) && proiettaBakePixel(p.rifX, p.rifY, p.rifZ, rx, ry)) {
				dxp = lx - rx;
				dyp = ly - ry;
			}
		}
		if (!paginaOk(pfr->pagina))
			continue;
		const double fx = pfr->x + dxp;
		const double fy = pfr->y + dyp;
		const double x0 = fx / bakedW * 2.0 - 1.0;
		const double x1 = (fx + pfr->w) / bakedW * 2.0 - 1.0;
		const double y_top = 1.0 - fy / bakedH * 2.0;
		const double y_bot = 1.0 - (fy + pfr->h) / bakedH * 2.0;
		appendDrawQuad(out, "luci", "quad", Variant((int64_t)pfr->pagina), x0, y_bot, x1, y_top, pfr->u0, pfr->v0, pfr->u1, pfr->v1,
			Color(1, 1, 1, (float)f), "add");
	}
}

// Play2D.cpp:3165-3320 DrawFlashers (baked and live), with FlasherOpacity 3100-3110, FlasherAlphaFull 3117-3125,
// FlasherFullOpacity 3130-3136, DrawBakedSprite 3139-3163, GetPlay2DQuad (parts/flasher.cpp 960-976) and
// RenderSetup (parts/flasher.cpp 906-926)
void Play2DDisegnoCpp::disegnaFlashers(Array &out, const Stato &sv, bool overBalls) {
	const char *passo = overBalls ? "flasher_alti" : "flasher_bassi";
	double topBall = -1e9;
	for (int b = 0; b < sv.nBall; b++)
		if (sv.ball[b * 5 + 4] != 0.0)
			topBall = std::max(topBall, sv.ball[b * 5 + 2]);
	for (size_t k = 0; k < flashers.size(); k++) {
		const Flasher &fl = flashers[k];
		const double *v = sv.fla + k * 16;
		// 3103: !m_isVisible || (m_lockedByLS && !m_inPlayState) || m_renderMode != FLASHER || m_color == 0
		if (v[0] == 0.0 || (int)v[1] != 0 || (int)v[2] == 0)
			continue;
		// 3182-3183: (m_height < topBall) == overBalls
		const double altezza = v[5];
		if ((altezza < topBall) == overBalls)
			continue;
		// 3184-3191: drawn by a script part
		if (flaScript.count(fl.nome))
			continue;
		// FlasherOpacity (3100-3110): lightmap ratio on the live intensity
		double alpha_eff = v[3];
		if (sv.flaB[k * 2] != 0) {
			const double lm_i = v[14], lm_s = v[15];
			const double ratio = (lm_i != 0.0 && lm_s != 0.0) ? v[13] / (lm_i * lm_s) : 0.0;
			alpha_eff *= ratio;
		}
		const double scala = v[4];
		const double opacita = std::min(alpha_eff * scala / 100.0, 1.0);
		if (opacita <= 0.0)
			continue;
		auto itC = flaCotti.find(fl.nome);
		if (itC != flaCotti.end()) {
			// 3195-3209: baked flasher
			const double piena = std::min(v[3] * scala / 100.0, 1.0); // FlasherFullOpacity 3130-3136
			const double ff = piena > 0.0 ? std::min(opacita / piena, 1.0) : 0.0;
			if (ff <= 0.0)
				continue;
			const int core = itC->second.first, alone = itC->second.second;
			if (core >= 0 && core < (int)parti.size() && !parti[core].frames.empty())
				appendFrame(out, passo, "quad", parti[core].frames[0].pagina, parti[core].frames[0], Color(1, 1, 1, (float)ff), "mix");
			if (alone >= 0 && alone < (int)parti.size() && !parti[alone].frames.empty())
				appendFrame(out, passo, "quad", parti[alone].frames[0].pagina, parti[alone].frames[0], Color(1, 1, 1, (float)ff), "add");
			continue;
		}
		// 3211-3216: live flasher: image and 4-point quad
		if (sv.flaB[k * 2 + 1] == 0)
			continue;
		if (!fl.haPunti)
			continue;
		const double rx = v[9], ry = v[10], rz = v[11], qalt = v[12];
		const double coZ = cos(rz * PI_GRADI / 180.0), siZ = sin(rz * PI_GRADI / 180.0);
		const double coY = cos(ry * PI_GRADI / 180.0), siY = sin(ry * PI_GRADI / 180.0);
		const double coX = cos(rx * PI_GRADI / 180.0), siX = sin(rx * PI_GRADI / 180.0);
		float wpts[4][3];
		for (int i = 0; i < 4; i++) {
			const double x = fl.pts[i][0] - fl.centro[0];
			const double y = fl.pts[i][1] - fl.centro[1];
			const double x1 = x * coZ - y * siZ;
			const double y1 = x * siZ + y * coZ;
			const double x2 = x1 * coY;
			const double z2 = -x1 * siY;
			const double y3 = y1 * coX - z2 * siX;
			const double z3 = y1 * siX + z2 * coX;
			wpts[i][0] = (float)(x2 + fl.centro[0]);
			wpts[i][1] = (float)(y3 + fl.centro[1]);
			wpts[i][2] = (float)(z3 + qalt);
		}
		// 3217-3236: the four corners in clip space (baking camera, else the live view of the source: identity)
		float clip[4][2];
		for (int i = 0; i < 4; i++) {
			if (haVP) {
				double c[4];
				for (int q = 0; q < 4; q++)
					c[q] = (double)wpts[i][0] * vp[q] + (double)wpts[i][1] * vp[4 + q] + (double)wpts[i][2] * vp[8 + q] + vp[12 + q];
				clip[i][0] = (float)(c[0] / c[3]);
				clip[i][1] = (float)(c[1] / c[3]);
			} else {
				clip[i][0] = wpts[i][0];
				clip[i][1] = wpts[i][1];
			}
		}
		// 3239-3241: under a static part of the table: hidden
		const double qx = ((double)clip[0][0] + (double)clip[1][0] + (double)clip[2][0] + (double)clip[3][0]) * 0.25;
		const double qy = ((double)clip[0][1] + (double)clip[1][1] + (double)clip[2][1] + (double)clip[3][1]) * 0.25;
		if (haVP && tableHeightAt((int)((qx + 1.0) * 0.5 * bakedW), (int)((1.0 - qy) * 0.5 * bakedH)) > altezza + 10.0)
			continue;
		// 3260-3262: FlasherAlphaFull (not clamped), colour and modulate_vs_add
		const double alphaPiena = alpha_eff * scala / 100.0;
		const int colore_i = coloreDaDouble(v[2]);
		const Color col((float)((colore_i & 0xFF) / 255.0), (float)(((colore_i >> 8) & 0xFF) / 255.0),
			(float)(((colore_i >> 16) & 0xFF) / 255.0), (float)alphaPiena);
		const double modula = std::min(std::max(v[6], 0.0001), 0.9999);
		const int addBlend = (int)v[7];
		const int align = (int)v[8];
		// parts/flasher.cpp 906-926 RenderSetup: texture coordinates of the 4 points
		double uvs[4][2];
		if (align == 1) {
			double minx = fl.pts[0][0], miny = fl.pts[0][1], maxx = minx, maxy = miny;
			for (int i = 1; i < 4; i++) {
				minx = std::min(minx, fl.pts[i][0]);
				miny = std::min(miny, fl.pts[i][1]);
				maxx = std::max(maxx, fl.pts[i][0]);
				maxy = std::max(maxy, fl.pts[i][1]);
			}
			const double bw = maxx - minx, bh = maxy - miny;
			for (int i = 0; i < 4; i++) {
				uvs[i][0] = bw != 0.0 ? (fl.pts[i][0] - minx) / bw : 0.0;
				uvs[i][1] = bh != 0.0 ? (fl.pts[i][1] - miny) / bh : 0.0;
			}
		} else {
			const double w = std::max(fl.bordiW, 1e-9), h = std::max(fl.bordiH, 1e-9);
			for (int i = 0; i < 4; i++) {
				uvs[i][0] = fl.pts[i][0] / w;
				uvs[i][1] = fl.pts[i][1] / h;
			}
		}
		Array angoli;
		angoli.resize(4);
		Array uv;
		uv.resize(4);
		Array punti;
		punti.resize(4);
		for (int i = 0; i < 4; i++) {
			angoli[i] = clipPixel(clip[i][0], clip[i][1]);
			uv[i] = Vector2((float)uvs[i][0], (float)uvs[i][1]);
			punti[i] = Vector3(wpts[i][0], wpts[i][1], wpts[i][2]);
		}
		Dictionary extra;
		extra["nome"] = String(fl.nome.c_str());
		extra["immagine"] = (sv.flaS && (int64_t)k < sv.flaS->size()) ? (Variant)(*sv.flaS)[k] : Variant(String());
		extra["modula"] = modula;
		extra["add_blend"] = addBlend;
		extra["punti"] = punti;
		chiudiLotto(out);
		appendCommand(out, String(passo), String("flasher_vivo"), Variant((int64_t)-1), angoli, uv, col, String("flasher_vivo"), extra);
	}
}

// Play2D.cpp:4034-4198 Render: fondo, riposo, pezzi ordinati, luci, flasher bassi, palette, [palline], sopra, flasher alti
Dictionary Play2DDisegnoCpp::comandi(const Dictionary &statoDict) {
	if (!configurato)
		return Dictionary();
	const int nP = (int)parti.size();
	const PackedFloat64Array ballArr = statoDict.get("ball", PackedFloat64Array());
	const PackedFloat64Array pf = statoDict.get("parti_f", PackedFloat64Array());
	const PackedByteArray pb = statoDict.get("parti_b", PackedByteArray());
	const Array ps = statoDict.get("parti_s", Array());
	const PackedFloat64Array reg = statoDict.get("reg", PackedFloat64Array());
	const PackedFloat64Array luciArr = statoDict.get("luci_f", PackedFloat64Array());
	const PackedFloat64Array flaArr = statoDict.get("fla_f", PackedFloat64Array());
	const PackedByteArray flaB = statoDict.get("fla_b", PackedByteArray());
	const Array flaS = statoDict.get("fla_s", Array());
	if (pf.size() < nP * 6 || pb.size() < nP * 2 || ps.size() < nP)
		return Dictionary();
	int regTot = 0;
	int nLuciMax = 0;
	for (int i = 0; i < nP; i++) {
		if (parti[i].kind == K_REGISTRO)
			regTot = std::max(regTot, parti[i].regStart + (int)parti[i].campi.size());
		if (parti[i].luceUidx + 1 > nLuciMax)
			nLuciMax = parti[i].luceUidx + 1;
	}
	if (reg.size() < regTot || luciArr.size() < nLuciMax * 7)
		return Dictionary();
	if (flaArr.size() < (int64_t)flashers.size() * 16 || flaB.size() < (int64_t)flashers.size() * 2 || flaS.size() < (int64_t)flashers.size())
		return Dictionary();
	Stato sv;
	sv.nBall = (int)(ballArr.size() / 5);
	sv.ball = ballArr.ptr();
	sv.pf = pf.ptr();
	sv.pb = pb.ptr();
	sv.reg = reg.ptr();
	sv.luci = luciArr.ptr();
	sv.fla = flaArr.ptr();
	sv.flaB = flaB.ptr();
	sv.ps = &ps;
	sv.flaS = &flaS;
	Array prima;
	if (haFondo)
		appendDrawQuad(prima, "fondo", "quad", Variant(String("fondo")), -1.0, -1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0,
			Color(1, 1, 1, 1), "copia");
	disegnaRestLayer(prima);
	disegnaPezziOrdinati(prima, sv);
	disegnaLuci(prima, sv);
	disegnaFlashers(prima, sv, false);
	disegnaParts(prima, "palette", sv, false, 2, nullptr);
	chiudiLotto(prima);
	Array sopra;
	if (haDistanza) {
		disegnaParts(sopra, "sopra_palline", sv, true, 0, nullptr);
	} else if (haSopra) {
		appendDrawQuad(sopra, "sopra", "quad", Variant(String("sopra")), -1.0, -1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0,
			Color(1, 1, 1, 1), "mix");
	}
	chiudiLotto(sopra);
	Array dopo;
	disegnaFlashers(dopo, sv, true);
	chiudiLotto(dopo);
	Dictionary out;
	out["prima"] = prima;
	out["sopra_palline"] = sopra;
	out["dopo"] = dopo;
	return out;
}
