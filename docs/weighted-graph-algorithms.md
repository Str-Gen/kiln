# Weighted shortest paths and spanning forests

`dijkstra(V, edges, source)`, `bellman_ford(V, edges, source)` and
`kruskal(V, edges)` add scalar CPU algorithms
using native Mojo storage and checked priority queues.
Weights are explicitly **Int64**. This establishes exact integer arithmetic and
error semantics before considering generic algebra or floating-point weights.
The [queue comparison](f-series/review-wave20.md) uses scalar integer paths.

## Input and ownership

`WeightedEdge(source, destination, weight)` is a copyable/movable record with
Int vertex IDs and an Int64 weight. Field construction/editing does not validate
it. These algorithms borrow a `List[WeightedEdge]` or read-only edge span, validate it, and leave it
unchanged. Vertices are fixed dense IDs in `[0,V)`, including isolated vertices.
List positions identify distinct edges, including duplicates and reversed pairs.
Dijkstra and Bellman–Ford interpret each edge as directed. Kruskal interprets the same record as
one undirected edge; callers need not insert both orientations.

Negative vertex counts, invalid endpoints, and unrepresentable internal buffer
sizes raise Error before work allocation. Conservative limits are
`V <= Int.MAX // (2*sizeof(PriorityEntry[Int64]))` and
`E <= Int.MAX // (2*sizeof(_RankedEdge))`, where the private ranked entry stores
an Int index and Int64 weight. They cover offset arithmetic and geometric buffer
growth. Allocation failure otherwise follows stdlib behavior.

Returned structs own their lists and expose no borrowed references. Their fields
may be edited by callers; the stated invariants describe untouched results.
Copy is independent, move consumes the source, and destruction is iterative.
Edge indices always refer to **the input ordering at the time of the call**;
editing/reordering the input later does not update these indices. They are
identifiers, not live handles. Scalar records copy/move in O(1); result copy and
destruction cost O(V+1), move O(1). Assignment also destroys the old destination.

## Dijkstra

Use `dijkstra(V, edges, source)` for the default addressable Fibonacci heap.
`dijkstra[IndexedDijkstraQueue](V, edges, source)` uses an indexed binary heap,
often faster on sparse graphs with few distance decreases. Both overloads accept [custom queues](addressable-storage.md#choosing-a-dijkstra-queue).
The Fibonacci queue also checks that the slot storage for V and
geometric growth fit in an Int before constructing adjacency.

All weights, even in unreachable components or self-loops, must be nonnegative.
An invalid source raises Error; every source is invalid when V=0. For valid input,
`DijkstraResult` contains three length-V lists:

- `distances[v]`: exact shortest directed path weight, or -1 when unreachable.
  Source distance is zero. Int64.MAX is a valid reachable distance.
- `parents[v]`: predecessor vertex on a shortest path, or -1 for source and
  unreachable vertices.
- `parent_edges[v]`: corresponding original edge index, likewise -1 for source
  and unreachable vertices. This distinguishes parallel edges.

`path_to(v)` on this result and on `BellmanFordResult` returns the vertices of a
shortest path from the source to v, both included, in O(1+path length). It is
empty for an unreachable v. Invalid IDs raise, as does any path query after a
negative cycle.

Loops, parallel edges and zero-weight cycles are valid. Outgoing edges are
examined in input order. Each built-in queue pops by `(distance, vertex ID)` and
only strict improvements replace parents. These rules are deterministic, but do
not promise a lexicographically smallest complete path. Each assigned parent was
settled before its child, so predecessor chains cannot cycle even on zero edges.

If **any reachable vertex's shortest distance** exceeds Int64.MAX, raise Error
and return no partial result. An overflowing nonoptimal walk alone is harmless.
Before addition, test `distance > Int64.MAX - weight`. Record such destinations
and omit the overflowing candidate. After finishing, raise only if a flagged
destination has no representable distance. If any reachable vertex lacks a
representable path, follow a path to it: its first vertex outside the set of
representably reachable vertices has an incoming edge from that set, which will
set a flag. Conversely every flag represents an actual reachable path. This
proves the final check distinguishes unreachability from numeric overflow.
No arithmetic wraps and no finite value is used as an infinity sentinel.

The algorithm first constructs CSR **edge indices**, preserving row order, in
O(V+E+1) time/space. It does not add another public graph container or change the
unweighted `DirectedGraph` interface. The settled-set invariant is the standard
Dijkstra invariant: popped minimum tentative distances are final because all
edge weights are nonnegative. Relaxation preserves the best known representable
path to every unsettled vertex. Each vertex enters/leaves the queue at most once;
there are at most E decreases. Either heap stores at most V entries and
avoids a duplicate-entry O(E) heap.

Total Fibonacci time is O(E+V log(V+1)+1). Indexed time is
O(V+E+(V+E)log(V+1)+1). Queue growth costs O(V+1) over the whole invocation.
Each queue retains its storage until the end of the search.
Output is O(V+1); total auxiliary/output space is O(V+E+1), including temporary
CSR indices. Bounds assume constant-time scalar operations and exclude allocator
wall-clock latency. All loops are iterative.

## Kruskal

Every Int64 weight is accepted, including Int64.MIN and negative values. Self-
loops cannot join components and are ignored. Parallel/reversed edges remain
separate candidates. The result `MinimumSpanningForest` contains:

- `edge_indices`: selected original indices in ascending `(weight, input index)`
  order. Input index breaks equal-weight ties deterministically.
- `total_weight`: the exact sum of selected weights, checked against Int64 range.
- `component_count`: number of undirected connected components, counting isolated
  vertices. `len(edge_indices) == V - component_count`.

Disconnected graphs succeed with one minimum tree per component. Empty V=0 with
no edges returns `([], 0, 0)`; V isolated vertices returns `([], 0, V)`. A loop
has no influence on the total or selected indices, regardless of its weight.

The existing comparator PriorityQueue supplies increasing edge order through the
stdlib binary heap. DisjointSet tracks components of the accepted acyclic edge
set. Accept an edge exactly when its endpoints lie in different components.
The cut property makes every accepted edge safe for some minimum spanning forest;
when all candidates are exhausted, every original component is spanned. Negative
weights do not change this argument. Index tie-breaking selects deterministically
among equal-weight optima.

Raise Error if the **final exact total** is outside Int64 range. A representable
final total must not fail because its negative prefix underflows. Since selected
weights are sorted, the summation pass keeps separate cursors into negative and
nonnegative weights and adds an opposite-sign weight whenever available. Opposite
sign addition cannot overflow. Same-sign overflow occurs only after the opposite
sign is exhausted, proving the final exact total is then out of range. Checks
use subtraction before addition and handle Int64.MIN without negation. This pass
is O(V+1) time and O(1) extra space.

Heap ordering costs O(E log(E+1)+1) total, including geometric allocations. DSU
initialization costs O(V+1). At most 2E vertices are involved in joins, so union
by size bounds each find path by O(log(E+1)) even without the amortized benefit
of compression. Thus overall worst-case time is O(V+E log(E+1)+1), including
DSU work; auxiliary/output storage is O(V+E+1), result storage O(V+1).

## Foundations, stdlib and validation

CLRS, *Introduction to Algorithms*, **fourth edition §§21.1–21.2** supplies the
cut property and Kruskal, **§22.3** Dijkstra, and **§19.3** disjoint-set forests.
The publisher's [table of contents](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/11599/4e_toc.pdf)
confirms the edition-specific numbering. No textbook or Boost code is copied.
[References](references.md#boostgraph-weighted-algorithms) pins Boost.Graph and
records matched semantics and the reproducible comparison procedure.

Matching Mojo stdlib revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:
`Mojo/stdlib/std/collections/__init__.mojo`, `list.mojo`, `binary_heap.mojo`, and
`Mojo/stdlib/std/algorithm/__init__.mojo` were inspected. The inspected indexes
export no weighted graph algorithms. List supplies owning buffers; BinaryHeap
supplies ordinary priority ordering, but lacks indexed decrease-key. Dijkstra
defaults to IndexedPriorityQueue. Kruskal reuses the stdlib engine through our
comparator adapter. No foreign runtime dependency is introduced.

Eight native test groups cover all 729 three-vertex directed graphs with
absent/zero/two-weight edges (all sources), all 729 four-vertex undirected graphs
with absent/-1/+2 edges, and 180 seeded multigraphs with loops and parallel edges.
Independent Bellman-Ford scans verify distances and predecessor paths; exhaustive
edge-subset enumeration verifies minimum forest weight and connectivity. Tests
also cover empty/invalid inputs, unreachable negative rejection, deterministic
ties, copy/move ownership, 4,096-vertex paths and repeated decreases, exact
Int64 limits, genuinely overflowing answers and harmless intermediate overflow.
Native tests need no ignored comparison directories.

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-weighted-paths
mkdir -p profiling/weighted-graph-algorithms
pixi run mojo build -O3 --sanitize address -I src \
  tests/test_weighted_graph_algorithms.mojo \
  -o profiling/weighted-graph-algorithms/tests-asan
profiling/weighted-graph-algorithms/tests-asan
```

Validation on 2026-10-01 with Mojo 1.1.0 (`8189361e`): all eight native groups
passed normally and at `-O3 --sanitize address`. Formatting, the full repository
test task, package build and weighted-paths example passed. The pinned Boost
comparison matched 256 graph pairs and 17,642 output lines. Local artifacts and
logs remain under `profiling/weighted-graph-algorithms/`.

## Bellman–Ford

`bellman_ford(V, edges, source)` accepts all signed Int64 weights, interpreting
edges as directed, including loops and parallel edges. It uses the same vertex,
endpoint and allocation-size validation as Dijkstra; an invalid source, including
any source for V=0, raises Error. It borrows inputs without mutation.

`BellmanFordResult` owns these public fields:

- `has_negative_cycle`: true exactly when a negative-weight cycle is reachable
  from the source. In this case **all four lists are empty**; no partial shortest
  paths or cycle witness are returned. Unreachable negative cycles are ignored.
- Otherwise `distances`, `reachable`, `parents` and `parent_edges` each have V
  entries. Reachable distances are exact Int64 shortest-path weights, including
  -1 and either Int64 limit. Unreachable distances are zero placeholders and
  must be interpreted with `reachable`. Source distance is zero.
- `parents` and `parent_edges` identify predecessor vertices and original input
  edge indices. Both are -1 for source and unreachable vertices. Other chains
  terminate at source, distinguish parallel edges, and sum to the distance.

If no reachable negative cycle exists but any shortest distance is outside
Int64, raise Error without returning a partial result. Cycle detection takes
precedence over this range check, including overflow on a separate reachable
branch. Arithmetic never wraps or saturates. Every computed walk contains at
most V edges: synchronous rounds read the previous round's distances, while
pending distances accumulate strict improvements. Since validated V < 2^63 and
edge magnitudes are at most 2^63, scalar `SIMD[DType.int128, 1]` holds every walk
sum exactly. Its maximum is an internal infinity strictly outside this range.
This is scalar wide-integer arithmetic, not a SIMD optimization.

After round k, each distance is the minimum weight of a walk using at most k
edges, by induction on the last edge. With no reachable negative cycle, removing
nonnegative cycles yields a simple shortest path with at most V-1 edges. An
improvement on round V therefore proves a reachable negative cycle. Conversely,
if a reachable negative cycle exists, distances cannot satisfy all relaxation
inequalities: summing them around the cycle would imply its weight is
nonnegative. An unchanged round is a fixed point and permits early termination.
This is the CLRS *Introduction to Algorithms*, **fourth edition §22.1**
Bellman–Ford foundation, adapted to synchronous rounds for bounded arithmetic.

Edges are scanned in original input order, and only strict improvements replace
parents. Equal candidates retain the earlier assignment; complete paths are not
lexicographically ranked. At termination each predecessor edge is tight. If the
parent improved after its child's last assignment, a subsequent round would
strictly improve that child too. Around a hypothetical parent cycle, tightness
would require zero total weight, but last strict assignment rounds would have
to strictly increase along every parent edge, an impossibility. Thus successful
parent chains are acyclic and terminate at the source.

A list records only changed destinations, once per round. Committing and clearing
that list costs O(E) per nonempty round; no O(V) per-round buffer copy is needed.
Initialization/final conversion costs O(V+1), at most V edge scans cost O(VE),
and validation costs O(E+1). Total worst-case time is **O(V+VE+1)** for valid
nonempty graphs; total auxiliary/output storage is **O(V+1)**. The changed list
reserves V slots once. All loops are iterative. Bounds exclude allocator latency
and assume constant-cost fixed-width arithmetic. List ownership, independent
copy, move and edge-index invalidation follow the shared contract above; caller
field edits can invalidate result invariants. No generic weight algebra or
floating-point behavior is promised.

The pinned Mojo 1.1.0 collection/algorithm indexes and List implementation were
inspected again: List supplies owning buffers and capacity-preserving `clear`;
the indexes export no shortest-path algorithm. Compiler validation includes the
int128 scalar specialization. The existing stdlib and Boost revisions/licenses
are recorded in [references](references.md#boostgraph-bellmanford).

Six native test groups cover all 4,096 three-vertex directed loop-free graphs
with absent/-2/0/+3 edges, all sources, using an independent Floyd–Warshall
oracle. They also cover 256 seeded multigraphs, self-loops, parallel edges,
reachable/unreachable cycles, zero cycles, invalid and empty inputs, copy/move
ownership, Int64 extremes and overflowing optima, and a reverse-ordered long
path. Successful predecessor chains are independently audited. There are no
foreign runtime or native-test dependencies.

```sh
pixi run test-bellman-ford
pixi run example-bellman-ford
```

Validation on 2026-10-04 with Mojo 1.1.0 (`8189361e`): all six Bellman–Ford
native groups passed normally and with `-O3 --sanitize address` (including leak
checking). `pixi run fmt`, `pixi run test`, `pixi run build`, and both
`example-bellman-ford` and `example-weighted-paths` passed. The Boost comparison
matched 256 graphs / 1,270 source runs. Local logs and comparison outputs are
under `profiling/bellman-ford/`; no performance benchmark was run.
