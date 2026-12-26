"""Jacobi values compared to binomial expansions and orthogonal products."""

from std.math import abs, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    jacobi,
    jacobi_many,
    legendre_p,
    gauss_legendre,
    SpecialFunctionError,
)
from orthogonal_model import near, power


def test_linear_and_constant() raises:
    for x in [-2.0, -0.5, 0.0, 0.5, 1.0, 2.0]:
        assert_equal(jacobi(0, 3, 1, x), 1)
        assert_equal(jacobi(1, 3, 1, x), 1 + 3 * x)
        assert_equal(jacobi[derivative=1](1, 3, 1, x), 3)
        assert_equal(jacobi[derivative=2](1, 3, 1, x), 0)


def _choose(a: Float64, k: Int) -> Float64:
    var r = Float64(1)
    for i in range(k):
        r *= (a - Float64(i)) / Float64(i + 1)
    return r


def _expanded(n: Int, a: Float64, b: Float64, x: Float64) -> Float64:
    var total = Float64(0)
    for j in range(n + 1):
        var c = _choose(Float64(n) + a, j) * _choose(Float64(n) + b, n - j)
        total += c * power((x + 1) * 0.5, j) * power((x - 1) * 0.5, n - j)
    return total


def test_expansion_derivative_and_symmetry() raises:
    for n in range(10):
        for a in [-0.75, 0.0, 0.5, 2.0]:
            for b in [-0.5, 0.0, 1.25, 4.0]:
                for t in range(-9, 10):
                    var x = Float64(t) / 8
                    var y = jacobi(n, a, b, x)
                    near(y, _expanded(n, a, b, x))
                    near(jacobi(n, b, a, -x), -y if n % 2 else y)
                    if a == 0 and b == 0 and abs(x) <= 1:
                        near(y, legendre_p(n, x))
                    if n >= 2:
                        var s = (
                            (a + b + Float64(n + 1))
                            * (a + b + Float64(n + 2))
                            / 4
                        )
                        near(
                            jacobi[2](n, a, b, x),
                            s * _expanded(n - 2, a + 2, b + 2, x),
                            2e-12,
                        )


def test_gaussian_products() raises:
    for n in range(11):
        for k in range(n + 1):

            def product(x: Float64) {n, k} -> Float64:
                try:
                    return (
                        (1 - x)
                        * (1 + x)
                        * (1 + x)
                        * jacobi(n, 1, 2, x)
                        * jacobi(k, 1, 2, x)
                    )
                except:
                    return nan[.float64]()

            var norm = Float64(8 * (n + 1)) / Float64((n + 2) * (n + 3))
            near(gauss_legendre[16](product, -1, 1) / norm, Float64(n == k))


def test_endpoint_products_and_mixed_lanes() raises:
    var a = Float64(-0.9999999999999999)
    var b = Float64(1.25)
    var right = Float64(1)
    var left = Float64(1)
    var xs: List[Float64] = [
        9,
        -1,
        0,
        1,
        -1,
        1,
        1 - 1.11e-16,
        -1 + 1.11e-16,
        0.5,
        0,
        1,
        -1,
        -0.75,
        0.25,
        1,
        0,
        -1,
        1,
    ]
    for n in range(1, 258):
        right *= (a + Float64(n)) / Float64(n)
        left *= -(b + Float64(n)) / Float64(n)
        near(jacobi(n, a, b, 1), right, 1e-13, 0)
        near(jacobi(n, a, b, -1), left, 1e-13, 0)
        if n % 31:
            continue
        comptime for w in [1, 2, 4, 8]:
            var ys = jacobi_many[w](n, a, b, xs[1:])
            var ds = jacobi_many[w, 3](n, a, b, xs[1:])
            for j in range(len(ys)):
                assert_equal(ys[j], jacobi(n, a, b, xs[j + 1]))
                assert_equal(ds[j], jacobi[3](n, a, b, xs[j + 1]))
    var limit = Float64(-0.9999999999999999)
    near(jacobi(2, limit, limit, 1), (limit + 1) * (limit + 2) / 2, 1e-14, 0)
    near(jacobi(2, limit, limit, 0), -(limit + 2) / 4)
    assert_equal(jacobi[16](12, 1.5, 0.5, 0.25), 0)


def test_extreme_scales_and_errors() raises:
    var big = Float64.max_finite
    assert_equal(jacobi(1, big, big, 0), 0)
    assert_equal(jacobi(1, big, 1, -1), -2)
    assert_equal(jacobi(1, 1, big, 1), 2)
    assert_equal(jacobi(2, big, 1, -1), 3)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = jacobi(3, 0, 0, big)
    var xs: List[Float64] = [0, 1, -1, 0.5, -0.5, 1, 0, 1, big, nan[.float64]()]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.overflow(8)):
            _ = jacobi_many[w](2, 0, 0, xs)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(9)):
            _ = jacobi_many[w](0, 0, 0, xs)
        with assert_raises(error=SpecialFunctionError.domain(0)):
            _ = jacobi_many[w](-1, 0, 0, xs[:0])
        with assert_raises(error=SpecialFunctionError.domain(0)):
            _ = jacobi_many[w](3, 1, -1, xs[:0])
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = jacobi_many[w](3, inf[.float64](), 2, xs[:0])
        assert_equal(len(jacobi_many[w](2, 3, 4, xs[:0])), 0)


def test_adjacent_to_signed_endpoints() raises:
    # Rounded exact binomial expansions for +/- (1 - 2^-53).
    var x = Float64(0.9999999999999999)
    near(jacobi(192, 2.5, -0.5, -x), 0.04069037626603434, 1e-13, 0)
    near(jacobi(192, -0.75, 1.25, x), 0.00534479255396673, 1e-13, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
