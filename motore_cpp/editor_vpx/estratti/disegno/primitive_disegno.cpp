// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   ui/win/parts/PrimitiveWinUIPart.cpp 33-35 UIRenderPass1
//   ui/win/parts/PrimitiveWinUIPart.cpp 37-79 UIRenderPass2
#include "core/stdafx.h"
#include "disegno/PrimitiveWinUIPart.h"

void PrimitiveWinUIPart::UIRenderPass1(Sur* const psur)
{
}

void PrimitiveWinUIPart::UIRenderPass2(Sur* const psur)
{
   m_primitive->RecalculateMatrices();
   m_primitive->TransformVertices();

   psur->SetLineColor(RGB(0, 0, 0), false, 1);
   psur->SetObject(this);
   if (!m_primitive->m_d.m_displayTexture)
   {
      vector<Vertex2D> edges, polyline;
      m_primitive->GetEditorWireframe(edges, polyline);
      if (!edges.empty())
         psur->Lines(edges.data(), (int)(edges.size() / 2));
      if (!polyline.empty())
         psur->Polyline(polyline.data(), (int)polyline.size());
   }

   // draw center marker
   psur->SetLineColor(RGB(128, 128, 128), false, 1);
   psur->Line(m_primitive->m_d.m_vPosition.x - 10.0f, m_primitive->m_d.m_vPosition.y, m_primitive->m_d.m_vPosition.x + 10.0f, m_primitive->m_d.m_vPosition.y);
   psur->Line(m_primitive->m_d.m_vPosition.x, m_primitive->m_d.m_vPosition.y - 10.0f, m_primitive->m_d.m_vPosition.x, m_primitive->m_d.m_vPosition.y + 10.0f);

   if (m_primitive->m_d.m_displayTexture)
   {
      Texture* const ppi = m_primitive->m_ptable->GetImage(m_primitive->m_d.m_szImage);
      if (ppi && m_editor->m_gdiTextureCache.Get(*ppi))
      {
         vector<Vertex2D> triangles;
         m_primitive->GetEditorTriangles(triangles);
         vector<RenderVertex> vvertex;
         vvertex.reserve(triangles.size());
         for (const Vertex2D& v : triangles)
         {
            RenderVertex rv;
            rv.x = v.x;
            rv.y = v.y;
            vvertex.push_back(rv);
         }
         psur->PolygonImage(vvertex, m_editor->m_gdiTextureCache.Get(*ppi), m_primitive->m_ptable->m_left, m_primitive->m_ptable->m_top, m_primitive->m_ptable->m_right,
            m_primitive->m_ptable->m_bottom, ppi->m_width, ppi->m_height);
      }
   }
}
