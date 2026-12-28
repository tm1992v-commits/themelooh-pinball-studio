// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX wall part (parts/surface.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL surface mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "math/MeshUtils.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/surface_dati.h"
#include "utils/objloader.h"

class Surface : public IEditable
{
public:
   std::string m_name;
   SurfaceData m_d{};
   DragPointCurve m_curve;

   unsigned int m_numVertices = 0;
   unsigned int m_numPolys = 0;

   Surface()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemSurface; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/surface_mesh.cpp)
   void GenerateMesh(vector<Vertex3D_NoTex2> &topBuf, vector<Vertex3D_NoTex2> &sideBuf, vector<WORD> &topBottomIndices, vector<WORD> &sideIndices);
   void ExportMesh(ObjLoader &loader);
};
