"""Probability models independent of the production evaluation algorithms."""

from std.math import erfc, erf, exp, inf, nan, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import DistributionError, NormalDistribution


def _near(got: Float64, want: Float64, tol: Float64 = 2e-13) raises:
    var smallest = bitcast[DType.float64](UInt64(1))
    assert_true(got >= 0 and got <= 1)
    assert_true(abs(got - want) <= tol * abs(want) + 2 * smallest)


def _integral(x: Float64, panels: Int) -> Tuple[Float64, Float64]:
    # The upper tail integral after t=x+u/(1+x), u in [0,40].
    # Composite Simpson's rule, with an explicit truncation and
    # discretization estimate independent of erfc. See docs/distributions.md.
    var h = Float64(40) / Float64(panels)
    var s = Float64(0)
    var c = Float64(0)
    for i in range(panels + 1):
        var t = Float64(i) * h / (1 + x)
        var weight = 1 if i == 0 or i == panels else (2 if i % 2 == 0 else 4)
        var term = Float64(weight) * exp(-x * t - t * t / 2)
        var y = term - c
        var next = s + y
        c = (next - s) - y
        s = next
    # std.math.exp drops subnormal results on the pinned CPU path.
    # Split the exponent and round into that range only at the end.
    var root = exp(-x * x / 4)
    var factor = root * Float64(0.39894228040143267793994606) / (1 + x)
    var tail = 2 * exp(Float64(-39.5))
    return (factor * (s * h / 3)) * root, (
        factor * (tail + 40 * h * h * h * h * 50 / 180)
    ) * root


def test_normal_tails_independent_quadrature() raises:
    var standard = NormalDistribution()
    for numerator in [
        0,
        1,
        4,
        8,
        12,
        16,
        32,
        48,
        64,
        80,
        96,
        128,
        192,
        240,
        288,
        300,
        304,
        306,
        307,
        308,
        312,
    ]:
        var x = Float64(numerator) / 8
        var (want, err) = _integral(x, 131072)
        var got = standard.survival(x)
        assert_true(err <= want * 2e-13 + bitcast[DType.float64](UInt64(1)))
        if x <= 38.375:
            assert_true(want > 0)
        _near(got, want, 5e-13)
        assert_equal(got, standard.cdf(-x))
        var (p, q) = standard.tails(x)
        assert_equal(q, got)
        assert_equal(p, standard.cdf(x))
        assert_equal(p + q, 1)
    assert_true(standard.survival(9) > 0)
    assert_equal(standard.cdf(9), 1)
    assert_true(standard.survival(38) > 0)
    assert_equal(standard.survival(39), 0)


def test_normal_last_subnormal() raises:
    var standard = NormalDistribution()
    var tiny = bitcast[DType.float64](UInt64(1))
    for k in range(38460, 38495):
        var x = Float64(k) / 1000
        var (want, _) = _integral(x, 32768)
        if k == 38480:
            assert_equal(want, tiny)
        if k == 38490:
            assert_equal(want, 0)
        assert_equal(standard.survival(x), want)


def test_normal_monotonicity_symmetry_and_stdlib() raises:
    var standard = NormalDistribution()
    var shifted = NormalDistribution(17, 0.25)
    var previous = Float64(1)
    for i in range(-2560, 2561):
        var x = Float64(i) / 64
        var (p, q) = standard.tails(x)
        assert_true(q <= previous)
        previous = q
        assert_equal(p, standard.survival(-x))
        assert_equal(shifted.tails(17 + x * 0.25), (p, q))
        var u = x / sqrt(Float64(2))
        _near(p, erfc(-u) / 2, 1.1e-12)
        _near(q, erfc(u) / 2, 1.1e-12)
        if abs(x) <= 2:
            _near(p, (1 + erf(u)) / 2)
    assert_equal(standard.cdf(-0.0), 0.5)
    assert_equal(shifted.survival(17), 0.5)


def test_normal_extreme_scale_and_location() raises:
    var standard = NormalDistribution()
    var tiny = bitcast[DType.float64](UInt64(1))
    var largest = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for scale in [tiny, largest]:
        var dist = NormalDistribution(-scale, scale)
        assert_equal(dist.tails(-scale), standard.tails(0))
        assert_equal(dist.tails(0), standard.tails(1))
        assert_equal(dist.tails(scale), standard.tails(2))
        assert_equal(
            NormalDistribution(scale, scale).tails(-scale), standard.tails(-2)
        )
    var narrow = NormalDistribution(largest, tiny)
    assert_equal(narrow.cdf(-largest), 0)
    assert_equal(narrow.survival(-largest), 1)
    assert_equal(narrow.survival(largest), 0.5)


def test_normal_invalid_inputs() raises:
    var standard = NormalDistribution()
    for bad in [
        nan[DType.float64](),
        inf[DType.float64](),
        -inf[DType.float64](),
    ]:
        with assert_raises(error=DistributionError.invalid_location):
            _ = NormalDistribution(bad, 0)
        with assert_raises(error=DistributionError.invalid_scale):
            _ = NormalDistribution(0, bad)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = standard.cdf(bad)
        with assert_raises(error=DistributionError.nonfinite_argument):
            _ = standard.survival(bad)
    for invalid in [0.0, -0.0, -1.0]:
        with assert_raises(error=DistributionError.invalid_scale):
            _ = NormalDistribution(0, invalid)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
