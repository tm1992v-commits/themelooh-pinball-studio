// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX gate part (parts/gate.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL gate mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/gate_dati.h"
#include "utils/objloader.h"

class Gate : public IEditable
{
public:
   std::string m_name;
   GateData m_d{};
   float m_baseHeight = 0.f;
   const Vertex3D_NoTex2 *m_vertices = nullptr;
   const WORD *m_indices = nullptr;
   unsigned int m_numVertices = 0;
   unsigned int m_numIndices = 0;

   ItemTypeEnum GetItemType() const override { return eItemGate; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/gate_mesh.cpp)
   void SetGateType(GateType type);
   void ExportMesh(ObjLoader &loader);
   void GenerateBracketMesh(Vertex3D_NoTex2 *buf) const;
   void GenerateWireMesh(Vertex3D_NoTex2 *buf) const;
};
