// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of VUPIICS src/parts/primitive.cpp (GPLv3+, Copyright (C)
// TheMelooh / original Visual Pinball X developers): ONLY the physics of the primitive and the functions that
// compute its vertices, copied UNCHANGED from that file, with their «Ported at» comments:
//   lines 170-391  the Physics region: PhysicUpdate, PhysicSetup, PhysicRelease, AddHitEdge, SetupHitObject,
//                  RecalculateMatrices
//   lines 400-417  TransformVertices
//   lines 524-714  CalculateBuiltinOriginal (the vertices and indices of a primitive with «sides», no mesh)
// The rest of primitive.cpp (COM script interface, editor, rendering, file save/load) is not used. The part fields
// and the mesh container come from our stand-in collegamenti/parts/primitive.h (the mesh container is the ORIGINAL
// VUPIICS math/Mesh.h, copied whole); the mesh reduction is our own substitute collegamenti/progmesh.h.
// TPS lines: only this comment and the includes.
#include "core/stdafx.h"
#include "parts/primitive.h"
#include "physics/collideex.h"
#include "physics/PhysicsEngine.h"
#include "math/matrix.h"
#include "progmesh.h"

bool Primitive::PhysicUpdate(class PhysicsEngine *physics, const bool isUI)
{ 
   // If the transform did not change, then nothing to do
   RecalculateMatrices();
   if (m_physicMatrix == m_fullMatrix)
      return true;

   return false; // Request full physics release/setup
}

void Primitive::PhysicSetup(PhysicsEngine* physics, const bool isUI)
{
   if (!isUI && GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      return;

   m_useAsPlayfield = IsPlayfield();

   //

   if (!isUI && m_d.m_toy)
      return;

   RecalculateMatrices();
   TransformVertices(); //!! could also only do this for the optional reduced variant!
   m_physicMatrix = m_fullMatrix; // Cache transform to avoid rebuilding everything if not needed

   //

   // TODO limit vertex count for UI
   const unsigned int reduced_vertices = max((unsigned int)pow((double)m_vertices.size(), saturate(1.f - m_d.m_collision_reductionFactor) * 0.25f + 0.75f), 420u); //!! 420 = magic

   // Ported at: VisualPinball.Engine/VPT/Primitive/PrimitiveHitGenerator.cs

   if (reduced_vertices < m_vertices.size())
   {
      vector<ProgMesh::float3> prog_vertices(m_vertices.size());
      for (size_t i = 0; i < m_vertices.size(); ++i) //!! opt. use original data directly!
      {
         prog_vertices[i].x = m_vertices[i].x;
         prog_vertices[i].y = m_vertices[i].y;
         prog_vertices[i].z = m_vertices[i].z;
      }
      vector<ProgMesh::tridata> prog_indices(m_mesh.NumIndices() / 3);
      {
         size_t i2 = 0;
         for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
         {
            ProgMesh::tridata t;
            t.v[0] = m_mesh.m_indices[i];
            t.v[1] = m_mesh.m_indices[i + 1];
            t.v[2] = m_mesh.m_indices[i + 2];
            if (t.v[0] != t.v[1] && t.v[1] != t.v[2] && t.v[2] != t.v[0])
               prog_indices[i2++] = t;
         }
         if (i2 < prog_indices.size())
            prog_indices.resize(i2);
      }
      vector<unsigned int> prog_map;
      vector<unsigned int> prog_perm;
      ProgMesh::ProgressiveMesh(prog_vertices, prog_indices, prog_map, prog_perm);
      ProgMesh::PermuteVertices(prog_perm, prog_vertices, prog_indices);
      prog_perm.clear();

      vector<ProgMesh::tridata> prog_new_indices;
      ProgMesh::ReMapIndices(reduced_vertices, prog_indices, prog_new_indices, prog_map);
      prog_indices.clear();
      prog_map.clear();

      //

      ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> addedEdges;

      // add collision triangles and edges
      for (size_t i = 0; i < prog_new_indices.size(); ++i)
      {
         const unsigned int i0 = prog_new_indices[i].v[0];
         const unsigned int i1 = prog_new_indices[i].v[1];
         const unsigned int i2 = prog_new_indices[i].v[2];

         Vertex3Ds rgv3D[3];
         // NB: HitTriangle wants CCW vertices, but for rendering we have them in CW order
         rgv3D[0].x = prog_vertices[i0].x;
         rgv3D[0].y = prog_vertices[i0].y;
         rgv3D[0].z = prog_vertices[i0].z;
         rgv3D[1].x = prog_vertices[i2].x;
         rgv3D[1].y = prog_vertices[i2].y;
         rgv3D[1].z = prog_vertices[i2].z;
         rgv3D[2].x = prog_vertices[i1].x;
         rgv3D[2].y = prog_vertices[i1].y;
         rgv3D[2].z = prog_vertices[i1].z;
         HitTriangle* ht = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
         if (ht->IsDegenerate())
            delete ht;
         else
            SetupHitObject(physics, ht, isUI);

         AddHitEdge(physics, addedEdges, i0, i1, rgv3D[0], rgv3D[2], isUI);
         AddHitEdge(physics, addedEdges, i1, i2, rgv3D[2], rgv3D[1], isUI);
         AddHitEdge(physics, addedEdges, i2, i0, rgv3D[1], rgv3D[0], isUI);
      }

      prog_new_indices.clear();

      // add collision vertices
      if (!isUI)
         for (size_t i = 0; i < prog_vertices.size(); ++i)
            SetupHitObject(physics, new HitPoint(this, prog_vertices[i].x, prog_vertices[i].y, prog_vertices[i].z), isUI);
   }
   else
   {
      ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> addedEdges;

      // add collision triangles and edges
      for (size_t i = 0; i < m_mesh.NumIndices(); i += 3)
      {
         const unsigned int i0 = m_mesh.m_indices[i];
         const unsigned int i1 = m_mesh.m_indices[i + 1];
         const unsigned int i2 = m_mesh.m_indices[i + 2];

         Vertex3Ds rgv3D[3];
         // NB: HitTriangle wants CCW vertices, but for rendering we have them in CW order
         rgv3D[0] = m_vertices[i0];
         rgv3D[1] = m_vertices[i2];
         rgv3D[2] = m_vertices[i1];
         HitTriangle* ht = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
         if (ht->IsDegenerate())
            delete ht;
         else
            SetupHitObject(physics, ht, isUI);

         AddHitEdge(physics, addedEdges, i0, i1, rgv3D[0], rgv3D[2], isUI);
         AddHitEdge(physics, addedEdges, i1, i2, rgv3D[2], rgv3D[1], isUI);
         AddHitEdge(physics, addedEdges, i2, i0, rgv3D[1], rgv3D[0], isUI);
      }

      // add collision vertices
      if (!isUI)
         for (size_t i = 0; i < m_mesh.NumVertices(); ++i)
            SetupHitObject(physics, new HitPoint(this, m_vertices[i]), isUI);
   }
}

void Primitive::PhysicRelease(PhysicsEngine* physics, const bool isUI)
{
   ReleaseHitObjects(isUI);
   if (!isUI)
      m_vhoCollidable.clear();
}

// Ported at: VisualPinball.Engine/Math/EdgeSet.cs

void Primitive::AddHitEdge(PhysicsEngine* physics, ankerl::unordered_dense::set< std::pair<unsigned, unsigned> >& addedEdges, const unsigned i, const unsigned j, const Vertex3Ds &vi, const Vertex3Ds &vj, const bool isUI)
{
   // create pair uniquely identifying the edge (i,j)
   const std::pair<unsigned, unsigned> p(std::min(i, j), std::max(i, j));
   if (!isUI && addedEdges.insert(p).second) // edge not yet added?
      SetupHitObject(physics, new HitLine3D(this, vi, vj), isUI);
}

void Primitive::SetupHitObject(PhysicsEngine* physics, HitObject *obj, const bool isUI)
{
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szPhysicsMaterial);
   if (m_useAsPlayfield)
   {
      obj->SetFriction(m_ptable->m_overridePhysics ? m_ptable->m_fOverrideContactFriction : m_ptable->m_friction);
      obj->m_elasticity = m_ptable->m_overridePhysics ? m_ptable->m_fOverrideElasticity : m_ptable->m_elasticity;
      obj->m_elasticityFalloff = m_ptable->m_overridePhysics ? m_ptable->m_fOverrideElasticityFalloff : m_ptable->m_elasticityFalloff;
      obj->m_scatter = ANGTORAD(m_ptable->m_overridePhysics ? m_ptable->m_fOverrideScatterAngle : m_ptable->m_scatter);
   }
   else if (mat != nullptr && !m_d.m_overwritePhysics)
   {
       obj->m_elasticity = mat->m_fElasticity;
       obj->m_elasticityFalloff = mat->m_fElasticityFalloff;
       obj->SetFriction(mat->m_fFriction);
       obj->m_scatter = ANGTORAD(mat->m_fScatterAngle);
   }
   else
   {
       obj->m_elasticity = m_d.m_elasticity;
       obj->m_elasticityFalloff = m_d.m_elasticityFalloff;
       obj->SetFriction(m_d.m_friction);
       obj->m_scatter = ANGTORAD(m_d.m_scatter);
   }

   obj->m_enabled = isUI ? true : m_d.m_collidable;
   obj->m_threshold = m_d.m_threshold;
   obj->m_ObjType = ePrimitive;
   obj->m_obj = (IFireEvents *)this;
   obj->m_fe = m_d.m_hitEvent;

   AddHitObject(physics, obj, isUI);

   if (!isUI)
      m_vhoCollidable.push_back(obj); // remember hit components of primitive
}

#pragma endregion

//////////////////////////////
// Calculation
//////////////////////////////

// Ported at: VisualPinball.Engine/VPT/Primitive/PrimitiveMeshGenerator.cs

const Matrix3D& Primitive::RecalculateMatrices()
{
   // scale * rotation * translation

   // translation + rotation matrix
   Matrix3D RTmatrix = ((Matrix3D::MatrixTranslate(m_d.m_aRotAndTra[3], m_d.m_aRotAndTra[4], m_d.m_aRotAndTra[5])
                       * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_aRotAndTra[2])))
                       * Matrix3D::MatrixRotateY(ANGTORAD(m_d.m_aRotAndTra[1])))
                       * Matrix3D::MatrixRotateX(ANGTORAD(m_d.m_aRotAndTra[0]));
   RTmatrix = ((RTmatrix
              * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_aRotAndTra[8])))
              * Matrix3D::MatrixRotateY(ANGTORAD(m_d.m_aRotAndTra[7])))
              * Matrix3D::MatrixRotateX(ANGTORAD(m_d.m_aRotAndTra[6]));
   m_fullMatrix = (Matrix3D::MatrixScale(m_d.m_vSize.x, m_d.m_vSize.y, m_d.m_vSize.z)
                 * RTmatrix)
                 * Matrix3D::MatrixTranslate(m_d.m_vPosition.x, m_d.m_vPosition.y, m_d.m_vPosition.z);
   return m_fullMatrix;
}

// recalculate vertices for editor display & physics setup
void Primitive::TransformVertices()
{
   m_vertices.resize(m_mesh.NumVertices());
   m_normals.resize(m_mesh.NumVertices());

   Matrix3D fullMatrix = m_fullMatrix;
   if (GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      fullMatrix = fullMatrix * m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform;

   for (size_t i = 0; i < m_mesh.NumVertices(); i++)
   {
      m_vertices[i] = fullMatrix * m_mesh.m_vertices[i];
      Vertex3Ds n = fullMatrix.MultiplyVectorNoTranslateNormal(m_mesh.m_vertices[i]);
      n.Normalize();
      m_normals[i] = n.z;
   }
}

// Ported at: VisualPinball.Engine/VPT/Primitive/PrimitiveMeshGenerator.cs

void Primitive::CalculateBuiltinOriginal()
{
    if (m_d.m_use3DMesh)
        return;

   // this recalculates the Original Vertices -> should be only called, when sides are altered.
   const float outerRadius = -0.5f / (cosf((float)M_PI / (float)m_d.m_Sides));
   const float addAngle = (float)(2.0*M_PI) / (float)m_d.m_Sides;
   const float offsAngle = (float)M_PI / (float)m_d.m_Sides;
   float minX = FLT_MAX;
   float minY = FLT_MAX;
   float maxX = -FLT_MAX;
   float maxY = -FLT_MAX;

   m_mesh.m_vertices.resize(4 * m_d.m_Sides + 2);

   Vertex3D_NoTex2 *middle = m_mesh.m_vertices.data(); // middle point top
   middle->x = 0.0f;
   middle->y = 0.0f;
   middle->z = 0.5f;
   middle->nx = 0.0f;
   middle->ny = 0.0f;
   middle->nz = 1.0f;
   middle = &m_mesh.m_vertices[m_d.m_Sides + 1]; // middle point bottom
   middle->x = 0.0f;
   middle->y = 0.0f;
   middle->z = -0.5f;
   middle->nx = 0.0f;
   middle->ny = 0.0f;
   middle->nz = -1.0f;
   for (int i = 0; i < m_d.m_Sides; ++i)
   {
      // calculate top
      Vertex3D_NoTex2 * const topVert = &m_mesh.m_vertices[i + 1]; // top point at side
      const float currentAngle = addAngle*(float)i + offsAngle;
      topVert->x = sinf(currentAngle)*outerRadius;
      topVert->y = cosf(currentAngle)*outerRadius;
      topVert->z = 0.5f;
      topVert->nx = 0.0f;
      topVert->ny = 0.0f;
      topVert->nz = 1.0f;

      // calculate bottom
      Vertex3D_NoTex2 * const bottomVert = &m_mesh.m_vertices[i + 1 + m_d.m_Sides + 1]; // bottompoint at side
      bottomVert->x = topVert->x;
      bottomVert->y = topVert->y;
      bottomVert->z = -0.5f;
      bottomVert->nx = 0.0f;
      bottomVert->ny = 0.0f;
      bottomVert->nz = -1.0f;

      // calculate sides
      Vertex3D_NoTex2 &sideTopVert = m_mesh.m_vertices[m_d.m_Sides * 2 + 2 + i];
      sideTopVert = *topVert;
      sideTopVert.nx = sinf(currentAngle);
      sideTopVert.ny = cosf(currentAngle);
      sideTopVert.nz = 0.0f;
      Vertex3D_NoTex2 &sideBottomVert = m_mesh.m_vertices[m_d.m_Sides * 3 + 2 + i];
      sideBottomVert = *bottomVert;
      sideBottomVert.nx = sideTopVert.nx;
      sideBottomVert.ny = sideTopVert.ny;
      sideBottomVert.nz = 0.0f;

      // calculate bounds for X and Y
      if (topVert->x < minX)
         minX = topVert->x;
      if (topVert->x > maxX)
         maxX = topVert->x;
      if (topVert->y < minY)
         minY = topVert->y;
      if (topVert->y > maxY)
         maxY = topVert->y;
   }

   // these have to be replaced for image mapping
   middle = m_mesh.m_vertices.data(); // middle point top
   middle->tu = 0.25f;   // /4
   middle->tv = 0.25f;   // /4
   middle = &m_mesh.m_vertices[m_d.m_Sides + 1]; // middle point bottom
   middle->tu = (float)(0.25*3.); // /4*3
   middle->tv = 0.25f;   // /4
   const float invx = 0.5f / (maxX - minX);
   const float invy = 0.5f / (maxY - minY);
   const float invs = 1.0f / (float)m_d.m_Sides;
   for (int i = 0; i < m_d.m_Sides; i++)
   {
      Vertex3D_NoTex2 * const topVert = &m_mesh.m_vertices[i + 1]; // top point at side
      topVert->tu = (topVert->x - minX)*invx;
      topVert->tv = (topVert->y - minY)*invy;

      Vertex3D_NoTex2 * const bottomVert = &m_mesh.m_vertices[i + 1 + m_d.m_Sides + 1]; // bottom point at side
      bottomVert->tu = topVert->tu + 0.5f;
      bottomVert->tv = topVert->tv;

      Vertex3D_NoTex2 * const sideTopVert = &m_mesh.m_vertices[m_d.m_Sides * 2 + 2 + i];
      Vertex3D_NoTex2 * const sideBottomVert = &m_mesh.m_vertices[m_d.m_Sides * 3 + 2 + i];

      sideTopVert->tu = (float)i*invs;
      sideTopVert->tv = 0.5f;
      sideBottomVert->tu = sideTopVert->tu;
      sideBottomVert->tv = 1.0f;
   }

   // So how many indices are needed?
   // 3 per Triangle top - we have m_sides triangles -> 0, 1, 2, 0, 2, 3, 0, 3, 4, ...
   // 3 per Triangle bottom - we have m_sides triangles
   // 6 per Side at the side (two triangles form a rectangle) - we have m_sides sides
   // == 12 * m_sides
   // * 2 for both cullings (m_DrawTexturesInside == true)
   // == 24 * m_sides
   // this will also be the initial sorting, when depths, Vertices and Indices are recreated, because calculateRealTimeOriginal is called.

   // 2 restore indices
   //   check if anti culling is enabled:
   if (m_d.m_drawTexturesInside)
   {
      m_mesh.m_indices.resize(m_d.m_Sides * 24);
      // yes: draw everything twice
      // restore indices
      for (int i = 0; i < m_d.m_Sides; i++)
      {
         const int tmp = (i == m_d.m_Sides - 1) ? 1 : (i + 2); // wrapping around
         // top
         m_mesh.m_indices[i * 6] = 0;
         m_mesh.m_indices[i * 6 + 1] = i + 1;
         m_mesh.m_indices[i * 6 + 2] = tmp;
         m_mesh.m_indices[i * 6 + 3] = 0;
         m_mesh.m_indices[i * 6 + 4] = tmp;
         m_mesh.m_indices[i * 6 + 5] = i + 1;

         const int tmp2 = tmp + 1;
         // bottom
         m_mesh.m_indices[6 * (i + m_d.m_Sides)] = m_d.m_Sides + 1;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 1] = m_d.m_Sides + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 2] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 3] = m_d.m_Sides + 1;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 4] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 5] = m_d.m_Sides + tmp2;

         // sides
         m_mesh.m_indices[12 * (i + m_d.m_Sides)] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 1] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 2] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 3] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 4] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 5] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 6] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 7] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 8] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 9] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 10] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[12 * (i + m_d.m_Sides) + 11] = m_d.m_Sides * 3 + 2 + i;
      }
   }
   else {
      // no: only out-facing polygons
      // restore indices
      m_mesh.m_indices.resize(m_d.m_Sides * 12);
      for (int i = 0; i < m_d.m_Sides; i++)
      {
         const int tmp = (i == m_d.m_Sides - 1) ? 1 : (i + 2); // wrapping around
         // top
         m_mesh.m_indices[i * 3] = 0;
         m_mesh.m_indices[i * 3 + 2] = i + 1;
         m_mesh.m_indices[i * 3 + 1] = tmp;

         //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[i+3], 3); // see below

         const int tmp2 = tmp + 1;
         // bottom
         m_mesh.m_indices[3 * (i + m_d.m_Sides)] = m_d.m_Sides + 1;
         m_mesh.m_indices[3 * (i + m_d.m_Sides) + 1] = m_d.m_Sides + 2 + i;
         m_mesh.m_indices[3 * (i + m_d.m_Sides) + 2] = m_d.m_Sides + tmp2;

         //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[3*(i+m_d.m_Sides)], 3); // see below

         // sides
         m_mesh.m_indices[6 * (i + m_d.m_Sides)] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 1] = m_d.m_Sides * 3 + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 2] = m_d.m_Sides * 2 + 2 + i;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 3] = m_d.m_Sides * 2 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 4] = m_d.m_Sides * 3 + tmp2;
         m_mesh.m_indices[6 * (i + m_d.m_Sides) + 5] = m_d.m_Sides * 3 + 2 + i;
      }
   }

   //SetNormal(&m_mesh.m_vertices[0], &m_mesh.m_indices[0], m_mesh.NumIndices()); // SetNormal only works for plane polygons
   //ComputeNormals(m_mesh.m_vertices, m_mesh.m_indices);
}
