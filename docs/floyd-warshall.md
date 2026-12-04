# All-pairs shortest paths: Floyd–Warshall

`floyd_warshall(V, edges)` borrows a `List[WeightedEdge]` or read-only span of directed
edge format and returns an owning `FloydWarshallResult`. Vertices are dense IDs
in `[0,V)`. Signed Int64 weights, parallel edges, self-loops, isolated vertices
and empty graphs are supported. For an undirected graph, supply both directions;
a negative undirected edge then forms a negative cycle.

## API and arithmetic

- `vertex_count` preserves V. `has_negative_cycle` reports a negative cycle
  **anywhere**, including disconnected components. If true, all four tables
  are empty and both query methods raise; no partial distances are exposed.
- Otherwise `distances`, `reachable`, `next_vertices`, and `next_edges` have
  V² entries in row-major order (`source*V+target`). Reachability is separate
  from distances: every Int64 value, including MIN, MAX and -1, can be finite.
  Unreachable entries have distance zero and next vertex/edge -1. Diagonal
  entries represent the empty path: reachable, zero, next vertex/edge -1.
- `distance(source,target)` returns `Optional[Int64]`, absent if unreachable.
  `path(source,target)` returns an owned list of vertices, empty if unreachable
  and `[source]` on the diagonal. Both raise for invalid IDs or a flagged cycle.
  Queries require result invariants to be intact; public field edits can break
  them, as with the other shortest-path result structs.
- `next_edges[u*V+target]` identifies the first original input edge on the route
  from u to target, distinguishing parallel edges. Edge IDs retain their original
  meaning only relative to the original edge order. Results borrow no storage;
  input mutation/destruction does not invalidate the snapshot.
- Input order selects the first minimum parallel edge; strict improvements
  retain existing equal-cost routes. Intermediate vertices are considered in
  ascending ID order. Zero-weight cycles do not introduce cyclic routes.
- Negative vertex counts, invalid endpoints and matrix byte/index overflow raise
  before allocating work tables. All endpoints are validated even if an earlier
  edge is a negative loop. Allocation failures follow stdlib behavior.
- Relaxations use exact scalar int128 sums. Only final shortest distances are
  checked against Int64; out-of-range nonoptimal candidates do not raise.
  A negative-cycle result takes precedence over final-distance overflow.

The implementation returns immediately upon finding a negative diagonal,
including a negative self-loop during initialization. Before the first pivot
that exposes such a cycle, shortest subpaths through earlier pivots can be
chosen simple: any repeated segment has nonnegative weight and can be removed.
The current pivot row and column do not change while its diagonal is zero.
Each candidate therefore adds two simple subpath weights, each with at most
V-1 edges (initial edges have one). With V bounded by checked matrix storage,
these sums fit signed int128. Immediate cycle detection prevents later pivots
from repeatedly amplifying negative walks. Narrowing occurs only after all
pivots, so disconnected cycles still outrank overflow elsewhere.

## Correctness and bounds

The foundation is CLRS, *Introduction to Algorithms*, **fourth edition §23.2**.
Before pivot k, the matrix contains minimum distances among paths whose internal
vertices are in `[0,k)`. Initialization chooses the empty diagonal path or
minimum direct edge. A shortest path allowing k either avoids k or splits into
an i-to-k and k-to-j path. Taking the minimum preserves the invariant. Separate
reachability prevents adding nonexistent paths. A negative diagonal witnesses
an actual negative closed walk; every negative cycle eventually exposes such a
diagonal. In the absence of a cycle, the final table contains all distances.
On strict improvements, copying the i-to-k first hop and edge preserves a
route witness. Keeping old routes on ties avoids adding zero-cost detours.

Validation/initialization costs O(E+V²+1); the three pivot loops cost O(V³).
Thus total worst-case time is **O(V³+E+1)**, accounting for arbitrary parallel
input edges. For simple dense graphs this is O(V³) for nonempty V. Work and
output storage are **O(V²+1)**, excluding the borrowed O(E) input. No adjacency
copy is built. Scalar arithmetic and indexed list accesses have constant cost.
Distance lookup costs O(1). Path construction costs O(L+1) time and space,
where L ≤ V is returned vertex count (amortized list append). Copy and
destruction cost O(V²+1); move is O(1). No SIMD or speed advantage is claimed.

## Stdlib overlap and validation

Inspected Mojo 1.1.0 collection and algorithm exports and List construction;
List supplies owning tables, Optional expresses missing queries, and scalar
SIMD[int128,1] supplies exact work arithmetic. These inspected exports have no
all-pairs graph algorithm. The existing WeightedEdge API is reused without a
new generic policy: the public arithmetic contract is specifically Int64.
The compiler remains exactly pinned to 1.1.0; no lockfile update is needed.

`pixi run test-floyd-warshall` runs deterministic synchronous edge-count models
for every source, path/edge certificates, signed graphs with potential-derived
weights, negative cycles, unreachable pairs, loops, parallel/tied edges, numeric
limits, overflow precedence, invalid sizes/endpoints, and copy/move independence.
It is part of `pixi run test`. Run `pixi run example-floyd-warshall` for the public
API example. See the [pinned Boost comparison](references.md#boostgraph-floydwarshall)
for the independent external semantic check and its narrower numeric domain.
