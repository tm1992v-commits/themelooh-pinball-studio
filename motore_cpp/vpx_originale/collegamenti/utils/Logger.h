// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for VPX's logger header: a no-op plog record (the physics logs nothing).
// GPL-3.0-or-later.
#pragma once
namespace plog { class Record { public: template <typename T> Record& operator<<(const T&) { return *this; } }; }
