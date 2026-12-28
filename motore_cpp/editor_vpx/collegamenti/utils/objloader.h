// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN in-memory replacement for the VPX .obj writer (utils/objloader.h), written by us (28/12/2026) for the
// PRO editor library: the shapes stay in memory as pieces instead of being written to a file.
#pragma once
#include <string>
#include <vector>
#include "renderer/typedefs3D.h"
#include "parts/Material.h"

class ObjLoader
{
public:
   struct Pezzo
   {
      std::string nome;
      std::string materiale;
      std::string immagine;
      std::vector<Vertex3D_NoTex2> vertici;
      std::vector<unsigned int> indici;
   };

   std::vector<Pezzo> m_pezzi;
   unsigned int m_base = 0; // vertices of the piece already consumed

   void WriteObjectName(const std::string &name)
   {
      Pezzo p;
      p.nome = name;
      m_pezzi.push_back(std::move(p));
      m_base = 0;
   }

   void WriteVertexInfo(const Vertex3D_NoTex2 *v, unsigned int n)
   {
      if (m_pezzi.empty())
         m_pezzi.emplace_back();
      Pezzo &p = m_pezzi.back();
      p.vertici.insert(p.vertici.end(), v, v + n);
   }

   void WriteFaceInfoList(const WORD *face, const unsigned int n)
   {
      if (m_pezzi.empty())
         m_pezzi.emplace_back();
      Pezzo &p = m_pezzi.back();
      for (unsigned int i = 0; i < n; i++)
         p.indici.push_back((unsigned int)face[i] + m_base);
   }

   void WriteFaceInfo(const std::vector<WORD> &face)
   {
      WriteFaceInfoList(face.data(), (unsigned int)face.size());
   }

   void WriteFaceInfoLong(const std::vector<unsigned int> &face)
   {
      if (m_pezzi.empty())
         m_pezzi.emplace_back();
      Pezzo &p = m_pezzi.back();
      for (unsigned int i : face)
         p.indici.push_back(i + m_base);
   }

   void UpdateFaceOffset(unsigned int n) { m_base += n; }

   void WriteMaterial(const std::string &nome, const std::string &file, const Material *)
   {
      if (m_pezzi.empty())
         m_pezzi.emplace_back();
      m_pezzi.back().materiale = nome;
      m_pezzi.back().immagine = file;
   }

   void UseTexture(const std::string &) const {}
};
