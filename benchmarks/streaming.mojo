"""Streaming costs on borrowed offset spans and owned outputs."""

from std.benchmark import keep, black_box
from std.testing import assert_equal
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    IntSum,
    segmented_inclusive_scan,
)
from timing import header, report


def _flags(i: Int, state: UInt64, mode: Int) -> UInt8:
    if mode == 1:
        return 2
    if mode == 2:
        return 128 if i % 31 == 30 else 0
    if mode == 3:
        return (
            UInt8(state >> 56) if (state & 1) == 0 and state >> 62 == 0 else 0
        )
    return 0


def _data(n: Int, mode: Int) -> Tuple[List[Int], List[UInt8]]:
    var state = UInt64(20261222)
    var a = List[Int](capacity=n + 2)
    var b = List[UInt8](capacity=n + 2)
    for i in range(n + 2):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Int(state >> 48) - 32768)
        b.append(_flags(i, state, mode))
    return (a^, b^)


def _iterations(n: Int) -> Int:
    return max(2, min(4096, 524288 // n))


@inline(.never)
def _prefix[
    width: Int
](a: ImmSpan[Int, _], b: ImmSpan[UInt8, _]) raises -> List[Int]:
    return segmented_inclusive_scan[IntSum, width](a, b, 9)


def _segment[
    width: Int
](
    a: ImmSpan[Int, _],
    b: ImmSpan[UInt8, _],
    label: StringSpan,
    name: StringSpan,
) raises:
    var n = len(a) - 2
    for start in range(1, 3):
        var check = _prefix[width](a[start : start + n], b[start : start + n])
        assert_equal(len(check), n)
        var acc = 9
        for i in range(n):
            if b[start + i] != 0:
                acc = 9
            acc += a[start + i]
            assert_equal(check[i], acc)
    var iterations = _iterations(n)
    for sample in range(-2, 7):
        var checksum = 0
        var begin = perf_counter_ns()
        for i in range(iterations):
            var start = 1 + i % 2
            var values = _prefix[width](
                black_box(a[start : start + n]), black_box(b[start : start + n])
            )
            keep(values)
            checksum += values[(i * 97) % n] + values[n - 1]
        report(
            label,
            n,
            name,
            sample,
            iterations,
            perf_counter_ns() - begin,
            checksum,
        )


def main() raises:
    header()
    for n in [1, 7, 32, 257, 4095, 65539, 1048579]:
        for mode in range(4):
            var (a, b) = _data(n, mode)
            var label = [
                "segment-none",
                "segment-all",
                "segment-periodic",
                "segment-random",
            ][mode]
            _segment[1](a, b, label, "scalar")
            _segment[2](a, b, label, "v2")
            _segment[4](a, b, label, "v4")
            _segment[8](a, b, label, "v8")
            _segment[16](a, b, label, "v16")
