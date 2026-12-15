// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX hit target part: only what the GPL physics files read or
// write. Written from their use, GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
class HitTarget : public IEditable, public IFireEvents
{
public:
   struct Dati { bool m_isDropped = false; } m_d;
   bool m_hitEvent = false;
};
