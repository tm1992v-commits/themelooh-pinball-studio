// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN replacement of VPX "core/stdafx.h" (written by us, not copied; GPL-3.0-or-later).
// VPX's stdafx.h pulls the whole program (Windows, COM, player, renderer). Here: only the standard headers and the
// few declarations the GPL physics files use, written only from how those GPL files use them.
#pragma once
#include <cassert>
#include <cmath>
#include <cfloat>
#include <cstdint>
#include <cstring>
#include <algorithm>
#include <chrono>
#include <functional>
#include <memory>
#include <string>
#include <mutex>
#include <sstream>
#include <iomanip>
#include <thread>
#include <vector>
using namespace std::string_literals; // "..."s of the GPL files (AsyncDynamicQuadTree.cpp)
// same rule as VPX core/stdafx.h: script timers fire on every physics step, not once per rendered frame
#define ACCURATETIMERS
#define MAX_TIMERS_MSEC_OVERALL 5 // amount of msecs that all timers combined can take per frame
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
// aligned memory for the kd-tree and the quadtree (physics/kdtree.cpp, quadtree.cpp), same rule as VPX core/main.h (GPLv3+)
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
#include "core/collegamenti_vpx.h"
#include "math/math.h"
#include "parts/ball.h"
#include "physics/hitball.h"
#include "physics/hitable.h"
#include "physics/PhysicsEngine.h"
#include "math/MeshUtils.h"
#include "parts/pintable.h"
#include "core/player.h"
// utils/bulb.cpp (GPLv3+, light fading of VPX) uses the Windows TRUE / FALSE (29/11/2026, luci)
#ifndef TRUE
   #define TRUE 1
#endif
#ifndef FALSE
   #define FALSE 0
#endif
// small helpers of VPX core/main.h named by the GPL physics files (PhysicsEngine.cpp, AsyncDynamicQuadTree.cpp)
inline uint64_t usec()
{
   return (uint64_t)std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
}
inline void uSleep(const uint64_t usecToSleep)
{
   std::this_thread::sleep_for(std::chrono::microseconds(usecToSleep));
}
inline void SetThreadName(const std::string &) {}
// error message of the GPL files (VPX core/def.h: void ShowError(const char* const sz)). PE2D (F2b, ramp): only
// Ramp::PhysicSetup names it, for a ramp kind the table format does not have; our engine has no dialog, so the
// message is dropped (as the VPX logs are: utils/Logger.h)
inline void ShowError(const char *const) {}
