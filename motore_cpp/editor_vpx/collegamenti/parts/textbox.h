// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX textbox part (parts/textbox.h), written by us (28/12/2026) for the PRO editor
// library: only the fields of the GPL textbox drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"

// text alignment of the VPX textbox (our own stand-in: the drawing does not read it)
enum TextAlignment
{
   TEXT_ALIGN_LEFT = 0,
   TEXT_ALIGN_CENTER = 1,
   TEXT_ALIGN_RIGHT = 2
};
#ifndef TPS_FONTDESC
#define TPS_FONTDESC
struct FontDesc
{
};
#endif

#include "parts/textbox_dati.h"

class Textbox : public IEditable
{
public:
   std::string m_name;
   TextboxData m_d{};

   ItemTypeEnum GetItemType() const override { return eItemTextbox; }
};
