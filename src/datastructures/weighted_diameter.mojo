"""Maximum signed path in a forest. See docs/blue1/weighted_diameter.md."""

from std.sys import size_of
from .tree_queries import RootedForest

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct TreeDiameter(Copyable, Movable):
    """Ordered endpoint IDs and exact total edge weight."""

    var first: Int
    var second: Int
    var weight: _W


def weighted_diameter(
    parents: List[Int], weights: List[Int]
) raises -> Optional[TreeDiameter]:
    """Greatest simple-path weight over all components. None for empty.

    Permit singletons of weight zero. Choose the lexicographically least
    sorted endpoint pair on ties. Require a valid forest, one Int per
    parent edge and zero at -1 roots. Reject oversized buffers.
    Borrow inputs and return an owned witness. O(1+n) time and space.
    """
    var n = len(parents)
    if (
        n != len(weights)
        or n > Int.max // size_of[List[Int]]()
        or n > Int.max // size_of[_W]()
    ):
        raise Error("invalid diameter dimensions")
    if n == 0:
        return None
    var f = RootedForest(parents)
    var down = List[_W](length=n, fill=0)
    var tip = List[Int](length=n, fill_with=lambda i: i)
    var best = TreeDiameter(0, 0, 0)
    for i in range(n - 1, -1, -1):
        var v = f._vertices[i]
        var p = parents[v]
        if p < 0:
            if weights[v] != 0:
                raise Error("root has no incoming edge")
            continue
        var gain = down[v] + _W(weights[v])
        # Combine with the best arm from previously finished siblings
        # before admitting this arm. The two paths meet only at p.
        var score = down[p] + gain
        var a = min(tip[p], tip[v])
        var b = max(tip[p], tip[v])
        if score > best.weight or (
            score == best.weight
            and (a < best.first or (a == best.first and b < best.second))
        ):
            best = TreeDiameter(a, b, score)
        if gain > down[p] or (gain == down[p] and tip[v] < tip[p]):
            down[p] = gain
            tip[p] = tip[v]
    return best^
