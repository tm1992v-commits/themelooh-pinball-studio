// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal substitute for the third-party progressive mesh reduction
// (ProgMesh, in VUPIICS third-party/include/: not a GPL file, so it is not copied here). The GPL primitive physics
// (vpx/parts/primitive_fisica.cpp: Primitive::PhysicSetup, GPLv3+) uses it only when the reduced vertex count
// (collision reduction factor) is smaller than the mesh vertex count, to decide the order in which vertices are
// removed and to which neighbour each removed vertex is collapsed. Our substitute implements the classic edge
// collapse reduction (cost = edge length * curvature of the faces around the edge) with the same interface:
//   ProgressiveMesh(vert, tri, map, permutation)  fills the removal order (permutation) and, for every position in
//                                                 the new order, the position its vertex collapses to (map)
//   PermuteVertices(permutation, vert, tri)       reorders vertices and indices by permutation
//   ReMapIndices(num_vertices, tri, new_tri, map) rewrites the indices of the kept vertices, dropping degenerate
//                                                 triangles
// The reduction is deterministic (lowest original vertex index wins a tie). The shapes of a mesh without reduction
// do not depend on this file at all. GPL-3.0-or-later.
#pragma once
#include <algorithm>
#include <cfloat>
#include <cmath>
#include <cstdint>
#include <vector>

namespace ProgMesh
{

class float3
{
public:
   float x = 0.f, y = 0.f, z = 0.f;
   float3() {}
   float3(const float px, const float py, const float pz) : x(px), y(py), z(pz) {}
};

struct tridata
{
   unsigned int v[3] = {0u, 0u, 0u};
};

namespace dettaglio
{

inline float3 Sotto(const float3 &a, const float3 &b) { return float3(a.x - b.x, a.y - b.y, a.z - b.z); }
inline float Prodotto(const float3 &a, const float3 &b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline float3 ProdottoVettoriale(const float3 &a, const float3 &b)
{
   return float3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}
inline float Lunghezza(const float3 &a) { return std::sqrt(Prodotto(a, a)); }

struct Faccia
{
   unsigned int v[3] = {0u, 0u, 0u};
   float n[3] = {0.f, 0.f, 1.f};
   bool viva = true;
};

inline void Normale(Faccia &f, const std::vector<float3> &vert)
{
   const float3 e1 = Sotto(vert[f.v[1]], vert[f.v[0]]);
   const float3 e2 = Sotto(vert[f.v[2]], vert[f.v[1]]);
   const float3 c = ProdottoVettoriale(e1, e2);
   const float l = Lunghezza(c);
   if (l > FLT_MIN) {
      f.n[0] = c.x / l;
      f.n[1] = c.y / l;
      f.n[2] = c.z / l;
   } else {
      f.n[0] = 0.f;
      f.n[1] = 0.f;
      f.n[2] = 0.f;
   }
}

inline bool Contiene(const Faccia &f, const unsigned int v)
{
   return f.v[0] == v || f.v[1] == v || f.v[2] == v;
}

// cost of collapsing the edge u-v: how much the surface would change moving u onto v
inline float CostoEdge(const std::vector<float3> &vert, const std::vector<Faccia> &facce, const std::vector<std::vector<unsigned int>> &facceDi,
   const unsigned int u, const unsigned int v)
{
   std::vector<unsigned int> lati;
   for (const unsigned int fi : facceDi[u])
      if (facce[fi].viva && Contiene(facce[fi], v))
         lati.push_back(fi);
   float curvatura = 0.f;
   for (const unsigned int fi : facceDi[u]) {
      if (!facce[fi].viva)
         continue;
      float mincurv = 1.f;
      for (const unsigned int si : lati) {
         const float dp = facce[fi].n[0] * facce[si].n[0] + facce[fi].n[1] * facce[si].n[1] + facce[fi].n[2] * facce[si].n[2];
         const float c = (1.f - dp) * 0.5f;
         if (c < mincurv)
            mincurv = c;
      }
      if (mincurv > curvatura)
         curvatura = mincurv;
   }
   return Lunghezza(Sotto(vert[v], vert[u])) * curvatura;
}

inline void RicostruisciVicini(std::vector<std::vector<unsigned int>> &vicini, const std::vector<std::vector<unsigned int>> &facceDi, const std::vector<Faccia> &facce,
   const unsigned int u)
{
   std::vector<unsigned int> &vn = vicini[u];
   vn.clear();
   for (const unsigned int fi : facceDi[u]) {
      if (!facce[fi].viva)
         continue;
      for (int k = 0; k < 3; k++) {
         const unsigned int w = facce[fi].v[k];
         if (w != u && std::find(vn.begin(), vn.end(), w) == vn.end())
            vn.push_back(w);
      }
   }
}

inline void TogliDa(std::vector<unsigned int> &dentro, const unsigned int x)
{
   for (size_t i = 0; i < dentro.size();) {
      if (dentro[i] == x) {
         dentro[i] = dentro.back();
         dentro.pop_back();
      } else
         i++;
   }
}

} // namespace dettaglio

inline void ProgressiveMesh(const std::vector<float3> &vert, const std::vector<tridata> &tri, std::vector<unsigned int> &map,
   std::vector<unsigned int> &permutation)
{
   const size_t n = vert.size();
   permutation.assign(n, 0u);
   map.assign(n, 0u);
   if (n == 0)
      return;
   if (tri.empty()) {
      // no triangle: nothing to reduce, every vertex keeps its place and maps to itself
      for (size_t i = 0; i < n; i++) {
         permutation[i] = (unsigned int)i;
         map[i] = (unsigned int)i;
      }
      return;
   }

   std::vector<dettaglio::Faccia> facce;
   facce.reserve(tri.size());
   std::vector<std::vector<unsigned int>> facceDi(n);
   std::vector<std::vector<unsigned int>> vicini(n);
   for (const tridata &t : tri) {
      if (t.v[0] == t.v[1] || t.v[1] == t.v[2] || t.v[2] == t.v[0])
         continue;
      dettaglio::Faccia f;
      f.v[0] = t.v[0];
      f.v[1] = t.v[1];
      f.v[2] = t.v[2];
      dettaglio::Normale(f, vert);
      const unsigned int fi = (unsigned int)facce.size();
      facce.push_back(f);
      for (int k = 0; k < 3; k++)
         facceDi[f.v[k]].push_back(fi);
   }
   for (size_t u = 0; u < n; u++)
      dettaglio::RicostruisciVicini(vicini, facceDi, facce, (unsigned int)u);

   std::vector<char> vivo(n, 1);
   std::vector<float> costoDi(n, -0.01f);
   std::vector<unsigned int> versoDi(n, UINT32_MAX);

   const auto calcolaCosto = [&](const unsigned int u) {
      if (vicini[u].empty()) {
         costoDi[u] = -0.01f;
         versoDi[u] = UINT32_MAX;
         return;
      }
      costoDi[u] = FLT_MAX;
      versoDi[u] = UINT32_MAX;
      for (const unsigned int v : vicini[u]) {
         const float c = dettaglio::CostoEdge(vert, facce, facceDi, u, v);
         if (c < costoDi[u]) {
            costoDi[u] = c;
            versoDi[u] = v;
         }
      }
   };
   for (size_t u = 0; u < n; u++)
      calcolaCosto((unsigned int)u);

   size_t rimasti = n;
   while (rimasti > 0) {
      unsigned int scelto = UINT32_MAX;
      float migliore = 0.f;
      for (size_t u = 0; u < n; u++) {
         if (vivo[u] && (scelto == UINT32_MAX || costoDi[u] < migliore)) {
            scelto = (unsigned int)u;
            migliore = costoDi[u];
         }
      }
      const unsigned int slot = (unsigned int)(rimasti - 1);
      permutation[scelto] = slot;
      const unsigned int verso = versoDi[scelto];
      map[slot] = (verso == UINT32_MAX) ? ~0u : verso;

      std::vector<unsigned int> toccati;
      for (const unsigned int w : vicini[scelto])
         toccati.push_back(w);
      if (verso != UINT32_MAX && std::find(toccati.begin(), toccati.end(), verso) == toccati.end())
         toccati.push_back(verso);

      if (verso == UINT32_MAX) {
         // isolated vertex: nothing to move, just remove it
         vivo[scelto] = 0;
         vicini[scelto].clear();
      } else {
         // collapse scelto onto verso: drop the faces on the edge, move the others to verso
         std::vector<unsigned int> sue = facceDi[scelto];
         for (const unsigned int fi : sue) {
            dettaglio::Faccia &f = facce[fi];
            if (!f.viva)
               continue;
            if (dettaglio::Contiene(f, verso)) {
               f.viva = false;
               for (int k = 0; k < 3; k++)
                  dettaglio::TogliDa(facceDi[f.v[k]], fi);
            } else {
               for (int k = 0; k < 3; k++)
                  if (f.v[k] == scelto)
                     f.v[k] = verso;
               dettaglio::Normale(f, vert);
               facceDi[verso].push_back(fi);
            }
         }
         vivo[scelto] = 0;
         facceDi[scelto].clear();
         vicini[scelto].clear();
         for (const unsigned int w : toccati) {
            if (!vivo[w])
               continue;
            dettaglio::RicostruisciVicini(vicini, facceDi, facce, w);
         }
      }
      for (const unsigned int w : toccati) {
         if (vivo[w])
            calcolaCosto(w);
      }
      rimasti--;
   }

   // map indexed by position in the new order: position its vertex collapses to (the last survivor has 0)
   for (size_t i = 0; i < n; i++)
      map[i] = (map[i] == ~0u) ? 0u : permutation[map[i]];
}

template<typename T>
void PermuteVertices(const std::vector<unsigned int> &permutation, std::vector<T> &vert, std::vector<tridata> &tri)
{
   if (permutation.size() != vert.size())
      return;
   std::vector<T> temp(vert.size());
   for (size_t i = 0; i < vert.size(); i++)
      temp[i] = vert[i];
   for (size_t i = 0; i < vert.size(); i++)
      vert[permutation[i]] = temp[i];
   for (size_t i = 0; i < tri.size(); i++)
      for (int j = 0; j < 3; j++)
         tri[i].v[j] = permutation[tri[i].v[j]];
}

inline unsigned int MappaVertice(unsigned int a, const unsigned int mx, const std::vector<unsigned int> &map)
{
   size_t passi = map.size() + 1;
   while (a >= mx && a < map.size() && passi-- > 0)
      a = map[a];
   return a;
}

inline void ReMapIndices(const unsigned int num_vertices, const std::vector<tridata> &tri, std::vector<tridata> &new_tri, const std::vector<unsigned int> &map)
{
   if (num_vertices == 0 || map.empty())
      return;
   for (size_t i = 0; i < tri.size(); i++) {
      tridata t;
      t.v[0] = MappaVertice(tri[i].v[0], num_vertices, map);
      t.v[1] = MappaVertice(tri[i].v[1], num_vertices, map);
      t.v[2] = MappaVertice(tri[i].v[2], num_vertices, map);
      if (t.v[0] == t.v[1] || t.v[1] == t.v[2] || t.v[2] == t.v[0])
         continue;
      new_tri.push_back(t);
   }
}

} // namespace ProgMesh
