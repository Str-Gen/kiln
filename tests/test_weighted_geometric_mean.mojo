"""Replication, scaling and transactional weighted logarithms."""

from std.math import inf, nan, nextafter, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedGeometricMean,
    GeometricMean,
    PositiveMeanError,
)
from positive_model import samples, close


def test_replicated_samples() raises:
    var x = samples(69)
    var w = List[Float64]()
    var h = GeometricMean()
    for i in range(len(x)):
        w.append(Float64(i % 7))
        if i > 0:
            for _ in range(i % 7):
                h.add(x[i])
    comptime for b in [1, 2, 4, 8, 16]:
        var g = WeightedGeometricMean()
        g.add_all[b](x[1:], w[1:])
        assert_equal(g.count(), 59)
        close(g.value(), h.value())
        var p = WeightedGeometricMean()
        var q = WeightedGeometricMean()
        p.add_all[b](x[1:19], w[1:19])
        q.add_all[b](x[19:], w[19:])
        p.merge(q)
        close(p.value(), g.value())
        assert_equal(p.count(), g.count())


def test_weights_outside_sum_range() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    for w in [tiny, Float64(1), Float64.max_finite]:
        var g = WeightedGeometricMean()
        g.add(2, w)
        g.add(8, w)
        close(g.value(), 4)
        g.add(tiny, 0)
        assert_equal(g.count(), 2)
        var h = WeightedGeometricMean()
        h.add(tiny, w)
        h.add(Float64.max_finite, w)
        close(h.value(), sqrt(tiny * Float64.max_finite), 3e-13)
    var m = WeightedGeometricMean()
    m.add(1e-300, tiny)
    m.add(9, Float64.max_finite)
    close(m.value(), 9)


def test_invalid_updates() raises:
    var g = WeightedGeometricMean()
    g.add(3, 0)
    with assert_raises(error=PositiveMeanError.empty):
        _ = g.value()
    with assert_raises(error=PositiveMeanError.sample):
        g.add(0, 0)
    var x = samples(33)
    g.add(1, 1)
    with assert_raises(error=PositiveMeanError.length):
        g.add_all(x, x[1:])
    for bad in [Float64(-1), inf[.float64](), nan[.float64]()]:
        for i in range(len(x)):
            var w = x.copy()
            w[i] = bad
            with assert_raises(error=PositiveMeanError.weight):
                g.add_all[8](x, w)
            assert_equal(g.count(), 1)
            assert_equal(g.value(), 1.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
