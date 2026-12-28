// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/HitTargetWinUIPart.cpp 21-23 UIRenderPass1
//   ui/win/parts/HitTargetWinUIPart.cpp 25-73 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/HitTargetWinUIPart.h"

void HitTargetWinUIPart::UIRenderPass1(Sur* const psur)
{
}

void HitTargetWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetLineColor(RGB(0, 0, 0), false, 1);
   psur->SetObject(this);

   vector<Vertex2D> edges;
   m_hittarget->GetEditorWireframe(edges);
   if (!edges.empty())
      psur->Lines(edges.data(), (int)(edges.size() / 2));

   if (m_selectstate == SelectState::NotSelected)
      return;

   const float radangle = ANGTORAD(m_hittarget->m_d.m_rotZ - 180.0f);
   constexpr float halflength = 50.0f;
   constexpr float len1 = halflength * 0.5f;
   constexpr float len2 = len1 * 0.5f;
   {
      Vertex2D tmp;

      // Draw Arrow
      psur->SetLineColor(RGB(255, 0, 0), false, 1);

      {
         const float sn = sinf(radangle);
         const float cs = cosf(radangle);

         tmp.x = m_hittarget->m_d.m_vPosition.x + sn * len1;
         tmp.y = m_hittarget->m_d.m_vPosition.y - cs * len1;
      }

      psur->Line(tmp.x, tmp.y, m_hittarget->m_d.m_vPosition.x, m_hittarget->m_d.m_vPosition.y);
      {
         const float arrowang = radangle + 0.6f;
         const float sn = sinf(arrowang);
         const float cs = cosf(arrowang);

         psur->Line(tmp.x, tmp.y, m_hittarget->m_d.m_vPosition.x + sn * len2, m_hittarget->m_d.m_vPosition.y - cs * len2);
      }
      {
         const float arrowang = ANGTORAD(m_hittarget->m_d.m_rotZ - 180.0f) - 0.6f;
         const float sn = sinf(arrowang);
         const float cs = cosf(arrowang);

         psur->Line(tmp.x, tmp.y,
            m_hittarget->m_d.m_vPosition.x + sn * len2, m_hittarget->m_d.m_vPosition.y - cs * len2);
      }
   }
}
