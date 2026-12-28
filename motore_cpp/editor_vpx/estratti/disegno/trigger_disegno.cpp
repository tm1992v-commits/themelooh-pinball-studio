// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/TriggerWinUIPart.cpp 23-42 UIRenderPass1
//   ui/win/parts/TriggerWinUIPart.cpp 44-109 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/TriggerWinUIPart.h"

void TriggerWinUIPart::UIRenderPass1(Sur* const psur)
{
   psur->SetBorderColor(-1, false, 0);
   psur->SetObject(this);

   if (m_trigger->m_d.m_shape != TriggerStar && m_trigger->m_d.m_shape != TriggerButton)
   {
      psur->SetFillColor(m_trigger->m_ptable->RenderSolid() ? RGB(200, 220, 200) : -1);

      vector<RenderVertex> vvertex;
      m_trigger->m_curve.GetRgVertex(vvertex);

      psur->Polygon(vvertex);
   }
   else
   {
      psur->SetFillColor(-1);
      psur->Ellipse(m_trigger->m_d.m_vCenter.x, m_trigger->m_d.m_vCenter.y, m_trigger->m_d.m_radius);
   }
}

void TriggerWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetLineColor(RGB(0, 0, 0), false, 0);
   psur->SetObject(this);
   psur->SetFillColor(-1);

   if (m_trigger->m_d.m_shape != TriggerStar && m_trigger->m_d.m_shape != TriggerButton)
   {
      vector<RenderVertex> vvertex;
      m_trigger->m_curve.GetRgVertex(vvertex);

      psur->SetObject(nullptr);
      psur->SetBorderColor(RGB(0, 180, 0), false, 1);

      psur->Polygon(vvertex);

      bool drawDragpoints = (m_selectstate != SelectState::NotSelected) || (m_editor->m_vpxEditor->m_alwaysDrawDragPoints);
      // if the item is selected then draw the dragpoints (or if we are always to draw dragpoints)
      if (!drawDragpoints)
      {
         // if any of the dragpoints of this object are selected then draw all the dragpoints
         for (const auto& pdp : m_trigger->m_curve.GetPoints())
         {
            if (m_pointParts.IsSelected(pdp.get()))
            {
               drawDragpoints = true;
               break;
            }
         }
      }

      if (drawDragpoints)
      {
         for (const auto& pdp : m_trigger->m_curve.GetPoints())
         {
            psur->SetFillColor(-1);
            psur->SetBorderColor(m_pointParts.IsDragging(pdp.get()) ? RGB(0, 255, 0) : RGB(0, 180, 0), false, 0);
            psur->SetObject(m_pointParts.Get(pdp.get()));

            psur->Ellipse2(pdp->GetX(), pdp->GetY(), 8);
         }
      }
   }
   else
   {
      psur->SetObject(nullptr);
      psur->SetBorderColor(RGB(0, 180, 0), false, 1);

      psur->Line(m_trigger->m_d.m_vCenter.x - m_trigger->m_d.m_radius, m_trigger->m_d.m_vCenter.y, m_trigger->m_d.m_vCenter.x + m_trigger->m_d.m_radius, m_trigger->m_d.m_vCenter.y);
      psur->Line(m_trigger->m_d.m_vCenter.x, m_trigger->m_d.m_vCenter.y - m_trigger->m_d.m_radius, m_trigger->m_d.m_vCenter.x, m_trigger->m_d.m_vCenter.y + m_trigger->m_d.m_radius);

      static const float sp4 = (float)sin(M_PI / 4.0);
      const float r2 = m_trigger->m_d.m_radius * sp4;

      psur->Line(m_trigger->m_d.m_vCenter.x - r2, m_trigger->m_d.m_vCenter.y - r2, m_trigger->m_d.m_vCenter.x + r2, m_trigger->m_d.m_vCenter.y + r2);
      psur->Line(m_trigger->m_d.m_vCenter.x - r2, m_trigger->m_d.m_vCenter.y + r2, m_trigger->m_d.m_vCenter.x + r2, m_trigger->m_d.m_vCenter.y - r2);
   }

   if (m_trigger->m_d.m_shape == TriggerWireA || m_trigger->m_d.m_shape == TriggerWireB || m_trigger->m_d.m_shape == TriggerWireC || m_trigger->m_d.m_shape == TriggerWireD || m_trigger->m_d.m_shape == TriggerInder)
   {
      vector<Vertex2D> outline;
      m_trigger->GetWireOutline(outline);
      if (!outline.empty())
         psur->Polyline(outline.data(), (int)outline.size());
   }
}
