# D61 · Maximum-weight matching

[Example](../../examples/weighted_matching.mojo) · [Native contracts](../../tests/test_weighted_matching.mojo)

`weighted_matching(n, edges, require_perfect=False)` borrows
a List of WeightedEdge on n ≥ 0 vertices. Interpret
endpoints as undirected, validate every endpoint, ignore loops
and keep the highest-weight parallel edge (first input ID on
ties). Reject sizes whose matrices cannot be represented before
allocation. Negative and zero weights are valid.

Return a WeightedMatching with `feasible`, exact signed
128-bit `total_weight`, and independent owned Lists `mate`
and `edge_ids` of length n. Matched endpoints name each
other and the same original input position. Exposed vertices
get −1 in both. With at most 32 vertices, equal optima are
ordered: process the lowest remaining vertex first, prefer
exposure, then the smallest mate, then the first equal edge.
Larger graphs return some optimum, the same one on every call
with the same input. An empty matching is always available
by default. A required perfect matching must cover every
vertex, including both endpoints of negative edges if needed.
When impossible, return false with zero weight and all vertices
exposed. The empty graph admits a perfect matching.

The pinned stdlib supplies List and bit scans, no weighted
matching solver. For maximum cardinality without weights
[general_matching](general_matching.md) is faster and needs only
linear space.

## Primal-dual method

Use Edmonds' blossom method in the dense O(n³) form of Gabow and
Lawler. Every vertex u has a dual y(u) ≥ 0 and every contracted odd
set B a dual z(B) ≥ 0. The slack y(u)+y(v)+Σz(B)−w(u,v), summed over
the sets B holding both ends, is never negative. Any matching then
weighs at most Σy(u)+Σz(B)(|B|−1)/2. Matched edges have zero
slack, and each contracted set is matched inside except for one
vertex. When exposed vertices reach dual zero, the bound is met
with equality and the matching is optimal. The code stores all duals
doubled, so every value stays integral.

A stage grows alternating trees from all exposed vertices over edges
of zero slack. It contracts odd cycles, expands an inner set whose
dual reaches zero, and otherwise shifts duals by the largest amount
that keeps the inequalities. For each node keep only the outer vertex
of least slack, and for each pair of nodes one edge of least slack.
A shift costs O(n), a contraction or expansion O(n) per child, and
a stage sees O(n) shifts and children, so a stage takes O(n²). Each
stage but the last adds an edge to the matching. There are at most
n/2+1 stages, O(1+m+n³) worst-case time with m edge records, and
O(1+n²) space. Nested sets are walked with explicit stacks.

For a required perfect matching add a constant to all weights that
exceeds any possible loss. Cardinality then comes first, and a result
with an exposed vertex proves that no perfect matching exists.

The tie order is part of the weights. Multiply them by (n+1)ⁿ and
subtract (v+1)(n+1)^(n−1−u) from the edge u < v. The subtracted
sum has one digit per vertex and stays below one unit of true
weight, so the best matching is the first one in the stated order.
At 32 vertices these numbers and all slacks fit signed 256 bits.
Beyond that, use the plain weights in signed 128 bits, which hold
n·2⁶³ and small multiples of it for every representable matrix.
The reported total adds the original weights in 128 bits.

Enumerate independent sets of original edges without memoization
on all 4⁶ assignments of absent or −1, 0, 1 edges on four
vertices. Verify feasibility, weight, mate symmetry and every
ID under both policies. Repeat on 768 multigraphs with 1–10
vertices, up to 16 edges and weights −7 through 7 from the
seed 6101 stream. Compare unit weights to B30, also
on graphs of up to 108 vertices (7308). Replay the former subset
recurrence as an oracle in the tests on about 1,000 graphs (7306)
of up to 18 vertices and require identical mates and edge IDs.
Check unions of small components under random labels on up to 120
vertices (7307), on both sides of the 32-vertex switch. Exercise ties,
reversed parallel edges, invalid endpoints in odd instances,
two Int64 minima or maxima and a forced 22-vertex path at the
minimum weight. The [external comparison](horizon.md#d61)
covers the optional-exposure objective on simple graphs.
