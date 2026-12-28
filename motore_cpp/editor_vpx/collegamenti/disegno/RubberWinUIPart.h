// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part RubberWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/rubber.h"
class RubberWinUIPart : public DisegnatoreBase
{
public:
   Rubber* m_rubber = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
