// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal vertex type named by VPX math/matrix.h (mesh transform helpers, unused by the
// physics) and the video sync modes named by PhysicsEngine.cpp. No renderer. GPL-3.0-or-later.
#pragma once
#include <cstdint>
struct Vertex3D_NoTex2 { float x, y, z; float nx, ny, nz; float tu, tv; };
typedef uint16_t WORD;
struct RECT { long left, top, right, bottom; };
// timing mode of the player (PhysicsEngine::UpdatePhysics: only VSM_FRAME_PACING is named by the GPL cycle)
enum class VideoSyncMode : int { VSM_NONE = 0, VSM_FRAME_PACING = 1, VSM_ADAPTIVE_VSYNC = 2 };
