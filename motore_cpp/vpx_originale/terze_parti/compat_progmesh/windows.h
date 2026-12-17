// SPDX-License-Identifier: GPL-3.0-or-later
// TPS (18/12/2026, C1): progmesh.cpp of VUPIICS (third-party/include, copied unchanged) includes <windows.h> but uses
// nothing from it; on Windows it is the system header, on Linux VUPIICS takes Wine's. Here the VPX types already come
// from collegamenti/core/stdafx.h, so this file is intentionally empty (Wine's windows.h conflicts with them).
#pragma once
