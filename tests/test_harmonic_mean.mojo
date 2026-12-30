"""Exact small reciprocal sums and exponent-separated inputs."""

from std.math import nextafter, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import HarmonicMean, PositiveMeanError, Rational
from positive_model import samples, close


def test_exact_reciprocals() raises:
    var g = HarmonicMean()
    with assert_raises(error=PositiveMeanError.empty):
        _ = g.value()
    var total = Rational()
    for i in range(1, 34):
        total = total + Rational(1, Int64(i))
        g.add(Float64(i))
        close(
            g.value(),
            Float64(i)
            * Float64(total.denominator())
            / Float64(total.numerator()),
        )


def test_extreme_ratios() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var largest = Float64.max_finite
    var a: List[Float64] = [tiny, largest, 1, 1e-200]
    comptime for w in [1, 2, 4, 8, 16]:
        var g = HarmonicMean()
        g.add_all[w](a)
        assert_equal(g.value(), 4 * tiny)
        var h = HarmonicMean()
        h.add(largest)
        h.add(largest / 2)
        close(h.value() / largest, 2.0 / 3)
        h.merge(g)
        assert_equal(h.value(), 6 * tiny)
        h.add_all[w](a[:0])
        assert_equal(h.count(), 6)


def test_reciprocal_batches() raises:
    var a = samples(69)
    comptime for w in [1, 2, 4, 8, 16]:
        var total = Float64(0)
        for n in range(1, 68):
            total += 1 / a[n]
            var g = HarmonicMean()
            g.add_all[w](a[1 : n + 1])
            close(g.value(), Float64(n) / total)
    a[63] = inf[.float64]()
    var g = HarmonicMean()
    with assert_raises(error=PositiveMeanError.sample):
        g.add_all(a)
    assert_equal(g.count(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
