# Directed graph traversal

`breadth_first_search`, `depth_first_search`, and `topological_order` are scalar
native Mojo algorithms for `AdjacencyListGraph` and `CSRGraph`. They borrow the
graph without mutation and return owned results. The foundation is CLRS,
*Introduction to Algorithms*, **fourth edition §§20.2–20.4**: BFS, DFS, and
topological sorting. DFS uses an explicit stack instead of recursive calls.

## Shared graph interface

Both storage types implement `DirectedGraph`, a compile-time trait with:

| Method | Contract |
|---|---|
| `vertex_count()` | Nonnegative fixed V, O(1) |
| `out_degree(v)` | Number of outgoing edges, including multiplicity, O(1); invalid v raises |
| `neighbor_at(v,i)` | Destination at position i, O(1), no allocation; invalid vertex or index raises |

Vertices are dense IDs in `[0,V)`. Every neighbor must be a valid ID, and each
row's degree and order must remain stable during traversal. Self-loops and
parallel edges are allowed. Built-in rows preserve insertion order, including
conversion to CSR. All queries are nonmutating. The indexed methods leave the
existing origin-checked `neighbors(v)` span API intact, and return integer
values with no borrowed references. Isolated rows have degree zero and reject
every neighbor index, including zero; empty graphs reject every vertex ID.

The trait checks method availability, not semantic laws or complexity. Custom
implementations must uphold the dense-ID, stable-order and O(1) access contracts;
V, row degrees and buffer sizes must be representable. Built-in size checks
already ensure representable traversal buffers. Algorithms do not repeatedly
validate every custom-graph invariant. User exceptions from graph queries
propagate and no partial result is returned. There is no runtime dispatch or
graph conversion. Each algorithm is compiled and tested for both native types.

## Public results and edge cases

`breadth_first_search(graph, source)` returns `BFSResult`:

- `distances`: V integers, minimum number of directed edges from source;
  `-1` for unreachable vertices, and zero for the source.
- `parents`: V integers, the predecessor that first discovered each vertex;
  `-1` for the source and unreachable vertices. Consult distances to distinguish
  those cases. Parent choices follow FIFO discovery and outgoing row order.
- `order`: reachable vertices in discovery order, source first, without
  duplicates. This is also their queue processing order.

`result.path_to(v)` returns the vertices of a shortest path from the source to
v, both included, in O(1+path length). It is empty for an unreachable v. Invalid
IDs raise.

Source must lie in `[0,V)`. Negative, out-of-range and extreme IDs raise `Error`
before allocation; every source is invalid in an empty graph. All edges have
unit cost; this is not a weighted shortest-path routine.

`depth_first_search(graph)` returns `DFSResult`, a **complete forest**:

- `parents`: V integers, `-1` exactly for forest roots.
- `roots`: roots in ascending ID order. The algorithm tries every vertex in
  ascending order and starts a new tree only when it is still unvisited.
- `discovery_order` and `finish_order`: permutations of all V vertices,
  matching recursive DFS that visits outgoing rows in stored order.
- `has_cycle`: whether any component contains a directed cycle. A self-loop
  is a cycle; repeated edges in the same direction alone are not a cycle.

An empty graph gives empty lists and `has_cycle=False`. DFS reports cycles
without raising and still completes the forest. It has no source parameter;
reachability from one source is available through BFS.

`topological_sort(graph)`, also available as `topological_order(graph)`, returns a `List[Int]` containing reverse DFS finish
order. Every vertex occurs once, and every directed edge points forward. This
is deterministic for fixed vertex/neighbor order, but is not necessarily the
lexicographically smallest valid order. Empty input returns an empty list.
A directed cycle anywhere raises `Error`, including one unreachable from vertex
zero; no partial order escapes. The graph remains unchanged on success/failure.

Results have no graph references and survive mutation, replacement or destruction
of the graph. Result structs expose caller-owned fields and fieldwise construction;
editing those fields or constructing arbitrary records does not validate their
invariants. Copy duplicates all Lists; move transfers buffers in O(1). Results
and copies can be mutated independently. No traversal iterator or visitor API,
path reconstruction, timestamps, or edge classification is exposed in this scope.

## Bounds and correctness

With the built-in representations, all three routines take **O(V+E+1) worst-case
time** and **O(V+1) total output plus auxiliary storage**, with constant-time
integer operations. BFS more precisely scans only edges leaving reachable
vertices, plus O(V) initialization. Each result copy/destruction is bounded by
O(V+1); no graph copy is made. Allocator wall-clock latency is outside the
algorithmic bounds and allocation failure follows stdlib behavior.

Every queue, stack and result list reserves V entries before traversal. Integer
distance cannot exceed V-1. A DFS frame holds a vertex and its next outgoing
index; at most V frames are active. Indexed neighbor access reads integers
without row copies, and obtaining a degree is O(1). Rechecking degree on frame
resumption therefore adds O(V+E) work, not quadratic row rescanning.

BFS marks a vertex before enqueuing it, so it enters the queue at most once.
The queue contains vertices in nondecreasing distance order; first discovery
from a vertex at distance d establishes a shortest path of length d+1. The
parent records that edge. A head cursor avoids front removal and suffix shifts.
The queue storage becomes the returned discovery order, without an extra copy.

DFS colors vertices white (unvisited), gray (on the active path), or black
(finished). Before descending a tree edge it advances the parent's cursor,
preserving exactly the suspended recursive call state. A frame is popped only
when all its outgoing edges have been considered. Every edge advances one
cursor once and each vertex is pushed/popped once. Gray-target edges are back
edges to an active ancestor, including self-loops; a directed graph is cyclic
exactly when a complete DFS finds such an edge. Black targets, including a
second parallel edge after its child's completion, are not back edges.

For an acyclic graph, every edge's target finishes before its source: a white
target finishes during descent, a black target already finished, and a gray
target would establish a cycle. Reversing finish order therefore orders every
edge correctly. Topological sorting reuses complete DFS, checks `has_cycle`,
and copies finish IDs in reverse order; discarded forest fields are O(V).

## Stdlib and Boost

Mojo 1.1.0's inspected collections exports provide List/Span and queue building
blocks, with no graph export. We reuse preallocated owning Lists for integer
arrays and the explicit frame stack; append/pop operate within reserved capacity.
The same pinned stdlib inspection as [graph storage](graph-storage.md) applies.
There is no foreign runtime dependency and no SIMD or performance claim.

Boost.Graph 1.85.0 BFS/DFS/topological-sort headers provide the external semantic
comparison. Visitors collect equivalent arrays; Boost's reverse-topological
output is reversed for our forward-order API. Canonical row order is matched
before comparing parent choices and DFS order. See
[pins, protocol and results](references.md#boostgraph-traversal-algorithms).

## Validation

`tests/test_graph_algorithms.mojo` runs under `pixi run test`. It checks the empty
graph, all 530 directed graphs on one through three vertices, all 256 four-edge
sequences on two vertices, and 64 seeded graphs mixing DAGs and arbitrary graphs.
An independent flat edge log drives Floyd–Warshall distances/reachability and a
small recursive DFS oracle. Tests check both native representations, BFS parent
edges and distance layers, exact DFS permutations, every topological edge, cycle
failure, fixed tie-breaking, loops and duplicates. Separate cases cover invalid
IDs/indices, independent result copies surviving graph replacement, a cycle in
a disconnected component, and a 20,000-vertex chain without recursive traversal.

```sh
pixi run test-graph-algorithms
pixi run example-graph
pixi run example-graph-traversal
pixi run fmt
pixi run test
pixi run build
```

All native tests/examples need only the tracked library and pinned compiler.
Optional external traces and sanitizer binaries live under ignored
`experiments/graph-algorithms/tests/` and `profiling/graph-algorithms/`.

Validation on 2026-09-30 passed formatting, the full native test task, package
build and both graph examples with Mojo 1.1.0. All five new test groups also
passed at `-O3 --sanitize address`. The 100-graph Boost comparison matched all
34,546 output lines across both representations; no performance result is claimed.

## Horizon graph operations

The directed graph types also support [stable CSR construction from
arcs](blue1/csr_arcs.md), an [incoming index with original arc
positions](blue1/graph_transpose.md), [multiple BFS sources](blue1/multi_source_bfs.md)
and [cancellable DFS events](blue1/dfs_events.md). See the
[Mojo 1.3 checks](blue1/horizon.md#d25) for their input domains,
comparison limits and timings.
