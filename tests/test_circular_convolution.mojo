"""Cyclic products at dyadic and folded lengths."""

from std.math import inf, nan, ldexp, abs
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    CircularPlan,
    circular_convolution,
    FFTError as Failure,
)
from signal_product_model import samples, check, cyclic


def test_products() raises:
    var a = samples(259, 3)
    var b = samples(260, 17)
    comptime for w in [1, 2, 4, 8]:
        for n in [
            1,
            2,
            3,
            4,
            5,
            7,
            8,
            11,
            15,
            16,
            17,
            31,
            32,
            63,
            64,
            99,
            127,
            128,
            129,
            251,
            256,
            257,
        ]:
            var p = CircularPlan[w](n)
            assert_equal(len(p), n)
            var want = cyclic[False](a[1 : n + 1], b[2 : n + 2])
            var saved = p.convolve(a[1 : n + 1], b[2 : n + 2])
            check(circular_convolution[w](b[2 : n + 2], a[1 : n + 1]), want)
            var dst = List[Float64](length=n + 2, fill=37)
            p.convolve_into(a[1 : n + 1], a[1 : n + 1], dst[1 : n + 1])
            check(dst[1 : n + 1], cyclic[False](a[1 : n + 1], a[1 : n + 1]))
            assert_equal(dst[0], 37.0)
            assert_equal(dst[n + 1], 37.0)
            check(saved, want)
    assert_equal(a, samples(259, 3))
    assert_equal(b, samples(260, 17))


def test_wrap_and_extreme_scales() raises:
    var a: List[Float64] = [1, 2, 3, 4, 5]
    var impulse: List[Float64] = [0, 0, 0, 0, 1]
    var expected: List[Float64] = [2, 3, 4, 5, 1]
    check(circular_convolution(a, impulse), expected)
    var huge = ldexp(Float64(1), Int32(1023))
    var tiny = bitcast[.float64](UInt64(1))
    var x: List[Float64] = [huge, -huge, huge]
    var y: List[Float64] = [tiny, 0, tiny]
    var want = cyclic[False](x, y)
    var got = circular_convolution(x, y)
    for i in range(3):
        assert_true(abs(got[i] - want[i]) <= 1e-13 * huge * tiny)
    var z: List[Float64] = [0, 0, 0]
    assert_equal(circular_convolution(x, z), z)
    var s: List[Float64] = [huge]
    assert_equal(circular_convolution(s, y[:1])[0], huge * tiny)


def test_atomic_failures() raises:
    for size in [-1, 0, (1 << 52) + 1]:
        with assert_raises(error=Failure.length):
            _ = CircularPlan(size)
    var a: List[Float64] = [1, 2, 3]
    var empty = List[Float64]()
    assert_equal(circular_convolution(empty, empty), empty)
    with assert_raises(error=Failure.length):
        _ = circular_convolution(a, empty)
    var p = CircularPlan(3)
    var dst = a.copy()
    var x: List[Float64] = [1e308, 1e308, 0]
    with assert_raises(error=Failure.overflow):
        p.convolve_into(x, a, dst)
    with assert_raises(error=Failure.length):
        p.convolve_into(a, x[1:], dst)
    with assert_raises(error=Failure.length):
        p.convolve_into(a, x, dst[1:])
    for bad in [nan[.float64](), inf[.float64]()]:
        var y: List[Float64] = [0, 0, bad]
        var z: List[Float64] = [0, 0, 0]
        with assert_raises(error=Failure.nonfinite_input):
            p.convolve_into(z, y, dst)
        with assert_raises(error=Failure.nonfinite_input):
            p.convolve_into(y, z, dst)
    assert_equal(dst, a)
    p.convolve_into(a, a, dst)
    check(dst, cyclic[False](a, a))


def test_nonfinite_positions() raises:
    var a = samples(21, 3)
    var b = samples(22, 4)
    comptime for w in [1, 2, 4, 8]:
        var p = CircularPlan[w](19)
        var dst = List[Float64](length=19, fill=12)
        for j in range(19):
            var saved = a[j + 1]
            a[j + 1] = nan[.float64]() if j % 2 else -inf[.float64]()
            with assert_raises(error=Failure.nonfinite_input):
                p.convolve_into(a[1:20], b[2:21], dst)
            with assert_raises(error=Failure.nonfinite_input):
                p.correlate_into(b[2:21], a[1:20], dst)
            a[j + 1] = saved
        for t in dst:
            assert_equal(t, 12.0)
        check(p.convolve(a[1:20], b[2:21]), cyclic[False](a[1:20], b[2:21]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
