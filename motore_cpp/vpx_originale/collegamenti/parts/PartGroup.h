// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX parts/PartGroup.h: only the reference space type that
// the GPL file parts/surface.cpp names (PartGroupData::SpaceReference). The groups themselves (visibility, layers)
// do not take part in the physics. GPL-3.0-or-later.
#pragma once
#include "core/SceneLayout.h"

struct PartGroupData
{
   using SpaceReference = VPX::SpaceReference;
   SpaceReference m_spaceReference = SpaceReference::Inherit;
};
