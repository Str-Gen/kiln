# B27 · segment intersection

segment_intersection(a,b,c,d) borrows four IntPoints and checks B25 bounds. Closed segments include zero length. SegmentHit.count is 0 for disjoint (ignore coordinates), 1 for a point with signed 128-bit numerators x,y and positive Int denominator (possibly unreduced), 2 for overlap from (x,y) with denominator one through integral end in lexicographic order. Ignore end unless count is two. Returned values are owned.

Both lines must straddle the other segment. If signed turns s,t at the first endpoints differ, linear interpolation gives parameter |s|/|s−t|. Their difference is the cross product of two direction vectors, bounded by 8·10¹⁸ as in B25. Numerators are below 3·10²⁸ in magnitude. Otherwise straddling leaves collinear segments or two points, handled by lexicographic interval intersection. Constant scalar work and storage, no batch loop. Tests exhaust 9⁴ ordered tuples using line equations and grid membership.

[Boost replay and timings](references.md#b27)
