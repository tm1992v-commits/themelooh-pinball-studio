// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - PRO editor GDExtension: the image of a light over the finished table (28/12/2026).
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <vector>

namespace godot {

// What a light adds to the baked table, as VUPIICS Export2D measures it: Tonemap(table + light) - Tonemap(table), plus the
// halo of the bloom as a second image at 1/4 per side. The light itself is computed as the shaders of VPX do (GPLv3+):
// fs_light.sc (bulbs), fs_classic_light.sc (the others) and the transmitted light of fs_basic.sc.
class FotoLuciVPX : public RefCounted {
	GDCLASS(FotoLuciVPX, RefCounted)

	int m_w = 0, m_h = 0;
	double m_k = 0, m_cx = 0, m_cy = 0, m_cz = 0;
	std::vector<float> m_lin; // linear colour of the table, 3 per pixel
	std::vector<float> m_tras; // how much of the light from below each pixel shows, 3 per pixel (empty: none)
	std::vector<float> m_ref; // table + its own bloom, displayed (0..255), 3 per pixel; empty without bloom
	PackedFloat32Array m_opaca, m_tutto;
	PackedByteArray m_passa; // 255 = nothing in front, otherwise 254 * transmission
	float m_bloom = 0.f;

public:
	void prepara(const Dictionary &s);
	Dictionary luce(const Dictionary &l) const;
	// colours as shot by the photographer: c / (1 + c), sRGB encoded, 8 bits
	static PackedByteArray toni(const PackedFloat32Array &lineare, int tono, float esposizione);
	static void _bind_methods();
};

}
