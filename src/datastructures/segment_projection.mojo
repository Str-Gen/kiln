"""Exact projection on a closed segment. See docs/blue1/segment_projection.md."""

from .convex_hull import IntPoint, _turn
from .rational_point import RationalPoint, _factor

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct SegmentProjection(ImplicitlyCopyable):
    """Own closest point and reduced squared distance. O(1) storage and copy."""

    var point: RationalPoint
    var squared_numerator: _W
    var squared_denominator: _W


def _squared_length(a: IntPoint, b: IntPoint) -> Int:
    # Call only after checking both B25 coordinates.
    var dx = b.x - a.x
    var dy = b.y - a.y
    return dx * dx + dy * dy


def _endpoint(p: IntPoint, a: IntPoint) raises -> SegmentProjection:
    return SegmentProjection(
        RationalPoint(_W(a.x), _W(a.y)), _W(_squared_length(p, a)), 1
    )


def project_to_segment(
    p: IntPoint, a: IntPoint, b: IntPoint
) raises -> SegmentProjection:
    """Return exact closest point and squared distance from p to closed ab.

    Borrow all three points. Equal endpoints select a. Reject coordinates
    beyond ±10⁹. O(1) time and space under fixed-width arithmetic.
    """
    p._check()
    a._check()
    b._check()
    var length2 = _squared_length(a, b)
    var dot = (p.x - a.x) * (b.x - a.x) + (p.y - a.y) * (b.y - a.y)
    if dot <= 0:
        return _endpoint(p, a)
    if dot >= length2:
        return _endpoint(p, b)
    var d = _W(length2)
    var x = _W(a.x) * d + _W(b.x - a.x) * _W(dot)
    var y = _W(a.y) * d + _W(b.y - a.y) * _W(dot)
    var height = _W(_turn(a, b, p))
    var numerator = height * height
    var divisor = _factor(d, numerator)
    return SegmentProjection(
        RationalPoint(x, y, d), numerator // divisor, d // divisor
    )
