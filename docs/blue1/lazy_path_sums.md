# D99 · Lazy additions and sums on paths

[Example](../../examples/lazy_path_sums.mojo) · [Native contracts](../../tests/test_lazy_path_sums.mojo)

Construct `LazyPathSums(parents, values)` from matching Lists of
signed Ints. Snapshot both. Use −1 for a root. Reject invalid
parents, cycles and unrepresentable buffers. Length gives the
number of vertices. Construction, storage and independent copy
take O(n+1). The empty forest is valid but has no valid vertex.

* `add(u,v,amount)` changes the vertices on the unique path,
  including both endpoints. A self path touches just one vertex.
* `query(u,v)` returns the exact signed 128-bit sum along that path.
* `get(u)` returns one value. Reads do not change the
  structure. No references escape.

All operations reject invalid vertices and paths crossing
components before any update. `remaining_magnitude()` reports
the O(1) budget for the sum of absolute future increments.
For M = 2¹²⁷−1, start at floor(M/max(1,n))−2⁶³. Each successful
addition consumes the absolute value of its amount, computed
after widening to handle Int.min. Reject excess before mutation.
The conservative budget also charges cancellations. Thus each
vertex has magnitude at most floor(M/n) for n positive. A stored
sum covers distinct vertices, so it fits. A pending amount is a
signed sum of accepted increments. Its magnitude times the
number of vertices it covers fits as well.

## Invariants and bounds

[Heavy-light decomposition](../tree-queries.md) validates and
partitions the path into O(log(n+1)) disjoint half-open ranges,
with each light jump at least doubling subtree size. Integer sum
is commutative, so traversal direction can be ignored. Each range
is a prefix of a heavy path or the difference of two prefixes.

Each heavy path has the weighted binary search tree described
there. A node stores the sum over its left subtree and itself, and
one pending amount for the same positions. To add to a prefix,
climb from its last vertex. A node inside the prefix takes the
amount as pending. A node after it adds the amount times the count
of covered vertices below it to its sum. A prefix sum climbs the
same way and charges each pending amount for the covered vertices
below. No amount is ever pushed down. A lookup adds the pending
amounts of its own node and of the later nodes above it.

The climbs of one root path telescope to O(log(n+1)) steps over all
heavy paths, and the range at the top adds one more climb. Every
operation costs O(log(n+1)) worst case. Path operations use
O(log(n+1)) scratch. The [timings](horizon.md#d99) predate these
trees.

Compare 8,192 operations against explicit parent walks on
a fragmented binary tree. Check disconnected errors, pending
tags across copies, exhaustion and a 65,537-vertex path with
both signed extremes. Seeded edits on chains, brooms, combs and
random forests check every query against the same walks. Stdlib List supports the independent
model. No matching Boost operation was identified.
