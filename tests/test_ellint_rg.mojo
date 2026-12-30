"""Carlson RG against an independent improper-integral substitution."""

from std.collections import ImmSpan
from std.math import inf, ldexp, nan, nextafter, pi, sqrt
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    ellint_rg,
    ellint_rg_many,
    ellint_2,
    ellint_rc,
)
from carlson_model import near


def _model(x: Float64, y: Float64, z: Float64) -> Float64:
    # t=(u/(1-u))^2 maps the whole half-line to (0,1).
    # At u=0 the transformed integrand tends to zero.
    comptime n = 8192
    var total = Float64(0)
    for i in range(1, n + 1):
        var u = Float64(i) / n
        var v = (1 - u) * (1 - u)
        var a = u * u + x * v
        var b = u * u + y * v
        var c = u * u + z * v
        var term = u * u * u * (x / a + y / b + z / c) / sqrt(a * b * c)
        total += term * Float64(1 if i == n else 2 if i % 2 == 0 else 4)
    return total / (6 * n)


def test_integral_and_permutations() raises:
    for i in range(1, 49):
        var a = Float64(i % 7) / 8
        var b = Float64(1 + (11 * i) % 17) / 8
        var c = Float64(1 + (23 * i) % 61) / 8
        var r = ellint_rg(a, b, c)
        near(r, _model(a, b, c))
        assert_equal(r, ellint_rg(a, c, b))
        assert_equal(r, ellint_rg(b, c, a))
        assert_equal(r, ellint_rg(b, a, c))
        assert_equal(r, ellint_rg(c, a, b))
        assert_equal(r, ellint_rg(c, b, a))
        assert_true(r >= sqrt(min(a, b, c)) and r <= sqrt(max(a, b, c)))


def test_boundaries_and_limits() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = Float64.max_finite
    assert_equal(bitcast[.uint64](ellint_rg(-0.0, 0, -0.0)), UInt64(0))
    for v in [tiny, Float64(1e-300), 0.125, 1, 4, 1e300, peak]:
        assert_equal(ellint_rg(v, v, v), sqrt(v))
        assert_equal(ellint_rg(v, 0, -0.0), sqrt(v) / 2)
        near(ellint_rg(0, v, v), pi * sqrt(v) / 4)
        near(ellint_rg(tiny, v, v), (v * ellint_rc(tiny, v) + sqrt(tiny)) / 2)
    near(ellint_rg(tiny, 1, peak), sqrt(peak) / 2)
    for e in [-1074, -1022, -500, -120, -119, -80, -64, -54, -52]:
        var v = ldexp(Float64(1), Int32(max(e, -1022)))
        if e == -1074:
            v = tiny
        near(ellint_rg(v, v, 1), (1 + v * ellint_rc(1, v)) / 2)
    near(ellint_rg(0, tiny, 2 * tiny), sqrt(tiny) * _model(0, 1, 2))
    near(
        ellint_rg(peak, peak / 4, peak / 8), sqrt(peak) * _model(1, 0.25, 0.125)
    )


def test_homogeneity_and_specializations() raises:
    var r = ellint_rg(1, 2, 7)
    for exponent in [-1022, -800, -200, 0, 200, 800, 1020]:
        var scale = ldexp(Float64(1), Int32(exponent))
        near(ellint_rg(scale, 2 * scale, 7 * scale), sqrt(scale) * r)
    for i in range(65):
        var k = Float64(i) / 64
        near(2 * ellint_rg(0, 1 - k * k, 1), ellint_2(k))
        var x = k + 1
        for y in [Float64(0.125), nextafter(x, 0), x, nextafter(x, 3), 3.0]:
            near(2 * ellint_rg(x, y, y), y * ellint_rc(x, y) + sqrt(x))


def test_unaligned_widths_and_tails() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = Float64.max_finite
    var xs: List[Float64] = [
        99,
        0,
        0,
        0,
        1,
        2,
        2,
        3,
        7,
        0,
        1,
        tiny,
        tiny,
        peak,
        peak,
        0,
        0,
        8,
        2,
        1,
    ]
    var ys: List[Float64] = [
        99,
        0,
        1,
        2,
        1,
        7,
        0,
        3,
        4,
        0,
        1,
        1,
        tiny,
        peak,
        0,
        0,
        tiny,
        1,
        9,
        3,
    ]
    var zs: List[Float64] = [
        99,
        0,
        1,
        0,
        1,
        2,
        5,
        0,
        1,
        6,
        tiny,
        peak,
        2 * tiny,
        0,
        tiny,
        peak,
        tiny,
        0,
        4,
        2,
    ]
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        for n in range(len(xs)):
            var x = ImmSpan(xs)[1 : 1 + n]
            var y = ImmSpan(ys)[1 : 1 + n]
            var z = ImmSpan(zs)[1 : 1 + n]
            var r = ellint_rg_many[w](x, y, z)
            assert_equal(len(r), n)
            for i in range(n):
                assert_equal(r[i], ellint_rg(x[i], y[i], z[i]))


def test_invalid_and_error_precedence() raises:
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = ellint_rg(-1, 0, bad)
    with assert_raises(error=Failure.domain(0)):
        _ = ellint_rg(-bitcast[.float64](UInt64(1)), 0, 0)
    var a = List[Float64](length=13, fill=1)
    var b = a.copy()
    b[12] = nan[.float64]()
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=Failure.length_mismatch()):
            _ = ellint_rg_many[w](a, b, ImmSpan(a)[1:])
        for i in range(12):
            a[i] = -1
            with assert_raises(error=Failure.domain(i)):
                _ = ellint_rg_many[w](a, b, a)
            a[i] = 1
        with assert_raises(error=Failure.nonfinite_argument(12)):
            _ = ellint_rg_many[w](a, b, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
