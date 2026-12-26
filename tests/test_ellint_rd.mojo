from std.collections import ImmSpan
from std.math import inf, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import SpecialFunctionError, ellint_rd, ellint_rd_many
from carlson_model import near, integral


def test_identities_and_derivative() raises:
    for i in range(1, 25):
        var x = Float64(i + 3) / 8
        var y = Float64(29 - i) / 8
        var z = Float64(i % 9 + 5) / 8
        var result = ellint_rd(x, y, z)
        near(result, integral(x, y, z, z))
        near(result, ellint_rd(y, x, z))
        near(ellint_rd(4 * x, 4 * y, 4 * z), result / 8)
        near(
            result + ellint_rd(z, x, y) + ellint_rd(y, z, x),
            3 / sqrt(x * y * z),
        )


def test_equal_arguments() raises:
    for x in [Float64(1e-201), 1e-100, 1, 23, 1e100, 1e200, 1e213, 1e308]:
        near(ellint_rd(x, x, x), 1 / sqrt(x) / x)
        near(ellint_rd(0, x, x), 3 * pi / 4 / sqrt(x) / x)
    near(ellint_rd(1e300, 1e300, 1e-300), 3e-150)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = ellint_rd(1e-300, 1e-300, 1e-300)


def test_batches_and_first_error() raises:
    var x: List[Float64] = [
        0,
        0,
        2,
        4,
        1e-100,
        1e-300,
        1e70,
        1,
        8,
        9,
        0,
        0,
        4,
        1,
    ]
    var y: List[Float64] = [
        1,
        2,
        4,
        5,
        1e-100,
        1e292,
        1e90,
        1,
        8,
        9,
        1,
        2,
        5,
        7,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(x)):
            var a = ImmSpan(x)[1 : 1 + n]
            var b = ImmSpan(y)[1 : 1 + n]
            var values = ellint_rd_many[w](a, b, b)
            assert_equal(len(values), n)
            for i in range(n):
                near(values[i], ellint_rd(a[i], b[i], b[i]))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_rd(0, -1, 0)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_rd(0, 1, 0)
    x[2] = 1e-300
    y[2] = 1e-300
    y[3] = inf[.float64]()
    with assert_raises(error=SpecialFunctionError.overflow(2)):
        _ = ellint_rd_many[8](x, y, y)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_rd_many[4](x, y, ImmSpan(y)[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
