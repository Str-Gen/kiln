# Dynamic scalar R-tree

`RTree[T, D, capacity=16]` owns Cartesian Float64 boxes and generic payloads.
It complements the static point-based BallTree with dynamic insertion/removal
and box intersection. It is a scalar baseline, with no speed claim or foreign
runtime dependency. `Box` and `SpatialRecord` are exported from `datastructures`.
Run `pixi run example-r-tree` and `pixi run test-r-tree`.

CLRS, *Introduction to Algorithms*, **fourth edition**, Chapter 18 (B-trees),
is the starting foundation for bounded occupancy, equal leaf depth, and split
propagation. An R-tree does not inherit ordered B-tree search bounds: spatial
bounding boxes can overlap, so a query can visit every leaf. The R-tree-specific
design reference is pinned Boost.Geometry's quadratic R-tree; see
[reference inspection and comparison](references.md#dynamic-r-tree).

The inspected Mojo 1.1.0 collections export list has no R-tree. Its owning
`List`, `Array`, and `Optional` provide all storage; no manual pointer ownership
or Python runtime is used. This is an inventory observation, not proof of
absence throughout the entire stdlib. The compiler remains **1.1.0 (8189361e)**.

## API and ownership

`T` must be `Copyable & Deinitable`; dimension D is positive and node capacity
M is at least four. The minimum nonroot occupancy is `floor(M/2)`. Payload
comparison/hash traits are unnecessary. Copies follow T's copy semantics;
independent payload contents require T itself to copy independently.

`Box[D](low, high)` owns two `Array[Float64,D]` bounds. Construction is O(D)
and stores inputs without validation. `validate()` rejects NaN, infinity,
and reversed axes in O(D). Zero-width axes, points, signed zero, and touching
boundaries are allowed. `intersects`, `contains`, and `union` require valid
boxes, borrow their arguments and take O(D); the first two use O(1) scratch,
while union returns an owned O(D) minimal enclosing box. Contains is inclusive.
Tree insertion and query validate their box inputs, even on an empty tree.

- `insert(box, value) -> Int` copies the box, takes ownership of the payload,
  and returns a new nonnegative ID. Identical geometries/payloads remain
  distinct records. Validation or ID exhaustion raises before changing the
  tree; a by-value payload has still been consumed by the call.
- `remove(id) -> Bool` removes exactly that record. Negative, unknown, or
  previously removed IDs return False without mutation. ID-only lookup is a
  scan; there is no hidden hash/ordered ID index.
- `query(box) -> List[SpatialRecord[T,D]]` returns every closed intersection
  once. A shared face, edge, or point counts. Empty trees yield an empty list.
- `to_list()` copies all live records; `len(tree)` returns their count.
- `clear()` releases records and arena storage; it works on empty trees.
- `copy()` duplicates the complete arena and payloads; moving transfers storage.
  Both preserve IDs and next-ID state. Copy branches subsequently allocate IDs
  independently; IDs are tree-local, not global handles.

Results contain `id`, `box`, and `value` and are owned copies in unspecified
order. No borrowed references escape, so later mutation never invalidates a
snapshot. Changing a snapshot does not change the indexed geometry. IDs are
never reused, including after clear or removal of the final record. `Int.MAX`
is the exhaustion sentinel and is not issued. Update is explicitly remove plus
insert, which creates a new ID.

## Invariants and correctness

Each leaf holds records; each internal entry holds a child index and the exact
coordinate-wise union of that child's entries. Child levels decrease by one,
so all leaves have equal depth. Every reachable node has at most M entries;
nonroot nodes have at least m=floor(M/2). An internal root has at least two
children, and an empty tree has no root. Every record appears in exactly one
leaf. Unreachable arena slots are empty and occur exactly once on the free list.

Insertion descends through the child with least volume enlargement, breaking
ties by volume and then entry order. On M+1 entries, quadratic splitting picks
seeds by wasted enclosing volume, then the entry with greatest difference in
enlargement. Assignment uses enlargement, volume, and occupancy ties. Forced
assignments guarantee minimum occupancy. A split only partitions existing
entries and adds one sibling; propagation preserves equal leaf depth, and a
new root increases all leaf depths together.

Deletion searches by ID, removes a single leaf entry, and condenses its ancestor
path. Underfull nodes are detached; their remaining entries are reinserted at
**their original levels**, highest first. Internal subtrees remain intact.
Bounding boxes are recomputed, and a single-child root is collapsed after
reinsertion. This preserves records, occupancy, and equal depths. Removing the
final record releases the arena. Node indices, rather than references into a
List, remain valid across arena growth.

Query pruning uses only endpoint comparisons. If an entry's enclosing box is
disjoint from the query, all its descendants are disjoint. Every unpruned leaf
entry is tested with the same closed predicate, establishing completeness and
soundness without distance arithmetic or floating-point epsilon decisions.

Float64 volume is **only a placement heuristic**. Widths and products saturate
at the largest finite value; any zero-width axis yields zero content.
Underflow and intermediate saturation can distort volume ordering, especially
for extreme scales or many dimensions. They may worsen spatial partitioning,
but cannot affect bounds, occupancy, or query results. This heuristic and tie
order need not reproduce Boost's topology. Do not enable fast-math assumptions
that discard NaNs/infinities when relying on input validation.

## Complexity and allocation

Let n be live record count, h tree height in nodes (O(1+log_m(n+1))), M capacity,
D dimension, k query output count, and A allocated arena slots including free
slots. Bounds assume constant-time scalar operations and constant-cost payload
moves/copies/destruction; add actual payload costs separately.

| Operation | Bound |
|---|---|
| Construct, len, move | O(1) |
| Insert | O(D M² h) worst-case tree work; fixed D/M gives O(log(n+1)) |
| Query | O((n+1)D + k) worst-case; O(Mh) traversal scratch plus O(kD) output |
| Remove by ID | O(n + D M³ h²) worst-case tree work, plus allocation; False search O(n) |
| to_list, copy, clear, destruction | O(A + nD), plus payload costs |
| Arena allocation | Amortized O(1) per allocated node; individual List growth O(A) |

Each insertion scans up to M children per level; each split performs O(M²)
box operations, including shifting pending entries. Deletion searches at most
all records and nodes, then detaches at most h underfull nodes with fewer than
m entries each. Thus at most O(Mh) entries are reinserted, each costing at most
O(D M² h). This conservative bound accounts for cascaded splits during
reinsertion; for fixed D/M it is O(n+log²(n+1)). Orphan storage is O(MhD) and
recursion depth is O(h). Surviving orphan records may be copied on reinsertion.
Split temporaries occupy O(MD); only one split executes at a time.

Node entries use geometric Lists; bounded occupancy makes live entry storage
O(nD), plus payload storage. Free slots release their entry buffers immediately,
but the node arena and free list retain O(A) storage, bounded by peak allocated
node count since clear. Total retained space is O(A+nD), not necessarily O(n)
after extensive deletion. Growth of the arena/free list can add O(A) to an
individual operation; amortized allocation charges apply per node, not per
public removal. `copy` also copies free slots. Explicit `clear` and deletion of
the last record release all retained buffers.

## Validation and scope

Native tests compare deterministic operations against independent linear
models and audit reachability/free-list partition, unique IDs, exact descendant
bounds, occupancy, and equal leaf depth after mutations. They compile capacities
4, 5, and 16, dimensions 1–4, and Int and owned `List[String]` payloads. Cases
include identical boxes, sorted and degenerate geometry, boundary contact,
root growth/contraction, complete drains, slot reuse, fragmented arena copies,
copy/move isolation, invalid bounds, ID exhaustion, and finite extreme coordinates with overflowing volume.

The pinned Boost comparison passes **8,000 updates / 24,000 intersection
queries**, producing 648,042 identical output lines. It checks full IDs,
payloads, and geometry after sorting results, with matching capacity/minimum
occupancy and closed Cartesian semantics. It is correctness evidence, not a
performance measurement. Native tests/builds/examples need none of the ignored
reference sources or trace runners.

Boost surface still to add: nearest-neighbor queries, bulk packing,
linear/R*-tree policies, arbitrary indexable translators, predicate composition,
and query iterators. These are explicit follow-ups; this API establishes dynamic
box insertion, deletion, and intersection first. AVL, splay, scapegoat, and
treap are the next data-structure targets in the roadmap.
