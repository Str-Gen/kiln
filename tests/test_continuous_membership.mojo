"""Point and range coverage, unaligned counts and search fallback."""

from std.collections import ImmSpan
from std.collections.interval import Interval
from std.math import nan, inf
from std.memory import ArcPointer
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
    count_interval_members,
)
from continuous_interval_model import cases, Endpoint, policy


def test_endpoint_and_gap_coverage() raises:
    var all = cases()
    for i in range(len(all)):
        ref first = all[i]
        ref second = all[(67 * i + 55) % len(all)]
        ref cut = all[(79 * i + 17) % len(all)]
        var data = ContinuousIntervalSet[Int]()
        data.add(first[0])
        data.add(second[0])
        data.remove(cut[0])
        var expected = (first[1] | second[1]) & ~cut[1]
        for x in range(-9, 10):
            var present = -8 <= x <= 8 and (expected & (1 << (x + 8))) != 0
            assert_equal(data.contains(x), present)
            assert_equal(x in data, present)
        for q in all:
            var covered = (q[1] & expected) == q[1]
            assert_equal(data.covers(q[0]), covered)
            assert_equal(q[0] in data, covered)


def test_pinned_right_open_and_no_copies() raises:
    var s = ContinuousIntervalSet[Int]()
    s.add(ContinuousInterval(1, 6))
    s.add(ContinuousInterval(6, 10))
    var standard = Interval(1, 10)
    for x in range(-1, 13):
        assert_equal(x in s, x in standard)
        for y in range(x + 1, 14):
            assert_equal(
                ContinuousInterval(x, y) in s, Interval(x, y) in standard
            )
    var copies = ArcPointer(0)
    var data = ContinuousIntervalSet[Endpoint]()
    var item = ContinuousInterval(
        Endpoint(2, copies.copy()), Endpoint(9, copies.copy())
    )
    data.add(item)
    var before = copies[]
    assert_true(item in data)
    assert_true(Endpoint(3, copies.copy()) in data)
    assert_equal(copies[], before)


def _numeric[d: DType, w: Int]() raises:
    var values = List[Scalar[d]]()
    for i in range(2 * w + 8):
        values.append(Scalar[d]((i * 37 + 3) % 117))
    for parts in [0, 1, 3, 7, 8, 9, 23]:
        var s = ContinuousIntervalSet[Scalar[d]]()
        for i in range(parts):
            s.add(
                ContinuousInterval(
                    Scalar[d](5 * i), Scalar[d](5 * i + 3), policy(i % 4)
                )
            )
        var src = ImmSpan(values)[3:]
        var expected = 0
        for n in range(len(src) + 1):
            assert_equal(count_interval_members[w](s, src[:n]), expected)
            if n < len(src):
                var point = Int(src[n])
                var j = point // 5
                var offset = point % 5
                if j < parts and (
                    offset == 1
                    or offset == 2
                    or (offset == 0 and j % 2 == 1)
                    or (offset == 3 and j % 4 >= 2)
                ):
                    expected += 1


def test_scalar_and_lane_members() raises:
    comptime for d in [
        DType.uint8,
        DType.int16,
        DType.int32,
        DType.int64,
        DType.float32,
        DType.float64,
    ]:
        _numeric[d, 1]()
        _numeric[d, simd_width_of[d]()]()
    comptime for w in [2, 4, 8, 16, 32, 64]:
        _numeric[DType.uint8, w]()


def test_nan_points() raises:
    var s = ContinuousIntervalSet[Float64]()
    s.add(
        ContinuousInterval(
            -inf[.float64](), Float64(-1), IntervalBounds.left_open
        )
    )
    s.add(
        ContinuousInterval(
            Float64(-0.0), inf[.float64](), IntervalBounds.closed
        )
    )
    var points: List[Float64] = [
        nan[.float64](),
        -0.0,
        0.0,
        -1.0,
        1.0,
        inf[.float64](),
        -inf[.float64](),
        nan[.float64](),
        -0.1,
    ]
    assert_true(points[0] not in s)
    assert_equal(count_interval_members(s, ImmSpan(points)), 5)
    assert_equal(count_interval_members[4](s, ImmSpan(points)), 5)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
