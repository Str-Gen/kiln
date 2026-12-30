"""Point and set membership, including scalar/SIMD tails and selection."""
from std.collections import ImmSpan, MutSpan
from std.collections.interval import Interval
from std.math import inf, nan
from std.sys import simd_width_of
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import (
    ContinuousInterval,
    IntervalBounds,
    IntervalPredicate,
    copy_if,
)
from continuous_interval_model import cases, policy


def test_point_and_set_membership() raises:
    var all = cases()
    for a in all:
        ref x = a[0]
        for k in range(-9, 10):
            var expected = -8 <= k <= 8 and (a[1] & (1 << (k + 8))) != 0
            assert_equal(x.contains(k), expected)
            assert_equal(k in x, expected)
        for b in all:
            var covered = (a[1] & b[1]) == b[1]
            assert_equal(x.covers(b[0]), covered)
            assert_equal(b[0] in x, covered)
    var s = ContinuousInterval(String("ace"), String("bad"))
    assert_true(String("ape") in s)
    assert_true(String("bad") not in s)
    var middle = ContinuousInterval(Int.min, Int.max, IntervalBounds.open)
    assert_true(Int.min not in middle and Int.max not in middle and 0 in middle)


def test_pinned_right_open() raises:
    for a in range(-3, 4):
        for b in range(a, 4):
            var x = ContinuousInterval(a, b)
            var y = Interval(a, b)
            for k in range(-4, 5):
                assert_equal(k in x, k in y)
                for end in range(k + 1, 5):
                    assert_equal(
                        ContinuousInterval(k, end) in x, Interval(k, end) in y
                    )


def _numeric[d: DType, w: Int]() raises:
    var data = List[Scalar[d]]()
    for i in range(2 * w + 5):
        data.append(Scalar[d]((13 * i + 7) % 17))
    var src = ImmSpan(data)[1:]
    for code in range(4):
        for upper in [1, 4, 10, 16]:
            var x = ContinuousInterval(
                Scalar[d](4), Scalar[d](upper), policy(code)
            )
            var p = IntervalPredicate(x)
            var count = 0
            for n in range(len(src) + 1):
                assert_equal(p.count[w](src[:n]), count)
                if n < len(src) and src[n] in x:
                    count += 1


def test_all_tails() raises:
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


def test_numeric_policy_snapshot_and_nan() raises:
    var x = ContinuousInterval(
        Float64(-0.0), inf[.float64](), IntervalBounds.closed
    )
    var p = IntervalPredicate(x)
    var src: List[Float64] = [
        0,
        -0.0,
        -1,
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
        1,
        2,
        nan[.float64](),
    ]
    assert_true(src[3] not in x)
    x = ContinuousInterval(Float64(1), Float64(0))
    assert_true(x.is_empty())
    assert_equal(p.count(ImmSpan(src)), 5)
    assert_equal(p.count[4](ImmSpan(src)), 5)
    var out = List[Float64](length=5, fill=0)
    var used = copy_if[4](ImmSpan(src), MutSpan(out), p)
    assert_equal(used.matched, 5)
    assert_equal(used.consumed(), 9)
    assert_equal(out[2], inf[.float64]())
    assert_equal(out[4], 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
