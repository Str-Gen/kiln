"""Inverse error functions, symmetry, extreme probabilities and typed errors."""

from std.math import (
    abs,
    erf,
    erfc,
    inf,
    isfinite,
    ldexp,
    nan,
    nextafter,
    pi,
    sqrt,
)
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    erf_inv,
    erfc_inv,
    erf_inv_many,
    erfc_inv_many,
    gamma_q_inv,
    SpecialFunctionError,
)


def _relative(value: Float64, expected: Float64, tol: Float64 = 2e-14) raises:
    assert_true(
        isfinite(value)
        and abs(value - expected) <= tol * abs(expected) + Float64(5e-324),
        String(value, " versus ", expected),
    )


def test_endpoints_and_sign() raises:
    var high = inf[.float64]()
    assert_equal(erf_inv(1), high)
    assert_equal(erf_inv(-1), -high)
    assert_equal(erfc_inv(0), high)
    assert_equal(erfc_inv(2), -high)
    assert_equal(erfc_inv(1), 0.0)
    assert_equal(
        bitcast[.uint64](erf_inv(-0.0)), bitcast[.uint64](Float64(-0.0))
    )
    for i in [1, 2, 10, 40, 52, 53, 60, 256, 512, 1022]:
        var x = ldexp(Float64(1), -Int32(i))
        _relative(erf_inv(-x), -erf_inv(x))
        if i >= 40:
            _relative(erf_inv(x), x * (0.5 * sqrt(Float64(pi))))
    assert_equal(erf_inv(Float64(5e-324)), Float64(5e-324))


def test_pin_and_order() raises:
    var previous = Float64(0)
    for i in range(1, 1024):
        var x = Float64(i) / 1024
        var y = erf_inv(x)
        assert_true(y > previous)
        _relative(erf(y), x)
        _relative(erfc_inv(1 - x), y)
        _relative(erfc_inv(1 + x), -y)
        _relative(erfc(erfc_inv(x)), x)
        previous = y
    for i in range(4, 54):
        var z = 1 - ldexp(Float64(1), -Int32(i))
        _relative(erf_inv(z), erfc_inv(1 - z))
        _relative(erfc_inv(1 - z), sqrt(gamma_q_inv(0.5, 1 - z)), 3e-13)


def test_tiny_complement() raises:
    var previous = Float64(0)
    for i in range(1, 1023, 7):
        var x = ldexp(Float64(1), -Int32(i))
        var y = erfc_inv(x)
        assert_true(y > previous)
        previous = y
        _relative(y, sqrt(gamma_q_inv(0.5, x)), 2e-13)
        if i <= 990:
            _relative(erfc(y), x, 6e-13)
    for x in [
        Float64(5e-324),
        Float64(2.2250738585072014e-308),
        Float64(1e-315),
    ]:
        _relative(erfc_inv(x), sqrt(gamma_q_inv(0.5, x)), 2e-13)


def test_subspans() raises:
    var a: List[Float64] = [2]
    var b: List[Float64] = [-1]
    for i in range(31):
        comptime for w in [1, 2, 4, 8]:
            var y = erf_inv_many[w](a[1:])
            var z = erfc_inv_many[w](b[1:])
            assert_equal(len(y), i)
            assert_equal(len(z), i)
            for j in range(i):
                _relative(y[j], erf_inv(a[j + 1]))
                _relative(z[j], erfc_inv(b[j + 1]))
        a.append(Float64(3 * i % 31 - 15) / 16)
        b.append(
            Float64(7 * i % 31 + 1)
            / 16 if i
            % 2 else ldexp(Float64(1), -Int32(29 * i))
        )
    var ends: List[Float64] = [-1, 0, 1]
    assert_equal(erf_inv_many[4](ends)[0], -inf[.float64]())


def test_error_index() raises:
    for x in [
        Float64(-1.001),
        Float64(1.001),
        inf[.float64](),
        nan[.float64](),
    ]:
        with assert_raises():
            _ = erf_inv(x)
    for x in [
        Float64(-1e-300),
        Float64(2.001),
        inf[.float64](),
        nan[.float64](),
    ]:
        with assert_raises():
            _ = erfc_inv(x)
    var a: List[Float64] = [0, 0.5, 1, 1.5, 0, 0, nan[.float64](), -1]
    var caught = 0
    try:
        _ = erf_inv_many[8](a)
    except e:
        assert_equal(e, SpecialFunctionError.domain(3))
        caught += 1
    try:
        _ = erfc_inv_many[4](a)
    except e:
        assert_equal(e, SpecialFunctionError.nonfinite_argument(6))
        caught += 1
    assert_equal(caught, 2)


def test_central_series_switches() raises:
    for x in [Float64(1e-8), Float64(0.5)]:
        var a = nextafter(x, Float64(0))
        var b = nextafter(x, Float64(1))
        var p: List[Float64] = [a, x, b, -a, -x, -b, 0.125, 5e-324, 0.5]
        comptime for w in [1, 2, 4, 8]:
            var y = erf_inv_many[w](p)
            for i in range(len(p)):
                _relative(erf(y[i]), p[i], 9e-16)
                _relative(y[i], erf_inv(p[i]), 9e-16)
            assert_true(y[0] <= y[1] and y[1] <= y[2])
    for i in range(1, 4097):
        var p = Float64(i) / 8192
        _relative(erf(erf_inv(p)), p, 9e-16)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
