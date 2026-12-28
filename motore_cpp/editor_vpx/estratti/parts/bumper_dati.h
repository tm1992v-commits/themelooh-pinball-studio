// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/bumper.h 18-37 BumperData
#pragma once
#include "core/base_property.h"

class BumperData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_radius;
   float m_force; // force the bumper kicks back with
   float m_heightScale;
   float m_orientation;
   float m_ringSpeed;
   float m_ringDropOffset;
   string m_szCapMaterial;
   string m_szBaseMaterial;
   string m_szSkirtMaterial;
   string m_szRingMaterial;
   string m_szSurface;
   bool m_capVisible;
   bool m_baseVisible;
   bool m_ringVisible;
   bool m_skirtVisible;
};
