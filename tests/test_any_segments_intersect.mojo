from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import (
    IntPoint,
    LineSegment,
    any_segments_intersect,
    segment_intersection,
)

comptime P = IntPoint


def _pairwise(segments: List[LineSegment]) raises -> Bool:
    for i in range(len(segments)):
        ref a = segments[i]
        for j in range(i):
            ref b = segments[j]
            if segment_intersection(a.start, a.end, b.start, b.end).count:
                return True
    return False


def test_random_sets() raises:
    var state = UInt64(27)
    var hits = 0
    var misses = 0
    for round in range(12000):
        var side = 4 + round % 23
        var reach = 1 + round % 5
        var segments = List[LineSegment]()
        for _ in range(round % 14):
            var digits = List[Int]()
            for bound in [side, side, 2 * reach + 1, 2 * reach + 1]:
                state = state * 6364136223846793005 + 1442695040888963407
                digits.append(Int((state >> 33) % UInt64(bound)))
            var start = P(digits[0], digits[1])
            var end = P(
                digits[0] + digits[2] - reach, digits[1] + digits[3] - reach
            )
            segments.append(LineSegment(start^, end^))
        var expected = _pairwise(segments)
        assert_equal(any_segments_intersect(segments), expected)
        hits += Int(expected)
        misses += Int(not expected)
        # Grow a disjoint set, so late events see a full status.
        var kept = List[LineSegment]()
        for s in segments:
            kept.append(s.copy())
            if any_segments_intersect(kept):
                _ = kept.pop()
        assert_false(_pairwise(kept))
    assert_true(hits > 1000 and misses > 1000)


def test_degenerate_contacts() raises:
    assert_false(any_segments_intersect(List[LineSegment]()))
    var point = LineSegment(P(1, 1), P(1, 1))
    assert_false(any_segments_intersect([point.copy()]))
    assert_true(any_segments_intersect([point.copy(), point.copy()]))
    var vertical = LineSegment(P(1, 3), P(1, 0))
    assert_true(any_segments_intersect([vertical.copy(), point.copy()]))
    assert_true(any_segments_intersect([vertical.copy(), vertical.copy()]))
    # Contact with the top of a vertical, and one unit above it.
    for y in range(3, 5):
        var across = LineSegment(P(2, y), P(0, y))
        assert_equal(any_segments_intersect([across^, vertical.copy()]), y == 3)
    # Collinear pieces that touch, then leave a gap.
    for x in range(2, 4):
        assert_equal(
            any_segments_intersect(
                [
                    LineSegment(P(0, 0), P(2, 2)),
                    LineSegment(P(5, 5), P(x, x)),
                ]
            ),
            x == 2,
        )


def test_large_parallel_set_and_bounds() raises:
    var m = 1000000000
    var segments = List[LineSegment]()
    for i in range(3000):
        segments.append(LineSegment(P(-m, 2 * i - m), P(m, 2 * i + 1)))
    assert_false(any_segments_intersect(segments))
    segments.append(LineSegment(P(m, 3000), P(m, 3000)))
    assert_false(any_segments_intersect(segments))
    segments.append(LineSegment(P(m, 3000), P(m, 3001)))
    assert_true(any_segments_intersect(segments))
    with assert_raises():
        _ = any_segments_intersect([LineSegment(P(0, 0), P(0, m + 1))])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
