// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX cabinet plumb/tilt handler, written only from how the
// GPL file physics/PhysicsEngine.cpp uses it (it only constructs it with the table settings and steps it every
// physics millisecond). Our engine has no cabinet input: the plumb never tilts. GPL-3.0-or-later.
#pragma once
#include "math/vector.h"

// table settings (VPX: the program settings; our engine reads none of them)
class Settings
{
public:
   virtual ~Settings() = default;
};

namespace VPX::Physics
{

class PlumbHandler final
{
public:
   PlumbHandler(const Settings &) {}
   void StepOneMillisecond(const Vertex2D &) {} // m/s^2, nothing to simulate without a cabinet

   bool IsPlumbSimulated() const { return false; }
   void EnablePlumbSimulation(const bool) {}
   float GetPlumbPoleLength() const { return 0.10f; } // m
   float GetPlumbTiltThreshold() const { return 0.4f; } // rad
   void SetPlumbTiltThreshold(const float) {}
   float GetPlumbDamping() const { return 0.f; }
   void SetPlumbDamping(const float) {}
   int GetPlumbTiltIndex() const { return 0; }
};

} // namespace VPX::Physics
