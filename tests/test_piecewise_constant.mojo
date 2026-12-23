from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import Span
from std.math import nan, inf, ldexp
from std.memory import bitcast
from datastructures import PiecewiseConstantSampler, MT19937


def test_inverse_and_zero_mass() raises:
    var knots: Array[Float64, 5] = [0, 1, 3, 4, 8]
    var weights: Array[Float64, 4] = [0, 2, 0, 1]
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    assert_equal(law.from_unit(0), 1.0)
    assert_equal(law.from_unit(0.25), 2.0)
    assert_equal(law.from_unit(0.5), 4.0)
    assert_equal(law.from_unit(0.75), 6.0)
    assert_equal(law.from_unit(1), 8.0)
    knots[1] = -10
    weights[1] = 0
    assert_equal(law.from_unit(0), 1.0)


def test_invalid() raises:
    var knots: Array[Float64, 3] = [0, 1, 2]
    var weights: Array[Float64, 2] = [0, 0]
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))
    weights[1] = 1
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    with assert_raises():
        _ = law.from_unit(nan[.float64]())
    weights[0] = -1
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))
    weights[0] = 1
    knots[1] = 0
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))
    knots[1] = inf[.float64]()
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))


def test_mass_representation_failures() raises:
    var knots: Array[Float64, 3] = [0, 1, 2]
    var tiny: Array[Float64, 2] = [1, 1e-300]
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(tiny))
    tiny[0] = 1e300
    tiny[1] = 1e-300
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(tiny))
    var wrong: Array[Float64, 1] = [1]
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(wrong))


def test_frequency_and_scaling() raises:
    var knots: Array[Float64, 4] = [0, 1, 2, 5]
    var weights: Array[Float64, 3] = [2e300, 0, 1e300]
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    var a = MT19937(20261223)
    var b = a.copy()
    var counts = Array[Int, 5](fill=0)
    for _ in range(65536):
        var value = law.sample(a)
        assert_equal(value, law.sample(b))
        counts[min(4, Int(value))] += 1
    var expected: Array[Float64, 5] = [26214.4, 0, 13107.2, 13107.2, 13107.2]
    for i in range(5):
        assert_true(abs(Float64(counts[i]) - expected[i]) <= 650)
    assert_equal(counts[1], 0)


def test_opposite_scale_masses() raises:
    # Width and density vary reciprocally by 600 orders of magnitude.
    # Both interval masses are near one even though isolated ratios underflow.
    var knots: Array[Float64, 3] = [0, 1e-300, 1e300]
    var density: Array[Float64, 2] = [1e300, 1e-300]
    var law = PiecewiseConstantSampler(Span(knots), Span(density))
    assert_true(abs(law.from_unit(0.25) / 1e-300 - 0.5) < 1e-14)
    assert_true(abs(law.from_unit(0.75) / 1e300 - 0.5) < 1e-14)


def test_single_interval_subnormal_unit() raises:
    var width = ldexp(Float64(1), Int32(1023))
    var knots: Array[Float64, 2] = [0, width]
    var density: Array[Float64, 1] = [1]
    var law = PiecewiseConstantSampler(Span(knots), Span(density))
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(tiny > 0)
    assert_equal(law.from_unit(tiny), ldexp(Float64(1), Int32(-51)))


def test_first_interval_subnormal_mass() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var knots: Array[Float64, 3] = [0, 1, 2]
    var density: Array[Float64, 2] = [4 * tiny, 1]
    var law = PiecewiseConstantSampler(Span(knots), Span(density))
    assert_equal(law.from_unit(tiny), 0.25)


def test_unrepresentable_mass_exponent() raises:
    # Products span 2500 binary exponents, beyond two normal ldexp steps.
    var lo = ldexp(Float64(1), Int32(-625))
    var hi = ldexp(Float64(1), Int32(625))
    var knots: Array[Float64, 3] = [0, lo, hi]
    var weights: Array[Float64, 2] = [lo, hi]
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))


def test_half_subnormal_boundary() raises:
    # With a largest mass of one, the smaller interval's scaled exponent
    # is -1074 in both cases. Rounding decides whether it remains positive.
    var tiny = bitcast[.float64](UInt64(1))
    var weights: Array[Float64, 2] = [tiny, 1]
    var knots: Array[Float64, 3] = [0, 0.5, 1.5]
    with assert_raises():
        _ = PiecewiseConstantSampler(Span(knots), Span(weights))
    knots = [0.0, 0.75, 1.75]
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    assert_equal(law.from_unit(0), 0.0)
    assert_equal(law.from_unit(tiny), 0.75)


def test_upper_endpoint_interpolation() raises:
    var knots: Array[Float64, 2] = [-1e300, 0]
    var weights: Array[Float64, 1] = [1]
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    var last = 1 - ldexp(Float64(1), Int32(-53))
    assert_equal(law.from_unit(last), -(1 - last) * 1e300)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
