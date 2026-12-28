// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/DecalWinUIPart.cpp 22-34 UIRenderPass1
//   ui/win/parts/DecalWinUIPart.cpp 36-49 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/DecalWinUIPart.h"

void DecalWinUIPart::UIRenderPass1(Sur* const psur)
{
   if (!(m_decal->m_desktopBackdrop && !m_decal->GetPTable()->GetDecalsEnabled()))
   {
      psur->SetBorderColor(-1, false, 0);
      psur->SetFillColor(m_decal->m_ptable->RenderSolid() ? RGB(0, 0, 255) : -1);
      psur->SetObject(this);

      Vertex2D rgv[4];
      m_decal->GetEditorQuad(rgv);
      psur->Polygon(rgv, 4);
   }
}

void DecalWinUIPart::UIRenderPass2(Sur* const psur)
{
   if (!(m_decal->m_desktopBackdrop && !m_decal->GetPTable()->GetDecalsEnabled()))
   {
      psur->SetBorderColor(RGB(0, 0, 0), false, 0);
      psur->SetFillColor(-1);
      psur->SetObject(this);
      psur->SetObject(nullptr);

      Vertex2D rgv[4];
      m_decal->GetEditorQuad(rgv);
      psur->Polygon(rgv, 4);
   }
}
