// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the VPX editor part TriggerWinUIPart.
#pragma once
#include "disegno/editor_finto.h"
#include "parts/trigger.h"
class TriggerWinUIPart : public DisegnatoreBase
{
public:
   Trigger* m_trigger = nullptr;
   void UIRenderPass1(Sur* const psur);
   void UIRenderPass2(Sur* const psur);
};
