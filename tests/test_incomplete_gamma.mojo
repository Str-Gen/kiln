"""Probability and quantile checks using separate elementary and discrete laws."""
from std.math import (
    abs,
    erf,
    erfc,
    exp,
    expm1,
    inf,
    isfinite,
    log,
    log1p,
    nan,
    sqrt,
)
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    gamma_p,
    gamma_q,
    gamma_tails,
    gamma_tails_many,
    gamma_p_inv,
    gamma_q_inv,
    gamma_inverse_many,
    ProbabilityTails,
    SpecialFunctionError,
    PoissonDistribution,
)


def _relative(value: Float64, expected: Float64, tol: Float64 = 3e-13) raises:
    assert_true(
        isfinite(value)
        and abs(value - expected) <= tol * abs(expected) + Float64(1e-323),
        String(value, " versus ", expected),
    )


def test_endpoints_exponential_and_half() raises:
    for x in [
        Float64(0),
        Float64(5e-324),
        Float64(1e-300),
        Float64(1e-30),
        Float64(1e-9),
        Float64(0.125),
        Float64(1),
        Float64(2),
        Float64(12),
        Float64(64),
        Float64(500),
    ]:
        _relative(gamma_p(1, x), -expm1(-x))
        _relative(gamma_q(1, x), exp(-x))
        var t = gamma_tails(0.5, x)
        _relative(t.lower, erf(sqrt(x)))
        _relative(t.upper, erfc(sqrt(x)))
        assert_equal(t.lower + t.upper, 1.0)
    assert_equal(gamma_p(1, 710), 1.0)
    assert_true(gamma_q(1, 710) > 0)
    assert_equal(gamma_q(1, 745), Float64(5e-324))
    assert_equal(gamma_q(1, 746), 0.0)
    assert_equal(gamma_p(0.125, 0), 0.0)
    assert_equal(gamma_q(256, 0), 1.0)
    assert_equal(gamma_p_inv(3, 0), 0.0)
    assert_equal(gamma_q_inv(3, 1), 0.0)
    assert_equal(gamma_q_inv(3, 0), inf[.float64]())
    assert_equal(gamma_p_inv(3, 1), inf[.float64]())


def test_integer_shapes_and_tiny_tails() raises:
    for k in [
        1,
        2,
        3,
        7,
        32,
        63,
        255,
        511,
        512,
        1024,
        65535,
        65536,
        200000,
        1000000000,
    ]:
        var a = Float64(k)
        for i in [-37, -12, -3, 0, 2, 9, 37]:
            var x = max(Float64(1e-25), a + Float64(i) * sqrt(a))
            var (q, p) = PoissonDistribution(x).tails(k - 1)
            var tails = gamma_tails(a, x)
            _relative(tails.lower, p, 2e-12)
            _relative(tails.upper, q, 2e-12)
    var tiny = gamma_tails(1e-35, 0.5)
    assert_equal(tiny.lower, 1.0)
    _relative(tiny.upper, 5.597735947761608117e-36)
    _relative(gamma_q(1e-300, 1), 2.19383934395520273677e-301)
    _relative(gamma_p(2, 1e-155), 5e-311)
    assert_equal(gamma_p(1e100, 1e100), 0.5)
    assert_equal(gamma_q(1e100, 1e100), 0.5)


def test_recurrence_and_order() raises:
    for a in [
        Float64(0.125),
        Float64(1.75),
        Float64(4.5),
        Float64(17.25),
        Float64(256),
        Float64(1024),
        Float64(1e6),
    ]:
        var last = Float64(0)
        for i in range(-48, 49):
            var x = a * exp(Float64(i) / 16)
            var p = gamma_tails(a, x)
            var q = gamma_tails(a + 1, x)
            var r = gamma_tails(a + 2, x)
            assert_true(last <= p.lower and p.lower <= 1)
            _relative(p.lower + p.upper, 1, 1e-15)
            _relative(
                (q.lower - r.lower) - x / (a + 1) * (p.lower - q.lower) + 1,
                1,
                7e-13,
            )
            last = p.lower


def test_independent_quantiles() raises:
    for p in [
        Float64(5e-324),
        Float64(1e-311),
        Float64(1e-200),
        Float64(1e-25),
        Float64(0.001),
        Float64(0.125),
        Float64(0.49),
        Float64(0.5),
        Float64(0.95),
        Float64(1 - 1e-15),
    ]:
        _relative(gamma_p_inv(1, p), -log1p(-p))
        _relative(gamma_q_inv(1, p), -log(p))
        for a in [
            Float64(0.125),
            Float64(0.5),
            Float64(2.5),
            Float64(20),
            Float64(65.5),
            Float64(512),
            Float64(1e5),
        ]:
            var x = gamma_p_inv(a, p)
            var y = gamma_q_inv(a, p)
            if x > 1e-300:
                _relative(gamma_p(a, x), p, 3e-12)
            else:
                assert_true(gamma_p(a, 1e-300) >= p)
            _relative(gamma_q(a, y), p, 3e-12)
    assert_equal(gamma_p_inv(0.125, 1e-100), 0.0)


def test_inverse_near_half_a_subnormal() raises:
    # P(1/2,x) = erf(sqrt(x)). Both probabilities lie between
    # zero and P(1/2, 2^-1074), on opposite sides of its halfway x.
    assert_equal(gamma_p_inv(0.5, 1.7e-162), 0.0)
    assert_equal(gamma_p_inv(0.5, 1.9e-162), Float64(5e-324))
    # Integer shape and extreme tail. Direct Poisson summation is
    # reliable even when the ordinary CDF is indistinguishable from 1.
    var a = 1073741824
    var x = Float64(1073030144)
    _relative(
        gamma_p(Float64(a), x), PoissonDistribution(x).survival(a - 1), 3e-12
    )


def test_batches_and_offsets() raises:
    var a: List[Float64] = [-1]
    var x: List[Float64] = [-1]
    var p: List[Float64] = [-1]
    for n in range(19):
        comptime for w in [1, 2, 4, 8]:
            var t = gamma_tails_many[w](a[1:], x[1:])
            var q = gamma_inverse_many[w](a[1:], p[1:])
            var r = gamma_inverse_many[w, True](a[1:], p[1:])
            assert_equal(len(t), n)
            for i in range(n):
                var j = i + 1
                _relative(t[i].lower, gamma_p(a[j], x[j]))
                _relative(t[i].upper, gamma_q(a[j], x[j]))
                _relative(q[i], gamma_p_inv(a[j], p[j]))
                _relative(r[i], gamma_q_inv(a[j], p[j]))
        var shape = (
            Float64(1 + (n * 17) % 37) / 16 if n % 2 else Float64(600 + n * 31)
        )
        a.append(shape)
        x.append(shape * Float64((n * 19) % 37) / 24)
        p.append(Float64(1 + n * 11 % 128) / 130)


def test_failures() raises:
    for v in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = gamma_tails(v, 0.5)
        with assert_raises():
            _ = gamma_tails(0.5, v)
        with assert_raises():
            _ = gamma_q_inv(0.5, v)
    with assert_raises():
        _ = gamma_p(0, 0.5)
    with assert_raises():
        _ = gamma_p_inv(0.5, 1.0001)
    var a: List[Float64] = [1, 2, 3, 4, 0, 1, 2, nan[.float64](), 3]
    var b = List[Float64](length=len(a), fill=0.25)
    with assert_raises():
        _ = gamma_tails_many[4](a, b[:8])
    var caught = 0
    try:
        _ = gamma_inverse_many[8](a, b)
    except e:
        caught += 1
        assert_equal(e, SpecialFunctionError.domain(4))
    a[4] = 1
    try:
        _ = gamma_tails_many[4](a, b)
    except e:
        caught += 1
        assert_equal(e, SpecialFunctionError.nonfinite_argument(7))
    assert_equal(caught, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
