// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/ball.h 122-137 BallData
#pragma once
#include "core/base_property.h"

class BallData final : public BaseProperty
{
public:
   // Vertex3Ds m_pos; implemented in HitBall to avoid duplication
   // float m_radius; implemented in HitBall to avoid duplication
   // float m_mass; implemented in HitBall to avoid duplication
   bool m_forceReflection = false;

   bool m_useTableRenderSettings = true;
   bool m_decalMode = false;
   string m_imageDecal;
   float m_bulb_intensity_scale = 1.f; // to dampen/increase contribution of the bulb lights (locally/by script)
   float m_playfieldReflectionStrength = 1.f;
   COLORREF m_color = RGB(255, 255, 255);
   bool m_pinballEnvSphericalMapping;
};
