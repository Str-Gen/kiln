# B32 · packed r tree

`packed_r_tree[capacity](boxes, values)` borrows equal-length Lists and returns a fresh dynamic RTree with copies of all boxes and values. Original positions are IDs, duplicates included. Empty lists make an empty tree. Mismatched sizes or invalid boxes raise before copying payloads. Same positive dimension, capacity ≥4, representable allocation, ownership and subsequent update/query contracts as [RTree](../r-tree.md).

Stable builtin sorting on the first lower coordinate avoids centroid overflow and keeps input IDs independent of packing order. Divide each level into g=ceil(count/M) consecutive groups, with sizes differing by at most one. For g≥2, count≥(g−1)M+1, so even the smaller size reaches floor(M/2). Each parent recomputes exact child bounds and all leaves stay at level zero. Geometric shrinkage makes grouping linear. Time O(1+n log(n+1)+nD) plus payload copies, storage O(1+nD) plus payloads, O(n+1) temporary keys. Scalar comparisons and node construction handle generic dimensions and payloads. Clustering along other axes is unconstrained, and queries may still scan the whole tree. Tests compare incremental and packed trees to scans, audit levels, occupancy, covering and ID uniqueness, then insert and delete through empty.

[Boost replay and timings](references.md#b32)

For a bulk layout using both leading dimensions, see [two-axis packing](tiled_r_tree.md).
