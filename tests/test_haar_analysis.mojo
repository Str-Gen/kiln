"""Haar scaling and wavelet coefficients."""

from std.math import abs, sqrt, inf, nan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import haar_analysis, HaarError
from haar_model import signal, analysis, near, energy


def test_sign_and_odd() raises:
    var a: List[Float64] = [1, -1, 2, 2, 9]
    var expected: List[Float64] = [
        0,
        2 * sqrt(Float64(2)),
        9,
        sqrt(Float64(2)),
        0,
    ]
    near(haar_analysis(a), expected)
    for i in range(17):
        var x = List[Float64](length=17, fill=0)
        x[i] = 1
        near(haar_analysis(x), analysis(x))


def test_energy_and_offset() raises:
    var a = signal(134)
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(133):
            var x = a[1 : n + 1]
            var y = haar_analysis[w](x)
            near(y, analysis(x))
            assert_equal(y, haar_analysis[1](x))
            assert_true(abs(energy(y) - energy(x)) <= 1e-14 * energy(x))
    assert_equal(a, signal(134))


def test_range() raises:
    var v = Float64.max_finite
    var a: List[Float64] = [v * 0.625, v * 0.625]
    var y = haar_analysis(a)
    assert_true(abs(y[0] / v - 1.25 / sqrt(Float64(2))) < 3e-16)
    assert_equal(y[1], 0.0)
    for bad in [v, -v]:
        a[0] = v
        a[1] = bad
        with assert_raises(error=HaarError.overflow):
            _ = haar_analysis(a)
    comptime for w in [1, 2, 4, 8, 16]:
        for i in range(35):
            var x = signal(35)
            x[i] = nan[.float64]() if i % 2 else inf[.float64]()
            with assert_raises(error=HaarError.nonfinite):
                _ = haar_analysis[w](x)


def test_error_order() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        var x = List[Float64](length=32, fill=Float64.max_finite)
        x[3] = nan[.float64]()
        with assert_raises(error=HaarError.overflow):
            _ = haar_analysis[w](x)
        x[0] = nan[.float64]()
        with assert_raises(error=HaarError.nonfinite):
            _ = haar_analysis[w](x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
