// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal stand-in for the VPX measurement hooks named by the GPL physics cycle
// (PhysicsEngine::UpdatePhysics): nothing is measured or exported here (our measurements live in the editor).
#pragma once
class Export2D
{
public:
   static void MeasureBeforeCycle() {}
   static void MeasureStep() {}
};
