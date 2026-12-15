// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX flipper part: only the fields that the GPL file
// physics/hitflipper.cpp reads (written from how hitflipper.cpp uses them, 2026-11-29). GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
#include "physics/PhysicsEngine.h"
class HitFlipper;
class Flipper : public IEditable, public IFireEvents
{
public:
   struct Dati {
      float m_mass = 1.f, m_strength = 2200.f, m_return = 0.058f, m_rampUp = 3.f;
      float m_torqueDamping = 0.75f, m_torqueDampingAngle = 6.f; // degrees
      float m_elasticity = 0.8f, m_elasticityFalloff = 0.43f, m_friction = 0.6f, m_scatter = 0.f; // scatter in degrees
      // per-part override (PE2D: the bake already writes the values in use, so it stays off)
      bool m_OverridePhysics = false;
      float m_OverrideMass = 1.f, m_OverrideStrength = 2200.f, m_OverrideReturnStrength = 0.058f, m_OverrideCoilRampUp = 3.f;
      float m_OverrideTorqueDamping = 0.75f, m_OverrideTorqueDampingAngle = 6.f;
      float m_OverrideElasticity = 0.8f, m_OverrideElasticityFalloff = 0.43f, m_OverrideFriction = 0.6f, m_OverrideScatterAngle = 0.f;
   } m_d;
   PinTable *m_ptable = nullptr;
   HitFlipper *m_phitflipper = nullptr;
};
