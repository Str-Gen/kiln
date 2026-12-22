"""Sorted and grouped data workloads with untimed full-result checks."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan, MutSpan
from std.sys import simd_width_of
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
    first_mismatch,
    last_mismatch,
    smallest_k,
    sort_subrange,
    unsorted_interval,
)
from timing import header, measure, report


def _find_interval[
    width: Int
](data: ImmSpan[Int, _], expected: Tuple[Int, Int], label: StringSpan) raises:
    assert_equal(unsorted_interval[width=width](data), expected)

    def operation(i: Int) {data} -> Int:
        var (left, right) = unsorted_interval[width=width](black_box(data))
        return 3 * left + right

    var n = len(data)
    measure(
        label,
        n,
        "scalar" if width == 1 else "native",
        max(4, min(65536, 1048576 // n)),
        operation,
    )


def _interval(n: Int, pattern: Int, label: StringSpan) raises:
    var data: List[Int] = [Int.max]
    var state = UInt64(20261222)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if pattern == 3:
            data.append(Int(state >> 56))
        elif pattern == 2:
            data.append(n - i)
        else:
            data.append(i)
    if pattern == 1:
        data[n // 2 + 1] = n // 2 + 1
        data[n // 2 + 2] = n // 2
    var expected = data.copy()
    sort[stable=True](Span(expected)[1:])
    var start = first_mismatch(Span(data)[1:], Span(expected)[1:]).or_else(0)
    var end = last_mismatch(Span(data)[1:], Span(expected)[1:]).or_else(-1) + 1
    comptime for width in [1, simd_width_of[Int]()]:
        _find_interval[width](Span(data)[1:], (start, end), label)


def _rank_sort[
    partial: Bool
](data: MutSpan[Int, _], start: Int, end: Int) raises:
    comptime if partial:
        sort_subrange(data, start, end)
    else:
        _ = smallest_k[sorted=True](data, len(data))


def _rank_batch[
    partial: Bool
](n: Int, start: Int, end: Int, pattern: Int, label: StringSpan) raises:
    var iterations = max(2, min(2048, 32768 // n))
    var source = List[Int](capacity=n * iterations)
    var state = UInt64(20261222)
    for i in range(iterations * n):
        state = state * 6364136223846793005 + 1442695040888963407
        if pattern == 1:
            source.append(n - i % n)
        else:
            source.append(Int(state >> UInt64(62 if pattern == 2 else 48)))
    var work = source.copy()
    for i in range(0, len(source), n):
        var expected = List[Int]()
        expected.extend(Span(source)[i : i + n])
        sort[stable=True](expected)
        var row = Span(work)[i : i + n]
        _rank_sort[partial](row, start, end)
        for j in range(start, end):
            assert_equal(row[j], expected[j])
        for j in range(start):
            assert_true(row[j] <= row[start])
        for j in range(end, n):
            assert_true(row[j] >= row[end - 1])
        sort[stable=True](row)
        assert_true(row == Span(expected))

    for sample in range(-2, 7):
        work.clear()
        work.extend(Span(source))
        var checksum = 0
        var begin = perf_counter_ns()
        for i in range(0, len(work), n):
            var row = Span(work)[i : i + n]
            _rank_sort[partial](black_box(row), start, end)
            keep(row)
            checksum += row[start] + 3 * row[end - 1]
        var elapsed = perf_counter_ns() - begin
        report(
            label,
            n,
            "scalar" if partial else "full",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def main() raises:
    header()
    for n in [3, 17, 64, 257, 4099, 65539, 1048579]:
        _interval(n, 0, "sorted")
        _interval(n, 1, "adjacent")
        _interval(n, 2, "reverse")
        _interval(n, 3, "ties")
    for n in [17, 257, 4099, 65539]:
        var k = min(n, 16)
        var mid = (n - k) // 2
        comptime for partial in [False, True]:
            _rank_batch[partial](n, 0, k, 0, "head")
            _rank_batch[partial](n, mid, mid + k, 0, "middle")
            _rank_batch[partial](n, n - k, n, 0, "tail")
            _rank_batch[partial](n, 0, n, 0, "whole")
            _rank_batch[partial](n, mid, mid + k, 1, "down")
            _rank_batch[partial](n, mid, mid + k, 2, "repeat")
