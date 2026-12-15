// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal vertex type named by VPX math/matrix.h (mesh transform helpers, unused by the
// physics). Field names taken from how matrix.h uses them. No renderer. GPL-3.0-or-later.
#pragma once
#include <cstdint>
struct Vertex3D_NoTex2 { float x, y, z; float nx, ny, nz; float tu, tv; };
typedef uint16_t WORD;
struct RECT { long left, top, right, bottom; };
