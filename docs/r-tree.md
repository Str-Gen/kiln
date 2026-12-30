# Dynamic scalar R-tree

`RTree[T, D, capacity=16]` owns Cartesian Float64 boxes and generic payloads.
It complements the static point-based BallTree with dynamic insertion, removal,
box intersection and nearest queries. It uses scalar code with no foreign
runtime dependency. `Box` and `SpatialRecord` are exported from `datastructures`.
Run `pixi run example-r-tree` and `pixi run test-r-tree`.

CLRS, *Introduction to Algorithms*, **fourth edition**, Chapter 18 (B-trees),
is the starting foundation for bounded occupancy, equal leaf depth, and split
propagation. An R-tree does not inherit ordered B-tree search bounds: spatial
bounding boxes can overlap, so a query can visit every leaf. The R-tree-specific
design reference is pinned Boost.Geometry's quadratic R-tree; see
[reference inspection and comparison](references.md#dynamic-r-tree).

The inspected Mojo 1.3.0 collections export list has no R-tree. Its owning
`List`, `Array`, and `Optional` provide all storage; no manual pointer ownership
or Python runtime is used. This is an inventory observation, not proof of
absence throughout the entire stdlib. These queries use **1.3.0 (421b1046)**.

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
  previously removed IDs return False without mutation. A hash map from ID
  to leaf finds the record in expected constant time.
- `query(box) -> List[SpatialRecord[T,D]]` returns every closed intersection
  once. A shared face, edge, or point counts. Empty trees yield an empty list.
- `to_list()` copies all live records; `len(tree)` returns their count.
- `clear()` releases records and arena storage; it works on empty trees.
- `copy()` duplicates the complete arena and payloads; moving transfers storage.
  Both preserve IDs and next-ID state. Copy branches subsequently allocate IDs
  independently; IDs are tree-local, not global handles.

Intersection and enumeration return owned copies with `id`, `box` and `value` in unspecified
order. No borrowed references escape, so later mutation never invalidates a
snapshot. Changing a snapshot does not change the indexed geometry. IDs are
never reused, including after clear or removal of the final record. `Int.MAX`
is the exhaustion sentinel and is never issued. Removing and reinserting
creates a new ID. [Batch relocation](blue1/box_relocation.md) can change
geometry while retaining the ID and payload.

## Invariants and correctness

Each leaf holds records; each internal entry holds a child index and the exact
coordinate-wise union of that child's entries. Child levels decrease by one,
so all leaves have equal depth. Every reachable node has at most M entries;
nonroot nodes have at least m=floor(M/2). An internal root has at least two
children, and an empty tree has no root. Every record appears in exactly one
leaf. Unreachable arena slots are empty and occur exactly once on the free list.
The ID map holds exactly the live IDs with their leaves, and every nonroot node
stores its parent. Both are updated whenever an entry enters a node.

Insertion descends through the child with least volume enlargement, breaking
ties by volume and then entry order. On M+1 entries, quadratic splitting picks
seeds by wasted enclosing volume, then the entry with greatest difference in
enlargement. Assignment uses enlargement, volume, and occupancy ties. Forced
assignments guarantee minimum occupancy. A split only partitions existing
entries and adds one sibling; propagation preserves equal leaf depth, and a
new root increases all leaf depths together.

Deletion looks up the leaf by ID, removes one entry, and condenses the ancestor
path through the parent links, stopping early once a cover does not change. Underfull nodes are detached; their remaining entries are reinserted at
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
| Insert | O(D M² h) worst-case tree work plus expected amortized O(M h) for the ID map; fixed D/M gives O(log(n+1)) |
| Query | O((n+1)D + k) worst-case; O(Mh) traversal scratch plus O(kD) output |
| Remove by ID | O(D M h) without underflow, O(D M³ h²) worst-case tree work, plus allocation; expected O(1) ID lookup, also for False |
| to_list, copy, clear, destruction | O(A + nD), plus payload costs |
| Arena allocation | Amortized O(1) per allocated node; individual List growth O(A) |

Each insertion scans up to M children per level; each split performs O(M²)
box operations, including shifting pending entries. Deletion finds its leaf
in the ID map, then detaches at most h underfull nodes with fewer than
m entries each. Thus at most O(Mh) entries are reinserted, each costing at most
O(D M² h). This conservative bound accounts for cascaded splits during
reinsertion; for fixed D/M it is O(log²(n+1)). The ID map
adds expected amortized O(1) per entry moved between leaves, worst O(n) on an
adversarial hash or a rebuild. Orphan storage is O(MhD) and
recursion depth is O(h). Surviving orphan records may be copied on reinsertion.
Split temporaries occupy O(MD); only one split executes at a time.

Node entries use geometric Lists; bounded occupancy makes live entry storage
O(nD), plus payload storage. The ID map takes O(n+1). Free slots release their entry buffers immediately,
but the node arena and free list retain O(A) storage, bounded by peak allocated
node count since clear. Total retained space is O(A+nD), not necessarily O(n)
after extensive deletion. Growth of the arena/free list can add O(A) to an
individual operation; amortized allocation charges apply per node, not per
public removal. `copy` also copies free slots. Explicit `clear` and deletion of
the last record release all retained buffers.

## Validation and scope

Native tests compare deterministic operations against independent linear
models and audit reachability/free-list partition, unique IDs, exact descendant
bounds, occupancy, and equal leaf depth after mutations. The audit also checks the ID map and all parent links. They compile capacities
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

See [axis packing](blue1/packed_r_tree.md) for bulk construction
and [streaming joins](blue1/spatial_join.md) for pair traversal.
Remaining Boost features include
linear/R*-tree policies, arbitrary indexable translators, predicate composition,
and query iterators.

## Nearest closed boxes

[Window-filtered nearest search](blue1/filtered_nearest.md) adds a closed
intersection predicate and reports traversal counts.

Run `pixi run example-rtree-nearest` and `pixi run test-rtree-nearest`.
Use the same `Point[D]` from `datastructures.ball_tree` as BallTree.
`tree.knn(point, k)` returns a List of min(k,n) owned SpatialRecord
copies ordered by minimum Euclidean distance then ascending stable ID.
The empty tree and k = 0 give an empty list. Negative k and nonfinite
coordinates raise Error, including on an empty tree. `tree.nearest(point)`
returns the first record and raises on empty or invalid input.
Both leave the tree untouched. Later removal or clear cannot invalidate
returned copies. Payload independence follows the payload's copy semantics.

Rank exact real distances between represented finite binary64 inputs.
Clamp each point coordinate to the corresponding closed interval.
This independently minimizes each squared gap, so summing the squares
gives the squared minimum distance. Boundary contact and containment
give zero. Compare squared sums without taking a square root or rounding
the final distance to Float64. Every branch box contains its descendants,
so each clamped gap is no larger than the corresponding descendant gap.
Only strictly greater bounds permit exclusion, since equal distances
may still improve the ID. This gives O(D + E(D + log(E+1))) worst-case
time for E examined entries plus output copying, and linear worst-case
frontier storage.

### Exact keys and pruning

For finite binary64 x, |x| × 2¹⁰⁷⁴ is an integer a shifted left by i.
For normal values a includes the hidden bit and i is the biased exponent
minus one. Subnormals and zeros use the fraction directly with i = 0.
For each nonzero gap add the two scaled squares and add or subtract the
doubled cross product according to the signs. The two positive terms
cover any subsequent subtraction. Each 53 × 53 bit product fits in
unsigned 128 bits before shifting into at most three consecutive words.
Propagate carry or borrow through later words. A gap is below 2²⁰⁹⁹
in these units, hence D squared gaps total less than 2⁴²⁶¹ for D < 2⁶³.
The 67 little-endian 64-bit words therefore suffice for all intermediates.
Compare most significant words first. Tracking the range of written
words skips only known zeros. Cancellation can leave extra zeros inside
that range. No floating-point subtraction, squared products or rounded
bounds enter this order. Use finite IEEE comparisons with subnormals
preserved, as for validation. Saturated placement volumes cannot change
query ranking. The carry chains and variable word offsets make SIMD
across dimensions unattractive. Both search and arithmetic stay serial.

A min-heap holds pending nodes by lower bound, starting with zero at
the root. A max-heap holds the best L = min(k,n) records seen so far
(or all if fewer), storing node and slot until final copying. Inserting
each improvement and evicting the worst preserves this invariant.
The cutoff can only decrease once full. Branch ID −1 precedes every
live ID, keeping equal bounds eligible. When the smallest pending bound
exceeds the cutoff, no unseen descendant can improve the answer.
Reverse the max-heap drain to obtain ascending order.

Let F be peak pending nodes and E all examined branch and leaf entries.
Each branch contributes at most one push and pop. Each leaf entry causes
at most one replacement. Including the drain, heap work is
O((E+1) log(F+2) + E log(L+1)), with amortized geometric resizing
and constant-size keys. Validation and distance work cost O((E+1)D).
Heap scratch is O(F+L+1), with 536 bytes of words per key before
metadata. Output adds O(LD) and L payload copies. Empty or zero-limit
queries need only O(D) validation and constant scratch. Occupancy gives
O(n+1) total live entries including branches. Full overlap can examine
them all with a linear frontier, so the worst case is
O((n+1)D + n log(n+1)) plus payload costs. Results never scan free slots.

### Verification and costs

Native tests use stdlib sort on live records after 1,500 updates, plus
exact integer offsets at every normal exponent, subnormals, maximum
finite coordinates, deletion, identical geometry and owned snapshots.
See the [Boost comparison](references.md#boostgeometry-nearest-boxes)
and [single-thread protocol](references.md#single-thread-measurements).

Build 2D trees outside timing with integer payloads, capacity 8,
minimum 4. Reset the common generator to 20261221 for each row.
For each zero-based insertion i advance once, take x = (s>>16)%1024
and y = (s>>32)%1024. Case 0 inserts side-three squares at (x,y).
Case 1 replaces those origins by (x%64 + 900(i%2), y%64 +
900(floor(i/2)%2)). Case 2 inserts [0,1024]² every time.
Each batch issues 64 queries for eight records at (73j%1024,137j%1024),
j = 0 through 63. Include allocation, result destruction and a consumed
sum of squared gaps. The two native builds use identical heaps. Full
scans all 67 words from the top until unequal, bounded skips untouched
words. Boost uses its own tie policy and returns unordered hits.
Times are µs/query, median (minimum–maximum). Entries count both
branch and leaf examinations across the 64 native queries.

| CPU n case | Boost | Full | Bounded | Entries |
|---|---|---|---|---|
| intel 16 0 | 0.30 (0.30–0.36) | 11.33 (11.23–14.87) | 6.42 (6.37–6.48) | 1148 |
| intel 16 1 | 0.27 (0.26–0.27) | 8.88 (7.04–9.80) | 3.05 (3.02–3.84) | 968 |
| intel 16 2 | 0.21 (0.21–0.21) | 8.67 (8.45–10.79) | 2.51 (2.50–2.54) | 1216 |
| intel 4096 0 | 3.69 (3.45–4.35) | 19.94 (19.92–20.60) | 9.24 (9.20–9.30) | 5852 |
| intel 4096 1 | 0.75 (0.67–1.34) | 11.71 (11.66–11.77) | 5.46 (5.38–5.53) | 3263 |
| intel 4096 2 | 0.47 (0.46–0.54) | 3054.46 (3046.61–3058.43) | 578.51 (578.33–578.96) | 343104 |
| amd 16 0 | 0.18 (0.18–0.19) | 3.63 (3.61–7.15) | 2.37 (2.36–2.59) | 1148 |
| amd 16 1 | 0.16 (0.16–0.16) | 3.13 (3.12–3.21) | 2.03 (2.02–2.13) | 968 |
| amd 16 2 | 0.12 (0.11–0.12) | 6.73 (6.70–6.78) | 2.61 (2.60–2.62) | 1216 |
| amd 4096 0 | 1.31 (0.92–1.80) | 18.07 (18.03–18.11) | 9.13 (8.95–9.49) | 5852 |
| amd 4096 1 | 0.43 (0.42–0.48) | 10.59 (10.57–10.64) | 5.67 (5.64–5.69) | 3263 |
| amd 4096 2 | 0.30 (0.30–0.30) | 1056.86 (1056.82–1057.55) | 302.58 (302.34–302.73) | 343104 |

Bounded comparison lowered median time in all measured cases, so it
is the default. At n = 4096 the average examined entries per query
were 91.44 uniform, 50.98 clustered and 5,361 fully overlapping.
The exact keys and deterministic cutoff ties are expensive. Boost
was faster on these fixtures, especially when it could accept any
eight containing boxes. The two contracts differ on such ties.
