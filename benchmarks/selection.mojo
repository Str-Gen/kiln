"""Unstable selection and ordered prefixes. Time independent input copies."""

from std.benchmark import black_box, keep
from std.builtin.sort import partition
from std.collections import MutSpan
from std.math import clamp
from std.testing import assert_equal, assert_false
from std.time import perf_counter_ns
from datastructures import nth_element, smallest_k
from datastructures.selection import _select
from timing import header, report


@fieldwise_init
struct Row(Copyable, Movable):
    var value: Int
    var index: Int


def _less(a: Row, b: Row) -> Bool:
    return a.value < b.value


@inline(.never)
def _run[mode: Int](rows: MutSpan[Row, _], k: Int) raises:
    comptime match mode:
        case 0:
            nth_element(rows, k - 1, key=lambda x -> Int: x.value)
        case 1:
            partition(rows, k - 1, _less)
        case 2:
            _ = smallest_k[sorted=True](rows, k, key=lambda x -> Int: x.value)
        case 3:
            sort(rows, _less)
        case _:
            _select(rows, k - 1, _less, 0)


def _bench[
    mode: Int
](
    data: List[Row],
    expected: List[Row],
    k: Int,
    label: StringSpan,
    name: StringSpan,
) raises:
    var n = len(data)
    var iters = clamp(131072 // n, 1, 4096)
    var batch = data.copy()
    _run[mode](batch, k)
    assert_equal(batch[k - 1].value, expected[k - 1].value)
    var seen = List[Bool](length=n, fill=False)
    for i in range(n):
        var index = batch[i].index
        assert_false(seen[index])
        seen[index] = True
        assert_equal(batch[i].value, data[index].value)
        comptime if mode == 3:
            assert_equal(batch[i].value, expected[i].value)
        if i < k:
            assert_false(batch[k - 1].value < batch[i].value)
            comptime if mode == 2:
                assert_equal(batch[i].value, expected[i].value)
        else:
            assert_false(batch[i].value < batch[k - 1].value)

    batch.reserve(n * iters)
    for sample in range(-2, 7):
        batch.clear()
        for _ in range(iters):
            batch.extend(Span(data))
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iters):
            var part = Span(batch)[i * n : (i + 1) * n]
            _run[mode](black_box(part), k)
            keep(part)
            checksum += part[k - 1].value
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, expected[k - 1].value * iters)
        report(label, n, name, sample, iters, elapsed, checksum)


def main() raises:
    header()
    for n in [17, 1025, 65539, 1048579]:
        for mode in [6, 3, 2]:
            if mode != 6 and n > 65539:
                continue
            var data = List[Row](capacity=n)
            var state = UInt64(20261221)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var key = Int(state >> 32) - 2147483648
                if mode == 3:
                    key = i % 13
                if mode == 2:
                    key = min(i, n - 1 - i)
                data.append(Row(key, i))
            var expected = data.copy()
            sort(expected, _less)
            for k in [1, n // 2, n - 1]:
                if mode != 6 and k != n // 2:
                    continue
                var label = String(
                    "random" if mode == 6 else "saw" if mode == 3 else "pipe"
                )
                label += "-one" if k == 1 else "-last" if k == n - 1 else "-mid"
                _bench[0](data, expected, k, label, "nth")
                _bench[4](data, expected, k, label, "fallback")
                if mode == 6 or n <= 1025:
                    _bench[1](data, expected, k, label, "partition")
                _bench[2](data, expected, k, label, "top")
                _bench[3](data, expected, k, label, "sort")
