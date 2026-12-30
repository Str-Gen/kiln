"""Synthesis from arbitrary packed bands and exact carries."""

from std.math import abs, sqrt, inf, nan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import haar_synthesis, haar_analysis, HaarError
from haar_model import signal, synthesis, near, energy


def test_transpose_and_offset() raises:
    var a = signal(134)
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(133):
            var x = a[1 : n + 1]
            var y = haar_synthesis[w](x)
            near(y, synthesis(x))
            assert_equal(y, haar_synthesis[1](x))
            assert_true(abs(energy(y) - energy(x)) <= 1e-14 * energy(x))
            near(haar_synthesis[w](haar_analysis[w](x)), x)
            near(haar_analysis[w](y), x)


def test_carry_and_impulses() raises:
    for i in range(37):
        var x = List[Float64](length=37, fill=0)
        x[i] = 1
        var y = haar_synthesis(x)
        near(y, synthesis(x))
        assert_equal(y[36], x[18])


def test_rejections() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for i in range(35):
            var x = signal(35)
            x[i] = nan[.float64]() if i % 2 else inf[.float64]()
            with assert_raises(error=HaarError.nonfinite):
                _ = haar_synthesis[w](x)
        var a = List[Float64](length=35, fill=Float64.max_finite)
        with assert_raises(error=HaarError.overflow):
            _ = haar_synthesis[w](a)
        var b = List[Float64](length=35, fill=0.625 * Float64.max_finite)
        var y = haar_synthesis[w](b)
        assert_true(
            abs(y[0] / Float64.max_finite - 1.25 / sqrt(Float64(2))) < 3e-16
        )
        assert_equal(y[1], 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
