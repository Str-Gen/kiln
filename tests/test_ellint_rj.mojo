from std.collections import ImmSpan
from std.math import inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import (
    SpecialFunctionError,
    ellint_rj,
    ellint_rj_many,
    ellint_rc,
    ellint_rf,
    ellint_rd,
)
from carlson_model import near, integral


def test_defining_integrals_and_reductions() raises:
    for i in range(1, 25):
        var x = Float64(i + 3) / 8
        var y = Float64(29 - i) / 8
        var z = Float64(i % 9 + 5) / 8
        var p = Float64(2 * i + 6) / 16
        var result = ellint_rj(x, y, z, p)
        near(result, integral(x, y, z, p))
        near(result, ellint_rj(z, x, y, p))
        near(result, ellint_rj(y, x, z, p))
        near(ellint_rj(4 * x, 4 * y, 4 * z, 4 * p), result / 8)
        near(ellint_rj(x, y, z, z), ellint_rd(x, y, z))
        near(
            ellint_rj(x, x, x, -p),
            3 * (ellint_rc(x, -p) - 1 / sqrt(x)) / (x + p),
            1,
        )
        near(ellint_rj(x, y, z, -p), ellint_rj(z, x, y, -p), 1)


def test_exponent_gaps() raises:
    for x in [Float64(1e-201), 1e-100, 1, 23, 1e100, 1e200, 1e213, 1e308]:
        near(ellint_rj(x, x, x, x), 1 / sqrt(x) / x)
    near(ellint_rj(1e-300, 1e-300, 1e-300, 1e300), 3e-150)
    near(ellint_rj(1e300, 1e300, 1e-300, 1e-300), 3e-150)
    near(ellint_rj(1, 1, 1, 1e300), 3e-300)
    near(ellint_rj(1, 2, 3, 1e100), 3 * ellint_rf(1, 2, 3) / 1e100)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = ellint_rj(1e-300, 1e-300, 1e-300, 1e-300)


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
    var p: List[Float64] = [
        1,
        -1,
        4,
        1,
        1e-101,
        1e292,
        1e80,
        -2,
        7,
        -4,
        2,
        9,
        1,
        2,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(x)):
            var a = ImmSpan(x)[1 : 1 + n]
            var b = ImmSpan(y)[1 : 1 + n]
            var c = ImmSpan(p)[1 : 1 + n]
            var values = ellint_rj_many[w](a, b, b, c)
            assert_equal(len(values), n)
            for i in range(n):
                near(values[i], ellint_rj(a[i], b[i], b[i], c[i]))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_rj(1, 2, -1, 0)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_rj(0, 2, 0, 3)
    p[6] = 0
    p[7] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.pole(6)):
        _ = ellint_rj_many[8](x, y, y, p)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_rj_many[4](x, y, y, ImmSpan(p)[1:])


def test_principal_value_cancellation() raises:
    # Negative-p fixtures computed with Boost.Math at 750 decimal digits.
    # In the first two, q^2 == x*y. Removing the pole leaves a small
    # finite remainder even if the other terms round to equal magnitudes.
    var x: List[Float64] = [
        1.4981364335015035e-95,
        4.3135914667441024e68,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
    ]
    var y: List[Float64] = [
        6.162975822039155e-33,
        3.022314549036573e23,
        0.9999999999999999,
        1,
        1,
        1,
        1,
        1,
        1,
    ]
    var z: List[Float64] = [
        68719476736,
        1.3349918974505688e95,
        1.7976931348623157e308,
        1,
        1,
        1,
        1,
        1,
        1,
    ]
    var p: List[Float64] = [
        -3.0385816786431356e-64,
        -1.1417981541647679e46,
        -0.9999999999999999,
        1,
        1,
        1,
        1,
        1,
        1,
    ]
    var expected: List[Float64] = [
        -4.2004997622820937e-15,
        -9.6514434163755451e-142,
        3.1051581019792861e-171,
        1,
        1,
        1,
        1,
        1,
        1,
    ]
    comptime for w in [1, 2, 4, 8]:
        var actual = ellint_rj_many[w](x, y, z, p)
        for i in range(len(x)):
            near(actual[i], expected[i])
            near(ellint_rj(z[i], x[i], y[i], p[i]), expected[i])
    p[8] = inf[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(8)):
        _ = ellint_rj_many[8](x, y, z, p)
    x[7] = 1e-302
    y[7] = 1e-302
    z[7] = 1e-302
    p[7] = -1e-302
    with assert_raises(error=SpecialFunctionError.overflow(7)):
        _ = ellint_rj_many[8](x, y, z, p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
