// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal stand-in for the VPX ramp part (Ramp): the fields and the
// interface that the GPL physics reads (vpx/parts/ramp_fisica.cpp, GPLv3+: GetRampVertex, GetSurfaceHeight,
// PhysicSetup, PhysicRelease, CheckJoint, AddJoint, AddJoint2D, AddWallLineSeg, AddWallQuad, SetupHitObject,
// IsHabitrail, AssignHeightToControlPoint). The ramp curve is the ORIGINAL DragPointCurve (math/dragpoint.h,
// copied whole from VUPIICS). Ramp::GetCentralCurve is copied UNCHANGED from VUPIICS src/parts/ramp.h (it is the
// template the physics calls to get the outline vertices). Written only from how those GPL files use the part.
// GPL-3.0-or-later.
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
class HitTriangle;
class PhysicsEngine;

// Ramp kinds of the VPX table format (VUPIICS core/generated/vpinball_standalone_i.h: typedef enum RampType).
// The numbers are the ones VPX itself writes in the table data ("type" of the ramp in the exported pack).
enum RampType
{
   RampTypeFlat = 0,
   RampType4Wire = 1,
   RampType2Wire = 2,
   RampType3WireLeft = 3,
   RampType3WireRight = 4,
   RampType1Wire = 5
};

// The data block of a ramp (VUPIICS parts/ramp.h: RampData, which derives from BaseProperty of core/ieditable.h).
// Only the fields the physics of the ramp reads: the part properties (material, physics, collidable, events) and the
// ones that shape the ramp outline (heights, widths, wire kind, wall heights).
class RampData
{
public:
   // BaseProperty (VUPIICS core/ieditable.h)
   std::string m_szMaterial;
   std::string m_szPhysicsMaterial;
   float m_elasticity = 0.3f;
   float m_friction = 0.3f;
   float m_scatter = 0.f; // degrees, as the VPX part stores it
   float m_threshold = 2.f;
   bool m_collidable = true;
   bool m_hitEvent = false;
   bool m_overwritePhysics = true;
   bool m_visible = true;

   // the ramp's own fields (VUPIICS parts/ramp.h: RampData)
   float m_heightbottom = 0.f;
   float m_heighttop = 50.f;
   float m_widthbottom = 75.f;
   float m_widthtop = 60.f;
   RampType m_type = RampTypeFlat;
   float m_leftwallheight = 62.f;
   float m_rightwallheight = 62.f;
   float m_wireDiameter = 6.f;
   float m_wireDistanceX = 38.f;
   float m_wireDistanceY = 88.f;
};

class Ramp : public IEditable, public IHitable
{
public:
   RampData m_d;

   // The ramp center curve (drag points defining the ramp path)
   DragPointCurve m_curve;
   Ramp()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemRamp; }

   // reference space of the part (VPX: IEditable::GetReferenceSpace; our tables are in playfield space)
   VPX::SpaceReference m_spazio = VPX::SpaceReference::Playfield;
   VPX::SpaceReference GetReferenceSpace() const { return m_spazio; }

   // IHitable (the GPL vpx/parts/ramp_fisica.cpp implements PhysicSetup and PhysicRelease)
   void PhysicSetup(PhysicsEngine *physics, const bool isUI) override;
   void PhysicRelease(PhysicsEngine *physics, const bool isUI) override;
   bool IsConstCollidable() const override { return false; } // the script can switch Collidable while playing
   bool IsCollidable() const override { return m_d.m_collidable; }

   // the functions of the GPL extract (vpx/parts/ramp_fisica.cpp)
   float GetSurfaceHeight(float x, float y) const;
   bool IsHabitrail() const;

   // Computes the vertices and additional information for the ramp shape.
   // Also refreshes the drag points' m_calcHeight display cache (derived value, written through the owned DragPoint pointers)
   Vertex2D *GetRampVertex(
      int &pcvertex, float **const ppheight, bool **const ppfCross, float **const ppratio, Vertex2D **const pMiddlePoints, const float _accuracy, const bool inc_width) const;

   void SetupHitObject(PhysicsEngine *physics, HitObject *obj, const bool isUI);
   void CheckJoint(PhysicsEngine *physics, const HitTriangle *const ph3d1, const HitTriangle *const ph3d2, const bool isUI);
   void AddJoint(PhysicsEngine *physics, const Vertex3Ds &v1, const Vertex3Ds &v2, const bool isUI);
   void AddJoint2D(PhysicsEngine *physics, const Vertex2D &p, const float zlow, const float zhigh, const bool isUI);
   void AddWallLineSeg(PhysicsEngine *physics, const Vertex2D &pv1, const Vertex2D &pv2, const bool pv3_exists, const float height1, const float height2, const float wallheight, const bool isUI);
   Vertex3Ds AddWallQuad(PhysicsEngine *physics, const Vertex2D &pv1, const float height1, const Vertex2D &pv2, const float height2, const float wallheight,
      const Vertex3Ds &prevNormal, const bool addStartJoint, const bool addEndJoint, const bool isUI);

   std::vector<HitObject *> m_vhoCollidable; // Objects to that may be collide selectable

private:
   // Updates the m_calcHeight display cache of matching drag points (derived value, written through the owned DragPoint pointers)
   void AssignHeightToControlPoint(const RenderVertex3D &v, const float height) const;

   // Get an approximation of the curve described by the control points of this ramp.
   template <typename T>
   void GetCentralCurve(vector<T> &vv, const float _accuracy = -1.f) const
   {
      float accuracy;

      // as solid ramps are rendered into the static buffer, always use maximum precision
      if (_accuracy != -1.f)
         accuracy = _accuracy; // used for hit shape calculation, always!
      else
      {
         const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
         if (!mat->m_bOpacityActive)
            accuracy = 10.f;
         else
            accuracy = (float)m_ptable->GetDetailLevel();
      }

      accuracy = 4.0f*powf(10.0f, (10.0f - accuracy)*(float)(1.0 / 1.5)); // min = 4 (highest accuracy/detail level), max = 4 * 10^(10/1.5) = ~18.000.000 (lowest accuracy/detail level)

      m_curve.GetRgVertex(vv, false, accuracy);
   }
};
