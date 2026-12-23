# D125 · Static planar kd-tree

[Example](../../examples/kd_tree.mojo) · [Native contracts](../../tests/test_kd_tree.mojo)

Create `KDTree(points)` from [IntPoint](convex_hull.md)
records. Validate coordinates within ±10⁹ and check node and
sorting capacity. Keep every input ID and its copied coordinates,
even for coincident entries. No input borrow survives construction.
Copies are independent and cost O(1+n). There are no updates.

Length counts points and height counts levels, both in O(1).
An empty tree has height zero. The query `range_query(box)`
validates a closed [IntRect](rectangle_union.md) even on an empty
tree. Require ordered corners in the same coordinate domain.
Point and line boxes are valid. Return a KDRange with original
IDs in preorder and visited equal to the number of tested node
boxes, both empty or zero for an empty tree. Copies take O(1+hits).

## Construction

Sort [D121 sites](closest_pair.md) by (x,y,ID) and separately
by (y,x,ID). Choose rank floor(n/2) in the current order. Split
the other order by the same total key, preserving relative order.
Each child thus inherits both sorted orders, with axes swapped.
The ID tie-breaker ensures distinct partitions even for identical
coordinates. Merge each child box with the median singleton to
get the exact subtree box by induction. Nodes are in postorder
and use integer child indices, so no reference spans a list move.

Each child has at most floor(n/2) points, giving height
1+floor(log₂ n) for nonempty input. Partitioning costs O(n)
per level. The pinned stable sorts and all partitions together
take O(1+n log(n+1)) worst time. The two child orders at each
live stack level hold at most twice that level's subproblem
size. Geometric shrinkage bounds peak temporary storage by O(n+1).
Keep one node per input.

A disjoint subtree box excludes every point inside. Otherwise
test the node itself and descend into both children. No candidate
can appear twice. Time O(1+visited), at most n node tests even
when every point is returned. Iterative scratch is O(1+height)
plus O(1+hits) output. Tests inspect each split, ID and bounding
box. They compare 42,699 closed queries against scans across
129 sizes and check 32,768 identical
positions, out-of-range data and detached copies.
[Comparison](horizon.md#d125).
