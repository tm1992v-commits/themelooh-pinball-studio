// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX flasher part (parts/flasher.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the function of the GPL flasher drawing extract, no physics.
#pragma once
#include <cmath>
#include "core/stdafx.h"
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "parts/pintable.h"
#include "parts/ramp.h"

// image filters of the VPX flasher (our own stand-in: the drawing does not read it)
enum Filters
{
   FILTER_NONE = 0
};

#include "parts/flasher_dati.h"

class Flasher : public IEditable
{
public:
   std::string m_name;
   FlasherData m_d{};
   DragPointCurve m_curve;

   Flasher()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemFlasher; }

   // the center of the curve (as the flasher cross of the VPX editor drawing)
   Vertex2D GetCenter() const
   {
      const auto &punti = m_curve.GetPoints();
      if (punti.empty())
         return Vertex2D(0.f, 0.f);
      float minx = FLT_MAX, miny = FLT_MAX, maxx = -FLT_MAX, maxy = -FLT_MAX;
      for (const auto &pdp : punti)
      {
         const float x = pdp->GetX(), y = pdp->GetY();
         if (x < minx)
            minx = x;
         if (x > maxx)
            maxx = x;
         if (y < miny)
            miny = y;
         if (y > maxy)
            maxy = y;
      }
      return Vertex2D((minx + maxx) * 0.5f, (miny + maxy) * 0.5f);
   }
};
