// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for the editor state used by the VPX editor extracts.
#pragma once
#include "disegno/foglio.h"

struct VpxEditorFinto
{
   int m_fillColor = RGB(200, 200, 200);
   bool m_alwaysDrawDragPoints = false;
   bool m_alwaysDrawLightCenters = false;
};

struct CacheImmagini
{
   HBITMAP Get(const Texture &t) const { return &t; }
};

struct PinTableWnd
{
   VpxEditorFinto *m_vpxEditor = nullptr;
   CacheImmagini m_gdiTextureCache;
};

struct PuntiFinti
{
   template <class T> bool IsSelected(T *) const { return false; }
   template <class T> bool IsDragging(T *) const { return false; }
   template <class T> const void *Get(T *) const { return nullptr; }
};

enum class SelectState
{
   NotSelected,
   Selected,
   MultiSelected
};

class DisegnatoreBase
{
public:
   SelectState m_selectstate = SelectState::NotSelected;
   PinTableWnd *m_editor = nullptr;
   PuntiFinti m_pointParts;
};
