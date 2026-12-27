from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nextafter
from datastructures import sinhc, sinhc_many, SpecialFunctionError


def test_limits() raises:
    assert_equal(sinhc(0), 1.0)
    assert_equal(sinhc(-0.0), 1.0)
    assert_equal(sinhc(1e-200), 1.0)
    assert_true(abs(sinhc(0.125) - 1.0026062019289237) < 5e-16)
    assert_true(abs(sinhc(0.25) - 1.0104492672326733) < 5e-16)
    assert_true(abs(sinhc(1) - 1.1752011936438014) < 5e-16)
    assert_true(abs(sinhc(710) / 1.5732357508181063e305 - 1) < 5e-15)
    assert_true(abs(sinhc(-715) / 2.318560983669101e307 - 1) < 5e-15)
    assert_true(abs(sinhc(717) / 1.7084189235206158e308 - 1) < 5e-15)


def test_symmetry_and_series() raises:
    var x: List[Float64] = [
        nextafter(Float64(0.25), Float64(0)),
        nextafter(Float64(0.25), Float64(1)),
        0,
        1e-90,
        0.25,
    ]
    for k in range(-65, 66):
        x.append(Float64(k) / 8)
    comptime for w in [1, 2, 4, 8]:
        var values = sinhc_many[w](x)
        for i in range(len(x)):
            var a = x[i]
            assert_true(abs(values[i] - sinhc(-a)) <= 3e-15 * values[i])
            var sum = Float64(1)
            var term = Float64(1)
            for k in range(1, 33):
                term *= a * a / Float64(2 * k * (2 * k + 1))
                sum += term
            assert_true(abs(values[i] - sum) <= 3e-15 * sum)


def test_errors() raises:
    var x: List[Float64] = [0, -0.5, -717, 718, inf[.float64]()]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.overflow(3)):
            _ = sinhc_many[w](x)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = sinhc(inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
