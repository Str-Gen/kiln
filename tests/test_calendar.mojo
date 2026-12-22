"""Exhaustive Gregorian day and boundary checks against an enumerated calendar."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ISOWeekDate, GregorianDate, CalendarError


def _leap_table(year: Int) -> Bool:
    var within = year % 400
    return within == 0 or (
        within % 4 == 0 and within != 100 and within != 200 and within != 300
    )


def _month_days(year: Int, month: Int) -> Int:
    var lengths: Array[Int, 12] = [
        31,
        28,
        31,
        30,
        31,
        30,
        31,
        31,
        30,
        31,
        30,
        31,
    ]
    if month == 2 and _leap_table(year):
        return 29
    return lengths[month - 1]


def test_gregorian_full_range_serial_bijection() raises:
    var serial = 0
    var feb29 = 0
    for y in range(1, 10000):
        for m in range(1, 13):
            var length = _month_days(y, m)
            assert_equal(GregorianDate.days_in_month(y, m), length)
            if m == 2 and length == 29:
                feb29 += 1
            for d in range(1, length + 1):
                var date = GregorianDate(y, m, d)
                var back = GregorianDate(serial=serial)
                if (
                    date.serial() != serial
                    or back.year() != y
                    or back.month() != m
                    or back.day() != d
                    or date != back
                ):
                    raise Error(
                        String("date mismatch at serial ") + String(serial)
                    )
                serial += 1
        if y % 400 == 0:
            assert_equal(serial, y // 400 * 146097)
    assert_equal(feb29, 2424)
    assert_equal(serial, 3652059)
    assert_equal(GregorianDate.MAX_SERIAL, serial - 1)


def test_gregorian_known_dates_and_copies() raises:
    assert_equal(GregorianDate(1, 1, 1).serial(), 0)
    assert_equal(GregorianDate(1970, 1, 1).serial(), 719162)
    assert_equal(GregorianDate(2000, 1, 1).serial(), 730119)
    assert_equal(GregorianDate(9999, 12, 31).serial(), 3652058)
    var leap = GregorianDate(2000, 2, 29)
    var saved = leap.copy()
    leap = GregorianDate(1900, 2, 28)
    assert_equal(saved.day(), 29)
    assert_equal(leap.day(), 28)
    assert_equal(saved != leap, True)
    var delta = (
        GregorianDate(1582, 10, 15).serial()
        - GregorianDate(1582, 10, 4).serial()
    )
    assert_equal(delta, 11)


def test_gregorian_invalid_dates_and_extremes() raises:
    for bad in [Int.min, -1, 0, 10000, Int.max]:
        with assert_raises(error=CalendarError.invalid_year()):
            _ = GregorianDate(bad, 0, 0)
        with assert_raises(error=CalendarError.invalid_year()):
            _ = GregorianDate.days_in_month(bad, 1)
    for bad in [Int.min, -1, 0, 13, Int.max]:
        with assert_raises(error=CalendarError.invalid_month()):
            _ = GregorianDate(2024, bad, 0)
    for bad in [Int.min, -1, 0, 29, 30, Int.max]:
        with assert_raises(error=CalendarError.invalid_day()):
            _ = GregorianDate(1900, 2, bad)
    for bad in [Int.min, -1, 3652059, Int.max]:
        with assert_raises(error=CalendarError.invalid_serial()):
            _ = GregorianDate(serial=bad)
    for y in range(1, 401):
        for m in range(1, 13):
            with assert_raises(error=CalendarError.invalid_day()):
                _ = GregorianDate(y, m, _month_days(y, m) + 1)


def _week_reference(
    year: Int, ordinal: Int, weekday: Int
) -> Tuple[Int, Int, Int]:
    # The Thursday of the same week determines both year and week number.
    var thursday = ordinal + 4 - weekday
    var y = year
    var length = 366 if _leap_table(y) else 365
    if thursday < 1:
        y -= 1
        thursday += 366 if _leap_table(y) else 365
    elif thursday > length:
        y += 1
        thursday -= length
    return y, (thursday - 1) // 7 + 1, weekday


def _week_fields(iso: ISOWeekDate) -> Tuple[Int, Int, Int]:
    return iso.year, iso.week, iso.weekday


def test_iso_week_all_days_and_long_years() raises:
    var weekday = 1
    var long_years = 0
    for y in range(1, 10000):
        var ordinal = 0
        for m in range(1, 13):
            for d in range(1, _month_days(y, m) + 1):
                ordinal += 1
                var expected = _week_reference(y, ordinal, weekday)
                var actual = GregorianDate(y, m, d).iso_week()
                if _week_fields(actual) != expected:
                    raise Error(
                        String("ISO week mismatch in year ")
                        + String(y)
                        + " day "
                        + String(ordinal)
                    )
                if m == 12 and d == 28 and actual.week == 53:
                    long_years += 1
                weekday = weekday % 7 + 1
        if y % 400 == 0:
            assert_equal(long_years, 71)
            long_years = 0


def test_iso_week_new_year_fixtures() raises:
    assert_equal(_week_fields(GregorianDate(1, 1, 1).iso_week()), (1, 1, 1))
    assert_equal(
        _week_fields(GregorianDate(1970, 1, 1).iso_week()), (1970, 1, 4)
    )
    assert_equal(
        _week_fields(GregorianDate(1999, 1, 1).iso_week()), (1998, 53, 5)
    )
    assert_equal(
        _week_fields(GregorianDate(2000, 1, 1).iso_week()), (1999, 52, 6)
    )
    assert_equal(
        _week_fields(GregorianDate(2003, 12, 29).iso_week()), (2004, 1, 1)
    )
    assert_equal(
        _week_fields(GregorianDate(2005, 1, 2).iso_week()), (2004, 53, 7)
    )
    assert_equal(
        _week_fields(GregorianDate(2018, 12, 31).iso_week()), (2019, 1, 1)
    )
    assert_equal(
        _week_fields(GregorianDate(2021, 1, 3).iso_week()), (2020, 53, 7)
    )
    assert_equal(
        _week_fields(GregorianDate(2021, 1, 4).iso_week()), (2021, 1, 1)
    )
    assert_equal(
        _week_fields(GregorianDate(9999, 12, 31).iso_week()), (9999, 52, 5)
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
