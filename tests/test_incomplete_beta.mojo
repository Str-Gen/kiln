"""Incomplete beta checked against binomial sums and elementary quantiles."""
from std.math import (
    abs,
    asin,
    exp,
    expm1,
    inf,
    isfinite,
    log,
    log1p,
    nan,
    pi,
    sqrt,
)
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    beta_tails,
    ibeta,
    ibetac,
    ibeta_inv,
    ibetac_inv,
    beta_tails_many,
    beta_inverse_many,
    SpecialFunctionError,
    BinomialDistribution,
)


def _relative(value: Float64, expected: Float64, tol: Float64 = 6e-13) raises:
    assert_true(
        isfinite(value)
        and abs(value - expected) <= tol * abs(expected) + Float64(1e-323),
        String(value, " versus ", expected),
    )


def test_endpoint_and_power_laws() raises:
    assert_equal(ibeta(1.5, 2.25, 0), 0.0)
    assert_equal(ibetac(0.25, 0.125, 0), 1.0)
    assert_equal(ibeta(2.5, 0.375, 1), 1.0)
    assert_equal(ibetac(2.5, 0.375, 1), 0.0)
    for x in [
        Float64(5e-324),
        Float64(1e-300),
        Float64(1e-75),
        Float64(0.125),
        Float64(0.5),
        Float64(0.9),
        Float64(1 - 1e-15),
    ]:
        _relative(
            ibeta(0.5, 0.5, x),
            2 / pi * asin(sqrt(x)) if x
            < 0.5 else 1 - 2 / pi * asin(sqrt(1 - x)),
        )
        for a in [
            Float64(1e-50),
            Float64(0.5),
            Float64(1),
            Float64(2),
            Float64(13),
            Float64(1e10),
        ]:
            var y = beta_tails(a, 1, x)
            _relative(y.upper, -expm1(a * log(x)))
            _relative(ibeta(1, a, x), -expm1(a * log1p(-x)))
            if a * log(x) > -670:
                _relative(y.lower, exp(a * log(x)))
    _relative(ibeta(0.5, 0.5, Float64(5e-324)), 1.41505216912524e-162)


def test_discrete_binomial() raises:
    for a in [1, 2, 5, 16, 30, 128, 491]:
        for b in [1, 2, 7, 13, 64, 127, 430]:
            for i in [1, 4, 27, 64, 128, 193, 248, 255]:
                var x = Float64(i) / 256
                var (q, p) = BinomialDistribution(a + b - 1, x).tails(a - 1)
                var t = beta_tails(Float64(a), Float64(b), x)
                _relative(t.lower, p, 2e-12)
                _relative(t.upper, q, 2e-12)
                assert_equal(t.lower + t.upper, 1.0)


def test_complements_extremes_and_symmetry() raises:
    for a in [
        Float64(1e-280),
        Float64(0.125),
        Float64(0.5),
        Float64(2.25),
        Float64(99),
        Float64(1e9),
        Float64(1e100),
        Float64.max_finite,
    ]:
        _relative(ibeta(a, a, 0.5), 0.5)
        for i in [1, 21, 64, 127, 128, 200, 230, 255]:
            var x = Float64(i) / 256
            var t = beta_tails(a, 0.75, x)
            var r = beta_tails(0.75, a, 1 - x)
            _relative(t.lower, r.upper)
            _relative(t.upper, r.lower)
    # Integrating (1-t)/t from x to 1 gives the a -> 0 upper slope.
    _relative(ibetac(1e-40, 2, 0.25), 1e-40 * (-log(Float64(0.25)) - 0.75))
    _relative(ibeta(2, 1e-90, 0.75), 1e-90 * (-log(Float64(0.25)) - 0.75))
    _relative(ibeta(2, 1e300, 1e-300), 1 - 2 * exp(Float64(-1)))
    _relative(ibeta(1e-300, 3e-300, 0.5), 0.75)
    _relative(ibeta(1e8, 1e8, 0.5), 0.5)
    assert_equal(ibeta(1e100, 1e100, 0.49), 0.0)
    assert_equal(ibeta(1e100, 1e100, 0.51), 1.0)


def test_inverse_laws_and_round_trips() raises:
    for p in [Float64(0), Float64(1)]:
        assert_equal(ibeta_inv(1, 3, p), p)
        assert_equal(ibetac_inv(1, 3, p), 1 - p)
    for p in [
        Float64(1e-300),
        Float64(1e-125),
        Float64(1e-12),
        Float64(0.001),
        Float64(0.5),
        Float64(0.9),
        Float64(1 - 1e-15),
    ]:
        _relative(ibeta_inv(2, 1, p), sqrt(p))
        _relative(ibeta_inv(1, 3, p), -expm1(log1p(-p) / 3))
        _relative(ibetac_inv(1, 3, p), -expm1(log(p) / 3))
        for a in [Float64(0.25), Float64(2.5), Float64(15), Float64(500)]:
            var b = Float64(3.75)
            var x = ibeta_inv(a, b, p)
            var y = ibetac_inv(a, b, p)
            assert_true(x >= 0 and x <= 1 and y >= 0 and y <= 1)
            if x > 1e-300 and x < 0.99:
                _relative(ibeta(a, b, x), p, 3e-12)
            if y < 0.99:
                _relative(ibetac(a, b, y), p, 3e-12)
            assert_true(abs(y - (1 - ibeta_inv(b, a, p))) < 2e-13)


def test_binary64_quantile_boundaries() raises:
    from std.math import ldexp

    # Even a central probability can correspond to a very small
    # coordinate. For these b, 1-exp(-t/b) differs from t/b by
    # less than the rounding error in the first term.
    for b in [Float64(1e24), Float64(1e200), Float64.max_finite]:
        _relative(ibeta_inv(1, b, 0.5), Float64(0.6931471805599453) / b)
        _relative(ibetac_inv(1, b, 0.25), Float64(1.3862943611198906) / b)
    for i in [511, 512, 513, 1535, 1536, 1537]:
        var v = Float64(i) / 512
        var p = ldexp(v, -537)
        assert_equal(ibeta_inv(0.5, 1, p), p * p)
        p = ldexp(v, -54)
        assert_equal(ibetac_inv(1, 1, p), 1 - p)
        p = ldexp(v, -27)
        assert_equal(ibetac_inv(1, 0.5, p), 1 - p * p)
    # With b>=1, I_x(a,b) >= x^a. Even half the least positive
    # binary64 quantum has probability above 1/2 for these shapes.
    for b in [Float64(1.25), Float64(2), Float64(4.5)]:
        assert_equal(ibeta_inv(1e-50, b, 0.5), 0.0)
        assert_equal(ibetac_inv(1e-50, b, 0.5), 0.0)


def test_batch_tails_and_inverses() raises:
    var a: List[Float64] = [-1]
    var b: List[Float64] = [-1]
    var x: List[Float64] = [-1]
    var p: List[Float64] = [-1]
    for n in range(18):
        comptime for w in [1, 2, 4, 8]:
            var t = beta_tails_many[w](a[1:], b[1:], x[1:])
            var l = beta_inverse_many[w](a[1:], b[1:], p[1:])
            var r = beta_inverse_many[w, True](a[1:], b[1:], p[1:])
            assert_equal(len(t), n)
            for i in range(n):
                var j = i + 1
                _relative(t[i].lower, ibeta(a[j], b[j], x[j]))
                _relative(t[i].upper, ibetac(a[j], b[j], x[j]))
                _relative(l[i], ibeta_inv(a[j], b[j], p[j]))
                _relative(r[i], ibetac_inv(a[j], b[j], p[j]))
        a.append(Float64(2 + n * 13 % 127) / 8 if n % 4 else Float64(1e7))
        b.append(Float64(1 + n * 11 % 64) / 8 if n % 4 else Float64(2e7))
        x.append(Float64(n * 17 % 32) / 32 if n % 4 else Float64(1) / 3)
        p.append(Float64(1 + n * 31 % 256) / 257)


def test_errors_and_order() raises:
    for v in [Float64(-0.5), nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = beta_tails(v, 2, 0.5)
        with assert_raises():
            _ = beta_tails(2, v, 0.5)
        with assert_raises():
            _ = beta_tails(2, 1, v)
        with assert_raises():
            _ = ibeta_inv(2, 1, v)
    with assert_raises():
        _ = ibetac_inv(1, 2, 1.01)
    with assert_raises():
        _ = ibeta(1, 2, 1.01)
    var a: List[Float64] = [2, 3, 4, 1, nan[.float64](), -1]
    var b: List[Float64] = [3, 4, 1, 0, 1, 2]
    var x = List[Float64](length=6, fill=0.25)
    with assert_raises():
        _ = beta_tails_many[2](a, b, x[:5])
    var caught = 0
    try:
        _ = beta_tails_many[8](a, b, x)
    except e:
        assert_equal(e, SpecialFunctionError.domain(3))
        caught += 1
    try:
        _ = beta_inverse_many[4, True](a, b[:5], x)
    except e:
        assert_equal(e, SpecialFunctionError.length_mismatch())
        caught += 1
    assert_equal(caught, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
