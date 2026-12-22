# D76 · Dynamic interval union length

[Example](../../examples/interval_coverage.mojo) · [Native contracts](../../tests/test_interval_coverage.mojo)

`IntervalCoverage(endpoints)` borrows a List of signed Int
coordinates and fixes its sorted unique endpoint universe.
The initial union is empty. Duplicate, unsorted, singleton
and empty inputs are valid. Copies are independent. No view
into the tree or history escapes.

* `add(low,high,copies=1)` inserts that many copies of [low,high).
* `remove(low,high,copies=1)` removes that many copies of the
  **exact** interval. Coverage by overlapping intervals cannot
  satisfy a removal. Insufficient multiplicity raises.
* `multiplicity(low,high)` returns the number of copies of that
  exact interval. `len(t)` counts distinct active intervals.
  `total_copies()` sums their multiplicities.
* `covered_length()` returns the length of the union. Empty
  unions give zero. Touching and overlapping portions count
  once. Length and multiplicities are UInt64.

Require both endpoints declared and low ≤ high, including
for zero copies and empty ranges. After validation these edits
do nothing and empty ranges have multiplicity zero. Reject a
total number of copies above UInt64.max, unrepresentable
storage sizes and invalid operations before changing state.
Allocation requires available memory.

## Why removal is exact

Sort and deduplicate coordinates with the [compressed coordinate
helper](rectangle_weights.md). Each leaf of a balanced segment
tree covers one gap between consecutive endpoints. Each node
stores the number of copies whose canonical decomposition stops
at that node, and the length covered within its subtree, ignoring
ancestors. Stop on full containment and otherwise descend into
each intersected child, as in the [rectangle union](rectangle_union.md)
sweep. When the local count is positive the whole node span is
covered. At zero take the sum of child lengths, or zero at a
leaf. Never discard children while a larger interval covers them.

An [ordered map](../ordered-map-multiset.md) keyed by both endpoint
ranks records positive exact multiplicities. A failed removal
leaves every count intact. On success the same endpoints visit
the same disjoint canonical nodes in both directions. Each
affected count therefore has at least the requested multiplicity.
On insertion the checked total bounds all map and node counts.
Use signed 128-bit subtraction for coordinate differences before
converting to UInt64. Even the full span from Int.min to Int.max
fits exactly. Disjoint child lengths cannot sum to more than
their parent span.

## Bounds and review

Given k inputs, m unique endpoints and a distinct active ranges,
build in O(1+k log(k+1)) worst-case time with O(k+1) scratch,
including the pinned stable sort. Check the bytes for four nodes
per elementary gap before allocating. A midpoint split has height
at most ⌈log₂(m−1)⌉ for m ≥ 2. Thus one-based heap indices fit
the reserved slots. No tree access for fewer than two endpoints.
Retain O(1+m+a) space. Independent copy takes O(1+m+a) work.
Read length, total copies and distinct interval count in O(1).
Lookup and edits take O(1+log(m+1)+log(a+1)) worst-case time
for two binary searches, red-black map operations and at most
two partially covered boundary nodes per level. Stack use for
updates is O(1+log(m+1)).

Enumerate every combination of multiplicities 0 through 2
on six intervals (729 configurations). Try every single-copy
removal on a separate snapshot. Replay 4,096 additions and
removals with seed 7601 and drain the remainder. Check both unit
cells and rebuilt [IntervalSet](../interval-algebra.md) after
each edit. Include full-domain length, total overflow, unknown
endpoints, equality, invalid removals, signed nonuniform
coordinates and 8,193 elementary gaps with a covering parent
removed above alternating leaves. No pinned stdlib interval
multiset was identified. See [measurements](horizon.md#d76).
