# B28 · rectangle union

IntRect(left,bottom,right,top) stores Int coordinates. rectangle_union_area borrows a List, rejects reversed bounds, coordinates outside ±10⁹ or unsafe workspace sizes, and returns exact Int area. Zero-width and zero-height rectangles contribute nothing. Empty input returns zero. No mutation.

Stable stdlib sorting orders x events and y endpoints. A node with a positive full cover count contributes its whole span. Otherwise its children partition covered length, with zero at uncovered leaves. Identical canonical updates undo insertions. Each slab contributes width times the previous root length, so tied events add zero intermediate area. Total ≤4·10¹⁸ fits Int. Each event descends at most two partial paths with constant work per level. O(1+n log(n+1)) time and O(n+1) storage. Scalar dependent updates. Tests compare a unit-cell Set and inclusion-exclusion.

[Boost replay and timings](references.md#b28)
