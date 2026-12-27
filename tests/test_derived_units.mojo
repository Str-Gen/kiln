from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, pow, nextafter, inf, ldexp
from datastructures import SIQuantity, SI, UnitError


def test_unit_algebra() raises:
    var distance = SI.Length(100)
    var time = SI.Time(4)
    var speed: SI.Velocity = distance / time
    var accel: SI.Acceleration = speed / time
    var force: SI.Force = accel * SI.Mass(2)
    var work: SI.Energy = force * distance
    var power: SI.Power = work / time
    var pressure: SI.Pressure = force / SI.Area(0.5)
    var scalar: SI.Scalar = speed * time / distance
    assert_equal(scalar.value(), 1)
    assert_equal(force.value(), 12.5)
    assert_equal(power.value(), 312.5)
    assert_equal(pressure.value(), 25)
    var f: SI.Frequency = time.power[-1]()
    assert_equal(f.value(), 0.25)
    var all: SIQuantity[1, 1, 1, 1, 1, 1, 1] = (
        distance
        * SI.Mass(1)
        * time
        * SI.Current(1)
        * SI.TemperatureDelta(1)
        * SI.Amount(1)
        * SI.LuminousIntensity(1)
    )
    assert_equal(all.value(), 400)
    var neg: SIQuantity[-1, -1, -1, -1, -1, -1, -1] = all.power[-1]()
    var unit: SI.Scalar = all * neg
    assert_equal(unit.value(), 1)


def test_powers_and_roots() raises:
    for i in range(1, 1024):
        var v = Float64(i) / 16
        var length = SI.Length(v)
        var area: SI.Area = length.power[2]()
        var volume: SI.Volume = length.power[3]()
        assert_equal(area.value(), v * v)
        assert_equal(volume.value(), v * v * v)
        assert_equal(area.root[2]().value(), sqrt(v * v))
        var back: SI.Length = volume.root[3]()
        assert_true(abs(back.value() - v) <= 1e-14 * v)
        assert_true(
            abs(length.power[-3]().value() * pow(v, Float64(3)) - 1) < 1e-14
        )
    var inverse: SIQuantity[-3] = SI.Length(2).power[-3]()
    var zero: SI.Scalar = SI.Time(0).power[0]()
    assert_equal(zero.value(), 1)
    assert_equal(inverse.value(), 0.125)
    assert_true(abs(SI.Volume(-27).root[3]().value() + 3) < 1e-14)


def test_domain_and_scale() raises:
    with assert_raises[UnitError]():
        _ = SI.Length(0).power[-1]()
    with assert_raises[UnitError]():
        _ = SI.Area(-1).root[2]()
    with assert_raises[UnitError]():
        _ = SI.Length(2) / SI.Time(0)
    with assert_raises[UnitError]():
        _ = SI.Length(1e200) * SI.Mass(1e200)
    with assert_raises[UnitError]():
        _ = SI.Length(1e-200).power[2]()
    assert_equal(SI.Length(-1).power[1024]().value(), 1)


def test_exact_extreme_factors() raises:
    for e in [-1074, -1020, -510, 0, 510, 1023]:
        var v = ldexp(Float64(1), Int32(e // 3))
        var volume = SI.Length(v).power[3]()
        assert_true(abs(volume.root[3]().value() / v - 1) < 5e-14)
    var huge = nextafter(inf[.float64](), Float64(0))
    assert_equal(SI.Length(huge).power[1]().value(), huge)
    assert_equal(SI.Length(huge).root[1]().value(), huge)
    assert_equal(SI.Length(huge).power[-1]().value(), 1 / huge)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
