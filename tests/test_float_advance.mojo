"""Compare signed finite steps with the pinned adjacent-value primitive."""

from std.math import inf, isfinite, ldexp, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    SpecialFunctionError as Failure,
    float_advance,
    float_advance_many,
)


def _repeat(x: Float64, steps: Int) -> Float64:
    var direction = inf[.float64]() if steps > 0 else -inf[.float64]()
    var result = x
    for _ in range(abs(steps)):
        result = nextafter(result, direction)
    return result


def _check(x: Float64) raises:
    for count in range(-7, 8):
        var wanted = _repeat(x, count)
        if isfinite(wanted):
            assert_equal(
                bitcast[.uint64](float_advance(x, Int128(count))),
                bitcast[.uint64](wanted),
            )
        else:
            with assert_raises(error=Failure.overflow(0)):
                _ = float_advance(x, Int128(count))


def test_adjacent_values() raises:
    var tiny = bitcast[.float64](UInt64(1))
    for value in [Float64(0), tiny, 3 * tiny, Float64.max_finite]:
        _check(value)
        _check(-value)
    for exponent in range(-1022, 1024):
        var power = ldexp(Float64(1), Int32(exponent))
        _check(power)
        _check(-power)
        _check(nextafter(power, Float64(0)))
        _check(nextafter(-power, -inf[.float64]()))


def test_top_binade_crossings() raises:
    # A finite jump can cross 2**1023 without reaching an infinity.
    var boundary = ldexp(Float64(1), Int32(1023))
    for distance in [1, 3]:
        var start = _repeat(boundary, -distance)
        _check(start)
        _check(-start)
        assert_equal(float_advance(start, Int128(distance)), boundary)


def test_wide_jumps_and_signed_zero() raises:
    var limit = Int128(0x7FEFFFFFFFFFFFFF)
    var peak = Float64.max_finite
    assert_equal(float_advance(-peak, 2 * limit), peak)
    assert_equal(float_advance(peak, -2 * limit), -peak)
    assert_equal(float_advance(0, -limit), -peak)
    assert_equal(bitcast[.uint64](float_advance(-peak, limit)), UInt64(1) << 63)
    assert_equal(bitcast[.uint64](float_advance(peak, -limit)), UInt64(0))
    assert_equal(float_advance(1, Int128(1) << 52), Float64(2))
    for shift in [Int128.min, -2 * limit - 1, 2 * limit + 1, Int128.max]:
        with assert_raises(error=Failure.overflow(0)):
            _ = float_advance(-peak, shift)
    for value in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = float_advance(value, 0)


def test_batch_tails() raises:
    var a: List[Float64] = [nan[.float64]()]
    var b: List[Int128] = [Int128.min]
    for i in range(65):
        a.append(Float64(i % 11 - 5) / 8)
        b.append(Int128(i % 13 - 6))
    for n in range(66):
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var moved = float_advance_many[w](a[1 : n + 1], b[1 : n + 1])
            var shared = float_advance_many[w](a[1 : n + 1], -3)
            assert_equal(len(moved), n)
            assert_equal(len(shared), n)
            for i in range(n):
                assert_equal(
                    bitcast[.uint64](moved[i]),
                    bitcast[.uint64](_repeat(a[i + 1], Int(b[i + 1]))),
                )
                assert_equal(
                    bitcast[.uint64](shared[i]),
                    bitcast[.uint64](_repeat(a[i + 1], -3)),
                )


def test_lane_precedence() raises:
    for i in range(19):
        var a = List[Float64](length=20, fill=1)
        var b = List[Int128](length=20, fill=0)
        a[i + 1] = inf[.float64]()
        b[i] = Int128.max
        comptime for w in [1, 2, 4, 8]:
            with assert_raises(error=Failure.overflow(i)):
                _ = float_advance_many[w](a, b)
            with assert_raises(error=Failure.nonfinite_argument(i + 1)):
                _ = float_advance_many[w](a, 0)
            with assert_raises(error=Failure.length_mismatch()):
                _ = float_advance_many[w](a, b[1:])
        a[i] = nan[.float64]()
        with assert_raises(error=Failure.nonfinite_argument(i)):
            _ = float_advance_many[8](a, b)


def test_common_interval_endpoints() raises:
    var top = Int128(0x7FEFFFFFFFFFFFFF)
    for count in [
        Int128.min,
        -2 * top - 1,
        -2 * top,
        -top - 1,
        -top,
        -Int128(Int64.max) - 1,
        -1,
        0,
        1,
        top,
        top + 1,
        Int128(Int64.max) + 1,
        2 * top,
        2 * top + 1,
        Int128.max,
    ]:
        var xs = List[Float64]()
        if -2 * top <= count and count <= 2 * top:
            var low = -top - min(Int128(0), count)
            var high = top - max(Int128(0), count)
            for i in range(17):
                xs.append(
                    float_advance(0, low + (high - low) * Int128(i) // 16)
                )
        var counts = List[Int128](length=len(xs), fill=count)
        comptime for w in [1, 2, 4, 8]:
            var actual = float_advance_many[w](xs, count)
            var expected = float_advance_many[w](xs, counts)
            assert_equal(len(actual), len(expected))
            for i in range(len(xs)):
                assert_equal(
                    bitcast[.uint64](actual[i]), bitcast[.uint64](expected[i])
                )
            if count != 0:
                var bad = xs.copy()
                bad.append(
                    Float64.max_finite if count > 0 else -Float64.max_finite
                )
                bad.append(nan[.float64]())
                with assert_raises(error=Failure.overflow(len(xs))):
                    _ = float_advance_many[w](bad, count)
                with assert_raises(error=Failure.nonfinite_argument(0)):
                    _ = float_advance_many[w](bad[len(xs) + 1 :], count)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
