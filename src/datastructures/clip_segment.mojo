"""Exact affine clipping. See docs/blue1/clip_segment.md."""

from .convex_hull import IntPoint
from .rational_point import RationalPoint

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct ClippedSegment(ImplicitlyCopyable):
    """Owned endpoints in input order. A point has equal ends. O(1) copy."""

    var start: RationalPoint
    var end: RationalPoint


def _at(a: IntPoint, b: IntPoint, k: Int, d: Int) raises -> RationalPoint:
    # Nonnegative interpolation weights sum to d.
    return RationalPoint(
        _W(d - k) * _W(a.x) + _W(k) * _W(b.x),
        _W(d - k) * _W(a.y) + _W(k) * _W(b.y),
        _W(d),
    )


struct _ClipRange(Movable):
    """Intersect [0,1] with linear constraints. Discard on first miss."""

    var _lo: Int
    var _ld: Int
    var _hi: Int
    var _hd: Int

    def __init__(out self):
        self._lo = 0
        self._ld = 1
        self._hi = 1
        self._hd = 1

    def require_nonnegative(mut self, s: Int, t: Int) -> Bool:
        # Keep u with (1-u)s + ut >= 0. Callers bound |s|, |t| and
        # |s-t| by 8·10^18. Unreduced positive denominators suffice.
        if s >= 0 and t >= 0:
            return True
        if s < 0 and t < 0:
            return False
        var k = abs(s)
        var d = abs(s - t)
        if s < 0:
            if _W(k) * _W(self._ld) > _W(self._lo) * _W(d):
                self._lo = k
                self._ld = d
        elif _W(k) * _W(self._hd) < _W(self._hi) * _W(d):
            self._hi = k
            self._hd = d
        return _W(self._lo) * _W(self._hd) <= _W(self._hi) * _W(self._ld)

    def endpoints(self, a: IntPoint, b: IntPoint) raises -> ClippedSegment:
        return ClippedSegment(
            _at(a, b, self._lo, self._ld), _at(a, b, self._hi, self._hd)
        )


def clip_segment(
    a: IntPoint, b: IntPoint, low: IntPoint, high: IntPoint
) raises -> Optional[ClippedSegment]:
    """Clip borrowed ab to a closed box. Empty gives None. O(1) work and space.

    Permit degenerate segments and boxes. Reject reversed bounds and
    coordinates outside ±10⁹. Returned points are exact and independent.
    """
    a._check()
    b._check()
    low._check()
    high._check()
    if low.x > high.x or low.y > high.y:
        raise Error("inverted clip box")
    var interval = _ClipRange()
    if (
        interval.require_nonnegative(a.x - low.x, b.x - low.x)
        and interval.require_nonnegative(high.x - a.x, high.x - b.x)
        and interval.require_nonnegative(a.y - low.y, b.y - low.y)
        and interval.require_nonnegative(high.y - a.y, high.y - b.y)
    ):
        return interval.endpoints(a, b)
    return None
