// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/TextboxWinUIPart.cpp 21-28 UIRenderPass1
//   ui/win/parts/TextboxWinUIPart.cpp 30-38 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/TextboxWinUIPart.h"

void TextboxWinUIPart::UIRenderPass1(Sur* const psur)
{
   psur->SetBorderColor(-1, false, 0);
   psur->SetFillColor(m_textbox->m_d.m_backcolor);
   psur->SetObject(this);

   psur->Rectangle(m_textbox->m_d.m_v1.x, m_textbox->m_d.m_v1.y, m_textbox->m_d.m_v2.x, m_textbox->m_d.m_v2.y);
}

void TextboxWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetFillColor(-1);
   psur->SetObject(this);
   psur->SetObject(nullptr);

   psur->Rectangle(m_textbox->m_d.m_v1.x, m_textbox->m_d.m_v1.y, m_textbox->m_d.m_v2.x, m_textbox->m_d.m_v2.y);
}
