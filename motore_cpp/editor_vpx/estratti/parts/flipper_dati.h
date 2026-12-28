// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/flipper.h 16-61 FlipperData
#pragma once
#include "core/base_property.h"

class FlipperData final : public BaseProperty
{
public:
   float m_BaseRadius;
   float m_EndRadius;
   float m_FlipperRadiusMin; // the flipper length reduction at maximum difficulty
   float m_FlipperRadiusMax;
   float m_FlipperRadius;
   float m_StartAngle;
   float m_EndAngle;
   float m_height;
   Vertex2D m_Center;

   string m_szSurface;
   COLORREF m_color;

   COLORREF m_rubbercolor;
   string m_szRubberMaterial;
   float m_rubberthickness;
   float m_rubberheight;
   float m_rubberwidth;

   float m_mass;
   float m_strength;
   float m_elasticityFalloff;
   float m_return;
   float m_rampUp;
   float m_torqueDamping;
   float m_torqueDampingAngle;

   //float m_angleEOS; // angle at which EOS switch opens, as measured from EOS parked position //!! reenable?

   float m_OverrideMass;
   float m_OverrideStrength;
   float m_OverrideElasticity;
   float m_OverrideElasticityFalloff;
   float m_OverrideFriction;
   float m_OverrideReturnStrength;
   float m_OverrideCoilRampUp;
   float m_OverrideTorqueDamping;
   float m_OverrideTorqueDampingAngle;
   float m_OverrideScatterAngle;
   int m_OverridePhysics;

   bool  m_enabled;
};
