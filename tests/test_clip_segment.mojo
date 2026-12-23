from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    IntPoint,
    RationalPoint,
    segment_intersection,
    clip_segment,
)

comptime P = IntPoint
comptime Q = RationalPoint
comptime W = SIMD[DType.int128, 1]


def _score(p: Q, a: P, b: P) -> W:
    return p.x * W(b.x - a.x) + p.y * W(b.y - a.y)


def _check(a: P, b: P, lo: P, hi: P) raises:
    var hits = List[Q]()
    for p in [a.copy(), b.copy()]:
        if lo.x <= p.x <= hi.x and lo.y <= p.y <= hi.y:
            hits.append(Q(W(p.x), W(p.y)))
    var box: List[P] = [lo.copy(), P(hi.x, lo.y), hi.copy(), P(lo.x, hi.y)]
    for i in range(4):
        var h = segment_intersection(a, b, box[i], box[(i + 1) % 4])
        if h.count:
            hits.append(Q(h.x, h.y, W(h.denominator)))
        if h.count == 2:
            hits.append(Q(W(h.end.x), W(h.end.y)))
    var clipped = clip_segment(a, b, lo, hi)
    assert_equal(Bool(clipped), len(hits) > 0)
    if not hits:
        return
    var first = hits[0]
    var last = hits[0]
    for v in hits:
        if (
            _score(v, a, b) * first.denominator
            < _score(first, a, b) * v.denominator
        ):
            first = v
        if (
            _score(v, a, b) * last.denominator
            > _score(last, a, b) * v.denominator
        ):
            last = v
    assert_true(clipped.value().start == first)
    assert_true(clipped.value().end == last)


def test_every_grid_segment_and_box() raises:
    var grid = List[P]()
    for i in range(25):
        grid.append(P(i % 5 - 2, i // 5 - 2))
    for lo in grid:
        for hi in grid:
            if lo.x <= hi.x and lo.y <= hi.y:
                for a in grid:
                    for b in grid:
                        _check(a, b, lo, hi)


def test_fractions_and_near_parallel_extremes() raises:
    var s = clip_segment(P(-1, 0), P(5, 2), P(0, 0), P(3, 2)).value()
    assert_true(s.start == Q(0, 1, 3))
    assert_true(s.end == Q(9, 4, 3))
    var m = 1000000000
    var p = clip_segment(P(-m, -m), P(m, m - 1), P(0, -m), P(0, m)).value()
    assert_true(p.start == Q(0, -1, 2))
    assert_true(p.start == p.end)
    var q = clip_segment(P(-m, 0), P(m, 1), P(-m + 1, 0), P(m - 1, 1)).value()
    assert_true(q.start == Q(-1999999998000000000, 1, 2000000000))
    assert_true(q.end == Q(1999999998000000000, 1999999999, 2000000000))
    var contact = clip_segment(P(-m, m), P(m, -m), P(0, 0), P(m, m)).value()
    assert_true(contact.start == Q(0, 0) and contact.end == contact.start)


def test_validate_all_inputs_before_rejection() raises:
    var a = P(-1, -1)
    var b = P(0, 0)
    var lo = P(1, 1)
    var hi = P(2, 2)
    for bad in [Int.min, -1000000001, 1000000001, Int.max]:
        with assert_raises():
            _ = clip_segment(P(bad, 0), b, lo, hi)
        with assert_raises():
            _ = clip_segment(a, P(0, bad), lo, hi)
        with assert_raises():
            _ = clip_segment(a, b, P(bad, 0), hi)
        with assert_raises():
            _ = clip_segment(a, b, lo, P(2, bad))
    with assert_raises():
        _ = clip_segment(a, b, lo, P(0, 2))
    with assert_raises():
        _ = clip_segment(a, b, lo, P(2, 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
