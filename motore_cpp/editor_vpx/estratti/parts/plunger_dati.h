// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/plunger.h 76-98 PlungerCoord
//   parts/plunger.h 101-110 PlungerDesc
//   parts/plunger.h 19-57 PlungerData
#pragma once
#include "core/base_property.h"

struct PlungerCoord
{
   // radius at this point, as a fraction of nominal plunger width
   float r;

   // y position, in table distance units, with the tip at 0.0
   float y;

   // texture v coordinate of the vertices on this circle
   float tv;

   // normal of the top vertex along this circle
   float nx, ny;

   void set(const float _r, const float _y, const float _tv, const float _nx, const float _ny)
   {
      r  = _r;
      y  = _y;
      tv = _tv;
      nx = _nx;
      ny = _ny;
   }
};

struct PlungerDesc
{
   // Number of coordinates in the lathe list.  If there are no
   // lathe points, this is the flat plunger, which we draw as
   // an alpha image on a simple flat rectangular surface.
   int n;

   // list of lathe coordinates
   PlungerCoord *c;
};

class PlungerData final : public BaseProperty
{
public:
   Vertex2D m_v; // Origin in VPU (plunger are always flat and axis aligned, with rod pointing toward lower y)
   float m_width; // Physical & visual **half** width in VPU
   float m_height; // Physical length in VPU that the plunger hit box extends behind the rod span. Also determine 'Flat' & 'Modern' type plunger lower y bound.
   float m_stroke; // Physical plunger frame length in VPU. Plunger goes from extended = (m_v.y - m_stroke) to retracted = m_v.y, collider extends behind to (m_v.y + m_height)
   float m_parkPosition; // Relative park position (0 = parked at fully extended, 1 = parked at fully retracted)
   string m_szSurface; // Physical & visual plunger z origin (a plunger always has a 50 VPU high hitbox)
   float m_speedPull;
   float m_speedFire;
   float m_scatterVelocity;
   float m_momentumXfer;
   bool m_autoPlunger;
   bool m_mechPlunger;
   // Stiffness between mech sensor and virtual plunger, i.e. tracking lag between sensor and simulation.
   // Unused for release speed in all 10.x versions, except 10.8's velocity-sensor path where it scaled
   // the launch impulse, creating a discrepancy between setups (in VP9 it was the release force itself).
   // FIXME this should be part of the sensor setup, not a plunger prop
   float m_mechStrength; 

   // Global render properties
   PlungerType m_type;
   float m_zAdjust; // Offset height in VPU to apply when rendering the plunger rod

   // PlungerTypeFlat render properties
   int m_animFrames; // Number of images in the texture atlas

   // PlungerTypeCustom render properties (all expressed in VPU)
   string m_szTipShape;
   float m_rodDiam;
   float m_ringGap;
   float m_ringDiam;
   float m_ringWidth;
   float m_springDiam;
   float m_springGauge;
   float m_springLoops;
   float m_springEndLoops;
};
