// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX application object, only the query the GPL file
// physics/quadtree.cpp makes to size its worker pool. GPL-3.0-or-later.
#pragma once
#include <thread>

class VPApp
{
public:
   int GetLogicalNumberOfProcessors() const
   {
      const unsigned n = std::thread::hardware_concurrency();
      return n > 0 ? (int)n : 1;
   }
};

extern VPApp *g_app;
