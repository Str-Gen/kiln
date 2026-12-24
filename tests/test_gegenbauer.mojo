"""Gegenbauer identities and a reusable custom polynomial recurrence."""
from std.math import abs, cos, sin, inf, nan, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    gegenbauer,
    gegenbauer_many,
    legendre_p,
    RecurrencePlan,
    RecurrenceStep,
    ThreeTermRecurrence,
    SpecialFunctionError,
    gauss_legendre,
)
from orthogonal_model import factorial, power, near


def test_normalization_and_identities() raises:
    for n in range(32):
        assert_equal(gegenbauer(n, 0, 1.25), Float64(n == 0))
        near(gegenbauer(n, 1, 1), Float64(n + 1))
        for i in range(1, 64):
            var a = Float64(pi) * Float64(i) / 64
            var x = cos(a)
            near(gegenbauer(n, 0.5, x), legendre_p(n, x))
            near(gegenbauer(n, 1, x), sin(Float64(n + 1) * a) / sin(a), 6e-13)
    assert_equal(gegenbauer(0, 0.5, 42), Float64(1))
    near(gegenbauer[derivative=1](3, 1, 0.5), 2)


def test_weighted_orthogonality() raises:
    # lambda=3/2 yields weight 1-x^2 and C_n=P'_(n+1).
    for n in range(9):
        for k in range(n + 1):

            def product(x: Float64) {n, k} -> Float64:
                try:
                    return (
                        (1 - x * x)
                        * gegenbauer(n, 1.5, x)
                        * gegenbauer(k, 1.5, x)
                    )
                except:
                    return nan[.float64]()

            var norm = Float64(2 * (n + 1) * (n + 2)) / Float64(2 * n + 3)
            near(
                gauss_legendre[16](product, -1, 1) / norm,
                Float64(n == k),
                2e-13,
            )


@fieldwise_init
struct _Chebyshev(ThreeTermRecurrence):
    def coefficients(self, k: Int) -> RecurrenceStep:
        return RecurrenceStep(Float64(1 if k == 1 else 2), 0, 1, 1)


def test_custom_first_kind() raises:
    for n in range(12):
        var plan = RecurrencePlan(n, _Chebyshev())
        var xs = List[Float64]()
        for i in range(33):
            xs.append(cos(Float64(i) / 17))
        comptime for w in [1, 2, 4, 8]:
            var ys = plan.values[w](xs)
            for i in range(33):
                near(ys[i], cos(Float64(n * i) / 17))
                assert_equal(ys[i], plan.value(xs[i]))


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
            var v0 = gegenbauer_many[w](13, 0.5, xs[1:end])
            assert_equal(len(v0), end - 1)
            for ri in range(len(v0)):
                assert_equal(v0[ri], gegenbauer(13, 0.5, xs[ri + 1]))
            var v1 = gegenbauer_many[w, derivative=1](13, -0.25, xs[1:end])
            assert_equal(len(v1), end - 1)
            for ri in range(len(v1)):
                assert_equal(
                    v1[ri], gegenbauer[derivative=1](13, -0.25, xs[ri + 1])
                )
            var v2 = gegenbauer_many[w, derivative=3](13, 2.25, xs[1:end])
            assert_equal(len(v2), end - 1)
            for ri in range(len(v2)):
                assert_equal(
                    v2[ri], gegenbauer[derivative=3](13, 2.25, xs[ri + 1])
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
            _ = gegenbauer_many[w](13, 1.5, xs)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = gegenbauer_many[w](13, 1.5, xs[10:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = gegenbauer(-1, 1.25, 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = gegenbauer_many(2147483648, 1.25, xs[0:0])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = gegenbauer_many(3, -0.5, xs[0:0])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = gegenbauer(3, inf[.float64](), 0)
    assert_equal(gegenbauer[16](15, 1, Float64.max_finite), Float64(0))
    assert_equal(gegenbauer[16](16, 1, 0), 65536 * factorial(16))
    assert_equal(gegenbauer[1](6, 0, Float64.max_finite), Float64(0))


def test_scaled_shape() raises:
    var h = Float64.max_finite
    var u = Float64(5e-324)
    assert_equal(gegenbauer(1, h, 0.5), h)
    assert_equal(gegenbauer(2, h, 0), -h)
    assert_equal(gegenbauer(5, h, 0), Float64(0))
    assert_equal(gegenbauer(1, u, 0.5), u)
    near(gegenbauer(1, u, h), 2 * (h * u), 2e-14, 0)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = gegenbauer[1](1, h, 0)


@fieldwise_init
struct _Invalid(ThreeTermRecurrence):
    var field: Int

    def coefficients(self, k: Int) -> RecurrenceStep:
        var c = RecurrenceStep(1, 1, 1, 1)
        if k == 3:
            if self.field == 0:
                c.divisor = 0
            elif self.field == 1:
                c.linear = nan[.float64]()
            elif self.field == 2:
                c.constant = inf[.float64]()
            else:
                c.previous = -inf[.float64]()
        return c


@fieldwise_init
struct _Scale(ThreeTermRecurrence):
    var scale: Float64

    def coefficients(self, k: Int) -> RecurrenceStep:
        return RecurrenceStep(0, self.scale if k <= 2 else 1 / self.scale, 0, 1)


def test_custom_validation() raises:
    for j in range(4):
        with assert_raises(error=SpecialFunctionError.domain(2)):
            _ = RecurrencePlan(4, _Invalid(j))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = RecurrencePlan(-1, _Invalid(0))
    var xs: List[Float64] = [2, 0, 4, 0, nan[.float64]()]
    for a in [Float64(1e-250), Float64(1e250)]:
        var plan = RecurrencePlan(4, _Scale(a))
        assert_equal(plan.degree(), 4)
        assert_equal(plan.coefficients(1).constant, a)
        var copied = plan.copy()
        near(copied.value(2), 1)
        assert_equal(len(copied.values[8](xs[0:0])), 0)
        var ys = plan.values[4](xs[:4])
        for i in range(len(ys)):
            near(ys[i], 1)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(4)):
            _ = plan.values[8](xs)
    var bad = RecurrencePlan(2, _Scale(1e250))
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = bad.value(2)


def test_endpoint_conditioning() raises:
    var x = Float64(0.9999999999999999)
    var y = Float64(-0.00010624119129470306)
    near(gegenbauer(192, -0.25, -x), y, 5e-14, 0)
    near(gegenbauer(192, -0.25, x), y, 5e-14, 0)
    var a = Float64(-0.49999999999999994)
    var product = Float64(1)
    for k in range(1, 258):
        product *= (Float64(k - 1) + 2 * a) / Float64(k)
        near(gegenbauer(k, a, 1), product, 5e-14, 0)
        near(gegenbauer(k, a, -1), -product if k % 2 else product, 5e-14, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
