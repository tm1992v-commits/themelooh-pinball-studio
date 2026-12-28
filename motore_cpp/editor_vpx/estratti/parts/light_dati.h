// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/light.h 31-70 LightData
#pragma once
#include "core/base_property.h"

class LightData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;    // xy table pos
   float m_height = 0.0f; // z pos above surface
   string m_szSurface;

   float m_falloff;
   float m_falloff_power;
   float m_intensity;
   float m_intensity_scale; // FIXME this is a transient state (not persisted, and as such, should not be part of the data block)
   float m_fadeSpeedUp;
   float m_fadeSpeedDown;

   float m_state; // 0..1 is modulated from off to on, 2 is blinking
   string m_rgblinkpattern;
   int m_blinkinterval;
   string m_stateSrcLink; // Optional controller state source (resuri, see ResURIResolver) driving the light state when resolved
   COLORREF m_color;
   COLORREF m_color2; // color full
   Shape m_shape;

   float m_depthBias; // for determining depth sorting

   bool m_showReflectionOnBall;

   bool m_imageMode; // For default render mode: true = pass through/no lighting, false = use surface material

   bool m_BulbLight; // Bulb halo render mode
   float m_bulbHaloHeight; // height of the halo (may be different from light z pos, for example a GI light rendered at playfield level)
   float m_transmissionScale;
   float m_modulate_vs_add;

   bool m_showBulbMesh;
   bool m_staticBulbMesh;
   float m_meshRadius;

   ShadowMode m_shadows = ShadowMode::NONE;
   Fader m_fader = Fader::FADER_LINEAR;
};
