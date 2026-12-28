// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/hittarget.h 17-35 HitTargetData
#pragma once
#include "core/base_property.h"

class HitTargetData final : public BaseProperty
{
public:
   Vertex3Ds m_vPosition;
   Vertex3Ds m_vSize;
   float m_rotZ;
   TargetType m_targetType;

   float m_elasticityFalloff;
   float m_dropSpeed;
   int   m_raiseDelay;

   float m_depthBias;            // for determining depth sorting
   float m_disableLightingTop;   // was bool, now 0..1
   float m_disableLightingBelow; // 0..1

   bool m_legacy;
   bool m_isDropped;
};
