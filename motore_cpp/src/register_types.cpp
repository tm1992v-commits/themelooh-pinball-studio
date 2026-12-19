// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - registration of the native part of the rewritten VPX physics (GDExtension). GPLv3+.
#include <gdextension_interface.h>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "statici_vpx.h"
#include "motore_vpx.h"
#include "luci_godot.h"
#include "play2d_palla.h"
#include "play2d_disegno.h"

using namespace godot;

static void inizializza(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
		return;
	GDREGISTER_CLASS(StaticiVPX);
	GDREGISTER_CLASS(MotoreVPX);
	GDREGISTER_CLASS(LuciVPX);
	GDREGISTER_CLASS(Play2DPallaCpp);
	GDREGISTER_CLASS(Play2DDisegnoCpp);
}

static void chiudi(ModuleInitializationLevel p_level) {
}

extern "C" {
GDExtensionBool GDE_EXPORT pinball_vpx_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(inizializza);
	init_obj.register_terminator(chiudi);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
