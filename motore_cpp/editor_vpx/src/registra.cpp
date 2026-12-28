// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - registration of the PRO editor geometry library (GDExtension). GPLv3+.
#include <gdextension_interface.h>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "geometria_vpx.h"
#include "foto_luci_vpx.h"

using namespace godot;

static void inizializza(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
		return;
	GDREGISTER_CLASS(GeometriaVPX);
	GDREGISTER_CLASS(FotoLuciVPX);
}

static void chiudi(ModuleInitializationLevel p_level) {
}

extern "C" {
GDExtensionBool GDE_EXPORT tps_editor_vpx_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(inizializza);
	init_obj.register_terminator(chiudi);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
