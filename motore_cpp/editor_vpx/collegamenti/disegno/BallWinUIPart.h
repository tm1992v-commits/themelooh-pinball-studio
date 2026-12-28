// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part BallWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/ball.h"
class BallWinUIPart : public DisegnatoreBase
{
public:
   Ball* m_ball = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
