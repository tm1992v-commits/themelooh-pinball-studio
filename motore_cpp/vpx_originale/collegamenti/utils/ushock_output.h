// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the legacy ushock output header named by the GPL physics cycle
// (PhysicsEngine::UpdatePhysics): no USB output in our engine.
#pragma once
#include <cstdint>
inline void ushock_output_update(const uint32_t) {}
