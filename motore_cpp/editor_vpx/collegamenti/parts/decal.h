// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX decal part (parts/decal.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the function of the GPL decal drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"

// kinds of the VPX decal (our own stand-in: the drawing does not read them)
enum DecalType
{
   DECAL_TEXT = 0,
   DECAL_IMAGE = 1
};
enum SizingType
{
   SIZING_MANUAL = 0,
   SIZING_AUTO = 1
};
#ifndef TPS_FONTDESC
#define TPS_FONTDESC
struct FontDesc
{
};
#endif

#include "parts/decal_dati.h"

class Decal : public IEditable
{
public:
   std::string m_name;
   DecalData m_d{};
   float m_realwidth = 0.f;
   float m_realheight = 0.f;
   bool m_desktopBackdrop = false;

   ItemTypeEnum GetItemType() const override { return eItemDecal; }

   // the function of the GPL extract (editor_vpx/estratti/parts/decal_mesh.cpp)
   void GetEditorQuad(Vertex2D rgv[4]) const;
};
