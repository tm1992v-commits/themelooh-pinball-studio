// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/TimerWinUIPart.cpp 21-23 UIRenderPass1
//   ui/win/parts/TimerWinUIPart.cpp 25-45 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/TimerWinUIPart.h"

void TimerWinUIPart::UIRenderPass1(Sur* const psur)
{
}

void TimerWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetFillColor(-1);
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetLineColor(RGB(0, 0, 0), false, 0);

   psur->SetObject(this);

   psur->Ellipse(m_timer->m_d.m_v.x, m_timer->m_d.m_v.y, 18);
   psur->Ellipse(m_timer->m_d.m_v.x, m_timer->m_d.m_v.y, 15);

   for (int i = 0; i < 12; i++)
   {
      const float angle = (float)(M_PI * 2.0 / 12.0) * (float)i;
      const float sn = sinf(angle);
      const float cs = cosf(angle);
      psur->Line(m_timer->m_d.m_v.x + sn * 9.0f, m_timer->m_d.m_v.y - cs * 9.0f, m_timer->m_d.m_v.x + sn * 15.0f, m_timer->m_d.m_v.y - cs * 15.0f);
   }

   psur->Line(m_timer->m_d.m_v.x, m_timer->m_d.m_v.y, m_timer->m_d.m_v.x + 10.5f, m_timer->m_d.m_v.y - 7.5f);
}
