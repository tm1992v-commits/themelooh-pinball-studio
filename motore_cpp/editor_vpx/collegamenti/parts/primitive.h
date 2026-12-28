// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX primitive part (parts/primitive.h), written by us (28/12/2026) for the PRO
// editor library: only the fields and the mesh functions of the GPL primitive mesh extract, no physics.
#pragma once
#include <cmath>
#include <filesystem>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "core/SceneLayout.h"
#include "math/matrix.h"
#include "math/Mesh.h"
#include "parts/Material.h"
#include "parts/PartGroup.h"
#include "parts/pintable.h"
#include "parts/primitive_dati.h"
#include "utils/objloader.h"

class Primitive : public IEditable
{
public:
   std::string m_name;
   PrimitiveData m_d{};
   Mesh m_mesh;
   std::vector<Vertex3Ds> m_vertices;
   std::vector<float> m_normals;
   Matrix3D m_fullMatrix;

   ItemTypeEnum GetItemType() const override { return eItemPrimitive; }

   // our tables live in the playfield space (VPX: GetReferenceSpace of the part; identity transform)
   VPX::SpaceReference GetReferenceSpace() const { return VPX::SpaceReference::Playfield; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/primitive_mesh.cpp)
   const Matrix3D &RecalculateMatrices();
   void TransformVertices();
   void GetEditorTriangles(vector<Vertex2D> &triangles) const;
   void GetEditorWireframe(vector<Vertex2D> &edges, vector<Vertex2D> &polyline) const;
   void CalculateBuiltinOriginal();
   void ExportMesh(ObjLoader &loader);
};
