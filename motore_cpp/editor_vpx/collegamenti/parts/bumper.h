// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX bumper part (parts/bumper.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL bumper mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/bumper_dati.h"
#include "utils/objloader.h"

class Bumper : public IEditable
{
public:
   std::string m_name;
   BumperData m_d{};
   float m_baseHeight = 0.f;
   Matrix3D m_fullMatrix;

   ItemTypeEnum GetItemType() const override { return eItemBumper; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/bumper_mesh.cpp)
   void ExportMesh(ObjLoader &loader);
   void GenerateBaseMesh(Vertex3D_NoTex2 *buf) const;
   void GenerateSocketMesh(Vertex3D_NoTex2 *buf) const;
   void GenerateRingMesh(Vertex3D_NoTex2 *buf) const;
   void GenerateCapMesh(Vertex3D_NoTex2 *buf) const;
};
