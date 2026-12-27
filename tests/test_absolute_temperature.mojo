from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nan, nextafter
from datastructures import SI, ScaledUnit, AbsoluteTemperature, UnitError


def near(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 1e-12 * max(1.0, abs(y)))


def test_fixed_points() raises:
    var zero = AbsoluteTemperature(0)
    assert_equal(zero, AbsoluteTemperature.from_celsius(-273.15))
    assert_equal(zero, AbsoluteTemperature.from_fahrenheit(-459.67))
    near(zero.celsius(), -273.15)
    near(zero.fahrenheit(), -459.67)
    var ice = AbsoluteTemperature.from_celsius(0)
    near(ice.kelvin(), 273.15)
    near(ice.fahrenheit(), 32)
    near(AbsoluteTemperature.from_fahrenheit(-40).celsius(), -40)
    var boil = AbsoluteTemperature.from_fahrenheit(212)
    near(boil.celsius(), 100)
    assert_true(ice < boil)
    var span: SI.TemperatureDelta = boil - ice
    near(span.value(), 100)
    near((ice + span).kelvin(), boil.kelvin())
    near((boil - span).kelvin(), ice.kelvin())


def test_difference_conversion_and_round_trips() raises:
    var f = ScaledUnit[SI.TemperatureDelta](5.0 / 9)
    for i in range(-270, 1600):
        var c = Float64(i)
        var t = AbsoluteTemperature.from_celsius(c)
        near(t.celsius(), c)
        near(t.fahrenheit(), c * 1.8 + 32)
        near(AbsoluteTemperature.from_fahrenheit(t.fahrenheit()).celsius(), c)
        near((t + f.quantity(18)).celsius(), c + 10)
        near(f.reading((t + SI.TemperatureDelta(5)) - t), 9)


def test_zero_limit_and_nonfinite() raises:
    var t = AbsoluteTemperature(0)
    with assert_raises[UnitError]():
        _ = t - SI.TemperatureDelta(1)
    with assert_raises[UnitError]():
        _ = AbsoluteTemperature.from_celsius(
            nextafter(Float64(-273.15), Float64(-274))
        )
    with assert_raises[UnitError]():
        _ = AbsoluteTemperature.from_fahrenheit(-460)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises[UnitError]():
            _ = AbsoluteTemperature(x)
        with assert_raises[UnitError]():
            _ = AbsoluteTemperature.from_fahrenheit(x)
    with assert_raises[UnitError]():
        _ = AbsoluteTemperature(1.7e308).fahrenheit()
    near(
        AbsoluteTemperature.from_fahrenheit(1.7e308).kelvin(),
        1.7e308 * (5.0 / 9),
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
