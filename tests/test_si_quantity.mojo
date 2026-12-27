from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter
from std.sys import size_of
from datastructures import SI, SIQuantity, UnitError


def test_seven_independent_dimensions() raises:
    var length: SIQuantity[1] = SI.Length(3)
    var mass: SIQuantity[0, 1] = SI.Mass(4)
    var t: SIQuantity[0, 0, 1] = SI.Time(2)
    var current: SIQuantity[0, 0, 0, 1] = SI.Current(5)
    var delta: SIQuantity[0, 0, 0, 0, 1] = SI.TemperatureDelta(6)
    var amount: SIQuantity[0, 0, 0, 0, 0, 1] = SI.Amount(7)
    var light: SIQuantity[0, 0, 0, 0, 0, 0, 1] = SI.LuminousIntensity(8)
    assert_equal(length.value() + mass.value() + t.value(), 9)
    assert_equal(
        current.value() + delta.value() + amount.value() + light.value(), 26
    )
    assert_equal(size_of[SI.Length](), size_of[Float64]())
    assert_equal(
        size_of[SIQuantity[3, -4, -1, 1, 1, -2, 7]](), size_of[Float64]()
    )


def test_arithmetic_and_order() raises:
    for i in range(-512, 513):
        var a = Float64(i) / 8
        var b = Float64(4 * i + 1) / 2
        var p = SI.Length(a)
        var q = SI.Length(b)
        assert_equal((p + q).value(), a + b)
        assert_equal((p - q).value(), a - b)
        assert_equal((p * b).value(), a * b)
        assert_equal((p / b).value(), a / b)
        assert_equal((-p).value(), -a)
        assert_equal(p < q, a < b)
        assert_equal(p == q, a == b)
        assert_equal(p.value(), a)
    assert_true(SI.Length(-1) < SI.Length(0))
    assert_equal(String(SI.Power(10)), "10.0 m^2 kg s^-3")
    assert_equal(String(SI.Scalar(1)), "1.0")
    assert_equal(
        String(SIQuantity[0, 0, 0, 1, -1, 2, -1](2)), "2.0 A K^-1 mol^2 cd^-1"
    )


def test_nonfinite_and_limits() raises:
    var positive = inf[.float64]()
    var huge = nextafter(positive, Float64(0))
    var tiny = nextafter(Float64(0), Float64(1))
    for value in [nan[.float64](), positive, -positive]:
        with assert_raises[UnitError]():
            _ = SI.Length(value)
        with assert_raises[UnitError]():
            _ = SI.Length(1) * value
        with assert_raises[UnitError]():
            _ = SI.Length(1) / value
    with assert_raises[UnitError]():
        _ = SI.Length(1) / 0
    with assert_raises[UnitError]():
        _ = SI.Time(huge) + SI.Time(huge)
    with assert_raises[UnitError]():
        _ = SI.Length(tiny) / 2
    assert_equal((SI.Length(huge) * 0).value(), 0)
    assert_equal((SI.Length(tiny) * 1).value(), tiny)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
