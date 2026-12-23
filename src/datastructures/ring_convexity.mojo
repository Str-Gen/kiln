"""Convexity of simple rings. See docs/blue1/ring_convexity.md."""

from .convex_hull import IntPoint, _turn
from .ring_simplicity import _ring_size
from .signed_area import _Area, _add_area, _cross


@fieldwise_init
struct RingConvexity(ImplicitlyCopyable):
    """Owned flags. Strict excludes redundant flat vertices. O(1) copy."""

    var convex: Bool
    var strict: Bool
    var counterclockwise: Bool


def ring_convexity(ring: List[IntPoint]) raises -> RingConvexity:
    """Borrow a simple ring with optional closure. O(n+1) time, O(1) space.

    Call ring_simplicity first for untrusted input. Reject short rings,
    coordinates beyond ±10⁹, zero area, zero edges and reversals. Either
    winding is valid. Simple convex rings may have collinear vertices.
    """
    var n = _ring_size(ring)
    if n < 3:
        raise Error("short polygon ring")
    var area = _Area(0)
    var left = False
    var right = False
    var flat = False
    for i in range(n):
        ref a = ring[n - 1 if i == 0 else i - 1]
        ref b = ring[i]
        ref c = ring[(i + 1) % n]
        area = _add_area(area, _cross(a, b))
        var turn = _turn(a, b, c)
        if turn == 0:
            if (b.x - a.x) * (c.x - b.x) + (b.y - a.y) * (c.y - b.y) <= 0:
                raise Error("zero edge or immediate reversal")
            flat = True
        elif turn > 0:
            left = True
        else:
            right = True
    if area == 0:
        raise Error("zero area")
    var convex = not (left and right)
    return RingConvexity(convex, convex and not flat, area > 0)
