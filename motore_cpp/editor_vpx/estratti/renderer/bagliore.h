// license:GPLv3+
// TheMelooh Pinball Studio (TPS) - EXTRACT of Visual Pinball X / VUPIICS (GPLv3+, Copyright (C) the Visual Pinball X
// developers / TheMelooh), copied UNCHANGED by motore_cpp/editor_vpx/estrai.py for the PRO editor (28/12/2026).
// Source lines in src/:
//   renderer/Export2D.cpp 3339-3374 AgX
//   renderer/Export2D.cpp 3378-3385 Reinhard
//   renderer/Export2D.cpp 3389-3397 Filmic
//   renderer/Export2D.cpp 3401-3424 Neutral
//   renderer/Export2D.cpp 3428-3476 Tonemap
//   renderer/Export2D.cpp 3493-3500 FBToneMapVpx
//   renderer/Export2D.cpp 3502-3512 BloomCutoffVpx
//   renderer/Export2D.cpp 3516-3530 BloomSample
//   renderer/Export2D.cpp 3534-3534 BLOOM_REACH
//   renderer/Export2D.cpp 3541-3598 BloomVPX
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

static void AgX(const float* in, float* out)
{
   static const float inset[3][3] = { { 0.544814746488245f, 0.140416948464053f, 0.0888104196149096f }, { 0.373787398372697f, 0.754137554567394f, 0.178871756420858f },
      { 0.0813978551390581f, 0.105445496968552f, 0.732317823964232f } };
   static const float outset[3][3] = { { 1.96488741169489f, -0.299313364904742f, -0.164352742528393f }, { -0.855988495690215f, 1.32639796461980f, -0.238183969428088f },
      { -0.108898916004672f, -0.0270845997150571f, 1.40253671195648f } };
   static float prm[4];
   static bool init = false;
   if (!init)
   {
      PrecompAgXTonemap(prm);
      init = true;
   }
   const float cross = 0.18f, shoulderMax = 1.f - cross;
   float c[3], t[3];
   for (int k = 0; k < 3; k++)
      c[k] = std::max(in[k], 0.f);
   for (int j = 0; j < 3; j++) // row vector times matrix (mul(color, M) in the shader)
      t[j] = c[0] * inset[0][j] + c[1] * inset[1][j] + c[2] * inset[2][j];
   for (float& x : t)
   {
      if (x >= cross)
      {
         const float sl = prm[2] * (x - cross);
         x = sl * (1.f + (x - cross) / prm[3]) / (1.f + sl / shoulderMax) + cross;
      }
      else
      {
         const float p = std::pow(x, prm[0]);
         x = p / (p + prm[1]);
      }
      x = std::min(x, 1.f);
   }
   for (int j = 0; j < 3; j++)
      out[j] = t[0] * outset[0][j] + t[1] * outset[1][j] + t[2] * outset[2][j];
}

static void Reinhard(const float* in, float* out)
{
   constexpr float burnHighlights = 0.25f; // BURN_HIGHLIGHTS (common.sh:257)
   const float l = std::min(in[0] * 0.176204f + in[1] * 0.812985f + in[2] * 0.0108109f, 1000.f); // Y row of CIE RGB to XYZ, MAX_BURST = 1000
   const float k = (l * burnHighlights + 1.f) / (l + 1.f);
   for (int k3 = 0; k3 < 3; k3++)
      out[k3] = in[k3] * k;
}

static void Filmic(const float* in, float* out)
{
   for (int k = 0; k < 3; k++)
   {
      const float c = std::min(in[k], 1000.f);          // min(color, MAX_BURST), fs_pp_tonemap.sc:133
      const float x = std::max(0.f, c - 0.004f);        // fs_pp_tonemap.sc:137
      out[k] = (x * (6.2f * x + 0.5f)) / (x * (6.2f * x + 1.7f) + 0.06f); // fs_pp_tonemap.sc:138
   }
}

static void Neutral(const float* in, float* out)
{
   constexpr float startCompression = 0.8f - 0.04f;
   constexpr float desaturation = 0.15f;
   float c[3] = { in[0], in[1], in[2] };
   const float x = std::min(c[0], std::min(c[1], c[2]));
   const float offset = x < 0.08f ? x - 6.25f * (x * x) : 0.04f;
   for (float& v : c)
      v -= offset;
   const float peak = std::max(c[0], std::max(c[1], c[2]));
   if (peak < startCompression)
   {
      for (int k = 0; k < 3; k++)
         out[k] = c[k];
      return;
   }
   const float d = 1.f - startCompression;
   const float newPeak = 1.f - (d * d) / (peak + (d - startCompression));
   const float inv_g = desaturation * (peak - newPeak) + 1.f;
   const float w = newPeak / (inv_g * peak);
   const float n = newPeak - newPeak / inv_g;
   for (int k = 0; k < 3; k++)
      out[k] = n + c[k] * w;
}

static void Tonemap(const float* c, uint8_t* o)
{
   float v[3];
   const float e = s_pic.esposizione * s_pic.luminosita; // exposure, fs_pp_tonemap.sc:452, then the extra brightness of the 2D settings
   const float in[3] = { c[0] * e, c[1] * e, c[2] * e };
   switch (s_pic.mapper)
   {
   case TM_REINHARD:
      Reinhard(in, v);
      for (float& x : v) // linear to sRGB (saturate then FBGamma, fs_pp_tonemap.sc:559-572)
      {
         x = std::clamp(x, 0.f, 1.f);
         x = x <= 0.0031308f ? x * 12.92f : 1.055f * std::pow(x, 1.f / 2.4f) - 0.055f;
      }
      break;
   case TM_FILMIC:
      Filmic(in, v);
      for (float& x : v)
         x = std::clamp(x, 0.f, 1.f); // already gamma encoded
      break;
   case TM_NEUTRAL:
      Neutral(in, v);
      for (float& x : v)
      {
         x = std::clamp(x, 0.f, 1.f);
         x = std::pow(x, 1.f / 2.2f); // FBGamma22 (common.sh:370), not sRGB
      }
      break;
   default: // TM_AGX
      AgX(in, v);
      for (float& x : v)
      {
         x = std::clamp(x, 0.f, 1.f);
         x = x <= 0.0031308f ? x * 12.92f : 1.055f * std::pow(x, 1.f / 2.4f) - 0.055f;
      }
      break;
   }
   if (s_pic.saturazione != 1.f)
   {
      const float l = 0.2126f * v[0] + 0.7152f * v[1] + 0.0722f * v[2];
      for (float& x : v)
         x = l + (x - l) * s_pic.saturazione;
   }
   for (int k = 0; k < 3; k++)
   {
      const float x = (v[k] - 0.5f) * s_pic.contrasto + 0.5f;
      o[k] = (uint8_t)std::clamp(x * 255.f + 0.5f, 0.f, 255.f);
   }
}

static void FBToneMapVpx(const float* const c, float* const o)
{
   constexpr float BURN_HIGHLIGHTS = 0.25f; // common.sh:257
   const float l = c[0] * 0.176204f + c[1] * 0.812985f + c[2] * 0.0108109f; // common.sh:386 (FBToneMap has no MAX_BURST clamp)
   const float k = (l * BURN_HIGHLIGHTS + 1.f) / (l + 1.f);
   for (int i = 0; i < 3; i++)
      o[i] = c[i] * k;
}

static void BloomCutoffVpx(const float* const c, float* const o)
{
   constexpr float Threshold = 2.5f, SoftThreshold = 1.f; // fs_pp_bloom.sc:37-38
   constexpr float Knee = Threshold * SoftThreshold;
   const float brightness = std::max(c[0], std::max(c[1], c[2]));                  // fs_pp_bloom.sc:41
   float soft = std::clamp(brightness - (Threshold - Knee), 0.f, 2.f * Knee);      // fs_pp_bloom.sc:42-44
   soft *= soft * (1.f / (4.f * Knee + 0.00001f));                                 // fs_pp_bloom.sc:45
   const float contribution = std::max(soft, brightness - Threshold) / std::max(brightness, 0.00001f); // fs_pp_bloom.sc:46
   for (int i = 0; i < 3; i++)
      o[i] = c[i] * contribution; // fs_pp_bloom.sc:47
}

static void BloomSample(const float* const src, const int w, const int h, const float x, const float y, float* const o)
{
   const float fx0 = x - 0.5f, fy0 = y - 0.5f;
   const int ix = (int)std::floor(fx0), iy = (int)std::floor(fy0);
   const float fx = fx0 - (float)ix, fy = fy0 - (float)iy;
   const int xa = std::clamp(ix, 0, w - 1), xb = std::clamp(ix + 1, 0, w - 1);
   const int ya = std::clamp(iy, 0, h - 1), yb = std::clamp(iy + 1, 0, h - 1);
   for (int k = 0; k < 3; k++)
   {
      const float a = src[((size_t)ya * w + xa) * 3 + k], b = src[((size_t)ya * w + xb) * 3 + k];
      const float c = src[((size_t)yb * w + xa) * 3 + k], d = src[((size_t)yb * w + xb) * 3 + k];
      const float top = a + (b - a) * fx, bot = c + (d - c) * fx;
      o[k] = top + (bot - top) * fy;
   }
}

static constexpr float BLOOM_REACH = 18.26884f;

static void BloomVPX(const float* const src, const int w, const int h, const float fpX, const float fpY, const float strength, std::vector<float>& out)
{
   out.assign((size_t)w * h * 3, 0.f);
   if (w <= 0 || h <= 0 || !(strength > 0.f) || !(fpX > 0.f) || !(fpY > 0.f))
      return;
   const int bw = std::max(1, (int)std::lround((double)w / (double)fpX)), bh = std::max(1, (int)std::lround((double)h / (double)fpY));
   // 1) Bloom Cut Off: 4 taps at one texel of the baked image, then FBToneMap, the cutoff and the strength
   std::vector<float> bloom((size_t)bw * bh * 3);
   for (int y = 0; y < bh; y++)
      for (int x = 0; x < bw; x++)
      {
         const float px = ((float)x + 0.5f) * (float)w / (float)bw; // center of the bloom texel, in baked pixels
         const float py = ((float)y + 0.5f) * (float)h / (float)bh;
         float sum[3] = { 0.f, 0.f, 0.f }, t[3];
         for (int sx = -1; sx <= 1; sx += 2) // (v - wh), (v + wh), (v + (wx, -wy)), (v + (-wx, wy)): the 4 corners
            for (int sy = -1; sy <= 1; sy += 2)
            {
               BloomSample(src, w, h, px + (float)sx, py + (float)sy, t);
               for (int k = 0; k < 3; k++)
                  sum[k] += t[k];
            }
         for (int k = 0; k < 3; k++)
            sum[k] *= 0.25f;
         float tm[3], cut[3];
         FBToneMapVpx(sum, tm);
         BloomCutoffVpx(tm, cut);
         for (int k = 0; k < 3; k++)
            bloom[((size_t)y * bw + x) * 3 + k] = std::max(0.f, cut[k]) * strength; // fs_pp_bloom.sc:47-48 (gl_FragColor)
      }
   // 2) gaussian blur: the exact kernel of fs_pp_blur.sc BLUR_39 (no center tap, both sides of every offset)
   static constexpr float OFF[10] = { 0.66063f, 2.46625f, 4.43946f, 6.41301f, 8.38706f, 10.36173f, 12.33715f, 14.31341f, 16.29062f, 18.26884f };
   static constexpr float WGT[10] = { 0.13669f, 0.15600f, 0.10738f, 0.05971f, 0.02682f, 0.00973f, 0.00285f, 0.00067f, 0.00013f, 0.00002f };
   std::vector<float> tmp((size_t)bw * bh * 3), blur((size_t)bw * bh * 3);
   for (int pass = 0; pass < 2; pass++) // 0 = horizontal (into tmp), 1 = vertical (into blur), as DrawGaussianBlur
   {
      const float* const from = pass == 0 ? bloom.data() : tmp.data();
      float* const to = pass == 0 ? tmp.data() : blur.data();
      for (int y = 0; y < bh; y++)
         for (int x = 0; x < bw; x++)
         {
            float acc[3] = { 0.f, 0.f, 0.f }, a[3], b[3];
            for (int i = 0; i < 10; i++)
            {
               const float ox = pass == 0 ? OFF[i] : 0.f, oy = pass == 0 ? 0.f : OFF[i];
               BloomSample(from, bw, bh, (float)x + 0.5f + ox, (float)y + 0.5f + oy, a);
               BloomSample(from, bw, bh, (float)x + 0.5f - ox, (float)y + 0.5f - oy, b);
               for (int k = 0; k < 3; k++)
                  acc[k] += (a[k] + b[k]) * WGT[i];
            }
            memcpy(&to[((size_t)y * bw + x) * 3], acc, sizeof(acc));
         }
   }
   // 3) back to the baked resolution, bilinear as the tonemap pass does (texStereoNoLod(tex_bloom, v_texcoord0))
   for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++)
         BloomSample(blur.data(), bw, bh, ((float)x + 0.5f) * (float)bw / (float)w, ((float)y + 0.5f) * (float)bh / (float)h,
            &out[((size_t)y * w + x) * 3]);
}
