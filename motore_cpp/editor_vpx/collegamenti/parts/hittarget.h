// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX hit target part (parts/hittarget.h), written by us (28/12/2026) for the PRO
// editor library: only the fields and the mesh functions of the GPL hittarget mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"

// Hit target kinds of the VPX table format (numbers of the format, as in nomi_script.gd "target_type")
enum TargetType
{
   DropTargetBeveled = 1,
   DropTargetSimple = 2,
   HitTargetRound = 3,
   HitTargetRectangle = 4,
   HitFatTargetRectangle = 5,
   HitFatTargetSquare = 6,
   DropTargetFlatSimple = 7,
   HitFatTargetSlim = 8,
   HitTargetSlim = 9
};

#include "parts/hittarget_dati.h"
#include "utils/objloader.h"

class HitTarget : public IEditable
{
public:
   std::string m_name;
   HitTargetData m_d{};
   const Vertex3D_NoTex2 *m_vertices = nullptr;
   const WORD *m_indices = nullptr;
   unsigned int m_numVertices = 0;
   unsigned int m_numIndices = 0;
   std::vector<Vertex3Ds> m_hitUIVertices;
   std::vector<Vertex3D_NoTex2> m_transformedVertices;

   ItemTypeEnum GetItemType() const override { return eItemHitTarget; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/hittarget_mesh.cpp)
   void SetMeshType(const TargetType type);
   void GenerateMesh(vector<Vertex3D_NoTex2> &buf);
   void TransformVertices();
   void GetEditorWireframe(vector<Vertex2D> &edges) const;
   void ExportMesh(ObjLoader &loader);
};
