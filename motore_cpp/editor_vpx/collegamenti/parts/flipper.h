// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX flipper part (parts/flipper.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL flipper mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "math/MeshUtils.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/flipper_dati.h"
#include "utils/objloader.h"

class Flipper : public IEditable
{
public:
   std::string m_name;
   FlipperData m_d{};
   Vertex3Ds m_boundingSphereCenter = Vertex3Ds(0.f, 0.f, 0.f);

   ItemTypeEnum GetItemType() const override { return eItemFlipper; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/flipper_mesh.cpp)
   void GetVertices(const float basex, const float basey, const float angle, const float baseradius, const float endradius, Vertex2D &vEndCenter, Vertex2D (&rgvTangents)[4]) const;
   void ExportMesh(ObjLoader &loader);
   void GenerateBaseMesh(Vertex3D_NoTex2 *buf);
};
