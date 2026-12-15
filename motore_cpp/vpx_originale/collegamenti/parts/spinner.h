// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX spinner part (fields read by collideex.cpp). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
#include "math/vector.h"
class Spinner : public IEditable, public IFireEvents
{
public:
   struct Dati {
      Vertex2D m_vCenter; float m_length = 80.f, m_height = 60.f, m_rotation = 0.f;
      float m_angleMin = 0.f, m_angleMax = 0.f, m_damping = 0.9879f, m_elasticity = 0.3f; bool m_visible = true;
   } m_d;
};
