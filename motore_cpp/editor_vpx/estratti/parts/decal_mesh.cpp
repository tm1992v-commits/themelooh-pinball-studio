// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/decal.cpp 206-219 Decal::GetEditorQuad
#include "core/stdafx.h"
#include "parts/decal.h"

void Decal::GetEditorQuad(Vertex2D rgv[4]) const
{
   const float halfwidth = m_realwidth * 0.5f;
   const float halfheight = m_realheight * 0.5f;

   const float radangle = ANGTORAD(m_d.m_rotation);
   const float sn = sinf(radangle);
   const float cs = cosf(radangle);

   rgv[0] = Vertex2D(m_d.m_vCenter.x + sn * halfheight - cs * halfwidth, m_d.m_vCenter.y - cs * halfheight - sn * halfwidth);
   rgv[1] = Vertex2D(m_d.m_vCenter.x + sn * halfheight + cs * halfwidth, m_d.m_vCenter.y - cs * halfheight + sn * halfwidth);
   rgv[2] = Vertex2D(m_d.m_vCenter.x - sn * halfheight + cs * halfwidth, m_d.m_vCenter.y + cs * halfheight + sn * halfwidth);
   rgv[3] = Vertex2D(m_d.m_vCenter.x - sn * halfheight - cs * halfwidth, m_d.m_vCenter.y + cs * halfheight - sn * halfwidth);
}
