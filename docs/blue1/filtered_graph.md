# D105 · Lazy CSR edge masks

[Example](../../examples/filtered_graph.mojo) · [Native contracts](../../tests/test_filtered_graph.mojo)

`filtered_graph(graph, mask)` borrows a [CSRGraph](../graph-storage.md)
and one Boolean per original flat CSR position. Keep the matching
arcs where the bit is true. This position is in source-major order,
stable within each row. It can differ from an unsorted input log.
A length mismatch raises even on empty input. Construction, storage
and copying of `FilteredGraph` cost O(1). Stop using the view and
its iterators before moving, replacing or changing either owner.

Vertex IDs never change. `vertex_count()` is O(1), even for zero
vertices. `edges(u)` validates u and returns a borrowed iterator
in O(1). Each yielded `FilteredArc(edge_id,destination)` is an
independent scalar snapshot. The iterator advances a flat index
once per candidate, emitting exactly the true positions and
preserving loops and parallel arcs. A single next can skip the
entire row. A full pass and `out_degree(u)` take O(1+d) for the
**original** degree d. Invalid vertices raise. `edge_count()`
counts true bits in O(E+1). All scans use constant scratch.

The DirectedGraph interface requires constant-time indexed
neighbors. Use `materialize()` to obtain that contract. It packs
the selected rows into an independent CSR, giving the surviving
arcs new compact positions. Takes O(1+V+E) time and O(1+V+selected)
space including adjacency-list staging.

Compare all masks on small multigraphs with explicit arc logs,
including repeated iterator passes, isolates, invalid inputs
and a row of 65,537 arcs with just the last bit set. The pinned
stdlib supplies origin-checked spans and iteration. See the
[external comparison](horizon.md#d105).
