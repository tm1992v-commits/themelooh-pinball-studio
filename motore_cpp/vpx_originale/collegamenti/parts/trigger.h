// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX trigger part (fields read by collideex.cpp). GPL-3.0-or-later.
// G2c (18/12/2026): TriggerAnimationHit/Unhit, GetAnimLimit and UpdateAnimation are COPIED from VUPIICS
// src/parts/trigger.cpp (license:GPLv3+, lines 218-226 and 286-348): same code, same shapes. They move the trigger
// height offset (Trigger::m_animHeightOffset) from the hit/unhit events, as VPX does.
#pragma once
#include "core/collegamenti_vpx.h"

// Trigger shapes of the VPX table format (VUPIICS src/core/generated/vpinball_standalone_i.h 660-669, vpinball.idl 83-94).
enum TriggerShape {
   TriggerNone = 0,
   TriggerWireA = 1,
   TriggerStar = 2,
   TriggerWireB = 3,
   TriggerButton = 4,
   TriggerWireC = 5,
   TriggerWireD = 6,
   TriggerInder = 7
};

class Trigger : public IEditable, public IFireEvents
{
public:
   struct Dati {
      bool m_enabled = true;
      float m_radius = 25.f;
      TriggerShape m_shape = TriggerWireA;
      float m_animSpeed = 1.f;
   } m_d;

   void OnHit(const bool entra) { FireGroupEvent(entra ? DISPID_HitEvents_Hit : DISPID_HitEvents_Unhit); }

   // Copied from VUPIICS src/parts/trigger.cpp 218-226 (license:GPLv3+).
   void TriggerAnimationHit()
   {
      m_hitEvent = true;
   }

   void TriggerAnimationUnhit()
   {
      m_unhitEvent = true;
   }

   float GetAnimOffset() const { return m_animHeightOffset; }

   // Copied from VUPIICS src/parts/trigger.cpp 286-297 (Trigger::GetAnimLimit, license:GPLv3+).
   float GetAnimLimit() const
   {
      switch (m_d.m_shape)
      {
         case TriggerStar:   return m_d.m_radius * (float)(1.0 /  5.0);
         case TriggerButton: return m_d.m_radius * (float)(1.0 / 10.0);
         case TriggerWireC:  return 60.0f;
         case TriggerWireD:  return 25.0f;
         case TriggerInder:  return 25.0f;
         default:            return 32.0f;
      }
   }

   // Copied from VUPIICS src/parts/trigger.cpp 299-348 (Trigger::UpdateAnimation, license:GPLv3+).
   // TPS: no renderer, so the assert(m_renderer != nullptr) of VUPIICS is not present.
   void UpdateAnimation(const float diff_time_msec)
   {
      const float animLimit = GetAnimLimit();

      if (m_hitEvent)
      {
         m_doAnimation = true;
         m_hitEvent = false;
         // unhitEvent = false;   // Bugfix: If HitEvent and unhitEvent happen at the same time, you want to favor the unhit, otherwise the switch gets stuck down.
         m_animHeightOffset = 0.0f;
         m_moveDown = true;
      }
      if (m_unhitEvent)
      {
         m_doAnimation = true;
         m_unhitEvent = false;
         m_hitEvent = false;
         m_animHeightOffset = animLimit;
         m_moveDown = false;
      }

      if (m_doAnimation)
      {
         float step = diff_time_msec*m_d.m_animSpeed;
         if (m_moveDown)
            step = -step;
         m_animHeightOffset += step;

         if (m_moveDown)
         {
            if (m_animHeightOffset <= -animLimit)
            {
               m_animHeightOffset = -animLimit;
               m_doAnimation = false;
               m_moveDown = false;
            }
         }
         else
         {
            if (m_animHeightOffset >= 0.0f)
            {
               m_animHeightOffset = 0.0f;
               m_doAnimation = false;
               m_moveDown = true;
            }
         }
         FireGroupEvent(DISPID_AnimateEvents_Animate);
      }
   }

private:
   bool m_hitEvent = false;
   bool m_unhitEvent = false;
   float m_animHeightOffset = 0.f;
   bool m_doAnimation = false;
   bool m_moveDown = false;
};
