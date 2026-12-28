// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for the VPX pin table (parts/pintable.h), written by us (28/12/2026) for the PRO
// editor library: table size, materials, images and detail level used by the GPL ramp mesh file.
#pragma once
#include <functional>
#include <memory>
#include <string>
#include <vector>
#include "parts/Material.h"
#include "core/SceneLayout.h"

// as in VPX physics/physconst.h line 25 (named by the GPL ramp editor extract)
#define HIT_SHAPE_DETAIL_LEVEL 7.0f

class Texture
{
public:
   std::string m_szName;
   int m_width = 0, m_height = 0;
   std::string GetFilePath() const { return m_szName; }
};

class PinTable
{
public:
   float m_left = 0.f, m_top = 0.f, m_right = 952.f, m_bottom = 2162.f;
   bool m_renderSolid = true;
   bool RenderSolid() const { return m_renderSolid; }
   float m_globalDifficulty = 0.f;

   std::vector<std::unique_ptr<Material>> m_materiali;
   std::unique_ptr<Material> m_dummyMaterial = std::make_unique<Material>();
   // empty or unknown name -> the dummy (reserve) material
   Material *GetMaterial(const std::string &name) const
   {
      if (name.empty())
         return m_dummyMaterial.get();
      for (const std::unique_ptr<Material> &m : m_materiali)
         if (m->m_name == name)
            return m.get();
      return m_dummyMaterial.get();
   }

   std::vector<std::unique_ptr<Texture>> m_immagini;
   // empty or unknown name -> nullptr
   Texture *GetImage(const std::string &name) const
   {
      if (name.empty())
         return nullptr;
      for (const std::unique_ptr<Texture> &t : m_immagini)
         if (t->m_szName == name)
            return t.get();
      return nullptr;
   }

   int GetDetailLevel() const { return 10; }

   // editor switches of the VPX table options (the PRO editor draws decals and display reels)
   bool GetDecalsEnabled() const { return true; }
   bool GetEMReelsEnabled() const { return true; }

   // scene layout (SceneLayout::GetSpaceToPlayfieldTransform): identity for playfield space, as in VPX
   SceneLayout &GetSceneLayout() { return m_sceneLayout; }
   const SceneLayout &GetSceneLayout() const { return m_sceneLayout; }
   SceneLayout m_sceneLayout;

   // height of the named surface/ramp piece at (x, y), set by the PRO editor geometry library from the table JSON
   std::function<float(const std::string &, float, float)> m_altezza_superficie;
   float GetSurfaceHeight(const std::string &nome, float x, float y) const
   {
      if (nome.empty() || !m_altezza_superficie)
         return 0.f;
      return m_altezza_superficie(nome, x, y);
   }
};
