// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - see NudgeHandler.h. Same calls as VUPIICS physics/cabinet/NudgeHandler.cpp (keyboard part only).
#include "core/stdafx.h"
#include "physics/cabinet/NudgeHandler.h"
#include "physics/cabinet/KeyboardNudge.h"

NudgeHandler::NudgeHandler() { Azzera(); }
NudgeHandler::~NudgeHandler() = default;
void NudgeHandler::Azzera() { m_keyboardNudge = std::make_unique<VPX::Physics::CabModelKeyboardNudge>(1.f); }
void NudgeHandler::ApplyKeyboardImpulse(float angle, float force) { m_keyboardNudge->Nudge(angle, force); }
void NudgeHandler::StepOneMillisecond() { m_keyboardNudge->StepOneMillisecond(); }
Vertex2D NudgeHandler::GetCabinetAcceleration() const
{
   return m_keyboardNudge->IsActive() ? m_keyboardNudge->GetCabinetAcceleration() : Vertex2D(0.f, 0.f);
}
