"""Exact ring simplicity with witnesses. See docs/blue1/ring_simplicity.md."""

from .convex_hull import IntPoint
from .segment_intersection import segment_intersection


def _same_vertex(a: IntPoint, b: IntPoint) -> Bool:
    return a.x == b.x and a.y == b.y


def _ring_size(ring: List[IntPoint]) raises -> Int:
    for p in ring:
        p._check()
    var n = len(ring)
    if n > 1 and _same_vertex(ring[0], ring[n - 1]):
        return n - 1
    return n


@fieldwise_init
struct RingSimplicity(ImplicitlyCopyable):
    """Owned result, O(1) copy. Indices name conflicting edge starts.

    Both are −1 for simple or short rings. A zero-length edge names
    itself twice. Otherwise the two indices are in increasing order.
    """

    var simple: Bool
    var first_edge: Int
    var second_edge: Int


def ring_simplicity(ring: List[IntPoint]) raises -> RingSimplicity:
    """Check a borrowed ring in O(n²+1) worst-case time and O(1) space.

    Ignore one optional closure. Fewer than three vertices fail. Reject
    coordinates beyond ±10⁹. Adjacent edges may share only their joint.
    """
    var n = _ring_size(ring)
    if n < 3:
        return RingSimplicity(False, -1, -1)
    for i in range(n):
        if _same_vertex(ring[i], ring[(i + 1) % n]):
            return RingSimplicity(False, i, i)
    for i in range(n):
        ref a = ring[i]
        ref b = ring[(i + 1) % n]
        for j in range(i + 1, n):
            var adjacent = j == i + 1 or (i == 0 and j == n - 1)
            var hit = segment_intersection(a, b, ring[j], ring[(j + 1) % n])
            if hit.count != Int(adjacent):
                return RingSimplicity(False, i, j)
    return RingSimplicity(True, -1, -1)
