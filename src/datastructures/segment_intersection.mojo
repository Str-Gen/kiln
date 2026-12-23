"""Exact closed segment predicates. See docs/blue1/segment_intersection.md."""
from .convex_hull import IntPoint, _turn, _before

comptime _Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct SegmentHit(Copyable, Movable):
    var count: Int
    var x: _Wide
    var y: _Wide
    var denominator: Int
    var end: IntPoint


def _straddle(x: Int, y: Int) -> Bool:
    return x <= 0 <= y or y <= 0 <= x


def segment_intersection(
    a: IntPoint, b: IntPoint, c: IntPoint, d: IntPoint
) raises -> SegmentHit:
    a._check()
    b._check()
    c._check()
    d._check()
    var miss = SegmentHit(0, 0, 0, 1, IntPoint(0, 0))
    var s = _turn(c, d, a)
    var t = _turn(c, d, b)
    if not _straddle(s, t) or not _straddle(_turn(a, b, c), _turn(a, b, d)):
        return miss^
    if s != t:
        var den = abs(s - t)
        var k = _Wide(abs(s))
        return SegmentHit(
            1,
            _Wide(a.x) * _Wide(den) + k * _Wide(b.x - a.x),
            _Wide(a.y) * _Wide(den) + k * _Wide(b.y - a.y),
            den,
            IntPoint(0, 0),
        )
    var lo = a.copy() if _before(a, b) else b.copy()
    var hi = b.copy() if _before(a, b) else a.copy()
    var l = c.copy() if _before(c, d) else d.copy()
    var r = d.copy() if _before(c, d) else c.copy()
    if _before(lo, l):
        lo = l^
    if _before(r, hi):
        hi = r^
    if _before(hi, lo):
        return miss^
    return SegmentHit(
        1 + Int(_before(lo, hi)), _Wide(lo.x), _Wide(lo.y), 1, hi^
    )
