"""Measure build, conflicts, assignment, round-trip merge and bounded output."""
from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import HashMap, HashEntry
from value_timing import header, measure

comptime Row = HashEntry[Int, Int]


def _mix(k: Int) -> UInt64:
    var h = (UInt64(k) + 20261230) * 11400714819323198485
    h ^= h >> 29
    h *= 13787848793156543929
    return h ^ (h >> 32)


def _collide(k: Int) -> UInt64:
    return UInt64.max


def _consume(page: ImmSpan[Row, _]) -> UInt64:
    keep(page)
    var total = UInt64(0)
    for row in page:
        total += UInt64(row.key + row.value)
    return total


def _dict(rows: ImmSpan[Row, _], reps: Int) raises:
    var n = len(rows)
    var t = Dict[Int, Int]()
    for row in rows:
        t[row.key] = row.value
    var buffer = List[Row](length=31, fill=Row(0, 0))

    def build() raises {rows, n} -> UInt64:
        var d = Dict[Int, Int]()
        for row in rows:
            _ = d.setdefault(row.key, row.value)
        keep(d)
        return UInt64(len(d) + d[n // 2])

    def conflicts() raises {mut t, rows, n} -> UInt64:
        for row in rows:
            _ = t.setdefault(row.key, row.value)
        keep(t)
        return UInt64(len(t) + t[n // 2])

    def assign() raises {mut t, rows, n} -> UInt64:
        for row in rows:
            t[row.key] = row.value
        keep(t)
        return UInt64(len(t) + t[n // 2])

    def pages() raises {t, mut buffer} -> UInt64:
        var i = 0
        var total = UInt64(0)
        for row in t.items():
            buffer[i] = Row(row.key, row.value)
            i += 1
            if i == len(buffer):
                total += _consume(ImmSpan(buffer))
                i = 0
        return total + _consume(ImmSpan(buffer)[:i])

    assert_equal(pages(), UInt64(n * (2 * n - 1)))
    for sample in range(-2, 7):
        measure(0, n, -1, sample, build, repetitions=reps)
        measure(1, n, -1, sample, conflicts, repetitions=reps)
        measure(2, n, -1, sample, assign, repetitions=reps)
        measure(4, n, -1, sample, pages, repetitions=reps)


def _case[
    h: def(Int) thin -> UInt64, w: Int
](rows: ImmSpan[Row, _], mode: Int, reps: Int) raises:
    comptime M = HashMap[Int, Int, h, w]
    var n = len(rows)
    var t = M()
    _ = t.insert_range(rows)
    var source = t.copy()
    var target = M()
    target.reserve(n)
    var buffer = List[Row](length=31, fill=Row(0, 0))

    def build() raises {rows, n} -> UInt64:
        var d = M()
        _ = d.insert_range(rows)
        keep(d)
        return UInt64(len(d) + d.borrow_value(n // 2))

    def conflicts() raises {mut t, rows, n} -> UInt64:
        _ = t.insert_range(rows)
        keep(t)
        return UInt64(len(t) + t.borrow_value(n // 2))

    def assign() raises {mut t, rows, n} -> UInt64:
        _ = t.insert_or_assign_range(rows)
        keep(t)
        return UInt64(len(t) + t.borrow_value(n // 2))

    def transfer() raises {mut source, mut target} -> UInt64:
        var a = target.merge(source)
        keep(target)
        var b = source.merge(target)
        keep(source)
        return UInt64(a + b)

    def pages() raises {t, mut buffer} -> UInt64:
        var c = t.entry_cursor()
        var total = UInt64(0)
        while c.remaining():
            var count = c.read(MutSpan(buffer))
            total += _consume(ImmSpan(buffer)[:count])
        return total

    assert_equal(transfer(), UInt64(2 * n))
    assert_equal(pages(), UInt64(n * (2 * n - 1)))
    assert_equal(build(), conflicts())
    assert_equal(conflicts(), assign())
    for sample in range(-2, 7):
        measure(mode, n, w, sample, build, repetitions=reps)
        measure(mode + 1, n, w, sample, conflicts, repetitions=reps)
        measure(mode + 2, n, w, sample, assign, repetitions=reps)
        measure(mode + 3, n, w, sample, transfer, repetitions=reps)
        measure(mode + 4, n, w, sample, pages, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099, 65539]:
        var rows = List[Row](capacity=n)
        for i in range(n):
            rows.append(Row(i, 3 * i + 1))
        var reps = max(2, 4096 // n)
        _dict(ImmSpan(rows), reps)
        comptime for w in [1, 8, 16, 32, 64]:
            _case[_mix, w](ImmSpan(rows), 0, reps)
            if n <= 1027:
                _case[_collide, w](ImmSpan(rows), 10, reps)
