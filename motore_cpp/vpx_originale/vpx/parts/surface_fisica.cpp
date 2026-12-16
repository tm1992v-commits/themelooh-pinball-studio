// license:GPLv3+
// Pinball Editor 2D (PE2D) / TheMelooh Pinball Studio - EXTRACT of VUPIICS src/parts/surface.cpp (GPLv3+, Copyright (C)
// TheMelooh / original Visual Pinball X developers): ONLY the physics of the wall (Surface::PhysicSetup, PhysicRelease,
// SetupHitObject, AddLine), copied UNCHANGED from line 166 to line 334 of that file (with their «Ported at» comment).
// The rest of surface.cpp (editor, rendering, COM script interface) is not used; the part fields come from our
// stand-in collegamenti/parts/surface.h. PE2D lines: only this comment and the includes.
#include "core/stdafx.h"
#include "parts/surface.h"
#include "physics/collideex.h"

// Ported at: VisualPinball.Engine/VPT/Surface/SurfaceHitGenerator.cs

void Surface::PhysicSetup(PhysicsEngine* physics, const bool isUI)
{
   if (!isUI && GetReferenceSpace() != PartGroupData::SpaceReference::Playfield)
      return;

   vector<RenderVertex> vvertex;
   m_curve.GetRgVertex(vvertex);

   // The generated colliders are one sided (line segments collide on their normal side,
   // the top face from above, the bottom one from below), so they expect the canonical
   // winding, otherwise the wall becomes a trap that lets balls in without letting them out.
   const bool reversedWinding = NormalizeWindingOrder(vvertex);

   const int count = (int)vvertex.size();
   Vertex3Ds * const rgv3Dt = new Vertex3Ds[count];
   Vertex3Ds *const rgv3Db = (m_d.m_isBottomSolid || isUI) ? new Vertex3Ds[count] : nullptr;

   const float bottom = m_d.m_heightbottom;
   const float top = m_d.m_heighttop;

   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();

   for (int i = 0; i < count; ++i)
   {
      const RenderVertex * const pv1 = &vvertex[i];

      rgv3Dt[i] = uiSpace * Vertex3Ds(pv1->x, pv1->y, top);

      if (m_d.m_isBottomSolid || isUI)
         rgv3Db[count - 1 - i] = uiSpace * Vertex3Ds(pv1->x, pv1->y, bottom);

      const RenderVertex &pv2 = vvertex[(i + 1) % count];
      const RenderVertex &pv3 = vvertex[(i + 2) % count];

      AddLine(physics, pv2, pv3, isUI, reversedWinding);
   }

   Hit3DPoly *const ph3dpolyt = new Hit3DPoly(this, rgv3Dt, count);
   SetupHitObject(physics, ph3dpolyt, isUI);

   if (m_d.m_isBottomSolid || isUI)
   {
      Hit3DPoly *const ph3dpolyb = new Hit3DPoly(this, rgv3Db, count);
      SetupHitObject(physics, ph3dpolyb, isUI);
   }
}

void Surface::PhysicRelease(PhysicsEngine* physics, const bool isUI)
{
   ReleaseHitObjects(isUI);
   if (!isUI)
   {
      m_vlinesling.clear();
      m_vhoDrop.clear();
      m_vhoCollidable.clear();
   }
}

void Surface::SetupHitObject(PhysicsEngine* physics, HitObject * const obj, const bool isUI)
{
   const Material * const mat = m_ptable->GetMaterial(m_d.m_szPhysicsMaterial);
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

   if (m_d.m_hitEvent)
   {
      obj->m_obj = (IFireEvents*)this;
      obj->m_fe = true;
      obj->m_threshold = m_d.m_threshold;
   }

   AddHitObject(physics, obj, isUI);
   if (!isUI)
   {
      m_vhoCollidable.push_back(obj); //remember hit components of wall
      if (m_d.m_droppable)
         m_vhoDrop.push_back(obj);
   }
}

// Ported at: VisualPinball.Engine/VPT/Surface/SurfaceHitGenerator.cs

void Surface::AddLine(PhysicsEngine *physics, const RenderVertex &pv1, const RenderVertex &pv2, const bool isUI, const bool bothDirections)
{
   const float bottom = m_d.m_heightbottom;
   const float top = m_d.m_heighttop;

   // The UI quadtree is a single quadtree in the playfield space: UI colliders bake the part's reference space transform
   const Matrix3D uiSpace = isUI ? m_ptable->GetSceneLayout().GetSpaceToPlayfieldTransform(GetReferenceSpace()).m_transform : Matrix3D::MatrixIdentity();

   const auto addLineSeg = [&](const RenderVertex &pa, const RenderVertex &pb, const bool slingMesh) -> LineSegSlingshot *
   {
      const Vertex3Ds sa = uiSpace * Vertex3Ds(pa.x, pa.y, bottom);
      const Vertex3Ds sb = uiSpace * Vertex3Ds(pb.x, pb.y, bottom);
      const float sTop = (uiSpace * Vertex3Ds(pa.x, pa.y, top)).z;
      LineSeg *plineseg;
      LineSegSlingshot *plinesling = nullptr;
      if (!pv1.slingshot)
      {
         plineseg = new LineSeg(this, Vertex2D(sa.x, sa.y), Vertex2D(sb.x, sb.y), sa.z, sTop);
      }
      else
      {
         plinesling = new LineSegSlingshot(this, Vertex2D(sa.x, sa.y), Vertex2D(sb.x, sb.y), sa.z, sTop);
         plineseg = (LineSeg *)plinesling;

         plinesling->m_force = m_d.m_slingshotforce;

         if (slingMesh && !isUI)
            m_vlinesling.push_back(plinesling);
      }

      SetupHitObject(physics, plineseg, isUI);

      if (pv1.slingshot) // slingshots always have hit events
      {
         plineseg->m_obj = (IFireEvents *)this;
         plineseg->m_fe = true;
         plineseg->m_threshold = m_d.m_threshold;
      }
      return plinesling;
   };

   if (!bothDirections)
      addLineSeg(pv1, pv2, true);
   else
   {
      // Backward compatibility: tables with a reversed (clockwise) outline relied on the
      // one-sided colliders facing inward (e.g. a wall keeping the ball inside, see #4149),
      // so collide both ways. The authored direction keeps the slingshot mesh, and the
      // canonical segment animates it on its hits
      LineSegSlingshot *const canonical = addLineSeg(pv1, pv2, false);
      LineSegSlingshot *const authored = addLineSeg(pv2, pv1, true);
      if (canonical)
         canonical->m_animatedSegment = authored;
   }

   // add lower edge as a line
   if (!isUI && m_d.m_heightbottom != 0.f)
      SetupHitObject(physics, new HitLine3D(this, Vertex3Ds(pv1.x, pv1.y, bottom), Vertex3Ds(pv2.x, pv2.y, bottom)), isUI);

   // add upper edge as a line
   if (!isUI)
      SetupHitObject(physics, new HitLine3D(this, Vertex3Ds(pv1.x, pv1.y, top), Vertex3Ds(pv2.x, pv2.y, top)), isUI);

   // create vertical joint between the two line segments
   SetupHitObject(physics, new HitLineZ(this, pv1, bottom, top), isUI);

   // add upper and lower end points of line
   if (!isUI && m_d.m_heightbottom != 0.f)
      SetupHitObject(physics, new HitPoint(this, pv1.x, pv1.y, bottom), isUI);
   if (!isUI)
      SetupHitObject(physics, new HitPoint(this, pv1.x, pv1.y, top), isUI);
}
