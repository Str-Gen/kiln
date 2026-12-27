from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CivilTimestamp,
    GregorianDate,
    TimeOfDay,
    TimeError,
    CalendarError,
)


def test_both_forms_and_all_precisions() raises:
    var t = CivilTimestamp("2024-02-29T04:05:06.010203")
    assert_equal(t, CivilTimestamp("20240229T040506.010203"))
    assert_equal(String(t), "2024-02-29T04:05:06.010203")
    var fields: List[String] = [
        "",
        ".0",
        ".01",
        ".010",
        ".0102",
        ".01020",
        ".010203",
    ]
    var scale = 1000000
    for i in range(7):
        var long = String("2024-02-29T04:05:06") + fields[i]
        var short = String("20240229T040506") + fields[i]
        assert_equal(t.isoformat(digits=i), long)
        assert_equal(t.isoformat(basic=True, digits=i), short)
        var v = CivilTimestamp(long)
        assert_equal(v, CivilTimestamp(short))
        assert_equal(v.time().microsecond(), 10203 // scale * scale)
        scale //= 10
    assert_equal(
        String(CivilTimestamp("00010101T000000.0000")), "0001-01-01T00:00:00"
    )
    assert_equal(
        String(CivilTimestamp("99991231T235959.999999")),
        "9999-12-31T23:59:59.999999",
    )
    for d in [Int.min, -2, 7, Int.max]:
        with assert_raises():
            _ = t.isoformat(digits=d)


def check(text: StringSpan, want: TimeError) raises:
    try:
        _ = CivilTimestamp(text)
    except err:
        assert_equal(err, want)
        return
    assert_true(False)


def test_first_error_and_mixed_layouts() raises:
    check("", TimeError.malformed(0))
    check("2000/01/01T00:00:00", TimeError.malformed(4))
    check("20000101T00:00:00", TimeError.malformed(11))
    check("2000-01-01T000000", TimeError.malformed(13))
    check("2000-01-01 01:02:03", TimeError.malformed(10))
    check("20000101t010203", TimeError.malformed(8))
    check("20000101T01020", TimeError.malformed(14))
    check("20000101T010203Z", TimeError.malformed(15))
    check("20000101T010203.", TimeError.malformed(16))
    check("20000101T010203.1234567", TimeError.malformed(22))
    check("20000101T010203.12π", TimeError.malformed(18))
    check("2000-01-01T01:02:03+00:00", TimeError.malformed(19))
    check(
        "1900-02-29T01:02:03",
        TimeError.invalid_date(CalendarError.invalid_day()),
    )
    check(
        "0000-01-01T00:00:00",
        TimeError.invalid_date(CalendarError.invalid_year()),
    )
    check("20000101T240000", TimeError.invalid_hour())
    check("20000101T006000", TimeError.invalid_minute())
    check("20161231T235960", TimeError.invalid_second())


def test_repeated_leap_boundaries() raises:
    for y in range(4, 10000, 4):
        if y % 100 == 0 and y % 400 != 0:
            continue
        var date = GregorianDate(y, 2, 29)
        var point = CivilTimestamp(date, TimeOfDay(23, 59, 59, y))
        for basic in [False, True]:
            assert_equal(CivilTimestamp(point.isoformat(basic=basic)), point)
            var day = point.shift(1000000 - y)
            assert_equal(
                CivilTimestamp(day.isoformat(basic=basic)).date(),
                GregorianDate(y, 3, 1),
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
