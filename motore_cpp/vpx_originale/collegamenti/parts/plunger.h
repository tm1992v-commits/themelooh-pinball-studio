// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX plunger part: only the fields the GPL file
// physics/hitplunger.cpp reads (written from its use, 2026-11-29). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
class Plunger : public IEditable, public IFireEvents
{
public:
   struct Dati {
      float m_scatterVelocity = 0.f, m_speedPull = 0.5f, m_parkPosition = 0.5f / 3.f, m_speedFire = 80.f, m_mechStrength = 85.f, m_momentumXfer = 1.f;
      bool m_autoPlunger = false, m_mechPlunger = false;
      // E12 Passo 7: geometry and part fields (hitplunger.cpp does not read them; PhysicSetup does, and the getters
      // expose them to check that the table's fields reach the world).
      float m_width = 25.f, m_height = 20.f, m_stroke = 80.f, m_zAdjust = 0.f;
      int m_type = 1; // PlungerTypeModern
   } m_d;
};
