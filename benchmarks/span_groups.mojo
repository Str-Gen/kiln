"""Traverse borrowed spans and ragged rows alongside direct scalar loops."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import sliding_windows, chunks, adjacent_pairs, flatten
from value_timing import header, measure


def _fold[
    a: ImmOrigin, b: ImmOrigin, //, mode: Int, view: Bool
](data: ImmSpan[UInt64, a], rows: ImmSpan[List[UInt64], b]) raises -> UInt64:
    var h = UInt64(0)
    comptime if mode == 3:
        keep(rows)
        comptime if view:
            for x in flatten(rows):
                h += x
        else:
            for row in rows:
                for x in row:
                    h += x
    else:
        keep(data)
        comptime if mode == 0:
            comptime if view:
                for row in sliding_windows(data, 5, step=2):
                    for x in row:
                        h += x
            else:
                for i in range(0, len(data) - 4, 2):
                    for j in range(5):
                        h += data[i + j]
        elif mode == 1:
            comptime if view:
                for row in chunks(data, 8):
                    for x in row:
                        h += x
            else:
                for i in range(0, len(data), 8):
                    for j in range(i, min(i + 8, len(data))):
                        h += data[j]
        else:
            comptime if view:
                for pair in adjacent_pairs(data):
                    h += pair.first() * 37 + pair.second()
            else:
                for i in range(1, len(data)):
                    h += data[i - 1] * 37 + data[i]
    return h


def _case(n: Int) raises:
    var array = List[UInt64](capacity=n + 1)
    for i in range(n + 1):
        array.append(UInt64((37 * i + 9) % 113))
    var data = ImmSpan(array)[1:]
    var rows = List[List[UInt64]]()
    var start = 0
    for end in [0, n // 3, n // 3, n // 2, n]:
        var row = List[UInt64](capacity=end - start)
        row.extend(data[start:end])
        rows.append(row^)
        start = end
    var ragged = ImmSpan(rows)
    var reps = max(3, 65536 // n)
    comptime for mode in range(4):
        var expected = _fold[mode, False](data, ragged)
        comptime for v in range(2):

            def run() raises {data, ragged} -> UInt64:
                return _fold[mode, v == 1](data, ragged)

            assert_equal(run(), expected)
            for sample in range(-2, 7):
                measure(mode, n, v, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _case(n)
