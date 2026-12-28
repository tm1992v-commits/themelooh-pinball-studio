// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part SpinnerWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/spinner.h"
class SpinnerWinUIPart : public DisegnatoreBase
{
public:
   Spinner* m_spinner = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
