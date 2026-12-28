// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/kicker.h 17-30 KickerData
#pragma once
#include "core/base_property.h"

class KickerData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_radius;
   string m_szSurface;
   KickerType m_kickertype;
   float m_hitAccuracy; // kicker hit grabbing object height ... default ballsize*0.7
   float m_orientation;
   float m_hit_height;
   bool m_enabled;
   bool m_fallThrough;
   bool m_legacyMode;
};
