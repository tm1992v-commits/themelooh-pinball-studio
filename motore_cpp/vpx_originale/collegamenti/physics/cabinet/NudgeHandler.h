// SPDX-License-Identifier: GPL-3.0-or-later
// Contratto della scossa del mobile (tastiera) e classe NudgeHandler usata dal motore:
// una scossa alla volta, azzerabile a tavolo nuovo, accelerazione del mobile risultante.

#pragma once

#include <memory>
#include "math/vector.h"

namespace VPX::Physics {

struct NudgeSensor {
	static constexpr float StrongNudgeAcceleration = 0.7f * 9.80665f;
};

class KeyboardNudge {
public:
	virtual ~KeyboardNudge() = default;
	virtual float GetStrengthScale() const = 0;
	virtual void SetStrengthScale(float) = 0;
	virtual void Nudge(float, float) = 0;
	virtual void StepOneMillisecond() = 0;
	virtual const Vertex2D& GetCabinetAcceleration() const = 0;
	virtual const Vertex2D& GetCabinetOffset() const = 0;
	virtual bool IsActive() const = 0;
};

} // namespace VPX::Physics

class NudgeHandler {
public:
	NudgeHandler();
	~NudgeHandler();
	void Azzera();
	void ApplyKeyboardImpulse(float angolo, float forza);
	void StepOneMillisecond();
	Vertex2D GetCabinetAcceleration() const;

private:
	std::unique_ptr<VPX::Physics::KeyboardNudge> m_nudge;
};
