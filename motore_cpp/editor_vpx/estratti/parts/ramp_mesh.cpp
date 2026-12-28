// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of VUPIICS src/parts/ramp.cpp (GPLv3+, commit be52dd4, Copyright (C)
// TheMelooh / original Visual Pinball X developers), 2026-12-28: ONLY the outline and the mesh of the ramp, copied
// UNCHANGED for the PRO editor (motore_cpp/editor_vpx, a library that never goes into the exported games).
// Copied lines: 165-172 AssignHeightToControlPoint, 187-347 GetRampVertex, 351-388 GetSurfaceHeight,
// 982-989 IsHabitrail, 991-1043 CreateWire, 1045-1168 GenerateWireMesh, 1948-2114 ExportMesh,
// 2118-2314 GenerateRampMesh. TPS lines: only this comment and the includes.
#include "core/stdafx.h"
#include "parts/ramp.h"

void Ramp::AssignHeightToControlPoint(const RenderVertex3D &v, const float height) const
{
   for (size_t i = 0; i < m_curve.GetPoints().size(); i++)
   {
      if (m_curve.GetPoints()[i]->GetX() == v.x && m_curve.GetPoints()[i]->GetY() == v.y)
         m_curve.GetPoints()[i]->SetCalcHeight(height);
   }
}

Vertex2D *Ramp::GetRampVertex(
   int &pcvertex, float **const ppheight, bool **const ppfCross, float **const ppratio, Vertex2D **const pMiddlePoints, const float _accuracy, const bool inc_width) const
{
   vector<RenderVertex3D> vvertex;
   GetCentralCurve(vvertex, _accuracy);
   // vvertex are the 2D vertices forming the central curve of the ramp as seen from above

   const int cvertex = (int)vvertex.size();
   pcvertex = cvertex;
   Vertex2D * const rgvLocal = new Vertex2D[cvertex * 2];

   if (ppheight)
   {
      *ppheight = new float[cvertex];
   }
   if (ppfCross)
   {
      *ppfCross = new bool[cvertex];
   }
   if (ppratio)
   {
      *ppratio = new float[cvertex];
   }
   if (pMiddlePoints)
   {
      *pMiddlePoints = new Vertex2D[cvertex];
   }

   // Compute an approximation to the length of the central curve
   // by adding up the lengths of the line segments.
   float totallength = 0;
   const float bottomHeight = m_d.m_heightbottom;
   const float topHeight = m_d.m_heighttop;

   for (int i = 0; i < (cvertex - 1); i++)
   {
      const RenderVertex3D & v1 = vvertex[i];
      const RenderVertex3D & v2 = vvertex[i + 1];

      const float dx = v1.x - v2.x;
      const float dy = v1.y - v2.y;
      const float length = sqrtf(dx*dx + dy*dy);

      totallength += length;
   }

   float currentlength = 0;
   for (int i = 0; i < cvertex; i++)
   {
      // clamp next and prev as ramps do not loop
      const RenderVertex3D & vprev = vvertex[(i > 0) ? i - 1 : i];
      const RenderVertex3D & vnext = vvertex[(i < (cvertex - 1)) ? i + 1 : i];
      const RenderVertex3D & vmiddle = vvertex[i];

      if (ppfCross)
         (*ppfCross)[i] = vmiddle.controlPoint;

      Vertex2D vnormal;
      {
         // Get normal at this point
         // Notice that these values equal the ones in the line
         // equation and could probably be substituted by them.
         Vertex2D v1normal(vprev.y - vmiddle.y, vmiddle.x - vprev.x);   // vector vmiddle-vprev rotated RIGHT
         Vertex2D v2normal(vmiddle.y - vnext.y, vnext.x - vmiddle.x);   // vector vnext-vmiddle rotated RIGHT

         // special handling for beginning and end of the ramp, as ramps do not loop
         if (i == (cvertex - 1))
         {
            v1normal.Normalize();
            vnormal = v1normal;
         }
         else if (i == 0)
         {
            v2normal.Normalize();
            vnormal = v2normal;
         }
         else
         {
            v1normal.Normalize();
            v2normal.Normalize();

            if (fabsf(v1normal.x - v2normal.x) < 0.0001f && fabsf(v1normal.y - v2normal.y) < 0.0001f)
            {
               // Two parallel segments
               vnormal = v1normal;
            }
            else
            {
               // Find intersection of the two edges meeting this points, but
               // shift those lines outwards along their normals

               // First line
               const float A = vprev.y - vmiddle.y;
               const float B = vmiddle.x - vprev.x;

               // Shift line along the normal
               const float C = A*(v1normal.x - vprev.x) + B*(v1normal.y - vprev.y);

               // Second line
               const float D = vnext.y - vmiddle.y;
               const float E = vmiddle.x - vnext.x;

               // Shift line along the normal
               const float F = D*(v2normal.x - vnext.x) + E*(v2normal.y - vnext.y);

               const float det = A*E - B*D;
               const float inv_det = (det != 0.0f) ? 1.0f / det : 0.0f;

               const float intersectx = (B*F - E*C)*inv_det;
               const float intersecty = (C*D - A*F)*inv_det;

               vnormal.x = vmiddle.x - intersectx;
               vnormal.y = vmiddle.y - intersecty;
            }
         }
      }

      // Update current length along the ramp.
      {
         const float dx = vprev.x - vmiddle.x;
         const float dy = vprev.y - vmiddle.y;
         const float length = sqrtf(dx*dx + dy*dy);

         currentlength += length;
      }

      const float percentage = (totallength != 0.f) ? currentlength / totallength : 0.f;
      float widthcur = percentage * (m_d.m_widthtop - m_d.m_widthbottom) + m_d.m_widthbottom;
      if (ppheight)
      {
         (*ppheight)[i] = vmiddle.z + percentage * (topHeight - bottomHeight) + bottomHeight;
      }

      AssignHeightToControlPoint(vvertex[i], vmiddle.z + percentage * (topHeight - bottomHeight) + bottomHeight);
      if (ppratio)
      {
         (*ppratio)[i] = 1.0f - percentage;
      }
      // only change the width if we want to create vertices for rendering or for the editor
      // the collision engine uses flat type ramps
      if (IsHabitrail() && m_d.m_type != RampType1Wire)
      {
         widthcur = m_d.m_wireDistanceX;
         if (inc_width)
            widthcur += 20.0f;
      }
      else if (m_d.m_type == RampType1Wire)
      {
         widthcur = m_d.m_wireDiameter;
      }

      if (pMiddlePoints)
      {
         (*pMiddlePoints)[i] = Vertex2D(vmiddle.x, vmiddle.y) + vnormal;
      }
      rgvLocal[i                  ] = Vertex2D(vmiddle.x, vmiddle.y) + (widthcur*0.5f) * vnormal;
      rgvLocal[cvertex * 2 - i - 1] = Vertex2D(vmiddle.x, vmiddle.y) - (widthcur*0.5f) * vnormal;
   }

   return rgvLocal;
}

float Ramp::GetSurfaceHeight(float x, float y) const
{
   vector<RenderVertex3D> vvertex;
   GetCentralCurve(vvertex);

   int iSeg;
   Vertex2D vOut;
   ClosestPointOnPolygon(vvertex, Vertex2D(x, y), vOut, iSeg, false);

   if (iSeg == -1)
      return 0.0f; // Object is not on ramp path

   // Go through vertices (including iSeg itself) counting control points until iSeg
   float totallength = 0.f;
   float startlength = 0.f;

   const int cvertex = (int)vvertex.size();
   for (int i2 = 1; i2 < cvertex; i2++)
   {
      const float dx = vvertex[i2].x - vvertex[i2 - 1].x;
      const float dy = vvertex[i2].y - vvertex[i2 - 1].y;
      const float len = sqrtf(dx*dx + dy*dy);
      if (i2 <= iSeg)
         startlength += len;

      totallength += len;
   }

   const float dx = vOut.x - vvertex[iSeg].x;
   const float dy = vOut.y - vvertex[iSeg].y;
   const float len = sqrtf(dx*dx + dy*dy);
   startlength += len; // Add the distance the object is between the two closest polyline segments.  Matters mostly for straight edges. Z does not respect that yet!

   const float topHeight = m_d.m_heighttop;
   const float bottomHeight = m_d.m_heightbottom;

   return vvertex[iSeg].z + ((totallength != 0.f) ? startlength / totallength : 0.f) * (topHeight - bottomHeight) + bottomHeight;
}

bool Ramp::IsHabitrail() const
{
   return m_d.m_type == RampType4Wire
       || m_d.m_type == RampType1Wire
       || m_d.m_type == RampType2Wire
       || m_d.m_type == RampType3WireLeft
       || m_d.m_type == RampType3WireRight;
}

void Ramp::CreateWire(const int numRings, const int numSegments, const Vertex2D * const midPoints, Vertex3D_NoTex2 * const rgvbuf) const
{
   Vertex3Ds prevB;
   for (int i = 0, index = 0; i < numRings; i++)
   {
      const int i2 = (i == (numRings - 1)) ? i : i + 1;
      const float height = m_rgheightInit[i];

      Vertex3Ds tangent(midPoints[i2].x - midPoints[i].x, midPoints[i2].y - midPoints[i].y, m_rgheightInit[i2] - m_rgheightInit[i]);
      if (i == numRings - 1)
      {
         // for the last spline point use the previous tangent again, otherwise we won't see the complete wire (it stops one control point too early)
         tangent.x = midPoints[i].x - midPoints[i - 1].x;
         tangent.y = midPoints[i].y - midPoints[i - 1].y;
      }
	  Vertex3Ds binorm;
	  Vertex3Ds normal;
	  if (i == 0)
      {
         Vertex3Ds up(midPoints[i2].x + midPoints[i].x, midPoints[i2].y + midPoints[i].y, m_rgheightInit[i2] - height);
         normal = CrossProduct(tangent, up);     //normal
         binorm = CrossProduct(tangent, normal);
      }
      else
      {
         normal = CrossProduct(prevB, tangent);
         binorm = CrossProduct(tangent, normal);
      }
      binorm.Normalize();
      normal.Normalize();
      prevB = binorm;

      const float inv_numRings = 1.0f / (float)numRings;
      const float inv_numSegments = 1.0f / (float)numSegments;
	  const float u = (float)i*inv_numRings;
	  for (int j = 0; j < numSegments; j++, index++)
      {
         const float v = ((float)j + u)*inv_numSegments;
         const Vertex3Ds tmp = GetRotatedAxis((float)j*(360.0f*inv_numSegments), tangent, normal) * ((float)m_d.m_wireDiameter*0.5f);
         rgvbuf[index].x = midPoints[i].x + tmp.x;
         rgvbuf[index].y = midPoints[i].y + tmp.y;
         rgvbuf[index].z = height + tmp.z;
         //texel
         rgvbuf[index].tu = u;
         rgvbuf[index].tv = v;
         const Vertex3Ds n(rgvbuf[index].x - midPoints[i].x, rgvbuf[index].y - midPoints[i].y, rgvbuf[index].z - height);
         const float len = 1.0f / sqrtf(n.x*n.x + n.y*n.y + n.z*n.z);
         rgvbuf[index].nx = n.x*len;
         rgvbuf[index].ny = n.y*len;
         rgvbuf[index].nz = n.z*len;
      }
   }
}

void Ramp::GenerateWireMesh(Vertex3D_NoTex2 **meshBuf1, Vertex3D_NoTex2 **meshBuf2)
{
   Vertex2D * middlePoints = 0;
   int accuracy;
   if (m_ptable->GetDetailLevel() < 5)
   {
      accuracy = 6;
   }
   else if (m_ptable->GetDetailLevel() >= 5 && m_ptable->GetDetailLevel() < 8)
   {
      accuracy = 8;
   }
   else
   {
      accuracy = (int)((float)m_ptable->GetDetailLevel() * 1.30000007152557373046875f); // see below
   }

   // as solid ramps are rendered into the static buffer, always use maximum precision
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
   if (!mat->m_bOpacityActive)
      accuracy = (int)(10.f * 1.30000007152557373046875f); // see above

   delete [] m_rgheightInit;
   m_rgheightInit = nullptr;

   int splinePoints;
   const Vertex2D * const rgvLocal = GetRampVertex(splinePoints, &m_rgheightInit, nullptr, nullptr, (m_d.m_type != RampType1Wire) ? nullptr : &middlePoints, -1, false);

   const int numRings = splinePoints;
   const int numSegments = accuracy;
   if (numRings < 2)
   {
      // a wire needs at least 2 rings to be drawn, emit an empty mesh otherwise
      m_numVertices = 0;
      m_numIndices = 0;
      m_meshIndices.clear();
      delete[] rgvLocal;
      delete[] middlePoints;
      return;
   }
   m_numVertices = numRings*numSegments;
   m_numIndices = 6 * ((numRings-1)*numSegments); //m_numVertices*2+2;

   if (*meshBuf1 == nullptr)
      *meshBuf1 = new Vertex3D_NoTex2[m_numVertices];

   Vertex2D *tmpPoints = new Vertex2D[splinePoints];
   for (int i = 0; i < splinePoints; i++)
      tmpPoints[i] = rgvLocal[splinePoints * 2 - i - 1];

   m_vertBuffer = new Vertex3D_NoTex2[m_numVertices];
   m_vertBuffer2 = nullptr;
   m_meshIndices.resize(m_numIndices);

   if (m_d.m_type != RampType1Wire)
   {
      m_vertBuffer2 = new Vertex3D_NoTex2[m_numVertices];
      if (*meshBuf2 == nullptr)
         *meshBuf2 = new Vertex3D_NoTex2[m_numVertices];
   }

   if (m_d.m_type != RampType1Wire)
   {
      CreateWire(numRings, numSegments, rgvLocal, m_vertBuffer);
      CreateWire(numRings, numSegments, tmpPoints, m_vertBuffer2);
   }
   else
      CreateWire(numRings, numSegments, middlePoints, m_vertBuffer);

   // calculate faces
   for (int i = 0; i < numRings - 1; i++)
      for (int j = 0; j < numSegments; j++)
      {
         int quad[4];
         quad[0] = i*numSegments + j;

         quad[1] = i*numSegments;
         if (j != numSegments - 1)
            quad[1] += j + 1;

         if (i != numRings - 1)
         {
            quad[2] = (i + 1)*numSegments + j;
            quad[3] = (i + 1)*numSegments;
            if (j != numSegments - 1)
               quad[3] += j + 1;
         }
         else
         {
            quad[2] = j;
            if (j != numSegments - 1)
               quad[3] = j + 1;
            else
               quad[3] = 0;
         }

         const unsigned int offs = (i*numSegments + j) * 6;
         m_meshIndices[offs    ] = quad[0];
         m_meshIndices[offs + 1] = quad[1];
         m_meshIndices[offs + 2] = quad[2];
         m_meshIndices[offs + 3] = quad[3];
         m_meshIndices[offs + 4] = quad[2];
         m_meshIndices[offs + 5] = quad[1];
      }

   memcpy(*meshBuf1, m_vertBuffer, sizeof(Vertex3D_NoTex2)*m_numVertices);

   if (m_d.m_type != RampType1Wire)
   {
      memcpy(*meshBuf2, m_vertBuffer2, sizeof(Vertex3D_NoTex2)*m_numVertices);
   }

   // not necessary to reorder
   /*WORD* const tmp = reorderForsyth(m_meshIndices, m_numVertices);
   if (tmp != nullptr)
   {
   memcpy(m_meshIndices.data(), tmp, m_meshIndices.size()*sizeof(WORD));
   delete[] tmp;
   }*/

   delete[] rgvLocal;
   delete[] middlePoints;
   delete[] tmpPoints;
}

void Ramp::ExportMesh(ObjLoader& loader)
{
   if (m_d.m_visible)
   {
      const string& name = m_name;
      loader.WriteObjectName(name);
      if (!IsHabitrail())
      {
         Vertex3D_NoTex2 *rampMesh = nullptr;
         GenerateRampMesh(&rampMesh);
         const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
         const int listLength = max(0, (m_rampVertex - 1) * 6);
         unsigned int numVers = m_numVertices * 3;
         if (m_d.m_rightwallheightvisible == 0.0f && m_d.m_leftwallheightvisible == 0.0f)
            numVers = m_numVertices;
         loader.WriteVertexInfo(rampMesh, numVers);
         loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
         loader.UseTexture(m_d.m_szMaterial);

         if (m_d.m_rightwallheightvisible != 0.f && m_d.m_leftwallheightvisible != 0.f)
         {
            loader.WriteFaceInfoList(m_meshIndices.data(), listLength * 3);
            loader.UpdateFaceOffset(numVers);
         }
         else
         {
            if (m_d.m_rightwallheightvisible != 0.0f)
            {
               loader.WriteFaceInfoList(m_meshIndices.data(), listLength * 2);
               loader.UpdateFaceOffset(m_numVertices * 3);
            }
            else if (m_d.m_leftwallheightvisible != 0.0f)
            {
               loader.WriteFaceInfoList(m_meshIndices.data(), listLength);
               loader.UpdateFaceOffset(m_numVertices * 2);
               loader.WriteFaceInfoList(m_meshIndices.data(), listLength);
               loader.UpdateFaceOffset(m_numVertices);
            }
            else
            {
               loader.WriteFaceInfoList(m_meshIndices.data(), listLength);
               loader.UpdateFaceOffset(m_numVertices);
            }
         }
         delete[] rampMesh;
      }
      else
      {
         Vertex3D_NoTex2 *tmpBuf1 = nullptr, *tmpBuf2 = nullptr;
         GenerateWireMesh(&tmpBuf1, &tmpBuf2);
         const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
         if (m_d.m_type == RampType1Wire)
         {
            loader.WriteVertexInfo(tmpBuf1, m_numVertices);
            loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
            loader.UseTexture(m_d.m_szMaterial);
            loader.WriteFaceInfo(m_meshIndices);
            loader.UpdateFaceOffset(m_numVertices);
         }
         else if (m_d.m_type == RampType2Wire)
         {
            Vertex3D_NoTex2 * const tmp = new Vertex3D_NoTex2[m_numVertices * 2];
            memcpy(tmp, tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices], tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            for (int i = 0; i < m_numVertices * 2; i++)
               tmp[i].z += 3.0f;
            loader.WriteVertexInfo(tmp, m_numVertices * 2);
            delete[] tmp;
            loader.WriteFaceInfo(m_meshIndices);
            loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
            loader.UseTexture(m_d.m_szMaterial);
            WORD * const idx = new WORD[m_meshIndices.size()];
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            loader.UpdateFaceOffset(m_numVertices * 2);
            delete[] idx;
         }
         else if (m_d.m_type == RampType4Wire)
         {
            Vertex3D_NoTex2 * const tmp = new Vertex3D_NoTex2[m_numVertices * 4];
            memcpy(tmp, tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices], tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices * 2], tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices * 3], tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            for (int i = 0; i < m_numVertices * 2; i++)
               tmp[i].z += m_d.m_wireDistanceY*0.5f;

            for (int i = m_numVertices * 2; i < m_numVertices * 4; i++)
               tmp[i].z += 3.0f;
            loader.WriteVertexInfo(tmp, m_numVertices * 4);
            delete[] tmp;
            loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
            loader.UseTexture(m_d.m_szMaterial);
            loader.WriteFaceInfo(m_meshIndices);
            WORD * const idx = new WORD[m_meshIndices.size()];
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices * 2;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices * 3;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            loader.UpdateFaceOffset(m_numVertices * 4);
            delete[] idx;
         }
         else if (m_d.m_type == RampType3WireLeft)
         {
            Vertex3D_NoTex2 * const tmp = new Vertex3D_NoTex2[m_numVertices * 3];
            memcpy(tmp, tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices], tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices * 2], tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            for (int i = 0; i < m_numVertices; i++)
               tmp[i].z += m_d.m_wireDistanceY*0.5f;

            for (int i = m_numVertices; i < m_numVertices * 3; i++)
               tmp[i].z += 3.0f;
            loader.WriteVertexInfo(tmp, m_numVertices * 3);
            delete[] tmp;
            loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
            loader.UseTexture(m_d.m_szMaterial);
            loader.WriteFaceInfo(m_meshIndices);
            WORD * const idx = new WORD[m_meshIndices.size()];
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices * 2;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            loader.UpdateFaceOffset(m_numVertices * 3);
            delete[] idx;
         }
         else if (m_d.m_type == RampType3WireRight)
         {
            Vertex3D_NoTex2 * const tmp = new Vertex3D_NoTex2[m_numVertices * 3];
            memcpy(tmp, tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices], tmpBuf1, sizeof(Vertex3D_NoTex2)*m_numVertices);
            memcpy(&tmp[m_numVertices * 2], tmpBuf2, sizeof(Vertex3D_NoTex2)*m_numVertices);
            for (int i = 0; i < m_numVertices; i++)
               tmp[i].z += m_d.m_wireDistanceY*0.5f;

            for (int i = m_numVertices; i < m_numVertices * 3; i++)
               tmp[i].z += 3.0f;
            loader.WriteVertexInfo(tmp, m_numVertices * 3);
            delete[] tmp;
            loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
            loader.UseTexture(m_d.m_szMaterial);
            loader.WriteFaceInfo(m_meshIndices);
            WORD * const __restrict idx = new WORD[m_meshIndices.size()];
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            for (size_t i = 0; i < m_meshIndices.size(); i++)
               idx[i] = m_meshIndices[i] + m_numVertices * 2;
            loader.WriteFaceInfoList(idx, (unsigned int)m_meshIndices.size());
            loader.UpdateFaceOffset(m_numVertices * 3);
            delete[] idx;
         }

         delete[] tmpBuf1;
         if (m_d.m_type != RampType1Wire)
            delete[] tmpBuf2;
      }
   }
}

void Ramp::GenerateRampMesh(Vertex3D_NoTex2 **meshBuf)
{
   const Texture * const pin = m_ptable->GetImage(m_d.m_szImage);
   float *rgheight;
   float *rgratio = nullptr;
   const Vertex2D * const rgvLocal = GetRampVertex(m_rampVertex, &rgheight, nullptr, (m_d.m_imagealignment == ImageModeWorld) ? nullptr : &rgratio, nullptr, -1, true);

   if (m_rampVertex == 0)
   {
      // degenerate curve, emit an empty mesh
      m_numVertices = 0;
      m_numIndices = 0;
      m_meshIndices.clear();
      delete[] rgvLocal;
      delete[] rgheight;
      delete[] rgratio;
      return;
   }

   const float inv_tablewidth = 1.0f / (m_ptable->m_right - m_ptable->m_left);
   const float inv_tableheight = 1.0f / (m_ptable->m_bottom - m_ptable->m_top);

   m_numVertices = m_rampVertex * 2;
   const unsigned int rgioffset = (m_rampVertex - 1) * 6;
   m_numIndices = rgioffset * 3; // to draw the full ramp in one go (could only use *1, and draw three times with offsets into vertices)

   if (*meshBuf == nullptr)
   {
      *meshBuf = new Vertex3D_NoTex2[m_numVertices * 3];
   }
   Vertex3D_NoTex2 * const buf = *meshBuf;

   m_vertBuffer = new Vertex3D_NoTex2[m_numVertices];
   m_meshIndices.resize(m_numIndices);
   for (int i = 0; i < m_rampVertex; i++)
   {
      Vertex3D_NoTex2 * const rgv3D = m_vertBuffer + i * 2;
      rgv3D[0].x = rgvLocal[i].x;
      rgv3D[0].y = rgvLocal[i].y;
      rgv3D[0].z = rgheight[i];

      rgv3D[1].x = rgvLocal[m_rampVertex * 2 - i - 1].x;
      rgv3D[1].y = rgvLocal[m_rampVertex * 2 - i - 1].y;
      rgv3D[1].z = rgv3D[0].z;

      if (pin)
      {
         if (m_d.m_imagealignment == ImageModeWorld)
         {
            rgv3D[0].tu = rgv3D[0].x * inv_tablewidth;
            rgv3D[0].tv = rgv3D[0].y * inv_tableheight;
            rgv3D[1].tu = rgv3D[1].x * inv_tablewidth;
            rgv3D[1].tv = rgv3D[1].y * inv_tableheight;
         }
         else
         {
            rgv3D[0].tu = 1.0f;
            rgv3D[0].tv = rgratio[i];
            rgv3D[1].tu = 0;
            rgv3D[1].tv = rgratio[i];
         }
      }
      else
      {
         rgv3D[0].tu = 0.0f;
         rgv3D[0].tv = 0.0f;
         rgv3D[1].tu = 0.0f;
         rgv3D[1].tv = 0.0f;
      }

      if (i == m_rampVertex - 1)
         break;

      //floor
      unsigned int offs = i * 6;
      m_meshIndices[offs] = i * 2;
      m_meshIndices[offs + 1] = i * 2 + 1;
      m_meshIndices[offs + 2] = i * 2 + 3;
      m_meshIndices[offs + 3] = i * 2;
      m_meshIndices[offs + 4] = i * 2 + 3;
      m_meshIndices[offs + 5] = i * 2 + 2;

      //walls
      offs += rgioffset;
      m_meshIndices[offs] = i * 2 + m_numVertices;
      m_meshIndices[offs + 1] = i * 2 + m_numVertices + 1;
      m_meshIndices[offs + 2] = i * 2 + m_numVertices + 3;
      m_meshIndices[offs + 3] = i * 2 + m_numVertices;
      m_meshIndices[offs + 4] = i * 2 + m_numVertices + 3;
      m_meshIndices[offs + 5] = i * 2 + m_numVertices + 2;

      offs += rgioffset;
      m_meshIndices[offs] = i * 2 + m_numVertices * 2;
      m_meshIndices[offs + 1] = i * 2 + m_numVertices * 2 + 1;
      m_meshIndices[offs + 2] = i * 2 + m_numVertices * 2 + 3;
      m_meshIndices[offs + 3] = i * 2 + m_numVertices * 2;
      m_meshIndices[offs + 4] = i * 2 + m_numVertices * 2 + 3;
      m_meshIndices[offs + 5] = i * 2 + m_numVertices * 2 + 2;
   }
   ComputeNormals(m_vertBuffer, m_numVertices, m_meshIndices.data(), (m_rampVertex - 1) * 6);

   // Flip Normals if pointing downwards instead of upwards, not necessary anymore //!! hacky, do it correct somehow else
   /*for (int i = 0; i < rampVertex; i++)
       for (int j = 0; j < 2; ++j) if (m_vertBuffer[i * 2 + j].nz < 0.0f) {
       m_vertBuffer[i * 2 + j].nx = -m_vertBuffer[i * 2 + j].nx;
       m_vertBuffer[i * 2 + j].ny = -m_vertBuffer[i * 2 + j].ny;
       m_vertBuffer[i * 2 + j].nz = -m_vertBuffer[i * 2 + j].nz;
       }*/

   unsigned int offset = 0;
   memcpy(&buf[offset], m_vertBuffer, sizeof(Vertex3D_NoTex2)*m_numVertices);
   offset += m_numVertices;

   // only calculate vertices if one or both sides are visible (!=0)
   if (m_d.m_leftwallheightvisible != 0.f || m_d.m_rightwallheightvisible != 0.f)
   {
      for (int i = 0; i < m_rampVertex; i++)
      {
         Vertex3D_NoTex2 * const rgv3D = m_vertBuffer + i * 2;

         rgv3D[1].x = rgvLocal[i].x;
         rgv3D[1].y = rgvLocal[i].y;
         rgv3D[1].z = rgheight[i] + m_d.m_rightwallheightvisible;

         if (pin && m_d.m_imageWalls)
         {
            if (m_d.m_imagealignment == ImageModeWorld)
            {
               rgv3D[0].tu = rgv3D[0].x * inv_tablewidth;
               rgv3D[0].tv = rgv3D[0].y * inv_tableheight;
            }
            else
            {
               rgv3D[0].tu = 0;
               rgv3D[0].tv = rgratio[i];
            }

            rgv3D[1].tu = rgv3D[0].tu;
            rgv3D[1].tv = rgv3D[0].tv;
         }
         else
         {
            rgv3D[0].tu = 0.0f;
            rgv3D[0].tv = 0.0f;
            rgv3D[1].tu = 0.0f;
            rgv3D[1].tv = 0.0f;
         }
      }
      ComputeNormals(m_vertBuffer, m_numVertices, m_meshIndices.data(), (m_rampVertex - 1) * 6);
      memcpy(&buf[offset], m_vertBuffer, sizeof(Vertex3D_NoTex2)*m_numVertices);
      offset += m_numVertices;

      for (int i = 0; i < m_rampVertex; i++)
      {
         Vertex3D_NoTex2 * const rgv3D = m_vertBuffer + i * 2;
         rgv3D[0].x = rgvLocal[m_rampVertex * 2 - i - 1].x;
         rgv3D[0].y = rgvLocal[m_rampVertex * 2 - i - 1].y;
         rgv3D[0].z = rgheight[i];

         rgv3D[1].x = rgv3D[0].x;
         rgv3D[1].y = rgv3D[0].y;
         rgv3D[1].z = rgheight[i] + m_d.m_leftwallheightvisible;

         if (pin && m_d.m_imageWalls)
         {
            if (m_d.m_imagealignment == ImageModeWorld)
            {
               rgv3D[0].tu = rgv3D[0].x * inv_tablewidth;
               rgv3D[0].tv = rgv3D[0].y * inv_tableheight;
            }
            else
            {
               rgv3D[0].tu = 0;
               rgv3D[0].tv = rgratio[i];
            }

            rgv3D[1].tu = rgv3D[0].tu;
            rgv3D[1].tv = rgv3D[0].tv;
         }
         else
         {
            rgv3D[0].tu = 0.0f;
            rgv3D[0].tv = 0.0f;
            rgv3D[1].tu = 0.0f;
            rgv3D[1].tv = 0.0f;
         }
      }
      ComputeNormals(m_vertBuffer, m_numVertices, m_meshIndices.data(), (m_rampVertex - 1) * 6);
      memcpy(&buf[offset], m_vertBuffer, sizeof(Vertex3D_NoTex2)*m_numVertices);
   }

   delete[] m_vertBuffer;
   m_vertBuffer = nullptr;
   delete[] rgvLocal;
   delete[] rgheight;
   delete[] rgratio;
}
