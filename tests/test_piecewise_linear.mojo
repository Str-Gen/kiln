"""Inverse transforms, support, representability and seeded sampling."""

from std.math import inf, isfinite, ldexp, nan, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    MT19937,
    PiecewiseConstantSampler,
    PiecewiseLinearSampler,
    RandomWordEngine,
    TriangleSampler,
)


struct _Midpoint(RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 53) - 1
    var calls: Int

    def __init__(out self):
        self.calls = 0

    def next_word(mut self) -> UInt64:
        self.calls += 1
        return UInt64(1) << 52


def test_single_interval_laws() raises:
    var knots: Array[Float64, 2] = [0, 1]
    for i in range(6):
        for j in range(6):
            if i + j == 0:
                continue
            var a = Float64(i)
            var b = Float64(j)
            var weights = [a, b]
            var law = PiecewiseLinearSampler(Span(knots), Span(weights))
            assert_equal(law.from_unit(0), 0.0)
            assert_equal(law.from_unit(1), 1.0)
            var prev = Float64(0)
            for k in range(1, 257):
                var u = Float64(k) / 256
                var x = law.from_unit(u)
                assert_true(prev <= x <= 1)
                # Independent integral of the line from 0 to x.
                var cdf = (2 * a * x + (b - a) * x * x) / (a + b)
                assert_true(abs(cdf - u) < 1e-14)
                prev = x


def test_multiple_intervals_and_ownership() raises:
    var knots: Array[Float64, 6] = [-10, -3, -1, 2, 4, 17]
    var rates: Array[Float64, 6] = [0, 0, 2, 1, 0, 0]
    var law = PiecewiseLinearSampler(Span(knots), Span(rates))
    var saved = law.copy()
    knots[2] = 100
    rates[2] = 100
    assert_equal(law.from_unit(0), -3.0)
    assert_equal(law.from_unit(1), 4.0)
    for i in range(1001):
        var u = Float64(i) / 1000
        var x = law.from_unit(u)
        assert_equal(saved.from_unit(u), x)
        # Trapezoids on [-3,-1], [-1,2], [2,4] have areas 2, 4.5, 1.
        var integral: Float64
        if x < -1:
            integral = (x + 3) * (x + 3) / 2
        elif x < 2:
            integral = 2 + (x + 1) * (2 - (x + 1) / 6)
        else:
            integral = 7.5 - (4 - x) * (4 - x) / 4
        assert_true(abs(integral / 7.5 - u) < 1e-14)


def test_zero_mass_boundary_and_injected_engine() raises:
    var knots: Array[Float64, 5] = [0, 1, 2, 3, 4]
    var weights: Array[Float64, 5] = [1, 0, 0, 0, 1]
    var gap = PiecewiseLinearSampler(Span(knots), Span(weights))
    assert_true(gap.from_unit(0.49) < 1)
    assert_equal(gap.from_unit(0.5), 3.0)
    assert_true(gap.from_unit(0.51) > 3)
    var engine = _Midpoint()
    assert_equal(gap.sample(engine), 3.0)
    assert_equal(engine.calls, 1)


def test_numerical_limits() raises:
    var knots: Array[Float64, 2] = [0, 1e300]
    var weights: Array[Float64, 2] = [1e300, 0]
    var falling = PiecewiseLinearSampler(Span(knots), Span(weights))
    assert_true(abs(falling.from_unit(1e-300) - 0.5) < 1e-14)
    var tiny = bitcast[.float64](UInt64(1))
    assert_equal(falling.from_unit(tiny), (tiny * knots[1]) / 2)
    weights = [0.0, 1e-300]
    var rising = PiecewiseLinearSampler(Span(knots), Span(weights))
    assert_true(abs(rising.from_unit(1e-300) / 1e150 - 1) < 1e-14)
    assert_equal(rising.from_unit(tiny), sqrt(tiny) * knots[1])
    # Squaring 1.5 times sqrt(tiny) directly rounds 2.25 units to two.
    weights = [1.5 * sqrt(tiny), 1.0]
    var shallow = PiecewiseLinearSampler(Span(knots), Span(weights))
    var expected = (sqrt(tiny) * knots[1]) / (1.5 + sqrt(Float64(3.25)))
    assert_true(abs(shallow.from_unit(tiny) / expected - 1) < 1e-14)
    knots = [-1e300, 0.0]
    weights = [0.0, 1e-300]
    var last = 1 - ldexp(Float64(1), Int32(-53))
    var near_right = PiecewiseLinearSampler(Span(knots), Span(weights))
    assert_true(
        abs(near_right.from_unit(last) / ((1 - last) * knots[0]) - 0.5) < 1e-14
    )
    weights = [1e308, 1e308]
    var equal = PiecewiseLinearSampler(Span(knots), Span(weights))
    var flat_weights: Array[Float64, 1] = [1e308]
    var flat = PiecewiseConstantSampler(Span(knots), Span(flat_weights))
    for k in range(65):
        var u = Float64(k) / 64
        assert_equal(equal.from_unit(u), flat.from_unit(u))


def test_opposite_densities_and_scales() raises:
    var knots: Array[Float64, 3] = [0, 1e-300, 1e300]
    var weights: Array[Float64, 3] = [1e300, 0, 1e-300]
    var law = PiecewiseLinearSampler(Span(knots), Span(weights))
    assert_true(
        abs(law.from_unit(0.25) / knots[1] - (1 - sqrt(Float64(0.5)))) < 1e-14
    )
    assert_true(
        abs(law.from_unit(0.75) / knots[2] - sqrt(Float64(0.5))) < 1e-14
    )
    var lo = ldexp(Float64(1), Int32(-625))
    var hi = ldexp(Float64(1), Int32(625))
    knots = [0.0, lo, hi]
    weights = [lo, 0.0, hi]
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(knots), Span(weights))
    knots = [0.0, 1.0, 2.0]
    weights = [1.0, 0.0, 1e-300]
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(knots), Span(weights))


def test_invalid_parameters_and_units() raises:
    var knots: Array[Float64, 3] = [0, 1, 2]
    var weights: Array[Float64, 3] = [0, 0, 0]
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(knots), Span(weights))
    var short: Array[Float64, 1] = [1]
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(short), Span(short))
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(knots), Span(short))
    weights[1] = 1
    var law = PiecewiseLinearSampler(Span(knots), Span(weights))
    for invalid in [
        Float64(-1),
        Float64(1.5),
        nan[.float64](),
        inf[.float64](),
    ]:
        with assert_raises():
            _ = law.from_unit(invalid)
    for bad in [Float64(-1), nan[.float64](), inf[.float64]()]:
        weights[0] = bad
        with assert_raises():
            _ = PiecewiseLinearSampler(Span(knots), Span(weights))
    weights[0] = 0
    for bad in [Float64(0), Float64(-1), nan[.float64](), inf[.float64]()]:
        knots[1] = bad
        with assert_raises():
            _ = PiecewiseLinearSampler(Span(knots), Span(weights))
    knots = [-1e308, 1e308, 1.1e308]
    with assert_raises():
        _ = PiecewiseLinearSampler(Span(knots), Span(weights))


def test_seeded_triangle() raises:
    var knots: Array[Float64, 3] = [0, 1, 2]
    var weights: Array[Float64, 3] = [0, 1e300, 0]
    var law = PiecewiseLinearSampler(Span(knots), Span(weights))
    var triangle = TriangleSampler(0, 1, 2)
    var engine = MT19937(20261223)
    var duplicate = engine.copy()
    var same_units = engine.copy()
    var counts = Array[Int, 4](fill=0)
    for _ in range(65536):
        var value = law.sample(engine)
        assert_true(isfinite(value) and 0 <= value <= 2)
        assert_equal(value, law.sample(duplicate))
        assert_true(abs(value - triangle.sample(same_units)) < 1e-14)
        counts[min(3, Int(value * 2))] += 1
    var expected: Array[Int, 4] = [8192, 24576, 24576, 8192]
    for i in range(4):
        assert_true(abs(counts[i] - expected[i]) <= 650)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
