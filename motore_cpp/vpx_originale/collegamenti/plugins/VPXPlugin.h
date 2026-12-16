// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX plugin header, only the two names that the GPL file
// physics/PhysicsEngine.cpp uses to publish its "update physics" message. No plugin system in our engine.
#pragma once
#define VPXPI_NAMESPACE "VPX"
#define VPXPI_EVT_ON_UPDATE_PHYSICS "OnUpdatePhysics:1"
