// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/primitive.cpp 374-391 Primitive::RecalculateMatrices
//   parts/primitive.cpp 400-417 Primitive::TransformVertices
//   parts/primitive.cpp 419-431 Primitive::GetEditorTriangles
//   parts/primitive.cpp 433-492 Primitive::GetEditorWireframe
//   parts/primitive.cpp 526-714 Primitive::CalculateBuiltinOriginal
//   parts/primitive.cpp 716-748 Primitive::ExportMesh
#include "core/stdafx.h"
#include "parts/primitive.h"

const Matrix3D& Primitive::RecalculateMatrices()
{
   // scale * rotation * translation

   // translation + rotation matrix
   Matrix3D RTmatrix = ((Matrix3D::MatrixTranslate(m_d.m_aRotAndTra[3], m_d.m_aRotAndTra[4], m_d.m_aRotAndTra[5])
                       * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_aRotAndTra[2])))
                       * Matrix3D::MatrixRotateY(ANGTORAD(m_d.m_aRotAndTra[1])))
                       * Matrix3D::MatrixRotateX(ANGTORAD(m_d.m_aRotAndTra[0]));
   RTmatrix = ((RTmatrix
              * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_aRotAndTra[8])))
              * Matrix3D::MatrixRotateY(ANGTORAD(m_d.m_aRotAndTra[7])))
              * Matrix3D::MatrixRotateX(ANGTORAD(m_d.m_aRotAndTra[6]));
   m_fullMatrix = (Matrix3D::MatrixScale(m_d.m_vSize.x, m_d.m_vSize.y, m_d.m_vSize.z)
                 * RTmatrix)
                 * Matrix3D::MatrixTranslate(m_d.m_vPosition.x, m_d.m_vPosition.y, m_d.m_vPosition.z);
   return m_fullMatrix;
}

// recalculate vertices for editor display & physics setup
void Primitive::TransformVertices()
{
   m_vertices.resize(m_mesh.NumVertices());
   m_normals.resize(m_mesh.NumVertices());

   Matrix3D fullMatrix = m_fullMatrix;
   if (GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      fullMatrix = fullMatrix * m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform;

   for (size_t i = 0; i < m_mesh.NumVertices(); i++)
   {
      m_vertices[i] = fullMatrix * m_mesh.m_vertices[i];
      Vertex3Ds n = fullMatrix.MultiplyVectorNoTranslateNormal(m_mesh.m_vertices[i]);
      n.Normalize();
      m_normals[i] = n.z;
   }
}

void Primitive::GetEditorTriangles(vector<Vertex2D> &triangles) const
{
   triangles.reserve(m_mesh.NumIndices());
   for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
   {
      const Vertex3Ds &A = m_vertices[m_mesh.m_indices[i]];
      const Vertex3Ds &B = m_vertices[m_mesh.m_indices[i + 1]];
      const Vertex3Ds &C = m_vertices[m_mesh.m_indices[i + 2]];
      triangles.emplace_back(C.x, C.y);
      triangles.emplace_back(B.x, B.y);
      triangles.emplace_back(A.x, A.y);
   }
}

void Primitive::GetEditorWireframe(vector<Vertex2D> &edges, vector<Vertex2D> &polyline) const
{
   if ((m_d.m_edgeFactorUI <= 0.0f) || (m_d.m_edgeFactorUI >= 1.0f) || !m_d.m_use3DMesh)
   {
      if (!m_d.m_use3DMesh || (m_d.m_edgeFactorUI >= 1.0f) || (m_mesh.NumVertices() <= 100)) // small mesh: draw all triangles
      {
         edges.reserve(m_mesh.NumIndices() * 2);
         for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
         {
            const Vertex3Ds &A = m_vertices[m_mesh.m_indices[i]];
            const Vertex3Ds &B = m_vertices[m_mesh.m_indices[i + 1]];
            const Vertex3Ds &C = m_vertices[m_mesh.m_indices[i + 2]];
            edges.emplace_back(A.x, A.y);
            edges.emplace_back(B.x, B.y);
            edges.emplace_back(B.x, B.y);
            edges.emplace_back(C.x, C.y);
            edges.emplace_back(C.x, C.y);
            edges.emplace_back(A.x, A.y);
         }
      }
      else if (m_mesh.NumIndices() > 0) // large mesh: draw a simplified mesh for performance reasons, does not approximate the shape well
      {
         polyline.reserve(m_mesh.NumIndices() / 3 + 1);
         const Vertex3Ds &A = m_vertices[m_mesh.m_indices[0]];
         polyline.emplace_back(A.x, A.y);
         for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
         {
            const Vertex3Ds &B = m_vertices[m_mesh.m_indices[i + 1]];
            polyline.emplace_back(B.x, B.y);
         }
      }
   }
   else
   {
      for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
      {
         const Vertex3Ds &A = m_vertices[m_mesh.m_indices[i]];
         const Vertex3Ds &B = m_vertices[m_mesh.m_indices[i + 1]];
         const Vertex3Ds &C = m_vertices[m_mesh.m_indices[i + 2]];
         const float An = m_normals[m_mesh.m_indices[i]];
         const float Bn = m_normals[m_mesh.m_indices[i + 1]];
         const float Cn = m_normals[m_mesh.m_indices[i + 2]];
         if (fabsf(An + Bn) < m_d.m_edgeFactorUI)
         {
            edges.emplace_back(A.x, A.y);
            edges.emplace_back(B.x, B.y);
         }
         if (fabsf(Bn + Cn) < m_d.m_edgeFactorUI)
         {
            edges.emplace_back(B.x, B.y);
            edges.emplace_back(C.x, C.y);
         }
         if (fabsf(Cn + An) < m_d.m_edgeFactorUI)
         {
            edges.emplace_back(C.x, C.y);
            edges.emplace_back(A.x, A.y);
         }
      }
   }
}

void Primitive::CalculateBuiltinOriginal()
{
    if (m_d.m_use3DMesh)
        return;

   // this recalculates the Original Vertices -> should be only called, when sides are altered.
   const float outerRadius = -0.5f / (cosf((float)M_PI / (float)m_d.m_Sides));
   const float addAngle = (float)(2.0*M_PI) / (float)m_d.m_Sides;
   const float offsAngle = (float)M_PI / (float)m_d.m_Sides;
   float minX = FLT_MAX;
   float minY = FLT_MAX;
   float maxX = -FLT_MAX;
   float maxY = -FLT_MAX;

   m_mesh.m_vertices.resize(4 * m_d.m_Sides + 2);

   Vertex3D_NoTex2 *middle = m_mesh.m_vertices.data(); // middle point top
   middle->x = 0.0f;
   middle->y = 0.0f;
   middle->z = 0.5f;
   middle->nx = 0.0f;
   middle->ny = 0.0f;
   middle->nz = 1.0f;
   middle = &m_mesh.m_vertices[m_d.m_Sides + 1]; // middle point bottom
   middle->x = 0.0f;
   middle->y = 0.0f;
   middle->z = -0.5f;
   middle->nx = 0.0f;
   middle->ny = 0.0f;
   middle->nz = -1.0f;
   for (int i = 0; i < m_d.m_Sides; ++i)
   {
      // calculate top
      Vertex3D_NoTex2 * const topVert = &m_mesh.m_vertices[i + 1]; // top point at side
      const float currentAngle = addAngle*(float)i + offsAngle;
      topVert->x = sinf(currentAngle)*outerRadius;
      topVert->y = cosf(currentAngle)*outerRadius;
      topVert->z = 0.5f;
      topVert->nx = 0.0f;
      topVert->ny = 0.0f;
      topVert->nz = 1.0f;

      // calculate bottom
      Vertex3D_NoTex2 * const bottomVert = &m_mesh.m_vertices[i + 1 + m_d.m_Sides + 1]; // bottompoint at side
      bottomVert->x = topVert->x;
      bottomVert->y = topVert->y;
      bottomVert->z = -0.5f;
      bottomVert->nx = 0.0f;
      bottomVert->ny = 0.0f;
      bottomVert->nz = -1.0f;

      // calculate sides
      Vertex3D_NoTex2 &sideTopVert = m_mesh.m_vertices[m_d.m_Sides * 2 + 2 + i];
      sideTopVert = *topVert;
      sideTopVert.nx = sinf(currentAngle);
      sideTopVert.ny = cosf(currentAngle);
      sideTopVert.nz = 0.0f;
      Vertex3D_NoTex2 &sideBottomVert = m_mesh.m_vertices[m_d.m_Sides * 3 + 2 + i];
      sideBottomVert = *bottomVert;
      sideBottomVert.nx = sideTopVert.nx;
      sideBottomVert.ny = sideTopVert.ny;
      sideBottomVert.nz = 0.0f;

      // calculate bounds for X and Y
      if (topVert->x < minX)
         minX = topVert->x;
      if (topVert->x > maxX)
         maxX = topVert->x;
      if (topVert->y < minY)
         minY = topVert->y;
      if (topVert->y > maxY)
         maxY = topVert->y;
   }

   // these have to be replaced for image mapping
   middle = m_mesh.m_vertices.data(); // middle point top
   middle->tu = 0.25f;   // /4
   middle->tv = 0.25f;   // /4
   middle = &m_mesh.m_vertices[m_d.m_Sides + 1]; // middle point bottom
   middle->tu = (float)(0.25*3.); // /4*3
   middle->tv = 0.25f;   // /4
   const float invx = 0.5f / (maxX - minX);
   const float invy = 0.5f / (maxY - minY);
   const float invs = 1.0f / (float)m_d.m_Sides;
   for (int i = 0; i < m_d.m_Sides; i++)
   {
      Vertex3D_NoTex2 * const topVert = &m_mesh.m_vertices[i + 1]; // top point at side
      topVert->tu = (topVert->x - minX)*invx;
      topVert->tv = (topVert->y - minY)*invy;

      Vertex3D_NoTex2 * const bottomVert = &m_mesh.m_vertices[i + 1 + m_d.m_Sides + 1]; // bottom point at side
      bottomVert->tu = topVert->tu + 0.5f;
      bottomVert->tv = topVert->tv;

      Vertex3D_NoTex2 * const sideTopVert = &m_mesh.m_vertices[m_d.m_Sides * 2 + 2 + i];
      Vertex3D_NoTex2 * const sideBottomVert = &m_mesh.m_vertices[m_d.m_Sides * 3 + 2 + i];

      sideTopVert->tu = (float)i*invs;
      sideTopVert->tv = 0.5f;
      sideBottomVert->tu = sideTopVert->tu;
      sideBottomVert->tv = 1.0f;
   }

   // So how many indices are needed?
   // 3 per Triangle top - we have m_sides triangles -> 0, 1, 2, 0, 2, 3, 0, 3, 4, ...
   // 3 per Triangle bottom - we have m_sides triangles
   // 6 per Side at the side (two triangles form a rectangle) - we have m_sides sides
   // == 12 * m_sides
   // * 2 for both cullings (m_DrawTexturesInside == true)
   // == 24 * m_sides
   // this will also be the initial sorting, when depths, Vertices and Indices are recreated, because calculateRealTimeOriginal is called.

   // 2 restore indices
   //   check if anti culling is enabled:
   if (m_d.m_drawTexturesInside)
   {
      m_mesh.m_indices.resize(m_d.m_Sides * 24);
      // yes: draw everything twice
      // restore indices
      for (int i = 0; i < m_d.m_Sides; i++)
      {
         const int tmp = (i == m_d.m_Sides - 1) ? 1 : (i + 2); // wrapping around
         // top
         m_mesh.m_indices[i * 6] = 0;
         m_mesh.m_indices[i * 6 + 1] = i + 1;
         m_mesh.m_indices[i * 6 + 2] = tmp;
         m_mesh.m_indices[i * 6 + 3] = 0;
         m_mesh.m_indices[i * 6 + 4] = tmp;
         m_mesh.m_indices[i * 6 + 5] = i + 1;

         const int tmp2 = tmp + 1;
         // bottom
         m_mesh.m_indices[6 * (i + m_d.m_Sides)] = m_d.m_Sides + 1;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 1] = m_d.m_Sides + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 2] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 3] = m_d.m_Sides + 1;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 4] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 5] = m_d.m_Sides + tmp2;

         // sides
         m_mesh.m_indices[12 * (i + m_d.m_Sides)] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 1] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 2] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 3] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 4] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 5] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 6] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 7] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 8] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 9] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 10] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 11] = m_d.m_Sides * 3 + 2 + i;
      }
   }
   else {
      // no: only out-facing polygons
      // restore indices
      m_mesh.m_indices.resize(m_d.m_Sides * 12);
      for (int i = 0; i < m_d.m_Sides; i++)
      {
         const int tmp = (i == m_d.m_Sides - 1) ? 1 : (i + 2); // wrapping around
         // top
         m_mesh.m_indices[i * 3] = 0;
         m_mesh.m_indices[i * 3 + 2] = i + 1;
         m_mesh.m_indices[i * 3 + 1] = tmp;

         //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[i+3], 3); // see below

         const int tmp2 = tmp + 1;
         // bottom
         m_mesh.m_indices[3 * (i + m_d.m_Sides)] = m_d.m_Sides + 1;
         m_mesh.m_indices[3 * (i + m_d.m_Sides) + 1] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[3 * (i + m_d.m_Sides) + 2] = m_d.m_Sides + tmp2;

         //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[3*(i+m_d.m_Sides)], 3); // see below

         // sides
         m_mesh.m_indices[6 * (i + m_d.m_Sides)] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 1] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 2] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 3] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 4] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 5] = m_d.m_Sides * 3 + 2 + i;
      }
   }

   //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[0], m_mesh.NumIndices()); // SetNormal only works for plane polygons
   //ComputeNormals(m_mesh.m_vertices, m_mesh.m_indices);
}

void Primitive::ExportMesh(ObjLoader& loader)
{
   if (m_d.m_visible)
   {
      const string& name = m_name;
      Vertex3D_NoTex2 *const buf = new Vertex3D_NoTex2[m_mesh.NumVertices()];
      RecalculateMatrices();
      for (size_t i = 0; i < m_mesh.NumVertices(); i++)
      {
         const Vertex3D_NoTex2 &v = m_mesh.m_vertices[i];
         Vertex3Ds vert = m_fullMatrix * Vertex3Ds{v.x, v.y, v.z};
         buf[i].x = vert.x;
         buf[i].y = vert.y;
         buf[i].z = vert.z;

         vert = Vertex3Ds(v.nx, v.ny, v.nz);
         vert = m_fullMatrix.MultiplyVectorNoTranslate(vert);
         buf[i].nx = vert.x;
         buf[i].ny = vert.y;
         buf[i].nz = vert.z;
         buf[i].tu = v.tu;
         buf[i].tv = v.tv;
      }
      loader.WriteObjectName(name);
      loader.WriteVertexInfo(buf, (unsigned int)m_mesh.NumVertices());
      const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
      loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
      loader.UseTexture(m_d.m_szMaterial);
      loader.WriteFaceInfoLong(m_mesh.m_indices);
      loader.UpdateFaceOffset((unsigned int)m_mesh.NumVertices());
      delete[] buf;
   }
}
