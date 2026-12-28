// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/gate.h 16-31 GateData
#pragma once
#include "core/base_property.h"

class GateData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_length;
   float m_height;
   float m_rotation;
   float m_damping;
   float m_gravityfactor;
   string m_szSurface;
   float m_angleMin;
   float m_angleMax;
   GateType m_type = GateWireW;
   bool m_showBracket;
   bool m_twoWay;
};
