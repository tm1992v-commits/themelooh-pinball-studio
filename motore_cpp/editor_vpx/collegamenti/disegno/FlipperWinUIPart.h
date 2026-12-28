// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part FlipperWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/flipper.h"
class FlipperWinUIPart : public DisegnatoreBase
{
public:
   Flipper* m_flipper = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
