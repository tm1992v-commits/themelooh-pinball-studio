// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/DispReelWinUIPart.cpp 20-44 UIRenderPass1
//   ui/win/parts/DispReelWinUIPart.cpp 46-72 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/DispReelWinUIPart.h"

void DispReelWinUIPart::UIRenderPass1(Sur * const psur)
{
   psur->SetBorderColor(-1, false, 0);
   psur->SetFillColor(m_dispreel->m_d.m_backcolor);
   psur->SetObject(this);

   // draw background box
   psur->Rectangle(m_dispreel->m_d.m_v1.x, m_dispreel->m_d.m_v1.y, m_dispreel->m_d.m_v2.x, m_dispreel->m_d.m_v2.y);

   // draw n reels in the box (in blue)
   psur->SetFillColor(RGB(0, 0, 255));
   for (int i = 0; i < m_dispreel->m_d.m_reelcount; ++i)
   {
      // set up top corner point
      const float fi = (float)i;
      const float x = m_dispreel->m_d.m_v1.x + fi*(m_dispreel->m_d.m_width + m_dispreel->m_d.m_reelspacing) + m_dispreel->m_d.m_reelspacing;
      const float y = m_dispreel->m_d.m_v1.y + m_dispreel->m_d.m_reelspacing;
      const float x2 = x + m_dispreel->m_d.m_width;
      const float y2 = y + m_dispreel->m_d.m_height;

      // set up points (clockwise)
      const Vertex2D rgv[4] = { Vertex2D(x, y), Vertex2D(x2, y), Vertex2D(x2, y2), Vertex2D(x, y2) };
      psur->Polygon(rgv, 4);
   }
}

void DispReelWinUIPart::UIRenderPass2(Sur * const psur)
{
   if (!m_dispreel->GetPTable()->GetEMReelsEnabled()) return;

   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetFillColor(-1);
   psur->SetObject(this);
   psur->SetObject(nullptr);

   // draw background box
   psur->Rectangle(m_dispreel->m_d.m_v1.x, m_dispreel->m_d.m_v1.y, m_dispreel->m_d.m_v2.x, m_dispreel->m_d.m_v2.y);

   // draw n reels in the box
   for (int i = 0; i < m_dispreel->m_d.m_reelcount; ++i)
   {
      // set up top corner point
      const float fi = (float)i;
      const float x = m_dispreel->m_d.m_v1.x + fi*(m_dispreel->m_d.m_width + m_dispreel->m_d.m_reelspacing) + m_dispreel->m_d.m_reelspacing;
      const float y = m_dispreel->m_d.m_v1.y + m_dispreel->m_d.m_reelspacing;
      const float x2 = x + m_dispreel->m_d.m_width;
      const float y2 = y + m_dispreel->m_d.m_height;

      // set up points (clockwise)
      const Vertex2D rgv[4] = { Vertex2D(x, y), Vertex2D(x2, y), Vertex2D(x2, y2), Vertex2D(x, y2) };
      psur->Polygon(rgv, 4);
   }
}
