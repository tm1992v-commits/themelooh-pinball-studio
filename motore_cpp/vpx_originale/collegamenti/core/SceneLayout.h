// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX core/SceneLayout.h, written only from how the GPL file
// parts/surface.cpp uses it: the reference space of a part and the space-to-playfield transform of the scene.
// Our tables live in playfield space (the importer and the editor write coordinates already in playfield space and
// the playfield space transform is the identity, as in VPX: «identity for the playfield space»).
// GPL-3.0-or-later.
#pragma once
#include "math/matrix.h"

class PinTable;

namespace VPX
{
// Reference space a part's coordinates are expressed in (values as in VPX: PartGroupData::m_spaceReference)
enum class SpaceReference : int
{
   Inherit = 0,
   Playfield = 1,
   Room = 2,
};
}

// Space to playfield transform. VPX computes it from the cabinet geometry and the (optional) VR room setup; for the
// playfield reference space it is the identity matrix, which is the only space our tables use.
class SceneLayout final
{
public:
   struct SpaceTransform
   {
      Matrix3D m_transform = Matrix3D::MatrixIdentity();
      float m_scale = 1.f;
   };
   const SpaceTransform &GetSpaceToPlayfieldTransform(VPX::SpaceReference) const { return m_playfield; }

private:
   SpaceTransform m_playfield;
};
