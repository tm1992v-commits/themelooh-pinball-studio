// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX trigger part (fields read by collideex.cpp). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
class Trigger : public IEditable, public IFireEvents
{
public:
   struct Dati { bool m_enabled = true; } m_d;
   void OnHit(const bool entra) { FireGroupEvent(entra ? DISPID_HitEvents_Hit : DISPID_HitEvents_Unhit); }
   void TriggerAnimationHit() {}
   void TriggerAnimationUnhit() {}
};
