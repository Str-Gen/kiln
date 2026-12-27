from std.collections import ImmSpan
from std.math import log, nan, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import (
    SpecialFunctionError,
    ellint_rf,
    ellint_rf_many,
    ellint_rc,
)
from carlson_model import near, integral


def test_symmetry_and_defining_integral() raises:
    for i in range(1, 25):
        var x = Float64(i + 3) / 8
        var y = Float64(29 - i) / 8
        var z = Float64(i % 9 + 5) / 8
        var expected = integral(x, y, z)
        near(ellint_rf(x, y, z), expected)
        near(ellint_rf(z, x, y), expected)
        near(ellint_rf(y, x, z), expected)
        near(ellint_rf(4 * x, 4 * y, 4 * z), expected / 2)
        near(ellint_rf(x, y, y), ellint_rc(x, y))


def test_singular_limits_and_scales() raises:
    var tiny = Float64(4.9406564584124654e-324)
    for x in [tiny, 1e-300, 1, 2, 1e300, Float64.max_finite]:
        near(ellint_rf(0, x, x), pi / (2 * sqrt(x)))
        near(ellint_rf(x, x, x), 1 / sqrt(x))
    near(ellint_rf(tiny, tiny, 1e308), ellint_rc(1e308, tiny))
    near(
        ellint_rf(0, tiny, 1e308),
        (log(Float64(4)) + 0.5 * (log(Float64(1e308)) - log(tiny))) / 1e154,
    )


def test_batched_extremes() raises:
    var a: List[Float64] = [
        0,
        0,
        2,
        4,
        1e-305,
        1e-305,
        1e300,
        1,
        8,
        9,
        0,
        0,
        4,
        1,
    ]
    var b: List[Float64] = [
        1,
        2,
        4,
        5,
        1e-304,
        1e292,
        1e296,
        1,
        8,
        9,
        1,
        2,
        5,
        7,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(a)):
            var x = ImmSpan(a)[1 : 1 + n]
            var y = ImmSpan(b)[1 : 1 + n]
            var v = ellint_rf_many[w](x, y, y)
            assert_equal(len(v), n)
            for j in range(n):
                near(v[j], ellint_rc(x[j], y[j]))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_rf(0, 0, -1)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_rf(0, 1, 0)
    b[7] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(7)):
        _ = ellint_rf_many[4](a, b, b)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_rf_many[8](ImmSpan(a)[1:], b, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
