"""Rodrigues expansion, phases, endpoint behavior and orthogonality."""
from std.math import abs, inf, nan, nextafter, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    legendre_p,
    legendre_p_many,
    gauss_legendre,
    SpecialFunctionError,
)
from orthogonal_model import factorial, near, power


def _rodrigues(n: Int, order: Int, x: Float64) -> Float64:
    var m = abs(order)
    var total = Float64(0)
    for j in range((n - m) // 2 + 1):
        var c = factorial(2 * (n - j)) / (
            factorial(j) * factorial(n - j) * factorial(n - 2 * j - m)
        )
        total += (-c if j % 2 else c) * power(x, n - 2 * j - m)
    total *= power(sqrt(1 - x * x), m) / power(2, n)
    if order < 0:
        return total * factorial(n - m) / factorial(n + m)
    return -total if m % 2 else total


def test_rodrigues() raises:
    for n in range(9):
        for m in range(-n, n + 1):
            for i in range(-8, 9):
                var x = Float64(i) / 8
                near(legendre_p(n, m, x), _rodrigues(n, m, x))
    assert_equal(legendre_p(0, -1), Float64(1))
    assert_equal(legendre_p(1, 1, 0), Float64(-1))
    assert_equal(legendre_p(1, -1, 0), Float64(0.5))
    assert_equal(legendre_p(7, -1), Float64(-1))
    assert_equal(legendre_p(50, 1), Float64(1))


def test_orthogonality() raises:
    for m in range(4):
        for n in range(m, 8):
            for k in range(m, n + 1):

                def product(x: Float64) {m, n, k} -> Float64:
                    try:
                        return legendre_p(n, m, x) * legendre_p(k, m, x)
                    except:
                        return nan[.float64]()

                var norm = (
                    2
                    * factorial(n + m)
                    / (Float64(2 * n + 1) * factorial(n - m))
                )
                near(
                    gauss_legendre[16](product, -1, 1) / norm,
                    Float64(n == k),
                    2e-13,
                )


def test_empty_groups_and_tails() raises:
    var xs: List[Float64] = [
        99,
        -1,
        -0.75,
        -1e-250,
        -0.5,
        -1e-307,
        0,
        5e-324,
        1e-10,
        0.25,
        0.375,
        0.5,
        0.625,
        0.75,
        0.875,
        0.999,
        1,
        0.0,
    ]
    comptime for w in [1, 2, 4, 8]:
        for end in range(1, len(xs) + 1):
            var v0 = legendre_p_many[w](13, xs[1:end])
            assert_equal(len(v0), end - 1)
            for ri in range(len(v0)):
                assert_equal(v0[ri], legendre_p(13, xs[ri + 1]))
            var v1 = legendre_p_many[w](13, 4, xs[1:end])
            assert_equal(len(v1), end - 1)
            for ri in range(len(v1)):
                assert_equal(v1[ri], legendre_p(13, 4, xs[ri + 1]))
            var v2 = legendre_p_many[w](13, -4, xs[1:end])
            assert_equal(len(v2), end - 1)
            for ri in range(len(v2)):
                assert_equal(v2[ri], legendre_p(13, -4, xs[ri + 1]))


def test_invalid() raises:
    var xs: List[Float64] = [
        -1,
        -1,
        0,
        0.25,
        1,
        0.5,
        0.5,
        0.25,
        0,
        1.25,
        inf[.float64](),
        nan[.float64](),
    ]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.domain(9)):
            _ = legendre_p_many[w](13, 5, xs)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = legendre_p_many[w](13, 5, xs[10:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p(-1, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p_many(2147483648, xs[0:0])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p(0, Int.min, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p(3, 4, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p_many(3, -4, xs[0:0])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = legendre_p(0, nextafter(Float64(1), Float64(2)))


def test_scaled_orders() raises:
    # Rounded high-precision Rodrigues expansion at exact binary inputs.
    near(legendre_p(170, -130, 0.9), 1.0687540125262995e-308, 8e-13, 0)
    near(legendre_p(350, 150, 0.9999), 6.907748257820325e173, 8e-13, 0)
    assert_equal(legendre_p(300, 299, 0), Float64(0))
    assert_equal(legendre_p(300, 299, 1), Float64(0))
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = legendre_p(300, 300, 0)
    var xs: List[Float64] = [-1, 1, 1, 0, 1.25, nan[.float64]()]
    with assert_raises(error=SpecialFunctionError.overflow(3)):
        _ = legendre_p_many[8](300, 300, xs)


def test_endpoint_slope() raises:
    # The terms after the first derivative contribute less than
    # 3e-19 for these degrees and this displacement.
    var x = nextafter(Float64(1), Float64(0))
    for n in [64, 253, 1024, 4096]:
        var y = 1 - Float64(n * (n + 1)) * (1 - x) / 2
        near(legendre_p(n, x), y, 6e-14)
        near(legendre_p(n, -x), -y if n % 2 else y, 6e-14)
        var v: List[Float64] = [x, 0.25, -x, 1, -1]
        var z = legendre_p_many[4](n, -1, v)
        for i in range(len(v)):
            assert_equal(z[i], legendre_p(n, -1, v[i]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
