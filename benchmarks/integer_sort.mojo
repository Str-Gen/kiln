"""Sort independent copies, with input restoration outside each timed batch."""

from std.benchmark import black_box, keep
from std.collections import MutSpan
from std.math import clamp
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import integer_sort
from timing import header, report


@fieldwise_init
struct Row(Copyable, Movable):
    var key: UInt32
    var index: UInt32


def less(a: Row, b: Row) -> Bool:
    return a.key < b.key


@inline(.never)
def _run[mode: Int](data: MutSpan[Row, _]):
    comptime match mode:
        case 0:
            integer_sort(data, lambda row -> UInt32: row.key)
        case 1:
            sort[stable=True](data, less)
        case _:
            sort(data, less)


def _records[
    mode: Int
](data: List[Row], distribution: StringSpan, name: StringSpan) raises:
    var n = len(data)
    var iters = clamp(262144 // n, 1, 8192)
    var expected = data.copy()
    sort[stable=True](expected, less)
    var batch = data.copy()
    _run[mode](batch)
    var seen = List[Bool](length=n, fill=False)
    for i in range(n):
        assert_equal(batch[i].key, expected[i].key)
        assert_equal(seen[Int(batch[i].index)], False)
        seen[Int(batch[i].index)] = True
        assert_equal(data[Int(batch[i].index)].key, batch[i].key)
        comptime if mode != 2:
            assert_equal(batch[i].index, expected[i].index)

    batch.reserve(n * iters)
    for sample in range(-2, 7):
        batch.clear()
        for _ in range(iters):
            batch.extend(Span(data))
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iters):
            var rows = Span(batch)[i * n : (i + 1) * n]
            _run[mode](black_box(rows))
            keep(rows)
            checksum += Int(rows[i % n].key)
        var elapsed = perf_counter_ns() - start
        report(distribution, n, name, sample, iters, elapsed, checksum)


def main() raises:
    header()
    for n in [17, 257, 65539, 1048579]:
        for mode in range(3):
            var state = UInt64(20261221)
            var data = List[Row](capacity=n)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var key = UInt32(state >> 32)
                if mode == 1 and i % 23:
                    key = 0
                if mode == 2:
                    key = UInt32(i // 4)
                data.append(Row(key, UInt32(i)))
            var label = ["uniform", "skew", "sorted"][mode]
            _records[0](data, label, "radix")
            _records[1](data, label, "stable")
            _records[2](data, label, "unstable")
