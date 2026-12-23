# D61 · Bounded maximum-weight matching

[Example](../../examples/weighted_matching.mojo) · [Native contracts](../../tests/test_weighted_matching.mojo)

`weighted_matching(n, edges, require_perfect=False)` borrows
a List of WeightedEdge on 0 through 22 vertices. Interpret
endpoints as undirected, validate every endpoint, ignore loops
and keep the highest-weight parallel edge (first input ID on
ties). Reject sizes beyond the bound before any shift or
exponential allocation. Negative and zero weights are valid.

Return a WeightedMatching with `feasible`, exact signed
128-bit `total_weight`, and independent owned Lists `mate`
and `edge_ids` of length n. Matched endpoints name each
other and the same original input position. Exposed vertices
get −1 in both. On equal optima process the lowest remaining
vertex first, prefer exposure, then the smallest mate, then
the first equal edge. An empty matching is always available
by default. A required perfect matching must cover every
vertex, including both endpoints of negative edges if needed.
When impossible, return false with zero weight and all vertices
exposed. The empty graph admits a perfect matching.

The pinned stdlib supplies List and bit scans, no weighted
matching solver. For maximum cardinality at larger sizes
use [general_matching](general_matching.md).

## Recurrence and review

Use the subset dynamic programming principle from CLRS fourth
edition chapter 14. For a nonempty set S take its lowest vertex u.
Either expose u (only when allowed) or choose a neighbor v in
S and add w(u,v) to the optimum for S minus u and v. These cases
exhaust all matchings. The best parallel edge dominates every
alternative with the same endpoints, even for a negative weight.
A loop cannot match two distinct vertices. The empty set has
weight zero. By induction on the mask, every referenced smaller
mask is already optimal. Skip infeasible subproblems and reject
odd perfect instances after validating the input. Replaying
the strict improvement rule from the full set recovers an
optimal, disjoint witness without a second exponential table.

At most eleven signed Int64 terms occur in any candidate. The
signed 128-bit minimum is strictly smaller than any real sum
and is never added. Every mask fits in 22 bits. Only scan
trailing zeros on nonzero words. The n² position matrix indexes
the original input and n bitsets identify greater neighbors.
With m edge records the worst-case time is O(1+m+n²+n·2ⁿ)
including O(n²) traceback. Space is O(n²+2ⁿ), up to 64 MiB
for the score table alone. Result copies cost O(n+1) time and
space. Input storage, its unused capacity and the table are
never retained. Sufficient physical memory is required.

Enumerate independent sets of original edges without memoization
on all 4⁶ assignments of absent or −1, 0, 1 edges on four
vertices. Verify feasibility, weight, mate symmetry and every
ID under both policies. Repeat on 768 multigraphs with 1–10
vertices, up to 16 edges and weights −7 through 7 from the
seed 6101 stream. Compare unit weights to B30. Exercise ties,
reversed parallel edges, invalid endpoints in odd instances,
two Int64 minima or maxima and a forced 22-vertex path at the
minimum weight. The [external comparison](horizon.md#d61)
covers the optional-exposure objective on simple graphs.
