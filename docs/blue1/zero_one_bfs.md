# D109 · Zero-one breadth-first search

[Example](../../examples/zero_one_bfs.mojo) · [Native contracts](../../tests/test_zero_one_bfs.mojo)

Borrow a list or immutable span of directed WeightedEdge records.
Validate dimensions, all endpoints, the source (even a graph with
no edges needs a vertex) and weights before search. Allow loops
and parallel edges. Return an owned DijkstraResult. A distance of
−1 denotes unreachable. Absent parent vertices and edges are −1,
including those of the source. Store original input edge IDs.
Only a strict improvement replaces the current witness. Every
parent is already settled, so zero cycles cannot create parent
cycles. The pinned stdlib supplies List and Deque. See also the
[heap baseline](../weighted-graph-algorithms.md).

Require weights 0 or 1. Think of each queued occurrence as carrying
the label at insertion. After popping a minimum d the remaining
labels are d or d+1, in order. Push improvements of cost zero to
the front and those of cost one to the back. A superseded occurrence
therefore follows the improvement and finds its vertex settled.
The first pop settles the true shortest label by the nonnegative
cut argument. An optimal simple path uses at most V−1 unit edges.

Each vertex scans its row once and each edge adds at most one
deque entry. Including adjacency, peak storage and total time
are O(1+V+E) with amortized deque growth. Tests compare all
three-vertex directed absent/zero/unit edge choices with heap
Dijkstra and follow every finite witness. [External comparison](horizon.md#d109).
