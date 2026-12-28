// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/RubberWinUIPart.cpp 30-54 UIRenderPass1
//   ui/win/parts/RubberWinUIPart.cpp 56-114 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/RubberWinUIPart.h"

void RubberWinUIPart::UIRenderPass1(Sur* const psur)
{
   psur->SetLineColor(RGB(0, 0, 0), false, 0);
   if (m_rubber->m_ptable->RenderSolid())
      psur->SetFillColor(RGB(192, 192, 192));
   else
      psur->SetFillColor(-1);
   psur->SetBorderColor(-1, false, 0);
   psur->SetObject(this);

   if (!m_rubber->m_d.m_showInEditor)
   {
      vector<Vertex2D> outline;
      m_rubber->GetEditorOutline(outline, nullptr, 4.0f * powf(10.0f, (10.0f - HIT_SHAPE_DETAIL_LEVEL) * (float)(1.0 / 1.5)));
      if (!outline.empty())
         psur->Polygon(outline.data(), (int)outline.size());
   }
   else
   {
      vector<Vertex2D> edges;
      m_rubber->GetEditorWireframe(edges);
      if (!edges.empty())
         psur->Lines(edges.data(), (int)(edges.size() / 2));
   }
}

void RubberWinUIPart::UIRenderPass2(Sur* const psur)
{
   psur->SetFillColor(-1);
   psur->SetBorderColor(RGB(0, 0, 0), false, 0);
   psur->SetLineColor(RGB(0, 0, 0), false, 0);
   psur->SetObject(this);
   psur->SetObject(nullptr); // nullptr so this won't be hit-tested

   if (!m_rubber->m_d.m_showInEditor)
   {
      vector<Vertex2D> outline;
      vector<bool> crossFlags;
      m_rubber->GetEditorOutline(outline, &crossFlags, 4.0f * powf(10.0f, (10.0f - HIT_SHAPE_DETAIL_LEVEL) * (float)(1.0 / 1.5)));

      if (!outline.empty())
         psur->Polygon(outline.data(), (int)outline.size());
      for (size_t i = 0; i < crossFlags.size(); i++)
         if (crossFlags[i])
            psur->Line(outline[i].x, outline[i].y, outline[outline.size() - i - 1].x, outline[outline.size() - i - 1].y);
   }
   else
   {
      vector<Vertex2D> edges;
      m_rubber->GetEditorWireframe(edges);
      if (!edges.empty())
         psur->Lines(edges.data(), (int)(edges.size() / 2));

      // if rotation is used don't show dragpoints
      return;
   }

   bool drawDragpoints = ((m_selectstate != SelectState::NotSelected) || (m_editor->m_vpxEditor->m_alwaysDrawDragPoints));

   // if the item is selected then draw the dragpoints (or if we are always to draw dragpoints)
   if (!drawDragpoints)
   {
      // if any of the dragpoints of this object are selected then draw all the dragpoints
      for (const auto& pdp : m_rubber->m_curve.GetPoints())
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
      for (const auto& pdp : m_rubber->m_curve.GetPoints())
      {
         psur->SetFillColor(-1);
         psur->SetBorderColor(m_pointParts.IsDragging(pdp.get()) ? RGB(0, 255, 0) : RGB(255, 0, 0), false, 0);
         psur->SetObject(m_pointParts.Get(pdp.get()));

         psur->Ellipse2(pdp->GetX(), pdp->GetY(), 8);
      }
   }
}
