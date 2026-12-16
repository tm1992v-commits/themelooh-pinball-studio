// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal replacement of VPX physics/hitable.h (the interface through which
// PhysicsEngine collects the colliders of a part), written only from how the GPL files use it.
// PE2D: our colliders are owned by the bridge (mondo_vpx.cpp), so PhysicRelease does not delete them; it only
// forgets them (the VPX parts own their colliders and delete them there).
#pragma once
#include "physics/collide.h"

class IHitable
{
public:
   virtual ~IHitable() = default;
   virtual void PhysicSetup(class PhysicsEngine *physics, const bool isUI) = 0;
   virtual bool PhysicUpdate(class PhysicsEngine *physics, const bool isUI) { return false; } // false: release and rebuild
   virtual void PhysicRelease(class PhysicsEngine *physics, const bool isUI) = 0;
   const vector<HitObject *> &GetHitObjects(const bool isUI) const { return m_hitObjects[isUI]; }
   virtual bool IsConstCollidable() const { return true; }
   virtual bool IsCollidable() const { return true; }

protected:
   void AddHitObject(class PhysicsEngine *physics, HitObject *const hitObject, const bool isUI)
   {
      hitObject->SetPhysics(physics);
      hitObject->CalcHitBBox();
      m_hitObjects[isUI].push_back(hitObject);
   }
   void TrackHitObject(HitObject *const hitObject, const bool isUI) { m_hitObjects[isUI].push_back(hitObject); }
   void ReleaseHitObjects(const bool isUI) { m_hitObjects[isUI].clear(); }
   void UntrackHitObjects(const bool isUI) { m_hitObjects[isUI].clear(); }

   vector<HitObject *> m_hitObjects[2];
};
