"""Laguerre polynomials from the finite binomial sum and weighted products."""
from std.math import abs, exp, inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    laguerre,
    laguerre_many,
    exp_sinh,
    SpecialFunctionError,
)
from orthogonal_model import factorial, power, near


def _sum(n: Int, a: Float64, x: Float64) -> Float64:
    var total = Float64(0)
    for j in range(n + 1):
        var b = Float64(1)
        for k in range(j + 1, n + 1):
            b *= a + Float64(k)
        total += b * power(-x, j) / (factorial(n - j) * factorial(j))
    return total


def test_defining_sum() raises:
    for n in range(10):
        for a in [
            Float64(-0.75),
            Float64(0),
            Float64(0.375),
            Float64(1),
            Float64(4),
        ]:
            for i in range(-5, 14):
                var x = Float64(i) / 4
                near(laguerre(n, a, x), _sum(n, a, x), 3e-12)
                if n:
                    near(
                        laguerre[derivative=1](n, a, x),
                        -_sum(n - 1, a + 1, x),
                        3e-12,
                    )
                else:
                    assert_equal(laguerre[derivative=1](n, a, x), Float64(0))
    assert_equal(laguerre(0, -1), Float64(1))
    assert_equal(laguerre(1, 1), Float64(0))


def test_laguerre_weight() raises:
    for n in range(5):
        for k in range(n + 1):

            def product(x: Float64) {n, k} -> Float64:
                if x > 160:
                    return 0
                try:
                    return exp(-x) * x * laguerre(n, 1, x) * laguerre(k, 1, x)
                except:
                    return nan[.float64]()

            near(
                exp_sinh(product, 0, absolute_tolerance=1e-13).value,
                Float64(n + 1 if n == k else 0),
                2e-12,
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
            var v0 = laguerre_many[w](13, xs[1:end])
            assert_equal(len(v0), end - 1)
            for ri in range(len(v0)):
                assert_equal(v0[ri], laguerre(13, xs[ri + 1]))
            var v1 = laguerre_many[w, derivative=1](13, -0.75, xs[1:end])
            assert_equal(len(v1), end - 1)
            for ri in range(len(v1)):
                assert_equal(
                    v1[ri], laguerre[derivative=1](13, -0.75, xs[ri + 1])
                )
            var v2 = laguerre_many[w, derivative=3](13, 0.5, xs[1:end])
            assert_equal(len(v2), end - 1)
            for ri in range(len(v2)):
                assert_equal(
                    v2[ri], laguerre[derivative=3](13, 0.5, xs[ri + 1])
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
            _ = laguerre_many[w](13, xs)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = laguerre_many[w](13, xs[10:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = laguerre(-1, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = laguerre_many(2147483648, xs[0:0])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = laguerre_many(3, -1, xs[0:0])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = laguerre(3, nan[.float64](), 0)
    assert_equal(laguerre[16](15, Float64.max_finite), Float64(0))
    assert_equal(laguerre[16](16, 0), Float64(1))


def test_offset_cancellation() raises:
    var h = Float64.max_finite
    assert_equal(laguerre(1, h, h), Float64(1))
    assert_equal(laguerre[1](2, h, h), Float64(-2))
    assert_equal(laguerre[2](3, h, h), Float64(3))
    near(laguerre(2, h, h), -h / 2)
    assert_equal(laguerre(1, -0.5, 0.5), Float64(0))
    # The unnormalized quadratic numerator exceeds max_finite.
    near(laguerre(2, 1.5e154), 1.125e308)
    var xs: List[Float64] = [0, 1, 1.5e154, 1, -1.5e154]
    var ys = laguerre_many[4](2, xs)
    near(ys[2], 1.125e308)
    near(ys[4], 1.125e308)


def test_endpoint_ratio() raises:
    for n in [191, 192, 1024, 4096]:
        var a = Float64(-0.75)
        var product = Float64(1)
        for k in range(1, n + 1):
            product *= (Float64(k) + a) / Float64(k)
        near(laguerre(n, a, 0), product, 1e-13, 0)
        var u = Float64(1e-13)
        near(laguerre(n, u), 1 - Float64(n) * u, 1e-13)
        near(laguerre(n, -u), 1 + Float64(n) * u, 1e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
