# B27 · segment intersection

segment_intersection(a,b,c,d) borrows four IntPoints and checks B25 bounds. Closed segments include zero length. SegmentHit.count is 0 for disjoint (ignore coordinates), 1 for a point with signed 128-bit numerators x,y and positive Int denominator (possibly unreduced), 2 for overlap from (x,y) with denominator one through integral end in lexicographic order. Ignore end unless count is two. Returned values are owned.

Both lines must straddle the other segment. If signed turns s,t at the first endpoints differ, linear interpolation gives parameter |s|/|s−t|. Their difference is the cross product of two direction vectors, bounded by 8·10¹⁸ as in B25. Numerators are below 3·10²⁸ in magnitude. Otherwise straddling leaves collinear segments or two points, handled by lexicographic interval intersection. Constant scalar work and storage, no batch loop. Tests exhaust 9⁴ ordered tuples using line equations and grid membership.

## Any intersection in a set

`any_segments_intersect(segments)` borrows `LineSegment` values and tells whether any two closed segments share a point, including touching ends, overlaps and equal points ([example](../../examples/any_segments_intersect.mojo), [tests](../../tests/test_any_segments_intersect.mojo)). Empty input gives False. Coordinates outside ±10⁹ raise. This is ANY-SEGMENTS-INTERSECT of CLRS 33.2 with O(1+n log(n+1)) worst-case time and O(1+n) space.

Visit all ends in lexicographic order, opening before closing at a shared point. That orders a vertical segment from the bottom up. An AVL tree keeps the open segments in vertical order. Until the first point shared by two segments this order is exact. The open segments through that point are consecutive in it, so two neighbors share the point. Each pair is tested with segment_intersection when it becomes adjacent, on an insertion or a removal. A segment that starts on another one ties in the order and becomes its neighbor. The turn products stay within the B25 bounds.

[Boost replay and timings](references.md#b27)
