# D110 · Circular Dial search

[Example](../../examples/dial_paths.mojo) · [Native contracts](../../tests/test_dial_paths.mojo)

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

Require a nonnegative Int bound and weights between zero and that
bound inclusive. Use the actual maximum W, zero for no edges.
Reject unrepresentable bucket arrays and W+1 overflow. Choose
a practical W for available memory. A huge declared bound alone
does not allocate that many buckets.

Store a label d at index d mod (W+1) of a [bucket queue](bucket_queue.md).
While processing distance d all outstanding labels lie in [d,d+W].
They cannot collide across different distances in the ring.
Drain the current bucket including newly reached zero-weight
neighbors before advancing. Older entries for improved vertices
encounter an already settled vertex. The first removal thus
settles a minimum. This also covers a one-slot ring.

Skip additions exceeding Int64.max and flag the destination.
If a flagged vertex remains unreached its optimum is too large
and the solve raises. Conversely on a shortest path to any vertex
with such an optimum the first unrepresentable prefix has a
representable predecessor, whose scan sets the flag.

For h = 1+ceil(log₆₄(W+1)), initialization takes O(1+V+E+W).
Cursor travel is at most VW including stale entries. Each edge
can enqueue once. Including amortized row growth and occupancy
maintenance total time is O(1+V(1+W)+Eh), peak space O(1+V+E+W).
Tests cover repeated wraps, bucket word boundaries, stale copies,
isolates and random comparisons to heap Dijkstra. [External comparison](horizon.md#d110).
