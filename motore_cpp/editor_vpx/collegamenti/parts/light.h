// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX light part (parts/light.h), written by us (28/12/2026) for the PRO editor
// library: only the fields of the GPL light drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"

// light kinds of the VPX light (our own stand-in: the new table format only has custom shapes)
enum Shape
{
   ShapeCircle = 0,
   ShapeCustom = 1
};
enum class ShadowMode
{
   NONE = 0
};
enum Fader
{
   FADER_NONE = 0,
   FADER_LINEAR = 1,
   FADER_INCANDESCENT = 2
};

#include "parts/light_dati.h"

class Light : public IEditable
{
public:
   std::string m_name;
   LightData m_d{};
   DragPointCurve m_curve;

   Light()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemLight; }
};
