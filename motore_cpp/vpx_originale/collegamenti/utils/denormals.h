// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN flush-to-zero helper for the FPU of the calling thread, named by the GPL files
// physics/quadtree.cpp (worker threads) and physics/AsyncDynamicQuadTree.cpp (update thread). Same purpose as
// VPX's utils/denormals.h: denormal numbers are very slow; FTZ on x86, FZ on ARM. GPL-3.0-or-later.
#pragma once
#if defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(__SSE__) || defined(__SSE2__)
   #include <xmmintrin.h>
   #define TPS_DENORMALS_X86 1
#endif

inline void set_denormals_flush_to_zero()
{
#ifdef TPS_DENORMALS_X86
   _mm_setcsr(_mm_getcsr() | 0x8000u); // FTZ
#elif defined(__aarch64__)
   unsigned long long fpcr;
   __asm__ __volatile__("mrs %0, fpcr" : "=r"(fpcr));
   fpcr |= (1ull << 24); // FPCR.FZ
   __asm__ __volatile__("msr fpcr, %0" : : "r"(fpcr));
#elif defined(__arm__) && (defined(__ARM_FP) || defined(__ARM_PCS_VFP))
   unsigned int fpscr;
   __asm__ __volatile__("vmrs %0, fpscr" : "=r"(fpscr));
   fpscr |= (1u << 24); // FPSCR.FZ
   __asm__ __volatile__("vmsr fpscr, %0" : : "r"(fpscr));
#endif
}

// Same, for threads we do not create ourselves (the worker threads of the quadtree pool): cheap to call repeatedly.
inline void set_denormals_flush_to_zero_once()
{
   static thread_local bool done = false;
   if (!done)
   {
      done = true;
      set_denormals_flush_to_zero();
   }
}
