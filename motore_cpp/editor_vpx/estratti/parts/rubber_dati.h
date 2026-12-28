// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/rubber.h 19-31 RubberData
#pragma once
#include "core/base_property.h"

class RubberData final : public BaseProperty
{
public:
   float m_height;
   float m_hitHeight;
   int m_thickness;
   float m_elasticityFalloff;
   float m_rotX;
   float m_rotY;
   float m_rotZ;
   bool m_staticRendering;
   bool m_showInEditor;
};
