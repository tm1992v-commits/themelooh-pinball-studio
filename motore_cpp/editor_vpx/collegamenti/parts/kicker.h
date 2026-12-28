// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX kicker part (parts/kicker.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL kicker mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"

// Kicker kinds of the VPX table format (numbers of the format, as in nomi_script.gd "kicker_type")
enum KickerType
{
   KickerInvisible = 0,
   KickerHole = 1,
   KickerCup = 2,
   KickerHoleSimple = 3,
   KickerWilliams = 4,
   KickerGottlieb = 5,
   KickerCup2 = 6
};

#include "parts/kicker_dati.h"
#include "utils/objloader.h"

class Kicker : public IEditable
{
public:
   std::string m_name;
   KickerData m_d{};
   float m_baseHeight = 0.f;

   ItemTypeEnum GetItemType() const override { return eItemKicker; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/kicker_mesh.cpp)
   void ExportMesh(ObjLoader &loader);
   void GenerateMesh(Vertex3D_NoTex2 *buf) const;
};
