// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN no-op stand-in for the few Dear ImGui names used by the debug drawing functions
// (DrawUI) of the GPL VPX physics files. Nothing is drawn: our editor draws in Godot. GPL-3.0-or-later.
#pragma once
#include <cstdint>
typedef uint32_t ImU32;
struct ImVec2 { float x = 0.f, y = 0.f; ImVec2() = default; ImVec2(float a, float b) : x(a), y(b) {} };
enum ImGuiCol_ { ImGuiCol_PlotLines, ImGuiCol_PlotHistogram, ImGuiCol_PlotLinesHovered, ImGuiCol_PlotHistogramHovered };
struct ImDrawList
{
   template <typename... A> void AddLine(A...) {}
   template <typename... A> void AddCircle(A...) {}
   template <typename... A> void AddCircleFilled(A...) {}
   template <typename... A> void AddTriangle(A...) {}
   template <typename... A> void AddTriangleFilled(A...) {}
   template <typename... A> void AddQuad(A...) {}
   template <typename... A> void AddQuadFilled(A...) {}
   template <typename... A> void AddPolyline(A...) {}
   template <typename... A> void AddConvexPolyFilled(A...) {}
   template <typename... A> void AddRect(A...) {}
   template <typename... A> void AddRectFilled(A...) {}
   template <typename... A> void PathLineTo(A...) {}
   template <typename... A> void PathStroke(A...) {}
   template <typename... A> void PathFillConvex(A...) {}
   template <typename... A> void PathArcTo(A...) {}
};
namespace ImGui { inline ImU32 GetColorU32(int, float = 1.f) { return 0; } }
