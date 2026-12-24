"""Gamma signs, adjacent large arguments and preserved offsets."""

from std.math import abs, exp, gamma, inf, isfinite, lgamma, log, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    SpecialFunctionError,
    SignedLogGamma,
    signed_log_gamma,
    signed_log_gamma_many,
    gamma_ratio,
    gamma_ratio_many,
    log_gamma_ratio,
    log_gamma_ratio_many,
    gamma_delta_ratio,
    gamma_delta_ratio_many,
    log_gamma_delta_ratio,
    log_gamma_delta_ratio_many,
)


def _near(a: Float64, b: Float64, tol: Float64 = 3e-13) raises:
    assert_true(isfinite(a) and isfinite(b))
    assert_true(abs(a - b) <= tol * (1 + abs(b)), String(a, " vs ", b))


def _relative(a: Float64, b: Float64) raises:
    assert_true(isfinite(a) and isfinite(b) and b > 0)
    assert_true(abs(a / b - 1) <= 3e-13, String(a, " vs ", b))


def test_stdlib_and_shift_identity() raises:
    for i in range(-511, 1025):
        if i <= 0 and i % 8 == 0:
            continue
        var x = Float64(i) / 8
        var g: SignedLogGamma = signed_log_gamma(x)
        _near(g.log_abs, lgamma(x))
        var exact = gamma(x)
        assert_equal(g.sign, 1 if exact > 0 else -1)
        _relative(exp(g.log_abs), abs(exact))
        var next = signed_log_gamma(x + 1)
        _near(next.log_abs, g.log_abs + log(abs(x)))
        assert_equal(next.sign, g.sign if x > 0 else -g.sign)


def test_ratio_products() raises:
    for i in range(1, 97):
        var x = Float64(i) / 8
        var product = Float64(1)
        for k in range(21):
            var d = Float64(k)
            var y = x + d
            _relative(gamma_ratio(x, y), 1 / product)
            _relative(gamma_ratio(y, x), product)
            _relative(gamma_delta_ratio(x, d), 1 / product)
            _relative(gamma_delta_ratio(y, -d), product)
            _near(log_gamma_ratio(y, x), log(product))
            _near(log_gamma_delta_ratio(x, d), -log(product))
            product *= y
        _relative(gamma_ratio(x, 2.25), gamma(x) / gamma(Float64(2.25)))


def test_ulp_and_range() raises:
    var huge = Float64(1e300)
    assert_equal(huge + 1, huge)
    assert_equal(gamma_ratio(huge, huge), 1)
    _relative(gamma_delta_ratio(huge, 1), 1 / huge)
    _relative(gamma_delta_ratio(huge, -1), huge)
    _relative(gamma_delta_ratio(huge, 0.5), 1 / sqrt(huge))
    _relative(gamma_delta_ratio(huge, -0.5), sqrt(huge))
    _near(log_gamma_delta_ratio(huge, 1e-12) / Float64(1e-12), -log(huge))
    var x = Float64(4503599627370496)
    _relative(gamma_ratio(x + 1, x), x)
    _relative(gamma_ratio(x, x + 1), 1 / x)
    assert_equal(signed_log_gamma(-x + 0.5).sign, 1)
    assert_equal(signed_log_gamma(-x + 1.5).sign, -1)
    var tiny = Float64(5e-324)
    _near(signed_log_gamma(tiny).log_abs, 744.440071921381218)
    _near(signed_log_gamma(-tiny).log_abs, 744.440071921381218)
    assert_equal(signed_log_gamma(-tiny).sign, -1)
    _relative(gamma_ratio(tiny, 2 * tiny), 2)
    _relative(gamma_ratio(2 * tiny, tiny), 0.5)
    assert_equal(gamma_ratio(1, tiny), tiny)
    assert_equal(gamma_ratio(1, 200), 0)
    _near(log_gamma_ratio(1, 200), -lgamma(Float64(200)))
    with assert_raises():
        _ = gamma_ratio(200, 1)
    with assert_raises():
        _ = signed_log_gamma(Float64.max_finite)


def test_ratio_switches_and_mixed_groups() raises:
    # Explicit offsets below one ulp must survive even in a batch
    # containing exact endpoint matches. Check both sides of 2^32.
    var zs: List[Float64] = [
        4294967295,
        4294967296,
        4294967297,
        9223372036854775808,
        1e300,
        0.125,
        3.25,
        16,
        1e300,
    ]
    var ds: List[Float64] = [7.75, 7.75, 7.75, 0.125, -0.125, 1, 0, -1, 0]
    var expected: List[Float64] = [
        -171.90050078315198,
        -171.90050078495642,
        -171.90050078676086,
        -5.458534046909569,
        86.34694098727671,
        log(Float64(8)),
        0,
        log(Float64(15)),
        0,
    ]
    comptime for w in [1, 2, 4, 8]:
        var v = log_gamma_delta_ratio_many[w](zs, ds)
        var r = gamma_delta_ratio_many[w](zs, ds)
        var same = gamma_ratio_many[w](zs, zs)
        for i in range(len(zs)):
            _near(v[i], expected[i], 2e-15)
            _relative(r[i], exp(expected[i]))
            assert_equal(same[i], 1)
    var signs: List[Float64] = [
        -0.5,
        -2.25,
        -2.75,
        -7.5,
        -17.25,
        -36.125,
        -61.75,
        -101.5,
    ]
    var g = signed_log_gamma_many[8](signs)
    for i in range(len(signs)):
        _near(g[i].log_abs, lgamma(signs[i]))
        assert_equal(g[i].sign, 1 if gamma(signs[i]) > 0 else -1)
    # A homogeneous zero offset does not waive validation.
    var bad: List[Float64] = [0, -1]
    with assert_raises():
        _ = gamma_ratio_many[2](bad, bad)


def test_top_of_finite_range() raises:
    # Each pair of consecutive inputs straddles the overflow midpoint.
    # Check scalar decisions and the first failure in a mixed group.
    var last: List[Float64] = [
        171.6052666079899,
        3.138408733985445e-309,
        173.28064348210063,
        5.56268464626801e-309,
    ]
    var next: List[Float64] = [
        171.60526660798993,
        3.13840873398544e-309,
        173.28064348210066,
        5.562684646268003e-309,
    ]
    var y: List[Float64] = [1.25, 0.5, 8, 2]
    var expected: List[Float64] = [
        1.7976931348621055e308,
        1.797693134862315e308,
        1.7976931348620888e308,
        1.7976931348623143e308,
    ]
    var a = gamma_ratio_many[4](last, y)
    for i in range(len(y)):
        _relative(a[i], expected[i])
        _relative(gamma_ratio(last[i], y[i]), expected[i])
        with assert_raises():
            _ = gamma_ratio(next[i], y[i])
    var caught = False
    last[2] = next[2]
    last[3] = 0
    try:
        _ = gamma_ratio_many[4](last, y)
    except e:
        caught = True
        assert_equal(e, SpecialFunctionError.overflow(2))
    assert_true(caught)
    _relative(
        gamma_delta_ratio(1e15, -20.55031437066112), 1.7976931348621357e308
    )
    _relative(
        gamma_delta_ratio(1e300, -1.0275157185330557), 1.7976931348621477e308
    )
    with assert_raises():
        _ = gamma_delta_ratio(1e15, -20.550314370661123)
    with assert_raises():
        _ = gamma_delta_ratio(1e300, -1.027515718533056)
    _relative(
        signed_log_gamma(2.5599833278516383e305).log_abs, Float64.max_finite
    )
    with assert_raises():
        _ = signed_log_gamma(2.5599833278516387e305)


def test_groups_and_tails() raises:
    var a: List[Float64] = [0]
    var d: List[Float64] = [0]
    var b: List[Float64] = [0]
    var x: List[Float64] = [0]
    for n in range(34):
        comptime for w in [1, 2, 4, 8]:
            var g = signed_log_gamma_many[w](x[1:])
            var r = gamma_ratio_many[w](a[1:], b[1:])
            var lr = log_gamma_ratio_many[w](a[1:], b[1:])
            var shift = gamma_delta_ratio_many[w](a[1:], d[1:])
            var ls = log_gamma_delta_ratio_many[w](a[1:], d[1:])
            assert_equal(len(g), n)
            assert_equal(len(r), n)
            assert_equal(len(shift), n)
            for i in range(n):
                var p = i + 1
                var single = signed_log_gamma(x[p])
                _near(g[i].log_abs, single.log_abs)
                assert_equal(g[i].sign, single.sign)
                _near(lr[i], log_gamma_ratio(a[p], b[p]))
                _near(ls[i], log_gamma_delta_ratio(a[p], d[p]))
                _relative(r[i], gamma_ratio(a[p], b[p]))
                _relative(shift[i], gamma_delta_ratio(a[p], d[p]))
        a.append(Float64(1 + n * 11) / 4)
        d.append(Float64((3 * n + 1) % 13 - 1) / 8)
        b.append(Float64(1 + (21 * n) % 131) / 2)
        x.append(Float64(8 * n + 1) * Float64(1 if n % 2 else -1) / 8)


def test_domain_and_first_fault() raises:
    for bad in [
        Float64(0),
        Float64(-0.0),
        Float64(-1),
        Float64(-9007199254740992),
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
    ]:
        with assert_raises():
            _ = signed_log_gamma(bad)
        with assert_raises():
            _ = gamma_ratio(bad, 1)
        with assert_raises():
            _ = gamma_ratio(1, bad)
    with assert_raises():
        _ = gamma_delta_ratio(1, -1)
    with assert_raises():
        _ = log_gamma_delta_ratio(1, inf[.float64]())
    var x: List[Float64] = [1, 2, 3, 200, -4, 1, nan[.float64](), 0, 1]
    var y = List[Float64](length=len(x), fill=1)
    with assert_raises():
        _ = gamma_ratio_many[4](x, y[:8])
    comptime for w in [1, 2, 4, 8]:
        var caught = 0
        try:
            _ = gamma_ratio_many[w](x, y)
        except e:
            caught += 1
            assert_equal(e, SpecialFunctionError.overflow(3))
        try:
            _ = signed_log_gamma_many[w](x)
        except e:
            caught += 1
            assert_equal(e, SpecialFunctionError.pole(4))
        assert_equal(caught, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
