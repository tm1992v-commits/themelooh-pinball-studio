// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/trigger.h 23-38 TriggerData
#pragma once
#include "core/base_property.h"

class TriggerData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_radius;
   string m_szSurface;
   TriggerShape m_shape;
   float m_rotation;
   float m_scaleX;
   float m_scaleY;
   float m_hit_height; // trigger hit object height ... default 50
   float m_animSpeed;
   float m_wireThickness;
   bool m_enabled;
   string m_stateSrcLink; // Optional controller state link (resuri, see ResURIResolver) set on hit/unhit events
};
