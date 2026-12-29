"""Exact counts from nextafter, powers of two and random finite pairs."""

from std.math import inf, ldexp, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    float_advance,
    float_distance,
    float_distance_many,
)


def test_adjacent_count() raises:
    var tiny = bitcast[.float64](UInt64(1))
    for x in [Float64(0), -0.0, tiny, -tiny, -1, 1, 2, 1e-300, -1e300]:
        for direction in [-1, 1]:
            var y = x
            for i in range(32):
                assert_equal(float_distance(x, y), Int128(direction * i))
                assert_equal(float_distance(y, x), Int128(-direction * i))
                y = nextafter(y, Float64(direction) * inf[.float64]())
    assert_equal(float_distance(-0.0, 0.0), Int128(0))


def test_binade_counts() raises:
    var interval = Int128(1) << 52
    for exponent in range(-1022, 1024):
        var x = ldexp(Float64(1), Int32(exponent))
        var count = Int128(exponent + 1023) * interval
        assert_equal(float_distance(0, x), count)
        assert_equal(float_distance(-x, x), 2 * count)
        assert_equal(float_distance(x, -x), -2 * count)
        if exponent < 1023:
            assert_equal(float_distance(x, 2 * x), interval)
    var limit = Float64.max_finite
    var full = float_distance(-limit, limit)
    assert_equal(full, 2 * (2047 * interval - 1))
    assert_true(full > Int128(Int64.max))
    assert_equal(float_distance(limit, -limit), -full)
    # This distance cannot round-trip through binary64.
    var d = float_distance(0, nextafter(Float64(1), Float64(2)))
    assert_true(Int128(Float64(d)) != d)


def test_round_trips_and_tail() raises:
    var state = UInt64(20261230)
    var x: List[Float64] = [nan[.float64]()]
    var y: List[Float64] = [inf[.float64]()]
    for _ in range(4097):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = bitcast[.float64](state & 0xFFEFFFFFFFFFFFFF)
        state = state * 6364136223846793005 + 1442695040888963407
        var b = bitcast[.float64](state & 0xFFDFFFFFFFFFFFFF)
        x.append(a)
        y.append(b)
        var d = float_distance(a, b)
        assert_equal(float_advance(a, d), b)
        assert_equal(float_advance(b, -d), a)
        assert_equal(d, float_distance(a, 0) + float_distance(0, b))
    for n in [0, 1, 3, 5, 7, 8, 9, 15, 16, 17, 63, 64, 65, 4097]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var z = float_distance_many[w](x[1 : n + 1], y[1 : n + 1])
            assert_equal(len(z), n)
            for i in range(n):
                assert_equal(z[i], float_distance(x[i + 1], y[i + 1]))
    var zero = float_distance_many[4](x[1:], x[1:])
    for d in zero:
        assert_equal(d, Int128(0))


def test_nonfinite_and_mismatch() raises:
    for value in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = float_distance(value, value)
        for i in range(17):
            var x = List[Float64](length=18, fill=0)
            var y = x.copy()
            x[i + 1] = value
            y[i] = value
            comptime for w in [1, 2, 4, 8]:
                with assert_raises(error=Failure.nonfinite_argument(i)):
                    _ = float_distance_many[w](x, y)
                with assert_raises(error=Failure.length_mismatch()):
                    _ = float_distance_many[w](x, y[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
