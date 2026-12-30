"""Geometric stream mean in the logarithmic domain."""

from std.math import inf, nan, nextafter, sqrt, pow
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import GeometricMean, PositiveMeanError
from positive_model import samples, close


def test_products_and_scales() raises:
    var g = GeometricMean()
    with assert_raises(error=PositiveMeanError.empty):
        _ = g.value()
    var a = samples(65)
    var product = Float64(1)
    for i in range(len(a)):
        product *= a[i]
        g.add(a[i])
        close(g.value(), pow(product, 1 / Float64(i + 1)))
    var tiny = nextafter(Float64(0), Float64(1))
    for x in [Float64.max_finite, tiny, Float64(1), Float64(1e-100)]:
        var z = GeometricMean()
        z.add(x)
        z.add(x)
        assert_equal(z.value(), x)
    var h = GeometricMean()
    for _ in range(100):
        h.add(1e300)
        h.add(1e-300)
    close(h.value(), 1)
    var f = GeometricMean()
    f.add(tiny)
    f.add(Float64.max_finite)
    close(f.value(), sqrt(tiny * Float64.max_finite), 2e-13)


def test_batches_and_merge() raises:
    var a = samples(141)
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(1, 69):
            var g = GeometricMean()
            var h = GeometricMean()
            var q = GeometricMean()
            g.add_all[w](a[1 : n + 1])
            h.add_all[w](a[1 : 1 + n // 2])
            q.add_all[w](a[1 + n // 2 : n + 1])
            h.merge(q)
            close(h.value(), g.value())
            assert_equal(h.count(), n)
            var k = GeometricMean()
            for j in range(1, n + 1):
                k.add(a[j])
            close(k.value(), g.value())


def test_rollback() raises:
    var g = GeometricMean()
    g.add(9)
    for bad in [Float64(0), Float64(-1), inf[.float64](), nan[.float64]()]:
        for i in range(19):
            var x = samples(19)
            x[i] = bad
            with assert_raises(error=PositiveMeanError.sample):
                g.add_all[8](x)
            assert_equal(g.count(), 1)
            assert_equal(g.value(), 9.0)
    for _ in range(62):
        var c = g
        g.merge(c)
    var z = g
    with assert_raises(error=PositiveMeanError.count):
        g.merge(z)
    assert_equal(g.count(), 1 << 62)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
