// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/gate.cpp 34-74 Gate::SetGateType
//   parts/gate.cpp 407-440 Gate::ExportMesh
//   parts/gate.cpp 442-448 Gate::GenerateBracketMesh
//   parts/gate.cpp 450-454 Gate::GenerateWireMesh
#include "core/stdafx.h"
#include "parts/gate.h"
#include "meshes/gateBracketMesh.h"
#include "meshes/gateLongPlateMesh.h"
#include "meshes/gatePlateMesh.h"
#include "meshes/gateWireMesh.h"
#include "meshes/gateWireRectangleMesh.h"

void Gate::SetGateType(GateType type)
{
    switch (type)
    {
    case GateWireW:
    {
        m_vertices = gateWire;
        m_indices = gateWireIndices;
        m_numIndices = gateWireNumIndices;
        m_numVertices = gateWireNumVertices;
        break;
    }
    case GateWireRectangle:
    {
        m_vertices = gateWireRectangleMesh;
        m_indices = gateWireRectangleIndices;
        m_numIndices = gateWireRectangleNumIndices;
        m_numVertices = gateWireRectangleNumVertices;
        break;
    }
    case GateLongPlate:
    {
        m_vertices = gateLongPlateMesh;
        m_indices = gateLongPlateIndices;
        m_numIndices = gateLongPlateNumIndices;
        m_numVertices = gateLongPlateVertices;
        break;
    }
    case GatePlate:
    {
        m_vertices = gatePlateMesh;
        m_indices = gatePlateIndices;
        m_numIndices = gatePlateNumIndices;
        m_numVertices = gatePlateNumVertices;
        break;
    }
    default:
        ShowError("Unknown Gate type");
        break;
    }
}

void Gate::ExportMesh(ObjLoader &loader)
{
   const string &name = m_name;
   m_baseHeight = m_ptable->GetSurfaceHeight(m_d.m_szSurface, m_d.m_vCenter.x, m_d.m_vCenter.y);

   if (m_d.m_showBracket)
   {
      const string subName = name + "Bracket";
      loader.WriteObjectName(subName);
      Vertex3D_NoTex2* const buf = new Vertex3D_NoTex2[gateBracketNumVertices];
      GenerateBracketMesh(buf);
      loader.WriteVertexInfo(buf, gateBracketNumVertices);
      const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
      loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
      loader.UseTexture(m_d.m_szMaterial);
      loader.WriteFaceInfoList(gateBracketIndices, gateBracketNumIndices);
      loader.UpdateFaceOffset(gateBracketNumVertices);
      delete[] buf;
   }

   SetGateType(m_d.m_type);

   const string subName = name + "Wire";
   loader.WriteObjectName(subName);
   Vertex3D_NoTex2* const buf = new Vertex3D_NoTex2[m_numVertices];
   GenerateWireMesh(buf);
   loader.WriteVertexInfo(buf, m_numVertices);
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
   loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
   loader.UseTexture(m_d.m_szMaterial);
   loader.WriteFaceInfoList(m_indices, m_numIndices);
   loader.UpdateFaceOffset(m_numVertices);
   delete[] buf;
}

void Gate::GenerateBracketMesh(Vertex3D_NoTex2 *buf) const
{
   const Matrix3D rotMatrix = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));
   const Matrix3D vertMatrix = rotMatrix * Matrix3D::MatrixScale(m_d.m_length) * Matrix3D::MatrixTranslate(m_d.m_vCenter.x, m_d.m_vCenter.y, m_d.m_height + m_baseHeight);
   vertMatrix.TransformPositions(gateBracket, buf, gateBracketNumVertices);
   rotMatrix.TransformNormals(gateBracket, buf, gateBracketNumVertices);
}

void Gate::GenerateWireMesh(Vertex3D_NoTex2 *buf) const
{
   const Matrix3D world = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation)) * Matrix3D::MatrixTranslate(m_d.m_vCenter.x, m_d.m_vCenter.y, m_d.m_height + m_baseHeight);
   world.TransformVertices(m_vertices, buf, m_numVertices);
}
