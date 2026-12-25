// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - VPX lights (2026-11-29, point D): state, blinking and fading of every light of a table, with
// the logic of VPX Light::UpdateAnimation / UpdateBlinker / RestartBlinker / setInPlayState (src/parts/light.cpp and
// light.h, GPLv3+, copied in luci_vpx.cpp) and the ORIGINAL bulb model (vpx/utils/bulb.cpp, unchanged).
// Our own bridge, GPL-3.0-or-later.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace luci_vpx {

enum Fader { FADER_NONE = 0, FADER_LINEAR = 1, FADER_INCANDESCENT = 2 }; // as VPX light.h
constexpr float LightStateBlinking = 2.f;                                // as VPX light.h

struct Luce
{
   // data of the light (VPX LightData)
   float m_intensity = 1.f, m_intensity_scale = 1.f;
   int m_fader = FADER_LINEAR;
   float m_fadeSpeedUp = 0.2f, m_fadeSpeedDown = 0.2f;
   std::string m_rgblinkpattern = "10";
   uint32_t m_blinkinterval = 125;
   // play state (VPX Light members)
   float m_inPlayState = 0.f;
   float m_currentIntensity = 0.f;
   double m_currentFilamentTemperature = 293.0;
   uint32_t m_timenextblink = 0, m_iblinkframe = 0;
};

void inizia(Luce &l, uint32_t time_msec);                        // as Light::RenderSetup (state at start)
void stato(Luce &l, float stato, uint32_t time_msec);            // as Light::setInPlayState (0..1, 2 = blinking)
void forza(Luce &l, float piena);                                 // as Light::put_Intensity / put_IntensityScale (product of the two)
void schema(Luce &l, const std::string &pattern, uint32_t time_msec); // as Light::put_BlinkPattern
void intervallo(Luce &l, int intervallo, uint32_t time_msec);    // as Light::put_BlinkInterval
void anima(Luce &l, uint32_t time_msec, float diff_time_msec);   // as Light::UpdateAnimation
bool accesa(const Luce &l);                                      // as Light::GetInPlayStateBool

}
