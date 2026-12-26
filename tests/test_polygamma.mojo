"""Higher derivatives against direct reciprocal-power series."""

from std.math import abs, inf, isfinite, ldexp, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    polygamma,
    polygamma_many,
    digamma,
    trigamma,
    SpecialFunctionError,
    PlainSeries,
)


def _near(a: Float64, b: Float64, tol: Float64 = 3e-13) raises:
    assert_true(isfinite(a) and isfinite(b))
    assert_true(abs(a - b) <= tol * (1 + abs(b)), String(a, " vs ", b))


def _power[m: Int](x: Float64) -> Float64:
    var r = Float64(1)
    comptime for i in range(m):
        r *= x
    return r


def _direct[m: Int](x: Float64) -> Float64:
    # Approximate the omitted tail by a midpoint integral.
    var value = 1 / (_power[m](x + 8191.5) * Float64(m))
    for j in range(8191, -1, -1):
        value += 1 / _power[m + 1](x + Float64(j))
    comptime for i in range(1, m + 1):
        value *= Float64(i)
    return value if m % 2 else -value


def test_all_orders() raises:
    comptime for m in range(2, 17):
        for x in [
            Float64(0.125),
            Float64(0.5),
            Float64(1),
            Float64(2.5),
            Float64(17),
            Float64(32),
        ]:
            var y = _direct[m](x)
            _near(polygamma[m](x) / y, 1, 1e-12)
            _near(polygamma[m, PlainSeries](x) / y, 1, 1e-12)
        var x: List[Float64] = [0.5, 1, 3.5, 16, 128]
        var values = polygamma_many[m, 4](x)
        for i in range(len(x)):
            _near(values[i], polygamma[m](x[i]))
        var factor = Float64(1)
        comptime for k in range(1, m + 1):
            factor *= Float64(-k)
        for i in range(1, 13):
            var x = Float64(i) + 0.25
            var a = polygamma[m](-x)
            var b = polygamma[m](1 - x)
            _near(a, b - factor / _power[m + 1](-x), 1e-12)
            var h = polygamma[m](0.5 - Float64(i))
            var p = polygamma[m](0.5 + Float64(i))
            comptime if m % 2:
                _near(h + p, 2 * polygamma[m](0.5))
            else:
                _near(h / p, 1)


def test_landmarks_and_range() raises:
    var pi = Float64(3.141592653589793)
    _near(polygamma[2](1), -2.4041138063191885708)
    _near(polygamma[3](1), _power[4](pi) / 15)
    _near(polygamma[3](0.5), _power[4](pi))
    _near(polygamma[5](1), 8 * _power[6](pi) / 63)
    for x in [Float64(-0.75), Float64(0.5), Float64(2), Float64(1000)]:
        _near(polygamma[0](x), digamma(x))
        _near(polygamma[1](x), trigamma(x))
    _near(polygamma[2](1e150) * Float64(1e300), -1)
    _near(polygamma[2](1e-100) / Float64(1e300), -2)
    _near(polygamma[3](-1e-70) / Float64(1e280), 6)
    assert_equal(polygamma[16](1e100), 0)
    with assert_raises():
        _ = polygamma[16](1e-20)


def test_pole_overflow_boundaries() raises:
    # First positive Float64 with m!/x^(m+1) below the midpoint
    # 2^1024 - 2^970. Each pair can be checked with integers by
    # clearing the denominator of the exactly dyadic input.
    var first: List[Float64] = [
        5.56268464626801e-309,
        7.458340731200208e-155,
        2.232397248598194e-103,
        1.351633423649212e-77,
        4.2179277503577575e-62,
        9.348550556514883e-52,
        2.35397810754049e-44,
        8.530301316690669e-39,
        1.8247381479613791e-34,
        5.376563102397627e-31,
        3.742709623781821e-28,
        8.821383030332196e-26,
        9.032688450421093e-24,
        4.801727196771808e-22,
        1.510240755991188e-20,
        3.0999986392532013e-19,
        4.476468485632404e-18,
    ]
    comptime for m in range(17):
        var x = first[m]
        var smaller = bitcast[.float64](bitcast[.uint64](x) - 1)
        for sign in [Float64(-1), Float64(1)]:
            var y = polygamma[m](sign * x)
            assert_true(isfinite(y) and abs(y) > 1.7976931348623e308)
            assert_equal(y > 0, sign < 0 or m % 2 == 1)
            var v: List[Float64] = [sign * x, 3, sign * smaller, 0]
            var failed = False
            try:
                _ = polygamma_many[m, 4](v)
            except e:
                failed = True
                assert_equal(e, SpecialFunctionError.overflow(2))
            assert_true(failed)


def test_subnormal_tail_scaling() raises:
    # At z=2^e the leading term is (-1)^(m+1)*(m-1)!*2^(-em).
    # All following terms here are below half a minimum subnormal.
    var tiny = Float64(5e-324)
    assert_equal(polygamma[2](ldexp(Float64(1), Int32(532))), -1024 * tiny)
    assert_equal(polygamma[3](ldexp(Float64(1), Int32(355))), 1024 * tiny)
    assert_equal(polygamma[7](ldexp(Float64(1), Int32(153))), 5760 * tiny)
    assert_equal(polygamma[10](ldexp(Float64(1), Int32(108))), -5670 * tiny)
    var z = ldexp(Float64(1), Int32(69))
    var x: List[Float64] = [z, 1, -0.5, 1e100, z]
    comptime for w in [1, 2, 4, 8]:
        var p = polygamma_many[16, w](x)
        assert_equal(p[0], -1218 * tiny)
        assert_equal(p[3], 0)
        assert_equal(p[4], -1218 * tiny)


def test_groups_and_tails() raises:
    var x: List[Float64] = [0]
    for n in range(34):
        comptime for w in [1, 2, 4, 8]:
            var a = polygamma_many[4, w](x[1:])
            var b = polygamma_many[4, w, PlainSeries](x[1:])
            assert_equal(len(a), n)
            assert_equal(len(b), n)
            for i in range(n):
                var want = polygamma[4](x[1 + i])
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
            _ = polygamma[3](v)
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
            _ = polygamma_many[3, w](x)
        except e:
            raised = True
            assert_equal(e, SpecialFunctionError.pole(7))
        assert_true(raised)
        with assert_raises():
            _ = polygamma_many[3, w](x[8:])
    with assert_raises():
        _ = polygamma[3](Float64(5e-324))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
