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


def _shift_reference(
    year: Int, month: Int, day: Int, delta: Int, preserve_end: Bool
) -> Tuple[Int, Int, Int]:
    var y = year
    var m = month
    for _ in range(abs(delta)):
        if delta > 0:
            m += 1
            if m == 13:
                m = 1
                y += 1
        else:
            m -= 1
            if m == 0:
                m = 12
                y -= 1
    var last = _month_days(y, m)
    var sticky = preserve_end and day == _month_days(year, month)
    return y, m, last if sticky else min(last, day)


def _fields(date: GregorianDate) -> Tuple[Int, Int, Int]:
    return date.year(), date.month(), date.day()


def test_month_shift_destination_and_step_models() raises:
    for y in range(1600, 2000):
        for m in range(1, 13):
            for d in range(1, _month_days(y, m) + 1):
                var source = GregorianDate(y, m, d)
                for delta in [-25, -13, -12, -2, -1, 0, 1, 2, 12, 13, 25]:
                    for sticky in [False, True]:
                        var expected = _shift_reference(y, m, d, delta, sticky)
                        var actual = source.shift_months(
                            delta, preserve_end=sticky
                        )
                        if _fields(actual) != expected:
                            raise Error(
                                String("month shift mismatch at ")
                                + String(source.serial())
                            )
    for delta in [-1, 1]:
        for sticky in [False, True]:
            for day in [28, 29, 30, 31]:
                var date = GregorianDate(1800, 1, day)
                var expected = (1800, 1, day)
                for _ in range(4800):
                    expected = _shift_reference(
                        expected[0], expected[1], expected[2], delta, sticky
                    )
                    date = date.shift_months(delta, preserve_end=sticky)
                    assert_equal(_fields(date), expected)


def test_month_shift_clipping_and_preserved_ends() raises:
    var jan = GregorianDate(2023, 1, 31)
    var feb = jan.shift_months(1)
    assert_equal(_fields(feb), (2023, 2, 28))
    assert_equal(_fields(feb.shift_months(1)), (2023, 3, 28))
    assert_equal(_fields(jan.shift_months(2)), (2023, 3, 31))
    assert_equal(_fields(feb.shift_months(1, preserve_end=True)), (2023, 3, 31))
    assert_equal(
        _fields(feb.shift_months(-1, preserve_end=True)), (2023, 1, 31)
    )
    assert_equal(
        _fields(feb.shift_months(12, preserve_end=True)), (2024, 2, 29)
    )
    assert_equal(_fields(feb.shift_months(12)), (2024, 2, 28))
    assert_equal(
        _fields(GregorianDate(2024, 2, 29).shift_months(-12)), (2023, 2, 28)
    )
    assert_equal(_fields(jan), (2023, 1, 31))


def test_month_shift_extreme_deltas() raises:
    var first = GregorianDate(1, 1, 1)
    var last = GregorianDate(9999, 12, 31)
    assert_equal(_fields(first.shift_months(119987)), (9999, 12, 1))
    assert_equal(_fields(last.shift_months(-119987)), (1, 1, 31))
    for delta in [Int.min, -119988, -1]:
        with assert_raises(error=CalendarError.month_overflow()):
            _ = first.shift_months(delta)
    for delta in [1, 119988, Int.max]:
        with assert_raises(error=CalendarError.month_overflow()):
            _ = last.shift_months(delta)
    var mid = GregorianDate(5000, 3, 31)
    for delta in [Int.min, Int.max]:
        with assert_raises(error=CalendarError.month_overflow()):
            _ = mid.shift_months(delta, preserve_end=True)
    assert_equal(_fields(mid), (5000, 3, 31))


def _padded(number: Int, width: Int) -> String:
    var raw = String(number)
    return String("0") * (width - raw.byte_length()) + raw


def _spelling(y: Int, m: Int, d: Int) -> String:
    return _padded(y, 4) + "-" + _padded(m, 2) + "-" + _padded(d, 2)


def test_calendar_text_valid_and_missing_days() raises:
    for y in range(1, 401):
        for m in range(1, 13):
            for d in range(33):
                var text = _spelling(y, m, d)
                if d == 0 or d > _month_days(y, m):
                    with assert_raises(error=CalendarError.invalid_day()):
                        _ = GregorianDate(text)
                    continue
                var date = GregorianDate(text)
                var fields = text.split("-")
                assert_equal(
                    _fields(date),
                    (atol(fields[0]), atol(fields[1]), atol(fields[2])),
                )
                assert_equal(String(date), text)
    for text in [
        "0001-01-01",
        "0004-02-29",
        "9999-12-31",
        "1400-01-01",
        "1900-02-28",
        "2000-02-29",
        "2024-12-01",
    ]:
        var date = GregorianDate(text)
        var buffer = String("before|")
        buffer.write(date, "|after")
        assert_equal(buffer, String("before|") + String(text) + "|after")
        assert_equal(GregorianDate(String(date)), date)


def test_calendar_text_error_precedence_and_offsets() raises:
    for bad in [
        "",
        "0001-1-01",
        "2024-02-2",
        "20240229",
        " 2000-01-01",
        "2024-02-29 ",
        "2024-02-29Z",
        "2024-02-29T00:00:00",
    ]:
        with assert_raises(error=CalendarError.invalid_length()):
            _ = GregorianDate(bad)
    var valid = String("2024-02-29")
    for pos in range(10):
        for c in range(128):
            if pos == 4 or pos == 7:
                if c == 45:
                    continue
            elif 48 <= c and c <= 57:
                continue
            var raw = List[UInt8]()
            raw.extend(valid.as_bytes())
            raw[pos] = UInt8(c)
            var bad = String(from_utf8=Span(raw))
            with assert_raises(error=CalendarError.invalid_character(pos)):
                _ = GregorianDate(bad)
    with assert_raises(error=CalendarError.invalid_character(5)):
        _ = GregorianDate("2024-é-01")
    with assert_raises(error=CalendarError.invalid_character(9)):
        _ = GregorianDate("0000-00-0!")
    with assert_raises(error=CalendarError.invalid_year()):
        _ = GregorianDate("0000-01-01")
    for invalid in ["0001-00-01", "0001-13-01", "9999-99-99"]:
        with assert_raises(error=CalendarError.invalid_month()):
            _ = GregorianDate(invalid)
    for invalid in ["1900-02-29", "2024-04-31", "2024-03-00", "9999-12-32"]:
        with assert_raises(error=CalendarError.invalid_day()):
            _ = GregorianDate(invalid)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
