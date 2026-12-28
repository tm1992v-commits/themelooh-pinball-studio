// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part DispReelWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/dispreel.h"
class DispReelWinUIPart : public DisegnatoreBase
{
public:
   DispReel* m_dispreel = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
