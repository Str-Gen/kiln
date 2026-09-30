# Weighted shortest paths and spanning forests

`dijkstra(V, edges, source)` and `kruskal(V, edges)` add scalar CPU algorithms
using native Mojo 1.1.0 storage, IndexedPriorityQueue, PriorityQueue and DisjointSet.
Weights are explicitly **Int64**. This establishes exact integer arithmetic and
error semantics before considering generic algebra or floating-point weights.
There is no SIMD implementation or comparative performance claim.

## Input and ownership

`WeightedEdge(source, destination, weight)` is a copyable/movable record with
Int vertex IDs and an Int64 weight. Field construction/editing does not validate
it. Both algorithms borrow a `List[WeightedEdge]`, validate it, and leave it
unchanged. Vertices are fixed dense IDs in `[0,V)`, including isolated vertices.
List positions identify distinct edges, including duplicates and reversed pairs.
Dijkstra interprets each edge as directed. Kruskal interprets the same record as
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

All weights, even in unreachable components or self-loops, must be nonnegative.
An invalid source raises Error; every source is invalid when V=0. For valid input,
`DijkstraResult` contains three length-V lists:

- `distances[v]`: exact shortest directed path weight, or -1 when unreachable.
  Source distance is zero. Int64.MAX is a valid reachable distance.
- `parents[v]`: predecessor vertex on a shortest path, or -1 for source and
  unreachable vertices.
- `parent_edges[v]`: corresponding original edge index, likewise -1 for source
  and unreachable vertices. This distinguishes parallel edges.

Loops, parallel edges and zero-weight cycles are valid. Outgoing edges are
examined in input order. The indexed heap pops by `(distance, vertex ID)` and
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
there are at most E decreases. The indexed heap stores at most V entries and
avoids a duplicate-entry O(E) heap.

Total worst-case time is O(V+E+(V+E)log(V+1)+1), conventionally
O((V+E)log(V+1)) for valid nonempty graphs. Queue growth/shrink relocation totals
O(V+1) over the whole invocation; individual queue operations can allocate.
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
uses our IndexedPriorityQueue; Kruskal reuses the stdlib engine through our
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
