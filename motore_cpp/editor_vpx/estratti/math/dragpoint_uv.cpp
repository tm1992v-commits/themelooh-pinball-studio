// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   math/dragpoint.cpp 160-258 DragPointCurve::GetTextureCoords
#include "core/stdafx.h"
#include "math/dragpoint.h"

void DragPointCurve::GetTextureCoords(const vector<RenderVertex> &vv, float **ppcoords) const
{
   vector<int> vitexpoints;
   vector<int> virenderpoints;
   bool noCoords = false;

   const int cpoints = (int)vv.size();
   int icontrolpoint = 0;

   *ppcoords = nullptr;
   if ((cpoints == 0) || m_dragpoints.empty())
      return; // Degenerate outline: no render vertices to map

   *ppcoords = new float[cpoints];
   memset(*ppcoords, 0, sizeof(float) * cpoints);

   for (int i = 0; i < cpoints; ++i)
   {
      const RenderVertex *const prv = &vv[i];
      if (prv->controlPoint)
      {
         if ((icontrolpoint < (int)m_dragpoints.size()) && !m_dragpoints[icontrolpoint]->IsAutoTextureCoordinate())
         {
            vitexpoints.push_back(icontrolpoint);
            virenderpoints.push_back(i);
         }
         ++icontrolpoint;
      }
   }

   if (vitexpoints.empty())
   {
      // Special case - no texture coordinates were specified
      // Make them up starting at point 0
      vitexpoints.push_back(0);
      virenderpoints.push_back(0);

      noCoords = true;
   }

   // Wrap the array around so we cover the last section
   vitexpoints.push_back(vitexpoints[0] + (int)m_dragpoints.size());
   virenderpoints.push_back(virenderpoints[0] + cpoints);

   for (int i = 0; i < (int)vitexpoints.size() - 1; ++i)
   {
      const int startrenderpoint = virenderpoints[i] % cpoints;
      int endrenderpoint = virenderpoints[(i < cpoints - 1) ? (i + 1) : 0] % cpoints;

      float starttexcoord;
      float endtexcoord;
      if (noCoords)
      {
         starttexcoord = 0.0f;
         endtexcoord = 1.0f;
      }
      else
      {
         starttexcoord = m_dragpoints[vitexpoints[i] % m_dragpoints.size()]->GetTextureCoordinateU();
         endtexcoord = m_dragpoints[vitexpoints[i + 1] % m_dragpoints.size()]->GetTextureCoordinateU();
      }

      const float deltacoord = endtexcoord - starttexcoord;

      if (endrenderpoint <= startrenderpoint)
         endrenderpoint += cpoints;

      float totallength = 0.0f;
      for (int l = startrenderpoint; l < endrenderpoint; ++l)
      {
         const Vertex2D *const pv1 = &vv[l % cpoints];
         const Vertex2D *const pv2 = &vv[(l + 1) % cpoints];

         const float dx = pv1->x - pv2->x;
         const float dy = pv1->y - pv2->y;
         const float length = sqrtf(dx * dx + dy * dy);

         totallength += length;
      }

      float partiallength = 0.0f;
      for (int l = startrenderpoint; l < endrenderpoint; ++l)
      {
         const Vertex2D *const pv1 = &vv[l % cpoints];
         const Vertex2D *const pv2 = &vv[(l + 1) % cpoints];

         const float dx = pv1->x - pv2->x;
         const float dy = pv1->y - pv2->y;
         const float length = sqrtf(dx * dx + dy * dy);
         if (totallength == 0.0f)
            totallength = 1.0f;
         const float texcoord = partiallength / totallength;

         (*ppcoords)[l % cpoints] = (texcoord * deltacoord) + starttexcoord;

         partiallength += length;
      }
   }
}
