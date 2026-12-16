// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for the VPX ball part: the debug-drawing helper named by hitball.cpp
// (nothing is drawn: our editor draws in Godot) and our own ball object model, the Ball that the GPL cycle
// publishes in Player::m_pactiveball (PhysicsEngine::PhysicsSimulateCycle). The Ball carries the ball id known
// to the bridge (mondo_vpx.cpp), which is how the events know the ball doing the collision. GPL-3.0-or-later.
#pragma once
#include <functional>
#include "core/collegamenti_vpx.h"
class AntiStretchHelper final
{
public:
   template <typename P> bool computeProjBounds(P, float, float, float, float, float&, float&, float&, float&) const { return true; }
};
// PE2D: object-model ball of our world (HitBall::m_pBall)
class Ball : public IEditable
{
public:
   int m_id = -1;              // ball id of the bridge (mondo_vpx.cpp)
};
