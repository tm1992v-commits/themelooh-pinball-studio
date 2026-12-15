// license:GPLv3+
// EXTRACT of Visual Pinball X src/core/def.h (GPLv3+, Copyright (C) The Visual Pinball X developers), made by
// Pinball Editor 2D on 2026-11-29: only the math helpers used by the physics files, copied UNCHANGED (line ranges
// 151-233, 395-404, 512-596, 636-651 [mwc64x branch], 717-754 of VPX commit fd4f548). Windows, COM, file and
// string parts left out. The few lines added by us are marked «PE2D».
#pragma once
#include <cstdint>
#include <cassert>
#include <vector>
#include <string>
#include <bit>
using std::vector;
using std::string;
#ifndef __forceinline  // PE2D
#define __forceinline inline __attribute__((always_inline))  // PE2D
#endif  // PE2D
#define CONSTEXPR constexpr  // PE2D (VPX: same value for gcc >= 12)
template <typename T>
constexpr __forceinline T min(const T x, const T y)
{
   return x < y ? x : y;
}
template <typename T>
constexpr __forceinline T max(const T x, const T y)
{
   return x < y ? y : x;
}
#if 0 // a bit slower nowadays
template <>
__forceinline float min<float>(const float x, const float y)
{
   return _mm_cvtss_f32(_mm_min_ss(_mm_set_ss(x),_mm_set_ss(y)));
}
template <>
__forceinline float max<float>(const float x, const float y)
{
   return _mm_cvtss_f32(_mm_max_ss(_mm_set_ss(x),_mm_set_ss(y)));
}
template <>
__forceinline double min<double>(const double x, const double y)
{
   return _mm_cvtsd_f64(_mm_min_sd(_mm_set_sd(x),_mm_set_sd(y)));
}
template <>
__forceinline double max<double>(const double x, const double y)
{
   return _mm_cvtsd_f64(_mm_max_sd(_mm_set_sd(x),_mm_set_sd(y)));
}
#endif

template <typename T>
constexpr __forceinline T clamp(const T x, const T mn, const T mx)
{
   assert(!(mx < mn));
   return max(min(x,mx),mn);
}

template <typename T>
constexpr __forceinline T lerp(const T x1, const T x2, const float alpha)
{
   return (1.f - alpha) * x1 + alpha * x2;
}

constexpr __forceinline int clamp(const int x, const int mn, const int mx)
{
   assert(mn <= mx);
   return max(min(x,mx),mn);
}

template <typename T>
constexpr __forceinline T saturate(const T x)
{
   return max(min(x,T{1}),T{0});
}

template <typename T>
constexpr __forceinline T smoothstep(const T edge0, const T edge1, T x)
{
   if (edge0 == edge1)
      return (x >= edge0) ? T{1} : T{0};
   x = (x - edge0) / (edge1 - edge0);
   x = saturate(x);
   return x * x * (T{3} - T{2} * x);
}

template <typename T>
inline void RemoveFromVectorSingle(vector<T>& v, const T& val)
{
   if (auto it = std::ranges::find(v, val); it != v.end())
      v.erase(it);
}

template <typename T>
inline int FindIndexOf(const vector<T>& v, const T& val)
{
   if (auto it = std::ranges::find(v, val); it != v.end())
      return static_cast<int>(it - v.begin());
   return -1;
}

#ifndef M_PI
#define M_PI 3.14159265358979323846 // Same as the Windows SDK's (=full double precision)
#endif

#ifndef M_PIf
#define M_PIf 3.1415926535897932384626433832795f
#endif

#define ANGTORAD(x) ((x) * (float)(M_PI/180.0))
#define RADTOANG(x) ((x) * (float)(180.0/M_PI))
#ifndef __clang__
  #include <bit>
  #define double_as_int64(x) std::bit_cast<int64_t>(x)
  #define float_as_int(x) std::bit_cast<int32_t>(x)
  #define float_as_uint(x) std::bit_cast<uint32_t>(x)
  #define half_as_short(x) std::bit_cast<int16_t>(x)
  #define half_as_ushort(x) std::bit_cast<uint16_t>(x)
  #define int_as_float(x) std::bit_cast<float>(x)
  #define uint_as_float(x) std::bit_cast<float>(x)
  #define short_as_half(x) std::bit_cast<_Float16>(x)
  #define ushort_as_half(x) std::bit_cast<_Float16>(x)
#else // for whatever reason apple/clang is special again
  #define double_as_int64(x) __builtin_bit_cast(int64_t, x)
  #define float_as_int(x) __builtin_bit_cast(int32_t, x)
  #define float_as_uint(x) __builtin_bit_cast(uint32_t, x)
  #define half_as_short(x) __builtin_bit_cast(int16_t, x)
  #define half_as_ushort(x) __builtin_bit_cast(uint16_t, x)
  #define int_as_float(x) __builtin_bit_cast(float, x)
  #define uint_as_float(x) __builtin_bit_cast(float, x)
  #define short_as_half(x) __builtin_bit_cast(_Float16, x)
  #define ushort_as_half(x) __builtin_bit_cast(_Float16, x)
#endif

constexpr __forceinline bool infNaN(const float a)
{
   return ((float_as_int(a) & 0x7F800000) == 0x7F800000);
}
constexpr __forceinline bool infNaN(const double a)
{
   return ((double_as_int64(a) & 0x7FF0000000000000ULL) == 0x7FF0000000000000ULL);
}

constexpr __forceinline bool inf(const float a)
{
   return ((float_as_int(a) & 0x7FFFFFFF) == 0x7F800000);
}

constexpr __forceinline bool NaN(const float a)
{
   return (((float_as_int(a) & 0x7F800000) == 0x7F800000) && ((float_as_int(a) & 0x007FFFFF) != 0));
}

constexpr __forceinline bool deNorm(const float a)
{
   return (((float_as_int(a) & 0x7FFFFFFF) < 0x00800000) && (a != 0.0f));
}

constexpr __forceinline bool sign(const float a)
{
   return (float_as_int(a) & 0x80000000) == 0x80000000;
}

constexpr __forceinline float sgn(const float a)
{
   return (a > 0.f) ? 1.f : ((a < 0.f) ? -1.f : 0.f);
}

#if !defined(_MSC_VER) && !defined(_rotl) //!!
#define _rotl(x,y)  (((x) << (y)) | ((x) >> (-(y) & 31)))
#endif

#if !defined(_MSC_VER) && !defined(_rotr) //!!
#define _rotr(x,y)  (((x) >> (y)) | ((x) << (-(y) & 31)))
#endif

__forceinline unsigned int swap_byteorder(unsigned int x)
{
#if defined(__GNUC__) || defined(__clang__)
   return __builtin_bswap32(x);
#elif defined(_MSC_VER)
   return _byteswap_ulong(x);
#else
   x = ((x << 8) & 0xFF00FF00u) | ((x >> 8) & 0xFF00FFu);
   return (x << 16) | (x >> 16);
#endif
}

constexpr __forceinline float map_u32_to_unifloat(const unsigned int u) // places all the bits of an (equidistant) u32 number exactly into the matching f32 slots/ranges. For all fp numbers >=1/256 there will be duplicates, but there is no way around that, as not all 32bits can fit perfectly by design (23bit mantissa per exponent)
{
#if 0 // platforms that offer a single-op rounding towards 0 (or neginf) could use this:
    return __uint2float_rz(u) * 2.3283064365386962890625e-10f; // 0x1p-32
#else
    return static_cast<float>(u & ~(u >> 24)) * 2.3283064365386962890625e-10f; // 0x1p-32
#endif
}

// via https://cas.ee.ic.ac.uk/people/dt10/research/rngs-gpu-mwc64x.html

extern uint64_t mwc64x_state;

constexpr __forceinline unsigned int mwc64x(uint64_t& s)
{
   constexpr unsigned int m = 4294883355u;
   const unsigned int c = (unsigned int)(s >> 32), x = (unsigned int)s;

   s = x * ((uint64_t)m) + c;
   return x ^ c;
}

__forceinline float rand_mt_01()  { return map_u32_to_unifloat(mwc64x(mwc64x_state)); } // [0..1)
__forceinline float rand_mt_m11() { return (float)((int)mwc64x(mwc64x_state) >> (32-25)) * 0.000000059604644775390625f; } // [-1..1)
#define MMTOVPU(x)     ((x) * (float)(50. / (25.4 * 1.0625)))
#define CMTOVPU(x)     ((x) * (float)(50. / (2.54 * 1.0625)))
#define MTOVPU(x)      ((x) * (float)(50. / (0.0254 * 1.0625)))
#define VPUTOMM(x)     ((x) * (float)(25.4 * 1.0625 / 50.))
#define VPUTOCM(x)     ((x) * (float)(2.54 * 1.0625 / 50.))
#define VPUTOM(x)      ((x) * (float)(0.0254 * 1.0625 / 50.))
#define INCHESTOVPU(x) ((x) * (float)(50. / 1.0625))
#define VPUTOINCHES(x) ((x) * (float)(1.0625 / 50.))

// Conversions to/from VP time units  (1 VPT = 10ms)
#define STOVPT(x) ((x) * 0.01f)
#define VPTTOS(x) ((x) / 0.01f)
#define MS2TOVPUVPT2(x) (MTOVPU(x) * STOVPT(STOVPT(1.0f))) // m/s^2 to VPU/VPT^2
#define VPUVPT2TOMS2(x) (VPUTOM(x) * VPTTOS(VPTTOS(1.0f))) // VPU/VPT^2 to m/s^2


constexpr __forceinline float vpUnitsToInches(const float value) {
   return VPUTOINCHES(value);
   // return value * 0.0212765f;
}

constexpr __forceinline float inchesToVPUnits(const float value)
{
   return INCHESTOVPU(value);
   //return value * (float)(1.0 / 0.0212765);
}

constexpr __forceinline float vpUnitsToMillimeters(const float value)
{
   return VPUTOMM(value);
   //return value * 0.540425f;
}

constexpr __forceinline float millimetersToVPUnits(const float value)
{
   return MMTOVPU(value);
   // return value * (float)(1.0 / 0.540425);
}
