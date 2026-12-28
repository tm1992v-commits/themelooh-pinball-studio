// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   parts/spinner.cpp 215-272 Spinner::ExportMesh
//   parts/spinner.cpp 410-437 Spinner::UpdatePlate
#include "core/stdafx.h"
#include "parts/spinner.h"
#include "meshes/spinnerBracketMesh.h"
#include "meshes/spinnerPlateMesh.h"

void Spinner::ExportMesh(ObjLoader& loader)
{
   const string& name = m_name;
   vector<Vertex3D_NoTex2> transformedVertices;
   vector<HitObject*> dummyHitObj;

   const float height = m_ptable->GetSurfaceHeight(m_d.m_szSurface, m_d.m_vCenter.x, m_d.m_vCenter.y);
   m_posZ = height + m_d.m_height;

   // FIXME is this really needed
   // PhysicSetup(dummyHitObj, false);

   if (m_d.m_showBracket)
   {
      const string subObjName = name + "Bracket";
      loader.WriteObjectName(subObjName);

      m_fullMatrix = Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));

      transformedVertices.resize(spinnerBracketNumVertices);

      for (unsigned int i = 0; i < spinnerBracketNumVertices; i++)
      {
         Vertex3Ds vert = m_fullMatrix * Vertex3Ds{spinnerBracket[i].x, spinnerBracket[i].y, spinnerBracket[i].z};
         transformedVertices[i].x = vert.x*m_d.m_length + m_d.m_vCenter.x;
         transformedVertices[i].y = vert.y*m_d.m_length + m_d.m_vCenter.y;
         transformedVertices[i].z = vert.z*m_d.m_length + m_posZ;

         vert = Vertex3Ds(spinnerBracket[i].nx, spinnerBracket[i].ny, spinnerBracket[i].nz);
         vert = m_fullMatrix.MultiplyVectorNoTranslate(vert);
         transformedVertices[i].nx = vert.x;
         transformedVertices[i].ny = vert.y;
         transformedVertices[i].nz = vert.z;

         transformedVertices[i].tu = spinnerBracket[i].tu;
         transformedVertices[i].tv = spinnerBracket[i].tv;
      }
      loader.WriteVertexInfo(transformedVertices.data(), spinnerBracketNumVertices);

      const Material * const mat = m_ptable->GetMaterial(m_d.m_szMaterial);
      loader.WriteMaterial(m_d.m_szMaterial, string(), mat);
      loader.UseTexture(m_d.m_szMaterial);
      loader.WriteFaceInfoList(spinnerBracketIndices, spinnerBracketNumFaces);
      loader.UpdateFaceOffset(spinnerBracketNumVertices);

      transformedVertices.clear();
   }

   transformedVertices.resize(spinnerPlateNumVertices);
   UpdatePlate(transformedVertices.data());

   const string subObjName = name + "Plate";
   loader.WriteObjectName(subObjName);
   loader.WriteVertexInfo(transformedVertices.data(), spinnerPlateNumVertices);
   loader.WriteFaceInfoList(spinnerPlateIndices, spinnerPlateNumFaces);
   loader.UpdateFaceOffset(spinnerPlateNumVertices);
   transformedVertices.clear();
}

// Used by the OBJ mesh exporter only; rendering applies the same transform through the object matrix
void Spinner::UpdatePlate(Vertex3D_NoTex2 *const vertBuffer)
{
   const float angle = m_phitspinner ? m_phitspinner->m_spinnerMover.m_angle : clamp(0.f, ANGTORAD(min(m_d.m_angleMin, m_d.m_angleMax)), ANGTORAD(max(m_d.m_angleMin, m_d.m_angleMax)));

   const Matrix3D fullMatrix = Matrix3D::MatrixRotateX(-angle)
                             * Matrix3D::MatrixRotateZ(ANGTORAD(m_d.m_rotation));

   Vertex3D_NoTex2 *buf = vertBuffer;

   for (unsigned int i = 0; i < spinnerPlateNumVertices; i++)
   {
      Vertex3Ds vert = fullMatrix * Vertex3Ds{spinnerPlate[i].x, spinnerPlate[i].y, spinnerPlate[i].z};
      buf[i].x = vert.x*m_d.m_length + m_d.m_vCenter.x;
      buf[i].y = vert.y*m_d.m_length + m_d.m_vCenter.y;
      buf[i].z = vert.z*m_d.m_length + m_posZ;

      vert = fullMatrix.MultiplyVectorNoTranslate(Vertex3Ds{spinnerPlate[i].nx, spinnerPlate[i].ny, spinnerPlate[i].nz});
      buf[i].nx = vert.x;
      buf[i].ny = vert.y;
      buf[i].nz = vert.z;

      buf[i].tu = spinnerPlate[i].tu;
      buf[i].tv = spinnerPlate[i].tv;
   }
   if (vertBuffer == nullptr)
      m_plateMeshBuffer->m_vb->Unlock();
}
