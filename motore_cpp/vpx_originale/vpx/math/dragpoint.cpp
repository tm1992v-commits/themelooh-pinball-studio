// license:GPLv3+
// Pinball Editor 2D (PE2D) / TheMelooh Pinball Studio - EXTRACT of VUPIICS src/math/dragpoint.cpp (GPLv3+): ONLY what
// the wall curve needs to live and die (DragPointCurve::~DragPointCurve, line 7 of that file), copied UNCHANGED.
// All the rest of DragPointCurve (GetRgVertex, PushPoint, ClearPoints, ...) is inline in math/dragpoint.h, copied whole.
// PE2D lines: only this comment and the includes.
#include "core/stdafx.h"
#include "math/dragpoint.h"

DragPointCurve::~DragPointCurve() { ClearPoints(); }
