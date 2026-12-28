// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX rubber part (parts/rubber.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL rubber mesh extract, no physics.
#pragma once
#include <cmath>
#include <memory>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "math/matrix.h"
#include "math/MeshUtils.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "parts/rubber_dati.h"
#include "physics/physconst.h"
#include "renderer/MeshBuffer.h"
#include "utils/objloader.h"

class Rubber : public IEditable
{
public:
   std::string m_name;
   RubberData m_d{};
   DragPointCurve m_curve;

   std::shared_ptr<MeshBuffer> m_meshBuffer;
   bool m_dynamicVertexBufferRegenerate = false;
   int m_numVertices = 0;
   int m_numIndices = 0;
   vector<Vertex3D_NoTex2> m_vertices;
   vector<WORD> m_ringIndices;
   Vertex3Ds m_middlePoint = Vertex3Ds(0.f, 0.f, 0.f);

   Rubber()
      : m_curve(this, 2)
   {
   }

   ItemTypeEnum GetItemType() const override { return eItemRubber; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/rubber_mesh.cpp)
   void GetEditorWireframe(vector<Vertex2D> &edges);
   void GetEditorOutline(vector<Vertex2D> &outline, vector<bool> *crossFlags, const float accuracy) const;
   Vertex2D *GetSplineVertex(int &pcvertex, bool ** const ppfCross, Vertex2D ** const pMiddlePoints, const float _accuracy = -1.f) const;
   void GetCentralCurve(vector<RenderVertex> &vv, const float _accuracy = -1.f) const;
   void ExportMesh(ObjLoader &loader);
   void GenerateMesh(const int _accuracy = -1, const bool createHitShape = false);
   void UpdateRubber(const bool updateVB = true, const float height = 0.f);
};
