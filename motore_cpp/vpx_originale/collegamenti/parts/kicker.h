// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX kicker part (2026-11-29): only the fields the GPL physics
// of the kicker reads (vpx/parts/kicker_fisica.cpp), written from their use. GPL-3.0-or-later.
// The class KickerHitCircle below is copied UNCHANGED from VPX src/parts/kicker.h (master aa9cd017b, GPLv3+,
// Copyright (C) The Visual Pinball X developers).
#pragma once
#include "core/collegamenti_vpx.h"
#include "physics/collide.h"
#include <vector>
class Kicker : public IEditable, public IFireEvents
{
public:
   struct Dati {
      float m_hitAccuracy = 0.7f, m_scatter = 0.f;
      bool m_fallThrough = false, m_legacyMode = true, m_enabled = true;
   } m_d;
   std::vector<Vertex3Ds> m_hitMesh;
};

class KickerHitCircle : public HitCircle
{
public:
   KickerHitCircle(Kicker * const kicker, const Vertex2D& c, const float r, const float zlow, const float zhigh)
      : HitCircle(kicker, c,r,zlow,zhigh)
   {
   }

   float HitTest(const BallS& ball, const float dtime, CollisionEvent& coll) const final;
   int GetType() const final { return eTrigger; }
   void Collide(const CollisionEvent& coll) final { DoCollide(coll.m_ball, coll.m_hitnormal, coll.m_hitflag, false); }

   void DoChangeBallVelocity(HitBall *const pball, const Vertex3Ds &hitnormal) const;
   void DoCollide(HitBall *const pball, const Vertex3Ds &hitnormal, const bool hitbit, const bool newBall);

   Kicker *m_pkicker = nullptr;
   HitBall *m_pHitBall = nullptr; // The ball inside this kicker
   HitBall *m_lastCapturedBall = nullptr; // same as m_pHitBall but this one won't be nulled only overwritten from another captured ball
};
