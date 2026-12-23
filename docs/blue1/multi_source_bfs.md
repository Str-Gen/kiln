# D27 · Multiple BFS sources

[Example](../../examples/multi_source_bfs.mojo) · [Native contracts](../../tests/test_multi_source_bfs.mojo)

`multi_source_bfs(g, sources)` borrows a DirectedGraph and an ordered
List of starting vertex IDs. Reject any invalid source before building
the result. Each distinct source starts at distance zero, owns itself
and is enqueued once in first-occurrence order. For every other
reachable vertex choose a source at minimum outgoing hop count, with
ties won by the earliest source in the List. Among equal paths from
that owner use first discovery in the given outgoing row order.

The returned `MultiSourceBFSResult` owns vertex-indexed distances,
owners and parents plus the reachable discovery order. A parent is
the preceding vertex on a shortest path or −1 at a source. All three
fields are −1 for unreachable vertices. An empty source List reaches
nothing, including on an empty graph. `path_to(v)` returns a new
List from owner to v inclusive, empty if unreachable. Invalid vertices
raise. The result survives input mutation or destruction. Public
fields describe the original snapshot, keep them unmodified when
calling path_to.

## Proof and review

Use the FIFO invariant of CLRS 4th ed., §20.2. The suffix of the
discovery list holds the queue. Mark before enqueueing, including
the source layer. Inductively each layer is grouped in source
preference order. Scanning outgoing edges in that order appends
the next layer in the same preference order, with earlier claimants
winning ties. An ignored path to a vertex cannot offer a better
suffix, since its prefix is longer or tied and less preferred.
Following a parent decreases distance exactly once per edge and
retains the owner.

For S supplied IDs, a complete traversal takes O(S+V+E+1) worst-case
time under DirectedGraph access laws. Each vertex is enqueued at
most once, so distances fit in V−1 when nonnegative. Use the same
vertex bound as the built-in graphs. The result uses four buffers
of V Int slots, with constant extra scratch. Copying is independent
and O(V+1). A path of L vertices takes O(L+1) time and storage.
Allocation follows List. Reconstruction checks the length and
each predecessor step defensively. It cannot certify arbitrary
edits to the snapshot against the original graph.

Check all 512 three-vertex digraphs with 40 source lists each.
Compare separate single-source traversals and an independent
Deque and Set for discovery order. Verify every edge in each
reconstructed path. Include duplicate arcs, isolated vertices,
65,537 source occurrences, invalid final sources, ties in both
orders and deliberate damage to predecessor fields. See the
[external replay](horizon.md#d27).
