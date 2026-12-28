// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/PlungerWinUIPart.cpp 21-23 UIRenderPass1
//   ui/win/parts/PlungerWinUIPart.cpp 25-45 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/PlungerWinUIPart.h"

void PlungerWinUIPart::UIRenderPass1(Sur* const psur)
{
}

void PlungerWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetFillColor(-1);

   // draw the park position, if appropriate
   if (m_plunger->m_d.m_parkPosition > 0.0f && m_plunger->m_d.m_parkPosition < 1.0f)
   {
      const float park = m_plunger->m_d.m_parkPosition * m_plunger->m_d.m_stroke;
      psur->SetLineColor(RGB(0, 180, 0), false, //
         (m_selectstate == SelectState::Selected)           ? 4 //
            : (m_selectstate == SelectState::MultiSelected) ? 3 //
            : m_plunger->IsUILocked()                       ? 1 //
                                                            : 2);
      psur->Line(m_plunger->m_d.m_v.x - m_plunger->m_d.m_width, m_plunger->m_d.m_v.y - m_plunger->m_d.m_stroke + park, m_plunger->m_d.m_v.x + m_plunger->m_d.m_width, m_plunger->m_d.m_v.y - m_plunger->m_d.m_stroke + park);
   }

   psur->SetObject(this);
   psur->Rectangle(m_plunger->m_d.m_v.x - m_plunger->m_d.m_width, m_plunger->m_d.m_v.y - m_plunger->m_d.m_stroke,
      m_plunger->m_d.m_v.x + m_plunger->m_d.m_width, m_plunger->m_d.m_v.y + m_plunger->m_d.m_height);
}
