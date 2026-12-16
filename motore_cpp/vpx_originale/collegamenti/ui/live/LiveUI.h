// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX LiveUI header named by the physics files: it only
// carries the ball control that PhysicsEngine::GetBallControl points to (our player has no LiveUI, m_liveUI is null).
#pragma once
#include "imgui/imgui.h"
#include "core/player.h"
class LiveUI
{
public:
   BallControl m_ballControl;
};
