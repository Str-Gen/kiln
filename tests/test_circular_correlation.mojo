"""Cross-correlation sign, lag order and periodic symmetry."""

from std.math import abs, inf
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    CircularPlan,
    circular_correlation,
    FFTError as Failure,
)
from signal_product_model import samples, check, cyclic


def test_lag_sums_and_symmetry() raises:
    var x = samples(259, 7)
    var y = samples(260, 13)
    comptime for w in [1, 2, 4, 8]:
        for n in [
            1,
            2,
            3,
            4,
            7,
            8,
            11,
            15,
            16,
            19,
            32,
            63,
            64,
            127,
            128,
            251,
            256,
            257,
        ]:
            var a = x[1 : n + 1]
            var b = y[2 : n + 2]
            var p = CircularPlan[w](n)
            var slow = cyclic[True](a, b)
            check(circular_correlation[w](a, b), slow)
            var rev = p.correlate(b, a)
            var dst = List[Float64](length=n + 2, fill=8)
            p.correlate_into(a, b, dst[1 : n + 1])
            check(dst[1 : n + 1], slow)
            assert_equal(dst[0], 8.0)
            assert_equal(dst[n + 1], 8.0)
            for k in range(n):
                assert_true(abs(dst[k + 1] - rev[(n - k) % n]) < 1e-10)
            check(p.convolve(a, b), cyclic[False](a, b))
            check(p.correlate(a, a), cyclic[True](a, a))
    assert_equal(x, samples(259, 7))
    assert_equal(y, samples(260, 13))


def test_shift_and_alternation() raises:
    for n in [2, 3, 7, 16, 17, 257, 4096, 4099]:
        var a = List[Float64](length=n, fill=0)
        var b = samples(n, 9)
        a[n - 1] = 1
        var c = circular_correlation(a, b)
        for k in range(n):
            assert_true(abs(c[k] - b[(k + n - 1) % n]) < 1e-10)
    var x: List[Float64] = [1, -1, 1, -1]
    var expected: List[Float64] = [4, -4, 4, -4]
    check(circular_correlation(x, x), expected)


def test_empty_and_reuse() raises:
    var p = CircularPlan(3)
    var dst: List[Float64] = [7, 8, 9]
    var saved = dst.copy()
    var empty = List[Float64]()
    assert_equal(circular_correlation(empty, empty), empty)
    with assert_raises(error=Failure.length):
        _ = circular_correlation(empty, dst)
    with assert_raises(error=Failure.length):
        p.correlate_into(saved, saved, dst[1:])
    with assert_raises(error=Failure.length):
        p.correlate_into(saved[1:], saved, dst)
    var a: List[Float64] = [1e308, 1, 1]
    with assert_raises(error=Failure.overflow):
        p.correlate_into(a, a, dst)
    a[0] = inf[.float64]()
    with assert_raises(error=Failure.nonfinite_input):
        p.correlate_into(a, saved, dst)
    assert_equal(dst, saved)
    p.correlate_into(saved, saved, dst)
    check(dst, cyclic[True](saved, saved))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
