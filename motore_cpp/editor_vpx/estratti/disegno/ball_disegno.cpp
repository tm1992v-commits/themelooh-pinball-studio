// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/BallWinUIPart.cpp 22-24 UIRenderPass1
//   ui/win/parts/BallWinUIPart.cpp 26-32 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/BallWinUIPart.h"

void BallWinUIPart::UIRenderPass1(Sur* const psur)
{
}

void BallWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetFillColor(-1);
   psur->SetObject(this);
   psur->Ellipse(m_ball->m_hitBall.m_d.m_pos.x, m_ball->m_hitBall.m_d.m_pos.y, m_ball->m_hitBall.m_d.m_radius);
}
