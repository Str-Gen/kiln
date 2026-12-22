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


def main() raises:
    header()
    for n in [1, 257, 16384]:
        _serial[True](n, 0, "serial-mixed")
        _serial[False](n, 0, "date-mixed")
        _serial[True](n, 1, "serial-ends")
        _serial[False](n, 1, "date-ends")
