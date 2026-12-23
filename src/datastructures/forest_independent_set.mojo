"""Maximum-weight independent vertices. See docs/blue1/forest_independent_set.md."""

from std.sys import size_of
from .tree_queries import RootedForest

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct ForestIndependentSet(Copyable, Movable):
    """Owned sorted vertex IDs and exact total selected weight."""

    var vertices: List[Int]
    var weight: _W


def forest_independent_set(
    parents: List[Int], weights: List[Int]
) raises -> ForestIndependentSet:
    """Choose nonadjacent vertices maximizing the sum of signed Int weights.

    Permit the empty set and prefer exclusion on a local tie. Empty input
    yields zero and an empty List. Reject cycles, invalid parents (-1
    roots), mismatched lengths and oversized storage. Borrow both inputs.
    O(n+1) worst time and storage, without recursion.
    """
    var n = len(parents)
    if (
        n != len(weights)
        or n > Int.max // size_of[List[Int]]()
        or n > Int.max // size_of[_W]()
    ):
        raise Error("invalid independent set dimensions")
    var f = RootedForest(parents)
    var take = List[_W](capacity=n)
    for w in weights:
        take.append(_W(w))
    var skip = List[_W](length=n, fill=0)
    var total = _W(0)
    for i in range(n - 1, -1, -1):
        var v = f._vertices[i]
        var p = parents[v]
        var best = max(take[v], skip[v])
        if p < 0:
            total += best
        else:
            take[p] += skip[v]
            skip[p] += best
    var chosen = List[Bool](length=n, fill=False)
    for v in f._vertices:
        var p = parents[v]
        chosen[v] = (p < 0 or not chosen[p]) and take[v] > skip[v]
    var result = List[Int]()
    for v in range(n):
        if chosen[v]:
            result.append(v)
    return ForestIndependentSet(result^, total)
