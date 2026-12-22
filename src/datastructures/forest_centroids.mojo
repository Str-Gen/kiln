"""Centroids by subtree sizes. See docs/blue1/forest_centroids.md."""

from std.sys import size_of
from .tree_queries import RootedForest


def _balanced(size: Int, subtree: Int, largest_child: Int) -> Bool:
    return max(size - subtree, largest_child) <= size // 2


def forest_centroids(parents: List[Int]) raises -> List[Int]:
    """Return all centroid IDs in ascending order across all components.

    After removing a centroid no piece exceeds half its component size.
    Borrow the parent list and return independent storage. Empty gives
    empty. Reject oversized storage, cycles and invalid parents (-1 roots).
    O(n+1) worst time and space.
    """
    var n = len(parents)
    if n > Int.max // size_of[List[Int]]():
        raise Error("forest exceeds storage")
    var f = RootedForest(parents)
    var largest = List[Int](length=n, fill=0)
    for v in range(n):
        var p = parents[v]
        if p >= 0:
            largest[p] = max(largest[p], f._size[v])
    var result = List[Int]()
    for v in range(n):
        if _balanced(f._size[f._root[v]], f._size[v], largest[v]):
            result.append(v)
    return result^
