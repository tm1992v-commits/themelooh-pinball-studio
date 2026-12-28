// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX spinner part (parts/spinner.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL spinner mesh extract, no physics.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/spinner_dati.h"
#include "utils/objloader.h"

// fake physics structures named by the GPL extract (UpdatePlate): only the fields it reads, pointers left null
class HitObject; // PhysicsSetup is commented out in the extract; only the type is named
struct SpinnerMoverFinta
{
   float m_angle = 0.f;
};
struct HitSpinnerFinta
{
   SpinnerMoverFinta m_spinnerMover;
};
struct SpinnerVertexBufferFinta
{
   void Unlock() {}
};
struct SpinnerMeshBufferFinta
{
   SpinnerVertexBufferFinta *m_vb = nullptr;
};

class Spinner : public IEditable
{
public:
   std::string m_name;
   SpinnerData m_d{};
   float m_posZ = 0.f;
   Matrix3D m_fullMatrix;
   HitSpinnerFinta *m_phitspinner = nullptr;
   SpinnerMeshBufferFinta *m_plateMeshBuffer = nullptr;

   ItemTypeEnum GetItemType() const override { return eItemSpinner; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/spinner_mesh.cpp)
   void ExportMesh(ObjLoader &loader);
   void UpdatePlate(Vertex3D_NoTex2 *const vertBuffer);
};
