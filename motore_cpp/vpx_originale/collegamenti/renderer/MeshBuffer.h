// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal stand-in for the VPX renderer/MeshBuffer.h: only the vertex
// buffer that Rubber::UpdateRubber (GPL vpx/parts/rubber_fisica.cpp) locks when updateVB is true. The hit shape
// path of the physics always passes updateVB = false (it writes the part's own vertex array), so Lock/Unlock
// are never called: they exist only so that the GPL file compiles unchanged. GPL-3.0-or-later.
#pragma once
#include <memory>
#include "renderer/typedefs3D.h"

class MeshBuffer
{
public:
   class VertexBuffer
   {
   public:
      void Lock(Vertex3D_NoTex2 *&buf) { buf = nullptr; }
      void Unlock() {}
   };
   std::shared_ptr<VertexBuffer> m_vb = std::make_shared<VertexBuffer>();
};
