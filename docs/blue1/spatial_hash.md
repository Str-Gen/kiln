# D127 · Uniform spatial hash for moving points

[Example](../../examples/spatial_hash.mojo) · [Native contracts](../../tests/test_spatial_hash.mojo)

Build `SpatialHash(points, width)` from borrowed [IntPoint
values](convex_hull.md). Require positive Int width, checked
storage bounds and coordinates within ±10⁹. Accept duplicates
and empty input. Copy positions to a compact list. IDs are
fixed input positions. No mutable borrows escape. Copies of
the index have independent state.

* Length and cell_count return the fixed cardinality and
  number of occupied cells in O(1). The point accessor returns
  a detached value in O(1). Invalid IDs raise.
* move_point validates both ID and coordinates before mutation.
  Moving within a cell updates only the position. Moving across
  cells removes the old link and inserts at the new head.
* within(q,radius) returns owned IDs in unspecified order and
  the number tested. Use closed Euclidean distance. Reject
  invalid query coordinates or negative radii even on an empty
  index. Empty returns no hits. A zero radius includes every
  copy of q. Copies of RadiusMatches take O(1+hits).

The pinned Dict maps floor-divided coordinate pairs to the first
point ID in each nonempty bucket. Negative x uses
−1−floor((−1−x)/width), including exact negative multiples.
Two arrays of n links give each ID one predecessor and successor,
using −1 at chain ends. Relinking repairs both neighbors and
removes an empty bucket. No point can occur in two buckets.

All possible distances are below 3·10⁹. Clamp larger radii before
squaring. Even the clamped square fits Int on both hosts. Enumerate
all cells intersecting the enclosing square, including the cell
containing its upper corner, and filter by exact squared distance.
If this would visit more cells than points, scan the points once.
The division guard avoids area overflow on very large squares.

O(1+n) retained and peak index space including dictionary capacity
and links. The pinned Dict compacts deleted entries and rehashes
with geometric growth. Assuming well-distributed hashing, build
and copy are O(1+n) expected, moves O(1) expected amortized with
occasional linear rebuilds, queries O(1+min(cells,n)+tested)
expected and O(1+hits) output. At most n points are tested.
Adversarial collisions can make lookups linear and a rebuild or
the complete query quadratic.

Tests replay 2,048 moves per width across five widths, compare
against scans after each move and check exact cell boundaries,
large radii, copies, coincident chains and rejected updates.
[Comparison](horizon.md#d127).
