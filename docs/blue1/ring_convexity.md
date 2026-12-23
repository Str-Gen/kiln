# D54 · Convexity and winding

[Example](../../examples/ring_convexity.mojo) · [Native contracts](../../tests/test_ring_convexity.mojo)

`ring_convexity(ring)` requires a simple integer ring. Check
[ring_simplicity](ring_simplicity.md) first for untrusted input.
Either winding works, with an optional single closing copy of
the first vertex. The call borrows the List and returns three
owned Boolean fields in RingConvexity.

* `counterclockwise` gives the winding even for a concave ring.
* `convex` permits consecutive collinear edges.
* `strict` requires convexity and a nonzero turn at every vertex.

Reject fewer than three vertices after removing the closure,
coordinates beyond ±10⁹, zero area, repeated neighbors and
immediate reversals. These local checks cannot exclude general
self-intersection. No classification guarantee applies outside
the simple domain. The separate quadratic check can be paid once.
The scalar classifier takes O(n+1) time and O(1) space.

## Argument and review

Use [D49](signed_area.md) for winding and B25's oriented area
for each consecutive triple, including at the closure. A zero
turn means parallel or zero directions. A positive dot product
then characterizes continuing straight. The dot and turn
magnitudes are at most 8·10¹⁸. D49 checks the 128-bit sum.

For a simple polygon the signed exterior turns sum to one full
turn in the winding direction. Convexity requires no reflex
angle. Conversely, after merging flat runs, turns all of one
sign advance the edge direction monotonically through one full
turn. For any fixed edge the signed distance from its line first
increases and then decreases to zero as the boundary goes around
in the interior sense. Every edge therefore supports the entire
polygon. A mix of turn signs supplies a reflex angle. Reversing
the List reverses the winding and preserves both classifications.

The pinned stdlib supplies List but no ring classifier. Native
tests filter every 3×3 grid walk with three to six entries for
simple, implicitly closed rings. For each, compare edge support
using dot products and compare the normalized corner sequence
with the B25 hull on convex input. Check winding at the least
extreme point and repeat the classification with explicit closure.
Further tests include absolute determinant one at large scale,
the full coordinate box, a 65,538-vertex triangle with redundant
points and nine local errors. Review included the last-to-first
turn and both directions of a fold at a flat vertex.

See [comparison](horizon.md#d54).
