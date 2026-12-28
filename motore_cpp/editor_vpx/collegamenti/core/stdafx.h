// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in for VPX core/stdafx.h, written by us (28/12/2026) for the PRO editor library:
// only the standard headers, the SSE block and the declarations the GPL ramp mesh file needs, no physics.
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
using namespace std::string_literals;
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
#include "core/def_fisica.h"
#include "renderer/typedefs3D.h"
#include "core/collegamenti_vpx.h"
#include "math/math.h"
#include "math/MeshUtils.h"
#include "parts/pintable.h"
inline void ShowError(const char *const) {}
typedef uint32_t COLORREF;
#ifndef RGB
#define RGB(r, g, b) ((COLORREF)(((uint8_t)(r)) | ((uint8_t)(g) << 8) | ((uint32_t)(uint8_t)(b) << 16)))
#endif
// VPX paths are std::string here: no conversion is needed (the PRO editor keeps images in memory)
inline std::string PathToUTF8(const std::string &s) { return s; }
#ifndef SAFE_VECTOR_DELETE
#define SAFE_VECTOR_DELETE(x) { if ((x) != nullptr) { delete[] (x); (x) = nullptr; } }
#endif
