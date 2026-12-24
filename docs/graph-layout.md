# Vertex properties and graph layout

A graph fixes adjacency. An application can keep several independent
property maps for the same vertex domain, then inspect candidate
orderings without changing a row.

```mojo
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    DenseVertexMap,
    auto_cuthill_mckee,
    gather_vertex_properties,
    graph_bandwidth,
    graph_wavefront,
)


def main() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(5, [E(0, 4), E(4, 1), E(1, 3), E(3, 2)])
    var labels = DenseVertexMap[Int](5, fill=0)
    for v in range(len(labels)):
        labels.put(v, 10 + v)
    var plan = auto_cuthill_mckee[4](g)
    print(gather_vertex_properties[4](labels, plan.order))
    var shape = graph_bandwidth[4](g, plan.order)
    print(plan.original_bandwidth, shape.bandwidth, shape.profile)
    print(graph_wavefront[4](g, plan.order).counts)
```

The path starts with an edge between IDs 0 and 4. In traversal order
every edge joins consecutive positions. The maximum span falls from
4 to 1. Four positions have two active rows and the last has one.
This improvement depends on the graph.

## F033 · Vertex properties

[Example](../examples/vertex_property.mojo) · [Tests](../tests/test_vertex_property.mojo)

`ReadableVertexMap` has an associated `Value` type that supports
copying and destruction. `len(map)` is the fixed size n of the ID
domain. Only 0 ≤ v < n is valid. `get(v)` borrows the map and returns
an optional copy. A valid but unassigned ID yields `None`. An invalid
ID raises. `WritableVertexMap` adds `put(v, value)` to consume the
value and insert or replace an assignment. A custom readable map can
compute values on demand. A writable map can also reject writes.

The built-in maps own their elements. Let k be the number of requests,
C the sparse table capacity and a the number of live assignments.
Bounds assume constant-time value operations and sufficient memory.
Add the actual costs of element copies and destruction for other types.

| Operation | Domain and result | Work and storage |
|---|---|---|
| `DenseVertexMap[T](values^)` | Take a List. Each entry starts assigned. | O(1) transfer |
| `DenseVertexMap[T](n, fill=x)` | Copy x n times. Reject negative n and unrepresentable bytes. | O(1+n) time and storage |
| `SparseVertexMap[T, p](n)` | Start without assignments. Require n ≥ 0. | O(1) time and storage |
| `len(map)`, sparse `mapped_count()` | Return n and a respectively | O(1) |
| `get(v)`, `at(v)` | Copy or borrow one property. A missing assignment raises for `at`. | Dense O(1), sparse expected O(1) and worst O(C+1) |
| `put(v, value)`, sparse `remove(v)` | Set a value or erase it. Removal returns whether the ID was assigned. | Dense O(1), sparse expected amortized O(1) under the hash assumptions below |
| Dense `values()` | Lend a span with the owner's mutability, including an empty span | O(1) |
| Sparse `reserve(r)` | Require 0 ≤ r ≤ n and representable table storage. Reserve for r live IDs. | O(1) if already sufficient, otherwise the rehash bound below |
| `gather_vertex_properties[w](map, ids)` | Return an owned List of copies in request order. Reject invalid or missing IDs. | k lookups, O(1+k) output and O(w) scratch |
| `scatter_vertex_properties(map, ids, values)` | Copy into the map in encounter order. The last duplicate wins. | O(1+k) checks and k writes, O(1) scratch beyond map growth |

For a custom map, count k length checks or fewer, and charge its own
read and write costs. Both batch operations borrow IDs and scatter
borrows its values. Scatter checks equal lengths and every ID before
the first assignment. If `put` itself fails, earlier writes stand.
Empty requests return an empty List or do nothing. Nonempty requests
against an empty domain raise. Empty domains and sparse maps with
no assignments are valid. A gather rejects unrepresentable output
sizes before accessing the map.

`at` lends a reference with the owner's mutability. End all borrows
before moving, replacing or destroying the owner. End sparse borrows
before writes, removal or reservation because slots can move. A map
copy owns a separate data structure with the element type's usual
copy semantics. It costs O(1+n) for dense storage or O(1+C) for sparse.

The sparse map reuses [HashMap](hash-probing.md). Expected costs
assume well-distributed digests. A probe can visit every occupied
slot. Rehashing into C′ slots takes expected O(1+C+C′) work,
worst O(1+C+C′+a²) under collisions and O(1+C′) temporary storage.
Probe width p is 1 by default or 8, 16, 32 or 64. Wider probes
use control bytes on little-endian targets. The domain can be much
larger than the table. Read misses never insert.

The independent request width w defaults to 1 and can be 2, 4, 8
or 16. Dense Int groups first range-check each lane. An invalid lane
uses address zero in nonempty storage and marks the result invalid.
This permits finishing initialization before throwing. Sparse groups
check all indices and compute independent integer digests. Multiply
the ID by `0x9E3779B97F4A7C15` and XOR the two 64-bit halves of
the product. The scalar path widens to 128 bits. The vector path
assembles the halves with 32-bit digits using the same routine as
[blocked Bloom filters](packed-masks.md). Wider probing policies also
prefetch the home slots of a valid group. Each lookup still compares
the full key. Tails are scalar. Other maps use individual reads.
Scatter stays ordered because destinations can coincide.

The pinned stdlib supplies List, Span, Dict and Optional. List and Dict
model dense and sparse values in the default tests. These maps attach
a domain, checked batch operations and uniform access to an ID.
See CLRS, fourth edition, sections 10.1 and 11.4.

## Common graph conventions

F034–F036 borrow an immutable [simple undirected graph](blue1/core_numbers.md).
It contains V vertices, E distinct edges and no self-loops. Construction
rejects loops and bad IDs. Parallel copies of an edge collapse in order
of first encounter. Inputs remain unchanged. Output Lists are owned and
independent. Editing them does not recompute the summaries.

An order maps position to vertex. For a supplied order, first check
the length and use [invert_permutation](sequence-rearrangement.md)
to construct p mapping vertex to position. A missing, repeated or
out-of-domain vertex raises. Both measurements use O(1+V+E) time
and O(1+V) extra space including results. Copying a result costs
O(1+V). The empty permutation of the empty graph gives empty Lists
and zero summaries. Width w has the same choices as for gather.

## F034 · Bandwidth and profile

[Example](../examples/graph_bandwidth.mojo) · [Tests](../tests/test_graph_bandwidth.mojo)

`graph_bandwidth[w](g, order)` returns `BandwidthProfile`.
For each u reduce the positions of u and all its neighbors to the
smallest L and largest H. Only those endpoints can maximize the
absolute difference from p(u). The result contains

- `spans[u] = max(p(u)−L, H−p(u))`, zero for an isolate
- `bandwidth`, the maximum span or zero for an edgeless graph
- `profile = V + sum(spans)`, the Boost.Graph convention

Reject a profile sum exceeding Int. This profile counts the maximum
distance on either side of the diagonal for each vertex. A one-sided
envelope has a different formula. Full groups gather neighbor positions
and reduce extrema. Single neighbors and tails use scalar comparisons.
The [explicit-start ordering](blue1/cuthill_mckee.md) uses the same
vertex span calculation.

## F035 · Pseudo-peripheral starts

[Example](../examples/pseudo_peripheral.mojo) · [Tests](../tests/test_pseudo_peripheral.mojo)

`pseudo_peripheral_starts[w](g)` returns one vertex per component in
increasing order of each component's least ID. An isolate chooses
itself. The empty graph yields no starts. Begin at that least ID and
run breadth-first searches in neighbor order. In each search choose
the first minimum-degree vertex of the last layer as the next candidate.
Stop with the **current** root when its eccentricity fails to improve
strictly over the previous search.

All vertices enqueued during a layer belong to the next layer. Mark
them on discovery to preserve the order of the first parent that
reached each one. An integer stamp per vertex distinguishes successive
searches and also tells the outer loop which components are finished.
A fixed FIFO holds at most V IDs. A SIMD group in a simple row has
distinct valid IDs. Gather their stamps, scatter the new epoch when
needed and append the fresh lanes in increasing lane order. This
preserves the scalar discovery rule even when only some lanes are new.

For a component of v vertices, e edges and diameter D, one search
costs O(v+e). The queue length after it finishes equals v. A shortest
path is simple and a path via a root of eccentricity h connects any
two vertices in at most 2h edges. Keep the smallest bound seen so far
from v−1 and 2h. If h reaches the bound, the next candidate's search
cannot improve. Return that candidate immediately. Otherwise the
increasing sequence of integer eccentricities is bounded by D,
so at most D+2 searches suffice. The graph's size bound leaves room
in Int for twice V stamps. Total time is O(1+V+Σ(D+2)(v+e)) over
components, with O(1+V) space. See CLRS, fourth edition, sections
20.1–20.2 for adjacency lists and breadth-first search.

`auto_cuthill_mckee[w](g, reverse=True)` feeds those starts to
`cuthill_mckee`. Each parent sorts its new children by degree, then
ID. Reverse the entire concatenation by default. The owned result has
`order`, `inverse`, `original_bandwidth` and `bandwidth`. Add
O(1+E+V log(V+1)) worst-case time and O(1+V) space. Empty gives two
empty Lists and two zeros. A pseudo-peripheral vertex need not be a
diameter endpoint. This heuristic does not guarantee smaller bandwidth.

## F036 · Wavefront

[Example](../examples/graph_wavefront.mojo) · [Tests](../tests/test_graph_wavefront.mojo)

`graph_wavefront[w](g, order)` returns `Wavefront`. At position i,
count the current vertex and each later vertex adjacent to at least
one vertex at positions 0 through i. Store that count in `counts[i]`.
For each vertex u the first such position is the lower endpoint L
from F034 and the last is p(u). The row is active on every position
of that closed interval. An isolate contributes on its own turn.

There is exactly one departure before every position except zero.
Initialize the changes to −1, set the first to zero if present, and
add one at each row's L. An [inclusive scan](scan.md) gives all counts
because its prefix counts entries minus previous departures. A second
pass computes `peak`, `mean` and `rms`, the maximum, arithmetic mean
and square root of the mean square. Sum as binary64 with compensation
between groups. Counts remain integers in [1,V] for nonempty input.
Mean and RMS can round differently across widths on large inputs.

## Validation

The default tasks `test-vertex-property`, `test-graph-bandwidth`,
`test-pseudo-peripheral` and `test-graph-wavefront` include dense
distance matrices, prefix sets, independent layer reconstruction and
all 1,100 labeled simple graphs through five vertices. The tests
also exercise strided key patterns, computed properties, duplicate
writes and a five-search path through successive candidates.
The stdlib has no matching sparse ordering metric. See the
[Boost protocol](references.md#graph-layout-panels) and the
[wave review](f-series/review-wave09.md).
