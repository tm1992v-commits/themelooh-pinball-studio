// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of VUPIICS src/parts/ramp.cpp (GPLv3+, Copyright (C)
// TheMelooh / original Visual Pinball X developers): ONLY the physics of the ramp and the functions that compute its
// outline vertices, copied UNCHANGED from that file, with their «Ported at» comments:
//   lines 165-172  Ramp::AssignHeightToControlPoint
//   lines 174-347  Ramp::GetRampVertex   (with its porting note and comment block)
//   lines 349-388  Ramp::GetSurfaceHeight
//   lines 393-763  the Physics region: Ramp::PhysicSetup, PhysicRelease, CheckJoint, AddJoint, AddJoint2D,
//                  AddWallLineSeg, AddWallQuad, SetupHitObject
//   lines 944-953  Ramp::IsHabitrail
// The rest of ramp.cpp (COM script interface, editor, rendering, meshes, file save/load) is not used. The part
// fields come from our stand-in collegamenti/parts/ramp.h, which also carries Ramp::GetCentralCurve copied unchanged
// from VUPIICS src/parts/ramp.h (the physics asks for it with an explicit accuracy).
// TPS lines: only this comment and the includes.
#include "core/stdafx.h"
#include "parts/ramp.h"
#include "physics/collideex.h"
#include "physics/PhysicsEngine.h"

void Ramp::AssignHeightToControlPoint(const RenderVertex3D &v, const float height) const
{
   for (size_t i = 0; i < m_curve.GetPoints().size(); i++)
   {
      if (m_curve.GetPoints()[i]->GetX() == v.x && m_curve.GetPoints()[i]->GetY() == v.y)
         m_curve.GetPoints()[i]->SetCalcHeight(height);
   }
}

// Ported at: VisualPinball.Engine/VPT/Ramp/RampMeshGenerator.cs

/*
 * Compute the vertices and additional information for the ramp shape.
 *
 * Output:
 *  pcvertex     - number of vertices for the central curve
 *  return value - size 2*cvertex, vertices forming the 2D outline of the ramp
 *                 order: first forward along right side of ramp, then backward along the left side
 *  ppheight     - size cvertex, height of the ramp at the i-th vertex
 *  ppfCross     - size cvertex, true if i-th vertex corresponds to a control point
 *  ppratio      - how far along the ramp length the i-th vertex is, 1=start=bottom, 0=end=top (??)
 */
Vertex2D *Ramp::GetRampVertex(
   int &pcvertex, float **const ppheight, bool **const ppfCross, float **const ppratio, Vertex2D **const pMiddlePoints, const float _accuracy, const bool inc_width) const
{
   vector<RenderVertex3D> vvertex;
   GetCentralCurve(vvertex, _accuracy);
   // vvertex are the 2D vertices forming the central curve of the ramp as seen from above

   const int cvertex = (int)vvertex.size();
   pcvertex = cvertex;
   Vertex2D * const rgvLocal = new Vertex2D[cvertex * 2];

   if (ppheight)
   {
      *ppheight = new float[cvertex];
   }
   if (ppfCross)
   {
      *ppfCross = new bool[cvertex];
   }
   if (ppratio)
   {
      *ppratio = new float[cvertex];
   }
   if (pMiddlePoints)
   {
      *pMiddlePoints = new Vertex2D[cvertex];
   }

   // Compute an approximation to the length of the central curve
   // by adding up the lengths of the line segments.
   float totallength = 0;
   const float bottomHeight = m_d.m_heightbottom;
   const float topHeight = m_d.m_heighttop;

   for (int i = 0; i < (cvertex - 1); i++)
   {
      const RenderVertex3D & v1 = vvertex[i];
      const RenderVertex3D & v2 = vvertex[i + 1];

      const float dx = v1.x - v2.x;
      const float dy = v1.y - v2.y;
      const float length = sqrtf(dx*dx + dy*dy);

      totallength += length;
   }

   float currentlength = 0;
   for (int i = 0; i < cvertex; i++)
   {
      // clamp next and prev as ramps do not loop
      const RenderVertex3D & vprev = vvertex[(i > 0) ? i - 1 : i];
      const RenderVertex3D & vnext = vvertex[(i < (cvertex - 1)) ? i + 1 : i];
      const RenderVertex3D & vmiddle = vvertex[i];

      if (ppfCross)
         (*ppfCross)[i] = vmiddle.controlPoint;

      Vertex2D vnormal;
      {
         // Get normal at this point
         // Notice that these values equal the ones in the line
         // equation and could probably be substituted by them.
         Vertex2D v1normal(vprev.y - vmiddle.y, vmiddle.x - vprev.x);   // vector vmiddle-vprev rotated RIGHT
         Vertex2D v2normal(vmiddle.y - vnext.y, vnext.x - vmiddle.x);   // vector vnext-vmiddle rotated RIGHT

         // special handling for beginning and end of the ramp, as ramps do not loop
         if (i == (cvertex - 1))
         {
            v1normal.Normalize();
            vnormal = v1normal;
         }
         else if (i == 0)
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

      // Update current length along the ramp.
      {
         const float dx = vprev.x - vmiddle.x;
         const float dy = vprev.y - vmiddle.y;
         const float length = sqrtf(dx*dx + dy*dy);

         currentlength += length;
      }

      const float percentage = (totallength != 0.f) ? currentlength / totallength : 0.f;
      float widthcur = percentage * (m_d.m_widthtop - m_d.m_widthbottom) + m_d.m_widthbottom;
      if (ppheight)
      {
         (*ppheight)[i] = vmiddle.z + percentage * (topHeight - bottomHeight) + bottomHeight;
      }

      AssignHeightToControlPoint(vvertex[i], vmiddle.z + percentage * (topHeight - bottomHeight) + bottomHeight);
      if (ppratio)
      {
         (*ppratio)[i] = 1.0f - percentage;
      }
      // only change the width if we want to create vertices for rendering or for the editor
      // the collision engine uses flat type ramps
      if (IsHabitrail() && m_d.m_type != RampType1Wire)
      {
         widthcur = m_d.m_wireDistanceX;
         if (inc_width)
            widthcur += 20.0f;
      }
      else if (m_d.m_type == RampType1Wire)
      {
         widthcur = m_d.m_wireDiameter;
      }

      if (pMiddlePoints)
      {
         (*pMiddlePoints)[i] = Vertex2D(vmiddle.x, vmiddle.y) + vnormal;
      }
      rgvLocal[i                  ] = Vertex2D(vmiddle.x, vmiddle.y) + (widthcur*0.5f) * vnormal;
      rgvLocal[cvertex * 2 - i - 1] = Vertex2D(vmiddle.x, vmiddle.y) - (widthcur*0.5f) * vnormal;
   }

   return rgvLocal;
}

// Ported at: VisualPinball.Engine/VPT/Ramp/Ramp.cs

float Ramp::GetSurfaceHeight(float x, float y) const
{
   vector<RenderVertex3D> vvertex;
   GetCentralCurve(vvertex);

   int iSeg;
   Vertex2D vOut;
   ClosestPointOnPolygon(vvertex, Vertex2D(x, y), vOut, iSeg, false);

   if (iSeg == -1)
      return 0.0f; // Object is not on ramp path

   // Go through vertices (including iSeg itself) counting control points until iSeg
   float totallength = 0.f;
   float startlength = 0.f;

   const int cvertex = (int)vvertex.size();
   for (int i2 = 1; i2 < cvertex; i2++)
   {
      const float dx = vvertex[i2].x - vvertex[i2 - 1].x;
      const float dy = vvertex[i2].y - vvertex[i2 - 1].y;
      const float len = sqrtf(dx*dx + dy*dy);
      if (i2 <= iSeg)
         startlength += len;

      totallength += len;
   }

   const float dx = vOut.x - vvertex[iSeg].x;
   const float dy = vOut.y - vvertex[iSeg].y;
   const float len = sqrtf(dx*dx + dy*dy);
   startlength += len; // Add the distance the object is between the two closest polyline segments.  Matters mostly for straight edges. Z does not respect that yet!

   const float topHeight = m_d.m_heighttop;
   const float bottomHeight = m_d.m_heightbottom;

   return vvertex[iSeg].z + ((totallength != 0.f) ? startlength / totallength : 0.f) * (topHeight - bottomHeight) + bottomHeight;
}

// Ported at: VisualPinball.Engine/VPT/Ramp/RampHitGenerator.cs

void Ramp::PhysicSetup(PhysicsEngine* physics, const bool isUI)
{
   if (!isUI && GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      return;

   float wallheightright, wallheightleft;
   if (m_d.m_type == RampTypeFlat)
   {
      wallheightright = m_d.m_rightwallheight;
      wallheightleft = m_d.m_leftwallheight;
   }
   else if (m_d.m_type == RampType1Wire) //add check for 1 wire
   {
      // backwards compatible physics
      wallheightright = 31.0f;
      wallheightleft = 31.0f;
   }
   else if (m_d.m_type == RampType2Wire)
   {
      // backwards compatible physics
      wallheightright = 31.0f;
      wallheightleft = 31.0f;
   }
   else if (m_d.m_type == RampType4Wire)
   {
      wallheightright = 62.0f;
      wallheightleft = 62.0f;
   }
   else if (m_d.m_type == RampType3WireRight)
   {
      wallheightright = 62.0f;
      wallheightleft = (float)(6 + 12.5);
   }
   else if (m_d.m_type == RampType3WireLeft)
   {
      wallheightright = (float)(6 + 12.5);
      wallheightleft = 62.0f;
   }
   else
   {
      ShowError("Unknown Ramp type");
      return;
   }

   // The 10.9 physics profile builds the walls as exact sloped quads (see AddWallQuad) instead of
   // the legacy rectangle approximation which leaks the ball on steep ramp sections (see below)
   const bool profile109 = physics->GetPhysicProfile() == PhysicProfile::V10_9;

   float *rgheight1;
   int cvertex;
   const Vertex2D *const rgvLocal = GetRampVertex(cvertex, &rgheight1, nullptr, nullptr, nullptr, HIT_SHAPE_DETAIL_LEVEL, true);

   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();

   // Add line segments for right ramp wall.
   if (wallheightright > 0.f)
   {
      if (profile109)
      {
         Vertex3Ds prevNormal(0.f, 0.f, 0.f); // zero: no previous quad, the first start edge is exposed
         for (int i = 0; i < (cvertex - 1); i++)
            prevNormal = AddWallQuad(physics, rgvLocal[i], rgheight1[i], rgvLocal[i + 1], rgheight1[i + 1], wallheightright, prevNormal, i == 0, i == (cvertex - 2), isUI);
      }
      else
         for (int i = 0; i < (cvertex - 1); i++)
         {
            const Vertex2D &pv2 = rgvLocal[i];
            const Vertex2D &pv3 = rgvLocal[i + 1];

            AddWallLineSeg(physics, pv2, pv3, (i > 0), rgheight1[i], rgheight1[i + 1], wallheightright, isUI);
            AddWallLineSeg(physics, pv3, pv2, (i < (cvertex - 2)), rgheight1[i], rgheight1[i + 1], wallheightright, isUI);

            // add joints at start and end of right wall
            if (i == 0)
               AddJoint2D(physics, pv2, rgheight1[0], rgheight1[0] + wallheightright, isUI);
            if (i == cvertex - 2)
               AddJoint2D(physics, pv3, rgheight1[cvertex - 1], rgheight1[cvertex - 1] + wallheightright, isUI);
         }
   }

   // Add line segments for left ramp wall.
   if (wallheightleft > 0.f)
   {
      if (profile109)
      {
         Vertex3Ds prevNormal(0.f, 0.f, 0.f);
         for (int i = 0; i < (cvertex - 1); i++)
            prevNormal = AddWallQuad(physics, rgvLocal[cvertex + i], rgheight1[cvertex - i - 1], rgvLocal[cvertex + i + 1], rgheight1[cvertex - i - 2], wallheightleft, prevNormal, i == 0,
               i == (cvertex - 2), isUI);
      }
      else
         for (int i = 0; i < (cvertex - 1); i++)
         {
            const Vertex2D &pv2 = rgvLocal[cvertex + i];
            const Vertex2D &pv3 = rgvLocal[cvertex + i + 1];

            AddWallLineSeg(physics, pv2, pv3, (i > 0), rgheight1[cvertex - i - 2], rgheight1[cvertex - i - 1], wallheightleft, isUI);
            AddWallLineSeg(physics, pv3, pv2, (i < (cvertex - 2)), rgheight1[cvertex - i - 2], rgheight1[cvertex - i - 1], wallheightleft, isUI);

            // add joints at start and end of left wall
            if (i == 0)
               AddJoint2D(physics, pv2, rgheight1[cvertex - 1], rgheight1[cvertex - 1] + wallheightleft, isUI);
            if (i == cvertex - 2)
               AddJoint2D(physics, pv3, rgheight1[0], rgheight1[0] + wallheightleft, isUI);
         }
   }

   // Add hit triangles for the ramp floor.
   {
      const HitTriangle *ph3dpolyOld = nullptr;
      const Vertex2D *pv3, *pv4;

      for (int i = 0; i < (cvertex - 1); i++)
      {
         /*
         * Layout of one ramp quad seen from above, ramp direction is bottom to top:
         *
         *    3 - - 4
         *    | \   |
         *    |   \ |
         *    2 - - 1
         */
         const Vertex2D *pv1, *pv2;
         pv1 = &rgvLocal[i]; // i-th right
         pv2 = &rgvLocal[cvertex * 2 - i - 1]; // i-th left
         pv3 = &rgvLocal[cvertex * 2 - i - 2]; // (i+1)-th left
         pv4 = &rgvLocal[i + 1]; // (i+1)-th right

         {
            // left ramp floor triangle, CCW order
            const Vertex3Ds rgv3D[3]
               = { uiSpace * Vertex3Ds(pv2->x, pv2->y, rgheight1[i]), uiSpace * Vertex3Ds(pv1->x, pv1->y, rgheight1[i]), uiSpace * Vertex3Ds(pv3->x, pv3->y, rgheight1[i + 1]) };

            // add joint for left edge
            AddJoint(physics, rgv3D[0], rgv3D[2], isUI);

            HitTriangle *const ph3dpoly = new HitTriangle(this, rgv3D, physics->GetPhysicProfile()); //!! this is not efficient at all, use native triangle-soup directly somehow

            if (ph3dpoly->IsDegenerate()) // degenerate triangles happen if width is 0 at some point
            {
               delete ph3dpoly;
               ph3dpolyOld = nullptr;
            }
            else
            {
               SetupHitObject(physics, ph3dpoly, isUI);

               // Add joint between this tri and the previous (or joint for starting edge of ramp for the first tri, or after a degenrate)
               CheckJoint(physics, ph3dpolyOld, ph3dpoly, isUI);
               ph3dpolyOld = ph3dpoly;
            }
         }

         {
            // right ramp floor triangle, CCW order
            const Vertex3Ds rgv3D[3]
               = { uiSpace * Vertex3Ds(pv3->x, pv3->y, rgheight1[i + 1]), uiSpace * Vertex3Ds(pv1->x, pv1->y, rgheight1[i]), uiSpace * Vertex3Ds(pv4->x, pv4->y, rgheight1[i + 1]) };

            // add joint for right edge
            AddJoint(physics, rgv3D[1], rgv3D[2], isUI);

            HitTriangle *const ph3dpoly = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
            if (ph3dpoly->IsDegenerate())
            {
               delete ph3dpoly;
               ph3dpolyOld = nullptr;
            }
            else
            {
               SetupHitObject(physics, ph3dpoly, isUI);

               CheckJoint(physics, ph3dpolyOld, ph3dpoly, isUI);
               ph3dpolyOld = ph3dpoly;
            }
         }
      }

      if (cvertex >= 2)
      {
         // add joint for final edge of ramp
         const Vertex3Ds v1 = uiSpace * Vertex3Ds(pv4->x, pv4->y, rgheight1[cvertex - 1]);
         const Vertex3Ds v2 = uiSpace * Vertex3Ds(pv3->x, pv3->y, rgheight1[cvertex - 1]);
         AddJoint(physics, v1, v2, isUI);
      }
   }

   // add outside bottom,
   // joints at the intersections are not needed since the inner surface has them
   // this surface is identical... except for the direction of the normal face.
   // hence the joints protect both surface edges from having a fall through

   for (int i = 0; i < (cvertex - 1); i++)
   {
      // see sketch above
      const Vertex2D &pv1 = rgvLocal[i];
      const Vertex2D &pv2 = rgvLocal[cvertex * 2 - i - 1];
      const Vertex2D &pv3 = rgvLocal[cvertex * 2 - i - 2];
      const Vertex2D &pv4 = rgvLocal[i + 1];

      {
         // left ramp triangle, order CW
         const Vertex3Ds rgv3D[3] = { uiSpace * Vertex3Ds(pv1.x, pv1.y, rgheight1[i]), uiSpace * Vertex3Ds(pv2.x, pv2.y, rgheight1[i]), uiSpace * Vertex3Ds(pv3.x, pv3.y, rgheight1[i + 1]) };

         HitTriangle *const ph3dpoly = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
         if (ph3dpoly->IsDegenerate())
         {
            delete ph3dpoly;
         }
         else
         {
            SetupHitObject(physics, ph3dpoly, isUI);
         }
      }
      {
         // right ramp triangle, order CW
         const Vertex3Ds rgv3D[3]
            = { uiSpace * Vertex3Ds(pv3.x, pv3.y, rgheight1[i + 1]), uiSpace * Vertex3Ds(pv4.x, pv4.y, rgheight1[i + 1]), uiSpace * Vertex3Ds(pv1.x, pv1.y, rgheight1[i]) };

         HitTriangle *const ph3dpoly = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
         if (ph3dpoly->IsDegenerate())
         {
            delete ph3dpoly;
         }
         else
         {
            SetupHitObject(physics, ph3dpoly, isUI);
         }
      }
   }

   delete[] rgheight1;
   delete[] rgvLocal;
}

void Ramp::PhysicRelease(PhysicsEngine* physics, const bool isUI)
{
   ReleaseHitObjects(isUI);
   if (!isUI)
      m_vhoCollidable.clear();
}

void Ramp::CheckJoint(PhysicsEngine *physics, const HitTriangle *const ph3d1, const HitTriangle *const ph3d2, const bool isUI)
{
   if (ph3d1) // may be null in case of degenerate triangles
   {
      const Vertex3Ds vjointnormal = CrossProduct(ph3d1->m_normal, ph3d2->m_normal);
      if (vjointnormal.LengthSquared() < 1e-8f)
         return;  // coplanar triangles need no joints
   }

   // By convention of the calling function, points 1 [0] and 2 [1] of the second polygon will
   // be the common-edge points
   AddJoint(physics, ph3d2->m_rgv[0], ph3d2->m_rgv[1], isUI);
}

void Ramp::AddJoint(PhysicsEngine* physics, const Vertex3Ds& v1, const Vertex3Ds& v2, const bool isUI)
{
   SetupHitObject(physics, new HitLine3D(this, v1, v2), isUI);
}

void Ramp::AddJoint2D(PhysicsEngine* physics, const Vertex2D& p, const float zlow, const float zhigh, const bool isUI)
{
   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Vertex3Ds low = (isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity()) * Vertex3Ds(p.x, p.y, zlow);
   const Vertex3Ds high = (isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity()) * Vertex3Ds(p.x, p.y, zhigh);
   SetupHitObject(physics, new HitLineZ(this, Vertex2D(low.x, low.y), low.z, high.z), isUI);
}

void Ramp::AddWallLineSeg(PhysicsEngine* physics, const Vertex2D &pv1, const Vertex2D &pv2, const bool pv3_exists, const float height1, const float height2, const float wallheight, const bool isUI)
{
   //!! Hit-walls are still done via 2D line segments with only a single lower and upper border, so the wall will always reach below and above the actual ramp -between- two points of the ramp
   // (kept for the 10.8 physics profile; the 10.9 profile builds the exact sloped wall in AddWallQuad instead)

   // Thus, subdivide until at some point the approximation error is 'subtle' enough so that one will usually not notice (i.e. dependent on ball size)
   if (height2-height1 > (float)(2.0*PHYS_SKIN)) //!! use ballsize
   {
      AddWallLineSeg(physics, pv1, (pv1+pv2)*0.5f, pv3_exists, height1, (height1+height2)*0.5f, wallheight, isUI);
      AddWallLineSeg(physics, (pv1+pv2)*0.5f, pv2, true,       (height1+height2)*0.5f, height2, wallheight, isUI);
   }
   else
   {
      // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
      const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();
      const Vertex3Ds p1 = uiSpace * Vertex3Ds(pv1.x, pv1.y, height1);
      const Vertex3Ds p2 = uiSpace * Vertex3Ds(pv2.x, pv2.y, height1);
      const Vertex3Ds pTop = uiSpace * Vertex3Ds(pv1.x, pv1.y, height2 + wallheight);
      LineSeg *const plineseg = new LineSeg(this, Vertex2D(p1.x, p1.y), Vertex2D(p2.x, p2.y), p1.z, pTop.z);

      SetupHitObject(physics, plineseg, isUI);

      if (pv3_exists)
         AddJoint2D(physics, pv1, height1, height2+wallheight, isUI);
   }
}

// 10.9 physics profile: the wall between two consecutive ramp outline points is an exact sloped quad
// (its bottom edge is the ramp edge itself), instead of the LineSeg rectangle approximation whose
// subdivided height windows could be swapped to the wrong segment end on one direction, leaving dead
// zones where the ball escaped through the wall on steep sections. Returns the quad's face normal for
// the caller's seam test (a zero normal marks a degenerate quad, treated as a gap in the wall strip).
Vertex3Ds Ramp::AddWallQuad(PhysicsEngine *physics, const Vertex2D &pv1, const float height1, const Vertex2D &pv2, const float height2, const float wallheight, const Vertex3Ds &prevNormal,
   const bool addStartJoint, const bool addEndJoint, const bool isUI)
{
   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();
   const Vertex3Ds quad[4] = { uiSpace * Vertex3Ds(pv1.x, pv1.y, height1), // bottom edge at pv1
      uiSpace * Vertex3Ds(pv2.x, pv2.y, height2), // bottom edge at pv2
      uiSpace * Vertex3Ds(pv2.x, pv2.y, height2 + wallheight), // top edge at pv2
      uiSpace * Vertex3Ds(pv1.x, pv1.y, height1 + wallheight) }; // top edge at pv1

   // HitTriangle is single-sided: emit the quad twice, once per winding
   static const unsigned int quadTris[4][3] = { { 0, 1, 2 }, { 0, 2, 3 }, { 0, 2, 1 }, { 0, 3, 2 } };
   Vertex3Ds normal(0.f, 0.f, 0.f);
   for (const unsigned int (&tri)[3] : quadTris)
   {
      const Vertex3Ds rgv3D[3] = { quad[tri[0]], quad[tri[1]], quad[tri[2]] };
      HitTriangle *const ph3dpoly = new HitTriangle(this, rgv3D, physics->GetPhysicProfile());
      if (ph3dpoly->IsDegenerate())
         delete ph3dpoly;
      else
      {
         normal = ph3dpoly->m_normal;
         SetupHitObject(physics, ph3dpoly, isUI);
      }
   }

   if (normal.IsZero())
      return normal; // degenerate quad (zero-length edge): the next quad's start edge is exposed

   AddJoint(physics, quad[3], quad[2], isUI); // the top edge is always exposed

   // The start vertical edge is exposed at the strip start, after a degenerate gap, or when the
   // previous quad forms a crease (the floor uses the same coplanarity test in CheckJoint)
   if (addStartJoint || prevNormal.IsZero() || CrossProduct(prevNormal, normal).LengthSquared() >= 1e-8f)
      AddJoint(physics, quad[0], quad[3], isUI);
   if (addEndJoint)
      AddJoint(physics, quad[1], quad[2], isUI);

   return normal;
}

void Ramp::SetupHitObject(PhysicsEngine* physics, HitObject *obj, const bool isUI)
{
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szPhysicsMaterial);
   if (!m_d.m_overwritePhysics)
   {
      obj->m_elasticity = mat->m_fElasticity;
      obj->SetFriction(mat->m_fFriction);
      obj->m_scatter = ANGTORAD(mat->m_fScatterAngle);
   }
   else
   {
      obj->m_elasticity = m_d.m_elasticity;
      obj->SetFriction(m_d.m_friction);
      obj->m_scatter = ANGTORAD(m_d.m_scatter);
   }

   obj->m_threshold = m_d.m_threshold;
   // the ramp is of type ePrimitive for triggering the event in HitTriangle::Collide()
   obj->m_ObjType = ePrimitive;
   obj->m_enabled = isUI ? true : m_d.m_collidable;
   obj->m_obj = (IFireEvents*)this;
   obj->m_fe = m_d.m_hitEvent;

   AddHitObject(physics, obj, isUI);
   if (!isUI)
      m_vhoCollidable.push_back(obj); //remember hit components of primitive
}

// Ported at: VisualPinball.Engine/VPT/Ramp/RampHitGenerator.cs

bool Ramp::IsHabitrail() const
{
   return m_d.m_type == RampType4Wire
       || m_d.m_type == RampType1Wire
       || m_d.m_type == RampType2Wire
       || m_d.m_type == RampType3WireLeft
       || m_d.m_type == RampType3WireRight;
}
