// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX bumper part (fields read by collideex.cpp). GPL-3.0-or-later.
// G2c (18/12/2026): Bumper::UpdateAnimation and Bumper::UpdateSkirt are COPIED from VUPIICS src/parts/bumper.cpp
// (license:GPLv3+, lines 375-403 and 566-639): same code, same constants. They move the ring offset
// (BumperHitCircle::m_bumperanim_ringAnimOffset) and the skirt tilt (m_rotx/m_roty) from the hits, as VPX does.
// PlayBumperRumble is a no-op in our player (no controller vibration).
#pragma once
#include <cmath>
#include "core/collegamenti_vpx.h"
#include "core/player.h"
#include "math/vector.h"
#include "physics/collideex.h"

class Bumper : public IEditable, public IFireEvents
{
public:
   struct Dati {
      Vertex2D m_vCenter;
      float m_force = 15.f;
      float m_threshold = 1.f;
      float m_heightScale = 90.f;
      float m_ringSpeed = 0.5f;
      float m_ringDropOffset = 0.f;
      bool m_hitEvent = true;
   } m_d;

   BumperHitCircle *GetHitCircle() const { return m_pbumperhitcircle; }
   void SetHitCircle(BumperHitCircle *const h) { m_pbumperhitcircle = h; }
   float GetSkirtRotX() const { return m_rotx; }
   float GetSkirtRotY() const { return m_roty; }

   // Copied from VUPIICS src/parts/bumper.cpp 375-403 (Bumper::UpdateSkirt, license:GPLv3+).
   void UpdateSkirt(const bool doCalculation)
   {
      // R18D (07/12/2026): no early return when the mesh of the skirt is not there yet. The tilt is STATE (m_rotx / m_roty),
      // not a property of the vertex buffer: the mesh is built by RenderSetup and released by RenderRelease, so between them
      // the state must still follow the hits, otherwise the baking (which builds its poses before the first render) and the
      // 2D game (which reads the two angles to pick the baked pose) see a skirt that never leans. Nothing is drawn without
      // the mesh anyway (Render skips the skirt when it is not visible), so this changes no picture.
      constexpr float SKIRT_TILT = 5.0f;

      m_rotx = 0.0f;
      m_roty = 0.0f;

      if (doCalculation)
      {
         const float hitx = m_pbumperhitcircle->m_bumperanim_hitBallPosition.x;
         const float hity = m_pbumperhitcircle->m_bumperanim_hitBallPosition.y;
         float dy = fabsf(hity - m_d.m_vCenter.y);
         if (dy == 0.0f)
            dy = 0.000001f;
         const float dx = fabsf(hitx - m_d.m_vCenter.x);
         const float skirtA = atanf(dx / dy);
         m_rotx = cosf(skirtA)*SKIRT_TILT;
         m_roty = sinf(skirtA)*SKIRT_TILT;
         if (m_d.m_vCenter.y < hity)
            m_rotx = -m_rotx;
         if (m_d.m_vCenter.x > hitx)
            m_roty = -m_roty;
      }
   }

   // Copied from VUPIICS src/parts/bumper.cpp 566-639 (Bumper::UpdateAnimation, license:GPLv3+).
   void UpdateAnimation(const float diff_time_msec)
   {
      if (m_pbumperhitcircle->m_bumperanim_hitEvent)
         g_pplayer->m_pininput.PlayBumperRumble();

      const int state = m_pbumperhitcircle->m_bumperanim_hitEvent ? 1 : 0; // 0 = not hit, 1 = hit
      m_pbumperhitcircle->m_bumperanim_hitEvent = false;

      // Ring animation
      {
         const float limit = m_d.m_ringDropOffset + (m_d.m_heightScale * 0.5f);

         if (state == 1)
         {
            m_ringAnimate = true;
            m_ringDown = true;
         }

         if (m_ringAnimate)
         {
            float step = m_d.m_ringSpeed;
            if (m_ringDown)
               step = -step;
            m_pbumperhitcircle->m_bumperanim_ringAnimOffset += step * diff_time_msec;
            if (m_ringDown)
            {
               if (m_pbumperhitcircle->m_bumperanim_ringAnimOffset <= -limit)
               {
                  m_pbumperhitcircle->m_bumperanim_ringAnimOffset = -limit;
                  m_ringDown = false;
               }
            }
            else
            {
               if (m_pbumperhitcircle->m_bumperanim_ringAnimOffset >= 0.0f)
               {
                  m_pbumperhitcircle->m_bumperanim_ringAnimOffset = 0.0f;
                  m_ringAnimate = false;
               }
            }

            FireGroupEvent(DISPID_AnimateEvents_Animate);
         }
      }

      // Skirt animation
      {
         if (m_enableSkirtAnimation)
         {
            if (state == 1)
            {
                 m_doSkirtAnimation = true;
                 UpdateSkirt(true);
                 m_skirtCounter = 0.0f;
            }
            if (m_doSkirtAnimation)
            {
                 m_skirtCounter += /*1.0f**/ diff_time_msec;
                 if (m_skirtCounter > 160.0f)
                 {
                     m_doSkirtAnimation = false;
                     UpdateSkirt(false);
                 }
                 FireGroupEvent(DISPID_AnimateEvents_Animate);
            }
         }
         else if (m_updateSkirt) // do a single update if the animation was turned off via script
         {
            m_updateSkirt = false;
            UpdateSkirt(false);
            FireGroupEvent(DISPID_AnimateEvents_Animate);
         }
      }
   }

   // VUPIICS Bumper::put_EnableSkirtAnimation (parts/bumper.cpp 1029-1039, license:GPLv3+).
   void SetEnableSkirtAnimation(const bool val)
   {
      if (m_enableSkirtAnimation != val)
      {
         if (!val)
            m_updateSkirt = true;
         m_enableSkirtAnimation = val;
      }
   }

   float   m_skirtCounter = 0.0f;
   bool    m_updateSkirt = false;
   bool    m_doSkirtAnimation = false;
   bool    m_enableSkirtAnimation = true;
   bool    m_ringDown = false;
   bool    m_ringAnimate = false;

   BumperHitCircle *m_pbumperhitcircle = nullptr;

   float   m_rotx = 0.0f; // only for reading through script
   float   m_roty = 0.0f;
};
