// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX ball part (parts/ball.h), written by us (28/12/2026) for the PRO editor
// library: only the fields of the GPL ball drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"
#include "parts/ball_dati.h"

// the ball physics data the drawing reads (in VPX: HitBall::m_d)
class HitBall
{
public:
   struct Dati
   {
      Vertex2D m_pos;
      float m_radius = 25.f;
   } m_d;
};

class Ball : public IEditable
{
public:
   std::string m_name;
   BallData m_d{};
   HitBall m_hitBall;

   ItemTypeEnum GetItemType() const override { return eItemBall; }
};
