"""Check both calendar directions against a month table before timing."""

from std.benchmark import black_box, keep
from std.collections import Array
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import GregorianDate
from timing import header, report


@fieldwise_init
struct _Row(ImplicitlyCopyable):
    var year: Int
    var month: Int
    var day: Int
    var serial: Int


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


def _rows(n: Int, mode: Int) raises -> List[_Row]:
    var state = UInt64(20261222)
    var starts = List[Int]()
    var start = 584022
    for y in range(1600, 2000):
        starts.append(start)
        start += 366 if _leap_table(y) else 365
    var rows = List[_Row](capacity=n)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var y = 1600 + Int(state >> 32) % 400
        var m = 1 + Int(state >> 16) % 12
        var last = _month_days(y, m)
        var d = 1 + Int(state % UInt64(last))
        if mode == 1:
            d = last
        elif mode == 2:
            var delta = Int((state >> 8) % 8)
            m = 12 if delta < 4 else 1
            d = 28 + delta if delta < 4 else delta - 3
        var serial = starts[y - 1600] + d - 1
        for prior in range(1, m):
            serial += _month_days(y, prior)
        var date = GregorianDate(y, m, d)
        assert_equal(date.serial(), serial)
        assert_equal(GregorianDate(serial=serial) == date, True)
        rows.append(_Row(y, m, d, serial))
    return rows^


def _serial[forward: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var rows = _rows(n, mode)
    var iterations = n * max(1, 16384 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var row = black_box(rows[i % n])
            comptime if forward:
                var date = GregorianDate(row.year, row.month, row.day)
                checksum += date.serial()
            else:
                var date = GregorianDate(serial=row.serial)
                keep(date)
                checksum += date.year() * 512 + date.month() * 32 + date.day()
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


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


def _week(n: Int, mode: Int, label: StringSpan) raises:
    var rows = _rows(n, mode)
    var dates = List[GregorianDate](capacity=n)
    for row in rows:
        var date = GregorianDate(row.year, row.month, row.day)
        var ordinal = row.day
        for m in range(1, row.month):
            ordinal += _month_days(row.year, m)
        var expected = _week_reference(row.year, ordinal, row.serial % 7 + 1)
        var iso = date.iso_week()
        assert_equal((iso.year, iso.week, iso.weekday), expected)
        dates.append(date)
    var iterations = n * max(1, 16384 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var date = black_box(dates[i % n])
            var iso = date.iso_week()
            checksum += iso.year * 512 + iso.week * 8 + iso.weekday
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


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


def _shift[sticky: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var rows = _rows(n, mode)
    var dates = List[GregorianDate](capacity=n)
    var deltas = List[Int](capacity=n)
    for row in rows:
        var date = GregorianDate(row.year, row.month, row.day)
        var delta = row.serial % 49 - 24
        var check = _shift_reference(
            row.year, row.month, row.day, delta, sticky
        )
        var result = date.shift_months(delta, preserve_end=sticky)
        assert_equal((result.year(), result.month(), result.day()), check)
        dates.append(date)
        deltas.append(delta)
    var iterations = n * max(1, 16384 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var date = black_box(dates[i % n])
            var delta = black_box(deltas[i % n])
            var shifted = date.shift_months(delta, preserve_end=sticky)
            checksum += (
                shifted.year() * 512 + shifted.month() * 32 + shifted.day()
            )
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _padded(number: Int, width: Int) -> String:
    var raw = String(number)
    return String("0") * (width - raw.byte_length()) + raw


def _spelling(y: Int, m: Int, d: Int) -> String:
    return _padded(y, 4) + "-" + _padded(m, 2) + "-" + _padded(d, 2)


def _text[parse: Bool](n: Int, label: StringSpan) raises:
    var rows = _rows(n, 0)
    var dates = List[GregorianDate](capacity=n)
    var spellings = List[String](capacity=n)
    for row in rows:
        var date = GregorianDate(row.year, row.month, row.day)
        var expected = _spelling(row.year, row.month, row.day)
        assert_equal(String(date), expected)
        assert_equal(GregorianDate(expected), date)
        dates.append(date)
        spellings.append(expected^)
    var iterations = n * max(1, 16384 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            comptime if parse:
                var date = GregorianDate(
                    black_box(StringSpan(spellings[i % n]))
                )
                keep(date)
                checksum += date.year() * 512 + date.month() * 32 + date.day()
            else:
                var date = black_box(dates[i % n])
                var text = String(date)
                keep(text.as_bytes())
                checksum += (
                    Int(text.as_bytes()[3])
                    + Int(text.as_bytes()[6])
                    + Int(text.as_bytes()[9])
                )
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [1, 257, 16384]:
        _serial[True](n, 0, "serial-mixed")
        _serial[False](n, 0, "date-mixed")
        _serial[True](n, 1, "serial-ends")
        _serial[False](n, 1, "date-ends")
        _week(n, 0, "week-mixed")
        _week(n, 2, "week-new-year")
        _shift[True](n, 0, "month-mixed")
        _shift[True](n, 1, "month-ends")
        _shift[False](n, 0, "clip-mixed")
        _shift[False](n, 1, "clip-ends")
        _text[True](n, "parse-date")
        _text[False](n, "format-date")
