# D103 · Toggle marks and find nearest marked vertices

[Example](../../examples/centroid_marks.mojo) · [Native contracts](../../tests/test_centroid_marks.mojo)

Create `CentroidMarks(parents)` with −1 roots. Reject invalid
parents, cycles and unrepresentable buffers. All vertices start
unmarked. Inputs may be released. Copies own separate state.
Empty input gives length and height zero. No references escape.

* `toggle(v)` flips the mark and returns its new state.
* `nearest(v)` gives None when no marked vertex shares the
  component. Otherwise `NearestMark(vertex,distance)` minimizes
  the number of original edges, then original ID. Self is eligible.
* `marked(v)` tests membership. `levels(v)` counts the centers
  for v including itself. `height()` is the maximum such count.
  All vertex calls reject bad IDs before mutation.

## Construction and invariants

Build undirected neighbor lists from [validated parents](../tree-queries.md).
For every uncut piece, walk its edges iteratively from a seed.
Reverse that order to find sizes, using [D102](forest_centroids.md)
to choose the smallest valid centroid. Walk once more from that
center, recording the center and exact distance on each vertex's
chain. Cut the center. Every uncut neighbor now seeds a distinct
piece. Old scratch entries can be ignored because each walk sets
its own parent pointers and cannot enter a previously cut vertex.

Every new piece has size at most half the old one. A component
of size s has at most 1+floor(log₂ s) levels. Each vertex and
its original adjacency are scanned a constant number of times
per level, including edges to cut neighbors. Scratch arrays are
allocated once and each walk resets only touched entries. Total
O(1+n log(n+1)) build time and retained space with O(n+1) scratch.
No tree-depth recursion.

Each center owns an [ordered map](../ordered-map-multiset.md)
of (distance to center, vertex ID) for marks in that center's
piece. Toggle inserts or removes the exact key at each center
and refreshes its cached minimum. No stale records accumulate.
At most O(n log(n+1)) keys exist. A toggle takes O(log²(n+1))
worst time. Copies take O(1+n log(n+1)) time. Counters and
membership take O(1). A nearest query reads one cached minimum
per level, O(log(n+1)) time and O(1) scratch.

For any mark, a path via a common center cannot be shorter
than the true distance. Consider the first center to separate
the query and an optimal mark or equal either one. It lies on
their unique path. Its best marked distance thus yields an
optimal combined distance. A smaller ID at the same distance
would also have been a closer tie in the original problem.
Candidate sums are at most 2n−2, representable given the array
limits. Centers from different components never share records.

Tests rebuild a multi-source BFS after every toggle in a Gray
traversal of 1,024 mark sets and a seeded 2,048-toggle sequence.
Check level bounds, copies, long paths, star ties and removal of
all records. The pinned stdlib supplies List. See the [Boost
BFS comparison](horizon.md#d103).
