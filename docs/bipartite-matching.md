# Bipartite maximum matching

`hopcroft_karp(left_count, right_count, edges)` implements scalar CPU
Hopcroft–Karp. `BipartiteEdge(left, right)` uses separate dense Int ID domains
`[0,left_count)` and `[0,right_count)`. A worker and job can both have ID zero;
they are different vertices. Arbitrary application labels stay in caller-owned
lookup tables. This concrete index algorithm needs no type or policy parameters.

The solver borrows a `List[BipartiteEdge]` or read-only edge span. Sizes must be nonnegative; every edge
must have valid endpoints. Invalid input and sizes exceeding conservative
representable storage limits raise before allocation. Allocation failure follows
stdlib behavior. Duplicate edges are accepted and counted in E; each vertex can
participate in at most one matching pair. Either partition may be empty, and
isolated vertices are supported. There are no weights or warm starts.

`BipartiteMatchingResult` owns:

- `cardinality` and `pairs`, sorted by left ID;
- `left_mate` and `right_mate`, with -1 for unmatched vertices;
- `cover_left` and `cover_right`, ascending partition-local IDs of a minimum
  vertex cover. Their combined length equals `cardinality`.

An edgeless input returns zero cardinality, empty pairs/cover and all-unmatched
mate arrays. Repeated calls on the same ordered input are deterministic. Neither
pair choices nor cover choices are promised to equal another solver's optimum.
No references escape, so input mutation/destruction cannot invalidate a result.
Caller mutation of result fields can invalidate its certificate. Edge records
have O(1) construction/copy/move; their constructor is unchecked. Result copying
uses O(V+1) time/space and moving uses O(1), with V the sum of partition sizes.

## Invariants, correctness and bounds

CLRS, *Introduction to Algorithms*, fourth edition §24.3 provides the
bipartite-matching/unit-capacity-flow foundation; §20.2 supplies BFS layering.
Hopcroft–Karp batches a maximal set of vertex-disjoint shortest augmenting paths
per phase instead of augmenting just one path per BFS.

CSR-style offsets preserve input adjacency order. Mate arrays are mutual
inverses on matched vertices. BFS starts at all free left vertices, follows a
left-to-right edge and then the right vertex's matching edge, and records the
shortest free-right depth. Traversing a left vertex's own matched edge adds no
new vertex. DFS follows strictly increasing left layers and ends only at the
shortest free-right depth. An explicit owning stack replaces recursion.
Reversing the path preserves the mate invariant and increases cardinality by
one. Completed paths and exhausted vertices are retired for the phase; persistent
adjacency cursors scan each stored edge at most once. A previously retired
successful path cannot be entered through a right vertex, since that vertex's
new mate is itself retired. Thus paths are disjoint and the phase is maximal.

After a maximal shortest-path phase, the shortest augmenting path length strictly
increases. After O(sqrt(V)) phases it exceeds sqrt(V). The symmetric difference
with a maximum matching then contains at most O(sqrt(V)) disjoint augmenting
paths, because each consumes more than sqrt(V) vertices. Each later phase gains
at least one pair. This bounds the total number of phases by O(sqrt(V)). Each
phase costs O(V+E); construction and final cover extraction cost O(V+E+1).
Total worst-case time is **O((V+E) sqrt(V)+1)**, including empty-input handling.
Total auxiliary and output storage is **O(V+E+1)**. Geometric List growth adds
linear aggregate allocation/copy work within these bounds; no recursion is used.
These are algorithmic bounds, not measured speed claims.

When BFS cannot find a free right vertex, no augmenting path exists, so the
matching is maximum. Let Z be alternating reachability from free left vertices.
The cover is `(L minus Z_left) union Z_right`. Every edge from a reached left
vertex reaches its right endpoint (its matching endpoint is already reached).
Thus every input edge is covered. Every reached right vertex is matched, its
mate is reached, and every unreached left vertex is matched. The cover therefore
contains exactly one vertex per matching pair and is minimum: any cover must
cover those disjoint pairs.

## Validation and overlap

`pixi run test-bipartite-matching` checks all simple graphs with both partition
sizes 0..3, 300 seeded multigraphs against the independent Edmonds–Karp flow
implementation, sorted valid certificates, mutual mates, cover equality and
coverage, deterministic results, ownership, invalid bounds and duplicates.
A 20,000-by-20,000 chain forces a long second-phase augmentation without recursion.
`pixi run example-job-assignment` demonstrates eligibility and scheduling
feasibility. Dense-ID algorithms have no generic element specialization to test.

Mojo 1.1.0 List supplies owning buffers. Inspected collections and algorithm
exports have no direct matching solver; this API supplements graph storage and
flow. Boost.Graph's general Edmonds matching solver uses a different algorithm
and supports non-bipartite undirected graphs. Its comparison checks cardinality
only; the native tests validate the cover. See [pinned references and comparison
procedure](references.md#boostgraph-bipartite-matching). No performance parity or
advantage is claimed.
