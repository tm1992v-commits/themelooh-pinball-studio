// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal stand-in for the VPX rubber part (Rubber): the fields and the
// interface that the GPL physics reads (vpx/parts/rubber_fisica.cpp, GPLv3+: GetSplineVertex, GetCentralCurve,
// PhysicSetup, PhysicRelease, AddHitEdge, SetupHitObject, GenerateMesh, UpdateRubber). The rubber curve is the
// ORIGINAL DragPointCurve (math/dragpoint.h, copied whole from VUPIICS). Written only from how those GPL files
// use the part. GPL-3.0-or-later.
#pragma once
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "core/SceneLayout.h"
#include "math/dragpoint.h"
#include "parts/Material.h"
#include "parts/PartGroup.h"
#include "physics/hitable.h"
#include "renderer/MeshBuffer.h"
#include "unordered_dense.h"

class PinTable;
class HitObject;
class Renderer;
class PhysicsEngine;

// The data block of a rubber (VUPIICS parts/rubber.h: RubberData, which derives from BaseProperty of
// core/ieditable.h). Only the fields the physics of the rubber reads: the part properties (material, physics,
// collidable, events) and the ones that shape the rubber (height, hit height, thickness, rotations).
class RubberData
{
public:
   // BaseProperty (VUPIICS core/ieditable.h)
   std::string m_szMaterial;
   std::string m_szPhysicsMaterial;
   float m_elasticity = 0.8f; // defaults of VPX new rubber (Settings::GetDefaultPropsRubber_*)
   float m_friction = 0.6f;
   float m_scatter = 5.f; // degrees, as the VPX part stores it
   float m_threshold = 2.f;
   bool m_collidable = true;
   bool m_hitEvent = false;
   bool m_overwritePhysics = false;
   bool m_visible = true;

   // the rubber's own fields (VUPIICS parts/rubber.h: RubberData)
   float m_height = 25.f;
   float m_hitHeight = 25.f;
   int m_thickness = 8;
   float m_elasticityFalloff = 0.3f;
   float m_rotX = 0.f;
   float m_rotY = 0.f;
   float m_rotZ = 0.f;
   bool m_staticRendering = true;
   bool m_showInEditor = false;
};

class Rubber : public IEditable, public IFireEvents, public IHitable
{
public:
   RubberData m_d;

   // The rubber outline curve (drag points defining the rubber band shape)
   DragPointCurve m_curve;
   Rubber()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemRubber; }

   // reference space of the part (VPX: IEditable::GetReferenceSpace; our tables are in playfield space)
   VPX::SpaceReference m_spazio = VPX::SpaceReference::Playfield;
   VPX::SpaceReference GetReferenceSpace() const { return m_spazio; }

   // IHitable (the GPL vpx/parts/rubber_fisica.cpp implements PhysicSetup and PhysicRelease)
   void PhysicSetup(PhysicsEngine *physics, const bool isUI) override;
   void PhysicRelease(PhysicsEngine *physics, const bool isUI) override;
   bool IsConstCollidable() const override { return false; } // the script can switch Collidable while playing
   bool IsCollidable() const override { return m_d.m_collidable; }

   std::vector<HitObject *> m_vhoCollidable; // hit objects of the rubber (the script can switch them solid/not solid)

private:
   // the functions of the GPL extract (vpx/parts/rubber_fisica.cpp)
   Vertex2D *GetSplineVertex(int &pcvertex, bool ** const ppfCross, Vertex2D ** const pMiddlePoints, const float _accuracy = -1.f) const;
   void GetCentralCurve(vector<RenderVertex> &vv, const float _accuracy = -1.f) const;
   void AddHitEdge(PhysicsEngine *physics, ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> &addedEdges, const unsigned i, const unsigned j, const bool isUI);
   void SetupHitObject(PhysicsEngine *physics, HitObject *obj, const bool isUI);
   void GenerateMesh(const int _accuracy = -1, const bool createHitShape = false);
   void UpdateRubber(const bool updateVB, const float height);

   // mesh and buffers of the rubber (the hit shape lives in m_vertices/m_ringIndices, as in VPX)
   Renderer *m_renderer = nullptr;
   std::shared_ptr<MeshBuffer> m_meshBuffer;
   bool m_dynamicVertexBufferRegenerate = false;
   int m_numVertices = 0; // this goes along with dynamicVertexBuffer
   int m_numIndices = 0;
   vector<Vertex3D_NoTex2> m_vertices;
   vector<WORD> m_ringIndices;
   Vertex3Ds m_middlePoint;
};
