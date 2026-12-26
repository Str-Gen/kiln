"""Shape preservation, weighted harmonic slopes and custom slope policies."""
from std.collections import ImmSpan
from std.math import inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    CubicHermite,
    CubicSlopeRule,
    InterpolationError,
    pchip,
)


def _check(x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]) raises:
    var base = pchip[1](x, y)
    for i in range(len(x)):
        assert_equal(bitcast[.uint64](base.value(x[i])), bitcast[.uint64](y[i]))
        var lo = max(0, i - 1)
        var hi = min(len(x) - 1, i + 1)
        var a = x[lo + 1] - x[lo]
        var b = x[hi] - x[hi - 1]
        var u = (y[lo + 1] - y[lo]) / a
        var v = (y[hi] - y[hi - 1]) / b
        var expected = Float64(0)
        if u * v > 0:
            expected = 3 * (a + b) * u * v / ((a + 2 * b) * v + (2 * a + b) * u)
        assert_true(
            abs(base.derivative(x[i]) - expected) <= 1e-12 * (1 + abs(expected))
        )
    var queries = List[Float64]()
    for i in range(len(x) - 1):
        var prev = y[i]
        for j in range(17):
            var q = x[i] + Float64(j) * (x[i + 1] - x[i]) / 16
            var value = base.value(q)
            var direction = y[i + 1] - y[i]
            assert_true((value - prev) * direction >= -1e-12)
            assert_true(base.derivative(q) * direction >= -1e-12)
            assert_true(value >= min(y[i], y[i + 1]) - 1e-12)
            assert_true(value <= max(y[i], y[i + 1]) + 1e-12)
            queries.append(q)
            prev = value
    var expected_values = base.values_sorted(queries)
    var expected_slopes = base.derivatives_sorted(queries)
    comptime for w in [2, 4, 8]:
        var other = pchip[w](x, y)
        assert_equal(other.values_sorted(queries), expected_values)
        assert_equal(other.derivatives_sorted(queries), expected_slopes)


def test_pchip_shape_knots_and_tails() raises:
    var xs: List[Float64] = [-200.0, 0.0]
    var ys: List[Float64] = [-300.0, -0.0]
    var x = Float64(0)
    for i in range(1, 63):
        x += Float64(1 + (i * 19) % 7) / 8
        xs.append(x)
        ys.append(Float64(((i // 3) * 37) % 13 - 7))
        _check(Span(xs)[1:], Span(ys)[1:])


def test_pchip_explicit_slopes_and_ownership() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0, 4.0]
    var y: List[Float64] = [-1.0, 0.0, 1.0, 3.0]
    var a = pchip(x, y, left_slope=4.0, right_slope=-1.25)
    var b = a.copy()
    x.clear()
    y.clear()
    assert_equal(a.derivative(0.0), 4.0)
    assert_equal(b.derivative(4.0), -1.25)
    assert_equal(b.value(1.5), 0.5)
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = a.value(-0.25)


def test_pchip_range_scaling() raises:
    var x: List[Float64] = [-1e308, 0.0, 1e308]
    var y: List[Float64] = [-1e308, 0.0, 1e308]
    var a = pchip(x, y)
    assert_equal(a.derivative(0.0), 1.0)
    assert_equal(a.value(0.0), 0.0)
    var z: List[Float64] = [0.0, 1.0, 2.0]
    var small: List[Float64] = [0.0, 1e-310, 2e-310]
    assert_equal(pchip(z, small).derivative(1.0), 1e-310)
    var wide: List[Float64] = [-1.6e308, 1.6e308]
    var knots: List[Float64] = [-1.0, 1.0]
    assert_equal(pchip(knots, wide).derivative(1.0), 1.6e308)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = pchip(x, small)


def test_pchip_checked_inputs() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0]
    var y: List[Float64] = [0.0, 3.0, 2.0]
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = pchip(x, Span(y)[:2])
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = pchip(Span(x)[:1], Span(y)[:1])
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = pchip(x, y, right_slope=inf[.float64]())
    y[1] = nan[.float64]()
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = pchip(x, y)
    x[2] = x[1]
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = pchip(x, y)


@fieldwise_init
struct Custom(CubicSlopeRule):
    var mode: Int

    def slopes(
        self, xs: ImmSpan[Float64, _], ys: ImmSpan[Float64, _]
    ) raises InterpolationError -> List[Float64]:
        if self.mode == 1:
            return List[Float64]()
        if self.mode == 2:
            return List[Float64](length=len(xs), fill=nan[.float64]())
        if self.mode == 3:
            raise InterpolationError.ill_conditioned
        var result = List[Float64]()
        for i in range(len(xs)):
            result.append(2 * xs[i])
        return result^


def test_cubic_user_slope_rule() raises:
    var x: List[Float64] = [-1.0, 0.0, 1.0, 2.0]
    var y: List[Float64] = [1.0, 0.0, 1.0, 4.0]
    var c = CubicHermite(x, y, rule=Custom(0))
    assert_equal(c.value(0.5), 0.25)
    assert_equal(c.derivative(-0.5), -1.0)
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = CubicHermite(x, y, rule=Custom(1))
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = CubicHermite(x, y, rule=Custom(2))
    with assert_raises(error=InterpolationError.ill_conditioned):
        _ = CubicHermite(x, y, rule=Custom(3))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
