"""Zeta values via finite sums, Bernoulli fractions and reflection."""

from std.math import abs, exp, inf, isfinite, log, nan, nextafter, pi, sin
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    riemann_zeta,
    riemann_zeta_many,
    SeriesAccumulator,
    PlainSeries,
    CompensatedSeries,
    SpecialFunctionError,
)


def _near(y: Float64, z: Float64, tol: Float64 = 3e-14) raises:
    assert_true(
        isfinite(y) and abs(y - z) <= abs(z) * tol, String(y, " vs ", z)
    )


def test_values() raises:
    var p = Float64(pi)
    _near(riemann_zeta(2), p * p / 6)
    _near(riemann_zeta(4), p * p * p * p / 90)
    _near(riemann_zeta(3), 1.2020569031595942854)
    _near(riemann_zeta(0.5), -1.4603545088095868129)
    _near(riemann_zeta(-0.5), -0.207886224977354566)
    _near(riemann_zeta(-1), Float64(-1) / 12)
    _near(riemann_zeta(-3), Float64(1) / 120)
    _near(riemann_zeta(-5), Float64(-1) / 252)
    _near(riemann_zeta(-11), Float64(691) / 32760)
    _near(riemann_zeta(-17), Float64(-43867) / 14364)
    assert_equal(riemann_zeta(-0.0), Float64(-0.5))
    assert_equal(riemann_zeta(5e-324), Float64(-0.5))
    assert_equal(riemann_zeta(-5e-324), Float64(-0.5))
    assert_equal(riemann_zeta(Float64.max_finite), Float64(1))
    assert_equal(riemann_zeta(54), Float64(1))
    assert_true(riemann_zeta(53) > 1)


def test_pole_and_trivial_zeros() raises:
    for s in [
        nextafter(Float64(1), Float64(0)),
        nextafter(Float64(1), Float64(2)),
    ]:
        _near(riemann_zeta(s) * (s - 1), 1, 5e-16)
    for k in range(1, 151):
        assert_equal(riemann_zeta(-2 * Float64(k)), Float64(0))
    assert_equal(riemann_zeta(-Float64.max_finite), Float64(0))
    for k in range(1, 130):
        var x = -2 * Float64(k)
        var a = riemann_zeta(nextafter(x, x - 1))
        var b = riemann_zeta(nextafter(x, x + 1))
        assert_true((a > 0) == (k % 2 == 1))
        assert_true((b < 0) == (k % 2 == 1))
    assert_true(riemann_zeta(-259) > 0)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = riemann_zeta(-261)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = riemann_zeta(-1e9 - 1)


def test_reflected_thresholds() raises:
    # Adjacent doubles straddling overflow on two lobes. Compare
    # against the reflection formula with extra precision in log Gamma.
    var negative = Float64(-260.1697555144036)
    var positive = Float64(-262.00018214323467)
    _near(riemann_zeta(negative), -1.7976931348614563e308, 8e-13)
    _near(riemann_zeta(positive), 1.7976931344383954e308, 8e-13)
    var xs: List[Float64] = [negative, positive, -2, 1.5, 0]
    for s in [negative, positive]:
        xs[4] = nextafter(s, Float64(-300))
        with assert_raises(error=SpecialFunctionError.overflow(0)):
            _ = riemann_zeta(xs[4])
        comptime for w in [1, 2, 4, 8]:
            with assert_raises(error=SpecialFunctionError.overflow(4)):
                _ = riemann_zeta_many[w](xs)


def test_independent_series() raises:
    # For s>=6 the remainder beyond 1024 is bounded by
    # 1024^(1-s)/(s-1). Sum small terms first.
    for i in range(64):
        var s = 6 + Float64(i) / 8
        var sum = Float64(0)
        for k in range(1024, 0, -1):
            sum += exp(-s * log(Float64(k)))
        _near(riemann_zeta(s), sum, 2e-15)
    for k in range(1, 1024):
        var s = Float64(k) / 64 + 1
        assert_true(riemann_zeta(s) > riemann_zeta(s + 0.001))


def test_half_integers_by_gamma_recurrence() raises:
    # For x=1/2-k, Gamma(1-x)=Gamma(1/2+k). Update
    # Gamma(1-x)/(2*pi)^(1-x) from sqrt(pi) at k=0.
    var p = Float64(pi)
    var scale = Float64(0.7071067811865475244)
    for i in range(1, 240):
        var s = 0.5 - Float64(i)
        scale *= (-s) / (2 * p)
        var wave = sin(p * (0.5 - Float64(i % 4)) / 2)
        _near(riemann_zeta(s), 2 * wave * scale * riemann_zeta(1 - s), 8e-13)


struct _TwoSum(SeriesAccumulator):
    @staticmethod
    def add[
        w: Int
    ](
        total: SIMD[.float64, w], carry: SIMD[.float64, w], x: SIMD[.float64, w]
    ) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        var s = total + x
        var v = s - total
        return s, carry + ((total - (s - v)) + (x - v))


def _lanes[P: SeriesAccumulator]() raises:
    var x: List[Float64] = [
        1,
        -1.25,
        2,
        0.85,
        -3,
        1e-150,
        -259,
        0.25,
        1.015625,
        1.001,
        -1e300,
        98,
        -2,
        0,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(1, len(x) + 1):
            var y = riemann_zeta_many[w, P](x[1:n])
            assert_equal(len(y), n - 1)
            for i in range(len(y)):
                _near(y[i], riemann_zeta[P](x[1 + i]))
                _near(y[i], riemann_zeta(x[1 + i]))


def test_policies_and_spans() raises:
    _lanes[PlainSeries]()
    _lanes[CompensatedSeries]()
    _lanes[_TwoSum]()


def test_error_priority() raises:
    var x: List[Float64] = [2, 0, -1, 0.25, -3, -5, -261, 1, nan[.float64]()]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.overflow(6)):
            _ = riemann_zeta_many[w](x)
        with assert_raises(error=SpecialFunctionError.pole(0)):
            _ = riemann_zeta_many[w](x[7:])
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = riemann_zeta_many[w](x[8:])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = riemann_zeta(-inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
