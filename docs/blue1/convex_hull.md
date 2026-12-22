# B25 · convex hull

IntPoint(x,y) stores two Int values without validation. Planar operations check both coordinates in [−10⁹,10⁹] or raise. convex_hull borrows a List and returns owned extreme vertices in counterclockwise order from lexicographic minimum, without repeated closure or intermediate collinear points. Empty and single distinct inputs return zero and one vertices. Collinear sets return their distinct endpoints.

On the pinned 64-bit targets each difference is bounded by 2·10⁹, each product by 4·10¹⁸ and the determinant by 8·10¹⁸. Exact scalar turns avoid tolerance and variable stack pops resist SIMD. Builtin stable merge sort costs O(n log(n+1)) and O(n+1) space. Scanning each direction removes nonleft turns because the middle point lies on or above the replacement lower edge in scan coordinates. Each point enters and leaves at most once per scan. Tests enumerate 3×3 subsets and directed supporting lines with maximal span.

[Boost replay and timings](references.md#b25)
