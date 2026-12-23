"""Exact polygon centroid. See docs/blue1/polygon_centroid.md."""

from .convex_hull import IntPoint
from .signed_area import _cross, doubled_signed_area
from .rational_point import RationalPoint

comptime _W = SIMD[DType.int128, 1]
comptime _Moment = SIMD[DType.int256, 1]


def polygon_centroid(ring: List[IntPoint]) raises -> RationalPoint:
    """Own the exact centroid of a borrowed simple polygon of uniform density.

    Accept either winding and optional closure. O(n+1) time at fixed
    precision, O(1) scratch. Reject coordinates beyond ±10⁹, zero area
    including empty input, or unrepresentable result numerators.
    """
    var area = doubled_signed_area(ring)
    if area == 0:
        raise Error("centroid undefined for zero area")
    var sx = _Moment(0)
    var sy = _Moment(0)
    var a = ring[len(ring) - 1].copy()
    for b in ring:
        var weight = _W(_cross(a, b))
        sx += _Moment(weight * _W(a.x + b.x))
        sy += _Moment(weight * _W(a.y + b.y))
        a = b.copy()
    if area < 0:
        area = -area
        sx = -sx
        sy = -sy
    if _Moment(_W(sx)) != sx or _Moment(_W(sy)) != sy:
        raise Error("centroid moment exceeds 128 bits")
    return RationalPoint(_W(sx), _W(sy), 3 * area)
