// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - Play2DPallaCpp (see play2d_palla.h): the ball drawn only where it is visible, copied from
// VUPIICS src/renderer/Play2D.cpp (GPLv3+): DrawBallMasked 1580-2031 (without diagnostics and photos), ProjectBall
// 594-630, SampleBilinear 1552-1578, PoseDepth 198-224, Invert4 561-591, and the bake loading of IsReady
// 1038-1095, 1284-1297. The line numbers next to every block are those of Play2D.cpp.
#include "play2d_palla.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>
#include <cstring>

using namespace godot;

namespace {
constexpr int PATCH = 128; // Play2D.cpp:621
constexpr double PI_PALLINA = 3.14159265358979323846; // M_PI (Play2D.cpp:1870)

// The formula of SampleBilinear (Play2D.cpp:1552-1578) with the y half already done for the row: fy (and by for the
// plastic) do not change along the row, so yc, iy, iy1 and ay are computed once per row and the result is the same.
static inline void BilineareRiga(const uint8_t *const riga0, const uint8_t *const riga1, const int iw, const double fx,
	const float ay, float out[4])
{
	const double xc = std::clamp(fx, 0.0, (double)(iw - 1));
	const int ix = (int)xc, ix1 = std::min(ix + 1, iw - 1);
	const float ax = (float)(xc - (double)ix);
	const uint8_t *const p00 = riga0 + (size_t)ix * 4;
	const uint8_t *const p10 = riga0 + (size_t)ix1 * 4;
	const uint8_t *const p01 = riga1 + (size_t)ix * 4;
	const uint8_t *const p11 = riga1 + (size_t)ix1 * 4;
	for (int k = 0; k < 4; k++) {
		const float a = (float)p00[k] + ((float)p10[k] - (float)p00[k]) * ax;
		const float b = (float)p01[k] + ((float)p11[k] - (float)p01[k]) * ax;
		out[k] = a + (b - a) * ay;
	}
}
} // namespace

void Play2DPallaCpp::_bind_methods()
{
	ClassDB::bind_method(D_METHOD("carica", "cartella_cottura", "larghezza", "altezza", "camera", "inv_vp", "z_vicino"),
		&Play2DPallaCpp::carica);
	ClassDB::bind_method(D_METHOD("imposta_vista", "camera", "inv_vp", "vp", "z_vicino"), &Play2DPallaCpp::imposta_vista);
	ClassDB::bind_method(D_METHOD("maschera", "pos", "raggio", "fotogramma", "pose"), &Play2DPallaCpp::maschera);
}

// Play2D.cpp:561-591: inverse of a 4x4 matrix (rows of m)
bool Play2DPallaCpp::Invert4(const double *m, double *inv)
{
	double a[4][8];
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 8; j++)
			a[i][j] = j < 4 ? m[i * 4 + j] : (j - 4 == i ? 1.0 : 0.0);
	for (int c = 0; c < 4; c++) {
		int piv = c;
		for (int r = c + 1; r < 4; r++)
			if (fabs(a[r][c]) > fabs(a[piv][c]))
				piv = r;
		if (fabs(a[piv][c]) < 1e-12)
			return false;
		std::swap(a[c], a[piv]);
		const double d = a[c][c];
		for (double &v : a[c])
			v /= d;
		for (int r = 0; r < 4; r++)
			if (r != c) {
				const double f = a[r][c];
				for (int j = 0; j < 8; j++)
					a[r][j] -= f * a[c][j];
			}
	}
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			inv[i * 4 + j] = a[i][j + 4];
	return true;
}

// Play2D.cpp:656-672: an image of the package in main memory as RGBA8 (BallImage). False when missing or unreadable.
bool Play2DPallaCpp::LoadCpuImage(const String &path, BallImage &out)
{
	out = BallImage();
	if (path.is_empty() || !FileAccess::file_exists(path))
		return false;
	Ref<Image> img = Image::load_from_file(path);
	if (img.is_null())
		return false;
	if (img->get_format() != Image::FORMAT_RGBA8)
		img->convert(Image::FORMAT_RGBA8);
	const int w = img->get_width();
	const int h = img->get_height();
	if (w <= 0 || h <= 0)
		return false;
	const PackedByteArray dati = img->get_data();
	const size_t n = (size_t)w * (size_t)h * 4;
	if ((size_t)dati.size() < n)
		return false;
	out.w = w;
	out.h = h;
	out.px.resize(n);
	memcpy(out.px.data(), dati.ptr(), n);
	return true;
}

// Play2D.cpp:594-630: ball centre and horizontal radius on screen (clip space) with the baking camera
void Play2DPallaCpp::ProjectBall(const float px, const float py, const float pz, const float r, float &cx, float &cy,
	float &rx) const
{
	if (s_haveVP) {
		auto proj = [](double x, double y, double z, const double *const vp, double &ox, double &oy) {
			double q[4];
			for (int k = 0; k < 4; k++)
				q[k] = x * vp[k] + y * vp[4 + k] + z * vp[8 + k] + vp[12 + k];
			ox = q[0] / q[3];
			oy = q[1] / q[3];
		};
		double x, y, ex, ey;
		proj(px, py, pz, s_vp, x, y);
		proj(px + r, py, pz, s_vp, ex, ey);
		cx = (float)x;
		cy = (float)y;
		rx = (float)fabs(ex - x);
		return;
	}
	// without the baking camera: the live view of TPS is the position itself (Play2DFonte.proietta_viva)
	cx = px;
	cy = py;
	rx = fabsf(r);
}

// Play2D.cpp:198-224: depth map of a pose (n uint16 little endian), cached (8 files), nullptr if missing or unreadable
const uint16_t *Play2DPallaCpp::PoseDepth(const String &cartella, const String &file, const int n)
{
	if (file.is_empty() || n <= 0)
		return nullptr;
	const std::string chiave = file.utf8().get_data();
	const auto it = s_profCache.find(chiave);
	if (it != s_profCache.end())
		return it->second.empty() ? nullptr : it->second.data();
	std::vector<uint16_t> v;
	const String path = cartella.path_join(file);
	if (FileAccess::file_exists(path)) {
		const PackedByteArray raw = FileAccess::get_file_as_bytes(path);
		if ((int64_t)raw.size() >= (int64_t)n * 2) {
			v.resize((size_t)n);
			memcpy(v.data(), raw.ptr(), (size_t)n * 2);
		}
	}
	// 217-222: cache of 8 files, the first is dropped
	while (s_profCache.size() >= 8 && !s_profOrder.empty()) {
		s_profCache.erase(s_profOrder.front());
		s_profOrder.erase(s_profOrder.begin());
	}
	s_profOrder.push_back(chiave);
	std::vector<uint16_t> &slot = s_profCache[chiave];
	slot = std::move(v); // also the failure stays in the cache (empty slot -> nullptr)
	return slot.empty() ? nullptr : slot.data();
}

// Play2D.cpp:1552-1578: bilinear sample of an RGBA8 image at a pixel coordinate (clamped at the edges)
void Play2DPallaCpp::SampleBilinear(const BallImage &img, const double fx, const double fy, float out[4])
{
	const double xc = std::clamp(fx, 0.0, (double)(img.w - 1)), yc = std::clamp(fy, 0.0, (double)(img.h - 1));
	const int ix = (int)xc, iy = (int)yc;
	const int ix1 = std::min(ix + 1, img.w - 1), iy1 = std::min(iy + 1, img.h - 1);
	const float ax = (float)(xc - (double)ix), ay = (float)(yc - (double)iy);
	const uint8_t *const p00 = img.px.data() + ((size_t)iy * img.w + ix) * 4;
	const uint8_t *const p10 = img.px.data() + ((size_t)iy * img.w + ix1) * 4;
	const uint8_t *const p01 = img.px.data() + ((size_t)iy1 * img.w + ix) * 4;
	const uint8_t *const p11 = img.px.data() + ((size_t)iy1 * img.w + ix1) * 4;
	for (int k = 0; k < 4; k++) {
		const float a = (float)p00[k] + ((float)p10[k] - (float)p00[k]) * ax;
		const float b = (float)p01[k] + ((float)p11[k] - (float)p01[k]) * ax;
		out[k] = a + (b - a) * ay;
	}
}

// The atlas page of the ball: the pages used by the frames of the parts «palla» are read by carica (s_ballPages,
// Play2D.cpp:1284-1297); a page asked later (frames built in the tests) is read on first use from the bake folder.
const Play2DPallaCpp::BallImage *Play2DPallaCpp::pagina_pallina(const int pg)
{
	const auto it = s_ballPages.find(pg);
	if (it != s_ballPages.end())
		return &it->second;
	if (s_pagine_fallite.count(pg))
		return nullptr;
	const String fp = s_cartella.path_join(pg ? String("atlas_") + String::num_int64(pg) + ".png" : String("atlas.png"));
	BallImage img;
	if (!LoadCpuImage(fp, img)) {
		s_pagine_fallite.insert(pg);
		return nullptr;
	}
	return &(s_ballPages[pg] = std::move(img));
}

// IsReady 1038-1095 and 1284-1297: the maps of the bake and the ball images in main memory
bool Play2DPallaCpp::carica(const String &cartella_cottura, const int64_t larghezza, const int64_t altezza,
	const PackedFloat64Array &camera, const PackedFloat64Array &inv_vp, const double z_vicino)
{
	// Release 1397-1400, 1422: the maps and the images of the previous bake are dropped
	s_dist.clear();
	s_distOpaque.clear();
	s_trasp.clear();
	s_plasticaPiu = BallImage();
	s_plasticaMeno = BallImage();
	s_ballPages.clear();
	s_pagine_fallite.clear();
	s_ballSimple = BallImage();
	s_profCache.clear();
	s_profOrder.clear();
	s_cartella = cartella_cottura;
	s_profFolder = cartella_cottura.utf8().get_data(); // 1142: s_profFolder
	s_bakedW = (float)larghezza; // 1115-1116: s_bakedW / s_bakedH
	s_bakedH = (float)altezza;
	// 1043-1051: camera, inv_vp, z_vicino and the baking view-projection (vp = inverse of inv_vp)
	for (int k = 0; k < 3; k++)
		s_cam[k] = k < camera.size() ? camera[k] : 0.0;
	for (int k = 0; k < 16; k++)
		s_invVP[k] = k < inv_vp.size() ? inv_vp[k] : 0.0;
	s_zNear = z_vicino;
	double inv[16];
	for (int k = 0; k < 16; k++)
		inv[k] = s_invVP[k];
	s_haveVP = Invert4(inv, s_vp);
	// 1028-1029: play2d.json
	const String p_json = cartella_cottura.path_join("play2d.json");
	if (!FileAccess::file_exists(p_json))
		return false;
	const Variant js = JSON::parse_string(FileAccess::get_file_as_string(p_json));
	if (js.get_type() != Variant::DICTIONARY)
		return false;
	const Dictionary j = js;
	// 1052-1064: distanza.bin, one float per baked pixel; the file must be exactly w*h*4 bytes
	const int w = (int)larghezza, h = (int)altezza;
	if (w > 0 && h > 0) {
		const size_t npix = (size_t)w * (size_t)h;
		const PackedByteArray db = FileAccess::get_file_as_bytes(cartella_cottura.path_join("distanza.bin"));
		if ((size_t)db.size() == npix * 4) {
			s_dist.resize(npix);
			memcpy(s_dist.data(), db.ptr(), npix * 4);
			// 1068-1097: transparency map (s_distOpaque and s_trasp), only when distanza.bin is usable
			const Variant trv = j.get("trasparenza", Variant());
			if (trv.get_type() == Variant::DICTIONARY) {
				const Dictionary tj = trv;
				const String ft = tj.get("file", String("trasparenza.bin"));
				const String fo = tj.get("distanza_opaca", String("distanza_opaca.bin"));
				const int64_t byte_pixel = (int64_t)tj.get("byte_pixel", 1);
				const PackedByteArray op = FileAccess::get_file_as_bytes(cartella_cottura.path_join(fo));
				const PackedByteArray tr = FileAccess::get_file_as_bytes(cartella_cottura.path_join(ft));
				if ((size_t)op.size() >= npix * 4 && (size_t)tr.size() >= npix && byte_pixel == 1) {
					s_distOpaque.resize(npix);
					memcpy(s_distOpaque.data(), op.ptr(), npix * 4);
					s_trasp.resize(npix);
					memcpy(s_trasp.data(), tr.ptr(), npix);
					// 1089-1095: colour of the plastic V = C0 - t*T (positive and negative part)
					const String pp = tj.get("plastica_piu", String());
					const String pm = tj.get("plastica_meno", String());
					if (!pp.is_empty() && !pm.is_empty()) {
						LoadCpuImage(cartella_cottura.path_join(pp), s_plasticaPiu);
						LoadCpuImage(cartella_cottura.path_join(pm), s_plasticaMeno);
					}
				}
			}
		}
	}
	// 1284-1297: the pixels of the ball images in main memory, for the pages the frames of the parts «palla» use,
	// plus palla.png (the plain ball)
	const Variant pv = j.get("parti", Variant());
	if (pv.get_type() == Variant::ARRAY) {
		const Array parti = pv;
		std::set<int> pagine;
		for (int64_t i = 0; i < parti.size(); i++) {
			const Variant spv = parti[i];
			if (spv.get_type() != Variant::DICTIONARY)
				continue;
			const Dictionary sp = spv;
			if ((String)sp.get("tipo", String()) != String("palla"))
				continue;
			const Variant fv = sp.get("fotogrammi", Variant());
			if (fv.get_type() != Variant::ARRAY)
				continue;
			const Array frames = fv;
			for (int64_t k = 0; k < frames.size(); k++) {
				const Variant frv = frames[k];
				if (frv.get_type() != Variant::DICTIONARY)
					continue;
				pagine.insert((int)(int64_t)((Dictionary)frv).get("pagina", 0));
			}
		}
		for (const int pg : pagine) {
			const String fp = cartella_cottura.path_join(pg ? String("atlas_") + String::num_int64(pg) + ".png"
															: String("atlas.png"));
			BallImage img;
			if (LoadCpuImage(fp, img))
				s_ballPages[pg] = std::move(img);
		}
	}
	LoadCpuImage(cartella_cottura.path_join("palla.png"), s_ballSimple);
	return !s_dist.empty();
}

void Play2DPallaCpp::imposta_vista(const PackedFloat64Array &camera, const PackedFloat64Array &inv_vp,
	const PackedFloat64Array &vp, const double z_vicino)
{
	for (int k = 0; k < 3; k++)
		s_cam[k] = k < camera.size() ? camera[k] : 0.0;
	for (int k = 0; k < 16; k++) {
		s_invVP[k] = k < inv_vp.size() ? inv_vp[k] : 0.0;
		s_vp[k] = k < vp.size() ? vp[k] : 0.0;
	}
	s_zNear = z_vicino;
	s_haveVP = vp.size() == 16;
}

// DrawBallMasked 1580-2031 without diagnostics and photos (s_fotoTraspNascosta = false)
Dictionary Play2DPallaCpp::maschera(const Vector3 &pos, const double raggio, const Dictionary &fotogramma,
	const Array &pose)
{
	Dictionary out;
	if (s_dist.empty()) { // 1582-1583
		out["disegna"] = false;
		out["intera"] = false;
		out["fotogramma"] = Variant();
		return out;
	}
	const int W = (int)s_bakedW, H = (int)s_bakedH; // 1584
	const float px = (float)pos.x, py = (float)pos.y, pz = (float)pos.z; // 1585: the vec3 of Play2D is float
	const float r = (float)raggio; // 1586
	float c_x, c_y, rx;
	ProjectBall(px, py, pz, r, c_x, c_y, rx); // 1589
	// 1591: ry = s_haveVP ? rx * s_bakedW / s_bakedH : ... (float arithmetic as in the C++)
	const float ry = rx * s_bakedW / s_bakedH;
	// 1593-1604: the frame chosen by BallBestFrame (passed by the caller) and its pixels in main memory
	const BallImage *img = nullptr;
	float u0 = 0.f, v0 = 0.f, u1 = 1.f, v1 = 1.f;
	const bool ha_fotogramma = !fotogramma.is_empty();
	if (ha_fotogramma) {
		const int pg = (int)(int64_t)fotogramma.get("pagina", 0);
		img = pagina_pallina(pg);
		u0 = (float)(double)fotogramma.get("u0", 0.0);
		v0 = (float)(double)fotogramma.get("v0", 0.0);
		u1 = (float)(double)fotogramma.get("u1", 1.0);
		v1 = (float)(double)fotogramma.get("v1", 1.0);
	} else if (!s_ballSimple.px.empty())
		img = &s_ballSimple;
	auto foto = [&]() {
		if (ha_fotogramma)
			out["fotogramma"] = fotogramma;
		else
			out["fotogramma"] = Variant();
	};
	if (!img || rx <= 0.f || ry <= 0.f) { // 1605-1617: drawn whole (DrawBall)
		out["disegna"] = true;
		out["intera"] = true;
		foto();
		out["cx"] = (double)c_x;
		out["cy"] = (double)c_y;
		out["rx"] = (double)rx;
		out["ry"] = (double)ry;
		return out;
	}
	// 1619-1621: rectangle of baked pixels under the projected ball disc, one pixel wider (float as in the C++)
	const int x0 = std::max(0, (int)floorf((c_x - rx + 1.f) * 0.5f * (float)W) - 1),
			  x1 = std::min(W, (int)ceilf((c_x + rx + 1.f) * 0.5f * (float)W) + 1);
	const int y0 = std::max(0, (int)floorf((1.f - (c_y + ry)) * 0.5f * (float)H) - 1),
			  y1 = std::min(H, (int)ceilf((1.f - (c_y - ry)) * 0.5f * (float)H) + 1);
	const int w = std::min(x1 - x0, PATCH), h = std::min(y1 - y0, PATCH);
	if (w <= 0 || h <= 0) { // 1622-1623
		out["disegna"] = false;
		out["intera"] = false;
		foto();
		out["cx"] = (double)c_x;
		out["cy"] = (double)c_y;
		out["rx"] = (double)rx;
		out["ry"] = (double)ry;
		return out;
	}
	const double rr = (double)r; // 1624: the real radius
	// 1626-1627: all the ray geometry in double
	const double oc[3] = { (double)px - s_cam[0], (double)py - s_cam[1], (double)pz - s_cam[2] };
	const double oc2 = oc[0] * oc[0] + oc[1] * oc[1] + oc[2] * oc[2];
	const double *const m = s_invVP; // row vector convention: [x y z 1] * m
	// 1629-1630: cover of each baked pixel of the rectangle (0..255) and 1 where the cover comes from a see-through part.
	// Zeroed for every call (Play2DPalla.maschera starts the same way: no value left from the previous ball).
	static thread_local uint8_t hit[PATCH * PATCH];
	static thread_local uint8_t traspHit[PATCH * PATCH];
	memset(hit, 0, sizeof(hit));
	memset(traspHit, 0, sizeof(traspHit));
	int nDisc = 0, nBehind = 0; // 1649 (solo i conteggi)
	for (int y = 0; y < h; y++) {
		const double Y = 1.0 - ((double)(y0 + y) + 0.5) / (double)H * 2.0; // 1703
		for (int x = 0; x < w; x++) {
			const double X = ((double)(x0 + x) + 0.5) / (double)W * 2.0 - 1.0; // 1704
			double q[4];
			for (int k = 0; k < 4; k++)
				q[k] = X * m[k] + Y * m[4 + k] + s_zNear * m[8 + k] + m[12 + k]; // 1707-1708
			const double d[3] = { q[0] / q[3] - s_cam[0], q[1] / q[3] - s_cam[1], q[2] / q[3] - s_cam[2] }; // 1708
			const double len = sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]); // 1709-1710
			uint8_t &c = hit[y * PATCH + x];
			c = 0;
			if (len <= 0.0) // 1712-1714
				continue;
			const double b = (oc[0] * d[0] + oc[1] * d[1] + oc[2] * d[2]) / len; // 1720
			// 1722-1726: only the REAL ball hides anything
			const double discReal = b * b - (oc2 - rr * rr);
			if (discReal <= 0.0)
				continue; // the ray misses the ball: nothing of the ball is here
			nDisc++;
			const size_t i = (size_t)(y0 + y) * W + (x0 + x); // 1731
			const double hitDist = b - sqrt(discReal) - 0.5; // 1732
			traspHit[y * PATCH + x] = 0;
			if ((double)s_dist[i] < hitDist) { // 1741: the table is in front of the ball surface
				nBehind++;
				c = 255;
				// 1751-1767: see-through part in front of the ball and the opaque table behind the ball: the ball shows
				// through it, cover 0 and traspHit 1 (s_fotoTraspNascosta is always false here)
				const bool soloTrasp = !s_trasp.empty() && !s_distOpaque.empty() && s_trasp[i] > 0 && s_trasp[i] < 255
					&& (double)s_distOpaque[i] >= hitDist;
				if (soloTrasp) {
					c = 0;
					traspHit[y * PATCH + x] = 1;
				}
			}
		}
	}
	// 1863-1889: coherence check: less than half of the projected disc found by the rays -> the whole projected disc
	// is covered
	const double rPixPalla = (double)rx * 0.5 * (double)W; // 1868
	bool coerente = true;
	if ((double)nDisc < 0.5 * PI_PALLINA * rPixPalla * rPixPalla) { // 1870
		const double cxp = ((double)c_x + 1.0) * 0.5 * (double)W, cyp = (1.0 - (double)c_y) * 0.5 * (double)H; // 1880
		for (int y = 0; y < h; y++)
			for (int x = 0; x < w; x++) {
				const double dx = (double)(x0 + x) - cxp, dy = (double)(y0 + y) - cyp;
				if (dx * dx + dy * dy <= rPixPalla * rPixPalla)
					hit[y * PATCH + x] = 255; // 1885-1886
			}
		coerente = false; // 1888
	}
	// 1897-1941: the POSES of the moving parts with a depth map (R21A): the pose drawn in THIS frame covers the ball
	int posaCoperti = 0;
	struct Posaf {
		float x = 0.f, y = 0.f, w = 0.f, h = 0.f;
		bool haProf = false;
		float base = 0.f, scala = 0.25f, opacita = 1.f;
		String file, cartella;
	};
	for (int64_t ip = 0; ip < pose.size(); ip++) {
		const Variant pv = pose[ip];
		if (pv.get_type() != Variant::DICTIONARY)
			continue;
		const Dictionary pd = pv;
		Posaf pf;
		pf.haProf = (bool)pd.get("ha_prof", false);
		pf.x = (float)(double)pd.get("x", 0.0);
		pf.y = (float)(double)pd.get("y", 0.0);
		pf.w = (float)(double)pd.get("w", 0.0);
		pf.h = (float)(double)pd.get("h", 0.0);
		pf.base = (float)(double)pd.get("base", 0.0);
		pf.scala = (float)(double)pd.get("scala", 0.25);
		pf.opacita = (float)(double)pd.get("opacita", 1.0);
		pf.file = pd.get("file", String());
		pf.cartella = pd.get("cartella", String());
		if (pf.cartella.is_empty())
			pf.cartella = s_cartella;
		if (!pf.haProf || pf.opacita < 0.999f || pf.w <= 0.f || pf.h <= 0.f) // 1905
			continue;
		const int fx0 = (int)lroundf(pf.x), fy0 = (int)lroundf(pf.y), fw = (int)lroundf(pf.w),
				  fh = (int)lroundf(pf.h); // 1907
		const int ax0 = std::max(x0, fx0), ax1 = std::min(x0 + w, fx0 + fw); // 1908-1909
		const int ay0 = std::max(y0, fy0), ay1 = std::min(y0 + h, fy0 + fh);
		if (fw <= 0 || fh <= 0 || ax1 <= ax0 || ay1 <= ay0) // 1910-1911
			continue; // the pose does not cross the ball: nothing to read, nothing to pay
		const uint16_t *const mappa = PoseDepth(pf.cartella, pf.file, fw * fh); // 1912
		if (!mappa) // 1913-1914
			continue;
		for (int y = ay0; y < ay1; y++)
			for (int x = ax0; x < ax1; x++) {
				const uint16_t v = mappa[(size_t)(y - fy0) * fw + (x - fx0)]; // 1918
				if (!v) // 1919-1920
					continue; // the pose does not cover this pixel
				const double Xp = ((double)x + 0.5) / (double)W * 2.0 - 1.0,
							 Yp = 1.0 - ((double)y + 0.5) / (double)H * 2.0; // 1921
				double qp[4];
				for (int k = 0; k < 4; k++)
					qp[k] = Xp * m[k] + Yp * m[4 + k] + s_zNear * m[8 + k] + m[12 + k]; // 1923-1924
				const double dp[3] = { qp[0] / qp[3] - s_cam[0], qp[1] / qp[3] - s_cam[1], qp[2] / qp[3] - s_cam[2] }; // 1925
				const double lp = sqrt(dp[0] * dp[0] + dp[1] * dp[1] + dp[2] * dp[2]); // 1926
				if (lp <= 0.0) // 1927-1928
					continue;
				const double bp = (oc[0] * dp[0] + oc[1] * dp[1] + oc[2] * dp[2]) / lp; // 1929
				const double disc = bp * bp - (oc2 - rr * rr); // 1930
				if (disc <= 0.0) // 1931-1932
					continue; // this pixel is not on the ball
				const double hitPosa = bp - sqrt(disc) - 0.5; // 1933
				const double distPosa = (double)pf.base - (double)v * (double)pf.scala; // 1934
				if (distPosa < hitPosa) { // 1935
					hit[(size_t)(y - y0) * PATCH + (x - x0)] = 255; // 1937: the pose is in front of the ball: hidden
					posaCoperti++;
				}
			}
	}
	// 1945-1951: the table is in front of NO pixel, the ray geometry is trustworthy and no pose is in front: the ball
	// goes the normal road (DrawBall)
	if (nBehind == 0 && coerente && posaCoperti == 0) {
		out["disegna"] = true;
		out["intera"] = true;
		foto();
		out["cx"] = (double)c_x;
		out["cy"] = (double)c_y;
		out["rx"] = (double)rx;
		out["ry"] = (double)ry;
		out["n_disco"] = nDisc;
		out["n_davanti"] = 0;
		out["coerente"] = true;
		out["posa"] = 0;
		return out;
	}
	// 1962-2015: per pixel: the ball image place it has in DrawBall, colour as it is, alpha scaled by (1 - cover)
	const double pw = (double)img->w, ph = (double)img->h;
	int nascosti = 0, visibili = 0;
	std::vector<uint8_t> pixels((size_t)w * (size_t)h * 4, 0);
	const bool ha_plastica = !s_plasticaPiu.px.empty() && !s_plasticaMeno.px.empty(); // 1988
	for (int y = 0; y < h; y++) {
		const double Y = 1.0 - ((double)(y0 + y) + 0.5) / (double)H * 2.0; // 1967
		const double ty = ((double)c_y + (double)ry - Y) / (2.0 * (double)ry); // 1968: 0 = top row of the ball image
		const double fy = ((double)v0 + ty * ((double)v1 - (double)v0)) * ph - 0.5; // 1969
		// 1552-1557: the y half of SampleBilinear for the ball image (fy is the same along the row)
		const double yc = std::clamp(fy, 0.0, (double)(img->h - 1));
		const int iy = (int)yc, iy1 = std::min(iy + 1, img->h - 1);
		const float ay = (float)(yc - (double)iy);
		const uint8_t *const riga_img0 = img->px.data() + (size_t)iy * (size_t)img->w * 4;
		const uint8_t *const riga_img1 = img->px.data() + (size_t)iy1 * (size_t)img->w * 4;
		// 1998-2000: by = (y0 + y) + 0.5 is the same along the row: the y half of the two plastic samples is done here
		const double by = (double)(y0 + y) + 0.5;
		const uint8_t *riga_piu0 = nullptr, *riga_piu1 = nullptr, *riga_meno0 = nullptr, *riga_meno1 = nullptr;
		float ayp = 0.f, aym = 0.f;
		if (ha_plastica) {
			const double ycp = std::clamp(by, 0.0, (double)(s_plasticaPiu.h - 1));
			const int iyp = (int)ycp, iyp1 = std::min(iyp + 1, s_plasticaPiu.h - 1);
			ayp = (float)(ycp - (double)iyp);
			riga_piu0 = s_plasticaPiu.px.data() + (size_t)iyp * (size_t)s_plasticaPiu.w * 4;
			riga_piu1 = s_plasticaPiu.px.data() + (size_t)iyp1 * (size_t)s_plasticaPiu.w * 4;
			const double ycm = std::clamp(by, 0.0, (double)(s_plasticaMeno.h - 1));
			const int iym = (int)ycm, iym1 = std::min(iym + 1, s_plasticaMeno.h - 1);
			aym = (float)(ycm - (double)iym);
			riga_meno0 = s_plasticaMeno.px.data() + (size_t)iym * (size_t)s_plasticaMeno.w * 4;
			riga_meno1 = s_plasticaMeno.px.data() + (size_t)iym1 * (size_t)s_plasticaMeno.w * 4;
		}
		for (int x = 0; x < w; x++) {
			uint8_t *const o = &pixels[((size_t)y * w + x) * 4];
			const uint8_t cov = hit[y * PATCH + x]; // 1974
			nascosti += cov > 0 ? 1 : 0;
			if (cov >= 255) { // 1976-1982: fully hidden: nothing of the ball is drawn here
				o[0] = o[1] = o[2] = o[3] = 0;
				continue;
			}
			const double X = ((double)(x0 + x) + 0.5) / (double)W * 2.0 - 1.0; // 1983
			const double tx = (X - ((double)c_x - (double)rx)) / (2.0 * (double)rx); // 1984
			const double fx = ((double)u0 + tx * ((double)u1 - (double)u0)) * pw - 0.5; // 1985
			float s[4];
			BilineareRiga(riga_img0, riga_img1, img->w, fx, ay, s); // 1987 (SampleBilinear)
			if (traspHit[y * PATCH + x] && ha_plastica) { // 1988-2004
				// R17H: colour t*B + V with V = plastica_piu - plastica_meno and t = trasparenza / 254
				const size_t ib = (size_t)(y0 + y) * W + (size_t)(x0 + x);
				const float t = std::clamp((float)s_trasp[ib] / 254.f, 0.f, 1.f);
				float dp[4], dm[4];
				const double bx = (double)(x0 + x) + 0.5;
				BilineareRiga(riga_piu0, riga_piu1, s_plasticaPiu.w, bx, ayp, dp); // 1999 (SampleBilinear)
				BilineareRiga(riga_meno0, riga_meno1, s_plasticaMeno.w, bx, aym, dm); // 2000 (SampleBilinear)
				s[0] = s[0] * t + dp[0] - dm[0];
				s[1] = s[1] * t + dp[1] - dm[1];
				s[2] = s[2] * t + dp[2] - dm[2];
			}
			// 2005-2008: colour rounded and clamped 0..255; alpha = s[3] * (255 - cov) / 255
			o[0] = (uint8_t)std::clamp((int)lroundf(s[0]), 0, 255);
			o[1] = (uint8_t)std::clamp((int)lroundf(s[1]), 0, 255);
			o[2] = (uint8_t)std::clamp((int)lroundf(s[2]), 0, 255);
			o[3] = (uint8_t)std::clamp((int)lroundf(s[3] * (float)(255 - cov) / 255.f), 0, 255);
			visibili += o[3] > 0 ? 1 : 0; // 2009
		}
	}
	auto pixel_bytes = [&]() {
		PackedByteArray pba;
		pba.resize((int64_t)pixels.size());
		if (!pixels.empty())
			memcpy(pba.ptrw(), pixels.data(), pixels.size());
		return pba;
	};
	if (visibili == 0) { // 2016-2021: nothing of the ball can be seen: no quad to draw
		out["disegna"] = false;
		out["intera"] = false;
		foto();
		out["x0"] = x0;
		out["y0"] = y0;
		out["w"] = w;
		out["h"] = h;
		out["pixel"] = PackedByteArray();
		out["n_disco"] = nDisc;
		out["n_davanti"] = nBehind;
		out["nascosti"] = nascosti;
		out["visibili"] = 0;
		out["coerente"] = coerente;
		out["posa"] = posaCoperti;
		return out;
	}
	// 2022-2030: the patch is drawn on the rectangle (x0, y0, w, h); pixels RGBA8 row by row, w x h
	out["disegna"] = true;
	out["intera"] = false;
	foto();
	out["cx"] = (double)c_x;
	out["cy"] = (double)c_y;
	out["rx"] = (double)rx;
	out["ry"] = (double)ry;
	out["x0"] = x0;
	out["y0"] = y0;
	out["w"] = w;
	out["h"] = h;
	out["pixel"] = pixel_bytes();
	out["n_disco"] = nDisc;
	out["n_davanti"] = nBehind;
	out["nascosti"] = nascosti;
	out["visibili"] = visibili;
	out["coerente"] = coerente;
	out["posa"] = posaCoperti;
	return out;
}
