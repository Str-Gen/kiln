# D56 · Exact convex polygon intersection

[Example](../../examples/convex_intersection.mojo) · [Native contracts](../../tests/test_convex_intersection.mojo)

`ConvexPolygon(ring)` prepares one simple convex integer polygon.
Borrow the ring, reject coordinates outside ±10⁹, short or empty
inputs, concavity and simplicity failures. Accept either winding,
an optional final copy of the first vertex and collinear boundary
vertices. Own a counterclockwise copy of just the extreme corners.
Input edits have no effect. `len(polygon)` counts corners in O(1).

`a.intersection(b)` borrows both prepared polygons and returns a
new List of reduced [RationalPoint](polygon_centroid.md) values.
Allow self-intersection queries with the same object. Treat the
sets as closed. A disjoint pair gives an empty List. A touch
gives one point or the two distinct endpoints of a segment in
lexicographic order. A positive-area result lists its extreme
vertices counterclockwise from the lexicographic minimum with
no repeated closure. Returned Lists and polygon copies are
independent. No float, tolerance or rescaling enters the API.

## Argument and bounds

Read the turn at each vertex during construction. The ring is convex
exactly when no edge is zero, none reverses, all nonzero turns have
one sign and the edge directions go round once. Since each turn is
below a half circle, count rounds by entries into the upper half
plane. Flat vertices form straight continuations. Retain corners with
nonzero turn, starting from the least (x,y), in two passes so the
allocation matches the exact number n of corners. Preparation takes
O(1+r) time for r accepted entries, O(1) scratch and O(n) owned
space. A rejected ring runs the [D53](ring_simplicity.md) sweep to
tell the two errors apart, in O(r log r) time and O(r) scratch. A
copy takes O(n) time and space. The pinned stdlib supplies List but
no convex polygon overlay.

A counterclockwise convex polygon is the intersection of the
closed left half-planes of its directed edges. Clip each edge
of each polygon against all half-planes of the other using
[D55](clip_segment.md) with the signed turn as the affine
quantity. A nonempty edge interval contributes its two ends.
Every such point belongs to both sets. Conversely an extreme
point of the intersection must lie on at least one original
edge. It must be an endpoint of that edge's clipped interval,
since any interior point of a positive-length interval is a
proper convex combination. This covers containment, common
edges and isolated contacts.

Most half-planes cannot matter. Split each polygon into a lower and an
upper chain by x, without vertical edges. Above any x the window lies
between one edge of each chain. So a nonvertical edge needs only the
window's x range and the window edges whose closed x ranges touch its
own. A merge along each pair of chains finds those. It visits O(n+m)
pairs because edges of one chain meet only at their ends. A polygon
has at most two vertical edges, clipped against the whole window.

Each chain yields its endpoints in (x,y) order. Merge these runs and
perform both [B25](convex_hull.md) chain scans skipping duplicates. Remove
non-left turns, drop the last point of each chain and concatenate.
Handle zero or one distinct point separately. Thus collinear hits
collapse to the minimum and maximum. Compact the output so a
small contact does not keep a large sorting buffer alive.

For n and m prepared corners at most k = 2(n+m) candidates enter
the constant number of merges. Time is O(n+m) in the worst case,
with O(k) scratch and O(h) retained space for h output points. Each chain appends at
most k points. Reject 2k beyond the signed byte limit divided by
the size of RationalPoint before allocating. The sum n+m itself
fits since each input List stores two machine words per point.
Sufficient memory is still required.

## Arithmetic and review

The B27 turn bounds apply also to differences of the two turns
against a given supporting line. Their difference is the cross
product of the two direction vectors. D55 compares interpolation
parameters with 128-bit products. It evaluates each candidate
directly on an original segment. Consequently the reduced
denominator d is at most 8·10¹⁸ and each numerator is bounded
by 10⁹d. Compare fractions with signed 256-bit products. The
orientation test expands the 3×3 determinant with rows (x,y,d).
Positive d preserves orientation. All partial sums are bounded by
6(8·10²⁷)²(8·10¹⁸) = 3.072·10⁷⁵, below 2²⁵⁵. This private
predicate requires these bounds, which arbitrary caller-created
RationalPoint values need not satisfy.

Native tests enumerate the 168 distinct positive-area hulls of
subsets of the 3×3 grid. For the 14,196 unordered pairs including
self pairs, collect contained vertices by winding and all pairwise
B27 hits. Scale to a common denominator of 840, divisible by
each possible nonzero determinant magnitude from one to eight.
Compare the normalized B25 hull with both operand orders and check
exact doubled areas on the scaled grid. Further probes exercise
large coprime fractions, nearly indistinguishable points at the
coordinate limit, reversed orientation, edge and point contacts,
repeated queries after caller edits and malformed input. All grid walks
of three to five points check acceptance and both errors against D53
and D54. Seeded polygons of up to 60 corners compare with every
contained vertex and pairwise contact.

See [comparison](horizon.md#d56).
