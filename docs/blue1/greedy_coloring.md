# D35 · Greedy vertex coloring

[Example](../../examples/greedy_coloring.mojo) · [Native contracts](../../tests/test_greedy_coloring.mojo)

`greedy_coloring(g, order)` borrows a
[SimpleUndirectedGraph](core_numbers.md) and a List containing
each vertex ID exactly once. Reject a wrong length, duplicate or
out-of-range ID before coloring. In the supplied order, use the
first nonnegative color absent from already colored neighbors.
The returned VertexColoring owns a List `colors` indexed by
vertex ID and an Int `color_count`. Colors are contiguous from
zero. An empty graph with empty order uses zero colors. An
isolated vertex always receives color zero. The result remains
valid after input changes. Greedy coloring can use more colors
than an optimal coloring.

## Proof and review

During validation mark each vertex once, changing its sentinel
from −2 to −1. A successful pass leaves every entry at −1. Reuse
the array for colors. Immediately before choosing a color for u,
an entry equals u exactly when a previously colored neighbor
uses the corresponding color. No stale stamp can equal u because
the order is a permutation. Scanning from zero therefore finds
the first allowed color. When every existing color is forbidden,
the next consecutive color is free. Before each assignment fewer
than V vertices have colors, so all indices and the count fit
the prepared graph bounds.

Each successful probe of a forbidden color requires a distinct
earlier neighbor. Over all vertices this charges at most E probes,
in addition to two adjacency scans per edge and O(V+1) other work.
Worst-case time is O(V+E+1), with one V-element Int array for
marks and one in the result. Copying costs O(V+1). For a
[smallest-last order](smallest_last.md), a vertex has at most
degeneracy earlier neighbors, so degeneracy + 1 colors suffice.

The pinned stdlib has no greedy graph coloring. Check every
permutation of every simple graph through five vertices
(124,470 graph and order pairs) and the smallest-last bound.
The independent test recomputes blocked colors and minimality.
On a 64-by-64 crown graph the tests require 64 colors under one
ordering and two under another. They also exercise eight invalid
orders, including extreme Int values, and mutate a valid order
after the call. See [measurements](horizon.md#d35).
