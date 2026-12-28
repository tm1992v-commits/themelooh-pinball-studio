// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   core/ieditable.h 189-204
#pragma once
#include "core/stdafx.h"

class BaseProperty
{
public:
   string m_szImage;
   string m_szMaterial;
   string m_szPhysicsMaterial;
   float m_elasticity;
   float m_friction;
   float m_scatter;
   float m_threshold;
   bool m_collidable;
   bool m_hitEvent = false;
   bool m_overwritePhysics = true;
   bool m_reflectionEnabled = true;
   bool m_visible = true;
};
