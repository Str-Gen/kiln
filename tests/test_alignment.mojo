from std.math import align_down, align_up
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AlignmentError,
    checked_align_up,
    checked_align_down,
    alignment_padding,
)


def test_standard_alignment_and_remainders() raises:
    for log in range(13):
        var a = 1 << log
        for x in range(8195):
            var up = checked_align_up(x, a)
            var down = checked_align_down(x, a)
            var pad = alignment_padding(x, a)
            assert_equal(down, x // a * a)
            assert_equal(up, down + Int(x % a != 0) * a)
            assert_equal(pad, up - x)
            assert_equal(up, Int(align_up(Int64(x), Int64(a))))
            assert_equal(down, Int(align_down(Int64(x), Int64(a))))


def test_upper_boundary() raises:
    for log in range(1, 63):
        var a = 1 << log
        var near = Int.max - (a - 1)
        assert_equal(checked_align_up(near, a), near)
        assert_equal(checked_align_down(Int.max, a), near)
        assert_equal(alignment_padding(Int.max, a), 1)
        with assert_raises(error=AlignmentError.overflow):
            _ = checked_align_up(near + 1, a)
    assert_equal(checked_align_up(Int.max, 1), Int.max)
    assert_equal(checked_align_up(0, 1 << 62), 0)


def test_invalid_arguments() raises:
    for a in [Int.min, -2, -1, 0, 3, 7, 24, Int.max]:
        with assert_raises(error=AlignmentError.invalid_alignment):
            _ = checked_align_up(5, a)
        with assert_raises(error=AlignmentError.invalid_alignment):
            _ = checked_align_down(5, a)
        with assert_raises(error=AlignmentError.invalid_alignment):
            _ = alignment_padding(5, a)
    for x in [-1, Int.min]:
        with assert_raises(error=AlignmentError.negative):
            _ = checked_align_up(x, 1)
        with assert_raises(error=AlignmentError.negative):
            _ = checked_align_down(x, 2)
        with assert_raises(error=AlignmentError.negative):
            _ = alignment_padding(x, 4)


def _lanes[width: Int]() raises:
    comptime V = SIMD[DType.int64, width]
    for a in [1, 2, 8, 128, 4096, 1 << 62]:
        for start in range(0, 1025, width):
            var x = V()
            for lane in range(width):
                x[lane] = Int64(start + lane)
            var lo = checked_align_down(x, a)
            var hi = checked_align_up(x, a)
            var pad = alignment_padding(x, a)
            for lane in range(width):
                var v = Int(x[lane])
                assert_equal(Int(lo[lane]), checked_align_down(v, a))
                assert_equal(Int(hi[lane]), checked_align_up(v, a))
                assert_equal(Int(pad[lane]), alignment_padding(v, a))
    for lane in range(width):
        var x = V(0)
        x[lane] = Int64(Int.max)
        with assert_raises(error=AlignmentError.overflow):
            _ = checked_align_up(x, 2)
        assert_equal(alignment_padding(x, 2)[lane], 1)
        x[lane] = -1
        with assert_raises(error=AlignmentError.negative):
            _ = checked_align_up(x, 16)
        with assert_raises(error=AlignmentError.negative):
            _ = checked_align_down(x, 16)
        with assert_raises(error=AlignmentError.negative):
            _ = alignment_padding(x, 16)
    with assert_raises(error=AlignmentError.invalid_alignment):
        _ = alignment_padding(V(0), 11)


def test_lanes_and_failures() raises:
    _lanes[1]()
    _lanes[2]()
    _lanes[4]()
    _lanes[8]()
    _lanes[16]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
