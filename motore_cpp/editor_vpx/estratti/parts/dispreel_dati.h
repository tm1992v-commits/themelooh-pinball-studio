// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/dispreel.h 15-33 DispReelData
#pragma once
#include "core/base_property.h"

class DispReelData final : public BaseProperty
{
public:
   Vertex2D    m_v1, m_v2;          // position on map (top right corner)
   int         m_imagesPerGridRow;
   int         m_reelcount;         // number of individual reel in the set
   float       m_width, m_height;   // size of each reel
   float       m_reelspacing;       // spacing between each reel and the boarders
   int         m_motorsteps;        // steps (or frames) to move each reel each frame
   int         m_digitrange;        // max number of digits per reel (usually 9)

   string      m_szSound;           // sound to play for each turn of a digit
   int         m_updateinterval;    // time in ms between each animation update

   COLORREF    m_backcolor;         // colour of the background

   bool        m_transparent;       // is the background transparent
   bool        m_useImageGrid;
};
