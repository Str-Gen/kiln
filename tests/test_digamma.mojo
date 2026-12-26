"""Digamma harmonic sums, reflection and custom recurrence policy."""

from std.math import abs, inf, isfinite, log, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    digamma,
    digamma_many,
    SpecialFunctionError,
    PlainSeries,
    SeriesAccumulator,
)


def _near(a: Float64, b: Float64, tol: Float64 = 3e-13) raises:
    assert_true(isfinite(a) and isfinite(b))
    assert_true(abs(a - b) <= tol * (1 + abs(b)), String(a, " vs ", b))


def test_positive_integer_and_half() raises:
    var harmonic = Float64(0)
    var odd = Float64(0)
    var gamma = Float64(0.5772156649015328606065)
    for i in range(512):
        _near(digamma(Float64(i + 1)), harmonic - gamma)
        _near(digamma(Float64(i) + 0.5), odd - gamma - 2 * log(Float64(2)))
        harmonic += 1 / Float64(i + 1)
        odd += 2 / Float64(2 * i + 1)


def test_reflection_and_recurrence() raises:
    var pi = Float64(3.141592653589793)
    for i in range(128):
        var x = Float64(i) + 0.25
        _near(digamma(1 - x) - digamma(x), pi)
        _near(digamma(-x) - digamma(1 + x), pi)
        _near(digamma(-x + 1) - digamma(-x), -1 / x)
        _near(digamma(-x - 0.25), digamma(1 + x + 0.25))
    _near(digamma(1.4616321449683623), 0, 1e-15)
    var d = Float64(1) / 4503599627370496
    _near(d * digamma(-1 + d), -1)
    _near(d * digamma(-1 - d), 1)
    _near(digamma(-4503599627370495.5), log(Float64(4503599627370496)))
    _near(digamma(Float64.max_finite), log(Float64.max_finite))


struct TwoSum(SeriesAccumulator):
    @staticmethod
    def add[
        width: Int
    ](
        total: SIMD[.float64, width],
        carry: SIMD[.float64, width],
        x: SIMD[.float64, width],
    ) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
        var sum = total + x
        var b = sum - total
        return sum, carry + ((total - (sum - b)) + (x - b))


def test_external_policy() raises:
    var x: List[Float64] = [0.75, 1, 1.25, 12.5, 1e10]
    var v = digamma_many[4, TwoSum](x)
    for i in range(len(x)):
        _near(v[i], digamma(x[i]))
        _near(digamma[TwoSum](x[i]), digamma(x[i]))


def test_recurrence_across_group_boundaries() raises:
    var eps = Float64(1) / 1125899906842624
    for i in [1, 2, 3, 4, 8]:
        var z = Float64(i)
        var x: List[Float64] = [z - eps, z, z + eps, 0.125]
        var small = digamma_many[4](x)
        x.append(40)
        x.append(-0.25)
        x.append(1)
        x.append(7.5)
        var mixed = digamma_many[8](x)
        for j in range(4):
            _near(mixed[j], small[j], 1e-14)
            var t = x[j]
            _near(small[j], digamma(t + 1) - 1 / t, 1e-14)


def test_groups_and_tails() raises:
    var x: List[Float64] = [0]
    for n in range(34):
        comptime for w in [1, 2, 4, 8]:
            var a = digamma_many[w](x[1:])
            var b = digamma_many[w, PlainSeries](x[1:])
            assert_equal(len(a), n)
            assert_equal(len(b), n)
            for i in range(n):
                var want = digamma(x[1 + i])
                _near(a[i], want)
                _near(b[i], want)
        x.append(Float64(8 * n + 1) * Float64(1 if n % 2 else -1) / 8)


def test_invalid_and_indexed_errors() raises:
    for v in [
        Float64(0),
        Float64(-0.0),
        Float64(-1),
        Float64(-1e200),
        inf[.float64](),
        -inf[.float64](),
        nan[.float64](),
    ]:
        with assert_raises():
            _ = digamma(v)
    var x: List[Float64] = [
        1,
        2,
        -0.5,
        4,
        0.5,
        1.25,
        2.25,
        0,
        inf[.float64](),
        -3,
    ]
    comptime for w in [1, 2, 4, 8]:
        var raised = False
        try:
            _ = digamma_many[w](x)
        except e:
            raised = True
            assert_equal(e, SpecialFunctionError.pole(7))
        assert_true(raised)
        with assert_raises():
            _ = digamma_many[w](x[8:])
    with assert_raises():
        _ = digamma(Float64(5e-324))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
