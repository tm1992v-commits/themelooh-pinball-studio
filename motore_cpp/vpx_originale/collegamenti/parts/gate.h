// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX gate part (fields read by collideex.cpp). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
#include "math/vector.h"
class Gate : public IEditable, public IFireEvents
{
public:
   struct Dati {
      Vertex2D m_vCenter; float m_length = 100.f, m_height = 50.f, m_rotation = -90.f;
      float m_angleMin = 0.f, m_angleMax = 1.5707963f, m_damping = 0.985f, m_gravityfactor = 0.25f;
      bool m_twoWay = false, m_collidable = true; GateType m_type = GateWireW;
   } m_d;
};
