"""Composite key grouping, candidate replacement and in-place undo."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import IndexedRecord, MultiIndex
from value_timing import header, measure

comptime ID = Tuple[Int, Int]


@fieldwise_init
struct Entry(Copyable, IndexedRecord, Movable):
    comptime Primary = ID
    comptime Secondary = Tuple[Int, Int, Int]

    var id: Int
    var stamp: Int

    def primary_key(self) -> ID:
        return (self.id % 5, self.id // 5)

    def secondary_key(self) -> Self.Secondary:
        return (
            self.stamp * 3 % 5,
            (self.stamp // 5) % 3,
            (self.stamp // 15) % 2,
        )


comptime Store = MultiIndex[Entry]


def _build(n: Int) raises -> Store:
    var rows = Store()
    for i in range(n):
        _ = rows.insert(Entry(i, i))
    return rows^


def _attempt[
    inplace: Bool
](mut rows: Store, src: Int, dst: Int, stamp: Int, prev: Int) raises -> Bool:
    def change(mut row: Entry) {dst, stamp}:
        row = Entry(dst, stamp)

    def undo(mut row: Entry) {src, prev}:
        row = Entry(src, prev)

    var key: ID = (src % 5, src // 5)
    comptime if inplace:
        return rows.modify(key, change, rollback=undo)
    else:
        return rows.modify(key, change)


def _edits[inplace: Bool](mut rows: Store, n: Int) raises:
    comptime kind = 2 if inplace else 1
    var first: ID = (0, 0)
    var last: ID = (n % 5, n // 5)

    def rekey() raises {mut rows, n, first, last} -> UInt64:
        var a = _attempt[inplace](rows, 0, n, 31, 0)
        keep(rows)
        var v = rows[last].stamp
        var b = _attempt[inplace](rows, n, 0, 0, 31)
        keep(rows)
        return UInt64(v + rows[first].stamp + Int(a) + Int(b))

    def conflict() raises {mut rows, first} -> UInt64:
        var ok = _attempt[inplace](rows, 0, 1, 31, 0)
        keep(rows)
        return UInt64(rows[first].stamp + Int(not ok))

    def payload() raises {mut rows, first} -> UInt64:
        # Stamp 30 has the same secondary key as 0.
        var a = _attempt[inplace](rows, 0, 0, 30, 0)
        keep(rows)
        var v = rows[first].stamp
        var b = _attempt[inplace](rows, 0, 0, 0, 30)
        keep(rows)
        return UInt64(v + rows[first].stamp + Int(a) + Int(b))

    assert_equal(rekey(), 33)
    assert_equal(conflict(), 1)
    assert_equal(payload(), 32)
    for sample in range(-2, 7):
        measure(4, n, kind, sample, rekey, repetitions=1024)
        measure(5, n, kind, sample, conflict, repetitions=1024)
        measure(6, n, kind, sample, payload, repetitions=1024)


def _run(n: Int) raises:
    var rows = _build(n)

    def construct() raises {n} -> UInt64:
        var fresh = _build(n)
        keep(fresh)
        return UInt64(len(fresh))

    def group() {rows} -> UInt64:
        var total = UInt64(0)
        for row in rows.prefix((Int(0),)):
            total += UInt64(row.id + 1)
        return total

    def day() {rows} -> UInt64:
        var total = UInt64(0)
        for row in rows.prefix((Int(0), Int(0))):
            total += UInt64(row.id + 1)
        return total

    def slot() {rows} -> UInt64:
        var total = UInt64(0)
        for row in rows.equal_range((0, 0, 0)):
            total += UInt64(row.id + 1)
        return total

    var reps = max(8, 32768 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, construct, repetitions=max(1, 4096 // n))
        measure(1, n, 1, sample, group, repetitions=reps)
        measure(2, n, 1, sample, day, repetitions=reps)
        measure(3, n, 1, sample, slot, repetitions=reps)
    _edits[False](rows, n)
    _edits[True](rows, n)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _run(n)
