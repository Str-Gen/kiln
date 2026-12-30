# D37 · Reusable multi-source Dijkstra

[Example](../../examples/multi_source_dijkstra.mojo) · [Native contracts](../../tests/test_multi_source_dijkstra.mojo)

`MultiSourceDijkstra(n, edges)` checks dense IDs in [0,n) and
nonnegative Int64 weights. Each directed WeightedEdge retains
its original index, including loops and parallel arcs. The workspace
owns its graph and buffers. Empty graphs are valid.
`search(sources)` borrows a List of vertex IDs. Ignore duplicate
occurrences. A nearest source wins, breaking equal distances by
**first occurrence in the List**. A zero-cost path from an earlier
source can therefore take ownership of another source. Among
equally good paths, extract the smallest vertex ID for equal
(distance, source position), relax in input order and keep the
first equal candidate. Reject invalid sources and searches where
any reachable shortest distance exceeds Int64.max. A failed
search preserves the last successful answer.

`result()` borrows the current MultiSourcePaths. Initially it is
as for an empty source list. Each of `distances`, `owners`,
`parents` and `parent_edges` is indexed by vertex. All four are
−1 if unreachable. At a root both parent fields are −1, otherwise
they give the preceding vertex and original edge index. Finish
using the reference before a new search, move or destruction.
Use `.copy()` for an independent snapshot. Keep its fields
unmodified when calling `edge_path_to(v)`, which returns an
owned List of edge indices in source-to-v order. An invalid
vertex raises. The path is empty both for an unreachable
vertex and for a root, distinguished by its distance.

## Proof and bounds

Use CLRS fourth edition §22.3 on labels ordered by (distance,
source position). Equivalently a virtual source seeds each
distinct start with its best zero-distance label. Arc extension
adds nonnegative cost and preserves the source position. It
preserves label order and cannot improve the prefix, so the first
unsettled vertex of any hypothetical better path would already
have a better queued label. Thus extraction finalizes both fields.
Relax only to unsettled vertices. Every parent was finalized
earlier, preventing parent cycles even on zero-cost circuits.

The workspace uses the [existing CSR builder](../weighted-graph-algorithms.md)
and a [Fibonacci queue](../addressable-storage.md#choosing-a-dijkstra-queue).
`MultiSourceDijkstra[IndexedDijkstraQueue]` selects the
[indexed heap](../indexed-priority-queue.md). A vertex with
a tentative distance has exactly one queue entry until extraction.
Flags mark settled vertices, and each label keeps its source
position. The queue retains its storage between searches. Use the pinned lexicographic Tuple
order on labels and ascending vertex ID for the final tie.

Check each addition before forming it. Flag an unrepresentable
crossing and skip it. Every representable shortest path has
representable prefixes. If a reachable optimum is too large,
a path to it must have a first vertex with no representable
path. An incoming arc from a vertex with a finite label will
flag it. A flag on a vertex with some other finite path is
harmless. Scan flags after draining the queue. Only a successful
run swaps staging and current results.

Preparation copies E edges once, builds E integer indices with
V+1 offsets, and allocates the queue positions, V source
positions, V settled and V overflow flags and two sets of four V-element arrays. Check
the weighted graph and priority entry bounds before allocation.
Construction uses O(V+E+1) work and storage. Allocate the edge
snapshot for E entries even when the caller reserves more space.
For S supplied IDs, a
search costs O(1+S+E+V log(V+1)) worst case, or
O(1+S+V+(V+E)log(V+1)) with the indexed heap. The reset touches
V entries, duplicates never require a second insertion, and
each edge can cause at most one decrease or insertion. The
queue grows to at most V entries over all searches. A result borrow
is O(1), a copy O(V+1), and reconstruction O(1+path length)
time and storage. List allocation still depends on available RAM.

## Review

Compare distances to a separate zero-cost super-source and
both labels to independent repeated relaxation on 729 ternary
three-vertex digraphs with nine source lists each. For seed 3701
verify every parent edge and running prefix on 630 further
searches across 35 directed multigraphs. Reverse priority on a
32,769-vertex zero chain with every vertex initially in the heap.
Test 65,537 repetitions, destruction of input, snapshot edits,
extreme sources, exact Int64.max, a discarded overflowing
alternative and repeated success after late failure. The pinned
stdlib offers a binary heap but no indexed source-labelled graph
solver. See [measurements](horizon.md#d37). The timings predate the Fibonacci default and describe the indexed binary heap.
