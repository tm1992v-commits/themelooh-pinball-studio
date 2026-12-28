// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/trigger.cpp 36-50 Trigger::SetupMeshData
//   parts/trigger.cpp 52-71 Trigger::GetWireOutline
//   parts/trigger.cpp 399-418 Trigger::ExportMesh
//   parts/trigger.cpp 422-488 Trigger::GenerateMesh
#include "core/stdafx.h"
#include "parts/trigger.h"
#include "meshes/triggerButtonMesh.h"
#include "meshes/triggerInderMesh.h"
#include "meshes/triggerSimpleMesh.h"
#include "meshes/triggerStarMesh.h"
#include "meshes/triggerWireDMesh.h"

Trigger::StaticMeshData Trigger::SetupMeshData(const TriggerShape shape)
{
   switch (shape)
   {
   case TriggerNone: return {};
   case TriggerWireA:
   case TriggerWireB:
   case TriggerWireC: return { triggerSimple, triggerSimpleIndices };
   case TriggerWireD: return { triggerDWireMesh, triggerDWireIndices };
   case TriggerInder: return { triggerInderMesh, triggerInderIndices };
   case TriggerButton: return { triggerButtonMesh, triggerButtonIndices };
   case TriggerStar: return { triggerStar, triggerStarIndices };
   default: return {};
   }
}

void Trigger::GetWireOutline(vector<Vertex2D> &outline) const
{
   const StaticMeshData meshData = SetupMeshData(m_d.m_shape);
   if (meshData.indices.empty())
      return;

   const float scaleX = (m_d.m_shape == TriggerStar || m_d.m_shape == TriggerButton) ? m_d.m_radius : m_d.m_scaleX;
   const float scaleY = (m_d.m_shape == TriggerStar || m_d.m_shape == TriggerButton) ? m_d.m_radius : m_d.m_scaleY;
   const Matrix3D fullMatrix
      = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation)) * Matrix3D::MatrixScale(scaleX, scaleY, 1.0f) * Matrix3D::MatrixTranslate(m_d.m_vCenter.x, m_d.m_vCenter.y, 0.0f);

   outline.reserve(meshData.indices.size() / 3 + 1);
   const Vertex3Ds A = fullMatrix * meshData.vertices[meshData.indices[0]];
   outline.emplace_back(A.x, A.y);
   for (size_t i = 0; i < meshData.indices.size(); i += 3)
   {
      const Vertex3Ds B = fullMatrix * meshData.vertices[meshData.indices[i + 1]];
      outline.emplace_back(B.x, B.y);
   }
}

void Trigger::ExportMesh(ObjLoader &loader)
{
   if (!m_d.m_visible || m_d.m_shape == TriggerNone)
      return;

   const string& name = m_name;
   Vertex3Ds boundingSphereCenter;
   const auto triggerVertices = GenerateMesh(boundingSphereCenter);
   if (!triggerVertices)
      return;
   const StaticMeshData meshData = SetupMeshData(m_d.m_shape);
   loader.WriteObjectName(name);
   loader.WriteVertexInfo(triggerVertices->data(), (unsigned int)meshData.vertices.size());
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
   loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
   loader.UseTexture(m_d.m_szMaterial);

   loader.WriteFaceInfoList(meshData.indices.data(), (unsigned int)meshData.indices.size());
   loader.UpdateFaceOffset((unsigned int)meshData.vertices.size());
}

std::unique_ptr<std::vector<Vertex3D_NoTex2>> Trigger::GenerateMesh(Vertex3Ds &boundingSphereCenter) const
{
   const float baseHeight = m_ptable->GetSurfaceHeight(m_d.m_szSurface, m_d.m_vCenter.x, m_d.m_vCenter.y);
   float zoffset = (m_d.m_shape == TriggerButton) ? 5.0f : 0.0f;
   if (m_d.m_shape == TriggerWireC) zoffset = -19.0f;

   boundingSphereCenter.Set(m_d.m_vCenter.x, m_d.m_vCenter.y, baseHeight);

   const StaticMeshData meshData = SetupMeshData(m_d.m_shape);
   const std::span<const Vertex3D_NoTex2> &verts = meshData.vertices;
   if (verts.empty())
   {
      ShowError("Unknown Trigger type");
      return nullptr;
   }

   auto triggerVertices = std::make_unique<std::vector<Vertex3D_NoTex2>>(verts.size());
   Vertex3D_NoTex2 *const outVerts = triggerVertices->data();

   Matrix3D fullMatrix;
   if (m_d.m_shape == TriggerWireB)
   {
      fullMatrix = Matrix3D::MatrixRotateX(ANGTORAD(-23.f))
                 * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));
   }
   else if (m_d.m_shape == TriggerWireC)
   {
      fullMatrix = Matrix3D::MatrixRotateX(ANGTORAD(140.f))
                 * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));
   }
   else
      fullMatrix = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));

   for (size_t i = 0; i < verts.size(); i++)
   {
      Vertex3Ds vert = fullMatrix * Vertex3Ds{verts[i].x, verts[i].y, verts[i].z};

      if (m_d.m_shape == TriggerButton || m_d.m_shape == TriggerStar)
      {
         outVerts[i].x = vert.x * m_d.m_radius + m_d.m_vCenter.x;
         outVerts[i].y = vert.y * m_d.m_radius + m_d.m_vCenter.y;
         outVerts[i].z = vert.z * m_d.m_radius + baseHeight + zoffset;
      }
      else
      {
         outVerts[i].x = vert.x * m_d.m_scaleX + m_d.m_vCenter.x;
         outVerts[i].y = vert.y * m_d.m_scaleY + m_d.m_vCenter.y;
         outVerts[i].z = vert.z * 1.0f + baseHeight + zoffset;
      }

      vert = Vertex3Ds(verts[i].nx, verts[i].ny, verts[i].nz);
      vert = fullMatrix.MultiplyVectorNoTranslate(vert);
      outVerts[i].nx = vert.x;
      outVerts[i].ny = vert.y;
      outVerts[i].nz = vert.z;
      outVerts[i].tu = verts[i].tu;
      outVerts[i].tv = verts[i].tv;

      if (m_d.m_shape == TriggerWireA || m_d.m_shape == TriggerWireB || m_d.m_shape == TriggerWireC || m_d.m_shape == TriggerWireD || m_d.m_shape == TriggerInder)
      {
         outVerts[i].x += outVerts[i].nx * m_d.m_wireThickness;
         outVerts[i].y += outVerts[i].ny * m_d.m_wireThickness;
         outVerts[i].z += outVerts[i].nz * m_d.m_wireThickness;
      }
   }
   return triggerVertices;
}
