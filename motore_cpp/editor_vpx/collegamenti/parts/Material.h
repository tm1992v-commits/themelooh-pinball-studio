// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX table material (parts/Material.h), written by us (28/12/2026) for the
// PRO editor library: only the material fields the GPL ramp mesh file reads.
#pragma once
#include <string>
#include <cstdint>

class Material
{
public:
   std::string m_name = "dummyMaterial";
   bool m_metal = false; // type 1 = metal
   float m_fWrapLighting = 0.f;
   float m_fRoughness = 0.f;
   float m_fGlossyImageLerp = 1.f;
   float m_fThickness = 0.05f;
   float m_fEdge = 1.f;
   float m_fEdgeAlpha = 1.f;
   float m_fOpacity = 1.f;
   uint32_t m_cBase = 0xB469FF;
   uint32_t m_cGlossy = 0;
   uint32_t m_cClearcoat = 0;
   bool m_bOpacityActive = false;
};
