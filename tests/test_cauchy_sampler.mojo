"""Cauchy quantiles, normal ratios, stream replay and empirical probabilities."""

from std.math import inf, isfinite, nan, nextafter, pi, tan
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CauchyDistribution,
    CauchySampler,
    DistributionError as Failure,
    MT19937,
)
from continuous_model import near
from real_draw_model import midpoint, normal_pair
from draw_model import Words, frequency


def test_quartiles_and_inverse() raises:
    var c = CauchySampler(1.5, 2.25)
    var law = CauchyDistribution(1.5, 2.25)
    assert_equal(c.from_unit(0.25), -0.75)
    assert_equal(c.from_unit(0.5), 1.5)
    assert_equal(c.from_unit(0.75), 3.75)
    for i in range(1, 8192):
        var u = Float64(i) / 8192
        var x = c.from_unit(u)
        assert_true(abs(law.cdf(x) - u) < 4e-15)
        var expected = 1.5 + 2.25 * tan(pi * (u - 0.5))
        assert_true(abs(x - expected) < 3e-12 * max(Float64(1), abs(expected)))


def test_open_extremes() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var last = nextafter(Float64(1), 0)
    var standard = CauchySampler()
    near(standard.from_unit(last), Float64(1) / (pi * (1 - last)), rel=1e-14)
    near(standard.from_unit(1e-300), Float64(-1e300) / pi, rel=1e-14)
    near(CauchySampler(0, tiny).from_unit(tiny), Float64(-1) / pi, rel=1e-14)
    with assert_raises(error=Failure.result_too_large):
        _ = standard.from_unit(tiny)
    var words = Words(0, Words.max_word, 0)
    var a = standard.sample(words)
    assert_equal(standard.sample(words), -a)
    assert_true(isfinite(a) and a < 0)
    assert_equal(words.calls, 2)


def test_normal_ratios_and_range() raises:
    var c = CauchySampler(0, 2)
    for i in range(-16, 17):
        for j in range(1, 17):
            var a = Float64(i)
            var b = Float64(j)
            near(c.from_normals(a, b), 2 * a / b)
            near(c.from_normals(-a, -b), 2 * a / b)
    var tiny = bitcast[.float64](UInt64(1))
    var big = Float64.max_finite
    near(CauchySampler(0, tiny).from_normals(1, tiny), 1)
    near(CauchySampler(0, big).from_normals(tiny, big), tiny)
    near(CauchySampler(-big, big).from_normals(1.5, 1) / big, 0.5)
    with assert_raises(error=Failure.result_too_large):
        _ = c.from_normals(1, tiny)


def test_empirical_quantiles_and_replay() raises:
    var c = CauchySampler(2, 4)
    var a = MT19937(20261230)
    var b = a.copy()
    var z = MT19937(254)
    var count = Array[Int, 6](fill=0)
    comptime n = 32768
    for _ in range(n):
        var x = c.sample(a)
        assert_equal(x, c.from_unit(midpoint(b)))
        var u, v = normal_pair(z)
        var y = c.from_normals(u, v)
        for k in range(3):
            var cut = Float64(4 * k - 2)
            count[k] += Int(x <= cut)
            count[k + 3] += Int(y <= cut)
    assert_equal(a.next_word(), b.next_word())
    for k in range(6):
        frequency(count[k], n, Float64(k % 3 + 1) / 4)
    var out = Array[Float64, 19](fill=0)
    c.sample_into(a, Span(out)[1:18])
    for i in range(1, 18):
        assert_equal(out[i], c.sample(b))
    assert_equal(out[0], 0)
    assert_equal(out[18], 0)


def test_batched_units() raises:
    var s = CauchySampler(-1, 4)
    var x: List[Float64] = [0, 1e-306, nextafter(Float64(1), 0)]
    for i in range(257):
        x.append((Float64(i) + 0.5) / 257)
    x.append(1)
    for n in [0, 1, 3, 7, 8, 9, 16, 17, 259]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var a = s.from_units[w](x[1 : n + 1])
            assert_equal(len(a), n)
            for i in range(n):
                var b = s.from_unit(x[i + 1])
                assert_true(abs(a[i] - b) <= 2e-14 * max(Float64(1), abs(b)))


def test_invalid_inputs() raises:
    var c = CauchySampler()
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument):
            _ = c.from_normals(x, 1)
        with assert_raises(error=Failure.nonfinite_argument):
            _ = c.from_normals(1, x)
        with assert_raises(error=Failure.invalid_location):
            _ = CauchySampler(x)
    for x in [Float64(0), -0.0]:
        with assert_raises(error=Failure.invalid_scale):
            _ = c.from_normals(1, x)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_scale):
            _ = CauchySampler(0, x)
        with assert_raises(error=Failure.invalid_probability):
            _ = c.from_unit(x)
    with assert_raises(error=Failure.invalid_probability):
        _ = c.from_unit(1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
