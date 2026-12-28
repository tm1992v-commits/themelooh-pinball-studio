// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/surface.h 20-42 SurfaceData
#pragma once
#include "core/base_property.h"

class SurfaceData final : public BaseProperty
{
public:
   float m_slingshot_threshold;	// speed at which ball needs to trigger slingshot
   string m_szSideImage;
   string m_szTopMaterial;
   string m_szSideMaterial;
   string m_szSlingShotMaterial;
   float m_heightbottom;
   float m_heighttop;
   float m_slingshotforce;
   float m_disableLightingTop;   // was bool, now 0..1
   float m_disableLightingBelow; // 0..1
   float m_elasticityFalloff;    // old tables had this fixed to 0.0
   bool m_droppable;
   bool m_flipbook;              // if enabled, dropped walls are not rendered
   bool m_displayTexture;        // in editor
   bool m_sideVisible;
   bool m_enabled;
   bool m_isBottomSolid;         // is the bottom closed (lower side of the 'cube') or not (legacy behavior has bottom open, e.g. balls can drop into walls from below, or leave them if inside walls (if bottom area is large enough of course))
   bool m_slingshotAnimation;
   bool m_topBottomVisible;
};
