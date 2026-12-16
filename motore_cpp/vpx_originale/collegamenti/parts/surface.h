// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX wall part (Surface): the fields and the interface that
// the GPL physics reads (vpx/parts/surface_fisica.cpp, GPLv3+: PhysicSetup, PhysicRelease, SetupHitObject, AddLine)
// and the fields LineSegSlingshot reads in collideex.cpp (m_d.m_slingshot_threshold, m_disabled).
// The wall outline is the ORIGINAL DragPointCurve (math/dragpoint.h, copied whole from VUPIICS).
// Written only from how those GPL files use the part. GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "core/SceneLayout.h"
#include "math/dragpoint.h"
#include "parts/Material.h"
#include "parts/PartGroup.h"
#include "physics/hitable.h"

class PinTable;
class HitObject;
class LineSegSlingshot;
class PhysicsEngine;

class Surface : public IEditable, public IFireEvents, public IHitable
{
public:
   struct Dati
   {
      std::string m_szPhysicsMaterial;
      float m_heightbottom = 0.f;
      float m_heighttop = 50.f;
      float m_elasticity = 0.3f;
      float m_elasticityFalloff = 0.f;
      float m_friction = 0.1f;
      float m_scatter = 0.f; // degrees, as the VPX part stores it
      float m_threshold = 2.f;
      float m_slingshotforce = 80.f;
      float m_slingshot_threshold = 0.f;
      bool m_overwritePhysics = false;
      bool m_isBottomSolid = false;
      bool m_collidable = true;
      bool m_hitEvent = false;
      bool m_droppable = false;
   } m_d;

   bool m_disabled = false;

   // reference space of the part (VPX: IEditable::GetReferenceSpace; our tables are in playfield space)
   VPX::SpaceReference m_spazio = VPX::SpaceReference::Playfield;
   VPX::SpaceReference GetReferenceSpace() const { return m_spazio; }

   // wall outline curve (drag points defining the wall shape)
   DragPointCurve m_curve;
   Surface()
      : m_curve(this, 3)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemSurface; }

   // IHitable (the GPL vpx/parts/surface_fisica.cpp implements PhysicSetup and PhysicRelease)
   void PhysicSetup(PhysicsEngine *physics, const bool isUI) override;
   void PhysicRelease(PhysicsEngine *physics, const bool isUI) override;
   bool IsConstCollidable() const override { return false; } // the script can switch Collidable while playing
   bool IsCollidable() const override { return m_d.m_collidable; }

   void SetupHitObject(PhysicsEngine *physics, HitObject *const obj, const bool isUI);
   void AddLine(PhysicsEngine *physics, const RenderVertex &pv1, const RenderVertex &pv2, const bool isUI, const bool bothDirections);

   std::vector<LineSegSlingshot *> m_vlinesling;
   std::vector<HitObject *> m_vhoDrop;
   std::vector<HitObject *> m_vhoCollidable;
};
