// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX display reel part (parts/dispreel.h), written by us (28/12/2026) for the PRO
// editor library: only the fields of the GPL display reel drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"
#include "parts/dispreel_dati.h"

class DispReel : public IEditable
{
public:
   std::string m_name;
   DispReelData m_d{};

   ItemTypeEnum GetItemType() const override { return eItemDispReel; }
};
