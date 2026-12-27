from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import TimeOfDay


def test_each_second_and_adjacent_ticks() raises:
    var start = TimeOfDay()
    var t = 0
    for h in range(24):
        for m in range(60):
            for s in range(60):
                var point = TimeOfDay(h, m, s)
                assert_equal(point.microseconds(), t)
                var end = TimeOfDay(microseconds=t + 999999)
                assert_true(point < end)
                assert_equal(end.hour(), h)
                assert_equal(end.minute(), m)
                assert_equal(end.second(), s)
                assert_equal(end.microsecond(), 999999)
                assert_equal(end - start, t + 999999)
                t += 1000000
                var (carry, adjacent) = end.shift(1)
                assert_equal(carry, Int(t == 86400000000))
                assert_equal(adjacent.microseconds(), t % 86400000000)
                var (back, prev) = adjacent.shift(-1)
                assert_equal(back, -carry)
                assert_equal(prev, end)


def test_day_carry_at_signed_limits() raises:
    comptime day = 86400000000
    for x in [0, 1, day // 2, day - 1]:
        var a = TimeOfDay(microseconds=x)
        for offset in [
            Int.min,
            Int.min + 1,
            -day - 1,
            -day,
            -1,
            0,
            1,
            day,
            day + 1,
            Int.max - 1,
            Int.max,
        ]:
            var (days, b) = a.shift(offset)
            assert_equal(
                Int128(days) * Int128(day) + Int128(b.microseconds()),
                Int128(x) + Int128(offset),
            )
            assert_equal(a - b, -(b - a))
            assert_equal(a.microseconds(), x)


def test_invalid_fields() raises:
    for bad in [Int.min, -1, 24, Int.max]:
        with assert_raises():
            _ = TimeOfDay(bad)
    for bad in [-1, 60, Int.max]:
        with assert_raises():
            _ = TimeOfDay(0, bad)
        with assert_raises():
            _ = TimeOfDay(0, 0, bad)
    for bad in [-1, 1000000, Int.max]:
        with assert_raises():
            _ = TimeOfDay(0, 0, 0, bad)
    for bad in [-1, 86400000000, Int.max]:
        with assert_raises():
            _ = TimeOfDay(microseconds=bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
