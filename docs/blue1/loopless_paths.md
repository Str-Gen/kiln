# D112 · Loopless paths by increasing weight

[Example](../../examples/loopless_paths.mojo) · [Native contracts](../../tests/test_loopless_paths.mojo)

Borrow a directed WeightedEdge list. Validate dimensions, storage
bounds, nonnegative Int64 weights and both endpoints including
on empty input. Permit loops and parallel arcs. Each WeightedPath
owns vertices, input edge IDs and an exact signed 128-bit weight.
A simple path has at most V−1 edges. Under the checked vertex
bound even two such sums and a further edge fit in 128 bits.
Copies take linear space and time in the path length plus one.
A self query has one trivial path with no edges.

Return up to k vertex-simple paths. A negative k raises and zero
still validates the graph. Return an empty list when unreachable.
Edge IDs distinguish parallel choices. Enumerate in nondecreasing
weight. The search queue breaks distance ties by vertex ID and
rows follow input order. The outer heap breaks ties between
current representatives by edge-ID sequence. Repeated calls on
identical input are deterministic. No global lexicographic order
is promised within a cost group.

A partition fixes a prefix and forbids some next edge IDs.
Find its minimum by Dijkstra starting at the last prefix vertex,
excluding earlier prefix vertices and forbidden initial arcs.
Strict improvements from settled vertices keep the suffix simple.
Initially this represents every path. After emitting a minimum,
group the remaining paths by their first differing edge i.
Fix the preceding edges and ban the emitted choice at i. Retain
old bans only if i is exactly the original prefix length.
These groups are disjoint and exhaustive since simple paths end
on first reaching the target. Keeping one minimum per nonempty
group in a priority queue proves ordering, uniqueness and exhaustion.

For r paths returned there are at most 1+r(V−1) solves and heap
candidates created. Each solve costs O(E+V log(V+1)), including
the temporary masks. A heap comparison can inspect V IDs. Total
time is O((1+rV)(E+V log(V+1)+V log(2+rV))) including amortized
growth. `loopless_paths[IndexedDijkstraQueue]` uses binary heaps, with
(V+E) log(V+1) per solve and the same order. Peak space including witnesses and bans is bounded by
O((1+rV)(1+V+E)). No reservation uses k. The total number of
simple paths can grow factorially. Tests exhaust four-vertex
edge masks and compare independent DFS cost groups, IDs, prefixes
and exhaustion. The [Boost comparison](horizon.md#d112) covers
only k = 1. The timings predate the Fibonacci default and describe the indexed binary heap.
