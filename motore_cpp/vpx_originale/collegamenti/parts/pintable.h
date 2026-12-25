// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal table stand-in for the ORIGINAL VUPIICS physics engine
// (physics/PhysicsEngine.cpp, GPLv3+), written only from how that file and the physics files use it: the list
// of parts whose colliders the engine collects, the table bounds, the cabinet bounds, the playfield/glass
// geometry and material, the physics profile, the difficulty and our ball/ball event callback.
#pragma once
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
#include "core/ieditable.h"
#include "core/SceneLayout.h"
#include "math/bbox.h"
#include "parts/Material.h"
#include "physics/physconst.h"
#include "physics/cabinet/PlumbHandler.h"

class PinTable : public IEditable
{
public:
   // --- parts: PhysicsEngine::CollectColliders goes through them and calls their IHitable ---
   std::vector<IEditable *> &GetParts() { return m_parts; }
   const std::vector<IEditable *> &GetParts() const { return m_parts; }
   std::vector<IEditable *> m_parts;

   // --- table bounds (bounding box of the colliders given by the bridge: PhysicsEngine::GetBoundingBox) ---
   FRect3D GetBoundingBox() const { return m_bounds; }
   FRect3D m_bounds;

   const Settings &GetSettings() const { return m_settings; }
   Settings m_settings;

   // --- physics profile of the table (PhysicsEngine::ResolvePhysicProfile) ---
   ItemTypeEnum GetItemType() const override { return eItemTable; }
   IHitable *GetIHitable() override { return nullptr; }              // the table part contributes no collider
   const IHitable *GetIHitable() const override { return nullptr; }
   PhysicProfile m_physicProfile = PhysicProfile::V10_9;

   // --- scene layout (SceneLayout::GetSpaceToPlayfieldTransform): identity for playfield space, as in VPX ---
   SceneLayout &GetSceneLayout() { return m_sceneLayout; }
   const SceneLayout &GetSceneLayout() const { return m_sceneLayout; }
   SceneLayout m_sceneLayout;

   // --- materials (PinTable::GetMaterial of VPX: empty or unknown name -> the dummy material, all zero) ---
   // PE2D: the materials are filled by the bridge (the bake carries them) and owned by the caller.
   std::vector<Material *> m_materiali;
   std::unique_ptr<Material> m_dummyMaterial = std::make_unique<Material>();
   Material *GetMaterial(const std::string &name) const
   {
      if (name.empty())
         return m_dummyMaterial.get();
      for (Material *m : m_materiali)
         if (m->m_name == name)
            return m;
      return m_dummyMaterial.get();
   }

   // Detail level of the balls and ramps (VPX PinTable::GetDetailLevel = the player setting «Detail Level»,
   // default 10). PE2D (F2b, ramp): only Ramp::GetCentralCurve reads it, and the physics of the ramp always asks
   // the curve with an explicit accuracy, so this only makes that code compile.
   int GetDetailLevel() const { return 10; }

   // PhysicsEngine::UpdatePhysics: maximum catch-up loops per update (0xFFFFFFFF = no limit, as VPX default)
   uint32_t m_PhysicsMaxLoops = 0xFFFFFFFFu;

   // --- cabinet bounding hit shapes (PhysicsEngine::AddCabinetBoundingHitShapes) ---
   // PE2D: our tables bring their own cabinet walls and glass plane (the importer writes them as colliders and as
   // the glass plane). The engine's own four boundary segments are therefore put far outside the playfield, and the
   // glass heights are derived so that the engine computes exactly the glass plane the bridge was given (vetro()).
   float m_left = -1000000.f, m_right = 1000000.f;
   // E12 (20/12/2026): the four cabinet segments stay far outside the playfield (our tables bring their own walls),
   // but the y span must not be so far that the two float glass heights lose their difference (a sloped glass is stored
   // as a difference divided by m_bottom-m_top: with 1 unit 0.106 needed 50+ bits). y 10000..11000 (span 1000) keeps
   // the plane within 0.001 VPU of the requested one and still outside any table (y < 3000 VPU).
   float m_top = 10000.f, m_bottom = 11000.f;
   float m_glassTopHeight = 210.f, m_glassBottomHeight = 210.f;

   // --- table physics settings (the members VUPIICS core/player.cpp:526-538 and 654-657 read: slope range and
   // difficulty, gravity, the override-physics set). PE2D (F3, 2026-12-16): only the bridge reads them
   // (ponte/mondo_vpx.cpp: fisica_tavolo); the numbers in use go straight to PhysicsEngine::SetGravity, as VUPIICS does.
   float m_angletiltMax = 6.0f, m_angletiltMin = 4.5f; // degrees, as the VUPIICS PinTable defaults
   int m_overridePhysics = 0; // 0 = the table values, 1..n = one of the override-physics sets (VUPIICS: int, same name)
   float m_fOverrideGravityConstant = 0.97f * GRAVITYCONST, m_fOverrideMinSlope = 6.f, m_fOverrideMaxSlope = 6.f;
   float m_Gravity = 0.97f * GRAVITYCONST; // gravity strength (VPU/VPT²) when override_physics is 0
   // --- playfield material (PhysicsEngine::AddCabinetBoundingHitShapes -> HitPlane playfield) ---
   bool m_overridePhysicsFlipper = false; // per-part overrides are off (the bake writes the values in use)
   float m_friction = DEFAULT_TABLE_CONTACTFRICTION, m_elasticity = DEFAULT_TABLE_ELASTICITY;
   float m_elasticityFalloff = DEFAULT_TABLE_ELASTICITY_FALLOFF, m_scatter = 0.f; // m_scatter in DEGREES (VPX ANGTORAD)
   float m_fOverrideContactFriction = DEFAULT_TABLE_CONTACTFRICTION, m_fOverrideElasticity = DEFAULT_TABLE_ELASTICITY;
   float m_fOverrideElasticityFalloff = 0.f, m_fOverrideScatterAngle = 0.f;
   // E12 (20/12/2026): table fields VUPIICS reads at play start (core/player.cpp:526-540): default scatter and the
   // override set contact scatter angle, plus nudge time (pintable.h 711, 715)
   float m_defaultScatter = 0.f;
   float m_fOverrideContactScatterAngle = DEFAULT_TABLE_SCATTERANGLE;
   float m_nudgeTime = 5.f;

   // --- table difficulty: weights the scatter of the parts (hitball.cpp, hitplunger.cpp) ---
   float m_globalDifficulty = 0.2f;

   // --- slope of the playfield in degrees (PhysicsEngine::GetFrameAcceleration: nudge pseudo-force) ---
   float GetPlayfieldSlope() const { return m_playfieldSlope; }
   float m_playfieldSlope = 6.f;

   // PE2D: ball/ball collision callback forwarded to our world (mondo_vpx), nothing when not set
   void (*m_eventoPalline)(void *chi, HitBall *a, HitBall *b, float v) = nullptr;
   void *m_chiPalline = nullptr;
   void InvokeBallBallCollisionCallback(HitBall *a, HitBall *b, float v)
   {
      if (m_eventoPalline)
         m_eventoPalline(m_chiPalline, a, b, v);
   }
};
