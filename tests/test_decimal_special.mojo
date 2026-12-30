"""Exact signs, payloads, scales and finite bridges for extended decimal64."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    Decimal64,
    Decimal64Error,
    ExtendedDecimal64,
    DecimalKind,
    DecimalSpecialError,
)

comptime D = ExtendedDecimal64


def _roundtrip(x: D) raises:
    var s = String(x)
    var y = D.parse(s)
    assert_true(x.same_representation(y))
    assert_true(x.same_representation(-(-y)))
    assert_false(x.same_representation(-y))
    assert_equal(String(y), s)


def test_signed_zero_and_quantum() raises:
    for e in [Int.min, -399, -398, -7, -6, -2, 0, 1, 369, 370, Int.max]:
        for negative in [False, True]:
            var z = D.zero(e, negative=negative)
            var finite = Decimal64(0, e)
            assert_equal(z.is_negative(), negative)
            assert_true(
                z.same_representation(D(finite, negative_zero=negative))
            )
            assert_equal(z.as_finite().value().exponent(), finite.exponent())
            assert_equal(z.as_finite().value().coefficient(), 0)
            assert_equal(z.kind(), DecimalKind.finite)
            assert_false(Bool(z.payload()))
            _roundtrip(z)
    assert_equal(String(D.zero(-2, negative=True)), "-0.00")
    assert_true(
        D.parse("-0.000").same_representation(D.zero(-3, negative=True))
    )
    assert_true(
        D.parse("-4e-399").same_representation(D.zero(-398, negative=True))
    )
    assert_false(D.zero().same_representation(D.zero(-1)))


def test_infinities_and_range() raises:
    for token in [
        "Inf",
        "INF",
        "+inFinitY",
        "1e385",
        "1e999999999999999999999999",
    ]:
        var x = D.parse(token)
        assert_equal(x.kind(), DecimalKind.infinity)
        assert_true(x.same_representation(D.infinity()))
        assert_false(Bool(x.as_finite()))
        assert_false(Bool(x.payload()))
        assert_equal(String(x), "Infinity")
        _roundtrip(x)
        _roundtrip(-x)
    for token in ["-Inf", "-INFINITY", "-1e385"]:
        assert_true(
            D.parse(token).same_representation(D.infinity(negative=True))
        )
    assert_equal(String(-D.infinity()), "-Infinity")
    with assert_raises(error=Decimal64Error.overflow):
        _ = Decimal64.parse("1e385")
    with assert_raises(error=Decimal64Error.invalid_syntax):
        _ = Decimal64.parse("-Infinity")


def test_payloads() raises:
    for signal in [False, True]:
        for negative in [False, True]:
            for payload in [0, 1, 9, 10, 7000, 999999999999999]:
                var x = D.nan(payload, negative=negative, signaling=signal)
                assert_equal(
                    x.kind(),
                    DecimalKind.signaling_nan if signal else DecimalKind.quiet_nan,
                )
                assert_equal(x.is_negative(), negative)
                assert_equal(x.payload().value(), payload)
                assert_false(Bool(x.as_finite()))
                _roundtrip(x)
    assert_equal(String(D.parse("+nAn000")), "NaN")
    assert_equal(String(D.parse("-SnaN0000042")), "-sNaN42")
    assert_false(D.nan().same_representation(D.nan(1)))
    assert_false(D.nan().same_representation(D.nan(signaling=True)))


def test_finite_bridge_and_rounding() raises:
    for s in [
        "1.2300",
        "+12345678901234565",
        "-12345678901234575",
        "-1e-398",
        "9.999999999999999e384",
        "-0.0",
        "1e-420",
        ".15",
        "-1.",
    ]:
        var old = Decimal64.parse(s)
        var a = D.parse(s)
        var b = D(old, negative_zero=StringSpan(s).as_bytes()[0] == 45)
        assert_true(a.same_representation(b))
        assert_equal(a.as_finite().value().coefficient(), old.coefficient())
        assert_equal(a.as_finite().value().exponent(), old.exponent())
        _roundtrip(a)
    assert_false(D(Decimal64(2), negative_zero=True).is_negative())
    assert_false(D.parse("1.0").same_representation(D.parse("1.00")))


def test_reject_invalid_fields() raises:
    for text in [
        "",
        "-",
        "++Inf",
        "infin",
        "sNa",
        "Nan-4",
        "snan+",
        "NaN(3)",
        "NaN1_2",
        "NaN2.0",
        "SNAN ",
        " inf",
        "1e385x",
        "Infinity0",
        "NaNπ",
        "-0\0",
        "∞",
    ]:
        with assert_raises(error=DecimalSpecialError.invalid_syntax):
            _ = D.parse(text)
    for x in [Int.min, -1, 1000000000000000, Int.max]:
        with assert_raises(error=DecimalSpecialError.invalid_payload):
            _ = D.nan(x)
    for text in ["NaN1000000000000000", "-sNaN0000000000000000"]:
        with assert_raises(error=DecimalSpecialError.invalid_payload):
            _ = D.parse(text)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
