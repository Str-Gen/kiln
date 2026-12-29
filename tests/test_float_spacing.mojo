"""Exact spacing on both sides of every power of two."""

from std.math import inf, ldexp, nan, nextafter, ulp
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    SpecialFunctionError as Failure,
    float_spacing,
    float_spacing_many,
)


def test_power_boundaries() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var x = ldexp(Float64(1), Int32(-1022))
    var step = tiny
    var prev = tiny
    for exponent in range(-1022, 1024):
        for sign in [Float64(1), -1]:
            var y = sign * x
            var before = nextafter(y, Float64(0))
            var after = nextafter(y, sign * inf[.float64]())
            assert_equal(float_spacing(before), prev)
            assert_equal(float_spacing(y), step)
            assert_equal(float_spacing(after), step)
            for value in [before, y, after]:
                assert_equal(float_spacing(value), ulp(value))
        if exponent < 1023:
            x *= 2
            prev = step
            step *= 2


def test_extremes() raises:
    var unit = bitcast[.float64](UInt64(1))
    for raw in [UInt64(0), 1, 2, 7, (UInt64(1) << 52) - 1]:
        var x = bitcast[.float64](raw)
        assert_equal(float_spacing(x), unit)
        assert_equal(float_spacing(-x), ulp(-x))
    for x in [Float64.max_finite, -Float64.max_finite]:
        assert_equal(float_spacing(x), ldexp(Float64(1), Int32(971)))
        assert_equal(float_spacing(x), ulp(x))


def test_unaligned_and_tail() raises:
    var xs: List[Float64] = [nan[.float64]()]
    var state = UInt64(20261230)
    for i in range(2047):
        state = state * 6364136223846793005 + 1442695040888963407
        xs.append(
            bitcast[.float64]((state & 0x800FFFFFFFFFFFFF) | (UInt64(i) << 52))
        )
    xs.append(-Float64.max_finite)
    xs.append(nan[.float64]())
    for n in [0, 1, 2, 3, 5, 7, 8, 9, 15, 16, 17, 2047, 2048]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var result = float_spacing_many[w](xs[1 : n + 1])
            assert_equal(len(result), n)
            for j in range(n):
                assert_equal(result[j], ulp(xs[j + 1]))
                assert_equal(result[j], float_spacing(xs[j + 1]))


def test_nonfinite() raises:
    for x in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = float_spacing(x)
        for i in range(17):
            var xs = List[Float64](length=19, fill=1)
            xs[i + 1] = x
            xs[i + 2] = x
            comptime for w in [1, 2, 4, 8]:
                with assert_raises(error=Failure.nonfinite_argument(i)):
                    _ = float_spacing_many[w](xs[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
