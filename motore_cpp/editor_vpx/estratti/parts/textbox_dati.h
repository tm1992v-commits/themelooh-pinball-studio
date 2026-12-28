// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/textbox.h 17-30 TextboxData
#pragma once
#include "core/base_property.h"

class TextboxData final
{
public:
   Vertex2D m_v1, m_v2;
   COLORREF m_backcolor;
   COLORREF m_fontcolor;
   float m_intensity_scale;
   string m_text;
   TextAlignment m_talign;
   bool m_transparent;
   bool m_visible;
   bool m_isDMD;
   FontDesc m_font;
};
