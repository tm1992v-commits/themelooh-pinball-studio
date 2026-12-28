// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - PRO editor GDExtension: shapes of the VPX pieces from the GPL extract (ramp for now).
// The VPX headers are NOT included here: only a forward declaration, the destructor is in the .cpp.
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <memory>

class PinTable;

namespace godot {

class GeometriaVPX : public RefCounted {
	GDCLASS(GeometriaVPX, RefCounted)

	std::unique_ptr<PinTable> m_tavolo;

public:
	GeometriaVPX();
	~GeometriaVPX();

	void tavolo(const Dictionary &t);
	Dictionary forma(const Dictionary &pezzo);
	Array disegno(const Dictionary &pezzo, int passata);
	Dictionary contorno(const Dictionary &pezzo, float precisione);
	// height of a surface or ramp given to tavolo() at (x, y): the original Ramp::GetSurfaceHeight
	// environment image (rgb floats, w x h, linear) seen through a Phong lobe of the given power, as VPX prepares its
	// environment (Renderer::EnvmapPrecalc): power 1 is the diffuse irradiance
	static PackedFloat32Array filtra_ambiente(const PackedFloat32Array &rgb, int w, int h, int w2, int h2, float potenza);
	float altezza_superficie(const String &nome, float x, float y) const;
	static PackedFloat32Array distanze(const Array &forme, const Dictionary &camera);

	static void _bind_methods();
};

}
