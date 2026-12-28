// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/spinner.h 17-29 SpinnerData
#pragma once
#include "core/base_property.h"

class SpinnerData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_length;
   float m_rotation;
   float m_height;
   float m_damping;
   float m_angleMax;
   float m_angleMin;
   string m_szSurface;
   bool m_showBracket;
};
