# Undirected graph augmentation

Use zero-based vertex IDs and [undirected edges](blue1/undirected_components.md).
Input positions identify edges. All results own their storage and leave
the input unchanged.

## F205 · Connecting components

[Example](../examples/connecting_edges.mojo) ·
[Tests](../tests/test_connecting_edges.mojo)

`connecting_edges(n, edges)` returns a list of new edges. It accepts
loops, parallel edges and isolated vertices. The same size and endpoint
checks as `connected_components` apply. An empty graph or a single
component needs no new edges. Order components by least vertex and join
each component's greatest vertex to the next component's least vertex.
Input order and edge orientations cannot change these endpoints.

Use the depth-first forest of CLRS, fourth edition §20.3. Each new root
introduces the next dense label. A forward scan identifies the first
vertex of each component after the first. A second scan keeps the last
vertex of each component with a successor. These edges form a path on
the contracted components. Each reduces the number of components by
one, the most any single edge can achieve. Thus the list has the minimum
size max(0, c − 1) for c components. Incidence construction and traversal
cost O(1 + V + E) time and space, including O(1 + c) output. Scans are
linear, ordered and scalar. The pinned standard library supplies lists
and queues but has no corresponding graph operation.
