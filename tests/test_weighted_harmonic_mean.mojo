"""Exact ratios, overwide intermediate terms and split streams."""

from std.math import nextafter, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedHarmonicMean,
    HarmonicMean,
    Rational,
    PositiveMeanError,
)
from positive_model import samples, close


def test_exact_and_replicated() raises:
    var g = WeightedHarmonicMean()
    var h = HarmonicMean()
    var denom = Rational()
    var mass = 0
    for i in range(1, 28):
        var w = i % 5
        denom = denom + Rational(Int64(w), Int64(i))
        mass += w
        g.add(Float64(i), Float64(w))
        for _ in range(w):
            h.add(Float64(i))
        close(
            g.value(),
            Float64(mass)
            * Float64(denom.denominator())
            / Float64(denom.numerator()),
        )
        close(g.value(), h.value())


def test_simultaneous_extremes() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var largest = Float64.max_finite
    var x: List[Float64] = [tiny, largest]
    var w: List[Float64] = [largest, largest]
    comptime for b in [1, 2, 4, 8, 16]:
        var g = WeightedHarmonicMean()
        g.add_all[b](x, w)
        assert_equal(g.value(), 2 * tiny)
        var h = WeightedHarmonicMean()
        h.add_all[b](x, x)
        close(h.value() / largest, 0.5)
        var m = WeightedHarmonicMean()
        m.add(largest, tiny)
        m.add(largest / 2, tiny)
        close(m.value() / largest, 2.0 / 3)
        m.merge(g)
        assert_equal(m.value(), 2 * tiny)


def test_batches_and_errors() raises:
    var a = samples(69)
    var w = samples(70)
    var p = WeightedHarmonicMean()
    for i in range(1, 69):
        p.add(a[i], w[i + 1])
    comptime for b in [1, 2, 4, 8, 16]:
        var g = WeightedHarmonicMean()
        g.add_all[b](a[1:], w[2:])
        close(g.value(), p.value())
        assert_equal(g.count(), 68)
    w[67] = inf[.float64]()
    var saved = p.value()
    with assert_raises(error=PositiveMeanError.weight):
        p.add_all[16](a, w[1:])
    assert_equal(p.value(), saved)
    var z = WeightedHarmonicMean()
    z.add(1, 0)
    with assert_raises(error=PositiveMeanError.empty):
        _ = z.value()


def test_transition_between_scales() raises:
    comptime for b in [1, 2, 4, 8, 16]:
        var a = samples(65)
        var w = samples(65)
        for i in [3, 20, 45, 64]:
            a[i] = 1e-250 if i < 32 else 1e250
            w[i] = 1e-250 if i < 32 else 1e250
        var direct = WeightedHarmonicMean()
        var merged = WeightedHarmonicMean()
        var rest = WeightedHarmonicMean()
        var denom = Float64(0)
        var mass = Float64(0)
        for i in range(len(a)):
            mass += w[i]
            denom += w[i] / a[i]
        direct.add_all[b](a, w)
        merged.add_all[b](a[:33], w[:33])
        rest.add_all[b](a[33:], w[33:])
        merged.merge(rest)
        close(direct.value(), mass / denom)
        close(merged.value(), mass / denom)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
