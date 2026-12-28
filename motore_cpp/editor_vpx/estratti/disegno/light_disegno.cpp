// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/LightWinUIPart.cpp 24-42 UIRenderPass1
//   ui/win/parts/LightWinUIPart.cpp 44-75 UIRenderPass2
//   ui/win/parts/LightWinUIPart.cpp 77-119 RenderOutline
#include "core/stdafx.h"
#include "disegno/LightWinUIPart.h"

void LightWinUIPart::UIRenderPass1(Sur* const psur)
{
   psur->SetBorderColor(-1, false, 0);
   psur->SetFillColor(m_light->m_ptable->RenderSolid() ? (((m_light->m_d.m_color & 0xFEFEFE) + (m_light->m_d.m_color2 & 0xFEFEFE)) / 2) : -1);
   psur->SetObject(this);

   switch (m_light->m_d.m_shape)
   {
   default:
   case ShapeCustom:
      vector<RenderVertex> vvertex;
      m_light->m_curve.GetRgVertex(vvertex);

      // Check if we should display the image in the editor.
      psur->Polygon(vvertex);

      break;
   }
}

void LightWinUIPart::UIRenderPass2(Sur* const psur)
{
   bool drawDragpoints = ((m_selectstate != SelectState::NotSelected) || (m_editor->m_vpxEditor->m_alwaysDrawDragPoints));

   // if the item is selected then draw the dragpoints (or if we are always to draw dragpoints)
   if (!drawDragpoints)
   {
      // if any of the dragpoints of this object are selected then draw all the dragpoints
      for (const auto& pdp : m_light->m_curve.GetPoints())
      {
         if (m_pointParts.IsSelected(pdp.get()))
         {
            drawDragpoints = true;
            break;
         }
      }
   }

   RenderOutline(psur);

   if ((m_light->m_d.m_shape == ShapeCustom) && drawDragpoints)
   {
      for (const auto& pdp : m_light->m_curve.GetPoints())
      {
         psur->SetFillColor(-1);
         psur->SetBorderColor(m_pointParts.IsDragging(pdp.get()) ? RGB(0, 255, 0) : RGB(0, 0, 200), false, 0);
         psur->SetObject(m_pointParts.Get(pdp.get()));

         psur->Ellipse2(pdp->GetX(), pdp->GetY(), 8);
      }
   }
}

void LightWinUIPart::RenderOutline(Sur* const psur)
{
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetLineColor(RGB(0, 0, 0), false, 0);
   psur->SetFillColor(-1);
   psur->SetObject(this);
   psur->SetObject(nullptr);

   switch (m_light->m_d.m_shape)
   {
   case ShapeCircle:
   default:
   {
      psur->Ellipse(m_light->m_d.m_vCenter.x, m_light->m_d.m_vCenter.y, m_light->m_d.m_falloff);
      break;
   }

   case ShapeCustom:
   {
      vector<RenderVertex> vvertex;
      m_light->m_curve.GetRgVertex(vvertex);
      psur->SetBorderColor(RGB(255, 0, 0), false, 0);
      psur->Ellipse(m_light->m_d.m_vCenter.x, m_light->m_d.m_vCenter.y, m_light->m_d.m_falloff);
      psur->SetBorderColor(RGB(0, 0, 0), false, 0);
      psur->Polygon(vvertex);

      psur->SetObject(&m_centerPart);
      break;
   }
   }

   if (m_light->m_d.m_shape == ShapeCustom || m_editor->m_vpxEditor->m_alwaysDrawLightCenters)
   {
      psur->Line(m_light->m_d.m_vCenter.x - 10.0f, m_light->m_d.m_vCenter.y, m_light->m_d.m_vCenter.x + 10.0f, m_light->m_d.m_vCenter.y);
      psur->Line(m_light->m_d.m_vCenter.x, m_light->m_d.m_vCenter.y - 10.0f, m_light->m_d.m_vCenter.x, m_light->m_d.m_vCenter.y + 10.0f);
   }

   if (m_light->m_d.m_showBulbMesh)
   {
      psur->SetBorderColor(RGB(0, 127, 255), false, 0);
      psur->Ellipse(m_light->m_d.m_vCenter.x, m_light->m_d.m_vCenter.y, m_light->m_d.m_meshRadius * 0.5f);
   }
}
