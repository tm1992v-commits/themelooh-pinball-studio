// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN command line test (28/12/2026) of the GPL ramp mesh extract through the in-memory ObjLoader: builds a
// ramp of every type and checks pieces, vertices, indices and heights.
#include <cstdio>
#include <cmath>
#include "core/stdafx.h"
#include "parts/ramp.h"

static bool Finito(const float f)
{
   return std::abs(f) < 1e7f && f == f;
}

int main()
{
   PinTable table;
   int forme = 0;

   struct Caso
   {
      RampType tipo;
      float muroS, muroD;
      bool controllaZ;
      float zminAtteso, zmaxAtteso;
   };
   Caso casi[] = {
      { RampTypeFlat, 30.f, 30.f, true, 0.f, 110.f },
      { RampType4Wire, 30.f, 30.f, false, 0.f, 0.f },
      { RampType2Wire, 30.f, 30.f, false, 0.f, 0.f },
      { RampType3WireLeft, 30.f, 30.f, false, 0.f, 0.f },
      { RampType3WireRight, 30.f, 30.f, false, 0.f, 0.f },
      { RampType1Wire, 30.f, 30.f, false, 0.f, 0.f },
      { RampTypeFlat, 30.f, 0.f, false, 0.f, 0.f },
      { RampTypeFlat, 0.f, 30.f, false, 0.f, 0.f },
      { RampTypeFlat, 0.f, 0.f, true, 0.f, 80.f },
   };
   const int numCasi = (int)(sizeof(casi) / sizeof(casi[0]));

   for (int c = 0; c < numCasi; c++)
   {
      const Caso &cs = casi[c];
      Ramp r;
      r.m_ptable = &table;
      r.m_d.m_heightbottom = 0.f;
      r.m_d.m_heighttop = 80.f;
      r.m_d.m_widthbottom = 60.f;
      r.m_d.m_widthtop = 60.f;
      r.m_d.m_type = cs.tipo;
      r.m_d.m_leftwallheightvisible = cs.muroS;
      r.m_d.m_rightwallheightvisible = cs.muroD;
      r.m_curve.PushPoint(std::make_unique<DragPoint>(&r.m_curve, 100.f, 1000.f, 0.f, false));
      r.m_curve.PushPoint(std::make_unique<DragPoint>(&r.m_curve, 100.f, 600.f, 0.f, true));
      r.m_curve.PushPoint(std::make_unique<DragPoint>(&r.m_curve, 300.f, 400.f, 0.f, false));

      ObjLoader loader;
      r.ExportMesh(loader);

      const size_t pezzi = loader.m_pezzi.size();
      size_t vertici = 0, indici = 0;
      float zmin = 1e30f, zmax = -1e30f;
      if (pezzi > 0)
      {
         const ObjLoader::Pezzo &p = loader.m_pezzi[0];
         vertici = p.vertici.size();
         indici = p.indici.size();
         for (const Vertex3D_NoTex2 &v : p.vertici)
         {
            if (v.z < zmin) zmin = v.z;
            if (v.z > zmax) zmax = v.z;
         }
         for (const Vertex3D_NoTex2 &v : p.vertici)
         {
            if (!Finito(v.x) || !Finito(v.y) || !Finito(v.z) || !Finito(v.nx) || !Finito(v.ny) || !Finito(v.nz) || !Finito(v.tu) || !Finito(v.tv))
            {
               printf("FALLITO: numero non finito tipo %d muri %.0f %.0f\n", (int)cs.tipo, cs.muroS, cs.muroD);
               return 1;
            }
         }
         for (unsigned int idx : p.indici)
         {
            if (idx >= vertici)
            {
               printf("FALLITO: indice %u >= vertici %zu tipo %d muri %.0f %.0f\n", idx, vertici, (int)cs.tipo, cs.muroS, cs.muroD);
               return 1;
            }
         }
      }

      printf("tipo %d muri %.0f %.0f: pezzi %zu vertici %zu triangoli %zu zmin %.4f zmax %.4f\n",
         (int)cs.tipo, cs.muroS, cs.muroD, pezzi, vertici, indici / 3, zmin, zmax);

      if (pezzi != 1)
      {
         printf("FALLITO: tipo %d muri %.0f %.0f: pezzi %zu invece di 1\n", (int)cs.tipo, cs.muroS, cs.muroD, pezzi);
         return 1;
      }
      if (vertici == 0 || indici == 0)
      {
         printf("FALLITO: tipo %d muri %.0f %.0f: vertici %zu indici %zu\n", (int)cs.tipo, cs.muroS, cs.muroD, vertici, indici);
         return 1;
      }
      if (indici % 3 != 0)
      {
         printf("FALLITO: tipo %d muri %.0f %.0f: indici %zu non multipli di 3\n", (int)cs.tipo, cs.muroS, cs.muroD, indici);
         return 1;
      }
      if (cs.controllaZ)
      {
         if (std::abs(zmin - cs.zminAtteso) > 0.01f || std::abs(zmax - cs.zmaxAtteso) > 0.01f)
         {
            printf("FALLITO: tipo %d muri %.0f %.0f: zmin %.4f zmax %.4f attesi %.4f %.4f\n",
               (int)cs.tipo, cs.muroS, cs.muroD, zmin, zmax, cs.zminAtteso, cs.zmaxAtteso);
            return 1;
         }
      }
      forme++;
   }

   printf("==== RAMPA: %d forme OK ====\n", forme);
   return 0;
}
