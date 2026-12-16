// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for the VPX plunger sensor handler, written ONLY from how the GPL file
// physics/hitplunger.cpp uses it (the VPX header has no free licence and is never opened). 2026-11-29, GPL-3.0-or-later.
// Our engine has no mechanical plunger sensor: GetPosition gives the rest position, velocity 0 and HasPlungerSensor
// is false, so hitplunger.cpp takes its own code path for "no handler" (same values as a null handler).
#pragma once
class PlungerHandler
{
public:
   void StepOneMillisecond() {} // called every physics millisecond by PhysicsEngine (no sensor to step)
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
