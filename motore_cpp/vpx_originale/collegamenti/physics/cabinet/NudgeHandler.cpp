// SPDX-License-Identifier: GPL-3.0-or-later
// Implementazione del gestore della scossa del mobile: impulso da tastiera (angolo, forza)
// inoltrato all'implementazione del motore, piu' il gestore usato dal motore.

#include "core/stdafx.h"
#include "physics/cabinet/NudgeHandler.h"
#include "physics/cabinet/KeyboardNudge.h"

NudgeHandler::NudgeHandler()
	: m_nudge(std::make_unique<VPX::Physics::CabModelKeyboardNudge>(1.0f)) {
}

NudgeHandler::~NudgeHandler() = default;

void NudgeHandler::Azzera() {
	m_nudge = std::make_unique<VPX::Physics::CabModelKeyboardNudge>(1.0f);
}

void NudgeHandler::ApplyKeyboardImpulse(float angolo, float forza) {
	m_nudge->Nudge(angolo, forza);
}

void NudgeHandler::StepOneMillisecond() {
	m_nudge->StepOneMillisecond();
}

Vertex2D NudgeHandler::GetCabinetAcceleration() const {
	if (!m_nudge || !m_nudge->IsActive()) {
		return Vertex2D(0.0f, 0.0f);
	}
	return m_nudge->GetCabinetAcceleration();
}
