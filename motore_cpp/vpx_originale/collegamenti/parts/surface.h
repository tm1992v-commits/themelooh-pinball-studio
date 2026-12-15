// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX wall part (fields read by collideex.cpp). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
class Surface : public IEditable, public IFireEvents
{
public:
   struct Dati { float m_slingshot_threshold = 0.f; } m_d;
   bool m_disabled = false;
};
