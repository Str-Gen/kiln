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
* `get(u)` returns one value. Reads may propagate lazy tags while
  preserving the logical sequence. No references escape.

All operations reject invalid vertices and paths crossing
components before any update. `remaining_magnitude()` reports
the O(1) budget for the sum of absolute future increments.
For M = 2¹²⁷−1, start at floor(M/max(1,n))−2⁶³. Each successful
addition consumes the absolute value of its amount, computed
after widening to handle Int.min. Reject excess before mutation.
The conservative budget also charges cancellations. Thus each
vertex has magnitude at most floor(M/n) for n positive. All
aggregates fit. For each lazy tag its constituent additions
apply to every vertex in that segment. Their combined magnitude
times its length fits as well. Tags are never installed on
padding outside the live range.

## Invariants and bounds

[Heavy-light decomposition](../tree-queries.md) validates and
partitions the path into O(log(n+1)) disjoint half-open ranges,
with each light jump at least doubling subtree size. Integer sum
is commutative, so traversal direction can be ignored. Use the
[lazy segment tree](../range-queries.md) with sum identity zero.
Adding x maps a sum s on length l to s + x·l, distributing over
concatenation. Composing additions adds their tags. Thus a lazy
update has the same effect as walking each vertex exactly once.
A single lookup costs O(log(n+1)) and a path operation costs
O(log²(n+1)) worst case with O(log(n+1)) scratch.

Compare 8,192 operations against explicit parent walks on
a fragmented binary tree. Check disconnected errors, pending
tags across copies, exhaustion and a 65,537-vertex path with
both signed extremes. Stdlib List supports the independent
model. No matching Boost operation was identified.
