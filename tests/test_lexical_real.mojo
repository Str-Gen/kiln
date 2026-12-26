from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from std.math import nextafter, nan, inf, isfinite
from std.memory import bitcast
from datastructures import (
    RealField,
    FieldError,
    DecimalError,
    format_scientific,
)


def test_strict_real() raises:
    var reader = RealField()
    for text in ["0", "-0", "1", "12.5", "3.125e2", "-0.001"]:
        assert_equal(reader.convert(text.as_bytes()), atof(text))
    assert_equal(reader.convert(StringSpan("+.25e+1").as_bytes()), 2.5)
    assert_equal(reader.convert(StringSpan("-24.").as_bytes()), -24.0)
    for bad in [
        "",
        ".",
        "+-3",
        "++1",
        "-",
        ".e0",
        "1e-",
        " 2.5",
        "1 ",
        "1E3.0",
        "1.2\x00",
        "-0x0",
        "nan",
        "NaN",
        "-inf",
        "Infinity",
        "1e-324",
        "1e9999",
    ]:
        assert_false(reader.try_convert(bad.as_bytes()))
    with assert_raises(error=FieldError.out_of_range(6)):
        _ = reader.convert(StringSpan("+1e999").as_bytes())
    with assert_raises(error=FieldError.trailing_bytes(4)):
        _ = reader.convert(StringSpan("+2.5e-").as_bytes())


def round_trip(x: Float64) raises:
    var text = format_scientific(x)
    var b = text.as_bytes()
    var sign = Int(b[0] == 45)
    var e = sign + 1
    while b[e] != 101:
        e += 1
    if e > sign + 1:
        assert_equal(b[sign + 1], 46)
        assert_equal(b[e - 1] != 48, True)
    assert_equal(b[e + 1] == 43 or b[e + 1] == 45, True)
    assert_equal(len(b) - e >= 4 and len(b) <= 24, True)
    assert_equal(bitcast[.uint64](RealField().convert(b)), bitcast[.uint64](x))


def test_scientific_digits_and_round_trips() raises:
    assert_equal(format_scientific(-0.0), "-0e+00")
    assert_equal(format_scientific(12500), "1.25e+04")
    assert_equal(format_scientific(0.005), "5e-03")
    assert_equal(format_scientific(nextafter(Float64(0), Float64(1))), "5e-324")
    for x in [
        Float64.max_finite,
        -Float64.max_finite,
        0.0,
        -0.0,
        1.0,
        1e-309,
        1e-299,
        1e15,
        1e20,
        1e200,
    ]:
        round_trip(x)
    var state = UInt64(20261226)
    for _ in range(1024):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = bitcast[.float64](state)
        if isfinite(x):
            round_trip(x)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=DecimalError.nonfinite()):
            _ = format_scientific(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
