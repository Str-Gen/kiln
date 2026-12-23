# D123 · Union perimeter by grouped events

[Example](../../examples/rectangle_perimeter.mojo) · [Native contracts](../../tests/test_rectangle_perimeter.mojo)

Borrow [IntRect](rectangle_union.md) values. Validate both
corners in ±10⁹ and reject reversed bounds and oversized
storage before sweeping. Ignore zero-area shapes. Empty or
fully degenerate input gives zero. Include boundaries of holes.
The UInt128 result is exact and independent. Each rectangle
adds at most 8·10⁹ boundary units before cancellation, so
the total fits even at the checked list limit.

Sweep once along x to count vertical boundary, then along y
to count horizontal boundary. Use [D76](interval_coverage.md)
for active projected intervals and multiplicities. At one event
coordinate let A be coverage immediately before and B immediately
after. Insert all arrivals before deleting departures, so the
intermediate coverage is exactly A ∪ B. Count the two length
differences from this union, giving |A △ B|. Shared edges cancel
and disjoint intervals changing places at equal total length
still contribute. Endpoints have length zero.

Each pass handles 2n events and at most 2n endpoint values, a
tree with at most 4(2n−1) nodes for n positive, and at most n
active intervals. Peak O(1+n) space. Sort with the pinned stable
merge sort and perform at most 4n logarithmic coverage updates
over both passes, O(1+n log(n+1)) total time.

Tests count exposed unit edges for 4,096 occupancy masks, shared
and nested rectangles, holes and 500 seeded batches in both
orders. [Boost.Polygon comparison](horizon.md#d123).
