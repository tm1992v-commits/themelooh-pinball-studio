// license:GPLv3+

// Pinball Editor 2D (PE2D) - EXTRACT of VPX src/parts/kicker.cpp (master aa9cd017b, GPLv3+, Copyright (C) The Visual
// Pinball X developers): ONLY the physics of the kicker hit circle (KickerHitCircle::HitTest, DoChangeBallVelocity,
// DoCollide), copied unchanged from the line below on. The rest of kicker.cpp (editor, rendering, COM script interface)
// is not used; the part fields come from our stand-in collegamenti/parts/kicker.h. PE2D lines: only these comments and
// the includes.
#include "core/stdafx.h"
#include "parts/kicker.h"
#include "meshes/kickerHitMesh.h"
#include "physics/PhysicsEngine.h"

float KickerHitCircle::HitTest(const BallS& ball, const float dtime, CollisionEvent& coll) const
{
   return HitTestBasicRadius(ball, dtime, coll, false, false, false); //any face, not-lateral, non-rigid
}

// Ported at: VisualPinball.Unity/VisualPinball.Unity/VPT/Kicker/KickerCollider.cs

void KickerHitCircle::DoChangeBallVelocity(HitBall *const pball, const Vertex3Ds &hitnormal) const
{
    float minDist_sqr = FLT_MAX;
    unsigned int idx = ~0u;
    for (size_t t = 0; t < m_pkicker->m_hitMesh.size(); t++)
    {
        // find the right normal by calculating the distance from current ball position to vertex of the kicker mesh               
        const float length_sqr = (pball->m_d.m_pos - m_pkicker->m_hitMesh[t]).LengthSquared();
        if (length_sqr < minDist_sqr)
        {
            minDist_sqr = length_sqr;
            idx = (unsigned int)t;
        }
    }
    //minDist_sqr = sqrtf(minDist_sqr);

    if (idx != ~0u)
    {
        // we have the nearest vertex now use the normal and damp it so it doesn't speed up the ball velocity too much
        const Vertex3Ds hitnorm(kickerHitMesh[idx].nx, kickerHitMesh[idx].ny, kickerHitMesh[idx].nz);
        Vertex3Ds surfVel, tangent, surfP;
        const float dot = -pball->m_d.m_vel.Dot(hitnorm);
        const float reactionImpulse = pball->m_d.m_mass * fabsf(dot);
        /*
        if (pball->m_pos.z > pball->m_radius)
        {
        // ball is on a surface(e.g. upper playfield) use a high friction and a different calculation to compensate surface collision
        friction = 1.0f;
        surfP = -pball->m_radius * hitnorm;      // surface contact point relative to center of mass

        surfVel = pball->SurfaceVelocity(surfP); // velocity at impact point

        tangent = surfVel - surfVel.Dot(hitnorm) * hitnorm; // calc the tangential velocity
        }
        else
        */
        surfP = -pball->m_d.m_radius * hitnormal;    // surface contact point relative to center of mass

        surfVel = pball->SurfaceVelocity(surfP);         // velocity at impact point

        tangent = surfVel - surfVel.Dot(hitnormal) * hitnorm; // calc the tangential velocity

        pball->m_d.m_vel += dot * hitnorm; // apply collision impulse (along normal, so no torque)
#ifdef C_DYNAMIC
        pball->m_dynamic = C_DYNAMIC;
#endif

        constexpr float friction = 0.3f;
        const float tangentSpSq = tangent.LengthSquared();

        if (tangentSpSq > 1e-6f)
        {
            tangent /= sqrtf(tangentSpSq);           // normalize to get tangent direction
            const float vt = surfVel.Dot(tangent);   // get speed in tangential direction

            // compute friction impulse
            const Vertex3Ds cross = CrossProduct(surfP, tangent);
            const float kt = 1.0f/pball->m_d.m_mass + tangent.Dot(CrossProduct(cross / pball->Inertia(), surfP));

            // friction impulse can't be greater than coefficient of friction times collision impulse (Coulomb friction cone)
            const float maxFric = friction * reactionImpulse;
            const float jt = clamp(-vt / kt, -maxFric, maxFric);

            pball->ApplySurfaceImpulse(jt * cross, jt * tangent);
        }
    }
}

void KickerHitCircle::DoCollide(HitBall *const pball, const Vertex3Ds &hitnormal, const bool hitbit, const bool newBall)
{
   if (m_pHitBall) return;                              // a previous ball already in kicker

   const int i = FindIndexOf(*(pball->m_d.m_vpVolObjs), m_obj); // check if kicker in ball's volume set

   if (newBall || ((!hitbit) == (i < 0)))            // New or (Hit && !Vol || UnHit && Vol)
   {
      const bool profile109 = GetPhysicProfile() == PhysicProfile::V10_9;
      if ((m_pkicker->m_d.m_legacyMode || newBall) && !profile109) // V10_9: the hit test does not report the edge just crossed again
      {
         pball->m_d.m_pos += STATICTIME * pball->m_d.m_vel; // move ball slightly forward
      }

      if (i < 0) // entering Kickers volume
      {
         // Non-legacy: the kicker bevel (DoChangeBallVelocity) lets the ball sink, it is captured once it sank below this height.
         // V10_9: relative to the kicker surface (scaling it too put it out of reach on raised surfaces, same at height 0)
         const float grabHeight = profile109 ? m_hitBBox.zlow + pball->m_d.m_radius  * m_pkicker->m_d.m_hitAccuracy
                                            : (m_hitBBox.zlow + pball->m_d.m_radius) * m_pkicker->m_d.m_hitAccuracy;
         // early out here if the ball is slow and we are near the kicker center
         const bool hitEvent = (pball->m_d.m_pos.z < grabHeight || m_pkicker->m_d.m_legacyMode || newBall);

         if(!hitEvent)
         {
            DoChangeBallVelocity(pball, hitnormal);

            // this is an ugly hack to prevent the ball stopping rapidly at the kicker bevel
            // something with the friction calculation is wrong in the physics engine
            // so we monitor the ball velocity if it drop under a length value of 0.2
            // if so we take the last "good" velocity to help the ball moving over the critical spot at the kicker bevel
            // this hack seems to work only if the kicker is on the playfield, a kicker attached to a wall has still problems
            // because the friction calculation for a wall is also different
            if (pball->m_d.m_vel.LengthSquared() < (float)(0.2*0.2))
               pball->m_d.m_vel = pball->m_oldVel;

            pball->m_oldVel = pball->m_d.m_vel;
         }

         if (hitEvent)
         {
            pball->m_d.m_lockedInKicker = !m_pkicker->m_d.m_fallThrough;
            if (pball->m_d.m_lockedInKicker)
            {
               pball->m_d.m_vpVolObjs->push_back(m_obj);		// add kicker to ball's volume set
               m_pHitBall = pball;
               m_lastCapturedBall = pball;
               if (BallControl* const ballControl = m_physics->GetBallControl(); ballControl && pball->m_pBall == ballControl->GetSelectedBall())
                  ballControl->ReleaseDragTarget();
            }

            // Don't fire the hit event if the ball was just created
            // Fire the event before changing ball attributes, so scripters can get a useful ball state
            if (!newBall)
               m_pkicker->FireGroupEvent(DISPID_HitEvents_Hit);

            if (pball->m_d.m_lockedInKicker || m_pkicker->m_d.m_fallThrough)	// script may have unfrozen the ball
            {
               // if ball falls through hole, we fake the collision algo by changing the ball height
               // in HitTestBasicRadius() the z-position of the ball is checked if it is >= to the hit cylinder
               // if we don't change the height of the ball we get a lot of hit events while the ball is falling!!

               // Only mess with variables if ball was not kicked during event
               pball->m_d.m_vel.SetZero();
               pball->m_angularmomentum.SetZero();
               pball->m_d.m_pos.x = center.x;
               pball->m_d.m_pos.y = center.y;
#ifdef C_DYNAMIC
               pball->m_dynamic = 0;
#endif
               if (m_pkicker->m_d.m_fallThrough)
                  pball->m_d.m_pos.z = m_hitBBox.zlow - pball->m_d.m_radius - 5.0f;
               else
                  pball->m_d.m_pos.z = m_hitBBox.zlow + pball->m_d.m_radius/**pball->m_radius/radius*/;
            }
            else
               m_pHitBall = nullptr; // make sure
         }
      }
      else // exiting kickers volume
      {
         pball->m_d.m_vpVolObjs->erase(pball->m_d.m_vpVolObjs->begin() + i); // remove kicker to ball's volume set
         m_pkicker->FireGroupEvent(DISPID_HitEvents_Unhit);
      }
   }
}
