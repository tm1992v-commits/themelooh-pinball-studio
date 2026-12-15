// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal physics engine interface, only what the GPL VPX hit objects and ball call
// (contacts, gravity, profile, table difficulty, callbacks). The real loop is ours. GPL-3.0-or-later.
#pragma once
#include "physics/collide.h"
#include <vector>
#include "input/PlungerHandler.h"
class HitBall;
class BallControl
{
public:
   Ball* GetDraggedBall() const { return nullptr; }
   Vertex3Ds GetDraggedBallTarget() const { return Vertex3Ds(0.f, 0.f, 0.f); }
   void SetDraggedBall(Ball*) {}
   Ball* GetSelectedBall() const { return nullptr; }
   void ReleaseDragTarget() {}
};
// table values read by the physics files
class PinTable
{
public:
   float m_globalDifficulty = 0.2f; // our engine sets the table value
   bool m_overridePhysics = false, m_overridePhysicsFlipper = false; // read by hitflipper.cpp (PE2D: off, the bake writes the values in use)
   // PE2D 2026-11-29: ball/ball event forwarded to our world (mondo_vpx), nothing when not set
   void (*m_eventoPalline)(void* chi, HitBall* a, HitBall* b, float v) = nullptr;
   void* m_chiPalline = nullptr;
   void InvokeBallBallCollisionCallback(HitBall* a, HitBall* b, float v) { if (m_eventoPalline) m_eventoPalline(m_chiPalline, a, b, v); }
};
class PhysicsEngine
{
public:
   std::vector<CollisionEvent> m_contacts;
   unsigned int c_deepTested = 0, c_tested = 0, c_traversed = 0;
   PhysicProfile m_profile = PhysicProfile::V10_9;
   Vertex3Ds m_gravity = Vertex3Ds(0.f, 0.f, 0.f);
   Vertex3Ds m_frameAcceleration = Vertex3Ds(0.f, 0.f, 0.f);
   bool m_swapBallCollision = false;
   PinTable m_tavolo;
   std::vector<HitBall*> m_vballs;
   uint32_t m_time_msec = 0;
   PhysicProfile GetPhysicProfile() const { return m_profile; }
   bool m_recordContacts = false; // PE2D 2026-11-29: as VPX, contacts are recorded only while the cycle searches for hits
   bool RecordContact(const CollisionEvent& newColl) { if (!m_recordContacts) return false; m_contacts.push_back(newColl); return true; }
   const Vertex3Ds& GetGravity() const { return m_gravity; }
   Vertex3Ds GetFrameAcceleration() const { return m_frameAcceleration; }
   bool IsBallCollisionHandlingSwapped() const { return m_swapBallCollision; }
   PinTable* GetTable() { return &m_tavolo; }
   BallControl* GetBallControl() const { return nullptr; }
   void PlayBallBallRumble(float) const {}
   void PlaySlingshotRumble() const {}
   void PlayFlipperContactRumble(float) const {}
   // plunger (hitplunger.cpp): no mechanical sensor, no launch button object, no rumble in our engine
   PlungerHandler* GetPlungerHandler() const { return nullptr; }
   InputAction* GetLaunchBallAction() const { return nullptr; }
   void NotifyPlungerBallContact() {}
   void PlayPlungerLaunchRumble(float) const {}
   void PlayPlungerRumble(float) const {}
   const std::vector<HitBall*>& GetBalls() const { return m_vballs; }
   uint32_t GetTimeMsec() const { return m_time_msec; }
   void OnBallWallHit(const HitBall&, const Vertex3Ds&, const float) {}
};
