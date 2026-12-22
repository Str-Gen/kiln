"""Best-first kd-tree k-nearest search. See docs/blue1/kd_nearest.md."""

from .kd_tree import KDTree
from .convex_hull import IntPoint
from .rectangle_union import IntRect
from .priority_queue import PriorityQueue


@fieldwise_init
struct PointNeighbor(ImplicitlyCopyable):
    """Original input ID and exact squared distance."""

    var id: Int
    var squared_distance: Int


@fieldwise_init
struct KDNearest(Copyable, Movable):
    """Owned sorted neighbors, points tested and maximum pending boxes."""

    var neighbors: List[PointNeighbor]
    var visited: Int
    var peak_pending: Int


@fieldwise_init
struct _Bound(ImplicitlyCopyable):
    var at: Int
    var distance: Int


def _nearer(a: _Bound, b: _Bound) -> Bool:
    if a.distance == b.distance:
        return a.at < b.at
    return a.distance < b.distance


def _worse(a: PointNeighbor, b: PointNeighbor) -> Bool:
    if a.squared_distance == b.squared_distance:
        return a.id > b.id
    return a.squared_distance > b.squared_distance


def _bound(b: IntRect, p: IntPoint) -> Int:
    var dx = max(0, max(b.left - p.x, p.x - b.right))
    var dy = max(0, max(b.bottom - p.y, p.y - b.top))
    return dx * dx + dy * dy


def kd_nearest(tree: KDTree, p: IntPoint, k: Int) raises -> KDNearest:
    """Borrow a tree and return min(k,n) points by distance then input ID.

    Validate coordinates within ±10⁹ and reject negative k. Empty or
    k=0 gives no visits. Worst O(1+n log(n+1)) time and O(1+n) space.
    """
    p._check()
    if k < 0:
        raise Error("negative neighbor count")
    var limit = min(k, len(tree))
    if limit == 0:
        return KDNearest([], 0, 0)
    var pending = PriorityQueue[_Bound, _nearer]()
    var best = PriorityQueue[PointNeighbor, _worse]()
    pending.push(_Bound(tree._root, _bound(tree._nodes[tree._root].box, p)))
    var visited = 0
    var peak = 1
    while len(pending):
        var next = pending.pop()
        if len(best) == limit and next.distance > best.peek().squared_distance:
            break
        ref node = tree._nodes[next.at]
        visited += 1
        var dx = node.site.x - p.x
        var dy = node.site.y - p.y
        var item = PointNeighbor(node.site.id, dx * dx + dy * dy)
        if len(best) < limit:
            best.push(item)
        elif _worse(best.peek(), item):
            _ = best.pop()
            best.push(item)
        for side in range(2):
            var child = node.left if side == 0 else node.right
            if child >= 0:
                var lower = _bound(tree._nodes[child].box, p)
                # Equal bounds can still improve the last included ID.
                if len(best) < limit or lower <= best.peek().squared_distance:
                    pending.push(_Bound(child, lower))
        peak = max(peak, len(pending))
    var result = List[PointNeighbor](capacity=limit)
    while len(best):
        result.append(best.pop())
    result.reverse()
    return KDNearest(result^, visited, peak)
