// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/decal.h 18-31 DecalData
#pragma once
#include "core/base_property.h"

class DecalData final : public BaseProperty
{
public:
   Vertex2D m_vCenter;
   float m_width, m_height;
   float m_rotation;
   string m_szSurface;
   DecalType m_decaltype;
   string m_text;
   SizingType m_sizingtype;
   COLORREF m_color;
   bool m_verticalText;
   FontDesc m_font;
};
