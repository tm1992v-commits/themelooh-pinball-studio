// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part TimerWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/timer.h"
class TimerWinUIPart : public DisegnatoreBase
{
public:
   Timer* m_timer = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
