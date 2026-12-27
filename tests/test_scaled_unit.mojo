from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nan, nextafter, ldexp
from datastructures import SI, ScaledUnit, UnitError, QuantityValue


struct Points(ImplicitlyCopyable, QuantityValue):
    var _v: Float64

    def __init__(out self, value: Float64) raises UnitError:
        self._v = value

    def value(self) -> Float64:
        return self._v


def test_prefixes_and_directions() raises:
    var km = ScaledUnit[SI.Length](1000)
    var cm = ScaledUnit[SI.Length](0.01)
    var hour = ScaledUnit[SI.Time](3600)
    var ms = ScaledUnit[SI.Time](0.001)
    var mg = ScaledUnit[SI.Mass](1e-6)
    var carat = ScaledUnit[SI.Mass](0.0002)
    assert_equal(km.quantity(0.25).value(), 250)
    assert_equal(cm.reading(km.quantity(1.25)), 125000)
    assert_equal(hour.convert(2.5, ms), 9000000)
    assert_true(abs(carat.convert(1, mg) - 200) < 1e-12)
    var points = ScaledUnit[Points](2)
    assert_equal(points.reading(Points(512)), 256)
    for i in range(-500, 501):
        var x = Float64(i) / 32
        assert_true(abs(cm.convert(km.convert(x, cm), km) - x) < 1e-13)
        assert_equal(km.convert(x, km), x)


def test_intermediate_range_and_subnormals() raises:
    var small = ScaledUnit[SI.Length](1e-300)
    var big = ScaledUnit[SI.Length](1e300)
    assert_true(abs(big.convert(1e-300, small) / 1e300 - 1) < 1e-14)
    assert_true(abs(small.convert(1e300, big) / 1e-300 - 1) < 1e-14)
    assert_equal(big.convert(1e300, big), 1e300)
    assert_equal(small.convert(1e-300, small), 1e-300)
    var least = nextafter(Float64(0), Float64(1))
    var quantum = ScaledUnit[SI.Length](least)
    var twice = ScaledUnit[SI.Length](least * 2)
    assert_equal(quantum.convert(2, twice), 1)
    assert_equal(twice.convert(least, quantum), 2 * least)
    assert_equal(quantum.convert(3 * least, twice), 2 * least)
    assert_equal(quantum.quantity(1).value(), least)
    assert_equal(quantum.reading(SI.Length(least * 4)), 4)
    for j in range(-1000, 1000, 13):
        var source = ScaledUnit[SI.Mass](ldexp(Float64(1), Int32(j)))
        var to = ScaledUnit[SI.Mass](ldexp(Float64(1), Int32(j + 1)))
        assert_equal(source.convert(-17.5, to), -8.75)


def test_invalid_factors_and_unrepresentable_results() raises:
    var u = ScaledUnit[SI.Mass](3)
    for x in [Float64(0), -0.01, nan[.float64](), inf[.float64]()]:
        with assert_raises[UnitError]():
            _ = ScaledUnit[SI.Time](x)
    with assert_raises[UnitError]():
        _ = u.quantity(inf[.float64]())
    with assert_raises[UnitError]():
        _ = u.convert(nan[.float64](), u)
    with assert_raises[UnitError]():
        _ = u.quantity(1e308)
    with assert_raises[UnitError]():
        _ = u.reading(SI.Mass(nextafter(Float64(0), Float64(1))))
    assert_equal(u.convert(0, ScaledUnit[SI.Mass](1e-300)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
