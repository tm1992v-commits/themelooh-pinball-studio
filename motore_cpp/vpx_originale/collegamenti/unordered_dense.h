// SPDX-License-Identifier: GPL-3.0-or-later
// TheMelooh Pinball Studio (TPS) - OUR OWN minimal stand-in for the third-party ankerl::unordered_dense::set, of
// which the GPL rubber physics (vpx/parts/rubber_fisica.cpp: Rubber::AddHitEdge) uses only one thing: insert(p)
// with the standard pair<iterator, bool> result (second = true when the edge was not in the set yet). It is
// backed by std::set, so the set of edges is the same; the iteration order is never read. GPL-3.0-or-later.
#pragma once
#include <set>

namespace ankerl
{
namespace unordered_dense
{
template <typename T>
class set : public std::set<T>
{
};
}
}
