"""Signed results and exact fused underflow for extended decimal64."""

from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    Decimal64,
    DecimalKind,
    ExtendedDecimal64 as D,
    BigInt,
)
from decimal64_model import rounded


def _same(x: D, y: D) raises:
    assert_true(x.same_representation(y), String(x, " versus ", y))


def _value(x: D, y: D) raises:
    if y.is_nan():
        _same(x, y)
    else:
        assert_equal(x.numeric_compare(y).value(), 0)
        assert_equal(x.is_negative(), y.is_negative())


def test_complete_sign_tables() raises:
    var n = D.infinity(negative=True)
    var m = D(Decimal64(-1))
    var z = D.zero(negative=True)
    var p = D.zero()
    var u = D(Decimal64(1))
    var f = D.infinity()
    var q = D.nan()
    var t = D(Decimal64(2))
    var v = [n, m, z, p, u, f]
    var sums = [
        [n, n, n, n, n, q],
        [n, -t, m, m, p, f],
        [n, m, z, p, u, f],
        [n, m, p, p, u, f],
        [n, p, u, u, t, f],
        [q, f, f, f, f, f],
    ]
    var products = [
        [f, f, q, q, n, n],
        [f, u, p, z, m, n],
        [q, p, p, z, z, q],
        [q, z, z, p, p, q],
        [n, m, z, p, u, f],
        [n, n, q, q, f, f],
    ]
    var ratios = [
        [q, f, f, n, n, q],
        [p, u, f, n, m, z],
        [p, p, q, q, z, z],
        [z, z, q, q, p, p],
        [z, m, n, f, u, p],
        [q, n, n, f, f, q],
    ]
    for i in range(6):
        for j in range(6):
            var x = v[i]
            var y = v[j]
            _value(x + y, sums[i][j])
            _value(x - y, sums[i][5 - j])
            _value(x * y, products[i][j])
            _value(x / y, ratios[i][j])
            for k in range(6):
                # These tiny products are exact. Include all infinite cases.
                var expected = products[i][j]
                if not expected.is_nan():
                    for h in range(6):
                        if expected.same_representation(v[h]):
                            expected = sums[h][k]
                            break
                _value(x.fma(y, v[k]), expected)


def test_diagnostics_and_precedence() raises:
    var q = D.nan(4, negative=True)
    var r = D.nan(5)
    var s = D.nan(6, signaling=True)
    var t = D.nan(7, negative=True, signaling=True)
    var quiet_s = D.nan(6)
    var quiet_t = D.nan(7, negative=True)
    var a = [q, q, s, t, t, q, D.zero(), D.infinity(), D.infinity()]
    var b = [r, t, t, s, r, q, t, q, s]
    var expected = [
        q,
        quiet_t,
        quiet_s,
        quiet_t,
        quiet_t,
        q,
        quiet_t,
        q,
        quiet_s,
    ]
    for i in range(len(a)):
        var x = a[i]
        var y = b[i]
        _same(x + y, expected[i])
        _same(x - y, expected[i])
        _same(x * y, expected[i])
        _same(x / y, expected[i])
        _same(x.fma(y, D.zero()), expected[i])
        _same(D.zero().fma(x, y), expected[i])
    _same(q.fma(r, t), quiet_t)
    _same(s.fma(r, t), quiet_s)
    _same(D.infinity().fma(D.zero(), q), q)
    _same(D.infinity().fma(D.zero(), s), quiet_s)
    assert_equal(t.kind(), DecimalKind.signaling_nan)


def test_all_nan_priorities() raises:
    for i in range(3):
        for j in range(3):
            for k in range(3):
                var ranks = [i, j, k]
                var priority = max(i, max(j, k))
                if not priority:
                    continue
                var args = List[D]()
                var expected = D.zero()
                for h in range(3):
                    var x = D.infinity() if h == 1 else D.zero()
                    if ranks[h]:
                        x = D.nan(
                            100 + h, negative=h != 1, signaling=ranks[h] == 2
                        )
                    args.append(x)
                    if ranks[h] == priority and not expected.is_nan():
                        expected = D.nan(100 + h, negative=h != 1)
                _same(args[0].fma(args[1], args[2]), expected)


def test_signs_and_scales() raises:
    for a in [False, True]:
        for b in [False, True]:
            var x = D.zero(-3, negative=a)
            var y = D.zero(-2, negative=b)
            var z = D(Decimal64(-3 if b else 3, -2))
            _same(x + y, D.zero(-3, negative=a and b))
            _same(x - y, D.zero(-3, negative=a and not b))
            _same(x * y, D.zero(-5, negative=a != b))
            _same(x / z, D.zero(-1, negative=a != b))
            _same(z / D.infinity(negative=a), D.zero(-398, negative=a != b))
            for c in [False, True]:
                var add = D.zero(-1, negative=c)
                _same(x.fma(y, add), D.zero(-5, negative=(a != b) and c))
    _same(D.parse("-0.01") + D.parse("0.0100"), D.zero(-4))
    _same(D.parse("-2.30") - D.parse("-2.3"), D.zero(-2))


def test_overflow_underflow_and_fusion() raises:
    var maximum = D(Decimal64(9999999999999999, 369))
    var tiny = D(Decimal64(1, -398))
    var two = D(Decimal64(2))
    var half = D(Decimal64(5, -1))
    for sign in [False, True]:
        var x = -maximum if sign else maximum
        var y = -tiny if sign else tiny
        var inf = D.infinity(negative=sign)
        var zero = D.zero(-398, negative=sign)
        _same(x + x, inf)
        _same(x - (-x), inf)
        _same(x * two, inf)
        _same(x / half, inf)
        _same(x.fma(two, x), inf)
        _same(x.fma(two, -x), x)
        _same(y * half, zero)
        _same(y / two, zero)
        _same(y.fma(tiny, D.zero()), zero)
        _same(y.fma(half, -y), -zero)
        _same(y.fma(two, -(y + y)), D.zero(-398))
    var a = D.parse("1.000000000000001")
    var b = D.parse("0.999999999999999")
    var c = D.parse("-1")
    _same(a.fma(b, c), D(Decimal64(-1, -30)))
    assert_equal((a * b + c).numeric_compare(D.zero()).value(), 0)


def test_fused_cancellation_tiny_residuals() raises:
    # Form (a * b + 100*c) * 10^-400, so the exact signed residual
    # determines the sign even when it rounds to zero.
    for a in range(-39, 40):
        for b in [-101, -50, -1, 0, 1, 50, 99, 101]:
            var c = -(a * b // 100)
            for k in [c - 1, c]:
                var x = D(Decimal64(a, -201))
                var y = D(Decimal64(b, -199))
                var z = D(Decimal64(k, -398))
                var r = x.fma(y, z)
                var n = a * b + 100 * k
                rounded(r.as_finite().value(), BigInt(n), -400)
                assert_equal(r.is_negative(), n < 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
