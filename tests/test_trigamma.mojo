"""Trigamma from reciprocal-square identities, poles and large limits."""

from std.math import abs, inf, isfinite, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    trigamma,
    trigamma_many,
    SpecialFunctionError,
    PlainSeries,
)


def _near(a: Float64, b: Float64, tol: Float64 = 3e-13) raises:
    assert_true(isfinite(a) and isfinite(b))
    assert_true(abs(a - b) <= tol * (1 + abs(b)), String(a, " vs ", b))


def test_positive_integer_and_half() raises:
    var pi = Float64(3.141592653589793)
    var a = pi * pi / 6
    var b = pi * pi / 2
    for i in range(512):
        _near(trigamma(Float64(i + 1)), a)
        _near(trigamma(Float64(i) + 0.5), b)
        a -= 1 / Float64((i + 1) * (i + 1))
        b -= 4 / Float64((2 * i + 1) * (2 * i + 1))


def test_reflection_and_recurrence() raises:
    var pi = Float64(3.141592653589793)
    for i in range(128):
        var x = Float64(i) + 0.25
        _near(trigamma(1 - x) + trigamma(x), 2 * pi * pi)
        _near(trigamma(-x) + trigamma(1 + x), 2 * pi * pi)
        _near(trigamma(-x) - trigamma(1 - x), 1 / (x * x))
        _near(trigamma(0.25 - x + 0.5) + trigamma(0.25 + x), pi * pi)
    var d = Float64(1) / 4503599627370496
    _near(d * d * trigamma(-1 + d), 1)
    _near(d * d * trigamma(-1 - d), 1)
    _near(trigamma(-4503599627370495.5), pi * pi)
    _near(trigamma(1e300) * Float64(1e300), 1)
    _near(trigamma(Float64.max_finite) * Float64.max_finite, 1)
    _near(trigamma(1e-153) * Float64(1e-306), 1)
    with assert_raises():
        _ = trigamma(-1e-155)


def test_recurrence_across_group_boundaries() raises:
    var eps = Float64(1) / 1125899906842624
    for i in [1, 2, 3, 4, 8]:
        var z = Float64(i)
        var x: List[Float64] = [z - eps, z, z + eps, 0.125]
        var small = trigamma_many[4](x)
        x.append(40)
        x.append(-0.25)
        x.append(1)
        x.append(7.5)
        var mixed = trigamma_many[8](x)
        for j in range(4):
            _near(mixed[j], small[j], 1e-14)
            var t = x[j]
            _near(small[j], trigamma(t + 1) + 1 / (t * t), 1e-14)


def test_groups_and_tails() raises:
    var x: List[Float64] = [0]
    for n in range(34):
        comptime for w in [1, 2, 4, 8]:
            var a = trigamma_many[w](x[1:])
            var b = trigamma_many[w, PlainSeries](x[1:])
            assert_equal(len(a), n)
            assert_equal(len(b), n)
            for i in range(n):
                var want = trigamma(x[1 + i])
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
            _ = trigamma(v)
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
            _ = trigamma_many[w](x)
        except e:
            raised = True
            assert_equal(e, SpecialFunctionError.pole(7))
        assert_true(raised)
        with assert_raises():
            _ = trigamma_many[w](x[8:])
    with assert_raises():
        _ = trigamma(Float64(5e-324))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
