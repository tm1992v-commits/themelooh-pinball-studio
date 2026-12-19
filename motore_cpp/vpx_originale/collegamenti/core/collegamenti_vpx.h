// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - our own small declarations used by the GPL VPX physics files (GPL-3.0-or-later).
// In VPX they live in files that pull the whole program (COM events, editor objects). Here they are minimal:
// events are forwarded to our engine through a callback (ponte_vpx).
#pragma once
#include <vector>
#include <cstdint>
// Event ids fired by the physics files. Our own numbering: the bridge maps them to our engine events.
enum { DISPID_HitEvents_Hit = 1, DISPID_HitEvents_Unhit = 2, DISPID_LimitEvents_EOS = 3, DISPID_LimitEvents_BOS = 4,
       DISPID_SpinnerEvents_Spin = 5, DISPID_TargetEvents_Dropped = 6, DISPID_TargetEvents_Raised = 7,
       DISPID_SurfaceEvents_Slingshot = 8, DISPID_FlipperEvents_Collide = 9,
       // G2c (18/12/2026): the number VUPIICS uses for DISPID_AnimateEvents_Animate (core/dispid.h:103), fired by
       // Bumper::UpdateAnimation and Trigger::UpdateAnimation (parts/bumper.cpp, parts/trigger.cpp, GPLv3+).
       DISPID_AnimateEvents_Animate = 1404 };
// Gate kinds. Values = the numbers VPX itself writes in the table data ("DrawStyle" of a gate in the exported pack),
// order as in the GPL src/parts/gate.cpp range check (GateWireW first, GateLongPlate last).
enum GateType { GateWireW = 1, GateWireRectangle = 2, GatePlate = 3, GateLongPlate = 4 };
// Part kinds of the VPX table format (ItemTypeEnum of core/ieditable.h): only the ones the physics files test
// (eItemBall) and the table itself (eItemTable); the numbers are the format's ones.
enum ItemTypeEnum : uint32_t
{
   eItemSurface = 0, eItemFlipper, eItemTimer, eItemPlunger, eItemTextbox, eItemBumper, eItemTrigger, eItemLight,
   eItemKicker, eItemDecal, eItemGate, eItemSpinner, eItemRamp, eItemTable, eItemLightCenter, eItemDragPoint,
   eItemCollection, eItemDispReel, eItemLightSeq, eItemPrimitive, eItemFlasher, eItemRubber, eItemHitTarget,
   eItemBall, eItemPartGroup,
   eItemInvalid = 0xFFFFFFFFu
};
class PinTable;
class IHitable;
class HitBall;
class Ball;
class IObjectWriter; // PE2D: named by the GPL math/dragpoint.h declarations (file saving is not used here)
class IObjectReader; // PE2D: named by the GPL math/dragpoint.h declarations (file loading is not used here)
// Base of a part as seen by the physics (in VPX: the editable part). PE2D: it also carries the part's collision
// interface (IHitable) that PhysicsEngine collects the colliders from, and the part kind the engine tests.
class IEditable
{
public:
   virtual ~IEditable() = default;
   virtual IHitable *GetIHitable() { return m_hitable; }
   virtual const IHitable *GetIHitable() const { return m_hitable; }
   virtual ItemTypeEnum GetItemType() const { return eItemInvalid; }
   IHitable *m_hitable = nullptr;   // PE2D: set by the bridge when the part is created
   // PE2D: the table a part belongs to (as in VPX IEditable::GetPTable, named by the GPL math/dragpoint.h)
   PinTable *m_ptable = nullptr;
   PinTable *GetPTable() { return m_ptable; }
   const PinTable *GetPTable() const { return m_ptable; }
};
// Receiver of the events fired by a hit object (in VPX: the scriptable part).
using EventoVPX = void (*)(void* chi, int dispid, float valore);
class IFireEvents
{
public:
   virtual ~IFireEvents() = default;
   float m_currentHitThreshold = 0.f;
   EventoVPX m_evento = nullptr;  // PE2D: set by the bridge
   void* m_chi = nullptr;
   virtual void FireGroupEvent(const int dispid) { if (m_evento) m_evento(m_chi, dispid, 0.f); }
   void FireVoidEventParm(const int dispid, const float v) { if (m_evento) m_evento(m_chi, dispid, v); }
};
