"""Real exponential integrals checked by quadrature and recurrences."""

from std.math import abs, exp, inf, isfinite, log, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    expint_ei,
    expint_n,
    expint_ei_many,
    expint_n_many,
    exp_sinh,
    SpecialFunctionError,
)


def _near(x: Float64, y: Float64, tol: Float64 = 2e-14) raises:
    assert_true(
        isfinite(x) and abs(x - y) <= abs(y) * tol + Float64(1e-323),
        String(x, " vs ", y),
    )


def test_principal_value() raises:
    # Ei(x) = gamma + log(|x|) + sum x^k/(k*k!). Evaluate
    # at 90 decimal digits, then round the sum once.
    _near(expint_ei(0.25), -0.5425432646619137)
    _near(expint_ei(1), 1.8951178163559368)
    _near(expint_ei(4), 19.63087447005622)
    _near(expint_ei(40), 6039718263611242)
    _near(expint_ei(710), 3.1509156882062014e305)
    _near(expint_ei(-1), -0.21938393439552027)
    var zero = Float64(0.3725074107813666)
    _near(expint_ei(zero), -5.1196989365556847e-17)
    assert_true(expint_ei(nextafter(zero, Float64(1))) > 0)
    _near(expint_ei(5e-324), log(Float64(5e-324)) + 0.57721566490153286)
    _near(expint_ei(-5e-324), expint_ei(5e-324))


def test_nonnegative_orders() raises:
    assert_equal(expint_n[2](0), Float64(1))
    _near(expint_n[32](-0.0), Float64(1) / 31)
    _near(expint_n[4294967295](0), Float64(1) / 4294967294)
    # First order using only the fraction, then its shortest
    # specialization. High precision recurrence at x=2^-40 and x=1.
    _near(expint_n[33](5e-324), Float64(1) / 32)
    _near(expint_n[33](9.094947017729282e-13), 0.031249999999970662)
    _near(expint_n[4294967295](1), 8.565360709491557e-11)
    for x in [
        Float64(0.003),
        Float64(0.25),
        Float64(1),
        Float64(3),
        Float64(8),
    ]:
        comptime for n in [0, 1, 2, 8, 33, 127]:

            def integrand(t: Float64) {x} -> Float64:
                return exp(-x * t - Float64(n) * log(t))

            var value = exp_sinh(integrand, 1, absolute_tolerance=1e-18).value
            _near(expint_n[n](x), value, 1e-12)


def test_adjacent_integrals() raises:
    for i in range(1, 1024):
        var x = Float64(i) / 64
        var f = exp(-x)
        _near(x * expint_n[0](x), f)
        _near(-expint_n[1](x), expint_ei(-x))
        comptime for k in [1, 2, 7, 31, 32, 63]:
            var a = expint_n[k](x)
            var b = expint_n[k + 1](x)
            assert_true(a > b and b > 0)
            _near(x * a + Float64(k) * b, f)


def test_exponent_endpoints() raises:
    var stop = Float64(716.3554905424518)
    _near(expint_ei(nextafter(stop, Float64(0))), 1.7976931348621503e308)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = expint_ei(stop)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = expint_n[0](5e-324)
    assert_equal(
        bitcast[.uint64, 1](expint_ei(-Float64.max_finite)), UInt64(1) << 63
    )
    assert_equal(expint_n[1](Float64.max_finite), Float64(0))
    assert_true(expint_n[1](737) > 0)
    assert_equal(expint_n[1](739), Float64(0))
    var x = Float64(1e-300)
    _near(expint_n[0](x), 1e300)
    _near(expint_n[1](x), -log(x) - 0.57721566490153286)
    _near(expint_n[2](x), 1)


def test_subspans() raises:
    var x: List[Float64] = [
        0,
        0.001,
        0.25,
        1,
        0.3725074107813666,
        0.5,
        2,
        8,
        710,
        5e-324,
        25,
        40,
        150,
    ]
    comptime for w in [1, 2, 4, 8]:
        for end in range(1, len(x) + 1):
            var a = expint_ei_many[w](x[1:end])
            var b = expint_n_many[1, w](x[1:end])
            var c = expint_n_many[37, w](x[1:end])
            assert_equal(len(a), end - 1)
            assert_equal(len(b), end - 1)
            assert_equal(len(c), end - 1)
            for i in range(len(a)):
                _near(a[i], expint_ei(x[i + 1]))
                _near(b[i], expint_n[1](x[i + 1]))
                _near(c[i], expint_n[37](x[i + 1]))
        var signed: List[Float64] = [-1, -1e-200, 1, 2, 40, -2, -3, 27, -710]
        var y = expint_ei_many[w](signed)
        for i in range(len(y)):
            _near(y[i], expint_ei(signed[i]))


def test_first_failure() raises:
    var x: List[Float64] = [
        1,
        2,
        3,
        5e-324,
        -0.0,
        -0.25,
        inf[.float64](),
        nan[.float64](),
    ]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.overflow(3)):
            _ = expint_n_many[0, w](x)
        with assert_raises(error=SpecialFunctionError.pole(4)):
            _ = expint_n_many[1, w](x)
        with assert_raises(error=SpecialFunctionError.domain(5)):
            _ = expint_n_many[2, w](x)
        with assert_raises(error=SpecialFunctionError.pole(4)):
            _ = expint_ei_many[w](x)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(1)):
            _ = expint_ei_many[w](x[5:])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = expint_n[1](-inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
