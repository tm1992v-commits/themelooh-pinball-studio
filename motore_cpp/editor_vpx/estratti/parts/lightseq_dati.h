// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/lightseq.h 12-19 LightSeqData
#pragma once
#include "core/base_property.h"

class LightSeqData final
{
public:
   Vertex2D      m_v;          // UI position
   Vertex2D      m_vCenter;    // Center position used to compute light animations
   string        m_collection; // Name of the collection to animate
   int           m_updateinterval;
};
