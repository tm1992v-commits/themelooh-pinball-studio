// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX trigger part (parts/trigger.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL trigger mesh extract, no physics.
#pragma once
#include <cmath>
#include <span>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"

// Trigger shapes of the VPX table format (numbers of the format, as in nomi_script.gd "trigger_shape")
enum TriggerShape
{
   TriggerNone = 0,
   TriggerWireA = 1,
   TriggerStar = 2,
   TriggerWireB = 3,
   TriggerButton = 4,
   TriggerWireC = 5,
   TriggerWireD = 6,
   TriggerInder = 7
};

#include "parts/trigger_dati.h"
#include "utils/objloader.h"

class Trigger : public IEditable
{
public:
   struct StaticMeshData
   {
      std::span<const Vertex3D_NoTex2> vertices;
      std::span<const WORD> indices;
   };

   std::string m_name;
   TriggerData m_d{};
   DragPointCurve m_curve;

   Trigger()
      : m_curve(this, 3)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemTrigger; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/trigger_mesh.cpp)
   static StaticMeshData SetupMeshData(const TriggerShape shape);
   void GetWireOutline(vector<Vertex2D> &outline) const;
   void ExportMesh(ObjLoader &loader);
   std::unique_ptr<std::vector<Vertex3D_NoTex2>> GenerateMesh(Vertex3Ds &boundingSphereCenter) const;
};
