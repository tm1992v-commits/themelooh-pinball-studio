// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX table material (parts/Material.h): only the fields the
// GPL physics reads through Surface::SetupHitObject (elasticity, falloff, friction, scatter angle) plus the name.
// The dummy material of VPX (empty or unknown material name) is a default-constructed Material: all zero, as in VPX.
// GPL-3.0-or-later.
#pragma once
#include <string>

class Material
{
public:
   std::string m_name = "dummyMaterial"; // VPX: default name of the dummy material
   float m_fElasticity = 0.f;
   float m_fElasticityFalloff = 0.f;
   float m_fFriction = 0.f;
   float m_fScatterAngle = 0.f; // degrees, as VPX stores it
   // PE2D (F2b, ramp): the material opacity flag, read by Ramp::GetCentralCurve (parts/ramp.h) when no explicit
   // accuracy is given; the ramp physics always passes one, so this is only there for that code to compile.
   bool m_bOpacityActive = false;
};
