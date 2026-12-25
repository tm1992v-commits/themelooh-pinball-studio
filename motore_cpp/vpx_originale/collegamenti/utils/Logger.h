// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for VPX's logger header: a no-op plog record (the physics logs nothing).
// The PLOG* macros named by the GPL files (physics/PhysicsEngine.cpp) discard their arguments. GPL-3.0-or-later.
#pragma once
namespace plog { class Record { public: template <typename T> Record& operator<<(const T&) { return *this; } }; }
#define PLOGI plog::Record()
#define PLOGW plog::Record()
#define PLOGE plog::Record()
#define PLOGD plog::Record()
#define PLOGD_IF(c) if (!(c)) {} else plog::Record() // KeyboardNudge.cpp (25/12/2026)
