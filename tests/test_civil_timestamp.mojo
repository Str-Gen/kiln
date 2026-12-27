from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    GregorianDate,
    TimeOfDay,
    CivilTimestamp,
    TickDuration,
)


def test_known_offsets_and_subtraction() raises:
    var epoch = CivilTimestamp(GregorianDate(1970, 1, 1))
    assert_equal(epoch.epoch_microseconds(), 0)
    var yesterday = CivilTimestamp(epoch_microseconds=-1)
    assert_equal(yesterday.date(), GregorianDate(1969, 12, 31))
    assert_equal(yesterday.time(), TimeOfDay(23, 59, 59, 999999))
    assert_equal(yesterday.shift(1), epoch)
    assert_equal(yesterday - epoch, -1)
    var leap = CivilTimestamp(
        GregorianDate(2000, 2, 29), TimeOfDay(12, 34, 56, 123456)
    )
    assert_equal(leap.epoch_microseconds(), 951827696123456)
    assert_equal(leap - epoch, leap.epoch_microseconds())
    var minute = TickDuration[60](1)
    var later = leap.shift(minute.convert[1, 1000000]())
    assert_equal(later.time(), TimeOfDay(12, 35, 56, 123456))
    assert_true(yesterday < epoch and epoch < leap and leap < later)


def test_one_complete_cycle() raises:
    var origin = CivilTimestamp(
        GregorianDate(1800, 1, 1), TimeOfDay(23, 59, 59, 999999)
    )
    var now = origin
    for i in range(146097):
        var next = now.shift(1)
        assert_equal(next.time(), TimeOfDay())
        assert_equal(next.date().serial(), now.date().serial() + 1)
        assert_equal(next - origin, i * 86400000000 + 1)
        assert_equal(
            CivilTimestamp(epoch_microseconds=now.epoch_microseconds()), now
        )
        assert_equal(next.shift(-1), now)
        now = next.shift(86399999999)
    assert_equal(now.date(), GregorianDate(2200, 1, 1))
    assert_equal(now.time(), origin.time())


def test_range_checks_before_epoch_addition() raises:
    comptime first = -62135596800000000
    comptime last = 253402300799999999
    var a = CivilTimestamp(epoch_microseconds=first)
    var b = CivilTimestamp(epoch_microseconds=last)
    assert_equal(a.date(), GregorianDate(1, 1, 1))
    assert_equal(b.date(), GregorianDate(9999, 12, 31))
    assert_equal(a.shift(last - first), b)
    assert_equal(b.shift(first - last), a)
    for i in [Int.min, first - 1, last + 1, Int.max]:
        with assert_raises():
            _ = CivilTimestamp(epoch_microseconds=i)
    for i in [Int.min, -1]:
        with assert_raises():
            _ = a.shift(i)
    for i in [1, Int.max]:
        with assert_raises():
            _ = b.shift(i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
