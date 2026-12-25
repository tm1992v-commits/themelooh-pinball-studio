// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX nudge handler (physics/cabinet/NudgeHandler.h of VUPIICS, GPLv3+).
// 25/12/2026: keyboard nudge of the table script (Nudge angle, force) with the ORIGINAL VUPIICS model, copied unchanged in
// vpx/physics/cabinet (KeyboardNudge, CabinetPhysics). Mode and strength are the VUPIICS defaults (Settings_properties.inl:
// KeyboardNudgeMode 2 = VPX_CAB_MODEL, KeyboardNudgeStrength 1). No accelerometer/gamepad: without a nudge the acceleration is zero.
#pragma once
#include <memory>
#include "math/vector.h"

namespace VPX::Physics
{
class NudgeSource
{
public:
   virtual ~NudgeSource() = default;
   virtual void StepOneMillisecond() = 0;
   virtual bool IsActive() const = 0;
   virtual float GetStrengthScale() const = 0;
   virtual void SetStrengthScale(float scale) = 0;
   virtual const Vertex2D &GetCabinetAcceleration() const = 0; // m/s^2
   virtual const Vertex2D &GetCabinetOffset() const = 0; // m
};

class NudgeSensor : public NudgeSource
{
public:
   static constexpr float StrongNudgeAcceleration = 0.7f * 9.80665f; // same value as VUPIICS
};

class KeyboardNudge : public NudgeSource
{
public:
   virtual void Nudge(float angle, float force) = 0;
};
}

class NudgeHandler
{
public:
   NudgeHandler();
   ~NudgeHandler();
   void Azzera(); // new table: cabinet still
   void ApplyKeyboardImpulse(float angle, float force);
   void StepOneMillisecond();
   Vertex2D GetCabinetAcceleration() const; // m/s^2 in the horizontal cabinet plane

private:
   std::unique_ptr<VPX::Physics::KeyboardNudge> m_keyboardNudge;
};
