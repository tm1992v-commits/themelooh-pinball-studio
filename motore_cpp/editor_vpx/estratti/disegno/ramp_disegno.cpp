// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/RampWinUIPart.cpp 32-44 UIRenderPass1
//   ui/win/parts/RampWinUIPart.cpp 46-112 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/RampWinUIPart.h"

void RampWinUIPart::UIRenderPass1(Sur* const psur)
{
   // make 1-wire ramps look unique in editor - uses ramp color
   psur->SetFillColor(m_ramp->m_ptable->RenderSolid() ? m_editor->m_vpxEditor->m_fillColor : -1);
   psur->SetBorderColor(-1, false, 0);
   psur->SetObject(this);

   int cvertex;
   const Vertex2D* const rgvLocal = m_ramp->GetRampVertex(cvertex, nullptr, nullptr, nullptr, nullptr, HIT_SHAPE_DETAIL_LEVEL, false);
   psur->Polygon(rgvLocal, cvertex * 2);

   delete[] rgvLocal;
}

void RampWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetFillColor(-1);
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetLineColor(RGB(0, 0, 0), false, 0);
   psur->SetObject(this);
   psur->SetObject(nullptr); // nullptr so this won't be hit-tested

   bool* pfCross;
   Vertex2D* middlePoints;
   int cvertex;
   const Vertex2D* const rgvLocal = m_ramp->GetRampVertex(cvertex, nullptr, &pfCross, nullptr, &middlePoints, HIT_SHAPE_DETAIL_LEVEL, false);
   psur->Polygon(rgvLocal, cvertex * 2);

   if (m_ramp->IsHabitrail())
   {
      psur->Polyline(middlePoints, cvertex);
      if (m_ramp->m_d.m_type == RampType4Wire || m_ramp->m_d.m_type == RampType3WireRight)
      {
         psur->SetLineColor(RGB(0, 0, 0), false, 3);
         psur->Polyline(rgvLocal, cvertex);
      }
      if (m_ramp->m_d.m_type == RampType4Wire || m_ramp->m_d.m_type == RampType3WireLeft)
      {
         psur->SetLineColor(RGB(0, 0, 0), false, 3);
         psur->Polyline(&rgvLocal[cvertex], cvertex);
      }
   }
   else
   {
      for (int i = 0; i < cvertex; i++)
         if (pfCross[i])
            psur->Line(rgvLocal[i].x, rgvLocal[i].y, rgvLocal[cvertex * 2 - i - 1].x, rgvLocal[cvertex * 2 - i - 1].y);
   }

   delete[] rgvLocal;
   delete[] pfCross;
   delete[] middlePoints;

   bool drawDragpoints = ((m_selectstate != SelectState::NotSelected) || m_editor->m_vpxEditor->m_alwaysDrawDragPoints);
   // if the item is selected then draw the dragpoints (or if we are always to draw dragpoints)
   if (!drawDragpoints)
   {
      // if any of the drag points of this object are selected then draw all the dragpoints
      for (const auto& pdp : m_ramp->m_curve.GetPoints())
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
      for (size_t i = 0; i < m_ramp->m_curve.GetPoints().size(); i++)
      {
         const auto& pdp = m_ramp->m_curve.GetPoints()[i];
         psur->SetFillColor(-1);
         psur->SetBorderColor(m_pointParts.IsDragging(pdp.get()) ? RGB(0, 255, 0) : ((i == 0) ? RGB(0, 0, 255) : RGB(255, 0, 0)), false, 0);
         psur->SetObject(m_pointParts.Get(pdp.get()));

         psur->Ellipse2(pdp->GetX(), pdp->GetY(), 8);
      }
   }
}
