// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part LightWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/light.h"
class LightWinUIPart : public DisegnatoreBase
{
public:
   Light* m_light = nullptr;
   int m_centerPart = 0;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
   void RenderOutline(Sur* const psur);
};
