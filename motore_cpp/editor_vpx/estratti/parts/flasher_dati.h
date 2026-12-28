// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/flasher.h 17-75 FlasherData
#pragma once
#include "core/base_property.h"

class FlasherData final
{
public:
   COLORREF m_color;
   float m_depthBias = 0.f; // for determining depth sorting

   enum RenderMode
   {
      FLASHER,    // Custom blended images
      DMD,        // Dot matrix display (Plasma, LED, ...)
      DISPLAY,    // Screen (CRT, LCD, ...)
      ALPHASEG,   // Alphanumeric segment display (VFD, Plasma, LED, ...)
      EXT_RENDER  // Render of one of the ancillary windows (backglass, topper, scoreview)
   };
   RenderMode m_renderMode = RenderMode::FLASHER;

   // For DMD, Alphanum, Display and external rendering mode
   int m_renderStyle = 0;                 // application defined style profile reference for displays, window for external render
   string m_imageSrcLink;                 // image source (default is script)

   // DMD, Alphanum and Display have a glass above the display
   // string m_szImageA;                  // glass image is store as image A
   float m_glassRoughness = 0.f;
   COLORREF m_glassAmbient = 0x000000;
   float m_glassPadTop = 0.f;
   float m_glassPadBottom = 0.f;
   float m_glassPadLeft = 0.f;
   float m_glassPadRight = 0.f;

   // 'Flasher' rendering mode
   int m_filterAmount;
   Filters m_filter;
   RampImageAlignment m_imagealignment;
   string m_szImageA;
   string m_szImageB;
   bool m_displayTexture;
   bool m_isVisible = true;

   // How the flasher is blended over the scene. Honored by the Flasher, DMD and Display render modes only: Alpha Segment
   // always uses max blending and external rendering is opaque (see Render and CanAbsorbBlend).
   // The 2 additive modes add the very same light and only differ in what they then do to the background, the
   // 'modulate vs add' factor steering how much in both cases (its sign is what selects between them in the shaders)
   enum AddBlendMode
   {
      AB_NONE = 0,  // Plain alpha blending
      AB_ADD = 1,   // Additive, also amplifying the background, the more so the brighter the flasher is
      AB_ABSORB = 2 // Additive, absorbing the background instead, like a reflection on glass does (fake Fresnel)
   };
   int m_addBlend; // AddBlendMode

   int m_alpha;
   float m_intensity_scale;
   float m_modulate_vs_add;
   string m_szLightmap;
   string m_stateSrcLink; // Optional controller state source (resuri, see ResURIResolver) modulating opacity, overriding the lightmap

   float m_height;
   float m_rotX, m_rotY, m_rotZ;
};
