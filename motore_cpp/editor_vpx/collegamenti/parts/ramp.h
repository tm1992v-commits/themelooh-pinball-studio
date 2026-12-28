// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX ramp part (parts/ramp.h), written by us (28/12/2026) for the PRO editor
// library: only the fields and the mesh functions of the GPL ramp mesh extract, no physics. GetCentralCurve is
// copied UNCHANGED from VUPIICS src/parts/ramp.h.
#pragma once
#include <cmath>
#include "core/def_fisica.h"
#include "core/collegamenti_vpx.h"
#include "core/ieditable.h"
#include "math/dragpoint.h"
#include "math/MeshUtils.h"
#include "parts/Material.h"
#include "parts/pintable.h"
#include "utils/objloader.h"

enum RampImageAlignment
{
   ImageModeWorld = 0,
   ImageModeWrap = 1
};

// Ramp kinds of the VPX table format (as in vpx_originale/collegamenti/parts/ramp.h).
enum RampType
{
   RampTypeFlat = 0,
   RampType4Wire = 1,
   RampType2Wire = 2,
   RampType3WireLeft = 3,
   RampType3WireRight = 4,
   RampType1Wire = 5
};

class RampData
{
public:
   std::string m_szMaterial;
   bool m_visible = true;
   float m_heightbottom = 0.f;
   float m_heighttop = 50.f;
   float m_widthbottom = 75.f;
   float m_widthtop = 60.f;
   RampType m_type = RampTypeFlat;
   float m_leftwallheight = 62.f;
   float m_rightwallheight = 62.f;
   float m_wireDiameter = 6.f;
   float m_wireDistanceX = 38.f;
   float m_wireDistanceY = 88.f;
   // mesh image fields of the VPX editor ramp
   std::string m_szImage;
   RampImageAlignment m_imagealignment = ImageModeWorld;
   float m_leftwallheightvisible = 30.f;
   float m_rightwallheightvisible = 30.f;
   bool m_imageWalls = true;
};

class Ramp : public IEditable
{
public:
   std::string m_name;
   RampData m_d;
   DragPointCurve m_curve;

   int m_rampVertex = 0;
   float *m_rgheightInit = nullptr;
   int m_numVertices = 0;
   int m_numIndices = 0;
   Vertex3D_NoTex2 *m_vertBuffer = nullptr;
   Vertex3D_NoTex2 *m_vertBuffer2 = nullptr;
   std::vector<WORD> m_meshIndices;

   Ramp()
      : m_curve(this, 2)
   {
   }

   ~Ramp()
   {
      delete[] m_rgheightInit;
      delete[] m_vertBuffer;
      delete[] m_vertBuffer2;
   }

   ItemTypeEnum GetItemType() const override { return eItemRamp; }

   // the functions of the GPL extract (editor_vpx/estratti/parts/ramp_mesh.cpp)
   void AssignHeightToControlPoint(const RenderVertex3D &v, const float height) const;
   Vertex2D *GetRampVertex(
      int &pcvertex, float **const ppheight, bool **const ppfCross, float **const ppratio, Vertex2D **const pMiddlePoints, const float _accuracy, const bool inc_width) const;
   float GetSurfaceHeight(float x, float y) const;
   bool IsHabitrail() const;
   void CreateWire(const int numRings, const int numSegments, const Vertex2D * const midPoints, Vertex3D_NoTex2 * const rgvbuf) const;
   void GenerateWireMesh(Vertex3D_NoTex2 **meshBuf1, Vertex3D_NoTex2 **meshBuf2);
   void ExportMesh(ObjLoader &loader);
   void GenerateRampMesh(Vertex3D_NoTex2 **meshBuf);

   // Get an approximation of the curve described by the control points of this ramp.
   template <typename T>
   void GetCentralCurve(vector<T> &vv, const float _accuracy = -1.f) const
   {
      float accuracy;

      // as solid ramps are rendered into the static buffer, always use maximum precision
      if (_accuracy != -1.f)
         accuracy = _accuracy; // used for hit shape calculation, always!
      else
      {
         const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
         if (!mat->m_bOpacityActive)
            accuracy = 10.f;
         else
            accuracy = (float)m_ptable->GetDetailLevel();
      }

      accuracy = 4.0f*powf(10.0f, (10.0f - accuracy)*(float)(1.0 / 1.5)); // min = 4 (highest accuracy/detail level), max = 4 * 10^(10/1.5) = ~18.000.000 (lowest accuracy/detail level)

      m_curve.GetRgVertex(vv, false, accuracy);
   }
};
