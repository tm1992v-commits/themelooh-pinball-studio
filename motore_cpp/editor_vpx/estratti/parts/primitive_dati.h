// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/primitive.h 30-73 PrimitiveData
#pragma once
#include "core/base_property.h"

class PrimitiveData final : public BaseProperty
{
public:
   int m_Sides = 4;
   Vertex3Ds m_vPosition { 0.f, 0.f, 0.f };
   Vertex3Ds m_vSize { 1.f, 1.f, 1.f };
   float m_aRotAndTra[9] { };
   string m_szNormalMap;
   string m_meshFileName;

   COLORREF m_SideColor = RGB(150, 150, 150);

   float m_elasticityFalloff = 0.43f;
   float m_depthBias = 0.0f; // for determining depth sorting

   float m_edgeFactorUI = 0.25f; // for drawing the mesh in the editorUI
   float m_collision_reductionFactor = 0.f; // 0=none..1=pow(num_vertices,0.75)

   float m_disableLightingTop = 0.f;   // was bool, now 0..1
   float m_disableLightingBelow = 1.f; // 0..1

   bool m_use3DMesh = false;
   bool m_drawTexturesInside = false;
   bool m_staticRendering = false;

   bool m_useDepthMask = true;
   bool m_addBlend = false;
   COLORREF m_color = RGB(255, 255, 255);
   float m_alpha = 1.0f;

   string m_szLightmap;
   string m_stateSrcLink; // Optional controller state source (resuri, see ResURIResolver) modulating opacity, overriding the lightmap

   string m_szReflectionProbe;
   float m_reflectionStrength = 1.0f;

   string m_szRefractionProbe;
   float m_refractionThickness = 10.0f;

   bool m_toy = false;
   bool m_backfacesEnabled = false;
   bool m_displayTexture = false;     // in editor
   bool m_objectSpaceNormalMap = false; // matches the +X,+Y,+Z object space export/baking of Blender
};
