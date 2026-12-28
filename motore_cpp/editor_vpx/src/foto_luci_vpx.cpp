// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - PRO editor GDExtension: the image of a light over the finished table (28/12/2026). See foto_luci_vpx.h.
#include "foto_luci_vpx.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

// what the unchanged extract of Export2D.cpp names
enum { TM_REINHARD = 0, TM_AGX = 1, TM_FILMIC = 2, TM_NEUTRAL = 3 };
static struct
{
   float luminosita = 1.f, contrasto = 1.f, saturazione = 1.f, esposizione = 1.f;
   int mapper = TM_AGX;
} s_pic;
// parameters of the AgX curve (fs_pp_tonemap.sc): contrast, toe, slope, shoulder
static void PrecompAgXTonemap(float *prm)
{
	const float inc = 0.18f, con = 1.25f, bianco = 16.29f;
	const float p = std::pow(inc, con);
	const float toe = (1.f / inc - 1.f) * p, den = p + toe;
	prm[0] = con;
	prm[1] = toe;
	prm[2] = con * std::pow(inc, con - 1.f) * toe / (den * den);
	prm[3] = (bianco - inc) * (bianco - inc) / (1.f - inc) * prm[2];
}
#include "renderer/bagliore.h"

namespace godot {

static constexpr float PIXEL_BAGLIORE = 8.f; // baked pixels per texel of the bloom buffer (1/4 of the frame, image at twice the frame)
static constexpr int SCALA = 4; // the halo is stored at 1/4 per side

static float da_srgb(float c)
{
	return c <= 0.04045f ? c / 12.92f : std::pow((c + 0.055f) / 1.055f, 2.4f);
}

static void colore(int64_t c, float *o)
{
	for (int k = 0; k < 3; k++)
		o[k] = (float)((c >> (8 * k)) & 255) / 255.f;
}

void FotoLuciVPX::_bind_methods()
{
	ClassDB::bind_method(D_METHOD("prepara", "scena"), &FotoLuciVPX::prepara);
	ClassDB::bind_method(D_METHOD("luce", "luce"), &FotoLuciVPX::luce);
	ClassDB::bind_static_method("FotoLuciVPX", D_METHOD("toni", "lineare", "tono", "esposizione"), &FotoLuciVPX::toni);
}

PackedByteArray FotoLuciVPX::toni(const PackedFloat32Array &lineare, int tono, float esposizione)
{
	s_pic.mapper = tono;
	s_pic.esposizione = esposizione;
	PackedByteArray out;
	out.resize(lineare.size() / 3 * 3);
	for (int64_t i = 0; i + 2 < lineare.size(); i += 3)
		Tonemap(lineare.ptr() + i, out.ptrw() + i);
	return out;
}

void FotoLuciVPX::prepara(const Dictionary &s)
{
	const Dictionary cam = s.get("camera", Dictionary());
	m_w = (int)cam.get("w", 0);
	m_h = (int)cam.get("h", 0);
	m_k = (double)cam.get("k", 0.0);
	m_cx = (double)cam.get("cx", 0.0);
	m_cy = (double)cam.get("cy", 0.0);
	m_cz = (double)cam.get("cz", 0.0);
	m_opaca = s.get("opaca", PackedFloat32Array());
	m_tutto = s.get("tutto", PackedFloat32Array());
	m_passa = s.get("passa", PackedByteArray());
	m_bloom = (float)s.get("bagliore", 0.0);
	s_pic.mapper = (int)s.get("tono", TM_AGX);
	s_pic.esposizione = (float)s.get("esposizione", 1.0);
	const size_t n = (size_t)m_w * m_h;
	float tab[256];
	for (int i = 0; i < 256; i++)
	{
		const float x = da_srgb((float)i / 255.f);
		tab[i] = x / std::max(1.f - x, 1.f / 512.f);
	}
	m_lin.assign(n * 3, 0.f);
	const PackedByteArray lin = s.get("lineare", PackedByteArray());
	if ((size_t)lin.size() >= n * 4)
		for (size_t i = 0; i < n; i++)
			for (int k = 0; k < 3; k++)
				m_lin[i * 3 + k] = tab[lin[i * 4 + k]] * (float)lin[i * 4 + 3] / 255.f;
	m_tras.clear();
	const PackedByteArray tras = s.get("trasmessa", PackedByteArray());
	if ((size_t)tras.size() >= n * 4)
	{
		m_tras.resize(n * 3);
		for (size_t i = 0; i < n; i++)
			for (int k = 0; k < 3; k++)
				m_tras[i * 3 + k] = (float)tras[i * 4 + k] / 255.f * (float)tras[i * 4 + 3] / 255.f;
	}
	m_ref.clear();
	if (m_bloom > 0.f)
	{
		std::vector<float> b;
		BloomVPX(m_lin.data(), m_w, m_h, PIXEL_BAGLIORE, PIXEL_BAGLIORE, m_bloom, b);
		m_ref.resize(n * 3);
		for (size_t i = 0; i < n; i++)
		{
			const float v[3] = { m_lin[i * 3] + b[i * 3], m_lin[i * 3 + 1] + b[i * 3 + 1], m_lin[i * 3 + 2] + b[i * 3 + 2] };
			uint8_t t[3];
			Tonemap(v, t);
			for (int k = 0; k < 3; k++)
				m_ref[i * 3 + k] = t[k];
		}
	}
}

// kernel BLUR_19 of fs_pp_blur.sc (the transmitted light is blurred with it, RenderView::DrawBulbLightBuffer)
static void sfuma_19(std::vector<float> &b, int w, int h)
{
	static constexpr float OFF[5] = { 0.65323f, 2.42572f, 4.36847f, 6.31470f, 8.26547f };
	static constexpr float WGT[5] = { 0.19923f, 0.18937f, 0.08396f, 0.02337f, 0.00408f };
	std::vector<float> tmp(b.size());
	for (int giro = 0; giro < 2; giro++)
	{
		const std::vector<float> &da = giro == 0 ? b : tmp;
		std::vector<float> &a = giro == 0 ? tmp : b;
		for (int y = 0; y < h; y++)
			for (int x = 0; x < w; x++)
			{
				float acc[3] = { 0.f, 0.f, 0.f }, p[3], q[3];
				for (int i = 0; i < 5; i++)
				{
					const float ox = giro == 0 ? OFF[i] : 0.f, oy = giro == 0 ? 0.f : OFF[i];
					BloomSample(da.data(), w, h, x + 0.5f + ox, y + 0.5f + oy, p);
					BloomSample(da.data(), w, h, x + 0.5f - ox, y + 0.5f - oy, q);
					for (int k = 0; k < 3; k++)
						acc[k] += (p[k] + q[k]) * WGT[i];
				}
				memcpy(&a[((size_t)y * w + x) * 3], acc, sizeof(acc));
			}
	}
}

static Dictionary immagine(const std::vector<uint8_t> &px, int w, int h, int x0, int y0, int scala)
{
	int ax = w, ay = h, bx = -1, by = -1;
	for (int y = 0; y < h; y++)
		for (int x = 0; x < w; x++)
		{
			const uint8_t *p = &px[((size_t)y * w + x) * 4];
			if (p[0] | p[1] | p[2])
			{
				ax = std::min(ax, x);
				bx = std::max(bx, x);
				ay = std::min(ay, y);
				by = std::max(by, y);
			}
		}
	Dictionary d;
	if (bx < ax)
		return d;
	PackedByteArray out;
	out.resize((int64_t)(bx - ax + 1) * (by - ay + 1) * 4);
	for (int y = ay; y <= by; y++)
		memcpy(out.ptrw() + (int64_t)(y - ay) * (bx - ax + 1) * 4, &px[((size_t)y * w + ax) * 4], (size_t)(bx - ax + 1) * 4);
	d["x"] = x0 + ax * scala;
	d["y"] = y0 + ay * scala;
	d["w"] = (bx - ax + 1) * scala;
	d["h"] = (by - ay + 1) * scala;
	d["immagine"] = Image::create_from_data(bx - ax + 1, by - ay + 1, false, Image::FORMAT_RGBA8, out);
	return d;
}

// l: vertici/indici (the polygon, already at its height), centro (Vector3), raggio, potenza, colore, colore2, intensita,
// lampadina, modula, trasmissione, immagine (Image or null, already sRGB), larghezza/altezza of the table for its coordinates,
// stessa_immagine (the piece below has the same image), bulbo (radius of the drawn bulb, 0 = none), bulbo_z
Dictionary FotoLuciVPX::luce(const Dictionary &l) const
{
	Dictionary esito;
	const PackedVector3Array ver = l.get("vertici", PackedVector3Array());
	const PackedInt32Array ind = l.get("indici", PackedInt32Array());
	if (m_lin.empty() || ver.is_empty() || ind.size() < 3)
		return esito;
	const float intens = (float)l.get("intensita", 0.0);
	const float raggio = std::max((float)l.get("raggio", 1.0), 0.1f), potenza = (float)l.get("potenza", 2.0);
	const bool lampadina = (bool)l.get("lampadina", true);
	const float modula = std::clamp((float)l.get("modula", 0.9), 0.0001f, 0.9999f);
	const float trasm = lampadina ? (float)l.get("trasmissione", 0.0) : 0.f;
	const Vector3 c = l.get("centro", Vector3());
	float c1[3], c2[3];
	colore((int64_t)l.get("colore", 0xFFFFFF), c1);
	colore((int64_t)l.get("colore2", 0xFFFFFF), c2);
	const Ref<Image> img = l.get("immagine", Variant());
	const bool con_img = !lampadina && img.is_valid() && !img->is_empty();
	const float tl = std::max((float)l.get("larghezza", 1.0), 1.f), ta = std::max((float)l.get("altezza", 1.0), 1.f);
	const float bulbo = (float)l.get("bulbo", 0.0), bulbo_z = (float)l.get("bulbo_z", 0.0);

	// rectangle of the polygon in pixels, with room for the blur of the transmitted light
	const double z = ver[0].z, ff = m_k * m_cz / (m_cz - z);
	double mnx = 1e9, mny = 1e9, mxx = -1e9, mxy = -1e9;
	std::vector<double> px(ver.size()), py(ver.size());
	for (int i = 0; i < ver.size(); i++)
	{
		px[i] = m_w * 0.5 + (ver[i].x - m_cx) * ff;
		py[i] = m_h * 0.5 + (ver[i].y - m_cy) * ff;
		mnx = std::min(mnx, px[i]);
		mxx = std::max(mxx, px[i]);
		mny = std::min(mny, py[i]);
		mxy = std::max(mxy, py[i]);
	}
	const int margine = trasm > 0.f ? (int)std::ceil(8.3 * PIXEL_BAGLIORE) + 4 : 1;
	const int x0 = std::max(0, (int)std::floor(mnx) - margine), y0 = std::max(0, (int)std::floor(mny) - margine);
	const int x1 = std::min(m_w - 1, (int)std::ceil(mxx) + margine), y1 = std::min(m_h - 1, (int)std::ceil(mxy) + margine);
	if (x1 < x0 || y1 < y0)
		return esito;
	const int w = x1 - x0 + 1, h = y1 - y0 + 1;
	std::vector<uint8_t> dentro((size_t)w * h, 0);
	for (int t = 0; t + 2 < ind.size(); t += 3)
	{
		const int a = ind[t], b = ind[t + 1], d = ind[t + 2];
		if (a < 0 || b < 0 || d < 0 || a >= ver.size() || b >= ver.size() || d >= ver.size())
			continue;
		const double den = (px[b] - px[a]) * (py[d] - py[a]) - (py[b] - py[a]) * (px[d] - px[a]);
		if (std::fabs(den) < 1e-9)
			continue;
		const int ya = std::max(y0, (int)std::floor(std::min({ py[a], py[b], py[d] }))), yb = std::min(y1, (int)std::ceil(std::max({ py[a], py[b], py[d] })));
		const int xa = std::max(x0, (int)std::floor(std::min({ px[a], px[b], px[d] }))), xb = std::min(x1, (int)std::ceil(std::max({ px[a], px[b], px[d] })));
		for (int y = ya; y <= yb; y++)
			for (int x = xa; x <= xb; x++)
			{
				const double sx = x + 0.5, sy = y + 0.5;
				const double u = ((px[b] - sx) * (py[d] - sy) - (py[b] - sy) * (px[d] - sx)) / den;
				const double v = ((px[d] - sx) * (py[a] - sy) - (py[d] - sy) * (px[a] - sx)) / den;
				if (u >= -1e-9 && v >= -1e-9 && u + v <= 1.0 + 1e-9)
					dentro[(size_t)(y - y0) * w + (x - x0)] = 1;
			}
	}

	// the light at a point of the table (fs_light.sc / fs_classic_light.sc): colour * attenuation
	const auto luce_a = [&](double tx, double ty, double tz, float *o) -> float {
		const float dx = (float)(tx - c.x), dy = (float)(ty - c.y), dz = (float)(tz - c.z);
		const float len = std::clamp(std::sqrt(dx * dx + dy * dy + dz * dz) / raggio, 0.f, 1.f);
		const float att = std::pow(std::max(1.f - len, 0.0001f), potenza);
		const float m = std::sqrt(len);
		for (int k = 0; k < 3; k++)
			o[k] = (c2[k] + (c1[k] - c2[k]) * m) * att;
		return att;
	};
	const auto sul_piano = [&](double x, double y, double quota, double &tx, double &ty) {
		const double f = m_k * m_cz / (m_cz - quota);
		tx = m_cx + (x - m_w * 0.5) / f;
		ty = m_cy + (y - m_h * 0.5) / f;
	};

	// transmitted light: every bulb without depth test in the bloom buffer, blurred
	std::vector<float> tras;
	const int bw = std::max(1, (int)std::lround(w / PIXEL_BAGLIORE)), bh = std::max(1, (int)std::lround(h / PIXEL_BAGLIORE));
	if (trasm > 0.f && !m_tras.empty())
	{
		tras.assign((size_t)bw * bh * 3, 0.f);
		for (int y = 0; y < bh; y++)
			for (int x = 0; x < bw; x++)
			{
				const double sx = (x + 0.5) * w / bw, sy = (y + 0.5) * h / bh;
				if (!dentro[(size_t)std::min((int)sy, h - 1) * w + std::min((int)sx, w - 1)])
					continue;
				double tx, ty;
				sul_piano(x0 + sx, y0 + sy, z, tx, ty);
				float o[3];
				luce_a(tx, ty, z, o);
				for (int k = 0; k < 3; k++)
					tras[((size_t)y * bw + x) * 3 + k] = o[k] * intens * trasm;
			}
		sfuma_19(tras, bw, bh);
	}

	const PackedByteArray dimg = con_img ? img->get_data() : PackedByteArray();
	const int iw = con_img ? img->get_width() : 0, ih = con_img ? img->get_height() : 0;
	const auto leggi = [&](double u, double v, float *o) {
		const double fx = std::clamp(u, 0.0, 1.0) * iw - 0.5, fy = std::clamp(v, 0.0, 1.0) * ih - 0.5;
		const int ix = (int)std::floor(fx), iy = (int)std::floor(fy);
		const float ax = (float)(fx - ix), ay = (float)(fy - iy);
		for (int k = 0; k < 4; k++)
			o[k] = 0.f;
		for (int j = 0; j < 4; j++)
		{
			const int qx = std::clamp(ix + (j & 1), 0, iw - 1), qy = std::clamp(iy + (j >> 1), 0, ih - 1);
			const float p = ((j & 1) ? ax : 1.f - ax) * ((j >> 1) ? ay : 1.f - ay);
			const uint8_t *t = dimg.ptr() + ((int64_t)qy * iw + qx) * 4;
			for (int k = 0; k < 4; k++)
				o[k] += p * (k < 3 ? da_srgb(t[k] / 255.f) : t[k] / 255.f);
		}
	};

	std::vector<float> acceso((size_t)w * h * 3); // table with the light, linear
	std::vector<uint8_t> nucleo((size_t)w * h * 4, 0);
	for (int y = 0; y < h; y++)
		for (int x = 0; x < w; x++)
		{
			const size_t i = (size_t)y * w + x, ti = (size_t)(y0 + y) * m_w + (x0 + x);
			const float *base = &m_lin[ti * 3];
			float *o = &acceso[i * 3];
			for (int k = 0; k < 3; k++)
				o[k] = base[k];
			const double dvx = (x0 + x + 0.5 - m_w * 0.5) / (m_k * m_cz), dvy = (y0 + y + 0.5 - m_h * 0.5) / (m_k * m_cz);
			const double obliquo = std::sqrt(1.0 + dvx * dvx + dvy * dvy);
			const auto copre = [&](double quota) -> float { // 0 = hidden, 1 = free, between = under a plastic
				const float d = (float)((m_cz - quota) * obliquo) - 1.f;
				if ((int64_t)ti < m_opaca.size() && d > m_opaca[ti])
					return 0.f;
				if ((int64_t)ti < m_tutto.size() && d > m_tutto[ti] && (int64_t)ti < m_passa.size() && m_passa[ti] < 255)
					return m_passa[ti] / 254.f;
				return 1.f;
			};
			bool tocca = false;
			if (!tras.empty())
			{
				float t[3];
				BloomSample(tras.data(), bw, bh, (x + 0.5f) * bw / w, (y + 0.5f) * bh / h, t);
				for (int k = 0; k < 3; k++)
					o[k] += t[k] * m_tras[ti * 3 + k];
				tocca = true;
			}
			if (dentro[i])
			{
				const float v = copre(z);
				if (v > 0.f)
				{
					double tx, ty;
					sul_piano(x0 + x + 0.5, y0 + y + 0.5, z, tx, ty);
					float L[3];
					const float att = luce_a(tx, ty, z, L);
					tocca = true;
					if (lampadina)
						for (int k = 0; k < 3; k++) // blend of VPX: dst * (1 + light * modulate) + light * (1 - modulate)
							o[k] += v * L[k] * intens * (o[k] * modula + 1.f - modula);
					else if (con_img)
					{
						float p[4];
						leggi(tx / tl, ty / ta, p);
						const float lit[4] = { base[0] + L[0] * intens, base[1] + L[1] * intens, base[2] + L[2] * intens, p[3] + std::min(att * intens, 1.f) };
						for (int k = 0; k < 3; k++)
						{
							float s = p[k] < 0.5f ? p[k] * lit[k] * 2.f : 1.f - 2.f * (1.f - p[k]) * (1.f - lit[k]); // OverlayHDR
							s = std::max(1.f - (1.f - p[k]) * (1.f - std::max(s, 0.f)), 0.f); // ScreenHDR
							o[k] += v * s;
						}
					}
					else
						for (int k = 0; k < 3; k++)
							o[k] += v * L[k] * intens;
				}
			}
			if (bulbo > 0.f)
			{
				double tx, ty;
				sul_piano(x0 + x + 0.5, y0 + y + 0.5, bulbo_z, tx, ty);
				const double r2 = (tx - c.x) * (tx - c.x) + (ty - c.y) * (ty - c.y);
				const float v = r2 <= (double)bulbo * bulbo ? copre(bulbo_z) : 0.f;
				if (v > 0.f)
				{
					float L[3];
					luce_a(tx, ty, bulbo_z, L);
					for (int k = 0; k < 3; k++)
						o[k] += v * L[k] * intens * 0.02f;
					tocca = true;
				}
			}
			if (!tocca)
				continue;
			uint8_t a[3], b[3];
			Tonemap(o, a);
			Tonemap(base, b);
			uint8_t *n = &nucleo[i * 4];
			for (int k = 0; k < 3; k++)
				n[k] = (uint8_t)std::max(0, (int)a[k] - (int)b[k]);
			n[3] = (n[0] | n[1] | n[2]) ? 255 : 0;
		}
	const Dictionary dn = immagine(nucleo, w, h, x0, y0, 1);
	if (!dn.is_empty())
		esito["nucleo"] = dn;
	if (m_ref.empty())
		return esito;

	// the halo of the bloom, exactly as VUPIICS: max(0, [T(on + B(on)) - T(off + B(off))] - core), averaged on 4 x 4
	const int bordo = (int)std::ceil(BLOOM_REACH * PIXEL_BAGLIORE) + 2;
	const int ex0 = std::max(0, x0 - bordo), ey0 = std::max(0, y0 - bordo);
	const int ex1 = std::min(m_w - 1, x1 + bordo), ey1 = std::min(m_h - 1, y1 + bordo);
	const int ew = ex1 - ex0 + 1, eh = ey1 - ey0 + 1;
	std::vector<float> rett((size_t)ew * eh * 3), bag;
	for (int y = 0; y < eh; y++)
		for (int x = 0; x < ew; x++)
		{
			const int qx = ex0 + x - x0, qy = ey0 + y - y0;
			const float *da = qx >= 0 && qx < w && qy >= 0 && qy < h ? &acceso[((size_t)qy * w + qx) * 3] : &m_lin[((size_t)(ey0 + y) * m_w + ex0 + x) * 3];
			memcpy(&rett[((size_t)y * ew + x) * 3], da, 3 * sizeof(float));
		}
	BloomVPX(rett.data(), ew, eh, PIXEL_BAGLIORE, PIXEL_BAGLIORE, m_bloom, bag);
	const int aw = (ew + SCALA - 1) / SCALA, ah = (eh + SCALA - 1) / SCALA;
	std::vector<int> somma((size_t)aw * ah * 3, 0), conta((size_t)aw * ah, 0);
	for (int y = 0; y < eh; y++)
		for (int x = 0; x < ew; x++)
		{
			const size_t ri = ((size_t)y * ew + x) * 3, ti = (size_t)(ey0 + y) * m_w + ex0 + x, ci = (size_t)(y / SCALA) * aw + x / SCALA;
			conta[ci]++;
			const int qx = ex0 + x - x0, qy = ey0 + y - y0;
			const uint8_t *n = qx >= 0 && qx < w && qy >= 0 && qy < h ? &nucleo[((size_t)qy * w + qx) * 4] : nullptr;
			if ((!n || !n[3]) && bag[ri] == 0.f && bag[ri + 1] == 0.f && bag[ri + 2] == 0.f)
				continue;
			const float v[3] = { rett[ri] + bag[ri], rett[ri + 1] + bag[ri + 1], rett[ri + 2] + bag[ri + 2] };
			uint8_t t[3];
			Tonemap(v, t);
			for (int k = 0; k < 3; k++)
				somma[ci * 3 + k] += std::max(0, (int)t[k] - (int)m_ref[ti * 3 + k] - (n ? (int)n[k] : 0));
		}
	std::vector<uint8_t> alone((size_t)aw * ah * 4, 0);
	for (size_t i = 0; i < (size_t)aw * ah; i++)
	{
		for (int k = 0; k < 3; k++)
			alone[i * 4 + k] = (uint8_t)std::min<long>(255, std::lround((double)somma[i * 3 + k] / conta[i]));
		alone[i * 4 + 3] = (alone[i * 4] | alone[i * 4 + 1] | alone[i * 4 + 2]) ? 255 : 0;
	}
	const Dictionary da = immagine(alone, aw, ah, ex0, ey0, SCALA);
	if (!da.is_empty())
		esito["alone"] = da;
	return esito;
}

}
