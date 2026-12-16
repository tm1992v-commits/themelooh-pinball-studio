// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX nudge handler, written only from how the GPL file
// physics/PhysicsEngine.cpp uses it (one step per physics millisecond, cabinet acceleration for the frame force).
// Our engine has no cabinet accelerometer: acceleration zero. GPL-3.0-or-later.
#pragma once
#include "math/vector.h"
class NudgeHandler
{
public:
   void StepOneMillisecond() {}
   Vertex2D GetCabinetAcceleration() const { return Vertex2D(0.f, 0.f); } // m/s^2 in the horizontal cabinet plane
};
