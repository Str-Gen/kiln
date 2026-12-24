"""Hermite generating functions, two scales and Gaussian products."""
from std.math import abs, inf, nan, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    hermite,
    hermite_many,
    gauss_hermite,
    SpecialFunctionError,
)
from orthogonal_model import factorial, power, near


def _generating(n: Int, x: Float64, prob: Bool) -> Float64:
    var f = Float64(1) if prob else Float64(2)
    var total = Float64(0)
    for j in range(n // 2 + 1):
        total += (
            power(-f / 2, j)
            * power(f * x, n - 2 * j)
            / (factorial(j) * factorial(n - 2 * j))
        )
    return factorial(n) * total


def test_expansion() raises:
    for n in range(11):
        for i in range(-10, 11):
            var x = Float64(i) / 4
            near(hermite(n, x), _generating(n, x, False), 2e-12)
            near(
                hermite[probabilists=True](n, x), _generating(n, x, True), 2e-12
            )
            if n:
                near(
                    hermite[derivative=1](n, x),
                    2 * Float64(n) * hermite(n - 1, x),
                )
    assert_equal(hermite(0, -1), Float64(1))
    assert_equal(hermite(2, 0), Float64(-2))
    assert_equal(hermite[probabilists=True](2, 0), Float64(-1))


def test_gaussian_orthogonality() raises:
    for n in range(10):
        for k in range(n + 1):

            def product(x: Float64) {n, k} -> Float64:
                try:
                    return hermite(n, x) * hermite(k, x)
                except:
                    return nan[.float64]()

            var norm = sqrt(Float64(pi)) * power(2, n) * factorial(n)
            near(gauss_hermite[16](product) / norm, Float64(n == k), 2e-13)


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
            var v0 = hermite_many[w](13, xs[1:end])
            assert_equal(len(v0), end - 1)
            for ri in range(len(v0)):
                assert_equal(v0[ri], hermite(13, xs[ri + 1]))
            var v1 = hermite_many[w, probabilists=True](13, xs[1:end])
            assert_equal(len(v1), end - 1)
            for ri in range(len(v1)):
                assert_equal(v1[ri], hermite[probabilists=True](13, xs[ri + 1]))
            var v2 = hermite_many[w, probabilists=True, derivative=2](
                13, xs[1:end]
            )
            assert_equal(len(v2), end - 1)
            for ri in range(len(v2)):
                assert_equal(
                    v2[ri],
                    hermite[probabilists=True, derivative=2](13, xs[ri + 1]),
                )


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
        Float64.max_finite,
        inf[.float64](),
        nan[.float64](),
    ]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.overflow(9)):
            _ = hermite_many[w](13, xs)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = hermite_many[w](13, xs[10:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = hermite(-1, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = hermite_many(2147483648, xs[0:0])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = hermite[False, 16](0, nan[.float64]())
    assert_equal(hermite[False, 16](15, Float64.max_finite), Float64(0))
    assert_equal(hermite[False, 16](16, 0), 65536 * factorial(16))
    assert_equal(hermite[True, 16](16, 2), factorial(16))


def test_scaled_odd() raises:
    # At these inputs the linear term in the generating function
    # determines the first 16 significant digits.
    near(hermite(301, 1e-200), 3.224824793132094e154, 1e-13)
    near(hermite(307, 1e-300), -7.319424820799348e62, 1e-13)
    assert_equal(hermite(701, 0), Float64(0))
    assert_equal(hermite[True](1, Float64.max_finite), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = hermite(1, Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = hermite(700, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
