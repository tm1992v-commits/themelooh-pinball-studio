// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - VPX lights, see luci_vpx.h. The bodies below are copied from Visual Pinball X
// (https://github.com/vpinball/vpinball, src/parts/light.cpp and light.h, GPLv3+), only adapted to the struct Luce
// (no player, no script events, no light sequencer, no state link, no duration): marked «PE2D» where changed.
// GPL-3.0-or-later.
#include "core/stdafx.h"
#include "utils/bulb.h"
#include "luci_vpx.h"
#include <algorithm>

namespace luci_vpx {

// VPX light.cpp clampLightState
constexpr inline float clampLightState(const float state)
{
   if (state < 0.f) // Legacy script using 'TRUE' for on
      return 1.f;
   if (state == 2.f) // Preserve blinking state
      return 2.f;
   if (state > 1.f) // Legacy script using 255 for on
      return 1.f;
   return state;
}

static bool BlinkOn(const Luce &l) { return l.m_iblinkframe < l.m_rgblinkpattern.length() && l.m_rgblinkpattern[l.m_iblinkframe] == '1'; }

// VPX light.h UpdateBlinker
static void UpdateBlinker(Luce &l, const uint32_t time_msec)
{
   if (l.m_timenextblink <= time_msec)
   {
      l.m_iblinkframe++;
      if (l.m_iblinkframe >= (uint32_t)l.m_rgblinkpattern.length() || l.m_rgblinkpattern[l.m_iblinkframe] == '\0')
         l.m_iblinkframe = 0;
      l.m_timenextblink += l.m_blinkinterval;
   }
}

// VPX light.h RestartBlinker (PE2D: no duration)
static void RestartBlinker(Luce &l, const uint32_t cur_time_msec)
{
   l.m_iblinkframe = 0;
   l.m_timenextblink = cur_time_msec + l.m_blinkinterval;
}

void inizia(Luce &l, uint32_t time_msec)
{
   bulb_init();
   l.m_inPlayState = clampLightState(l.m_inPlayState);
   l.m_iblinkframe = 0;
   if (l.m_inPlayState == LightStateBlinking)
      RestartBlinker(l, time_msec);
   const float state = (l.m_inPlayState == LightStateBlinking) ? (float)BlinkOn(l) : l.m_inPlayState;
   l.m_currentFilamentTemperature = (state < 0.5f) ? 293.0 : 2700.0;
   l.m_currentIntensity = l.m_intensity * l.m_intensity_scale * state;
}

void stato(Luce &l, float newVal, uint32_t time_msec)
{
   if (clampLightState(newVal) != l.m_inPlayState) // state changed???
   {
      l.m_inPlayState = clampLightState(newVal);
      if (l.m_inPlayState == LightStateBlinking)
      {
         l.m_timenextblink = time_msec; // Start pattern right away
         l.m_iblinkframe = 0;           // reset pattern
      }
   }
}

// VPX light.cpp Light::put_Intensity / Light::put_IntensityScale: the current intensity follows at once, no fading.
void forza(Luce &l, float piena)
{
   piena = piena > 0.f ? piena : 0.f;
   if (piena == l.m_intensity * l.m_intensity_scale)
      return;
   l.m_intensity = piena;
   l.m_intensity_scale = 1.f;
   l.m_currentIntensity = piena * ((l.m_inPlayState == LightStateBlinking) ? (float)BlinkOn(l) : l.m_inPlayState);
}

// VPX light.cpp Light::put_BlinkPattern (1091): empty pattern becomes "0"; in play the blinker restarts.
void schema(Luce &l, const std::string &pattern, uint32_t time_msec)
{
   l.m_rgblinkpattern = pattern;
   if (l.m_rgblinkpattern.empty())
      l.m_rgblinkpattern = "0";
   RestartBlinker(l, time_msec);
}

// VPX light.cpp Light::put_BlinkInterval (1110): new interval, next blink at now + interval (frame unchanged).
void intervallo(Luce &l, int val, uint32_t time_msec)
{
   l.m_blinkinterval = (uint32_t)val;
   l.m_timenextblink = time_msec + l.m_blinkinterval;
}

void anima(Luce &l, uint32_t time_msec, float diff_time_msec)
{
   if (l.m_inPlayState == LightStateBlinking)
      UpdateBlinker(l, time_msec);

   const float lightState = (l.m_inPlayState == LightStateBlinking) ? (float)BlinkOn(l) : l.m_inPlayState;
   const float targetIntensity = l.m_intensity * l.m_intensity_scale * lightState;
   if (l.m_currentIntensity != targetIntensity)
   {
      switch (l.m_fader)
      {
      case FADER_NONE: l.m_currentIntensity = targetIntensity; break;
      case FADER_LINEAR:
         if (l.m_currentIntensity < targetIntensity)
         {
            l.m_currentIntensity += l.m_fadeSpeedUp * diff_time_msec;
            if (l.m_currentIntensity > targetIntensity)
               l.m_currentIntensity = targetIntensity;
         }
         else if (l.m_currentIntensity > targetIntensity)
         {
            l.m_currentIntensity -= l.m_fadeSpeedDown * diff_time_msec;
            if (l.m_currentIntensity < targetIntensity)
               l.m_currentIntensity = targetIntensity;
         }
         break;
      case FADER_INCANDESCENT:
      {
         if (l.m_intensity != 0.f && l.m_intensity_scale != 0.f)
         {
            const float inv_fadeSpeed = (l.m_currentIntensity < targetIntensity ? l.m_fadeSpeedUp : l.m_fadeSpeedDown) / (l.m_intensity * l.m_intensity_scale);
            const float remaining_time = std::min(0.5f, diff_time_msec * static_cast<float>(0.001 * 40.0) * inv_fadeSpeed);
            if (lightState != 0.f)
            {
               const float U = 6.3f * sqrtf(sqrtf(lightState));
               l.m_currentFilamentTemperature = bulb_heat_up(BULB_44, l.m_currentFilamentTemperature, remaining_time, U, 0.0f);
            }
            else
               l.m_currentFilamentTemperature = bulb_cool_down(BULB_44, l.m_currentFilamentTemperature, remaining_time);
            l.m_currentIntensity = bulb_filament_temperature_to_emission(BULB_44, (float)l.m_currentFilamentTemperature) * (l.m_intensity * l.m_intensity_scale);
         }
      }
      break;
      }
   }
}

bool accesa(const Luce &l) { return (l.m_inPlayState == LightStateBlinking) ? BlinkOn(l) : (l.m_inPlayState != 0.f); }

}
