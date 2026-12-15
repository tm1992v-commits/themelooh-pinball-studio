// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX bumper part (fields read by collideex.cpp). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
class Bumper : public IEditable, public IFireEvents
{
public:
   struct Dati { float m_force = 15.f; bool m_hitEvent = true; float m_threshold = 1.f; } m_d;
};
