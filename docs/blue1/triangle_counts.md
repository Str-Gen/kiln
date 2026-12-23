# D113 · Degree-oriented triangle counts

[Example](../../examples/triangle_counts.mojo) · [Native contracts](../../tests/test_triangle_counts.mojo)

Borrow a [SimpleUndirectedGraph](core_numbers.md). Its constructor
rejects loops and collapses parallel or reversed copies. Empty
gives zero and no per-vertex entries. TriangleCounts owns an Int
count per vertex, a UInt128 total and the UInt128 number of
candidate two-edge walks tested. Copying costs O(1+V). No input
changes or views escape.

Orient each pair from smaller (degree, ID) to larger. For a fixed
u stamp each forward neighbor with u. Then for each u → v scan
the forward neighbors w of v, counting a hit exactly when w is
stamped u. Each triangle has exactly one sorted order u,v,w and
contributes one hit there. Count all three vertices on that hit.
The number incident on any vertex is bounded by E, as each has
a distinct opposite edge. The global count and probe count are
at most E², safe in 128 bits under the graph's edge limit.

A vertex of degree d > 0 has at most min(d,2E/d) forward edges,
since each destination has degree at least d. This is at most
√(2E). Peak scratch holds V forward rows with E logical entries,
a V-entry stamp array and O(1) counters. Including results and
geometric list capacity, O(1+V+E) space. There are at most
E√(2E) probes, giving O(1+V+E√E) total time.

Tests compare all triples on 33,868 graphs through six vertices,
including reversed duplicates. The 65,537-vertex star has zero
probes and the 128-clique has 341,376 hits and as many probes.
See [comparison](horizon.md#d113).
