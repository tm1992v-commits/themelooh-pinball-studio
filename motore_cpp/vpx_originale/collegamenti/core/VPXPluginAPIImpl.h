// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN minimal plugin message API, written only from how the GPL file
// physics/PhysicsEngine.cpp uses it (get/release a message id, broadcast "update physics"). No plugins: no-op.
#pragma once
class VPXPluginAPIImpl
{
public:
   unsigned int GetMsgID(const char *, const char *) { return 0; }
   void ReleaseMsgID(const unsigned int) {}
   void BroadcastVPXMsg(const unsigned int, void *) const {}
};
