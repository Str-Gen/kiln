"""AGM identities, extreme magnitude ratios, lane independence and errors."""

from std.math import inf, ldexp, log, nan, nextafter, pi, sqrt
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    agm,
    agm_many,
    ellint_1,
    ellint_rf,
    float_distance,
)


def near(a: Float64, b: Float64, ulps: Int = 8) raises:
    assert_true(abs(float_distance(a, b)) <= Int128(ulps))


def test_elliptic_and_gauss_identities() raises:
    for i in range(129):
        var k = Float64(i) / 129
        var g = sqrt((1 - k) * (1 + k))
        near(agm(1, g), (pi / 2) / ellint_1(k))
        var x = 0.5 + Float64(i) / 16
        var y = Float64(1) / (1 + x)
        near(agm(x, y), (pi / 2) / ellint_rf(0, x * x, y * y), 20)
        near(agm(x, y), agm((x + y) / 2, sqrt(x * y)))
        assert_equal(agm(x, y), agm(y, x))
        assert_true(min(x, y) <= agm(x, y) and agm(x, y) <= max(x, y))


def test_zero_diagonal_and_subnormals() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var top = Float64.max_finite
    for x in [
        Float64(0),
        -0.0,
        tiny,
        2 * tiny,
        1e-308,
        1e-290,
        0.5,
        1e300,
        top,
    ]:
        assert_equal(bitcast[.uint64](agm(x, -0.0)), UInt64(0))
        assert_equal(bitcast[.uint64](agm(-0.0, x)), UInt64(0))
        assert_equal(agm(x, x), x)
    assert_equal(agm(tiny, 2 * tiny), tiny)
    assert_equal(agm(tiny, 3 * tiny), 2 * tiny)
    var adjacent = nextafter(top, Float64(0))
    assert_true(agm(adjacent, top) >= adjacent and agm(adjacent, top) <= top)


def test_scaling_and_extreme_ratios() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var top = Float64.max_finite
    var log_two = log(Float64(2))
    # K(sqrt(1-r^2)) = log(4/r) + O(r^2 * log(4/r)).
    near(agm(1, tiny), (pi / 2) / (1076 * log_two))
    near(agm(top, tiny), top * ((pi / 2) / (2100 * log_two)))
    for gap in [0, 1, 2, 7, 67, 170, 380, 701, 1000]:
        var small = ldexp(Float64(1), Int32(-gap))
        var m = agm(1, small)
        for e in [-1022 + gap, -500 + gap, 0, 511, 1023]:
            var a = ldexp(Float64(1), Int32(e))
            var b = ldexp(Float64(1), Int32(e - gap))
            near(agm(a, b), a * m)
            assert_equal(agm(a, b), agm(b, a))


def test_widths_and_tails() raises:
    var s = UInt64(20261230)
    var a: List[Float64] = [nan[.float64]()]
    var b: List[Float64] = [inf[.float64]()]
    for i in range(2047):
        s = 6364136223846793005 * s + 1442695040888963407
        var e = UInt64(i) << 52
        var f = UInt64((i * 41 + 387) % 2047) << 52
        var x = bitcast[.float64](e | (s & 0xFFFFFFFFFFFFF))
        var y = bitcast[.float64](f | ((s >> 9) & 0xFFFFFFFFFFFFF))
        a.append(x)
        b.append(0 if i % 19 == 0 else x if i % 29 == 0 else y)
    a.append(nan[.float64]())
    b.append(-1)
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 2047]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var r = agm_many[w](a[1 : n + 1], b[1 : n + 1])
            assert_equal(len(r), n)
            for i in range(n):
                var x = a[i + 1]
                var y = b[i + 1]
                assert_equal(r[i], agm(y, x))
                assert_true(min(x, y) <= r[i] and r[i] <= max(x, y))


def test_first_error() raises:
    with assert_raises(error=Failure.domain(0)):
        _ = agm(0, -1)
    with assert_raises(error=Failure.nonfinite_argument(0)):
        _ = agm(inf[.float64](), -1)
    for i in range(17):
        var a = List[Float64](length=18, fill=1)
        var b = a.copy()
        a[i + 1] = -inf[.float64]()
        b[i] = -1
        comptime for w in [1, 2, 4, 8]:
            with assert_raises(error=Failure.domain(i)):
                _ = agm_many[w](a, b)
            with assert_raises(error=Failure.length_mismatch()):
                _ = agm_many[w](a, b[1:])
        a[i] = nan[.float64]()
        with assert_raises(error=Failure.nonfinite_argument(i)):
            _ = agm_many[8](a, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
