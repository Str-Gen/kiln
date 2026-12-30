# D111 · Bidirectional shortest paths

[Example](../../examples/bidirectional_dijkstra.mojo) · [Native contracts](../../tests/test_bidirectional_dijkstra.mojo)

Borrow a directed WeightedEdge list. Validate dimensions, storage
bounds, nonnegative Int64 weights and both endpoints including
on empty input. Permit loops and parallel arcs. Each WeightedPath
owns vertices, input edge IDs and an exact signed 128-bit weight.
A simple path has at most V−1 edges. Under the checked vertex
bound even two such sums and a further edge fit in 128 bits.
Copies take linear space and time in the path length plus one.
A self query has one trivial path with no edges.

Return None for unreachable targets. Use two min-queues
and a [transpose](graph_transpose.md) mapped back to input
positions. Settle a minimum on the cheaper side and update the
best walk whenever a tentative label improves at a vertex seen
in both directions. Each improvement uses a settled predecessor
and yields a concrete path. Ties leave that predecessor in place.

## Stopping rule

Suppose a path cheaper than the best walk exists. If it has
a vertex unsettled on both sides, the cost of each corresponding
prefix and suffix is at least the relevant frontier minimum,
by the first unsettled vertex on that side. Their sum bounds
the walk from below. Otherwise every vertex is settled on at
least one side. If an endpoint was reached by the opposite
search the best bound is already optimal for that endpoint.
In the remaining case some edge crosses from a forward-settled
vertex to a backward-settled vertex. Its relaxations or cheaper
existing labels have already joined the searches at no greater
cost. Thus stop when the sum of minima reaches the best bound.
If a frontier empties its reachable set is exhausted.

Stitch the predecessor chains at the best meeting vertex and
erase any closed portions via a vertex-to-stack-position array.
Each erased portion must cost zero by optimality. Each chain
uses settled predecessors so reconstruction takes O(V). Build
and peak working storage are O(1+V+E). Total worst time is
O(1+E+V log(V+1)) with the default Fibonacci queues, or
O(1+(V+E) log(V+1)) with `bidirectional_dijkstra[IndexedDijkstraQueue]`.
Both give the same path. No heap handle or borrowed row escapes.
Tests run all pairs on asymmetric multigraphs, adversarial early
meetings, zero cycles and sums beyond Int64. [Comparison](horizon.md#d111).
The timings predate the Fibonacci default and describe the indexed binary heap.
