// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal Player for the ORIGINAL VUPIICS physics cycle (physics/PhysicsEngine.cpp,
// GPLv3+), written only from how that GPL file uses the player: clock published to the physics, input stubs,
// script timers hook (FireTimers), profilers, plugin message API. The VPX Player itself pulls the whole program
// (window, renderer, script engine, COM) and is never opened or copied.
// The time is given from the outside by MotoreVPX (fixed 1 ms steps): the player runs in CaptureAttract mode,
// the mode VUPIICS uses to capture a table with fixed timestamps instead of following the wall clock.
#pragma once
#include <cstdint>
#include <memory>
#include <vector>
#include "math/vector.h"
#include "input/PlungerHandler.h"
#include "physics/cabinet/NudgeHandler.h"
#include "core/VPXPluginAPIImpl.h"

class Ball;
class LiveUI;

// mouse control of a ball (VPX LiveUI): our player has none (PhysicsEngine::GetBallControl returns nullptr)
class BallControl
{
public:
   Ball *GetDraggedBall() const { return nullptr; }
   Vertex3Ds GetDraggedBallTarget() const { return Vertex3Ds(0.f, 0.f, 0.f); }
   void SetDraggedBall(Ball *) {}
   Ball *GetSelectedBall() const { return nullptr; }
   void ReleaseDragTarget() {}
};

// frame profiler of VPX: our player only needs the calls to compile and return zero times
class FrameProfiler
{
public:
   enum Section : int { PROFILE_PHYSICS = 0, PROFILE_SLEEP = 1, PROFILE_SCRIPT = 2 };
   void EnterProfileSection(const int) {}
   void ExitProfileSection() {}
   uint32_t Get(const int) const { return 0; }
   uint32_t GetPrev(const int) const { return 0; }
};

// input of the VPX player (keyboard, nudge, plunger, rumble): our engine has no player input. The plunger is moved
// by the table script (Plunger.PullBack / Fire), the cabinet has no accelerometer (zero acceleration).
class PinInput
{
public:
   PinInput() : m_plungerHandler(std::make_unique<PlungerHandler>()) { m_azioni.resize(1); } // one empty launch action slot
   void ProcessInput() {}
   void PlayNudgeRumble(const Vertex2D &) {}
   void PlayBallBallRumble(const float) {}
   void PlaySlingshotRumble() {}
   void PlayFlipperContactRumble(const float) {}
   void PlayPlungerRumble(const float) {}
   void PlayPlungerLaunchRumble(const float) {}
   // G2c (18/12/2026): Bumper::UpdateAnimation (VUPIICS parts/bumper.cpp:569, GPLv3+) calls it on every hit: our
   // engine has no controller, so no vibration (the call stays in the copied code, same as VUPIICS).
   void PlayBumperRumble() {}

   std::unique_ptr<PlungerHandler> m_plungerHandler;
   NudgeHandler *m_nudgeHandler = &m_nudge;
   NudgeHandler m_nudge;

   // launch ball button: our engine has none (the slot exists but is empty, so GetLaunchBallAction is nullptr)
   const std::vector<std::unique_ptr<InputAction>> &GetInputActions() const { return m_azioni; }
   unsigned int GetLaunchBallActionId() const { return 0; }

private:
   std::vector<std::unique_ptr<InputAction>> m_azioni;
};

class PinTable;

class Player
{
public:
   // 25/12/2026: read only by BoxModelKeyboardNudge (physics/cabinet/KeyboardNudge.cpp), which our NudgeHandler never creates
   PinTable *m_ptable = nullptr;
   // VPX play modes: CaptureAttract runs the physics on the timestamps the caller gives (no wall clock)
   enum class PlayMode : int { Normal, CaptureAttract };

   Player() { m_renderProfiler = &m_profilerRender; }
   bool IsPlaying() const { return true; }
   void SetPlayState(const bool) {}
   VideoSyncMode GetVideoSyncMode() const { return m_playMode == PlayMode::CaptureAttract ? VideoSyncMode::VSM_NONE : m_videoSync; }

   // Script timers of the table (VPX Player::FireTimers). Ready hook: our bridge plugs its per-step table
   // callbacks here (today: the speed limiter of the table script; later the script timers).
   virtual void FireTimers(const int parm)
   {
      if (m_su_timer)
         m_su_timer(m_utente_timer, parm);
   }
   void (*m_su_timer)(void *utente, int parm) = nullptr;
   void *m_utente_timer = nullptr;

   // time published by PhysicsEngine::UpdatePhysics (m_time_sec is in seconds, m_time_msec in milliseconds)
   double m_time_sec = 0.0;
   uint32_t m_time_msec = 0;
   uint64_t m_timeUpdateTimeStamp = 0;

   // DJRobX latency code and single step request: off (we step one physics millisecond per call)
   int m_minphyslooptime = 0;
   int m_fps = 60;
   bool m_step = false;
   bool m_noTimeCorrect = false;

   PlayMode m_playMode = PlayMode::CaptureAttract;
   VideoSyncMode m_videoSync = VideoSyncMode::VSM_NONE;

   // ball doing the collision (g_pplayer->m_pactiveball in PhysicsEngine::PhysicsSimulateCycle): points to our
   // object-model ball (collegamenti/parts/ball.h), which carries the ball id known to the bridge.
   // 2026-12-17: a small holder instead of a bare pointer, so the bridge can observe the assignment that VPX makes right
   // before every collision (osserva: collision log, ponte/mondo_vpx.cpp); it reads and compares like Ball*.
   struct PallaAttiva
   {
      Ball *p = nullptr;
      static inline void (*osserva)(Ball *) = nullptr;
      PallaAttiva &operator=(Ball *b) { p = b; if (osserva != nullptr && b != nullptr) osserva(b); return *this; }
      operator Ball *() const { return p; }
      Ball *operator->() const { return p; }
   };
   PallaAttiva m_pactiveball;

   PinInput m_pininput;
   FrameProfiler m_logicProfiler;
   FrameProfiler m_profilerRender;
   FrameProfiler *m_renderProfiler = nullptr;
   VPXPluginAPIImpl m_pluginAPI;
   LiveUI *m_liveUI = nullptr; // no LiveUI: no ball control, no interactive picking
};

extern Player *g_pplayer;
