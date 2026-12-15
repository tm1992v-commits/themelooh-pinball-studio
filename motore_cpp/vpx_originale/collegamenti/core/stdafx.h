// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN replacement of VPX "core/stdafx.h" (written by us, not copied; GPL-3.0-or-later).
// VPX's stdafx.h pulls the whole program (Windows, COM, player, renderer). Here: only the standard headers and the
// few declarations the GPL physics files use, written only from how those GPL files use them.
#pragma once
#include <cmath>
#include <cfloat>
#include <cstdint>
#include <cstring>
#include <algorithm>
#include <functional>
#include <vector>
#include <string>
#include <mutex>
#include <sstream>
#include <iomanip>
// same rule as VPX core/main.h: SSE on x86, sse2neon (MIT, terze_parti/) on ARM
#if defined(__SSE2__) || defined(__x86_64__) || defined(_M_X64) || defined(_M_AMD64) || defined(__i386__)
   #define ENABLE_SSE_OPTIMIZATIONS
   #include <xmmintrin.h>
#elif (defined(__arm__) || defined(__arm64__) || defined(__aarch64__)) && (!defined(__ARM_ARCH) || __ARM_ARCH >= 7)
   #define ENABLE_SSE_OPTIMIZATIONS
   #include "sse2neon.h"
#endif
#ifdef __SSSE3__
   #include <tmmintrin.h>
#endif
// aligned memory for the kd-tree (physics/kdtree.cpp), same rule as VPX core/main.h (GPLv3+)
#ifdef _WIN32
   #include <malloc.h>
#elif defined(__ANDROID__) // aligned_alloc needs a newer Android API level than the one Godot targets
   #include <malloc.h>
   #define _aligned_malloc(size, align) memalign(align, size)
   #define _aligned_free free
#else
   #include <cstdlib>
   #define _aligned_malloc(size, align) aligned_alloc(align, size)
   #define _aligned_free free
#endif
#include "physics/physconst.h"

#include "core/def_fisica.h"
#include "renderer/typedefs3D.h"
class Ball;   // VPX object model of the ball: not used by our engine (pointer only)
#include "collegamenti_vpx.h"
#include "math/math.h"
#include "physics/hitball.h"
#include "physics/PhysicsEngine.h"
#include "math/MeshUtils.h"
// utils/bulb.cpp (GPLv3+, light fading of VPX) uses the Windows TRUE / FALSE (29/11/2026, luci)
#ifndef TRUE
   #define TRUE 1
#endif
#ifndef FALSE
   #define FALSE 0
#endif
