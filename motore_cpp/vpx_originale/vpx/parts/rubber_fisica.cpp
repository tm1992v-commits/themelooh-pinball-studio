// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of VUPIICS src/parts/rubber.cpp (GPLv3+, Copyright (C)
// TheMelooh / original Visual Pinball X developers): ONLY the physics of the rubber and the functions that compute
// its outline and mesh, copied UNCHANGED from that file, with their «Ported at» comments:
//   lines 187-321   Rubber::GetSplineVertex (with its porting note and comment block)
//   lines 337-356   Rubber::GetCentralCurve
//   lines 405-505   the Physics region: Rubber::PhysicSetup, PhysicRelease, AddHitEdge, SetupHitObject
//   lines 1037-1189 Rubber::GenerateMesh
//   lines 1191-1227 Rubber::UpdateRubber (called by PhysicSetup)
// The rest of rubber.cpp (COM script interface, editor, rendering, file save/load) is not used. The part fields
// come from our stand-in collegamenti/parts/rubber.h. TPS lines: only this comment and the includes.
#include "core/stdafx.h"
#include "parts/rubber.h"
#include "physics/collideex.h"
#include "physics/PhysicsEngine.h"
#include "math/matrix.h"
#include "renderer/MeshBuffer.h"

// Ported at: VisualPinball.Engine/Math/DragPoint.cs

/*
 * Compute the vertices and additional information for the ramp shape.
 *
 * Output:
 *  pcvertex     - number of vertices for the central curve
 *  return value - size 2*cvertex, vertices forming the 2D outline of the ramp
 *                 order: first forward along right side of ramp, then backward along the left side
 *  ppfCross     - size cvertex, true if i-th vertex corresponds to a control point
 */
Vertex2D *Rubber::GetSplineVertex(int &pcvertex, bool ** const ppfCross, Vertex2D ** const pMiddlePoints, const float _accuracy) const
{
   vector<RenderVertex> vvertex;
   GetCentralCurve(vvertex, _accuracy);
   // vvertex are the 2D vertices forming the central curve of the rubber as seen from above

   const int cvertex = (int)vvertex.size();
   if (cvertex == 0)
   {
      pcvertex = 0;
      if (pMiddlePoints)
         *pMiddlePoints = nullptr;
      if (ppfCross)
         *ppfCross = nullptr; 
      return nullptr;
   }
   Vertex2D * const rgvLocal = new Vertex2D[(cvertex + 1) * 2];

   if (pMiddlePoints)
   {
      *pMiddlePoints = new Vertex2D[cvertex + 1];
   }
   if (ppfCross)
   {
      *ppfCross = new bool[cvertex + 1];
   }

   for (int i = 0; i < cvertex; i++)
   {
      // prev and next wrap around as rubbers always loop
      const Vertex2D & vprev = vvertex[(i > 0) ? i - 1 : cvertex-1];
      const Vertex2D & vnext = vvertex[(i < (cvertex - 1)) ? i + 1 : 0];
      const RenderVertex & vmiddle = vvertex[i];

      if (ppfCross)
         (*ppfCross)[i] = vmiddle.controlPoint;

      Vertex2D vnormal;
      {
         // Get normal at this point
         // Notice that these values equal the ones in the line
         // equation and could probably be substituted by them.
         Vertex2D v1normal(vprev.y - vmiddle.y, vmiddle.x - vprev.x); // vector vmiddle-vprev rotated RIGHT
         Vertex2D v2normal(vmiddle.y - vnext.y, vnext.x - vmiddle.x); // vector vnext-vmiddle rotated RIGHT

         // not needed special start/end handling as rubbers always loop, except for the case where there are only 2 control points
         if (cvertex == 2 && i == (cvertex - 1))
         {
            v1normal.Normalize();
            vnormal = v1normal;
         }
         else if (cvertex == 2 && i == 0)
         {
            v2normal.Normalize();
            vnormal = v2normal;
         }
         else
         {
            v1normal.Normalize();
            v2normal.Normalize();

            if (fabsf(v1normal.x - v2normal.x) < 0.0001f && fabsf(v1normal.y - v2normal.y) < 0.0001f)
            {
               // Two parallel segments
               vnormal = v1normal;
            }
            else
            {
               // Find intersection of the two edges meeting this points, but
               // shift those lines outwards along their normals

               // First line
               const float A = vprev.y - vmiddle.y;
               const float B = vmiddle.x - vprev.x;

               // Shift line along the normal
               const float C = A*(v1normal.x - vprev.x) + B*(v1normal.y - vprev.y);

               // Second line
               const float D = vnext.y - vmiddle.y;
               const float E = vmiddle.x - vnext.x;

               // Shift line along the normal
               const float F = D*(v2normal.x - vnext.x) + E*(v2normal.y - vnext.y);

               const float det = A*E - B*D;
               const float inv_det = (det != 0.0f) ? 1.0f / det : 0.0f;

               const float intersectx = (B*F - E*C)*inv_det;
               const float intersecty = (C*D - A*F)*inv_det;

               vnormal.x = vmiddle.x - intersectx;
               vnormal.y = vmiddle.y - intersecty;
            }
         }
      }

      const float widthcur = (float)m_d.m_thickness;

      if (pMiddlePoints)
         (*pMiddlePoints)[i] = {vmiddle.x,vmiddle.y};

      rgvLocal[i] = vmiddle + (widthcur*0.5f) * vnormal;
      rgvLocal[(cvertex + 1) * 2 - i - 1] = vmiddle - (widthcur*0.5f) * vnormal;

      if (i == 0)
      {
         rgvLocal[cvertex] = rgvLocal[0];
         rgvLocal[(cvertex + 1) * 2 - cvertex - 1] = rgvLocal[(cvertex + 1) * 2 - 1];
      }
   }

   if (ppfCross)
   {
      (*ppfCross)[cvertex] = vvertex[0].controlPoint;
   }
   if (pMiddlePoints)
   {
      (*pMiddlePoints)[cvertex] = (*pMiddlePoints)[0];
   }

   pcvertex = cvertex + 1;
   return rgvLocal;
}

// Get an approximation of the curve described by the control points of this ramp.
void Rubber::GetCentralCurve(vector<RenderVertex> &vv, const float _accuracy) const
{
   float accuracy;

   // as solid rubbers are rendered into the static buffer, always use maximum precision
   if (_accuracy != -1.f)
      accuracy = _accuracy; // used for hit shape calculation, always!
   else
   {
      if (m_d.m_staticRendering)
         accuracy = 10.f;
      else
         accuracy = (float)m_ptable->GetDetailLevel();

      accuracy = 4.0f*powf(10.0f, (10.0f - accuracy)*(float)(1.0 / 1.5)); // min = 4 (highest accuracy/detail level), max = 4 * 10^(10/1.5) = ~18.000.000 (lowest accuracy/detail level)
   }

   m_curve.GetRgVertex(vv, true, accuracy);
}

#pragma region Physics

// Ported at: VisualPinball.Engine/VPT/Rubber/RubberHitGenerator.cs

void Rubber::PhysicSetup(PhysicsEngine* physics, const bool isUI)
{
   if (!isUI && GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      return;

   ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> addedEdges;

   if (!isUI)
      GenerateMesh(6, true); //!! adapt hacky code in the function if changing the "6" here
   UpdateRubber(false, m_d.m_hitHeight);

   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();

   // add collision triangles and edges
   for (size_t i = 0; i < m_ringIndices.size(); i += 3)
   {
      Vertex3Ds rgv3D[3];
      // HitTriangle wants CCW vertices, but for rendering we have them in CW order
      const Vertex3D_NoTex2 *v = &m_vertices[m_ringIndices[i]];
      rgv3D[0] = uiSpace * Vertex3Ds(v->x, v->y, v->z);
      v = &m_vertices[m_ringIndices[i + 2]];
      rgv3D[1] = uiSpace * Vertex3Ds(v->x, v->y, v->z);
      v = &m_vertices[m_ringIndices[i + 1]];
      rgv3D[2] = uiSpace * Vertex3Ds(v->x, v->y, v->z);
      HitTriangle *ht = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
      if (ht->IsDegenerate())
         delete ht;
      else
         SetupHitObject(physics, ht, isUI);

      AddHitEdge(physics, addedEdges, m_ringIndices[i], m_ringIndices[i + 2], isUI);
      AddHitEdge(physics, addedEdges, m_ringIndices[i + 2], m_ringIndices[i + 1], isUI);
      AddHitEdge(physics, addedEdges, m_ringIndices[i + 1], m_ringIndices[i], isUI);
   }

   // add collision vertices
   if (!isUI)
      for (size_t i = 0; i < m_vertices.size(); ++i)
      {
         Vertex3Ds v = Vertex3Ds(m_vertices[i].x, m_vertices[i].y, m_vertices[i].z);
         SetupHitObject(physics, new HitPoint(this, v), isUI);
      }
}

void Rubber::PhysicRelease(PhysicsEngine* physics, const bool isUI)
{
   ReleaseHitObjects(isUI);
   if (!isUI)
      m_vhoCollidable.clear();
}

void Rubber::AddHitEdge(PhysicsEngine* physics, ankerl::unordered_dense::set<std::pair<unsigned, unsigned>> &addedEdges, const unsigned i, const unsigned j, const bool isUI)
{
   // create pair uniquely identifying the edge (i,j)
   const std::pair<unsigned, unsigned> p(std::min(i, j), std::max(i, j));
   if (!isUI && addedEdges.insert(p).second) // edge not yet added?
   {
      const Vertex3Ds v1(m_vertices[i].x, m_vertices[i].y, m_vertices[i].z);
      const Vertex3Ds v2(m_vertices[j].x, m_vertices[j].y, m_vertices[j].z);
      SetupHitObject(physics, new HitLine3D(this, v1, v2), isUI);
   }
}

void Rubber::SetupHitObject(PhysicsEngine* physics, HitObject *obj, const bool isUI)
{
   const Material *const mat = m_ptable->GetMaterial(m_d.m_szPhysicsMaterial);
   if (!m_d.m_overwritePhysics)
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
   // the rubber is of type ePrimitive for triggering the event in HitTriangle::Collide()
   obj->m_ObjType = ePrimitive;
   // hard coded threshold for now
   obj->m_threshold = 2.0f;
   obj->m_obj = (IFireEvents *)this;
   obj->m_fe = m_d.m_hitEvent;

   AddHitObject(physics, obj, isUI);

   if (!isUI)
      m_vhoCollidable.push_back(obj);	//remember hit components of primitive
}

#pragma endregion

// Ported at: VisualPinball.Engine/VPT/Rubber/RubberMeshGenerator.cs

void Rubber::GenerateMesh(const int _accuracy, const bool createHitShape) //!! hack, createHitShape==true needs adaption below if changing detail level for hitshape
{
   int accuracy = m_ptable->GetDetailLevel();
   if (accuracy < 5)
      accuracy = 6;
   else if (accuracy < 8)
      accuracy = 8;
   else
      accuracy = (int)((float)accuracy * 1.30000007152557373046875f); // see also below

   // as solid rubbers are rendered into the static buffer, always use maximum precision
   if (m_d.m_staticRendering)
      accuracy = (int)(10.f * 1.30000007152557373046875f); // see also above

   if (_accuracy != -1) // hit shapes and UI display have the same, static, precision
      accuracy = _accuracy;

   Vertex2D * middlePoints = nullptr;
   int splinePoints;
   const Vertex2D * const rgvLocal = GetSplineVertex(splinePoints, nullptr, &middlePoints, (_accuracy != -1) ? 4.0f*powf(10.0f, (10.0f - HIT_SHAPE_DETAIL_LEVEL)*(float)(1.0 / 1.5)) : -1.f);
   if (rgvLocal == nullptr)
   {
      m_numVertices = 0;
      m_numIndices = 0;
      m_vertices.clear();
      m_ringIndices.clear();
      return;
   }
   const int numRings = splinePoints - 1;
   const int numSegments = accuracy;
   m_numVertices = numRings*numSegments;
   m_numIndices = 6 * m_numVertices;//m_numVertices*2+2;

   m_vertices.resize(m_numVertices);
   m_ringIndices.resize(m_numIndices);
   const float height = m_d.m_hitHeight;

   Vertex3Ds prevB;
   const float invNR = 1.0f / (float)numRings;
   const float invNS = 1.0f / (float)numSegments;
   for (int i = 0, index = 0; i < numRings; i++)
   {
      const int i2 = (i == numRings - 1) ? 0 : i + 1;

      const Vertex3Ds tangent(middlePoints[i2].x - middlePoints[i].x, middlePoints[i2].y - middlePoints[i].y, 0.0f);

	  Vertex3Ds binorm;
	  Vertex3Ds normal;
	  if (i == 0)
      {
         const Vertex3Ds up(middlePoints[i2].x + middlePoints[i].x, middlePoints[i2].y + middlePoints[i].y, height*2.f);
         normal = Vertex3Ds(tangent.y * up.z, - tangent.x * up.z, tangent.x * up.y - tangent.y * up.x); // = CrossProduct(tangent, up)
         binorm = Vertex3Ds(tangent.y * normal.z, - tangent.x * normal.z, tangent.x * normal.y - tangent.y * normal.x); // = CrossProduct(tangent, normal)
      }
      else
      {
         normal = CrossProduct(prevB, tangent);
         binorm = CrossProduct(tangent, normal);
      }
      binorm.Normalize();
      normal.Normalize();
      prevB = binorm;
      const float u = (float)i * invNR;
      for (int j = 0; j < numSegments; j++, index++)
      {
         const float v = ((float)j + u) * invNS;
         Vertex3Ds tmp = GetRotatedAxis((float)j*(360.0f * invNS), tangent, normal) * ((float)m_d.m_thickness*0.5f);
         m_vertices[index].x = middlePoints[i].x + tmp.x;
         m_vertices[index].y = middlePoints[i].y + tmp.y;
         if (createHitShape && (j==0 || j==3)) //!! hack, adapt if changing detail level for hitshape
         {
             // for a hit shape create a more rectangle mesh and not a smooth one
             tmp.z *= 0.6f;
         }
         m_vertices[index].z = height + tmp.z;
         //texel
         m_vertices[index].tu = u;
         m_vertices[index].tv = v;
      }
   }

   // calculate faces
   for (int i = 0; i < numRings; i++)
   {
      for (int j = 0; j < numSegments; j++)
      {
         int quad[4];
         quad[0] = i*numSegments + j;

         if (j != numSegments - 1)
            quad[1] = i*numSegments + j + 1;
         else
            quad[1] = i*numSegments;

         if (i != numRings - 1)
         {
            quad[2] = (i + 1)*numSegments + j;
            if (j != numSegments - 1)
               quad[3] = (i + 1)*numSegments + j + 1;
            else
               quad[3] = (i + 1)*numSegments;
         }
         else
         {
            quad[2] = j;
            if (j != numSegments - 1)
               quad[3] = j + 1;
            else
               quad[3] = 0;
         }
         m_ringIndices[(i*numSegments + j) * 6    ] = quad[0];
         m_ringIndices[(i*numSegments + j) * 6 + 1] = quad[1];
         m_ringIndices[(i*numSegments + j) * 6 + 2] = quad[2];
         m_ringIndices[(i*numSegments + j) * 6 + 3] = quad[3];
         m_ringIndices[(i*numSegments + j) * 6 + 4] = quad[2];
         m_ringIndices[(i*numSegments + j) * 6 + 5] = quad[1];
      }
   }

   ComputeNormals(m_vertices.data(), m_numVertices, m_ringIndices.data(), m_numIndices);

   float maxx = -FLT_MAX;
   float minx = FLT_MAX;
   float maxy = -FLT_MAX;
   float miny = FLT_MAX;
   float maxz = -FLT_MAX;
   float minz = FLT_MAX;
   for (int i = 0; i < m_numVertices; i++)
   {
      if (maxx < m_vertices[i].x) maxx = m_vertices[i].x;
      if (minx > m_vertices[i].x) minx = m_vertices[i].x;
      if (maxy < m_vertices[i].y) maxy = m_vertices[i].y;
      if (miny > m_vertices[i].y) miny = m_vertices[i].y;
      if (maxz < m_vertices[i].z) maxz = m_vertices[i].z;
      if (minz > m_vertices[i].z) minz = m_vertices[i].z;
   }
   m_middlePoint.x = (maxx + minx)*0.5f;
   m_middlePoint.y = (maxy + miny)*0.5f;
   m_middlePoint.z = (maxz + minz)*0.5f;

   // not necessary to reorder
   /*WORD* const tmp = reorderForsyth(m_ringIndices, m_numVertices);
   if (tmp != nullptr)
   {
   memcpy(m_ringIndices.data(), tmp, m_ringIndices.size()*sizeof(WORD));
   delete[] tmp;
   }*/

   delete[] rgvLocal;
   delete[] middlePoints;
}

void Rubber::UpdateRubber(const bool updateVB, const float height)
{
   const Matrix3D fullMatrix = (Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotZ))
                              * Matrix3D::MatrixRotateY(ANGTORAD(m_d.m_rotY)))
                              * Matrix3D::MatrixRotateX(ANGTORAD(m_d.m_rotX));
   const Matrix3D vertMatrix = (Matrix3D::MatrixTranslate(-m_middlePoint.x, -m_middlePoint.y, -m_middlePoint.z)
                              * fullMatrix)
                              * Matrix3D::MatrixTranslate(m_middlePoint.x, m_middlePoint.y, height);

   Vertex3D_NoTex2 *buf;
   if (updateVB)
      m_meshBuffer->m_vb->Lock(buf);
   else
      buf = m_vertices.data();

   for (int i = 0; i < m_numVertices; i++)
   {
      Vertex3Ds vert = vertMatrix * Vertex3Ds{m_vertices[i].x, m_vertices[i].y, m_vertices[i].z};
      buf[i].x = vert.x;
      buf[i].y = vert.y;
      buf[i].z = vert.z;

      vert = Vertex3Ds(m_vertices[i].nx, m_vertices[i].ny, m_vertices[i].nz);
      vert = fullMatrix.MultiplyVectorNoTranslate(vert);
      buf[i].nx = vert.x;
      buf[i].ny = vert.y;
      buf[i].nz = vert.z;
      buf[i].tu = m_vertices[i].tu;
      buf[i].tv = m_vertices[i].tv;
   }

   if (updateVB)
   {
      m_meshBuffer->m_vb->Unlock();
      m_dynamicVertexBufferRegenerate = false;
   }
}
