// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for the VPX plunger sensor handler, written ONLY from how the GPL file
// physics/hitplunger.cpp uses it (the VPX header has no free licence and is never opened). 2026-11-29, GPL-3.0-or-later.
// Our engine has no mechanical plunger sensor: PhysicsEngine::GetPlungerHandler() returns nullptr, and
// hitplunger.cpp then uses the rest position and no hit velocity (its own code path for "no handler").
#pragma once
class PlungerHandler
{
public:
   float GetRawVelocity() const { return 0.f; }
   float GetPosition(const float restPos) const { return restPos; }
   float GetHitVelocity(const float) const { return 0.f; }
   bool HasPlungerSensor() const { return false; }
};
// launch ball input of the player (VPX input system): not used by our engine (nullptr)
class InputAction
{
public:
   int NewDirectStateSlot() { return 0; }
   void SetDirectState(const int, const bool) {}
};
