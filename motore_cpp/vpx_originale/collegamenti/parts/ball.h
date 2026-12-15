// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN stand-in for the VPX ball part, only the debug-drawing helper named by hitball.cpp
// (nothing is drawn: our editor draws in Godot). GPL-3.0-or-later.
#pragma once
#include <functional>
class AntiStretchHelper final
{
public:
   template <typename P> bool computeProjBounds(P, float, float, float, float, float&, float&, float&, float&) const { return true; }
};
