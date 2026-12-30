# Directed graph storage

`AdjacencyListGraph` and `CSRGraph` are native CPU storage types for Mojo
**1.3.0 (421b1046)**. Import both from `datastructures`. The foundation is
CLRS, *Introduction to Algorithms*, **fourth edition, §20.1**, representing
a directed graph by its outgoing adjacency lists. Dynamic arrays replace
linked adjacency nodes; CSR packs the same lists into one destination buffer.

The vertex count is fixed. Vertex IDs are `Int` in `[0,V)`. Each insertion adds
one directed edge, including self-loops and repeated `(source,destination)`
pairs. A self-loop appears once in its source's outgoing list. Parallel edges
appear once per insertion and each contributes to E. Every row preserves its
own insertion order, including through conversion; there is no public global
edge-order API. Weights, removal, vertex insertion, undirected wrappers and SIMD
are outside this storage implementation. Both types support the native
[graph traversal algorithms](graph-algorithms.md) through `DirectedGraph`.
Both support [Graphviz](graphviz.md) and [GraphML](graphml.md) output
with the same deterministic
edge IDs in vertex order, then neighbor order.

## API and complexity

Let d be the source vertex's current outdegree. Empty operations have O(1)
overhead; O(V+E) below means O(V+E+1) when both are zero. Bounds assume
constant-time machine-integer operations and account for buffer work, not
allocator wall-clock latency.

| Operation | Behavior | Time and additional storage |
|---|---|---|
| `AdjacencyListGraph(vertex_count=0)` | Own V isolated vertices; negative or unrepresentable sizes raise | O(V) worst-case construction and owned space |
| `vertex_count()` on either type | Return V, including zero | O(1), no allocation |
| `edge_count()` on either type | Return E with loops and multiplicity counted | O(1), no allocation |
| `graph.add_edge(source,destination)` | Validate both endpoints before mutation; append one destination | O(1) amortized; O(d+1) worst-case growth work and transient space |
| `graph.has_edge(source,destination)` | Scan the source row of an `AdjacencyListGraph` for one edge; validate both endpoints | O(d+1), no allocation |
| `neighbors(vertex)` on either type | Read-only, nonallocating `Span` in insertion order; invalid ID raises | O(1) view creation and indexed access; O(d) full traversal |
| `out_degree(vertex)` on either type | Return outgoing count; invalid vertex raises | O(1), no allocation |
| `neighbor_at(vertex,index)` on either type | Read destination; invalid vertex/index raises, including every index on an isolated row | O(1), no allocation |
| `graph.to_csr()` or `CSRGraph(graph)` | Independently own an ordered snapshot; borrow input only during construction | O(V+E) worst-case time/output space; O(1) scratch beyond output |
| [`CSRGraph(vertex_count, arcs)`](blue1/csr_arcs.md) | Pack a borrowed List of (source, destination) pairs in stable row order, validating before allocation | O(V+E+1) worst-case time and storage with O(1) scratch |
| `copy()` on either type | Deep owning copy; no buffers shared | O(V+E) worst-case time/output space |
| Move `value^` | Consume source and transfer its buffers | O(1) |
| Destruction | Release owned buffers; no graph mutation API | O(V) adjacency row cleanup; CSR releases two buffers |

An isolated vertex has an empty neighbor span. An empty graph has zero vertices
and zero edges; every vertex lookup and edge insertion raises. A CSR of an
empty graph has offsets `[0]`. Invalid endpoints, including negative and extreme
signed IDs, raise `Error` before any edge or count changes. Queries do not mutate.

The adjacency representation owns V row descriptors and E live destinations.
The fixed outer list reserves V descriptors once. Each row starts empty and
uses stdlib List's doubling growth. A growing row can allocate and move O(d)
elements, with both old and new buffers live transiently. Summing geometric
capacity growth over all rows proves O(V+E) total construction by repeated
insertion and O(V+E) storage. CSR reserves V+1 offsets and E destinations once;
it performs no repeated row allocations. Copying preserves List capacities,
which remain bounded by a constant multiple of live graph storage because the
public API only appends. Assignment additionally destroys the old destination.

Sizes are bounded conservatively before allocation: V must not exceed
`Int.MAX // size_of[List[Int]]()`, and E must not exceed
`Int.MAX // (2 * size_of[Int]())`. Here `Int.MAX` denotes the mathematical
maximum signed Int, not a required Mojo API spelling. The edge bound keeps
doubled row capacities and allocation bytes representable. The vertex bound
also leaves room for CSR's V+1 offsets on the supported Linux x86-64 target.
Allocation exhaustion otherwise follows stdlib List behavior; it is not promised
to be a recoverable `Error`. There is no internal synchronization.

## Borrowing and invalidation

Both neighbor APIs take an immutable borrow and return stdlib `Span[Int, ...]`
with an immutable interior origin derived from the owning storage. Reading,
indexing, and iterating do not allocate or copy a row. Multiple immutable views
can coexist. Views cannot write destinations, escape the owner's lifetime, or
be used after its replacement or move. Graph mutation invalidates the adjacency
borrow even when it appends to a different row. End use of the view before
calling `add_edge`; request a fresh view afterward. Compiler origin checking
enforces this rule. The `[0]` expression in the return type identifies an
interior origin at compile time; it does not access element zero at runtime.
Empty graphs and isolated rows are safe.

CSR exposes no mutation operation. Replacing an entire CSR value is allowed
only subject to the same origin rules. A snapshot owns its buffers independently
of the source graph: later source insertion, replacement, or destruction does
not alter it. A deep copy likewise owns independent buffers. Underscore fields
are implementation details; modifying them directly is outside the contract
(Mojo naming does not provide enforced field privacy).

```mojo
var graph = AdjacencyListGraph(3)
graph.add_edge(0, 2)
graph.add_edge(0, 2)
for destination in graph.neighbors(0):
    print(destination)  # 2, 2, with no allocating row copy
var snapshot = graph.to_csr()
graph.add_edge(0, 1)  # snapshot remains [2, 2] for vertex 0
```

## Invariants and correctness

The adjacency list has exactly V rows, all containing valid IDs; its edge count
is the sum of row lengths. Construction establishes empty rows and zero edges.
Insertion validates both IDs before appending and then increments E once.
Only the selected row changes, preserving validity, counts, and row order.

For CSR, with offsets O and destination buffer D:

- `len(O) == V+1`, `O[0] == 0`, and `O[V] == E == len(D)`.
- Offsets are monotone: `0 <= O[v] <= O[v+1] <= E`.
- Every destination is in `[0,V)`.
- `D[O[v]:O[v+1]]` is exactly adjacency row v, in order and with multiplicity.

Conversion begins with offset zero. Before copying row v, the destination
buffer is exactly the concatenation of rows `[0,v)` and its length equals
`O[v]`. Appending the row in iteration order and then recording the new length
preserves this invariant. It proves both order equivalence and every CSR
condition by induction. Every row descriptor and every edge is visited once,
proving O(V+E) conversion. Reading two offsets and making a slice is O(1);
visiting that slice takes O(outdegree(v)).

## Stdlib inspection and references

The installed distribution provides compiled `lib/mojo/std.mojoc`. Inspection
used matching `mojo/v1.1.0` source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:

- [collections exports](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/__init__.mojo):
  List, Span, Deque, Array and other useful building blocks; no graph export.
- [list.mojo](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/list.mojo):
  capacity construction, deep copy, doubling append, slices, and interior origins.
- [span.mojo](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/span.mojo):
  borrowing construction from List and read-only iteration/indexing.

These are Apache 2.0 with LLVM Exceptions; notices and the root LICENSE remain
under ignored `sources/mojo-stdlib/`. No manual raw-pointer ownership is needed.
The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) were read;
compile-time use is limited to size bounds and stdlib types. Syntax is checked
with the pinned compiler, not inferred from the article's older syntax.

Boost.Graph is the sole external semantic target. The exact source/dependency
pins, configurations, order normalization, and reproducible comparison protocol
are in [references](references.md#boostgraph-directed-graph-storage).
The 61,042-line comparison passes. There is no performance comparison or speed
claim; complexity follows the invariants and allocation strategy above.

## Validation and example

`tests/test_graph.mojo` is integrated into `pixi run test` and uses an independent
flat edge-list insertion log, filtering by source to derive expected neighbors.
Six groups cover empty and isolated graphs; loops/parallel edges and exact
order; all 1,365 sequences of lengths 0..5 over the four directed edges on two
vertices; 5,125 deterministic insertions over sizes 1,2,7,31,65; a 4,097-edge
hub with 128 vertices; deep copies, moves and snapshot independence; and invalid
endpoints without mutation. Every checked snapshot verifies all CSR invariants.
The unsigned 64-bit LCG seed is 20260930, multiplier 6364136223846793005,
increment 1442695040888963407; each step uses `(state>>32)%V` and
`(state>>16)%V`, forcing source zero when `step%4 != 0`.

Local compile-negative probes also verify that writing either type's view,
using an adjacency view after insertion into another row, and using either
view after owner replacement are rejected by Mojo 1.1.0. They live in ignored
`experiments/graph-storage/tests/` with diagnostics in `profiling/graph-storage/`.
For reproduction, retain a `var view = graph.neighbors(0)`, perform the forbidden
write/mutation/replacement, then access `view[0]`; `mojo build -I src` must fail.
These probes are local ownership checks, not part of default runtime tests.

`examples/graph_bfs.mojo` now calls the public `breadth_first_search` on a CSR
snapshot. It asserts distances `[0,1,1,2,3,4,-1]`, with -1 for the isolated
vertex. See [graph algorithms](graph-algorithms.md) for the BFS/iterative-DFS/
topological-order contracts and `examples/graph_traversal.mojo` for forest and
cycle handling.

```sh
pixi install --locked
pixi run fmt
pixi run test
pixi run build
pixi run example-graph
mkdir -p profiling/graph-storage
pixi run mojo build -O3 --sanitize address -I src tests/test_graph.mojo \
  -o profiling/graph-storage/tests-asan
profiling/graph-storage/tests-asan
```

Native tests, example, and package build require no ignored source or trace
files. The Mojo compiler pin and `pixi.lock` remain unchanged.

Validation passed on 2026-09-30 in an isolated worktree based on main
`07e302c`: formatting, the full native test task, package precompilation, the
BFS example, and all six graph test groups at `-O3 --sanitize address`.
The pinned Boost comparison and the five compile-negative probes also passed.
