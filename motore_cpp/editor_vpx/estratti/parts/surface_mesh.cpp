// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/surface.cpp 364-563 Surface::GenerateMesh
//   parts/surface.cpp 565-629 Surface::ExportMesh
#include "core/stdafx.h"
#include "parts/surface.h"

void Surface::GenerateMesh(vector<Vertex3D_NoTex2> &topBuf, vector<Vertex3D_NoTex2> &sideBuf, vector<WORD> &topBottomIndices, vector<WORD> &sideIndices)
{
   vector<RenderVertex> vvertex;
   m_curve.GetRgVertex(vvertex);
   float *rgtexcoord = nullptr;

   // GetTextureCoords pairs the control points with m_dragpoints, so it needs the original point order
   Texture * const pinSide = m_ptable->GetImage(m_d.m_szSideImage);
   if (pinSide)
      m_curve.GetTextureCoords(vvertex, &rgtexcoord);

   // The mesh generation assumes the canonical winding (ear-clipping triangulation,
   // side face normals), so a reversed point order used to leave the top face empty.
   // Texture coordinates are per vertex, so they are reversed along with it
   if (NormalizeWindingOrder(vvertex) && rgtexcoord)
      std::reverse(rgtexcoord, rgtexcoord + vvertex.size());

   m_numVertices = (unsigned int)vvertex.size();
   Vertex2D * const rgnormal = new Vertex2D[m_numVertices];

   for (unsigned int i = 0; i < m_numVertices; i++)
   {
      const RenderVertex * const pv1 = &vvertex[i];
      const RenderVertex * const pv2 = &vvertex[(i < m_numVertices - 1) ? (i + 1) : 0];
      const float dx = pv1->x - pv2->x;
      const float dy = pv1->y - pv2->y;

      const float inv_len = 1.0f / sqrtf(dx*dx + dy*dy);

      rgnormal[i].x = dy*inv_len;
      rgnormal[i].y = dx*inv_len;
   }

   sideBuf.resize(m_numVertices * 4);
   memset(sideBuf.data(), 0, sizeof(Vertex3D_NoTex2)*m_numVertices * 4);
   Vertex3D_NoTex2 *verts = sideBuf.data();

   const float bottom = m_d.m_heightbottom;
   const float top = m_d.m_heighttop;

   int offset = 0;
   // Render side
   for (unsigned int i = 0; i < m_numVertices; i++, offset += 4)
   {
      const RenderVertex * const pv1 = &vvertex[i];
      const RenderVertex * const pv2 = &vvertex[(i < m_numVertices - 1) ? (i + 1) : 0];

      const int a = (i == 0) ? (m_numVertices - 1) : (i - 1);
      const int c = (i < m_numVertices - 1) ? (i + 1) : 0;

      Vertex2D vnormal[2];
      if (pv1->smooth)
      {
         vnormal[0].x = (rgnormal[a].x + rgnormal[i].x)*0.5f;
         vnormal[0].y = (rgnormal[a].y + rgnormal[i].y)*0.5f;
      }
      else
      {
         vnormal[0].x = rgnormal[i].x;
         vnormal[0].y = rgnormal[i].y;
      }

      if (pv2->smooth)
      {
         vnormal[1].x = (rgnormal[i].x + rgnormal[c].x)*0.5f;
         vnormal[1].y = (rgnormal[i].y + rgnormal[c].y)*0.5f;
      }
      else
      {
         vnormal[1].x = rgnormal[i].x;
         vnormal[1].y = rgnormal[i].y;
      }

      vnormal[0].Normalize();
      vnormal[1].Normalize();

      {
         verts[offset    ].x = pv1->x;   verts[offset    ].y = pv1->y;   verts[offset    ].z = bottom;
         verts[offset + 1].x = pv1->x;   verts[offset + 1].y = pv1->y;   verts[offset + 1].z = top;
         verts[offset + 2].x = pv2->x;   verts[offset + 2].y = pv2->y;   verts[offset + 2].z = top;
         verts[offset + 3].x = pv2->x;   verts[offset + 3].y = pv2->y;   verts[offset + 3].z = bottom;
         if (pinSide)
         {
            verts[offset].tu = rgtexcoord[i];
            verts[offset].tv = 1.0f;

            verts[offset + 1].tu = rgtexcoord[i];
            verts[offset + 1].tv = 0;

            verts[offset + 2].tu = rgtexcoord[c];
            verts[offset + 2].tv = 0;

            verts[offset + 3].tu = rgtexcoord[c];
            verts[offset + 3].tv = 1.0f;
         }

         verts[offset].nx = vnormal[0].x;
         verts[offset].ny = -vnormal[0].y;
         verts[offset].nz = 0;

         verts[offset + 1].nx = vnormal[0].x;
         verts[offset + 1].ny = -vnormal[0].y;
         verts[offset + 1].nz = 0;

         verts[offset + 2].nx = vnormal[1].x;
         verts[offset + 2].ny = -vnormal[1].y;
         verts[offset + 2].nz = 0;

         verts[offset + 3].nx = vnormal[1].x;
         verts[offset + 3].ny = -vnormal[1].y;
         verts[offset + 3].nz = 0;
      }
   }
   delete[] rgnormal;

   // prepare index buffer for sides
   {
      sideIndices.resize(m_numVertices * 6);
      int offset2 = 0;
      for (unsigned int i = 0; i < m_numVertices; i++, offset2 += 4)
      {
         sideIndices[i * 6    ] = offset2;
         sideIndices[i * 6 + 1] = offset2 + 1;
         sideIndices[i * 6 + 2] = offset2 + 2;
         sideIndices[i * 6 + 3] = offset2;
         sideIndices[i * 6 + 4] = offset2 + 2;
         sideIndices[i * 6 + 5] = offset2 + 3;
      }

      // not necessary to reorder
      /*WORD* const tmp = reorderForsyth(sideIndices, numVertices * 4);
      if (tmp != nullptr)
      {
      memcpy(sideIndices.data(), tmp, sideIndices.size()*sizeof(WORD));
      delete[] tmp;
      }*/
   }

   // draw top
   SAFE_VECTOR_DELETE(rgtexcoord);
   {
      topBottomIndices.clear();

      {
      vector<unsigned int> vpoly(m_numVertices);
      for (unsigned int i = 0; i < m_numVertices; i++)
         vpoly[i] = i;

      PolygonToTriangles(vvertex, vpoly, topBottomIndices, false);
      }

      m_numPolys = (unsigned int)(topBottomIndices.size() / 3);
      if (m_numPolys == 0)
      {
         // no polys to render leave vertex buffer undefined 
         return;
      }

      const float heightNotDropped = m_d.m_heighttop;
      const float heightDropped = m_d.m_heightbottom + 0.1f;

      const float inv_tablewidth = 1.0f / (m_ptable->m_right - m_ptable->m_left);
      const float inv_tableheight = 1.0f / (m_ptable->m_bottom - m_ptable->m_top);

      topBuf.resize(m_numVertices * 3);
      Vertex3D_NoTex2 * const vertsTop[3] = { topBuf.data(), &topBuf[m_numVertices], &topBuf[m_numVertices * 2] };

      for (unsigned int i = 0; i < m_numVertices; i++)
      {
         const RenderVertex * const pv0 = &vvertex[i];

         vertsTop[0][i].x = pv0->x;
         vertsTop[0][i].y = pv0->y;
         vertsTop[0][i].z = heightNotDropped;
         vertsTop[0][i].tu = pv0->x * inv_tablewidth;
         vertsTop[0][i].tv = pv0->y * inv_tableheight;
         vertsTop[0][i].nx = 0;
         vertsTop[0][i].ny = 0;
         vertsTop[0][i].nz = 1.0f;

         vertsTop[1][i].x = pv0->x;
         vertsTop[1][i].y = pv0->y;
         vertsTop[1][i].z = heightDropped;
         vertsTop[1][i].tu = pv0->x * inv_tablewidth;
         vertsTop[1][i].tv = pv0->y * inv_tableheight;
         vertsTop[1][i].nx = 0;
         vertsTop[1][i].ny = 0;
         vertsTop[1][i].nz = 1.0f;

         vertsTop[2][i].x = pv0->x;
         vertsTop[2][i].y = pv0->y;
         vertsTop[2][i].z = m_d.m_heightbottom;
         vertsTop[2][i].tu = pv0->x * inv_tablewidth;
         vertsTop[2][i].tv = pv0->y * inv_tableheight;
         vertsTop[2][i].nx = 0;
         vertsTop[2][i].ny = 0;
         vertsTop[2][i].nz = -1.0f;
      }
   }
}

void Surface::ExportMesh(ObjLoader& loader)
{
   const float oldBottomHeight = m_d.m_heightbottom;
   const float oldTopHeight = m_d.m_heighttop;

   vector<Vertex3D_NoTex2> topBuf;
   vector<Vertex3D_NoTex2> sideBuf;
   vector<WORD> topBottomIndices;
   vector<WORD> sideIndices;
   GenerateMesh(topBuf, sideBuf, topBottomIndices, sideIndices);

   m_d.m_heightbottom = oldBottomHeight;
   m_d.m_heighttop = oldTopHeight;

   const string& name = m_name;
   if (!topBuf.empty() && m_d.m_topBottomVisible && !m_d.m_sideVisible)
   {
      loader.WriteObjectName(name);
      loader.WriteVertexInfo(topBuf.data(), m_numVertices);
      const Texture * const tex = m_ptable->GetImage(m_d.m_szImage);
      const Material * const mat = m_ptable->GetMaterial(m_d.m_szTopMaterial);
      if (tex)
      {
         loader.WriteMaterial(m_d.m_szImage, PathToUTF8(tex->GetFilePath()), mat); // Written as text in the .mtl file
         loader.UseTexture(m_d.m_szImage);
      }
      else
      {
         loader.WriteMaterial("none"s, string(), mat);
         loader.UseTexture("none"s);
      }
      loader.WriteFaceInfo(topBottomIndices);
      loader.UpdateFaceOffset(m_numVertices);
   }
   else if (!topBuf.empty() && m_d.m_topBottomVisible && m_d.m_sideVisible)
   {
      Vertex3D_NoTex2 * const tmp = new Vertex3D_NoTex2[m_numVertices * 5];
      memcpy(tmp, sideBuf.data(), sizeof(Vertex3D_NoTex2) * m_numVertices * 4);
      memcpy(tmp + m_numVertices * 4, topBuf.data(), sizeof(Vertex3D_NoTex2)*m_numVertices);
      loader.WriteObjectName(name);
      loader.WriteVertexInfo(tmp, m_numVertices * 5);
      delete[] tmp;

      const Material * const mat = m_ptable->GetMaterial(m_d.m_szTopMaterial);
      loader.WriteMaterial(m_d.m_szTopMaterial, string(), mat);
      loader.UseTexture(m_d.m_szTopMaterial);
      WORD * const __restrict idx = new WORD[topBottomIndices.size() + sideIndices.size()];
      memcpy(idx, sideIndices.data(), sideIndices.size()*sizeof(WORD));
      for (size_t i = 0; i < topBottomIndices.size(); i++)
         idx[sideIndices.size() + i] = topBottomIndices[i] + m_numVertices * 4;
      loader.WriteFaceInfoList(idx, (unsigned int)(topBottomIndices.size() + sideIndices.size()));
      loader.UpdateFaceOffset(m_numVertices * 5);
      delete[] idx;
   }
   else if (!m_d.m_topBottomVisible && m_d.m_sideVisible)
   {
      loader.WriteObjectName(name);
      loader.WriteVertexInfo(sideBuf.data(), m_numVertices * 4);
      const Material * const mat = m_ptable->GetMaterial(m_d.m_szSideMaterial);
      loader.WriteMaterial(m_d.m_szSideMaterial, string(), mat);
      loader.UseTexture(m_d.m_szSideMaterial);
      loader.WriteFaceInfo(sideIndices);
      loader.UpdateFaceOffset(m_numVertices * 4);
   }
}
