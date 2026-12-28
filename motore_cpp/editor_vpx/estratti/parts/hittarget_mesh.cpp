// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/hittarget.cpp 40-115 HitTarget::SetMeshType
//   parts/hittarget.cpp 397-423 HitTarget::GenerateMesh
//   parts/hittarget.cpp 425-445 HitTarget::TransformVertices
//   parts/hittarget.cpp 447-462 HitTarget::GetEditorWireframe
//   parts/hittarget.cpp 464-482 HitTarget::ExportMesh
#include "core/stdafx.h"
#include "parts/hittarget.h"
#include "meshes/dropTargetT2Mesh.h"
#include "meshes/dropTargetT3Mesh.h"
#include "meshes/dropTargetT4Mesh.h"
#include "meshes/hitTargetFatRectangleMesh.h"
#include "meshes/hitTargetFatSquareMesh.h"
#include "meshes/hitTargetRectangleMesh.h"
#include "meshes/hitTargetRoundMesh.h"
#include "meshes/hitTargetT1SlimMesh.h"
#include "meshes/hitTargetT2SlimMesh.h"

void HitTarget::SetMeshType(const TargetType type)
{
    if (type == DropTargetBeveled)
    {
        m_vertices = hitTargetT2Mesh;
        m_indices = hitTargetT2Indices;
        m_numIndices = hitTargetT2NumIndices;
        m_numVertices = hitTargetT2Vertices;
    }
    else if (type == DropTargetSimple)
    {
        m_vertices = hitTargetT3Mesh;
        m_indices = hitTargetT3Indices;
        m_numIndices = hitTargetT3NumIndices;
        m_numVertices = hitTargetT3Vertices;
    }
    else if (type == DropTargetFlatSimple)
    {
        m_vertices = hitTargetT4Mesh;
        m_indices = hitTargetT4Indices;
        m_numIndices = hitTargetT4NumIndices;
        m_numVertices = hitTargetT4Vertices;
    }
    else if (type == HitTargetRound)
    {
        m_vertices = hitTargetRoundMesh;
        m_indices = hitTargetRoundIndices;
        m_numIndices = hitTargetRoundNumIndices;
        m_numVertices = hitTargetRoundVertices;
    }
    else if (type == HitTargetRectangle)
    {
        m_vertices = hitTargetRectangleMesh;
        m_indices = hitTargetRectangleIndices;
        m_numIndices = hitTargetRectangleNumIndices;
        m_numVertices = hitTargetRectangleVertices;
    }
    else if (type == HitFatTargetRectangle)
    {
        m_vertices = hitFatTargetRectangleMesh;
        m_indices = hitFatTargetRectangleIndices;
        m_numIndices = hitFatTargetRectangleNumIndices;
        m_numVertices = hitFatTargetRectangleVertices;
    }
    else if (type == HitFatTargetSquare)
    {
        m_vertices = hitFatTargetSquareMesh;
        m_indices = hitFatTargetSquareIndices;
        m_numIndices = hitFatTargetSquareNumIndices;
        m_numVertices = hitFatTargetSquareVertices;
    }
    else if (type == HitTargetSlim)
    {
        m_vertices = hitTargetT1SlimMesh;
        m_indices = hitTargetT1SlimIndices;
        m_numIndices = hitTargetT1SlimNumIndices;
        m_numVertices = hitTargetT1SlimVertices;
    }
    else if (type == HitFatTargetSlim)
    {
        m_vertices = hitTargetT2SlimMesh;
        m_indices = hitTargetT2SlimIndices;
        m_numIndices = hitTargetT2SlimNumIndices;
        m_numVertices = hitTargetT2SlimVertices;
    }
    else
    {
        // just in case if something went wrong with the target type
        // set it to the standard simple drop target to prevent crashing
        m_vertices = hitTargetT3Mesh;
        m_indices = hitTargetT3Indices;
        m_numIndices = hitTargetT3NumIndices;
        m_numVertices = hitTargetT3Vertices;
        m_d.m_targetType = DropTargetSimple;
    }
}

void HitTarget::GenerateMesh(vector<Vertex3D_NoTex2> &buf)
{
   SetMeshType(m_d.m_targetType);

   const Matrix3D fullMatrix = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotZ));

   for (unsigned int i = 0; i < m_numVertices; i++)
   {
      Vertex3Ds vert(m_vertices[i].x, m_vertices[i].y, m_vertices[i].z);
      vert.x *= m_d.m_vSize.x;
      vert.y *= m_d.m_vSize.y;
      vert.z *= m_d.m_vSize.z;
      vert = fullMatrix * vert;

      buf[i].x = vert.x + m_d.m_vPosition.x;
      buf[i].y = vert.y + m_d.m_vPosition.y;
      buf[i].z = vert.z + m_d.m_vPosition.z;

      vert = Vertex3Ds(m_vertices[i].nx, m_vertices[i].ny, m_vertices[i].nz);
      vert = fullMatrix.MultiplyVectorNoTranslate(vert);
      buf[i].nx = vert.x;
      buf[i].ny = vert.y;
      buf[i].nz = vert.z;
      buf[i].tu = m_vertices[i].tu;
      buf[i].tv = m_vertices[i].tv;
   }
}

// recalculate vertices for editor display or hit shapes
void HitTarget::TransformVertices()
{
   SetMeshType(m_d.m_targetType);

   m_hitUIVertices.resize(m_numVertices);
   const Matrix3D fullMatrix = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotZ));

   for (unsigned i = 0; i < m_numVertices; i++)
   {
      Vertex3Ds vert(m_vertices[i].x, m_vertices[i].y, m_vertices[i].z);
      vert.x *= m_d.m_vSize.x;
      vert.y *= m_d.m_vSize.y;
      vert.z *= m_d.m_vSize.z;
      vert = fullMatrix * vert;

      m_hitUIVertices[i].x = vert.x + m_d.m_vPosition.x;
      m_hitUIVertices[i].y = vert.y + m_d.m_vPosition.y;
      m_hitUIVertices[i].z = vert.z + m_d.m_vPosition.z;
   }
}

void HitTarget::GetEditorWireframe(vector<Vertex2D> &edges) const
{
   edges.reserve(m_numIndices * 2);
   for (unsigned i = 0; i < m_numIndices; i += 3)
   {
      const Vertex3Ds &A = m_hitUIVertices[m_indices[i]];
      const Vertex3Ds &B = m_hitUIVertices[m_indices[i + 1]];
      const Vertex3Ds &C = m_hitUIVertices[m_indices[i + 2]];
      edges.emplace_back(A.x, A.y);
      edges.emplace_back(B.x, B.y);
      edges.emplace_back(B.x, B.y);
      edges.emplace_back(C.x, C.y);
      edges.emplace_back(C.x, C.y);
      edges.emplace_back(A.x, A.y);
   }
}

void HitTarget::ExportMesh(ObjLoader& loader)
{
   const string& name = m_name;

   SetMeshType(m_d.m_targetType);

   m_transformedVertices.resize(m_numVertices);

   loader.WriteObjectName(name);

   GenerateMesh(m_transformedVertices);

   loader.WriteVertexInfo(m_transformedVertices.data(), m_numVertices);
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
   loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
   loader.UseTexture(m_d.m_szMaterial);
   loader.WriteFaceInfoList(m_indices, m_numIndices);
   loader.UpdateFaceOffset(m_numVertices);
}
