# D39 · Unweighted edge betweenness

[Example](../../examples/edge_betweenness.mojo) · [Native contracts](../../tests/test_edge_betweenness.mojo)

`edge_betweenness(n, edges, normalized=False)` borrows a List
of [UndirectedEdge](undirected_components.md). Return a new
Float64 List with one score per original edge, in input order.
Each unordered pair of distinct reachable vertices contributes
one unit to every edge along its route, split uniformly among
the shortest edge sequences. Parallel copies distinguish
sequences. Loops and unreachable pairs contribute zero. A
graph with no edges yields an empty List. Normalization divides
by n(n−1)/2, including pairs in different components. For n < 2
every score is zero. This differs from the internal-vertex
denominator in [B31](betweenness.md).

The call rejects invalid sizes, endpoints and any shortest
path count above UInt64.max without changing input. It never
publishes partial scores. No references escape.

## Proof and review

Use the FIFO layers of CLRS fourth edition §20.2. B31 and D39
share a scalar Brandes traversal specialized at compile time.
For source s, count shortest paths σ[v] by summing σ[u] once
per edge from the preceding layer. All contributions arrive
before scanning v. Now process discovered vertices in reverse
order, skipping s. For an incoming shortest-path edge (u,v),
add σ[u]/σ[v] times (1+dependency[v]) both to that edge's
score and to dependency[u]. This is the fraction of routes
to v and onward through v that used this particular edge.
The factors over all predecessors including parallel copies
sum to one. Same-layer edges and loops receive no credit from
this source. Each unordered pair is counted in both directions.
Halve the sum for raw scores, or divide by n(n−1) directly
for normalized scores when n > 1.

Store one incidence index per edge end, V distances, counts,
dependencies and queue slots and E output scores. Clear just
the discovered vertices between sources. For components of
sizes Vᵢ with Eᵢ edges this costs O(1+V+E+Σ Vᵢ(Vᵢ+Eᵢ)) time,
O(1+V+E) space. A component containing every vertex realizes
the O(1+V(V+E)) worst case. B31 uses V output slots instead.
Results copy in time linear in their lengths.

Each denominator is a positive checked count. Conversion above
2⁵³ can round. Dependencies and scores are nonnegative sums
with no subtraction. Individual dependencies are bounded in
real arithmetic by V and edge scores by the pair count. All
are well within Float64 range. Rounding can grow with depth and
the number of additions. No bit-for-bit promise for arbitrary
input order or arbitrary fractions.

Enumerate shortest **edge sequences** independently for all
1,024 simple five-vertex graphs and 729 multigraphs with
multiplicities 0–2 on four vertices, loops and an isolate.
Shuffle with seed 3901. Compare raw scores within 1e−12 and
normalized within 1e−13 absolute. For at most ten pairs and
tens of operations on scores bounded by ten, those tolerances
allow rounding in division and either summation order. Check
total raw scores against total finite pair distance to 1e−11
for at most 16 terms, allowing accumulated per-edge error.
Include a diamond, a bridge, 1,000 disjoint three-vertex paths
with isolates, exact powers of two through 2⁶³ paths, and
rejection at 2⁶⁴. No matching pinned stdlib centrality routine.
See [measurements](horizon.md#d39).
