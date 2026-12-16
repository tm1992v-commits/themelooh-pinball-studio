// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal stand-in for the VPX primitive part (Primitive): the fields and
// the interface that the GPL physics reads (vpx/parts/primitive_fisica.cpp, GPLv3+: PhysicUpdate, PhysicSetup,
// PhysicRelease, AddHitEdge, SetupHitObject, RecalculateMatrices, TransformVertices, CalculateBuiltinOriginal).
// The mesh container is the ORIGINAL VUPIICS math/Mesh.h (copied whole, GPLv3+); the vertices and indices of a
// mesh are filled by the bridge from the pack's GLB (the physics never reads normals or texture coordinates of a
// mesh primitive: TransformVertices computes one normal component per vertex for the editor wireframe only).
// Written only from how those GPL files use the part. GPL-3.0-or-later.
#pragma once
#include <filesystem>
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "core/SceneLayout.h"
#include "math/vector.h"
#include "math/matrix.h"
#include "math/Mesh.h"
#include "parts/Material.h"
#include "parts/PartGroup.h"
#include "physics/hitable.h"
#include "unordered_dense.h"

class PinTable;
class HitObject;
class PhysicsEngine;

// The data block of a primitive (VUPIICS parts/primitive.h: PrimitiveData, which derives from BaseProperty of
// core/ieditable.h). Only the fields the physics of the primitive reads: the part properties (physics material,
// physics values, collidable, events) and the ones that shape the mesh (sides, position, size, the nine rotation and
// translation values, collision reduction factor, toy, draw textures inside). Indices for RotAndTra: RotX = 0,
// RotY = 1, RotZ = 2, TraX = 3, TraY = 4, TraZ = 5, ObjRotX = 6, ObjRotY = 7, ObjRotZ = 8.
class PrimitiveData
{
public:
   int m_Sides = 4;
   Vertex3Ds m_vPosition { 0.f, 0.f, 0.f };
   Vertex3Ds m_vSize { 1.f, 1.f, 1.f };
   float m_aRotAndTra[9] { };

   float m_elasticity = 0.3f;
   float m_elasticityFalloff = 0.5f;
   float m_friction = 0.3f;
   float m_scatter = 0.f; // degrees, as the VPX part stores it
   float m_threshold = 2.f;

   float m_collision_reductionFactor = 0.f; // 0=none..1=pow(num_vertices,0.75)

   bool m_overwritePhysics = false;
   bool m_collidable = true;
   bool m_toy = false;
   bool m_hitEvent = false;
   bool m_drawTexturesInside = false;
   bool m_use3DMesh = false;

   std::string m_szPhysicsMaterial;
};

class Primitive : public IEditable, public IFireEvents, public IHitable
{
public:
   PrimitiveData m_d;

   // the mesh of the primitive: the vertices of a mesh file (m_use3DMesh) or the vertices that
   // CalculateBuiltinOriginal builds from m_d.m_Sides
   Mesh m_mesh;

   // vertices and one normal component per vertex, rebuilt by TransformVertices (the physics reads m_vertices)
   std::vector<Vertex3Ds> m_vertices;
   std::vector<float> m_normals;

   std::string m_name;

   // reference space of the part (VPX: IEditable::GetReferenceSpace; our tables are in playfield space)
   VPX::SpaceReference m_spazio = VPX::SpaceReference::Playfield;
   VPX::SpaceReference GetReferenceSpace() const { return m_spazio; }

   ItemTypeEnum GetItemType() const override { return eItemPrimitive; }

   // VUPIICS primitive.h: StrCompareNoCase(m_name, "playfield_mesh"s). A primitive with this name is the playfield
   // mesh: its hit shapes take the table's playfield material instead of the part's.
   bool IsPlayfield() const
   {
      static const char nome[] = "playfield_mesh";
      const size_t n = sizeof(nome) - 1;
      if (m_name.size() != n)
         return false;
      for (size_t i = 0; i < n; i++) {
         const unsigned char a = (unsigned char)m_name[i], b = (unsigned char)nome[i];
         const char la = (a >= 'A' && a <= 'Z') ? (char)(a - 'A' + 'a') : (char)a;
         const char lb = (b >= 'A' && b <= 'Z') ? (char)(b - 'A' + 'a') : (char)b;
         if (la != lb)
            return false;
      }
      return true;
   }

   // IHitable (the GPL vpx/parts/primitive_fisica.cpp implements these)
   bool PhysicUpdate(PhysicsEngine *physics, const bool isUI) override;
   void PhysicSetup(PhysicsEngine *physics, const bool isUI) override;
   void PhysicRelease(PhysicsEngine *physics, const bool isUI) override;
   bool IsConstCollidable() const override { return false; } // the script can switch Collidable while playing
   bool IsCollidable() const override { return m_d.m_collidable; }

   // the functions of the GPL extract (vpx/parts/primitive_fisica.cpp)
   const Matrix3D &RecalculateMatrices();
   void TransformVertices();
   void CalculateBuiltinOriginal();

   std::vector<HitObject *> m_vhoCollidable; // Objects to that may be collide selectable

private:
   bool m_useAsPlayfield = false;

   Matrix3D m_fullMatrix;
   Matrix3D m_physicMatrix;

   void SetupHitObject(PhysicsEngine *physics, HitObject *obj, const bool isUI);
   void AddHitEdge(PhysicsEngine *physics, ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> &addedEdges, const unsigned i, const unsigned j, const Vertex3Ds &vi, const Vertex3Ds &vj, const bool isUI);
};
