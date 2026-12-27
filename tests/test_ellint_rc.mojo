from std.collections import ImmSpan
from std.math import atan, asinh, inf, log, nan, nextafter, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import SpecialFunctionError, ellint_rc, ellint_rc_many
from carlson_model import near, integral


def test_limits_and_principal_values() raises:
    for x in [
        Float64(4.9406564584124654e-324),
        1e-300,
        0.25,
        1,
        13,
        1e300,
        Float64.max_finite,
    ]:
        near(ellint_rc(x, x), 1 / sqrt(x))
        near(ellint_rc(0, x), pi / (2 * sqrt(x)))
        near(ellint_rc(x, -x), asinh(Float64(1)) / sqrt(Float64(2)) / sqrt(x))
    assert_equal(ellint_rc(0, -1), 0)
    near(ellint_rc(1, 2), atan(Float64(1)))
    near(ellint_rc(2, 1), asinh(Float64(1)))
    near(ellint_rc(1, nextafter(Float64(1), Float64(2))), 1)
    var small = Float64(4.9406564584124654e-324)
    var large = Float64(1e308)
    near(
        ellint_rc(large, small),
        (log(Float64(2)) + 0.5 * (log(large) - log(small))) / sqrt(large),
    )
    near(ellint_rc(small, -large), 0)


def test_integrals() raises:
    for i in range(1, 24):
        var x = Float64(i + 5) / 8
        var y = Float64(31 - i) / 8
        near(ellint_rc(x, y), integral(x, y, y))


def test_batches_and_errors() raises:
    var a: List[Float64] = [0, 0, 1, 3, 7, 1e-300, 1e190, 1, 8, 2, 1, 4, 0, 0]
    var b: List[Float64] = [
        0,
        3,
        -4,
        5,
        7,
        1e190,
        1e-300,
        0.5,
        -4,
        3,
        5,
        7,
        9,
        1,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(a)):
            var values = ellint_rc_many[w](
                ImmSpan(a)[1 : 1 + n], ImmSpan(b)[1 : 1 + n]
            )
            assert_equal(len(values), n)
            for i in range(n):
                near(values[i], ellint_rc(a[i + 1], b[i + 1]))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_rc(-1, 0)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_rc(2, -0.0)
    a[0] = 1
    b[0] = 1
    a[5] = inf[.float64]()
    b[6] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(5)):
        _ = ellint_rc_many[8](a, b)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_rc_many[2](a, ImmSpan(b)[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
