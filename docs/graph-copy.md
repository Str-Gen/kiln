# Copying directed graphs with stable edge identities

## F369 · Relabel the full graph

`relabel_graph(graph, labels)` borrows a
[DirectedGraph](graph-storage.md) and a permutation of all V
vertex IDs. Entry u gives the **new** ID of old vertex u. Empty
inputs give an empty copy. Reject a wrong length, duplicate,
negative or out-of-range label before examining any adjacency
row. The graph must provide stable counts, valid IDs and O(1)
indexed access. An unrepresentable count, negative degree, bad
endpoint encountered during copying or failed access raises.
No partially built copy escapes and the inputs remain unchanged.

`GraphCopy` owns the resulting CSR snapshot and three maps.
`GraphCopy()` creates an empty result in O(1) time and storage.
The following O(1) accessors also work for empty results.

| Accessor | Meaning |
|---|---|
| `graph()` | Borrow the new CSR, including all retained isolated vertices |
| `labels()` | Borrow the new ID per original vertex, or −1 for omission |
| `vertices()` | Borrow the original vertex at each new ID |
| `positions()` | Borrow the original flat arc position per new flat position |
| `original_edge_count()` | Read the total original arc count |
| `original_position(u, i)` | Map outgoing arc i of new vertex u to an original flat position, raising on either invalid index |

Flat positions start at zero and follow increasing **source**
ID, then outgoing row order. They are distinct even for identical
parallel arcs. A later source edit can change the numbering of
subsequent rows. Use the original snapshot when interpreting these
positions. Views borrow the result until its move, replacement
or destruction. They never borrow the input. Copying a result
duplicates all its storage. Moving takes constant time.

For each old row compute its start as the sum of earlier degrees.
Invert the permutation, then visit the original rows in new vertex
order. Append each translated destination and its original row
start plus local index. Record each row end as the current output
length. This preserves order, loops and multiplicity and pairs each
new edge with its unique original. As in CLRS fourth edition §20.1,
each adjacency list is scanned once. Use O(1+V+E) worst-case time
and result storage for E edges, with O(1+V) working storage.
Allocation failure follows the pinned List. Its dense index storage
is also the stdlib comparison for the maps. The pinned collections
module has no equivalent graph-copy algorithm.

## F370 · Copy a vertex-induced subgraph

`induced_graph(graph, vertices)` borrows an ordered selection of
distinct original vertex IDs. Entry i gives the **old** vertex
to place at new ID i. Missing original IDs get label −1. Reject
duplicate or out-of-range vertices and selections longer than V
before reading any rows. An empty selection copies no vertices or
edges and still records the original sizes. The existing
[filtered view](blue1/filtered_graph.md) instead masks arc positions
and retains the original vertex IDs.

Invert the ordered selection in a table initialized to −1. Visit
only selected source rows, retaining each destination exactly when
its label is nonnegative. This copies all and only arcs with both
ends selected, in source row order including loops and duplicates.
Read all V degrees to retain original positions, including degrees
of omitted rows. Use O(1+V+D) worst-case work for D arcs leaving
selected vertices. Store O(1+V+e) for the result with e surviving
arcs and O(1+V) extra for row starts. Geometric growth can briefly
require another O(e) words. Ownership, access requirements and
failure behavior follow F369.

## F371 · Copy vertices reachable from a source

`reachable_graph(graph, source)` requires a valid original vertex
ID. Every source is invalid for an empty graph. A valid source
is always new vertex zero, including when isolated. Number the
remaining vertices in outgoing breadth-first discovery order.
Unreachable labels are −1. Retain every outgoing arc of the
reached vertices, including non-tree, parallel and loop arcs.

Use the new-to-old table as the FIFO queue. Its consumed prefix
has complete output rows. Each label is assigned exactly once,
immediately before enqueueing. Each newly discovered target is
therefore reachable and receives the next available ID. Conversely
every reachable vertex is discovered by processing its predecessor
on a shortest path, as in CLRS fourth edition §20.2. The destination
of each copied arc has a label before the arc is appended. This
builds the copy in one scan of reachable rows without temporary
parent or distance arrays.

As for F370, read every degree to locate original positions but
only inspect endpoints in copied rows. For e reachable arcs use
O(1+V+e) worst-case work and peak storage. The inputs are borrowed
for the call and unchanged. F369 access and failure rules apply.

## F372 · Transport vertex and arc properties

`copy.vertex_properties[width](values)` and
`copy.edge_properties[width](values)` copy a dense borrowed span
in new vertex or new flat arc order. Index values by the original
vertex or source-major arc ID. A wrong original length raises even
when no record survives. Each surviving entry is copied once by
the type's copy operation. Width defaults to 1. Widths 2, 4, 8
and 16 use the existing checked SIMD gather for Int. Other types
always use ordered scalar copies. Full groups need no alignment
beyond element alignment. The tail uses individual reads.

`copy.read_properties(vertices, edges)` accepts a
`ReadableVertexMap` with the original vertex domain and a
`ReadablePropertyMap` with Int keys for the original arc IDs.
Reject a vertex domain mismatch before reads. Edge maps can be
sparse and need only support the IDs actually requested. Read
the new vertices in order, then arcs in new flat order. Return
two independent lists of owned optionals, preserving missing
values. A throwing lookup stops immediately, preserving any
previous callback effects and discarding the partial output.

No inputs are changed and no additional borrows escape. Empty
outputs use no property reads. For k returned entries take O(1+k)
work and storage plus the cost of the copies or map operations.
Reject unrepresentable result sizes before reading. The retained
maps identify each source record uniquely, so parallel arcs can
carry different values even when their endpoints coincide.
