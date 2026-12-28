// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX plunger part (parts/plunger.h), written by us for the PRO editor library:
// only the fields and the mesh function of the GPL plunger mesh extract, no physics.
#pragma once
#include <cctype>
#include <cmath>
#include <cstdlib>
#include <iterator>
#include <memory>
#include <string>
#include <vector>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "math/matrix.h"
#include "parts/Material.h"
#include "parts/pintable.h"
// plunger types of the VPX table format (numbers of the format, as in predefiniti_vpx.json)
enum PlungerType
{
   PlungerTypeModern = 1,
   PlungerTypeFlat = 2,
   PlungerTypeCustom = 3
};

#include "parts/plunger_dati.h"
#include "renderer/typedefs3D.h"

class Plunger
{
public:
   // minimal stand-ins for the renderer types named by the GPL RenderSetup extract; nested here so that the global
   // MeshBuffer of renderer/MeshBuffer.h (used by Rubber) stays separate
   struct RenderDevice
   {
   };
   struct Renderer
   {
      RenderDevice *m_renderDevice = nullptr;
   };
   class VertexBuffer
   {
   public:
      std::vector<Vertex3D_NoTex2> m_vert;
      VertexBuffer(RenderDevice *, int n) : m_vert((size_t)(n > 0 ? n : 0)) {}
      void Lock(Vertex3D_NoTex2 *&buf) { buf = m_vert.empty() ? nullptr : m_vert.data(); }
      void Unlock() {}
   };
   class IndexBuffer
   {
   public:
      std::vector<unsigned int> m_ind;
      IndexBuffer(RenderDevice *, int n, const unsigned int *idx) : m_ind((size_t)(n > 0 ? n : 0))
      {
         for (int i = 0; i < n; i++)
            m_ind[(size_t)i] = idx[i];
      }
   };
   class MeshBuffer
   {
   public:
      std::string m_name;
      std::shared_ptr<VertexBuffer> m_vb;
      std::shared_ptr<IndexBuffer> m_ib;
      MeshBuffer(const std::string &name, std::shared_ptr<VertexBuffer> vb, std::shared_ptr<IndexBuffer> ib, bool)
         : m_name(name), m_vb(std::move(vb)), m_ib(std::move(ib)) {}
   };

   std::string m_name;
   PlungerData m_d{};
   PinTable *m_ptable = nullptr;
   bool IsUILocked() const { return false; }
   Renderer *m_renderer = nullptr;
   int m_cframes = 0;
   int m_vtsPerFrame = 0;
   int m_indicesPerFrame = 0;
   std::shared_ptr<MeshBuffer> m_meshBuffer;
   float m_boundingSphereRadius = 0.f;
   Vertex3Ds m_boundingSphereCenter = Vertex3Ds(0.f, 0.f, 0.f);

   std::string GetName() const { return m_name; }

   // the function of the GPL extract (editor_vpx/estratti/parts/plunger_mesh.cpp)
   void RenderSetup(Renderer *renderer);
};
